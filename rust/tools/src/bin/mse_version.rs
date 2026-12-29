//! Pull APP_VERSION out of a packaged ModularSpriteEditor.exe.
//! Port of scripts/mse-version.py: PyInstaller CArchive (TOC at
//! EOF) -> PYZ-00.pyz (zlib'd marshalled modules) -> the "app"
//! module's bytecode holds APP_VERSION as a string const.
//! Usage: mse_version [path-to-exe]

use flate2::read::ZlibDecoder;
use std::io::Read;

const MAGIC: &[u8; 8] = b"MEI\x0c\x0b\x0a\x0b\x0e";
const DOT: u8 = b'.';
const DEFAULT_EXE: &str = r"D:\Program Files\ModularSpriteEditor\ModularSpriteEditor.exe";

type Res<T> = Result<T, String>;

fn be_i32(b: &[u8], at: usize) -> Res<i32> {
    let s: [u8; 4] = b.get(at..at + 4).and_then(|s| s.try_into().ok())
        .ok_or("truncated read")?;
    Ok(i32::from_be_bytes(s))
}

// ---- PyInstaller CArchive ----

struct Entry {
    name: String,
    tcode: u8,
    flag: u8,
    off: usize,
    clen: usize,
}

fn archive_toc(exe: &[u8]) -> Res<Vec<Entry>> {
    // Cookie at EOF: !8s magic, i pkg_len, i toc_off, i toc_len,
    // i pyvers, 64s pylib. TOC offsets are relative to pkg start.
    let tail = &exe[exe.len().saturating_sub(4096)..];
    let cookie_at = tail.windows(8).rposition(|w| w == MAGIC)
        .ok_or("no PyInstaller cookie - not a onefile bundle?")?;
    let pos = exe.len() - tail.len() + cookie_at;
    let pkg_len = be_i32(exe, pos + 8)? as usize;
    let toc_off = be_i32(exe, pos + 12)? as usize;
    let toc_len = be_i32(exe, pos + 16)? as usize;
    let pkg_start = exe.len() - pkg_len;
    let mut entries = Vec::new();
    let mut p = pkg_start + toc_off;
    let end = p + toc_len;
    while p < end {
        let entry_len = be_i32(exe, p)? as usize;
        let off = be_i32(exe, p + 4)? as usize;
        let clen = be_i32(exe, p + 8)? as usize;
        let flag = exe[p + 16];
        let tcode = exe[p + 17];
        let name = String::from_utf8_lossy(&exe[p + 18..p + entry_len]).into_owned();
        entries.push(Entry { name, tcode, flag, off: pkg_start + off, clen });
        p += entry_len;
    }
    Ok(entries)
}

// ---- minimal Python-marshal reader (PYZ TOC only) ----

#[derive(Clone)]
enum V {
    None,
    Int(i64),
    Str(Vec<u8>),
    Seq(Vec<V>),
}

struct Marshal<'a> {
    b: &'a [u8],
    p: usize,
    refs: Vec<V>,
}

impl<'a> Marshal<'a> {
    fn take(&mut self, n: usize) -> Res<&'a [u8]> {
        let s = self.b.get(self.p..self.p + n).ok_or("marshal: truncated")?;
        self.p += n;
        Ok(s)
    }
    fn i32(&mut self) -> Res<i32> {
        Ok(i32::from_le_bytes(self.take(4)?.try_into().unwrap()))
    }
    fn read(&mut self) -> Res<V> {
        let t = self.take(1)?[0];
        let flagged = t & 0x80 != 0;
        let ridx = if flagged {
            let i = self.refs.len();
            self.refs.push(V::None); // reserve before contents
            Some(i)
        } else {
            None
        };
        let v = match t & 0x7f {
            b'0' | b'N' | b'F' | b'T' => V::None,
            b'i' => V::Int(self.i32()? as i64),
            b'I' => V::Int(i64::from_le_bytes(self.take(8)?.try_into().unwrap())),
            b'l' => {
                // PyLong: i32 digit count, then |n| u16 digits (base 2^15)
                let n = self.i32()?;
                let mut val: i64 = 0;
                for k in 0..n.unsigned_abs() {
                    val += (u16::from_le_bytes(self.take(2)?.try_into().unwrap()) as i64) << (15 * k);
                }
                V::Int(if n < 0 { -val } else { val })
            }
            b's' | b't' | b'u' => {
                let n = self.i32()? as usize;
                V::Str(self.take(n)?.to_vec())
            }
            // short-ascii strings carry a 1-byte length
            b'a' | b'A' | b'z' | b'Z' => {
                let n = self.take(1)?[0] as usize;
                V::Str(self.take(n)?.to_vec())
            }
            b'(' | b'[' => {
                let n = self.i32()? as usize;
                self.seq(n)?
            }
            // TYPE_SMALL_TUPLE: 1-byte count
            b')' => {
                let n = self.take(1)?[0] as usize;
                self.seq(n)?
            }
            b'r' | b'R' => {
                let i = self.i32()? as usize;
                return self.refs.get(i).cloned()
                    .ok_or_else(|| format!("marshal: bad ref {i}"));
            }
            other => return Err(format!("marshal: unhandled type {other:#04x}")),
        };
        if let Some(i) = ridx {
            self.refs[i] = v.clone();
        }
        Ok(v)
    }
    fn seq(&mut self, n: usize) -> Res<V> {
        let mut out = Vec::with_capacity(n);
        for _ in 0..n {
            out.push(self.read()?);
        }
        Ok(V::Seq(out))
    }
}

fn pyz_members(blob: &[u8]) -> Res<Vec<(String, usize, usize)>> {
    // PYZ: 'PYZ\0' + 4s pyc magic + i toc_off; TOC is a marshalled
    // list of (name, type, off, len) or (name, (type, off, len)).
    if blob[..4] != *b"PYZ\x00" {
        return Err("bad PYZ magic".into());
    }
    let toc_off = be_i32(blob, 8)? as usize;
    let mut m = Marshal { b: blob, p: toc_off, refs: Vec::new() };
    let V::Seq(entries) = m.read()? else {
        return Err("PYZ toc is not a list".into());
    };
    let mut out = Vec::new();
    for e in entries {
        let V::Seq(items) = e else { continue };
        let mut ints = Vec::new();
        let mut stack: Vec<&V> = items.iter().skip(1).collect();
        while let Some(v) = stack.pop() {
            match v {
                V::Int(i) => ints.push(*i),
                V::Seq(s) => stack.extend(s.iter()),
                _ => {}
            }
        }
        if ints.len() < 2 {
            continue;
        }
        let name = match &items[0] {
            V::Str(s) => String::from_utf8_lossy(s).into_owned(),
            _ => continue,
        };
        ints.reverse(); // stack-pop order -> source order
        out.push((name, ints[ints.len() - 2] as usize, ints[ints.len() - 1] as usize));
    }
    Ok(out)
}

fn zlib(data: &[u8]) -> Res<Vec<u8>> {
    let mut out = Vec::new();
    ZlibDecoder::new(data).read_to_end(&mut out).map_err(|e| e.to_string())?;
    Ok(out)
}

// If a d+.d+.d+ semver starts at b[i], return its end index.
fn semver_at(b: &[u8], i: usize) -> Option<usize> {
    let mut j = i;
    for seg in 0..3 {
        let start = j;
        while j < b.len() && b[j].is_ascii_digit() {
            j += 1;
        }
        if j == start || (seg < 2 && (j >= b.len() || b[j] != DOT)) {
            return None;
        }
        if seg < 2 {
            j += 1; // skip '.'
        }
    }
    // a trailing digit or '.' means a longer version, not semver
    if j < b.len() && (b[j].is_ascii_digit() || b[j] == DOT) {
        return None;
    }
    Some(j)
}

// marshal writes co_consts before co_names, so the const for
// APP_VERSION is the nearest semver before the name's bytes.
fn last_semver_before(b: &[u8], anchor: usize) -> Option<Vec<u8>> {
    let mut last = None;
    let mut i = 0;
    while i < anchor {
        if b[i].is_ascii_digit()
            && (i == 0 || (!b[i - 1].is_ascii_digit() && b[i - 1] != DOT))
        {
            if let Some(end) = semver_at(b, i) {
                if end <= anchor {
                    last = Some(b[i..end].to_vec());
                    i = end;
                    continue;
                }
            }
        }
        i += 1;
    }
    last
}

fn run() -> Res<()> {
    let path = std::env::args().nth(1).unwrap_or_else(|| DEFAULT_EXE.into());
    let exe = std::fs::read(&path).map_err(|e| format!("{path}: {e}"))?;
    let mut pyz_blob = None;
    for e in archive_toc(&exe)? {
        if e.tcode == b'z' || e.tcode == b'Z' || e.name.starts_with("PYZ") {
            let raw = &exe[e.off..e.off + e.clen];
            pyz_blob = Some(if e.flag == 1 { zlib(raw)? } else { raw.to_vec() });
            break;
        }
    }
    let pyz_blob = pyz_blob.ok_or("no PYZ member in archive")?;
    let mut found = Vec::new();
    for (name, off, len) in pyz_members(&pyz_blob)? {
        let Ok(data) = zlib(&pyz_blob[off..off + len]) else { continue };
        let Some(anchor) = data.windows(11).position(|w| w == b"APP_VERSION") else {
            continue;
        };
        if let Some(s) = last_semver_before(&data, anchor) {
            found.push((name, String::from_utf8_lossy(&s).into_owned()));
        }
    }
    if found.is_empty() {
        return Err("no APP_VERSION found in any module".into());
    }
    for (name, ver) in found {
        println!("{ver}  (module {name})");
    }
    Ok(())
}

fn main() {
    if let Err(e) = run() {
        eprintln!("mse-version: {e}");
        std::process::exit(1);
    }
}

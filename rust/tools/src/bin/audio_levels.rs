//! Report peak/RMS loudness of WAV files so pack audio stays balanced.
//! Voice/SFX packs arrive with wildly different gains; this shows which
//! files sit outside the expected range before they get wired in.
//!
//!   audio_levels <dir-or-file>... [--min-peak-db N] [--max-peak-db N] [--quiet]
//!
//! Default dir: godot/audio/sfx. Flags files peaking below --min-peak-db
//! (default -12) as "quiet" and above --max-peak-db (default -0.3) as
//! "hot"; exit 1 when anything is flagged (unless --quiet reports only).

use std::env;
use std::fs;
use std::path::{Path, PathBuf};

struct WavInfo {
    peak_db: f64,
    rms_db: f64,
    channels: u16,
    rate: u32,
    bits: u16,
    float: bool,
}

fn db(x: f64) -> f64 {
    if x <= 0.0 {
        -f64::INFINITY
    } else {
        20.0 * x.log10()
    }
}

/// Walk RIFF chunks, return (format_tag, channels, rate, bits, data_offset, data_len).
fn wav_chunks(b: &[u8]) -> Result<(u16, u16, u32, u16, usize, usize), String> {
    if b.len() < 12 || &b[0..4] != b"RIFF" || &b[8..12] != b"WAVE" {
        return Err("not a RIFF/WAVE file".into());
    }
    let (mut fmt, mut data) = (None, None);
    let mut i = 12;
    while i + 8 <= b.len() {
        let id = &b[i..i + 4];
        let size = u32::from_le_bytes(b[i + 4..i + 8].try_into().unwrap()) as usize;
        let body = i + 8;
        if body + size > b.len() {
            break;
        }
        match id {
            b"fmt " => {
                let t = u16::from_le_bytes(b[body..body + 2].try_into().unwrap());
                let ch = u16::from_le_bytes(b[body + 2..body + 4].try_into().unwrap());
                let rate = u32::from_le_bytes(b[body + 4..body + 8].try_into().unwrap());
                let bits = u16::from_le_bytes(b[body + 14..body + 16].try_into().unwrap());
                fmt = Some((t, ch, rate, bits));
            }
            b"data" => data = Some((body, size)),
            _ => {}
        }
        i = body + size + (size & 1); // chunks pad to even
    }
    match (fmt, data) {
        (Some((t, c, r, bts)), Some((o, n))) => Ok((t, c, r, bts, o, n)),
        _ => Err("missing fmt/data chunk".into()),
    }
}

/// Sum (peak, sum_sq, count) over samples as f64 amplitude in [-1, 1].
fn scan(b: &[u8], tag: u16, bits: u16, off: usize, len: usize) -> Result<(f64, f64, u64), String> {
    let d = &b[off..off + len];
    let (mut peak, mut sq, mut n) = (0.0f64, 0.0f64, 0u64);
    let mut acc = |v: f64| {
        let a = v.abs();
        if a > peak {
            peak = a;
        }
        sq += v * v;
        n += 1;
    };
    match (tag, bits) {
        (1, 8) => {
            for &s in d {
                acc((s as f64 - 128.0) / 128.0);
            }
        }
        (1, 16) => {
            for c in d.chunks_exact(2) {
                acc(i16::from_le_bytes([c[0], c[1]]) as f64 / 32768.0);
            }
        }
        (1, 24) => {
            for c in d.chunks_exact(3) {
                let v =
                    i32::from_le_bytes([c[0], c[1], c[2], if c[2] & 0x80 != 0 { 0xff } else { 0 }]);
                acc(v as f64 / 8388608.0);
            }
        }
        (1, 32) => {
            for c in d.chunks_exact(4) {
                acc(i32::from_le_bytes(c.try_into().unwrap()) as f64 / 2147483648.0);
            }
        }
        (3, 32) => {
            for c in d.chunks_exact(4) {
                acc(f32::from_le_bytes(c.try_into().unwrap()) as f64);
            }
        }
        (3, 64) => {
            for c in d.chunks_exact(8) {
                acc(f64::from_le_bytes(c.try_into().unwrap()));
            }
        }
        _ => return Err(format!("unsupported format tag={tag} bits={bits}")),
    }
    Ok((peak, sq, n))
}

fn analyze(path: &Path) -> Result<WavInfo, String> {
    let b = fs::read(path).map_err(|e| e.to_string())?;
    let (tag, ch, rate, bits, off, len) = wav_chunks(&b)?;
    let (peak, sq, n) = scan(&b, tag, bits, off, len)?;
    Ok(WavInfo {
        peak_db: db(peak),
        rms_db: db(if n > 0 { (sq / n as f64).sqrt() } else { 0.0 }),
        channels: ch,
        rate,
        bits,
        float: tag == 3,
    })
}

fn wav_files(paths: &[PathBuf]) -> Vec<PathBuf> {
    let mut out = Vec::new();
    for p in paths {
        if p.is_dir() {
            let mut stack = vec![p.clone()];
            while let Some(dir) = stack.pop() {
                if let Ok(rd) = fs::read_dir(&dir) {
                    for e in rd.flatten() {
                        let ep = e.path();
                        if ep.is_dir() {
                            stack.push(ep);
                        } else if ep.extension().map_or(false, |x| x == "wav") {
                            out.push(ep);
                        }
                    }
                }
            }
        } else {
            out.push(p.clone());
        }
    }
    out.sort();
    out
}

fn fmt_db(v: f64) -> String {
    if v.is_infinite() {
        "   -inf".into()
    } else {
        format!("{:7.1}", v)
    }
}

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    let mut paths = Vec::new();
    let (mut min_peak, mut max_peak, mut quiet) = (-12.0, -0.3, false);
    let mut it = args.iter();
    while let Some(a) = it.next() {
        match a.as_str() {
            "--min-peak-db" => {
                min_peak = it.next().and_then(|v| v.parse().ok()).unwrap_or(min_peak)
            }
            "--max-peak-db" => {
                max_peak = it.next().and_then(|v| v.parse().ok()).unwrap_or(max_peak)
            }
            "--quiet" => quiet = true,
            "-h" | "--help" => {
                println!("usage: audio_levels <dir-or-file>... [--min-peak-db N] [--max-peak-db N] [--quiet]");
                return;
            }
            _ => paths.push(PathBuf::from(a)),
        }
    }
    if paths.is_empty() {
        paths.push(PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../godot/audio/sfx"));
    }
    let files = wav_files(&paths);
    if files.is_empty() {
        eprintln!("no .wav files found");
        std::process::exit(2);
    }
    let mut flagged = 0;
    for f in &files {
        match analyze(f) {
            Ok(w) => {
                let flag = if w.peak_db < min_peak {
                    " quiet"
                } else if w.peak_db > max_peak {
                    " hot"
                } else {
                    ""
                };
                if !flag.is_empty() {
                    flagged += 1;
                }
                if !quiet || !flag.is_empty() {
                    println!(
                        "{} peak={} rms={} {}ch {}Hz {}{}bit{}",
                        f.display(),
                        fmt_db(w.peak_db),
                        fmt_db(w.rms_db),
                        w.channels,
                        w.rate,
                        w.bits,
                        if w.float { "f" } else { "" },
                        flag
                    );
                }
            }
            Err(e) => {
                flagged += 1;
                println!("ERR {} ({})", f.display(), e);
            }
        }
    }
    println!(
        "-- {} file(s), {} flagged (min peak {} dB, max peak {} dB)",
        files.len(),
        flagged,
        min_peak,
        max_peak
    );
    if flagged > 0 {
        std::process::exit(1);
    }
}

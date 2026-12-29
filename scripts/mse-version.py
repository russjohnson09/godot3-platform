#!/usr/bin/env python3
# Pull the APP_VERSION out of a packaged ModularSpriteEditor.exe.
# The exe is a PyInstaller onefile bundle: CArchive (TOC at EOF) ->
# PYZ-00.pyz (zlib'd marshalled modules) -> the "app" module's
# bytecode holds APP_VERSION as a string const. No --version flag
# and no PE metadata exist, so this is the only offline source.
# Usage: python scripts/mse-version.py [path-to-exe]
import marshal
import re
import struct
import sys
import zlib

MAGIC = b"MEI\x0c\x0b\x0a\x0b\x0e"
SEMVER = re.compile(rb"(?<![\d.])\d{1,3}\.\d{1,3}\.\d{1,3}(?![\d.])")
DEFAULT_EXE = r"D:\Program Files\ModularSpriteEditor\ModularSpriteEditor.exe"


def archive_toc(exe):
    # Cookie sits at EOF: !8s magic, i pkg_len, i toc_off, i toc_len,
    # i pyvers, 64s pylib. TOC offsets are relative to pkg start.
    tail = exe[-4096:]
    cookie_at = tail.rfind(MAGIC)
    if cookie_at < 0:
        raise ValueError("no PyInstaller cookie - not a onefile bundle?")
    pos = len(exe) - 4096 + cookie_at
    (_m, pkg_len, toc_off, toc_len, _pv, _lib) = struct.unpack(
        "!8siiii64s", exe[pos:pos + 88])
    pkg_start = len(exe) - pkg_len
    entries, p = [], pkg_start + toc_off
    end = p + toc_len
    while p < end:
        (entry_len, off, clen, ulen, flag, tcode) = struct.unpack(
            "!iIIIBc", exe[p:p + 18])
        name = exe[p + 18:p + entry_len].decode("utf-8", "replace")
        entries.append((name, tcode, flag, pkg_start + off, clen))
        p += entry_len
    return entries


def pyz_members(blob):
    # PYZ: 'PYZ\0' + 4s pyc magic + i toc_off; TOC is a marshalled
    # list of entries - (name, type, off, len) or (name, (type, off,
    # len)) depending on the packer version. Members are zlib blobs.
    if blob[:4] != b"PYZ\x00":
        raise ValueError("bad PYZ magic")
    (toc_off,) = struct.unpack("!i", blob[8:12])
    out = []
    for entry in marshal.loads(blob[toc_off:]):
        flat = (entry[0],) + tuple(
            v for item in entry[1:] for v in (item if isinstance(item, tuple) else (item,)))
        ints = [v for v in flat[1:] if isinstance(v, int)]
        out.append((flat[0], ints[-2], ints[-1]))
    return out


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_EXE
    exe = open(path, "rb").read()
    pyz_blob = None
    for name, tcode, flag, off, clen in archive_toc(exe):
        if tcode in (b"z", b"Z") or name.startswith("PYZ"):
            raw = exe[off:off + clen]
            pyz_blob = zlib.decompress(raw) if flag else raw
            break
    if pyz_blob is None:
        raise ValueError("no PYZ member in archive")
    candidates = []
    for name, off, length in pyz_members(pyz_blob):
        try:
            data = zlib.decompress(pyz_blob[off:off + length])
        except zlib.error:
            continue
        anchor = data.find(b"APP_VERSION")
        if anchor < 0:
            continue
        # marshal writes co_consts before co_names, so the const for
        # APP_VERSION is the nearest semver before the name's bytes.
        before = [m for m in SEMVER.finditer(data[:anchor])]
        if before:
            candidates.append((name, before[-1].group().decode()))
    if not candidates:
        raise ValueError("no APP_VERSION found in any module")
    for name, ver in candidates:
        print("%s  (module %s)" % (ver, name))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, KeyError, struct.error, OSError) as e:
        print("mse-version: %s" % e, file=sys.stderr)
        sys.exit(1)

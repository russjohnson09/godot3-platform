#!/usr/bin/env python3
"""Generate the Pong center-net dash in-repo (no deps beyond stdlib).

The rest of the Pong art comes from OpenGameArt (see manifest.md);
only this 2x6 white dash is generated. Output:
  godot/assets/pong/net.png
Run from the repo root:  python scripts/generate-pong-assets.py
"""
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "godot/assets/pong/net.png"


def main():
    width, height = 2, 6
    raw = b"\x00" + b"\xff\xff\xff\xff" * width
    raw *= height

    def chunk(tag, data):
        c = tag + data
        return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c))

    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw, 9))
        + chunk(b"IEND", b"")
    )
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_bytes(png)
    print(f"wrote {OUT.relative_to(ROOT)} ({width}x{height})")


if __name__ == "__main__":
    main()

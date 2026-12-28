#!/usr/bin/env python3
"""Generate the Pong assets in-repo (no deps beyond stdlib).

Sprites are tiny indexed-colour PNGs written by a minimal encoder;
SFX are 8-bit-feel square-wave WAVs. Output:
  godot/assets/pong/{ball,paddle,net}.png
  godot/audio/sfx/pong/{paddle,wall,score}.wav
Run from the repo root:  python scripts/generate-pong-assets.py
"""
import math
import struct
import wave
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SPRITES = ROOT / "godot/assets/pong"
SFX = ROOT / "godot/audio/sfx/pong"

WHITE = (255, 255, 255, 255)


def write_png(path, width, height, pixels):
    """pixels: list of rows, each a list of (r,g,b,a) tuples."""
    def chunk(tag, data):
        c = tag + data
        return struct.pack(">I", len(data)) + c + struct.pack(">I", zlib.crc32(c))

    raw = b"".join(
        b"\x00" + b"".join(struct.pack(">4B", *px) for px in row) for row in pixels
    )
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(raw, 9))
        + chunk(b"IEND", b"")
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)
    print(f"wrote {path.relative_to(ROOT)} ({width}x{height})")


def solid(width, height, color=WHITE):
    return [[color] * width for _ in range(height)]


def write_wav(path, freq_hz, seconds, kind="square", volume=0.4, rate=22050):
    """kind: square | saw | sine. 8-bit-era timbres at a low sample rate."""
    n = int(rate * seconds)
    frames = bytearray()
    for i in range(n):
        t = i / rate
        x = (t * freq_hz) % 1.0
        if kind == "square":
            s = 1.0 if x < 0.5 else -1.0
        elif kind == "saw":
            s = 2.0 * x - 1.0
        else:
            s = math.sin(2.0 * math.pi * freq_hz * t)
        # 5ms fade-out so the blip doesn't click on the trailing edge
        fade = min(1.0, (n - i) / (rate * 0.005))
        frames.append(int(127 + 127 * volume * s * fade))
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(1)
        w.setframerate(rate)
        w.writeframes(bytes(frames))
    print(f"wrote {path.relative_to(ROOT)} ({freq_hz}Hz {kind} {seconds}s)")


def main():
    # classic proportions at 240x160: ball 4px, paddle 4x18, net dash 2x6
    write_png(SPRITES / "ball.png", 4, 4, solid(4, 4))
    write_png(SPRITES / "paddle.png", 4, 18, solid(4, 18))
    write_png(SPRITES / "net.png", 2, 6, solid(2, 6))

    write_wav(SFX / "paddle.wav", 440, 0.06)          # short high blip
    write_wav(SFX / "wall.wav", 220, 0.08)            # lower thud
    write_wav(SFX / "score.wav", 110, 0.25, "saw")    # buzzy point scored


if __name__ == "__main__":
    main()

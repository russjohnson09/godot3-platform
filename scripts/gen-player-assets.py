#!/usr/bin/env python3
"""Generates placeholder player assets for the character demo.

Outputs:
  godot/assets/characters/player_sheet.png  24x24 cells, one anim per row
  godot/audio/sfx/{jump,land,dash,shoot,hit}.wav  22050 Hz 8-bit mono

Sheet layout (row -> frames):
  0 idle (2) | 1 run (4) | 2 jump (2) | 3 dash (2) | 4 attack (2)
  5 misc: cell (0,5) holds an 8x8 shot orb at Rect2(8, 128, 8, 8)

These constants are duplicated in godot/scripts/player.gd — keep in sync.
Generated in-repo, CC0. Registered in docs/assets/manifest.md.
"""

import math
import os
import random
import struct
import wave

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..", "godot")
SHEET_PATH = os.path.join(ROOT, "assets", "characters", "player_sheet.png")
SFX_DIR = os.path.join(ROOT, "audio", "sfx")

CELL = 24
COLS, ROWS = 4, 6

OUT = (21, 21, 38, 255)       # dark outline
MAIN = (62, 160, 200, 255)    # teal armor
DARK = (34, 92, 130, 255)     # dark teal
ACC = (240, 150, 60, 255)     # orange accent
VISOR = (255, 220, 90, 255)   # visor yellow
LEG = (60, 68, 92, 255)       # legs
WHITE = (240, 240, 250, 255)


def rect(d, x0, y0, x1, y1, c):
    # coordinates are inclusive like ImageDraw
    d.rectangle([x0, y0, x1, y1], fill=c)


def obox(d, x0, y0, x1, y1, c):
    # filled box with 1px dark outline
    rect(d, x0 - 1, y0 - 1, x1 + 1, y1 + 1, OUT)
    rect(d, x0, y0, x1, y1, c)


def draw_body(d, dy=0, lean=0, arm="down", flash=False):
    """Helmet + torso + arm. dy shifts the whole body, lean shifts top half."""
    hx, ty = 8 + lean, 2 + dy
    # helmet
    obox(d, hx, ty, hx + 7, ty + 6, MAIN)
    rect(d, hx + 4, ty + 2, hx + 9, ty + 4, VISOR)        # visor
    rect(d, hx + 9, ty + 2, hx + 9, ty + 4, VISOR)
    rect(d, hx - 1, ty + 1, hx, ty + 3, ACC)              # helmet crest
    rect(d, hx + 3, ty + 5, hx + 6, ty + 6, DARK)         # jaw
    # torso
    obox(d, 8 + lean, 10 + dy, 15 + lean, 16 + dy, MAIN)
    rect(d, 10 + lean, 12 + dy, 12 + lean, 14 + dy, ACC)  # chest gem
    rect(d, 8 + lean, 15 + dy, 15 + lean, 16 + dy, DARK)  # belt shadow
    # arm
    if arm == "down":
        obox(d, 15 + lean, 11 + dy, 17 + lean, 15 + dy, DARK)
    elif arm in ("cannon", "cannon_flash"):
        obox(d, 15 + lean, 11 + dy, 21 + lean, 14 + dy, DARK)
        rect(d, 20 + lean, 12 + dy, 21 + lean, 13 + dy, OUT)
        if arm == "cannon_flash":
            for px_, py_ in [(22, 10), (23, 11), (22, 12), (23, 13), (22, 14), (24, 12)]:
                rect(d, px_ + lean, py_ + dy, px_ + lean, py_ + dy,
                     ACC if (px_ + py_) % 2 else WHITE)


def draw_legs(d, left, right):
    """Each leg: (hip_x, shin_dx, top_y). Legs anchor at y=17..23."""
    for hip_x, shin_dx, top in (left, right):
        obox(d, hip_x, top, hip_x + 2, top + 3, LEG)
        obox(d, hip_x + shin_dx, top + 4, hip_x + shin_dx + 2, 23, LEG)
        rect(d, hip_x + shin_dx, 22, hip_x + shin_dx + 3, 23, DARK)  # foot


STAND = [(9, 0, 17), (13, 0, 17)]


def frame_idle(bob):
    return lambda d: (draw_body(d, dy=bob), draw_legs(d, *STAND))


def frame_run(l, r, dy):
    return lambda d: (draw_body(d, dy=dy, lean=1), draw_legs(d, l, r))


def frame_jump(tucked):
    legs = [(9, -1, 19), (13, -1, 19)] if tucked else [(9, 0, 18), (13, 0, 18)]
    return lambda d: (draw_body(d), draw_legs(d, *legs))


def frame_dash():
    def draw(d):
        draw_body(d, dy=1, lean=2)
        draw_legs(d, (7, -3, 18), (11, -2, 19))
        for y in (13, 16):  # speed streaks
            rect(d, 1, y, 4, y, (240, 150, 60, 140))
    return draw


def frame_attack(flash):
    return lambda d: (
        draw_body(d, arm="cannon_flash" if flash else "cannon"),
        draw_legs(d, *STAND),
    )


FRAMES = {
    (0, 0): frame_idle(0), (1, 0): frame_idle(1),
    (0, 1): frame_run((9, 2, 17), (13, -2, 17), 0),
    (1, 1): frame_run((9, 0, 17), (13, 0, 17), -1),
    (2, 1): frame_run((9, -2, 17), (13, 2, 17), 0),
    (3, 1): frame_run((9, 0, 17), (13, 0, 17), -1),
    (0, 2): frame_jump(True), (1, 2): frame_jump(False),
    (0, 3): frame_dash(), (1, 3): frame_dash(),
    (0, 4): frame_attack(False), (1, 4): frame_attack(True),
}


def gen_sheet():
    img = Image.new("RGBA", (CELL * COLS, CELL * ROWS), (0, 0, 0, 0))
    for (col, row), painter in FRAMES.items():
        d = ImageDraw.Draw(img)
        d.rectangle([0, 0, img.width, img.height])  # no-op keeps draw scoped
        painter(_offset_draw(d, col * CELL, row * CELL))
    # shot orb, 8x8 at Rect2(8, 128, 8, 8) inside cell (0,5)
    d = ImageDraw.Draw(img)
    rect(d, 9, 129, 14, 134, DARK)
    rect(d, 10, 130, 13, 133, VISOR)
    rect(d, 11, 131, 12, 132, WHITE)
    img.save(SHEET_PATH)
    print("wrote", SHEET_PATH)


def _offset_draw(d, ox, oy):
    """ImageDraw proxy that adds an offset to every coordinate."""

    class O:
        def rectangle(self, box, fill=None):
            d.rectangle([box[0] + ox, box[1] + oy, box[2] + ox, box[3] + oy],
                        fill=fill)

    return O()


# ---------- SFX ----------

SR = 22050


def write_wav(name, samples):
    path = os.path.join(SFX_DIR, name)
    data = bytes(max(0, min(255, int((s * 0.5 + 0.5) * 255))) for s in samples)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(1)
        w.setframerate(SR)
        w.writeframes(data)
    print("wrote", path)


def sq(phase):
    return 1.0 if math.sin(phase) >= 0 else -1.0


def sweep(f0, f1, dur, amp=0.5, noise=0.0, exp=True):
    n = int(SR * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / n
        f = f0 * (f1 / f0) ** t if exp else f0 + (f1 - f0) * t
        phase += 2 * math.pi * f / SR
        env = (1 - t) ** 0.6
        s = sq(phase) * env
        if noise:
            s += random.uniform(-1, 1) * noise * env
        out.append(s * amp)
    return out


def noise_burst(dur, amp=0.4, lp=0.3, tone=0.0, tone_hz=90.0):
    n = int(SR * dur)
    out = []
    acc = 0.0
    phase = 0.0
    for i in range(n):
        t = i / n
        env = (1 - t) ** 1.4
        acc += lp * (random.uniform(-1, 1) - acc)
        phase += 2 * math.pi * tone_hz * (1 - 0.6 * t) / SR
        out.append((acc + tone * math.sin(phase)) * env * amp)
    return out


def gen_sfx():
    random.seed(7)
    write_wav("jump.wav", sweep(220, 660, 0.14))
    write_wav("land.wav", noise_burst(0.08, amp=0.5, tone=0.5, tone_hz=80))
    write_wav("dash.wav", noise_burst(0.16, amp=0.45, lp=0.6))
    write_wav("shoot.wav", sweep(900, 300, 0.09, amp=0.45))
    write_wav("hit.wav", noise_burst(0.12, amp=0.5, tone=0.7, tone_hz=120))


def main():
    os.makedirs(os.path.dirname(SHEET_PATH), exist_ok=True)
    os.makedirs(SFX_DIR, exist_ok=True)
    gen_sheet()
    gen_sfx()


if __name__ == "__main__":
    main()

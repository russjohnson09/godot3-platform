# Waveshare Game HAT (Pi display target)

Handheld HAT for the Pi 3B — the intended physical display.
[Product page](https://www.pishop.us/product/game-hat-for-raspberry-pi/) ·
[Waveshare wiki](http://www.waveshare.com/wiki/Game_HAT)

## Specs

- 3.5" IPS, **480×320** (3:2 aspect), ~60 Hz
- Video via Pi's **HDMI** output (bridge connector) — no SPI/fbcp needed;
  FRT/KMSDRM renders to it directly
- GPIO input: D-pad, A/B/X/Y, Start, Select, shoulder + function keys —
  driver maps them to keyboard/gamepad events
- Onboard speaker + headphone jack (standard Pi audio out)
- 18650 battery (not included), charge circuit, capacity indicator

## Implications

- **Base resolution is 240×160** — exact ×2 integer scale to the panel;
  see `docs/design/art-direction.md`
- InputMap needed for the HAT's GPIO keys once the driver is chosen
  (mk_arcade_joystick_rpi or Waveshare's key driver)
- "60 frame experience" claim assumes a light framebuffer load — keep the
  Pi performance budget in `docs/quality/goals.md`

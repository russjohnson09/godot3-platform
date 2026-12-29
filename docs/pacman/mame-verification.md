# MAME verification harness

MAME + a Lua autoboot script lets us run the real `pacman` ROM
headlessly at ~120x speed, feed scripted inputs, read work RAM, and
snapshot frames — ground truth for the sim deltas docs can't settle.

## Setup

- `winget install MAMEdev.MAME` (portable install, e.g. `D:\mame`).
- ROM: `local/pacman.zip` (romset `pacman`; `-verifyroms` reports good).
  `local/` is gitignored reference material — never commit it.

## Running

```sh
# headless, ~120x realtime (bench/seconds_to_run imply -video none)
mame.exe pacman -rompath <repo>/local \
    -autoboot_script tools/mame/pac_fright.lua \
    -video none -sound none -nothrottle -seconds_to_run 120

# observable windowed run on a chosen monitor
mame.exe pacman -autoboot_script <script> -window -screen 0
```

Scripts live in `tools/mame/`:

| Script | Purpose |
|---|---|
| `pac_discover.lua` | enumerate input ports/fields |
| `pac_state.lua` | coin/start + attract-vs-play RAM diff |
| `pac_scan.lua` | work-RAM change scan during free play |
| `pac_corr.lua` | correlate RAM bytes vs sprite-reg positions |
| `pac_pos.lua` | per-frame decoded actor positions |
| `pac_fright.lua` | waypoint-drive pac to an energizer, watch palettes |

## Lua API gotchas

- `manager.machine` (property, not `manager:machine()`).
- `machine.devices[":maincpu"].spaces["program"]` for program space.
- Ports: `machine.ioport.ports[":IN0"].fields["Coin 1"]` etc.;
  `:IN1` has `1 Player Start`.
- `machine.memory.shares` exposes `:spriteram`, `:spriteram2`,
  `:videoram`, `:colorram`.
- `machine.screens[":screen"]:snapshot("path.png")` for frames.
- `emu.register_frame_done(fn)` runs per emulated frame.
- Coin/start **must wait ~900+ frames** — earlier presses are eaten
  during boot/attract. READY! ends ~1100–1200 after start; schedule
  gameplay inputs after that. In-game detectable via `0x4e00 == 3`
  (attract = 1).

## Pac-Man RAM map (empirically decoded)

- **`0x4C30–0x4C3F`** — sprite position regs (mirror of `:spriteram2`
  at 0x5060): 2 bytes/sprite: byte0 = x_reg → **x = 264 − reg**,
  byte1 = y_reg → **y ≈ reg − 22** (our sim px coords; verify offset
  against spawn). Sprite 1 = pac at `0x4C34/35`, ghosts at
  `0x4C36–0x4C3C`; `x>240` = tunnel wrap; parked sprites read
  (258,296).
- **`0x4C20–0x4C2F`** (mirror of `:spriteram`/0x4FF0) — per sprite:
  byte0 = tile/anim index, byte1 = **palette** (ghosts 01/03/05/07;
  blue = `0x11` during fright; pac `0x09`).
- **`0x4D40–0x4D5F`** — the rotating move-pattern registers
  (`55 55 55 55` = L1 pac's 80%) — direct ROM evidence of the
  mechanism `sim.rs` implements.
- **`0x4E00`** — game state (1 attract → 3 play); `0x4E0A` level state.
- Work-RAM activity also seen at `0x4C0A/4C12/4C1A` (per-actor state)
  and `0x4D09` (pac pos hi-byte?).

## Known limits

- Input waypoints drift: field timings shift slightly run-to-run
  (READY length varies); waypoint legs need generous tolerances or
  hold-multiple-directions steering.
- The 0x4C30 y-axis offset (−22) is approximate — calibrate against a
  known spawn frame before doing pixel-exact diffs.

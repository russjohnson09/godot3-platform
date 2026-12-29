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
| `pac_replay.lua` | drive a full-maze route, record input+position CSV |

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
  at 0x5060), `(x_reg, y_reg)` pairs per slot; decode to sim coords:
  **x = 246 − reg, y = 256 − reg** (verified against the READY dump
  and live screenshots). Slot order: 0 unused, **1 = blinky,
  2 = pinky, 3 = inky, 4 = clyde, 5 = pac, 6 = fruit**. Spawn reads
  blinky (112,92), pen ghosts y=116, pac (112,188); parked sprites
  read ~(240,248).
- **`0x4C20–0x4C2F`** (mirror of `:spriteram`/0x4FF0) — per sprite:
  byte0 = tile/anim index, byte1 = **palette** (ghosts 01/03/05/07;
  blue = `0x11` during fright; pac `0x09`).
- **`0x4D40–0x4D5F`** — the rotating move-pattern registers
  (`55 55 55 55` = L1 pac's 80%) — direct ROM evidence of the
  mechanism `sim.rs` implements.
- **`0x4E00`** — game state (1 attract → 3 play); `0x4E0A` level state.
- Work-RAM activity also seen at `0x4C0A/4C12/4C1A` (per-actor state)
  and `0x4D09` (pac pos hi-byte?).

## Sim-vs-hardware replay diff

`tools/mame/pac_replay.lua` steers pac through a BFS route covering
the whole maze (ending parked at the safe-spot alley) and records
`mame_trace.csv` — per frame: input bits + decoded positions of all 5
actors + ghost palette bytes. `rust/pacman-sim/examples/replay.rs`
replays the same input stream through our sim, splits the comparison
into segments at each MAME-side death (pac position teleports when
the sprite slot is repurposed during the death animation), and
reports mean/max position error per segment.

```sh
mame.exe pacman -rompath <repo>/local -autoboot_script pac_replay.lua \
    -video none -sound none -nothrottle -console
cargo run --release --example replay -- mame_trace.csv   # in rust/pacman-sim
```

First results (L1 route, ~4000 frames): pac mean error **2–13 px**
per death-free segment — same inputs produce near-identical
trajectories. Ghosts diverge more (33–124 px mean): chase targeting
compounds any small drift and fright turns are PRNG-driven (the ROM
sequence is not replicated). Deaths realign briefly then diverge;
segments after the first death are less meaningful.

## Confirmed on hardware via palette/position tracing

- **Per-ghost fright**: during one energizer's fright, an eaten
  ghost's eyes return and it re-emerges in its **normal palette**
  while the other ghosts are still flashing blue/white — the arcade
  tracks fright per ghost, matching our `Ghost.frightened` flag.
- **Ghost-eat freeze**: all actors freeze **~55 frames** per eat while
  the score sprite displays; a second eat during the pause restarts
  it. The fright timer pauses during the freeze — measured L1 fright
  wall duration ≈ 418 frames = 360 active + one ~55-frame eat pause.
  Implemented as `EAT_PAUSE_FRAMES`.
- **Flash period**: the end-of-fright white flash alternates palettes
  17↔18 about every ~14 frames — consistent with the ROM's
  14-tick half-period.

## Known limits

- Steering inputs only land if latched until the next frame —
  `field:set_value` must persist across a full frame (clear at the
  top of the next callback, not at the end of the current one).
- Per-tile waypoints (one per maze tile, BFS-computed) steer
  reliably; sparse corner waypoints get pac pinned on walls.
- After a pac death the sprite slot decodes as garbage until respawn
  — split segments there rather than comparing raw positions.
- `0x4e00 == 3` fires in attract too; detect live play via the spawn
  layout (pac ≈ (112,188), ghosts in pen), not the state byte.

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

Results (L1 route, ~4000 frames): pac mean error **1–13 px** per
death-free segment — same inputs produce near-identical trajectories.
Ghosts diverge more on long horizons (chase targeting compounds small
drift). Deaths realign briefly then diverge; segments after the first
death are less meaningful.

Fright turns replay the **actual ROM stream**: routine 0x2A23 advances
`n = (n*5+1) & 0x1FFF` over the counter at 0x4DC9 and returns
`ROM[n] & 3` — verified byte-for-byte against `pacman.6e`/`6f`
(routine bytes and the 0x32FF direction table `00ff 0100 0001 ff00` =
up/right/down/left). The stream is precomputed into
`fright_seq::FRIGHT_SEQ` (full 8192-value period); one value is
consumed per frightened ghost per tile-entry, first-try then rotate
clockwise — identical consumption order to hardware (ghosts 0→3,
reverse excluded, wall → rotate). `n` resets on life/level via the
0x4D00–0x4DFF wipe at 0x26A2.

## Movement granularity (the big fix)

The first replay exposed a systematic pattern: MAME actors move in
**1 px steps** nearly every frame — never 2 px on one axis — while
our sim moved 2 px on ~50% of frames. The ROM pattern table is
consumed at **two ticks per frame, 1 px per set bit** (so the pattern
density IS px/frame: L1 pac `0x55555555` → 1.0 px/f = 80% of
75.75 px/s, matching both the documented speed and the trace).
Diagonal cornering steps appear as (−1,−1) deltas — reproduced
exactly by the new model. After the fix: seg0 pac mean error **1 px**
(max 4 px) and ghost means dropped from ~33–124 px to 5–21 px.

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
- **Ghost move rates**: chase ghosts move 1 px on ~94% of frames
  (pattern `0xaa2a5555` = 15/32 × 2 ticks = 0.94 px/f ✓); frightened
  ghosts ~43–66% (pattern-derived 0.625 px/f plus eyes/pen time in
  the sample).
- **Fright pauses the mode timer**: first scatter→chase flip observed
  at f839 ≈ 424-frame scatter started at f0, paused f149–567 during
  fright, flipped ~f842 — matches to within measurement slop.
- **Cornering offsets**: hardware turns observed at −3..+2 px from
  lane center; our ±3/4 px window covers the observed range.
- **Mode schedule frame-exact**: synchronized ghost reversals at
  f419, 1622, 2043, 3244, 3542, 4743, 5045 vs our table's
  420/1620/2040/3240/3540/4740/5040 — the whole L1 scatter/chase
  wave table confirmed to within queued-reversal slop.
- **Fright-entry reversal confirmed**: bodied ghosts reverse ~1–7
  frames after the energizer palette flip, at tile centers — the
  queued `pending_reverse` model matches. Eyes (pal 9) and housed
  ghosts don't reverse; eyes never get the signal.
- **Tunnel zone measured**: slowdown applies only in the outer
  margins — cols 0–5 & 23–27 at ~0.50 px/f; cols 6–22 run full
  speed. Zone corrected from `tx > 21` to `tx > 22`.
- **Safe spot**: pac parked at the (15,20) alley cap survived the
  full 5400-frame window including the permanent-chase transition
  (~f5045) — the documented break-in didn't occur.
- **Energizer + kill same frame**: pac landing on the (1,23)
  energizer while a live ghost shared the tile **died** — the fright
  still triggered (the other ghosts flashed blue during the death
  animation). So `enter_fright` must run AFTER the frame's collision
  check (`pending_fright`), not at eat time.
- **Stage clear on hardware**: the BFS+cooldown driver cleared level 1
  (~f7800) after a failed-goal cooldown was added — naive
  nearest-dot steering game-overs on the last contested dots
  ((15,3)/(15,4) top corridor).
- **Death/respawn cycle**: `0x4e04` (main state) goes 3 -> 4,6,9,10
  at the kill and returns to 3 ~123f later; pac's sprite re-appears
  at spawn ~10f in and starts moving ~3f after state 3 resumes
  (126f total kill->move). Level-start: spawn sprite ~2f after start,
  moves ~118f later (READY! hold). Sim retimed to match: DYING 90 +
  READY 36 mid-life, LEVEL_READY 120 at level entry.
- **Live-play discriminator**: `0x4e02 == 0` during live play, walks
  3->9->15->...->35 through the attract demo; `0x4e04 == 10` marks
  the death sequence; `0x4e14` = lives remaining; `0x4e13` = level
  (0-based). The stage-clear driver gates dot-tracking on `4e02==0`
  so the attract demo can't pollute progress.
- **Real dot count from VRAM**: maze cell (x,y) maps to tilemap
  `0x4000 + (x+2)*32 + (y+1)`; `0x10` = dot, `0x14` = energizer
  (verified: 233+4 at start minus eaten). Tracking "visited" tiles
  by pac position over-counts — pac clips tile edges without eating
  the dot — which faked earlier "clears". The driver now reads the
  board directly.
- **Death-state bytes**: `0x4e04` walks 3 -> 4,6,9,10 -> 3 through
  each death (~118f); lives decrement lands on the kill frame.

## Known limits

- Steering inputs only land if latched until the next frame —
  `field:set_value` must persist across a full frame (clear at the
  top of the next callback, not at the end of the current one).
- Per-tile waypoints (one per maze tile, BFS-computed) steer
  reliably; sparse corner waypoints get pac pinned on walls.
- After a pac death the sprite slot decodes as garbage until respawn
  — split segments there rather than comparing raw positions.
- `0x4e00 == 3` fires in attract too; detect live play via
  `0x4e02 == 0` (verified: 0 during play, non-0 through the demo).

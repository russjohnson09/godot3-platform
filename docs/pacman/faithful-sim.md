# Faithful implementation — `pacman_ext` (Rust)

**All game logic lives in `rust/pacman-sim` (pure Rust core +
hand-rolled GDNative binding, same pattern as pong-sim). Godot is the
view + input + audio layer only.**

The reference for "faithful" is the arcade original as documented by
the Pac-Man Dossier (Jamey Pittman) — the canonical disassembly-derived
writeup. Numbers below come from there.

## Ghost AI — target tiles

Chase mode targets, computed per ghost at each tile-center decision:

- **Blinky**: Pac-Man's current tile.
- **Pinky**: 4 tiles ahead of Pac-Man's facing.
- **Inky**: pivot = 2 tiles ahead of facing; target = pivot mirrored
  around Blinky's position (`target = 2*pivot - blinky`).
- **Clyde**: Pac-Man's tile, unless within 8 tiles of Pac-Man — then
  his scatter corner (bottom-left).

Scatter mode targets are fixed corners: Pinky top-left, Blinky
top-right, Inky bottom-right, Clyde bottom-left.

Frightened mode: pseudo-random direction choice at each decision tile.

Eaten eyes: target the ghost-house door, move fast, respawn inside.

## Mode schedule (level 1)

Scatter 7s / chase 20s alternating — 4 scatter phases then permanent
chase. Timers freeze while frightened. Later levels shorten scatter;
level 5+ uses the level-3+ schedule. Blinky ignores scatter timing
once "Cruise Elroy" kicks in (speed boost when few pellets remain).

## Movement rules

- Decisions only at tile centers; ghosts pick the legal neighbor
  minimizing Euclidean distance to the target; no reversing except on
  mode change or frightened start.
- Tie-break preference order: up > left > down > right.
- No-up tiles: specific tiles (in front of the ghost house + two pairs
  mid-maze) where ghosts may not turn upward — in chase and scatter
  only; ignored while frightened.
- Tunnel zone slows ghosts; frightened ghosts are slower everywhere;
  eyes are fast.
- Fright is per-ghost: an energizer flags every bodied ghost; an eaten
  ghost's eyes return home and it regenerates NORMAL and lethal, even
  mid-fright — the same ghost can't be eaten twice on one energizer.
- Eating a ghost freezes ALL actors ~55 frames while the score
  displays; the fright/mode timers pause too, so each eat extends the
  wall-clock fright window (verified on hardware: L1 fright = 360
  active frames + 55 per eat; measured 415–418 with one eat).
- Ghost house exit rules: Pinky leaves immediately; Inky and Clyde
  exit on per-level pellet counters (plus the global counter used
  after a death).

## Original bugs we reproduce (on purpose)

- **Up-direction target overflow** (the famous one): when Pac-Man
  faces up, the "tiles ahead" offsets leak into the x axis — Pinky's
  target becomes 4 up AND 4 left; Inky's pivot similarly becomes
  2 up + 2 left. Implemented deliberately, not by accident.
- **Frightened randomness**: ROM routine 0x2A23 — counter `n` at
  0x4DC9: `n = (n*5+1) & 0x1FFF`, value = `ROM[n] & 3`, direction
  index into the 0x32FF table (0=up,1=right,2=down,3=left). One call
  per frightened ghost per tile-entry; `n` cleared (via the
  0x4D00–0x4DFF wipe) on death and level transitions. Our sim replays
  the precomputed stream (`fright_seq::FRIGHT_SEQ`, 8192 entries =
  full period), so fright paths are byte-exact with real hardware.
- **Kill screen (level 256)**: documented but out of scope — the fruit
  counter overflow corrupts the right half of the maze. Reaching it
  needs ~250 levels of play; note it, don't build it.

## Fidelity status vs the arcade

The sim was rewritten around the arcade's own movement mechanism —
the rotating 32-bit move-pattern table from the ROM disassembly
(see `docs/pacman/arcade-behavior.md` → Sources): two ticks per
frame, one bit per tick, set bit = one 1 px step, positions always
integer pixels. This replaces both the f32 positions and the abstract
speed table — the patterns *are* the speed table (L1 pac
`0x55555555` = 16 ones = 1 px/frame = 80% of 75.75 px/s). The 1 px
granularity was measured on hardware via the MAME trace — real actors
never move 2 px on a single axis outside eyes/scripted states, and
diagonal cornering steps appear as (−1,−1) deltas.

Fixed against the audit (each maps to an `arcade-behavior.md` rule):

- [x] **Move patterns / fixed-point**: ROM `MOVE_GROUPS` table
  verbatim; integer px, two ticks per frame, 1 px per set bit.
- [x] **Tie-break order**: up > left > down > right.
- [x] **Frightened ignores red zones**: `NO_UP_TILES` exempted while
  frightened and for eyes; tile set corrected to (12,11),(15,11),
  (12,23),(15,23) — the previous rows 14/26 never matched a real tile.
- [x] **House dot counters**: single active counter (Pinky>Inky>Clyde),
  per-level limits {0,30,60}/{0,0,50}/{0,0,0}, values kept on
  deactivation.
- [x] **House idle timer**: shared timer reset on every dot eaten;
  force-release at 4 s (<L5) / 3 s (L5+).
- [x] **Global counter**: equality at count-time (7/17/32) against
  ghosts actually inside; deactivates on Clyde at 32.
- [x] **Schedule reset on death**: `deal_positions` restarts wave 1.
- [x] **Queued reversal**: mode-change reversals apply on next tile
  entry (`pending_reverse`).
- [x] **Tile-occupancy collision**: pac dies iff center tiles match —
  reproduces the pass-through quirk.
- [x] **Exit direction**: `exit_right` veer if a mode change happened
  while inside.
- [x] **Elroy**: per-level dot thresholds (20/10 → 120/60) and
  absolute speeds from the pattern table.
- [x] **L19+ fright = 0**, per-level flash counts (5/3) driving
  `fright_flash_on()`.
- [x] **Dead-space scatter targets**: (25,-3),(2,-3),(27,35),(0,35).
- [x] **Frightened turn choice**: ROM stream `FRIGHT_SEQ` (routine
  0x2A23 extracted from `pacman.6e`/`6f`) first-try then clockwise
  scan — byte-exact with hardware.
- [x] **Look-ahead**: `next_dir` committed on tile entry, applied at
  the following tile.
- [x] **Cornering**: diagonal move onto the lane center within the
  turn window (window constants approximate).
- [x] **Fruit TTL**: 600 frames (10 s), the ROM constant.
- [x] **Per-ghost fright flag**: edibility, speed pattern, and turn
  choice key off `ghost.frightened`, not the global mode — a
  regenerated ghost re-emerges lethal while the fright timer runs
  (`regenerated_ghost_is_lethal_mid_fright`). Exposed to the view as
  `ghost_frightened(i)` so it renders in its own color while others
  are still blue.
- [x] **Death-cycle timing**: hardware-measured 126 f kill→moving
  (death anim ~90 f, positions re-dealt ~10 f in, ~36 f post-deal
  READY); level-entry READY ~118 f (`LEVEL_READY_FRAMES = 120`).
- [x] **Same-frame energizer kill**: a live ghost already on pac's
  tile when the energizer is eaten kills pac — the fright flag is
  deferred past the collision check (`pending_fright`), matching
  the ROM ordering (ghosts flash blue during the death anim).
- [x] **L1 mode schedule frame-exact**: all six wave transitions +
  permanent-chase entry verified ±3 f on hardware; wave-7 scatter
  for L2+ is 1 frame, not 1 second (schedule tables now in frames).
- [x] **Idle-release tiers**: 4 s L1 / 3 s L2–5 / 2 s L6+ per the
  ROM's release_timer (was split 5/5); shared `dot_idle` clock, not
  per-ghost house time.
- [x] **Tunnel zone boundary**: slowdown applies only to cols 0–5
  and 23–27 (per-column speed measured on hardware); `tx > 22`.

Remaining deltas (accepted, minor):

- [ ] **60.61 Hz**: sim steps at Godot's 60 Hz physics — uniform ~1%
  slow vs hardware. Fixing means a fractional-rate stepper; the
  pattern mechanism itself is already per-frame exact.
- [ ] **Cornering window constants**: the arcade's 3 px pre / 4 px
  post asymmetric windows are approximated. Hardware turns observed
  at −3..+2 px from lane center — inside our window, but the exact
  boundaries are unconfirmed. Whether pac's 1 f dot-eat pause
  applies mid-cornering-step is also unverified.
- [ ] **Fruit-eat freeze**: hardware appears to freeze all actors
  and display the fruit's point value (~1–2 s) like the ghost-eat
  pause; `EV_FRUIT_EATEN` currently freezes nothing. Disassembly
  search inconclusive — needs a MAME measurement (have the clear
  driver eat a fruit, count frozen frames).
- [ ] **Level-clear sequence timing**: `CLEAR_FRAMES = 150` is a
  guess — the maze-flash count/duration between last-dot and
  re-deal has never been isolated on hardware (the trace showed
  sprites parked ~several seconds; 0x4e02 stays 0, so it's inside
  live play and hard to boundary-tag without a dedicated probe).
- [x] **Frightened PRNG**: resolved — the ROM's actual routine
  (0x2A23, `n=(n*5+1)&0x1FFF` → `ROM[n]&3`) extracted from
  `pacman.6e`/`6f` into `fright_seq::FRIGHT_SEQ`; consumption order
  (1/frightened ghost/tile entry, ghosts 0→3, clockwise retry) and
  reset points (death/level RAM wipe) match — byte-exact stream.

**Out of scope (documented, not planned)**

- Level-256 kill screen (u8 level counter wrap → corrupted right
  half, 114+9 dots, unwinnable). Would need a level-u8 counter and a
  corrupted-maze mode.
- Attract mode, hard-DIP variant, coin-up UI.

## Architecture

```
rust/pacman-sim/
  src/maze.rs       28x31 grid, pellets, energizers, tunnel/no-up sets
  src/sim.rs        pac + ghost state machines, mode timers, scoring,
                    fruit, lives, level progression — pure Rust,
                    cargo-testable without the engine
  src/godot.rs + core_api.rs   hand-rolled FFI (copy pong-sim's)
godot/scenes/pacman_ext.tscn/.gd   view layer: tilemap draw + sprite
                                   sync + sfx from event flags
godot/gdnative/pacman_sim.{gdnlib,gdns}
```

Same event-bitflag return pattern as pong for SFX (waka, energizer,
ghost-eaten, fruit, death, win).

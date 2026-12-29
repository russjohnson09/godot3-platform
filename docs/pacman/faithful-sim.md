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
- Ghost house exit rules: Pinky leaves immediately; Inky and Clyde
  exit on per-level pellet counters (plus the global counter used
  after a death).

## Original bugs we reproduce (on purpose)

- **Up-direction target overflow** (the famous one): when Pac-Man
  faces up, the "tiles ahead" offsets leak into the x axis — Pinky's
  target becomes 4 up AND 4 left; Inky's pivot similarly becomes
  2 up + 2 left. Implemented deliberately, not by accident.
- **Frightened randomness**: original uses a cheap PRNG, not true
  uniform — use the same flavor (deterministic LCG, seedable).
- **Kill screen (level 256)**: documented but out of scope — the fruit
  counter overflow corrupts the right half of the maze. Reaching it
  needs ~250 levels of play; note it, don't build it.

## Known deltas vs the arcade (todo)

Audited line-by-line against `docs/pacman/arcade-behavior.md` (the
Dossier digest). Verified faithful: the 28x31 maze cell-for-cell,
240+4 pellets, start positions, chase/scatter/fright/tunnel speeds,
the scatter/chase schedule, fruit triggers, the up-target bug, Elroy
disabling scatter, red-zone tiles, eyes-return targeting.

Ordered roughly by gameplay impact:

**Behavioral bugs (wrong logic, not just precision)**

- [ ] **Tie-break order**: `choose_ghost_dir` iterates
  left/up/right/down so left wins ties; arcade prefers
  **up > left > down > right**.
- [ ] **Frightened ignores red zones**: arcade ghosts may turn up at
  the no-up tiles while frightened; `choose_ghost_dir` applies
  `NO_UP_TILES` unconditionally.
- [ ] **House dot counters**: sim uses `dots_eaten_life >= limit` —
  counts all dots this life. Arcade activates **one counter at a
  time** (Pinky>Inky>Clyde), counts only while active, keeps the
  value on deactivation. Clyde's L1 limit of 60 starts *after Inky
  exits* (~90 total dots, not 60).
- [ ] **House idle timer**: sim force-releases each ghost 4s/3s after
  spawn (`house_timer`). Arcade resets a shared timer on *every dot
  eaten* — with pac eating steadily, only dot counters free ghosts.
- [ ] **Global counter semantics**: sim releases with `>=` whenever a
  ghost is inside. Arcade checks **equality at count-time against
  ghosts actually inside**; deactivates only if Clyde is inside at
  32; ghosts that miss their window stay until the idle timer (the
  "trapped ghosts" exploit).
- [ ] **Schedule not reset on death**: `deal_positions` leaves
  `mode_idx`/`mode_timer` running; arcade resets to scatter wave 1
  on every life lost.
- [ ] **Reversal timing**: mode changes flip `dir` instantly; arcade
  queues the reversal until the ghost next **enters a new tile**.
- [ ] **Collision model**: sim uses <8 px center distance (both more
  and less deadly). Arcade: pac dies iff his center tile == ghost's
  center tile — tile-based check also reproduces the pass-through
  bug for free.
- [ ] **Exit direction**: sim always exits left; arcade veers right
  if a mode change happened while the ghost was inside.

**Parameter errors**

- [ ] **Elroy thresholds + speeds**: sim uses fixed 20/10 dots and
  ×1.075/×1.15 multipliers. Arcade: per-level dot thresholds
  (20/10 → 120/60) and **absolute** speeds (80/85% → 100/105%).
- [ ] **L19 fright time**: sim has 1 s; Table A.1 says 0 (L17, L19,
  L20, L21+ have no fright).
- [ ] **Scatter targets**: sim uses in-maze corners (27,30)/(0,30);
  arcade targets are in dead space — Inky (27,35), Clyde (0,35)
  (Clyde's retreat target too).
- [ ] **Fright flash count**: per-level 5 or 3 flashes (view-side);
  sim flashes a fixed window.
- [ ] **Frightened turn choice**: sim picks uniformly among legal
  exits; arcade picks a PRNG first-try direction then rotates
  **clockwise** until legal (different distribution).

**Precision / cycle-level**

- [ ] **Fixed-point positions**: arcade is 8.8 fixed-point
  (100% = 320/256 px/frame — all table speeds are integers at that
  quantum); sim uses f32.
- [ ] **Cornering**: no pre/post-turn window (3px/4px asymmetric) and
  no diagonal move; sim only turns at exact centers. Pac is slower
  through corners than a skilled arcade player.
- [ ] **Look-ahead**: sim decides at the intersection's center;
  arcade commits on *entering* the previous tile — one tile earlier,
  with slightly stale target info.
- [ ] **60.61 Hz**: sim steps at 60 Hz — uniform ~1% slow.
- [ ] **Fruit TTL**: fixed 9.5 s; arcade varies 9–10 s
  non-deterministically. Acceptable.

**Out of scope (documented, not planned)**

- Level-256 kill screen (u8 level counter wrap → corrupted right
  half, 114+9 dots, unwinnable). Would need a level-u8 counter and a
  corrupted-maze mode.
- READY!/death-phase exact timings vs arcade.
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

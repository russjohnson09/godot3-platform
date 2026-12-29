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
  mid-maze) where ghosts may not turn upward — even in frightened.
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

# Pac-Man — two implementations for comparison

| | `pacman_ext` | `pacman_engine` |
|---|---|---|
| Game state | Rust GDNative library (`rust/pacman-sim`) | Godot scene |
| Ghost navigation | faithful arcade rules — greedy tile decisions, per-ghost targets | engine pathfinding (AStar2D over the tile grid) |
| Ball-of-pain | everything including the original bugs | whatever the nav system produces |

- `design.md` — shared rules, maze, controls, presentation (same for both)
- `faithful-sim.md` — the arcade-accurate sim: ghost AI, mode schedule,
  and which original bugs we reproduce
- `engine-pathfinding.md` — the engine-nav variant
- `comparison.md` — what we're actually comparing

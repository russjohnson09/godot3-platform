# What we're comparing

Two engines, same maze + rules:

- `pacman_ext` — Rust sim, arcade-faithful AI (greedy tile decisions,
  including the original targeting bugs)
- `pacman_engine` — engine-native, AStar2D shortest-path ghosts

## Dimensions

- **Behavioral**: do engine-nav ghosts corner better? Where do greedy
  ghosts' blind spots show vs shortest-path? Scripted-pellet runs +
  recorded replays.
- **Authoring cost**: a correct ghost brain is ~200 lines of Rust
  rules vs ~50 lines of AStar glue — but the AStar version needs the
  target-tile rules anyway, so the real delta is decision-vs-path.
- **Perf on the Pi 3B**: AStar recompute per decision tick vs
  constant-time greedy eval — measure frame cost.

## Method

- Deterministic inputs: fixed seed + scripted pellet order → assert
  identical non-ghost state (score, pellets, lives) across both.
- Ghost divergence is expected (that's the point); record per-ghost
  tile traces for the comparison writeup.

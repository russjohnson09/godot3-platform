# Engine-pathfinding implementation — `pacman_engine`

Same maze, same rules, same view assets as `pacman_ext` — but ghost
navigation delegates to Godot's built-in pathfinding instead of the
arcade's greedy tile-decision rule.

## Mechanism

- `AStar2D` built once from the walkable tile graph (4-connected,
  tunnel edges included, no-up tiles encoded as removed connections or
  per-mode penalties).
- Per ghost, per decision tick: compute the *same* chase/scatter
  target tile as the arcade rules, then ask AStar for the shortest
  path and follow it.
- Frightened: random reachable target + path (or random neighbor at
  intersections — decide at implementation time).
- Movement itself stays tile-stepped like the arcade so speed/compare
  is apples-to-apples.

## Why it's interesting

Arcade ghosts don't pathfind — they greedily minimize distance at each
intersection, which produces their famous blind spots (loops, wrong
corner approaches). Real shortest-path ghosts should corner better and
feel noticeably smarter — that's the comparison data point.

## What stays shared

`scenes/pacman_shared.gd` holds the maze data + constants so both
scenes read one source of truth; view layer structure mirrors
`pacman_ext` so only the "brain" differs.

# Engine-pathfinding implementation — `pacman_engine`

Same maze, same rules, same view assets as `pacman_ext` — but ghost
navigation delegates to Godot's built-in pathfinding instead of the
arcade's greedy tile-decision rule.

## Mechanism (as built)

`scenes/pacman_engine_sim.gd` — a GDScript port of the Rust sim with
the same public API (`step/maze/pac_x/ghost_x/phase/...`), so
`pacman_view.gd` drives it identically to `pacman_ext`.

- `AStar2D` built once per level from the walkable tile graph —
  4-connected, ghost-house door solid, house interior unreachable
  (entry/exit is scripted, same as the arcade).
- No-up tiles (12/15,14)+(12/15,26): the upward edge is removed
  (`disconnect_points` + one-way `connect_points` back for
  down-entry), so paths can never route UP out of them.
- The wrap tunnel is not a graph edge — AStar2D weights edges by node
  distance, so a (0,14)↔(27,14) link would cost ~27 tiles. Instead
  `_astar_dir` compares the direct path against both tunnel routes
  (mouth leg + ~2-tile wrap cost + exit leg) and picks the cheapest —
  ghosts genuinely use the tunnel as a shortcut.
- Per ghost, per tile center: compute the *same* chase/scatter target
  tile as the arcade rules (up-direction quirk included), path to it,
  take the first hop. Targets outside the maze (scatter corners) snap
  via `get_closest_point`.
- Frightened: decided — deterministic pseudo-random neighbor at each
  intersection (same hash as the Rust sim), not random-target paths.
  Keeps fright behavior comparable across both builds.
- Reversal: the AStar version does NOT keep the arcade's no-reverse
  rule — if the shortest route runs back through the tile behind, the
  ghost turns around. That's the honest pathfinding answer and the
  core of the behavioral comparison. Mode switches still force a
  reversal for parity.
- Movement stays tile-stepped (same px/frame tables) so speed/compare
  is apples-to-apples.

## Why it's interesting

Arcade ghosts don't pathfind — they greedily minimize distance at each
intersection, which produces their famous blind spots (loops, wrong
corner approaches). Real shortest-path ghosts corner better and hunt
faster — measured: an idle pac survives ~1729 frames under greedy AI
vs ~1545 under AStar.

## What stays shared

`scenes/pacman_shared.gd` holds the maze data + constants +
movement math (the Rust sim keeps its own copy in `sim.rs`; the two
must be kept in sync by hand). `scenes/pacman_view.gd` is the shared
view — `pacman_ext.gd`/`pacman_engine.gd` each just override
`_make_sim()`.

# Spawn gating (MMX scroll-respawn)

The respawn unit is the **spawn point**, not the enemy. Enemy
instances exist only while their point sits inside the camera
window; everything else is dormant data.

## Rules

- A spawn point **inside** the window instantiates its enemy.
- A spawn point **leaving** the window frees its live instance.
- An enemy killed while its point stays in view stays dead.
- A dead spawn whose point exits the window **resets** - it
  respawns when the point re-enters (the MMX farming behaviour).
- `respawn=false` points (mini-bosses, one-shot pickups) stay dead
  permanently once killed.
- The window is the camera view grown by a margin (~3 cells), so
  spawns activate just before they could be seen.

## Pit death and checkpoints

- Leaving the camera window is death for the player too - falling
  past the view bottom respawns at the last point touched.
- This only works because generated levels pin the camera to the
  level bounds (`limit_bottom`): a fully-following camera would
  keep the player on screen forever. `ldtk_to_level.gd` emits the
  limits from the level's `pxWid`/`pxHei`.
- Checkpoints are `checkpoint.tscn` lamps instanced from the LDtk
  `Checkpoint` entity: first touch lights the lamp (off ->
  lighting -> burning) and sets the player's respawn point. The
  respawn point defaults to the `PlayerStart` position.

## Why

- Stylistic: the world genuinely only exists near the camera, like
  the SNES original.
- Perf: off-screen enemies cost zero - no nodes, no physics bodies,
  no `_process`. This is the Pi 3B budget lever (see
  `quality/goals.md`).
- Gameplay: dying resets a section's enemies naturally as the
  player backtracks.

## Data flow

Spawn points are authored as entities on the LDtk `Entities` layer
(`docs/tooling/ldtk.md`) and emitted by `tools/ldtk_to_level.gd` as
`SpawnMarker` nodes under the scene's `Spawns` node
(`scripts/spawn_manager.gd` runs the window check each frame).

Persistence (collected items, dead one-shots across scene reloads)
is a per-level flag set keyed by LDtk entity iid - not yet needed.

## Edge cases

- Window test is a `Rect2` (x and y), covering vertical sections.
- Points visible at scene load spawn on the first frame.
- An enemy that wanders off its point still gets culled when the
  point exits the window - chasing enemies can't follow forever.

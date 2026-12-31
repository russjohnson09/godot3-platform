# Levels, the overworld, and doors

Scenes connect through doors: the **overworld** is itself an LDtk
level (`levels/overworld.ldtk` -> `scenes/overworld.tscn`) with a
`Door` entity per level; each level has an exit door back.

## Rules

- A `Door` entity carries `id` (its tag) and `to` (its target):
  `to="level_1"` goes to `scenes/level_1.tscn` spawning at
  `PlayerStart`; `to="overworld/level_1"` goes to
  `scenes/overworld.tscn` spawning at the door tagged `level_1`.
- Walking into a door and pressing `move_up` travels. The door
  writes `Session.arrive_door`; the matching door in the next
  scene places the player on itself.
- Every level needs an exit door (fields `id="exit"`,
  `to="overworld/<level_id>"`) or the run dead-ends.
- The overworld's doors are tagged by level id, so a level's exit
  returns you next to the door you came in - not the start.
- A door is a lamp (`scenes/lamp.tscn`, shared with checkpoints)
  labeled with its target (`to` uppercased): **burning** = target
  level cleared, **off** = not cleared yet.
- The pause menu on a level (`scenes/level.gd` on the wrapper)
  offers **exit stage** -> `exit_scene` (the overworld for
  levels); `exit_scene` empty hides the row (overworld itself).
- `level.gd` also instances the HUD (`scenes/hud.tscn`) and wires
  the Player's `health_changed` signal; `show_hud = false` opts
  out. Backgrounds are a wrapper concern too - wrappers instance
  `scenes/parallax_default.tscn` and tweak per level
  (`design/backgrounds.md`).

## Cleared levels and the save file

- The wrapper carries `level_id` (level_1, level_2 - overworld
  leaves it empty). `level.gd` publishes it as
  `Session.current_level` on load.
- Taking a door whose `to` starts with `overworld/` marks
  `Session.current_level` cleared - exit-door travel = clear.
- `Session` persists to `user://save.cfg`: `[progress] cleared`
  plus `[audio]` bus levels (see `audio.md`). Loaded once at
  startup; every change rewrites the whole file.

## Gating

- A `Door` or `BigDoor` may carry `requires` - comma-separated
  level ids that must be cleared before travel works. Locked
  doors show a dimmed label; on the overworld, the door to
  level_2 requires `level_1`.
- `BigDoor` (`scenes/big_door.tscn`) is the overworld-to-overworld
  gate: 160px stone gate (CC-BY 4.0, Sevarihk) with one gem
  socket per required level - dim while uncleared, lit when that
  level is cleared. All lit = open doorway + travel.
- `overworld_2.ldtk` exists as the minimal second overworld
  (PlayerStart + exit door back to `overworld/ow2`).

## Debug clears

Each wrapper sets `debug_levels` (level_1, level_2); the pause
menu adds a "level_id clear: on/off" toggle row per id (before
"quit") that calls `Session.set_cleared` - flip flags in-game for
testing gating without replaying levels.

## Why the overworld is just a level

It reuses the whole pipeline - same converter, terrain, spawn
gating, pit-death rules - so map editing stays in LDtk and nothing
about it is special-cased in code. The hand-editable wrapper
(`scenes/overworld.tscn`) gets its dressing (parallax, NPCs,
title overlays) the same way levels do.

## Known limits

- Door travel is `change_scene` - full scene unload/load, no
  transition anim yet.
- Clearing unlocks doors via `requires`, but there is no way to
  reset progress in-game (delete `user://save.cfg`) - debug clear
  toggles aside.

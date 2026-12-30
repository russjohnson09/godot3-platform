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

## Cleared levels and the save file

- The wrapper carries `level_id` (level_1, level_2 - overworld
  leaves it empty). `level.gd` publishes it as
  `Session.current_level` on load.
- Taking a door whose `to` starts with `overworld/` marks
  `Session.current_level` cleared - exit-door travel = clear.
- `Session` persists to `user://save.cfg`: `[progress] cleared`
  plus `[audio]` bus levels (see `audio.md`). Loaded once at
  startup; every change rewrites the whole file.

## Why the overworld is just a level

It reuses the whole pipeline - same converter, terrain, spawn
gating, pit-death rules - so map editing stays in LDtk and nothing
about it is special-cased in code. The hand-editable wrapper
(`scenes/overworld.tscn`) gets its dressing (parallax, NPCs,
title overlays) the same way levels do.

## Known limits

- Door travel is `change_scene` - full scene unload/load, no
  transition anim yet.
- Cleared only persists - no reward/unlock hangs off it yet, and
  there is no way to reset progress in-game (delete
  `user://save.cfg`).

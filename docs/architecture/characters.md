# Characters: shared body, different brains

Playable characters and enemies share one layer and diverge at one
point: the **body** is common, the **brain** is not. Keep shared
characteristics in data; keep brains in code.

## Shared (the body)

Both a player character and an enemy need:

- `SpriteFrames` built from strip assets - `characters.json` holds
  every character's data, players and enemies alike (cell size,
  sprite offset, anim table, boxes). Adding a character means
  adding a row, not a script - see `data/characters-json.md`.
- Pivot/registration contract - see `architecture/pivot.md`.
- Physics: `KinematicBody2D` + `move_and_slide` + `CollisionShape2D`
  (flyers skip gravity, still share the body shape).
- Anim state->name mapping, `flip_h` facing, integer HP/damage
  (`design/combat.md`).

## Player-only (Input brain)

Things only a player needs - none belong on an enemy:

- Input actions (`move_left`, `jump`, `dash`, `fire`, `swap_character`)
- Jump buffering, coyote time, dash/attack action locks
- Camera focus, checkpoint respawn

## Enemy-only (AI brain)

Things only an enemy needs:

- Aggro/detection, patrol paths, attack decision logic
- Spawning/pooling, death anim + despawn, drops, hit reactions
- Per-type movement model (walker, flyer, turret) - not the player's
  run/jump/dash set

## The split point

`player.gd` currently reads `Input` inside `_update_velocity` - brain
and body in one script. That is fine while only the player exists.
The refactor becomes necessary when a second entity needs the same
body: extract movement/anim into a body driven by a small intent
(`move_dir`, `want_jump`, `want_attack`), then `Input` fills it for
the player and AI fills it for enemies. Hero-playable + hero-as-boss
is the motivating case (one body, two brains).

## Sources

- Nystrom, *Game Programming Patterns* - Component chapter (body/brain
  separation): https://gameprogrammingpatterns.com/component.html
- `architecture/animation.md` - the state->anim layering the body
  implements; `architecture/pivot.md` - registration contract

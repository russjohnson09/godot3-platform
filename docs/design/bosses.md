# Bosses and arenas

MMX model: every stage ends in a big boss fight inside a sealed
arena. Two halves: the boss itself, and the lock that keeps the
player in the room.

## The level serves the boss

Bosses are the payoff - the rest of the stage exists to set them
up. The platforming teaches mechanics in safe doses; the music
and pacing imprint the character on the player; the boss is the
exam that tests what the level taught. Design backwards from the
fight:

- The stage's dominant mechanic (dash gaps, wall work, moving
  platforms) should reappear inside the boss's attack pattern.
- The music ramps to the fight - the stage track does the
  familiarizing, the boss needs its own identity (a dedicated
  track or at least a stinger on arena seal).
- The arena locks the lesson in - no retreat, use what the level
  gave you.

## Bosses

- A boss is a big `Enemy` - same `enemy.gd` mechanics (hurt rect,
  integer HP, contact damage) scaled up: more HP, bigger sprite,
  attacks as authored `hit` rects in MSE like the player's.
- Character entries in `characters.json` get a `boss` flag (like
  `contact_damage`) so systems can tell boss deaths from trash
  kills - a boss death releases the arena lock.
- The HUD gains a boss bar (bottom-right, integer steps) shown
  while an arena lock is active.

## Arenas - geometry first

MMX rarely uses invisible walls: the arena is *inescapable level
geometry*. The lockdown is baked into the terrain, not scripted:

- **Pit trap** - the approach drops the player into a pit; the
  boss fight happens at its floor. On boss death a platform
  reveals/rises out of the pit (moving-platform reuse) giving the
  exit path back up.
- **Destructible wall** - a breakable wall blocks the exit until
  the fight ends (boss death destroys it, or it is literally a
  wall the boss smashes).
- **Skull lock** (fits the cemetery theme) - entering the arena
  drops stacked skull tiles into the doorways, sealing both ends.
  Skull tiles already exist in the SASET cemetery set; implement
  as a `FallenWall` prop: a column of tiles that drops in with
  dust/impact SFX and becomes solid terrain.

The escape path should read as *earned*: it appears only after
the boss dies.

## Camera lock trigger

For rooms where geometry alone cannot seal the player (open-
ended entries, boss arenas mid-corridor):

- New LDtk entity `ArenaLock`: a rect region. When the player
  enters, the camera clamps to the region (override `limit_*` on
  the player camera), spawn-gated walls (e.g. skull lock) snap
  in, and backtracking stops working.
- Released when the region's boss (a `Boss` entity inside the
  same rect) dies: limits restore to level bounds, the skull wall
  breaks/the platform reveals, the exit opens.
- Implemented as a trigger zone in the generated scene (`Area2D`
  rect from the entity's `width`/`height` fields) - the trigger
  is generated, the arena dressing is authored in LDtk or tweaked
  in the wrapper scene.

## Authoring notes

- LDtk can place the arena geometry, `Boss` and `ArenaLock`
  entities, and any `FallenWall`/platform entities - the whole
  fight site lives in the level file.
- Boss behavior (attack patterns, phases) stays on the Godot
  side: `characters.json` anims + `enemy.gd`-derived boss scripts
  in the wrapper.
- Arena layout and boss patterns need human playtesting - the
  converter generates the skeleton, a designer finishes the room
  (see `docs/platformer/todo.md`).

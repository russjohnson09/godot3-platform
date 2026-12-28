# Animation <-> gameplay separation

Cross-cutting rule: **animations are presentation and never own
timing-critical logic.** Gameplay state flows one way - game -> anim.
Damage, i-frames, commit windows live in gameplay timers.

## Layers

1. **State machine -> anim name.** Gameplay tracks a logical state
   (idle/run/jump/fall/dash/attack); a mapper picks the animation each
   frame - `player.gd::_update_animation`. Game code never names
   frames, only states.
2. **Asset-facing anim table.** Strip files -> frame ranges/fps/loop
   live in `player_frames.gd::ANIMS`. Swapping art touches the table,
   never gameplay. `SpriteFrames` built in code (not `.tres`) so one
   table serves Player, viewer, and gallery.
3. **Frame-keyed events** (only accepted exception). Effects that must
   fire on a frame - projectile on the muzzle frame, hitbox open
   frames 2-4 - belong in the ANIMS table as data
   (`"events": {frame: "method"}`), dispatched via
   `AnimatedSprite.frame_changed`/`animation_finished`. Upgrade path
   for per-frame hitboxes: `AnimationPlayer` call-method tracks.

## Why

- Action locks (`DASH_TIME`, `ATTACK_TIME` in `player.gd`) already
  follow this: gameplay timers override the anim choice, never the
  reverse.
- Enemy AI will read the same rules - enemy scripts emit state, the
  shared strip table decides frames.

## Sources

- Nystrom, *Game Programming Patterns* - State and Component chapters
  (gameprogrammingpatterns.com, free).
- Hunicke, LeBlanc & Zubek, *MDA: A Formal Approach to Game Design and
  Game Research* (AAAI 2004) - the Mechanics/Dynamics/Aesthetics
  layering this separation follows.
  https://users.cs.northwestern.edu/~hunicke/MDA.pdf
- Godot 3 docs - `AnimatedSprite` signals, `AnimationPlayer`
  call-method tracks; `AnimationTree` exists in 3.4+ but is weak -
  keep the manual state machine.

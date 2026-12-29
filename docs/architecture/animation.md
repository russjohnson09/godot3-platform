# Animation <-> gameplay separation

Cross-cutting rule: **animations are presentation and never own
timing-critical logic.** Gameplay state flows one way - game -> anim.
Damage, i-frames, commit windows live in gameplay timers.

## Layers

1. **State machine -> anim name.** Gameplay tracks a logical state
   (idle/run/jump/fall/dash/attack); a mapper picks the animation each
   frame - `player.gd::_update_animation`. Game code never names
   frames, only states.
2. **Asset-facing anim data.** Strip files -> frame ranges/fps/loop
   live in `assets/characters/characters.json` (loaded by
   `player_frames.gd`) - text data, not code, so characters/anims are
   edited without touching GDScript. Right fit for *these* packs
   because every anim is a uniform-cell strip and gameplay wants
   frame subsets (jump strip splits into jump/fall, crouch -> dash) -
   index arithmetic, diffable in git, swappable without the editor.
   A `.tres` SpriteFrames authored in the editor is the better
   tool when frames are hand-picked from irregular sheets (live
   preview, per-frame regions); sharing works the same via `preload`.
   Revisit if future art arrives as non-uniform sheets.
   Per-frame `axes` ({frame: Vector2}, MUGEN-style axis points)
   fine-tune registration in context - see `architecture/pivot.md`;
   authored in Modular Sprite Editor, regenerated into
   `characters.json` by `mse-to-characters.sh`.
3. **Frame-keyed events** (only accepted exception). Effects that must
   fire on a frame live in `characters.json` as data
   (`"events": {frame: "method"}`), dispatched on
   `AnimatedSprite.frame_changed` - hunter `fire_projectile` on the
   muzzle frame, hero `melee_contact` on the strike frame.
   Editable in `anim_editor.tscn` (E key on the target frame);
   names resolve via `has_method` at dispatch time - the editor
   warns on unknown methods but still saves them (validating
   against `player.gd`, the current dispatch target).
   Per-frame `hit`/`hurt` boxes (MUGEN Clsn1/Clsn2) live in the
   same file as geometry - char-level `{"default": rect}` plus
   per-anim/per-frame rects, `anim_boxes()` resolves the merge.
   Ownership boundary: **events are art data** - authored in MSE
   (`aframes[].events` by type name), regenerated into
   `characters.json` alongside the boxes and axes. Next tier if
   per-frame hitboxes get complex:
   `AnimationPlayer` call-method tracks.

## Anchoring / pivot

The layers only stay clean if transforms are **anim-agnostic** -
`flip_h`, `position`, and `rotation` must mean the same thing no
matter which strip is playing. The pivot convention is what makes
that true: every cell registers content to the same point, so the
anim table can swap strips without gameplay knowing the difference.
A biased anim breaks the abstraction (the game's `flip_h` produces a
slide, fixable only with per-anim offsets in gameplay - asset layout
leaking into the game layer). Frame events inherit the dependency
("spawn on the muzzle frame" assumes the muzzle sits where the pivot
convention puts it), and bottom-anchored feet are what let one
`CollisionShape2D` serve every anim.

`AnimatedSprite` is `centered` - flips and rotations pivot on the node
origin (sprite cell center). Feet are bottom-anchored inside each
cell. Per-frame content offsets measured against cell center:

- hunter: 0..+8px across anims - pose intent (rifle forward, lunges);
  acceptable.
- hero: ~-12px mean bias in the source canvas - fixed by re-stitching
  with a constant per-anim X shift (`local/recenter-hero.py`). Strips
  now measure ~0 mean; remaining spread is pose intent (attack
  wind-up/lunge, jump tuck).

Verify visually: `anim_viewer.tscn` draws the pivot crosshair + cell
outline on every preview; F flips, T spins. Concept + references:
`architecture/pivot.md`.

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

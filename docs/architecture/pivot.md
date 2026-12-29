# Sprite pivots and registration

Every sprite transform operates on a single point - the pivot.
Content is only drawn *relative to* it; `flip_h` mirrors across the
vertical line through it, `rotation` orbits around it, and `position`
places it. When flips or rotations look wrong, the fault is almost
always the relationship between drawn content and pivot - not the
transform itself.

## The name changes, the concept doesn't

- **pivot** - Unity's Sprite Editor exposes it as a draggable widget;
  per-sprite, can sit anywhere inside or outside the frame.
- **origin / anchor** - Godot's `Sprite`/`AnimatedSprite` compute it
  from `offset` + `centered`; engines generally call the point the
  node origin.
- **axis point** - MUGEN and fighting-game tooling assign every
  sprite an explicit X,Y axis; hitboxes/hurtboxes are stored as
  offsets from it, and the official docs warn that inconsistent axes
  make sprites visibly "jitter" between frames.
- **bone origin** - skeletal animation (Spine et al.) rotates, scales,
  and shears around each bone's origin; a badly placed bone origin is
  the 2D-rig equivalent of our off-center flip problem. Context only -
  we do not rig: Godot 3 has `Skeleton2D`/`Bone2D`/weighted `Polygon2D`
  (2D IK is a Godot 4 feature), but CPU vertex deformation costs more
  than an `AnimatedSprite` blit on the Pi 3B and non-integer vertices
  smear pixel art. Pixel-art rigging only makes sense as rigid
  segments, and our sprite count does not justify it.

## Rules for this project

- **Registration lives in the asset.** Cell content is positioned so
  each anim's *mean* content-center lands near the cell center -
  enforce it at strip-stitch time (`scripts/gen-player-assets.py`),
  not with runtime offsets a flip would fight.
- **Pose intent vs bias.** Per-frame spread around the mean is the
  artist's motion (lunges, weapon reach) - fine. A whole-anim bias
  (hero: ~-12px) is a defect: flips slide ~2x the bias, rotations
  orbit. Recenter biased strips before use.
- **Verify visually.** `anim_viewer.tscn` (test-lab 5) draws a pivot
  crosshair + cell outline per preview; `F` flips, `T` spins at
  120 deg/s. Spinning content should rotate *in place* on the
  crosshair - orbiting means off-center.
- **Per-frame axes** (MUGEN model) handle the third case: correct
  registration, but a single frame reads wrong in context (hero
  attack frame 0 winds back -12px = the hero steps back, not just
  the sword). The saved data is the MUGEN concept: an axis = the
  point in the cell, px from top-left, that lands on the sprite
  origin. Default axis is feet-bottom-center `(cell_w/2, cell_h)` -
  MUGEN's standing-frame convention ("at the very bottom, middle").
  Anim entries carry optional `axes` `{frame: Vector2}`; runtime
  converts axis -> `sprite.offset` (`cell_center - axis`), applied
  on `frame_changed` and mirrored by facing on `flip_h` (same as
  MUGEN's facing-relative element offsets). Table defaults live in
  `characters.json`; `assets/characters/anim_offsets.json`
  overrides them. Tune in `anim_editor.tscn` (test-lab 8): ,/. anim,
  space frame, arrows nudge, W saves. Offsets are the layer between
  stitch-time recentering (fixes whole-anim bias) and art edits
  (fixes bad poses) - keep them small; a large offset usually means
  the strip or the art needs rework instead.
- **Per-sprite axes** (MUGEN-style, axis stored per frame) are only
  needed if we adopt irregular-frame sheets - that is the `.tres`
  SpriteFrames path in `architecture/animation.md`.
- **A rotation hinge other than the axis** (e.g. spin around the
  torso, not the feet) is data too: a named `control_point` on the
  frame in `characters.mse.json` (`ptype_*` + `role`, same pattern
  as `muzzle` - see `tooling/mse.md`). Runtime picks the point by
  role; the axis stays the default.

## Sources

- MUGEN Tutorial 1, "axis" section - per-sprite axis, jitter warning:
  https://elecbyte.com/mugendocs/tutorial1.html
- MUGEN sprite standard - axis conventions (feet / midsection / head):
  https://network.mugenguild.com/justnopoint/1.0docs/spr.html
- Unity Sprite Editor - pivot as "coordinate origin and main anchor
  point": https://docs.unity3d.com/Manual/SpriteEditor.html
- Spine User Guide, Bones - rotation/scale around bone origins:
  https://en.esotericsoftware.com/spine-bones
- Godot 3.6 `Sprite` class - `offset` / `centered` properties:
  https://docs.godotengine.org/en/3.6/classes/class_sprite.html

## See also

- `architecture/animation.md` - anchoring measurements (hunter vs
  hero offsets) and the anim/gameplay split

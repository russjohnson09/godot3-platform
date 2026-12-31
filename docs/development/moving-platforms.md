# Moving platforms (Godot 3.x)

`scenes/moving_platform.tscn` is a **StaticBody2D** whose script moves
it by `position` and reports its motion through
`constant_linear_velocity`. Ping-pong between the placed position and
`position + offset` via the `offset` / `speed` / `wait` exports.

## "Static" does not mean "cannot move"

The name misleads: in Godot physics a static body is one the
*simulation* does not move - no forces, infinite mass, free while
idle. Its transform may still be changed by script, and the class
docs list "Platforms (including moving platforms)" as an intended
use. A script-moved static body is *teleported*: it does not push
bodies on its path, which is exactly what `constant_linear_velocity`
is for - it makes the body impart motion to whatever touches it, as
if it were moving. We set it every physics frame to the actual
travel velocity (0 while waiting at an end).

## Why not the alternatives

- **KinematicBody2D + `move_and_slide` fails**: the platform's own
  move treats a standing rider as a ceiling and stalls mid-travel.
  Reproduced headless; `collision_mask = 0` does not save it - a
  kinematic body carrying riders must not drive itself through them.
- **AnimatableBody2D does not exist in Godot 3.x** - it is the Godot
  4 answer to this exact problem. Do not copy 4.x platform tutorials.
- **RigidBody2D** is wrong: the path is scripted, not simulated.

## Carry mechanics

- While the rider's `move_and_slide` reports it on the floor, the
  engine applies the platform's velocity as a separate motion step
  (fixed in 3.x by PR #50166 - it is not just added into the body
  velocity). Works in every direction; no rider-side code needed.
- On *leaving* a platform (walk-off, jump, platform drops away),
  `KinematicBody2D.moving_platform_apply_velocity_on_leave` controls
  whether the last platform velocity is inherited. Default `ALWAYS`
  keeps it - jumping off a rising platform jumps higher, off a
  falling one lower. `UPWARD_ONLY` preserves full jump height when
  descending. Ours is default.
- Momentum on leaving: the engine's one-shot on-leave velocity is
  not enough because `player.gd` reassigns `velocity.x` from run
  input every frame. The player keeps the last floor velocity as an
  airborne *carry* added to each move until landing - jumping off a
  fast platform follows it rather than jumping "off" it. Vertical
  carry persists through `velocity.y` accumulation.

## Conventions

- World collision layer, mask 0 - the scripted path collides with
  nothing; platforms may cross each other and level geometry.
- `wait` pauses at each end; the platform also idles at its start
  point for `wait` before the first launch - a hop-on window for
  fast platforms. `speed` is px/s along the full span.
- `test/test_moving_platform.gd` covers the carry mechanics.

## Sources

- [Class ref: StaticBody2D (3.6)](https://docs.godotengine.org/en/3.6/classes/class_staticbody2d.html) -
  "transformation can still be updated manually", moving platforms +
  conveyor belts as example uses, `constant_linear_velocity` semantics.
- [godotengine/godot#33593](https://github.com/godotengine/godot/issues/33593) -
  the "static bodies can't be used for moving platforms" question,
  closed: `constant_linear_velocity` + script motion is a supported path.
- [godotengine/godot#50166](https://github.com/godotengine/godot/pull/50166) -
  the 3.x fix for 2D moving-platform carry (platform motion applied
  as its own step, also on walls).
- [KidsCanCode: Moving Platforms (3.x)](https://kidscancode.org/godot_recipes/3.x/2d/moving_platforms/) -
  the alternative idiom: KinematicBody2D + AnimationPlayer +
  `move_and_slide_with_snap`. Viable, but animation-driven and heavier
  than the constant-velocity approach for simple ping-pong paths.

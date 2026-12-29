# Moving platforms (Godot 3.x)

`scenes/moving_platform.tscn` is a **StaticBody2D** whose script moves
it by `position` and reports its motion through
`constant_linear_velocity`. Ping-pong between the placed position and
`position + offset` via the `offset` / `speed` / `wait` exports.

## Why this shape

- **KinematicBody2D + `move_and_slide` fails**: the platform's own
  move treats a standing rider as a ceiling and stalls mid-travel.
  Reproduced headless; `collision_mask = 0` does not save it - a
  kinematic body carrying riders must not drive itself through them.
- **AnimatableBody2D does not exist in Godot 3.x** - it is the Godot
  4 answer to this exact problem. Do not copy 4.x platform tutorials.
- **RigidBody2D** is wrong: the path is scripted, not simulated.
- **StaticBody2D + `constant_linear_velocity` is the 3.x idiom**: the
  property exists for conveyors/platforms - a rider's `move_and_slide`
  reads it as floor velocity and is carried automatically, and since
  the platform moves by `position` it is never blocked by anything.

## Conventions

- World collision layer, mask 0 - the scripted path collides with
  nothing; platforms may cross each other and level geometry.
- Riders get carried in every direction - up, down, and diagonally -
  through the same floor-velocity path; no rider-side code.
- `wait` pauses at each end; `speed` is px/s along the full span.
- `test/test_moving_platform.gd` covers the carry mechanics.

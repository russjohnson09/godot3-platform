# Pong via Godot physics

**The idiomatic path: physics server does the math, GDScript scripts
the rules.**

## Architecture

```
scenes/pong_phys.tscn
  Ball     KinematicBody2D (8x8) - root script calls
           move_and_collide() each physics frame
  Paddles  KinematicBody2D (8x18) - position.y driven by input (P1)
           or AI (P2), clamped to the court; centered positions
  Walls    StaticBody2D top/bottom - vel.bounce(collision.normal)
  Goals    Area2D left/right - body_entered -> score + serve reset
scenes/pong_phys.gd
  ALL logic in one file: phase machine (SERVE/PLAY/WIN), paddle
  motion, ball motion + contact dispatch, score, SFX, AI
scenes/pong_shared.gd
  constants + serve_velocity()/paddle_bounce() shared rules
```

- Collision detection is the engine's (`move_and_collide` swept
  motion); the paddle *bounce rule* is ours - `vel.bounce(n)` on a
  flat paddle face would always reflect symmetrically, so a paddle
  contact recomputes velocity from hit offset like the sim does.
- Bounce direction is decided by WHICH paddle (left=+x, right=-x),
  not `sign(vel.x)` - a test caught a ball accelerating through the
  paddle when the sign was reused.
- `WorldBoundaryShape2D` doesn't exist in 3.x - plain wide
  RectangleShape2Ds above/below the court do the same job.
- Serve angle parity = `score_total % 2` (sim.rs convention), not a
  serve counter.

## What it buys / costs

- **Buys**: least code, no toolchain, everything debuggable in the
  editor (collision shapes visible, physics inspector); the pattern
  the rest of the project already uses.
- **Costs**: logic is welded to engine APIs and GDScript - no reuse
  outside Godot, no headless sim testing without the engine, and
  behavior inherits physics-server quirks (tunneling at high ball
  speed needs `collision/safe_margin` awareness).

# Pong via Godot physics

**The idiomatic path: physics server does the math, GDScript scripts
the rules.**

## Architecture

```
pong_physics.tscn
  Ball     KinematicBody2D - move_and_collide() each physics frame,
           velocity reflected on contact; paddle-hit angle derived
           from contact offset vs paddle center
  Paddles  KinematicBody2D - position driven by input (P1) or AI (P2),
           clamped to the court
  Walls    StaticBody2D top/bottom
  Goals    Area2D left/right, body_entered -> score + serve reset
pong_physics.gd
  score, serve timer, SFX on collision/score signals
```

- Collision detection and the reflection math are the engine's; the
  script only decides velocity changes and score rules.
- `move_and_collide` returns the collision normal - `vel.bounce(n)`
  gives the physical reflection; paddle angle control overrides the
  y-component from hit offset (design.md).

## What it buys / costs

- **Buys**: least code, no toolchain, everything debuggable in the
  editor (collision shapes visible, physics inspector); the pattern
  the rest of the project already uses.
- **Costs**: logic is welded to engine APIs and GDScript - no reuse
  outside Godot, no headless sim testing without the engine, and
  behavior inherits physics-server quirks (tunneling at high ball
  speed needs `collision/safe_margin` awareness).

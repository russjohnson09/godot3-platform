# Pong

A deliberately small game built twice, to compare two ways of owning
game state:

| Implementation | Where the simulation lives | Doc |
|---|---|---|
| `extension` | GDNative Rust library (hand-rolled FFI, no deps) - Godot renders + forwards input only | `extension-sim.md` |
| `physics` | Godot physics server (`KinematicBody2D`, `move_and_collide`) | `engine-physics.md` |

- `design.md` - shared rules, controls, and presentation (identical for
  both; that is what makes the comparison meaningful)
- `comparison.md` - what we are measuring and how

Assets are already sourced: sprites in `godot/assets/pong/`, score fonts
`score-{red,blue}.fnt`, SFX `audio/sfx/pong/` - see `../assets/manifest.md`.

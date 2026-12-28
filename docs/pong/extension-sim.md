# Pong via GDNative extension

**All game state and movement logic lives in a C library. Godot owns
rendering, input capture, and audio - nothing else.**

## Architecture

```
scripts/pong_sim.c            pure C, no Godot headers in the sim core
  state: ball/paddle positions + velocities, scores, serve timer
  pong_step(state*, input_mask, dt) -> event flags
                                   (paddle hit, wall hit, score l/r)
godot/gdnative/pong_sim_nativescript.c   thin GDNative binding
  exposes: create(), step(input:int, dt:float), positions, score
godot/pong.tscn + pong.gd     view layer only
  each _physics_process: read input -> sim.step() -> move sprites
                       -> play SFX for returned event flags
```

- The sim core is deliberately engine-free plain C - it could be unit
  tested or reused without Godot. The GDNative binding is the only
  Godot-aware file.
- Events come back as bitflags so audio stays engine-side (the sim
  must not know what a WAV is).
- Determinism: sim uses fixed dt passed in; no wall-clock reads.

## Build

- `scripts/build-pong-sim.sh` compiles `pong_sim.c` +
  nativescript shim -> `godot/gdnative/bin/pong_sim.{dll,so}`
  per platform (gcc; Pi target needs `aarch64-linux-gnu-gcc` or
  build on-device).
- `godot/gdnative/pong_sim.gdnlib` maps library names per OS/arch;
  `pong_sim.gdns` is the NativeScript the scene references.
- godot_headers is fetched once into `godot/gdnative/godot_headers/`
  (gitignored, pinned tag).

## What it buys / costs

- **Buys**: game logic is portable C - testable without the engine,
  reusable in other engines, immune to GDScript surprises; state is
  inspectable as a plain struct.
- **Costs**: a C toolchain per target, the GDNative API surface
  (3.x `godot_headers`, *not* Godot 4 GDExtension), marshalling code
  per exposed method, and a second debugger when something is wrong.

# Pong via GDNative extension (Rust)

**All game state and movement logic lives in Rust. Godot owns
rendering, input capture, and audio - nothing else.**

Binding: the `gdnative` crate (Godot 3.x native interface) - NOT
`gdext`, which is Godot 4 only. Pinned in Cargo.toml.

## Architecture

```
rust/pong-sim/
  src/sim.rs    pure Rust, zero godot deps - ball/paddle positions +
                velocities, scores, serve timer;
                step(input_mask, dt) -> event bitflags
                (paddle hit, wall hit, score l/r)
                cargo test exercises this without any engine
  src/godot.rs  #[derive(NativeClass)] wrapper exposing:
                step(input:int, dt:float), positions, score
godot/scenes/pong_ext.tscn + pong_ext.gd   view layer only
  each _physics_process: read input -> sim.step() -> move sprites
                         -> play SFX for returned event flags
godot/gdnative/pong_sim.gdnlib   lib path per OS/arch
godot/gdnative/pong_sim.gdns     NativeScript the scene references
```

- `sim.rs` knows nothing about Godot - the `NativeClass` wrapper in
  `godot.rs` is the only engine-aware file. Same separation the C
  design had, kept deliberately so the sim is a plain rust lib.
- Events come back as bitflags so audio stays engine-side (the sim
  must not know what a WAV is).
- Determinism: sim uses the dt passed in; no wall-clock reads.

## Build

- `scripts/build-pong-sim.sh` -> `cargo build --release` ->
  `target/<triple>/release/libpong_sim.{so,dll}` copied into
  `godot/gdnative/bin/`.
- Dev targets: `x86_64-pc-windows-msvc` (this machine),
  `x86_64-unknown-linux-gnu`; Pi needs
  `rustup target add aarch64-unknown-linux-gnu` + an aarch64 linker,
  or build on-device.
- `gdnative` API == Godot 3.x `godot_headers` ABI under the hood.

## What it buys / costs

- **Buys**: `cargo test` on the sim with no engine running; memory
  safety without GC; game logic reusable in anything that can call
  Rust; state inspectable as a plain struct.
- **Costs**: cargo + per-target toolchain, the `gdnative` crate's
  macro layer (`godot_init!`, `NativeClass` derive, method exports),
  and a second debugger when something is wrong. API deltas between
  godot-rust 3.x and 4.x docs are a known AI-bug source - verify
  against the pinned crate's own docs.

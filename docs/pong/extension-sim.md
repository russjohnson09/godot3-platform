# Pong via GDNative extension (Rust)

**All game state and movement logic lives in Rust. Godot owns
rendering, input capture, and audio - nothing else.**

Binding: **hand-rolled FFI** against `godot_headers` 3.6, zero crate
dependencies. The `gdnative` crate was tried first and abandoned -
`gdnative-sys 0.11.3`'s bundled bindgen emits an opaque stub on modern
toolchains (752 errors). Writing the ~150-line FFI layer directly
turned out smaller than fighting the crate.

If the sim ever needs richer Variant types (strings, dictionaries,
signals) or many more classes, the
[`godot-tetris`](https://github.com/russjohnson09/godot-tetris) repo
implements the working alternative: `rust/vendor/` holds patched
`gdnative-core`/`gdnative-sys` 0.11.3 copies that fix exactly that
bindgen bug (header typedef reorder + `const void * api_struct`,
null-args guard, and a `native_call_cb` allowlist — see its
`rust/vendor/README.md`). Pull those patches rather than re-deriving
them.

## Architecture

```
rust/pong-sim/
  src/sim.rs       pure Rust, zero godot deps - ball/paddle positions +
                   velocities, scores, serve timer;
                   step(input_mask, dt) -> event bitflags
                   (paddle hit, wall hit, score l/r, win)
                   cargo test exercises this without any engine
  godot_headers/   vendored from github.com/godotengine/godot_headers
                   branch 3.6 (gdnative/ + nativescript/ headers)
  src/core_api.rs  GENERATED from gdnative_api_struct.gen.h - the core
                   api struct as ~744 `usize` fn-pointer slots, so
                   offsets are correct by construction; only the slots
                   we call are named (variant_new_int/real, as_int/real,
                   variant_destroy)
  src/godot.rs     gdnative_init/terminate/nativescript_init + class
                   registration. godot_variant is opaque (24 bytes) -
                   built only through core-api fn pointers. Class
                   PongSim (base Reference) exposes 9 methods dispatched
                   by method_data tag: step, ball_x/y, paddle_left_y/
                   right_y, score, phase, set_ai, reset
godot/scenes/pong_ext.tscn + pong_ext.gd   view layer only
  each _physics_process: read input -> sim.step() -> move sprites
                         -> play SFX for returned event flags
godot/gdnative/pong_sim.gdnlib   INI-format: [entry] keys are dot-
                                 separated OS.has_feature() tags
                                 (Windows.64/X11.64/FRT.64/arm64.64)
godot/gdnative/pong_sim.gdns     NativeScript the scene references
```

- `sim.rs` knows nothing about Godot - `godot.rs` is the only
  engine-aware file. The sim is a plain rust lib.
- Events come back as bitflags so audio stays engine-side (the sim
  must not know what a WAV is).
- Determinism: sim uses the dt passed in; no wall-clock reads.
- `.fnt` BitmapFonts cannot be `[ext_resource]`s in a tscn (scene
  parser finds no loader); the script `load()`s them and applies via
  `add_font_override`.

## Build

- `scripts/build-sims.sh [triple...]` builds every sim crate for the
  host plus any extra triples — the one command for local use and CI.
  Per-crate wrappers `scripts/build-{pong,pacman}-sim.sh` do
  `cargo build --release` and copy
  `target/<triple>/release/*_sim.{so,dll}` into `godot/gdnative/bin/`.
- Dev targets: `x86_64-pc-windows-msvc` (this machine),
  `x86_64-unknown-linux-gnu`; Pi needs
  `rustup target add aarch64-unknown-linux-gnu` + an aarch64 linker,
  or build on-device.
- `gdnative` API == Godot 3.x `godot_headers` ABI under the hood;
  we now call it directly rather than via the crate.

## What it buys / costs

- **Buys**: `cargo test` on the sim with no engine running; memory
  safety without GC; game logic reusable in anything that can call
  Rust; state inspectable as a plain struct. No dependency on the
  stale `gdnative` crate at all.
- **Costs**: cargo + per-target toolchain; the FFI layer is manual
  (a buggy struct offset or calling convention = immediate crash -
  `core_api.rs` being generated from the real header is the safety
  net); a second debugger when something is wrong.

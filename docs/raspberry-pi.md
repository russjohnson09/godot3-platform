# Raspberry Pi 3B

The Pi is the lowest-powered target and drives several project decisions.

## Hardware constraints

- Quad-core Cortex-A53 @ 1.2 GHz, 1 GB RAM (shared with GPU)
- VideoCore IV GPU: **GLES2 only** — no GLES3/Vulkan. Project renderer is `GLES2` for this reason.
- No hardware S3TC texture decompression. Pi export preset enables `etc` (ETC1), which the VC4 supports natively.
- Keep draw calls, texture sizes, and per-frame script work small.

## OS: Raspberry Pi OS Lite (64-bit)

Lite has **no display server**. The stock `Linux/X11` arm64 template requires X11, which we want to avoid installing.

**Decision: use [FRT](https://github.com/efornara/frt)** — custom Godot 3.x export templates that render directly via KMS/DRM (or SDL2), no X stack needed.

Consequences:

- FRT binaries must be compiled/downloaded separately — they are not part of the official template `.tpz`.
- Once available, point the `Raspberry Pi` preset's `custom_template/release` (and `debug`) at the FRT binary.
- `binary_format/architecture` stays `arm64`.

## Interim state

The `Raspberry Pi` preset currently exports a stock X11 arm64 build (`builds/rpi/godot3-platform.arm64`), which runs on a Pi with X installed. Switch the preset's custom templates to FRT binaries when they're built.

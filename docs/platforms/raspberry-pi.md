# Raspberry Pi 3B

The Pi is the lowest-powered target and drives several project decisions.

## Hardware constraints

- Quad-core Cortex-A53 @ 1.2 GHz, 1 GB RAM (shared with GPU)
- VideoCore IV GPU: **GLES2 only** - no GLES3/Vulkan. Project renderer is `GLES2` for this reason.
- No hardware S3TC texture decompression. Pi export preset enables `etc` (ETC1), which the VC4 supports natively.
- Keep draw calls, texture sizes, and per-frame script work small.

## OS: Raspberry Pi OS Lite (64-bit)

Lite has **no display server**. The stock `Linux/X11` arm64 template requires X11, which we want to avoid installing.

**Decision: use [FRT](https://github.com/efornara/frt)** - custom Godot 3.x export templates that render via SDL2 on KMS/DRM, no X stack needed.

## Current state

- Templates are downloaded by `./scripts/fetch-frt.sh` into `templates/frt/` (gitignored) - FRT `3.6.3-1-trixie` arm64, matching Debian trixie's glibc 2.41.
- The `Raspberry Pi` preset's `custom_template/release` + `debug` point at those binaries, so `builds/rpi/godot3-platform.arm64` **is** the FRT template - verified running on a Pi 3B over KMS/DRM (`OpenGL ES 2.0 Renderer: VC4 V3D 2.1`).
- Run on the Pi: `cd godot/builds/rpi && ./godot3-platform.arm64` (pck is picked up by name). `FRT_EXIT_SHORTCUT` (`none|shift-enter|win-q|esc`) enables a quit key - **default is `none`**, i.e. no quit shortcut. On this Pi it's set to `shift-enter` in `~/.profile`, so quit with `Shift+Enter` - or `Q`, the in-game `quit` input action (`get_tree().quit()`).
- Needs `video`, `render` and `input` group membership and no display server running.
- Pi-specific scenes live in `scenes/` - e.g. `raspberry_pi_startup.tscn`, a boot menu that launches external programs (`retroarch`, ...). Run it directly: `./godot3-platform.arm64 "res://scenes/raspberry_pi_startup.tscn"`.
- `build-pi.sh` also builds `rust/pong-sim` via cargo when available (rustup on the Pi), staging `libpong_sim_arm64.so` into `godot/gdnative/bin/` before the export packs it - without it the `Pong (extension)` boot-menu entry fails at `PongSim.new()`. Non-fatal; `Pong (physics)` is pure GDScript.
- Export `include_filter` covers `*.fnt,*.gdns,*.gdnlib,*.dll,*.so` - none are `.import`ed resources, so all_resources mode would skip them otherwise.

## Playtest logging

`./scripts/pi-playtest.sh [--no-build]` builds the Pi export, runs the
game, and records the session to `godot/builds/playtest-logs/`
(gitignored). The log captures game stdout/stderr plus two perf
streams: `perf[engine]` (fps + static memory every 5s, enabled via
`PLAYTEST_PERF` read by the `Pi` autoload) and `perf[os]` (process
cpu%/mem%, SoC temp, throttle flags every 2s via `vcgencmd`). Quit
the game normally and a summary footer is appended. Watch for
`throttled=0x50005` (thermal/undervoltage bits) next to fps dips.

## Gotchas

- The GLES2 setting Godot 3 actually reads is `rendering/quality/driver/driver_name` - the similar-looking `rendering/driver/driver_name` is ignored and silently falls back to GLES3, which fails on the VC4 (`SDL_CreateWindow failed: Can't window GBM/EGL surfaces on window creation`).
- **Fullscreen is required for correct letterboxing.** FRT creates the SDL window at the project size (240x160); under KMSDRM SDL then mode-switches the display to the *closest* real mode (e.g. 1600x1200). The `Pi` autoload calls `OS.set_window_fullscreen(true)` on FRT builds, which makes SDL use the native desktop mode - after which `stretch/mode=viewport` + `stretch/aspect=keep` computes proper black-bar margins (e.g. 2048x1152 -> 1728x1152 image + ~160px pillarbox per side).
- On Lite, exporting needs `xvfb-run godot --no-window ...` - the official editor binary requires X even for `--no-window` exports.

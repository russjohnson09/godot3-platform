# Builds

`./scripts/build-all.sh` exports every preset and verifies each
artifact's type and architecture:

| Preset | Output | Verified as |
|---|---|---|
| Windows Desktop | `builds/windows/*.exe` + `.pck` | PE32+ x86-64 |
| Linux/X11 | `builds/linux/*.x86_64` + `.pck` | ELF x86-64 |
| Raspberry Pi | `builds/rpi/*.arm64` + `.pck` | ELF aarch64 |
| Android | `builds/android/*.apk` | signed zip |

The `Raspberry Pi` build is an **FRT** (KMS/DRM) binary, not X11 - run
`./scripts/fetch-frt.sh` first to fetch the templates it embeds.
See `platforms/raspberry-pi.md`.

Android is **debug**-signed by default. For a release APK: run
`scripts/create-release-keystore.sh`, set the preset's
`keystore/release*` fields (release/user/password), then
`ANDROID_EXPORT_MODE=--export ./scripts/build-all.sh`.

Single preset, manual:
`godot --no-window --path godot --export "<preset name>" <output>`
(on a display-less system, prefix with `xvfb-run -a`)

Pi only: `./scripts/build-pi.sh` - same verify as build-all but just
the `Raspberry Pi` preset.

## Web (HTML5)

The `HTML5` preset uses the **GDNative** export type, so the rust sim
ships as a wasm side module. Requires emsdk **3.1.39** (the version
the official 3.6 templates were built with) and rustc **1.75** (the
LLVM-17 era matching that emsdk's wasm-opt — newer rustc emits
linker flags the old wasm-opt rejects):

    git clone https://github.com/emscripten-core/emsdk.git
    ./emsdk install 3.1.39 && ./emsdk activate 3.1.39
    source ./emsdk_env.sh
    embuilder build libc --pic   # populate the SIDE_MODULE sysroot
    rustup toolchain install 1.75.0 --target wasm32-unknown-emscripten

Then:

    ./scripts/build-pacman-sim.sh wasm32-unknown-emscripten
    godot --no-window --path godot --export "HTML5" builds/web/index.html

The output (`index.html` + `index.js` + `index.wasm` +
`index.side.wasm` + `index.pck` + `libpacman_sim_web.so`) is fully
static - serve over HTTP (wasm can't load from file://), e.g.
`python -m http.server` for local testing. Not part of
`build-all.sh`; emsdk isn't a general build dependency.

The side module must ship with a **`.so` name**, not `.wasm`: the
export template's `locateFile` rewrites every `*.wasm` path to
`index.wasm`, so a `.wasm`-named lib would fetch the engine binary
and dlsym would fail to find `godot_gdnative_init`. See
`wasm-gdnative.md` for the full debugging history.

Also: the export path argument is **project-relative**
(`builds/web/index.html`, not `godot/builds/web/index.html`) and the
output directory must already exist, or the export fails silently.
Keep a `.gdignore` file in `godot/builds/` (untracked) so re-exporting
doesn't reimport exported PNGs/wasm as project resources.

CI: not part of `build-all.sh` (emsdk isn't a general build
dependency) — the **`Web Build` workflow** (`.github/workflows/web.yml`)
runs it on manual `workflow_dispatch` and uploads
`godot3-platform-web`.

## Windows installer

`./scripts/build-windows-installer.sh` packages the Windows export
(`exe` + `pck` + `CREDITS.txt`) into
`builds/windows/godot3-platform-setup.exe` via **NSIS**
(`installer/godot3-platform.nsi`). Requires `makensis` on PATH -
`apt-get install nsis` on Linux, nsis.sourceforge.io on Windows.

Per-user install to `%LOCALAPPDATA%\Programs\godot3-platform` (no UAC
prompt), Start Menu shortcut, uninstaller + Add/Remove Programs entry.
`INSTALLER_VERSION` env sets the reported version (default `dev`).

## Linux installer

`./scripts/build-linux-installer.sh` packages the Linux export
(`x86_64` + `pck` + `CREDITS.txt`) into
`builds/linux/godot3-platform-installer.run` - a self-extracting shell
archive (header `installer/godot3-platform-linux-installer.sh` + tar.gz
payload, no external tools).

Run it to install to `~/.local/share/godot3-platform` plus a launcher
symlink in `~/.local/bin` and a `.desktop` entry, then delete the .run.
Flags: `--dir PATH` custom install dir, `--uninstall` removes it.
Update by running a newer installer; save data under
`~/.local/share/godot/app_userdata/` is untouched.

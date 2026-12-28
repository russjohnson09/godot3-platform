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

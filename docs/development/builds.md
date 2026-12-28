# Builds

`./scripts/build-all.sh` exports every preset and verifies each
artifact's type and architecture:

| Preset | Output | Verified as |
|---|---|---|
| Windows Desktop | `builds/windows/*.exe` + `.pck` | PE32+ x86-64 |
| Linux/X11 | `builds/linux/*.x86_64` + `.pck` | ELF x86-64 |
| Raspberry Pi | `builds/rpi/*.arm64` + `.pck` | ELF aarch64 |
| Android | `builds/android/*.apk` | signed zip |

The `Raspberry Pi` build is an **FRT** (KMS/DRM) binary, not X11 — run
`./scripts/fetch-frt.sh` first to fetch the templates it embeds.
See `platforms/raspberry-pi.md`.

Android is **debug**-signed until the release keystore is configured
(`scripts/create-release-keystore.sh`, then switch `--export-debug` →
`--export` in the script).

Single preset, manual:
`godot --no-window --path godot --export "<preset name>" <output>`
(on a display-less system, prefix with `xvfb-run -a`)

Pi only: `./scripts/build-pi.sh` — same verify as build-all but just
the `Raspberry Pi` preset.

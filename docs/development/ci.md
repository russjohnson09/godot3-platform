# CI (GitHub Actions)

`.github/workflows/build.yml` runs on every push, PR, and manual dispatch.
`.github/workflows/rust-tools.yml` builds `rust/tools` on PRs and pushes
to `main` that touch it (windows-latest + ubuntu-latest, debug + release);
`rust/pi-tools` is aarch64-only and not built in CI yet. Its `regen` job
also reruns `mse-to-characters.sh` and fails if the checked-in
`characters.json` is stale (MSE project edited, script not run).

## Jobs

- **Tests (GUT)** - Godot 3.6.3 editor binary under `xvfb` (the headless
  build doesn't dispatch `Input.parse_input_event` events, which breaks
  input-simulation tests), one editor import pass (`.import/` isn't
  committed; the 3.x editor ignores `-q` so the step runs under `timeout`
  and accepts exit 124), a generated-artifact check
  (`scripts/ldtk-to-level.sh` + `git diff --exit-code` on
  `scenes/ldtk_generated/` - fails on stale converter output), then
  `xvfb-run -a ./scripts/run-tests.sh`.
- **Export all presets** - Godot 3.6.3 editor + official export templates
  (`~/.local/share/godot/templates/3.6.3.stable`), `scripts/fetch-frt.sh`
  for the Pi template, then `./scripts/build-all.sh`. The editor binary
  needs X even for `--no-window`, so exports go through `xvfb-run`
  (build-all.sh wraps it automatically).

Each `godot/builds/<platform>/` dir uploads as a `godot3-platform-<platform>`
artifact (binary + `.pck` sidecar, logs excluded). The Windows NSIS
installer (`builds/windows/godot3-platform-setup.exe`) uploads as
`godot3-platform-windows-installer`; the self-extracting Linux
installer (`builds/linux/godot3-platform-installer.run`) uploads as
`godot3-platform-linux-installer`.

## Android

CI writes `export/android/android_sdk_path` into
`~/.config/godot/editor_settings-3.tres` (the runner's preinstalled SDK at
`$ANDROID_SDK_ROOT`) and generates a throwaway `~/.android/debug.keystore`.

The repo secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, and
`ANDROID_KEY_PASSWORD` are **required**: the workflow decodes the release
keystore to `keystores/release.keystore`, patches the preset's
`keystore/release*` fields, and exports with `--export` - a
**release-signed APK**. If any of the three is missing the job fails; a
debug-signed APK should never pass for a release. The local keystore is
made by `scripts/create-release-keystore.sh`; re-upload all three secrets
if it is ever regenerated.

## Version pinning

`GODOT_VERSION` at the top of the workflow controls the editor, export
templates, and test binary. It matches the FRT pin in
`scripts/fetch-frt.sh` (3.6.3 -> `frt_3.6.3-1-trixie`); bump both together.

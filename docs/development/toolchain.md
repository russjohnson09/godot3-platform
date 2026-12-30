# Toolchain versions

Single source for the pinned tool/extension versions. Bump entries
**together** - see "coupling" below. Link each tool's project or release
page (see `AGENTS.md` documentation conventions).

| Component | Version | Pin / verification |
|---|---|---|
| Godot editor | 3.6.x stable (CI: **3.6.3.stable**) | [godotengine/godot releases](https://github.com/godotengine/godot/releases) - `docs/development/ci.md`; local `godot` on PATH |
| Export templates | official **3.6.3.stable** | bundled in the [3.6.3-stable release](https://github.com/godotengine/godot/releases/tag/3.6.3-stable) (`Godot_v3.6.3-stable_export_templates.tpz`); `godot/export_presets.cfg`; CI installs to `~/.local/share/godot/templates/3.6.3.stable` |
| FRT (Pi template) | **3.6.3-1-trixie** arm64 | `VERSION` in `scripts/fetch-frt.sh`, fetched from [efornara/frt releases](https://github.com/efornara/frt/releases) -> `templates/frt/` (gitignored) |
| GUT (test addon) | **7.4.3** | [bitwes/Gut](https://github.com/bitwes/Gut) ([releases](https://github.com/bitwes/Gut/releases)), vendored at `godot/addons/gut/` - see `docs/testing/gut.md` |
| Modular Sprite Editor | **0.12.1** | [leissler/modular-sprite-editor releases](https://github.com/leissler/modular-sprite-editor/releases) (`ModularSpriteEditor-windows.zip`) -> `local/mse/` (gitignored) - see `docs/tooling/mse.md` |
| LDtk | **1.5.3** (JSON schema `1.5.3`) | `winget install deepnight.LDtk` or [deepnight/ldtk releases](https://github.com/deepnight/ldtk/releases) -> `%LOCALAPPDATA%\Programs\ldtk\` - see `docs/tooling/ldtk.md` |
| Python | **3.13.x** (dev machine; any modern 3.x works) | `python`/`python3` on PATH, stdlib only - `local/` scratch, `python -m http.server`; new scripts default to Rust (`docs/development/conventions.md`) |

## Tool lookup (~/bin shims)

Tools are found on `PATH` via shims in `~/bin` (`C:\Users\russj\bin`) -
the same mechanism that puts `godot` on PATH. Each tool gets two files:

- `~/bin/<name>` - bash shim: `exec "<install-path>/<tool>.exe" "$@"`
- `~/bin/<name>.cmd` - cmd shim: `"<install-path>\<tool>.exe" %*`

`which <name>` / `where <name>` resolve the shim; the real install path
is the `exec` line inside it (needed for binary-level ops like
`mse-version.sh`, which must read the actual exe). Current shims:
`godot`, `godot-3`, `adb`, `mse`, `ldtk`.

## Coupling

- Editor version, official export templates, and the FRT pin move
  together - FRT releases track Godot 3.x patch releases.
- GUT 9.x is Godot 4-only; this project stays on the 7.4.x line while
  it remains on Godot 3.

## Extensions

- `godot/addons/gut` - the only editor addon (enabled in
  `project.godot`). Everything else is vanilla Godot 3.6 + GLES2.

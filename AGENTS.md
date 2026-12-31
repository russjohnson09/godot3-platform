# AGENTS.md

## Documentation conventions

- Keep doc files **short and single-topic**.
- Prefer many small, well-named files over few large ones.
- Group files by category in folders under `docs/` (e.g. `docs/platforms/`).
- `docs/README.md` is the index - update it when adding/moving docs.
- Link the project/release page for every pinned tool or extension (see `docs/development/toolchain.md`).
- ASCII only in code and documentation - no unicode punctuation (`->` not an arrow char, `x` not a multiplication sign, `-` not an em/en dash).
- TODO items (e.g. `docs/platformer/todo.md`): record the **original prompt** that asked for the work alongside the entry - whoever picks it up gets the user's words, not a paraphrase. Commit the entry immediately, and remove it when the work is complete.

## Project

- Godot **3.6** project in `godot/`, **GLES2** renderer (required by the Raspberry Pi 3B target).
- 2D pixel-art game at SNES 16-bit fidelity (Mega Man X reference) - see `docs/design/art-direction.md`.
- Audio: WAV SFX only for now - see `docs/design/audio.md`.
- Targets: Windows, Linux x86_64, Android, Raspberry Pi 3B (arm64, Pi OS Lite - no X11; uses FRT/KMS templates - see `docs/platforms/raspberry-pi.md`).
- Export presets are committed: `godot/export_presets.cfg` (official 3.6.stable templates; `Raspberry Pi` uses FRT binaries fetched via `scripts/fetch-frt.sh` -> `templates/frt/`).
- Headless export: `godot --no-window --path godot --export "<preset name>" <output>` (`--export-debug` for debug; prefix with `xvfb-run -a` on display-less systems).
- Release keystore: `scripts/create-release-keystore.sh` -> `keystores/` (gitignored, intentionally outside `godot/`).
- Tests: GUT 7.4.3, run `./scripts/run-tests.sh` - see `docs/testing/gut.md`. Capability/perf scenes live in `godot/scenes/tests/` - see `docs/testing/test-lab.md`.
- Verify exports: `./scripts/build-all.sh` - see `docs/development/builds.md`.
- CI: `.github/workflows/build.yml` (GUT tests + all four exports via reusable `export-all.yml`, pinned to Godot 3.6.3); `release.yml` tags + publishes a GitHub release on every `main` push - see `docs/development/ci.md`.
- Code style: typed GDScript, small scripts, short functions (~25 lines) - see `docs/development/conventions.md`.
- Git flow: feature branches off `main`, **squash merges only** into `main` - see `docs/development/git-flow.md`. Never commit to `main` unless explicitly told; if on `main`, branch first - commit and push often on feature branches. Rust: binding layer stays hand-rolled; sim/tool crates may take deps per `docs/development/git-flow.md` (tools target Windows+Linux; Pi tools get a separate cargo project).
- This is Godot **3.x** - do not use Godot 4 API names (e.g. `custom_minimum_size` -> Godot 3 is `rect_min_size`; unknown `.tscn` properties are silently ignored). Verify API/property names against the engine's own class reference: `godot --no-window --path godot --doctool <out_dir>` dumps the full 3.6 class docs as XML. For `.ldtk` files, verify field names against the pinned schema `docs/reference/ldtk-*.schema.json` (refresh via `scripts/fetch-ldtk-schema.sh`).
- Assets: when asked for assets, look up real packs online first (OpenGameArt etc.) - generating is the fallback, not the default. Commercial-use licenses only, every shipped file registered in `docs/assets/manifest.md` - see `docs/assets/licensing.md`. `local/` is reference-only, never commit it to `godot/`.
- Quality requirements follow the arc42 model (measurable scenarios) - see `docs/quality/goals.md`.

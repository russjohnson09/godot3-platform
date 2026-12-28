# AGENTS.md

## Documentation conventions

- Keep doc files **short and single-topic**.
- Prefer many small, well-named files over few large ones.
- Group files by category in folders under `docs/` (e.g. `docs/platforms/`).
- `docs/README.md` is the index — update it when adding/moving docs.

## Project

- Godot **3.6** project in `godot/`, **GLES2** renderer (required by the Raspberry Pi 3B target).
- 2D pixel-art game at SNES 16-bit fidelity (Mega Man X reference) — see `docs/design/art-direction.md`.
- Audio: WAV SFX only for now — see `docs/design/audio.md`.
- Targets: Windows, Linux x86_64, Android, Raspberry Pi 3B (arm64, Pi OS Lite — no X11; FRT/KMS templates planned).
- Export presets are committed: `godot/export_presets.cfg` (official 3.6.stable templates).
- Headless export: `godot --no-window --path godot --export "<preset name>" <output>` (`--export-debug` for debug).
- Release keystore: `scripts/create-release-keystore.sh` → `keystores/` (gitignored, intentionally outside `godot/`).
- Tests: GUT 7.4.3, run `./scripts/run-tests.sh` — see `docs/testing/gut.md`. Capability/perf scenes live in `godot/scenes/tests/` — see `docs/testing/test-lab.md`.
- Verify exports: `./scripts/build-all.sh` — see `docs/development/builds.md`.
- Code style: typed GDScript, small scripts, short functions (~25 lines) — see `docs/development/conventions.md`.
- Assets: commercial-use licenses only, every shipped file registered in `docs/assets/manifest.md` — see `docs/assets/licensing.md`. `local/` is reference-only, never commit it to `godot/`.
- Quality requirements follow the arc42 model (measurable scenarios) — see `docs/quality/goals.md`.

# Code conventions

## GDScript style

- Static typing everywhere: `var hp: int`, `func update() -> void`
- `snake_case` files/functions/vars; `PascalCase` for `class_name`
- Small, single-responsibility scripts - same rule as docs
- Keep functions short - extract a helper when one passes ~25 lines or mixes abstraction levels
- Delete dead code; don't comment it out

## Project layout (`godot/`)

| Dir | Contents |
|---|---|
| `scenes/` | `.tscn` files |
| `scripts/` | shared `.gd`; scene-specific scripts may sit beside their scene |
| `assets/` | committed art - commercial-use licensed only, registered in `docs/assets/manifest.md` |
| `audio/` | WAV SFX - same licensing/manifest rule as `assets/` |
| `test/` | GUT tests - `test_*.gd` mirroring the unit under test |
| `addons/` | vendored plugins (gut) |

## Repo scripts (`scripts/`)

- Default to Rust for new scripts in `scripts/` (typed GDScript
  headless is fine for engine-adjacent work). Python is fine for
  `local/` scratch and quick one-offs.
- Rust tool scripts target **Windows first, Linux second**;
  Pi-specific tooling gets its own cargo project (`rust/pi-tools/`).
  Tool crates may take small, well-aged deps - see
  `docs/development/git-flow.md` for the scoped crate rules.

## Rules

- New logic ships with a GUT test where testable - `./scripts/run-tests.sh`
- Verify releases with `./scripts/build-all.sh` before shipping

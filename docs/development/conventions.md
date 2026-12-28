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

## Rules

- New logic ships with a GUT test where testable - `./scripts/run-tests.sh`
- Verify releases with `./scripts/build-all.sh` before shipping
- Godot 3 property names: verify against the engine's own class reference when unsure - `godot --no-window --path godot --doctool <out_dir>` dumps XML docs (e.g. `rect_min_size` is the Godot 3 property; `custom_minimum_size` is Godot 4 and is silently ignored in `.tscn`)

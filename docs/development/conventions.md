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

- `.sh` files stay thin: entry points and glue. Normally a pointer
  to a Rust tool (build it, run it) plus simple orchestration
  (`build-all.sh`, `run-tests.sh`, `pi-playtest.sh`). New logic
  goes in the Rust crate, not in the shell.
- Default to Rust for new scripts in `scripts/` (typed GDScript
  headless is fine for engine-adjacent work). Python is fine for
  `local/` scratch and quick one-offs.
- Rust tool scripts live in `rust/tools/` (one bin per tool,
  `src/bin/<name>.rs`) targeting **Windows first, Linux second**;
  Pi-specific tooling gets its own cargo project (`rust/pi-tools/`).
  Tool crates may take small, well-aged deps - see
  `docs/development/git-flow.md` for the scoped crate rules.

## Rules

- New logic ships with a GUT test where testable - `./scripts/run-tests.sh`
- Verify releases with `./scripts/build-all.sh` before shipping
- **Scenes over scripts**: node trees, placed instances, exported
  property values, and level geometry belong in `.tscn` files, not
  in code (`X.new()` + property writes to fake a scene, programmatic
  `CollisionShape`/`Polygon2D` level building). Behavior lives on
  the entity's own scene; a host scene places instances and tweaks
  their exports. Runtime exceptions are narrow: transient effects
  (per-shot SFX players), and tests instancing scenes as fixtures.
- Per-instance tweaks to nodes *inside* an instanced scene use the
  editor's **Editable Children** override (right-click the instance)
  - the host `.tscn` stores `[node ... parent="Instance" index=N]`
  overrides + `[editable path="Instance"]`, so the base scene stays
  clean (e.g. `melee_arena.tscn` sets `limit_bottom` on the Player's
  Camera). Caveat: overrides resolve by child index - reordering
  children in the base scene can break them.

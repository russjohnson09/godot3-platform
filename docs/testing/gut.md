# Testing (GUT)

Tests use **GUT 7.4.3** (last Godot 3-compatible line; 9.x is Godot 4-only),
vendored at `godot/addons/gut/`. The `gut` editor plugin is enabled in
`project.godot`, so tests can also run from the editor's GUT panel.

## Layout

- `godot/test/` — test files, `test_*.gd`, extend `res://addons/gut/test.gd`
- `godot/.gutconfig.json` — test dirs, headless run options
- `scripts/run-tests.sh` — headless run; exit code non-zero on failure

## Commands

```bash
./scripts/run-tests.sh                              # whole suite
./scripts/run-tests.sh -gtest=res://test/test_x.gd  # single file
```

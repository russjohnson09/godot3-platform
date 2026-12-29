# Modular Sprite Editor (external art-data editor)

Decision: replace the in-house editors (`anim_editor.tscn` axes,
`hitbox_editor.tscn` boxes/events) with
[Modular Sprite Editor](https://github.com/leissler/modular-sprite-editor)
(MIT, wxPython desktop, Win/Mac/Linux). It is the only surveyed tool
covering all three data types we author - pivots, hitboxes, and
step events - with a documented JSON project format
(`docs/FILE_FORMAT.md` in that repo, `format_version` 9 as of 0.12.1).

- Install: `ModularSpriteEditor-windows.zip` release asset -> any
  machine-local dir (e.g. `D:\Program Files\ModularSpriteEditor\`);
  the exe accepts a project path as its first arg. Examples pack in
  `local/mse/` (gitignored).
- Project file: `godot/assets/characters/characters.mse.json` -
  **tracked**, lives next to the strips it references (image
  `file_path`s are relative like `hunter/idle.png`). Seeded from
  `characters.json` + `anim_offsets.json` by a one-off bootstrap
  (`local/mse/gen-mse-project.py` on this machine; the file is
  edited in MSE from then on, never regenerated).
- Ownership flip: the MSE project file becomes the source of truth
  for axes, hit/hurt boxes, and frame events. `characters.json`
  shrinks to gameplay constants (or becomes generated output) - the
  events-in-`characters.json` rule in `architecture/animation.md`
  is superseded once migration lands.
- Not ported (no MSE home): `playable`, `sprite_y`, `melee`,
  `attack_time`, `cell`, `order` - stay in `characters.json`.
- No CLI on the editor exe: argv[0] = project path to open; no
  `--version` and no exe version metadata (version lives in
  `app.py:APP_VERSION`, About box only). `local/mse/mse-version.py`
  (scratch, this machine) recovers it offline - unpacks the
  PyInstaller bundle and reads the `APP_VERSION` const out of the
  marshalled `app` module.
  Hidden flag:
  `--smoke-test PROJECT.json LOG` drives every tab and exits 0/1 -
  useful as a project validator (`tools/gui_smoke.py` upstream).
  The console exporters (`export_megadrive`, `export_snes`) are the
  real build-script CLIs, irrelevant to us.
- `characters.mse.json` smoke test: 41 ok / 4 expected failures,
  all artifacts of our project shape, not corruption - full sheet
  coverage ("free space"), 1-part frames ("hardware sprites",
  "parts again"), and groups on everything ("groups away").
  `console` is `megadrive`/`md_h40` because the test suite and
  exporters are tuned for it; it affects nothing we use.
- Format churn risk: single-author project, format version bumps
  are frequent. Importers must hard-check `format_version`.

## Field mapping (MSE v9 -> ours)

| Ours | MSE v9 |
|---|---|
| `axes` per frame | `modules[].pivot` (rect-relative) + `fmodules[].position`; per-step nudge = `aframes[].offset` |
| `hit`/`hurt` rects | `frames[].collision_rects` + `collision_types` |
| `events` {frame: method} | `aframes[].events` -> `event_types` by name + numeric `value` |
| anim table (fps, loop, order) | `animations[]`: `fps`, `playback_type`, `aframes`, `loop_start`, `next_animation_id` |
| (new capability) | `control_points` - named points per frame (muzzle position) |

Integration mechanism (offline converter vs runtime reader) is
undecided - evaluate after the format spike. Note: the "other
engines" export (Aseprite-JSON sheet, Godot 4 `.tres`) drops
hitboxes/events; the native project JSON is the real output.

## See also

- `tooling/anim-formats.md` - the survey that led here
- `development/toolchain.md` - pinned version

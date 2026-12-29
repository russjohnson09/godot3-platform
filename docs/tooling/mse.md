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
  `characters.json` + `anim_offsets.json` by
  `scripts/gen-mse-project.py` (one-off bootstrap; the file is
  edited in MSE from then on, never regenerated).
- Ownership flip: the MSE project file becomes the source of truth
  for axes, hit/hurt boxes, and frame events. `characters.json`
  shrinks to gameplay constants (or becomes generated output) - the
  events-in-`characters.json` rule in `architecture/animation.md`
  is superseded once migration lands.
- Not ported (no MSE home): `playable`, `sprite_y`, `melee`,
  `attack_time`, `cell`, `order` - stay in `characters.json`.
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

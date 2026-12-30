# Modular Sprite Editor (external art-data editor)

Decision: replace the in-house editors (`anim_editor.tscn` axes,
`hitbox_editor.tscn` boxes/events) with
[Modular Sprite Editor](https://github.com/leissler/modular-sprite-editor)
(MIT, wxPython desktop, Win/Mac/Linux). It is the only surveyed tool
covering all three data types we author - pivots, hitboxes, and
step events - with a documented JSON project format
(`docs/FILE_FORMAT.md` in that repo, `format_version` 9 as of 0.12.1).

## What we use it for (vs its intended use)

MSE is built as an end-to-end Mega Drive / SNES homebrew pipeline:
cut sheets into reusable modules, compose multi-part frames, build
timeline scenes, manage console palettes, then export binary blobs
consumed by a C runtime in an SGDK/PVSnesLib game.

We use a narrow slice of it - as a **data editor** for the three
things our in-house editors authored, plus frame sequencing:

- `modules` are one strip cell each (we never compose multi-part
  frames; `fmodules` always has one entry)
- `frames` carry our hit/hurt boxes (`collision_rects`) and named
  points (`control_points` - e.g. a muzzle point)
- `animations` carry fps, looping, and per-step events
- `collision_types` / `point_types` / `event_types` are freeform
  name tables - "hit", "hurt", "muzzle", "fire_projectile",
  "melee_contact" mean something only because our importer defines
  the mapping; MSE just stores them
- Named points are the extension hook: any per-frame datum that is
  a point becomes a `control_point` with a `ptype_*` entry (today:
  `muzzle` for the shot offset; e.g. a `spin_center` would mark a
  rotation pivot other than the axis - see `architecture/pivot.md`).
  The role string is our contract, same as the type names.

Timeline scenes are used for **preview-only choreography**:
`scene_hero_vs_skeleton` has the hero run in and attack the skeleton
- a composition test for the anim data (registration, hit reach,
frame timing) before it is exported to Godot. They are data
validation, not game data: `characters.json` does not change.

**The scene is the verification, not the GIF.** Open the project in
MSE and play the Timeline tab - that is the same evaluation that
exports use, so spacing, swaps and timing you see there are true.
`scene.*.gif` output is the offline fallback (CI, diffs, no-GUI
checks) and approximates: subset of easings, no spline paths, no
attachments or palette swaps. If the two ever disagree, the editor
is right - fix the renderer or the scene, not the data.
Not used: mappings, palette swaps/cycles, nested
frames, flips/rotations, and all console export machinery. The
`console: megadrive`/`md_h40` fields are inert for us - they exist
because the format requires them (and the test suite is tuned for
MD). Palettes are format-required too; we keep one per character
(`pal_<cid>`) so the inspector is warning-free, but nothing reads
them. Likewise the Palettes tab, budget meters, and "Check
Project" warnings (palette slots, hardware sprites, video memory)
are console-export lint - informative, not actionable, unless we
ever export through MSE's console exporters.

- Install: `ModularSpriteEditor-windows.zip` release asset -> any
  machine-local dir (e.g. `D:\Program Files\ModularSpriteEditor\`),
  then a `~/bin/mse` shim puts it on PATH - see
  `development/toolchain.md` ("Tool lookup"). The exe accepts a
  project path as its first arg. Examples pack in
  `local/mse/` (gitignored).
- Project file: `godot/assets/characters/characters.mse.json` -
  **tracked**, lives next to the strips it references (image
  `file_path`s are relative like `hero/idle.png`). Seeded from
  `characters.json` + `anim_offsets.json` by
  `scripts/gen-mse-project.sh` (one-off bootstrap; the file is
  edited in MSE from then on, never regenerated).
- Ownership flip landed: the MSE project file IS the source of
  truth for axes, hit/hurt boxes, frame events, strips, fps/loop.
  `characters.json` is generated output - `scripts/mse-to-characters.sh`
  rewrites only the art fields and passes gameplay constants
  through untouched, so it stays the single file the runtime reads.
  CI regenerates + diffs to catch stale `characters.json`.
- Not ported (no MSE home): `playable`, `sprite_y`, `melee`,
  `attack_time`, `cell`, `order` - stay in `characters.json` and
  survive regeneration by pass-through.
- No CLI on the editor exe: argv[0] = project path to open; no
  `--version` and no exe version metadata (version lives in
  `app.py:APP_VERSION`, About box only). `scripts/mse-version.sh`
  recovers it offline - unpacks the PyInstaller bundle and reads
  the `APP_VERSION` const out of the marshalled `app` module.
  Hidden flag:
  `--smoke-test PROJECT.json LOG` drives every tab and exits 0/1 -
  useful as a project validator (`tools/gui_smoke.py` upstream).
  The console exporters (`export_megadrive`, `export_snes`) are the
  real build-script CLIs, irrelevant to us.
- Preview: `scripts/mse-to-gifs.sh` renders one GIF per animation
  (`<char>.<anim>.gif`) and one per timeline scene
  (`scene.<name>.gif`) into `local/mse-gifs/` - collision rects in
  type colours, control-point crosses, a green cross on the axis
  point (frame origin), event labels in `event_types` colours, and
  per-step timing. Scene rendering is a subset of MSE's timeline
  semantics: linear/step easing, stepped flips/source swaps, object
  flips, `as_animated` playback (loop/ping_pong/backward/follow-ups)
  - the editor's Timeline tab is the authoritative scene preview.
  Quick sanity check after editing axes/boxes in MSE.
- `characters.mse.json` smoke test: 5 expected failures,
  all artifacts of our project shape, not corruption - full sheet
  coverage ("free space"), 1-part frames ("hardware sprites",
  "parts again", "pictures add tiles"), and groups on everything
  ("groups away"). The exact set shifts with MSE versions -
  compare against a run on the unmodified file, not the count.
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
| `shot_offset` | `control_points` (role `muzzle`) - named per-frame point; first muzzle point found becomes the char-level `[x, y]` |
| (new capability) | `control_points` - named points per frame (e.g. `spin_center` for alternate rotation hinges) |

Integration: offline converter (`mse_to_characters.rs`), not a
runtime reader - the merge/normalize runs once at build time, the
runtime keeps reading `characters.json` unchanged, and the
`format_version` check can fire at conversion rather than at
spawn. Note: the "other engines" export (Aseprite-JSON sheet,
Godot 4 `.tres`) drops hitboxes/events; the native project JSON is
the real output.

## See also

- `tooling/anim-formats.md` - the survey that led here
- `development/toolchain.md` - pinned version

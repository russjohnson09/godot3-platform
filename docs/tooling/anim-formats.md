# Sprite anim data formats and open-source editors

Survey: how other ecosystems model per-frame sprite data
(axis/pivot/offset) and what open-source tooling exists, so
`characters.mse.json` (Modular Sprite Editor) tracks established
conventions instead of inventing new ones.

## Format models

| Ecosystem | Per-frame data | Convention |
|---|---|---|
| MUGEN / Ikemen GO | `.sff` axis per sprite image + `.air` per-element x,y offset | Axis = sprite-space point landing on character origin; "bottom, middle" (feet) for standing frames; offsets facing-relative |
| CelAnchor | per-frame crop rect + `pivot` + `offset` in JSON | Pivot = point in the frame placed at the anchor; feet-center suggested for ground lock |
| Modular Sprite Editor | per-part pivot in assembled frames | 3x3 pivot presets; bottom-center = "feet on the origin" |
| Unity | per-sprite pivot (normalized or custom px) | Coordinate origin + "main anchor point" of the sprite |
| Aseprite | per-slice-key `pivot` + `bounds` in exported JSON | Pivot per frame is expressible (slice key per frame); source-available, NOT open source (proprietary EULA); cannot write `.sff` |

The common core is identical: a sprite-space pivot/axis + an
optional placement offset. Our `axes` = MUGEN `.sff` axis /
CelAnchor `pivot`; our per-frame scope maps to `.air` elements.

## The MUGEN file split

- `.sff` - sprite archive: images + per-sprite axis
- `.air` - animation actions: sprite refs, per-element offsets,
  durations, Clsn1/Clsn2 boxes (axis-relative)
- `.def`/`.cns`/`.cmd`/`.st` - character params, state logic, AI
- `.snd` - audio

Ours: strips + `characters.mse.json` fill the `.sff` role,
`characters.json` + `axes` fills the `.air` role (per-element
data: `events` = timed side effects, `axes` = element offsets,
`hit`/`hurt` boxes = Clsn1/Clsn2), gameplay scripts are the
`.cns` role. Boxes are origin-relative `[x1,y1,x2,y2]` (feet,
+x toward facing, y up-negative) with a "default" key for
frames without their own - same as MUGEN's Clsn defaults.

Direction differs though: `.air` pushes *structure* (offsets, tick
durations, Clsn box geometry) while `.cns` states *poll* the anim -
`trigger = AnimElem = N` fires effects when a frame arrives. Ours
inverts it: the anim data pushes `events: {frame: "method"}`.
Same ownership rule either way - structure in data files, semantics
in code; that is why `events` live in `characters.mse.json`
(authored in MSE, resolves to script methods by name) and are
regenerated into `characters.json` by `mse-to-characters.sh`.

The split is generic sprite infrastructure, not character-specific:
MUGEN uses `.sff`/`.air` for stages (animated background layers -
waterfalls are the textbook case), projectiles and explod effects,
and screenpacks/menus. Likewise our strips+table+axes model covers
any animated object - the shot projectile already uses it, and
animated environment pieces slot into the same shape.

## Open-source tooling landscape

MUGEN/Ikemen ecosystem (all read/write the actual formats):

- **Ikemen GO** - MIT; open-source engine, MUGEN 1.1-compatible;
  canonical reference implementation for `.sff`/`.air` readers:
  https://github.com/ikemen-engine/Ikemen-GO
- **Ikemen Media Editor** - MIT; desktop editor for `.sff` sprites/
  palettes, `.air` animations, `.snd` sounds - the direct analog of
  our offset editor:
  https://github.com/potsmugen/ikemen-media-editor
- **CharFactory** - MIT; full character editor (sprites, anims,
  Clsn boxes, code) with a tick-by-tick move simulator:
  https://github.com/eduardovbe/CharFactory
- **OpenKakutou** - MIT; Go read/write libraries for `.def`/`.sff`/
  `.air`/`.cns` + a character editor; the foundation to reuse if we
  ever emit `.air`: https://github.com/openkakutou/character
- **Open Factory Studio** - GPL-3.0; Fighter Factory Studio clone:
  https://github.com/HBProductionOfficial/OpenFactoryStudio
- Reference, closed source: **Fighter Factory Studio** (freeware)
  and Elecbyte's original **AirEdit** devkit tool - convention
  setters, not reusable code.

General sprite-frame editors with pivot/offset support:

- **CelAnchor** - MIT; browser app for irregular sheets: per-frame
  crop + pivot + offset JSON and live preview - closest published
  schema to ours: https://github.com/signal-forge-lab/CelAnchor
- **Modular Sprite Editor** - MIT; assembles frames from modules
  with pivots (feet preset), hitboxes, SGDK/PVSnesLib exporters:
  https://github.com/leissler/modular-sprite-editor
- **mdframeedit** - GPL-3.0; edits sprite animations in native JSON,
  imports FrameData/AnimData XML incl. per-frame offsets:
  https://github.com/caffeinepills/mdframeedit
- **LibreSprite** (GPL, Aseprite fork) and **Piskel** (MIT) -
  pixel-art anim editing, but no per-frame pivot/offset model.

## Godot ecosystem

Projects that consume real `.sff`/`.air` content inside Godot:

- **godot-mugen** - MUGEN clone on Godot **3.5** (GDScript + Rust
  GDNative parsers); the closest precedent to us - it reads actual
  `.sff`/`.air`/`.cns` files:
  https://github.com/jefersondaniel/godot-mugen
- **godotmen** - Godot 4 engine module embedding Ikemen GO as a
  library (`ikemen.dll`); does not parse the formats, runs the whole
  engine in-process and composites it into the scene:
  https://github.com/Phroster/godotmen
- **Mugen-Remake** - Godot 4.6, MUGEN-*inspired* (own JSON/DEF
  formats, in-engine editors) - validates the "data-driven +
  in-game tools" approach rather than the file formats:
  https://github.com/zeak6464/Mugen-Remake
- Non-Godot but useful references: **FightersParadise** (Rust
  clean-room engine reading `.def`/`.sff`/`.air` - complete parser
  reference: https://github.com/fakoli/FightersParadise) and
  **SffCharaViewer** (Python SFF/AIR viewer usable as a module -
  extraction path: https://github.com/dadata13/SffCharaViewer)

Extensions/addons:

- **No `.sff`/`.air` importer addon exists for Godot** - both
  consumers above rolled their own; consuming MUGEN files means
  writing a parser or embedding Ikemen GO.
- Closest generic importer for our Godot version: **Aseprite
  Wizard** (MIT, `godot_3` branch) imports `.aseprite` ->
  SpriteFrames/AnimationPlayer in-editor:
  https://github.com/viniciusgerevini/godot-aseprite-wizard
- The newer importers (nklbdev, dot-aseprite-importer, velucio
  Sheet Importer) are all Godot 4 only.
- For axis/offset editing specifically there is no Godot addon -
  `anim_editor.tscn` filled that gap against our own data; we are
  migrating to Modular Sprite Editor instead - see `tooling/mse.md`.

## Takeaways for this project

- Our saved format already matches the field's vocabulary: axis
  point per frame, feet-default, facing-relative application.
  CelAnchor's published JSON (crop `source` + `pivot` + `offset`)
  shows the same shape independently - good sign the model is
  right, not just MUGEN-specific.
- If an `.air` export is ever wanted (e.g., to diff against Ikemen
  behavior), `anim_axes()` is the data source and OpenKakutou's Go
  libs are the reference writer.
- Nothing above reads our `characters.json` - the value of
  this survey is convention alignment and reference
  implementations, not plug-in tooling.
- Outcome: Modular Sprite Editor (MIT) was picked as the external
  editor for axes/boxes/events - `tooling/mse.md` records the
  decision and field mapping.

## See also

- `architecture/pivot.md` - the pivot/axis concept and our rules
- `architecture/animation.md` - anim table vs `.tres`, frame events
- `testing/test-lab.md` - `anim_editor.tscn` (key 8) controls

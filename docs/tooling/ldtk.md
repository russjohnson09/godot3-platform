# LDtk (level editor)

Decision: [LDtk](https://ldtk.io) (MIT, Win/Mac/Linux) authors the
maps. It complements MSE - MSE owns animated entities (pivots, boxes,
events); LDtk owns static level geometry and spawn placement. See
`design/spawning.md` for the spawn-point rules entities carry.

No runtime/editor importer plugin is used - the Godot 3 LDtk plugins
are stale or alpha (`levigilbert/godot-LDtk-import` unmaintained,
`JoshLee0915/GodotLDtkImporter` alpha). Instead an offline converter
emits a `.tscn`, matching the generated-artifact pattern used for
`characters.json` (`development/artifacts.md`):

```
./scripts/ldtk-to-level.sh [ldtk] [level_name] [out.tscn]
# godot --no-window --path godot -s tools/ldtk_to_level.gd -- ...
```

- Install: `winget install deepnight.LDtk` ->
  `%LOCALAPPDATA%\Programs\ldtk\LDtk.exe`, then a `~/bin/ldtk` shim
  puts it on PATH - see `development/toolchain.md` ("Tool lookup").
  Note: the raw `LDtk-*-installer.exe` crashed when launched
  non-interactively from Git Bash/cmd on this machine; winget is the
  working install path.
- Project file: `godot/levels/level_1.ldtk` - **tracked**; the
  tileset `relPath` is relative to it
  (`../assets/environment/saset/earth_fog.png`).
- Output: `godot/scenes/ldtk_generated/_level_1.tscn` - generated,
  committed; rerun the script after editing in LDtk. Generated
  scenes live under `scenes/ldtk_generated/` with a `_` prefix -
  do not open them for edits: an editor save rewrites them (drops
  default-valued props, renumbers resources) and trips the CI
  staleness check (`development/ci.md`). Each generated scene has
  a same-named hand-editable wrapper (`scenes/level_1.tscn`, a
  one-line inherited scene) - parallax, HUD, and per-instance
  tweaks go there.
- Pinned format: JSON schema **1.5.3** (LDtk's format churns; the
  converter reads `levels[].layerInstances`, `intGridCsv`,
  `gridTiles`, `entityInstances` - bump-check on upgrade).
- Field reference: `docs/reference/ldtk-1.5.3.schema.json` - the
  authoritative field list (the ldtk.io/json docs are generated
  from this file). Refetch via `./scripts/fetch-ldtk-schema.sh`
  when the pin moves.
- No CLI beyond `ldtk <project.ldtk>` (opens the file). For an
  edit-to-tscn loop, LDtk's **custom commands** (project settings)
  can run `./scripts/ldtk-to-level.sh` on save - the editor will
  prompt to trust the project first.

## Layer convention

| LDtk layer | Becomes |
|---|---|
| IntGrid `Solid` (value 1) | `Ground` TileMap cells - art resolved through the SASET blob-47 mask/depth tables (`gothic-side-scroller-tileset.json`), same rules as `gen_saset_tileset.gd` |
| Tiles `Decor` | same TileMap at explicit `autotile_coord` (fringe/stamps - decorative, no bound shapes) |
| Entities | `Enemy` -> `SpawnMarker` under `Spawns` (`spawn_manager.gd`); `PlayerStart` -> player instance + camera limits; `Checkpoint` -> `checkpoint.tscn` lamp (respawn point); `Door` -> `door.tscn` + `BigDoor` -> `big_door.tscn` (scene travel + gating, `design/levels.md`); `MovingPlatform` -> `moving_platform.tscn` |

Terrain is painted as **solid/not-solid only** - LDtk autotile rules
are unused; the converter owns mask resolution so art logic lives in
one place. Entity pivot `[0.5, 1]` (feet-center) matches our
feet-origin bodies directly. `F_Point` fields (platform `offset`)
are cell coords - converter multiplies by grid size.

## Field mapping (LDtk -> ours)

| Entity field | Godot |
|---|---|
| `Enemy.character` (enum `CharacterId`) | `enemy.tscn` `character` |
| `hp`, `speed`, `patrol_min`, `patrol_max`, `facing` | same-named exports |
| `respawn` (bool) | `spawn_marker.gd` `respawn` |
| `MovingPlatform.offset/speed/wait` | `moving_platform.tscn` exports |
| `Door.id`, `Door.to` (strings) | `door.gd` exports - `to` is `"scene"` or `"scene/door_id"` |
| `Door.requires`, `BigDoor.*` (strings) | `requires` = comma-separated cleared-level ids (gate + gems) |

Generated scenes also pin the player camera to the level bounds
(`limit_*` from `pxWid`/`pxHei`) - required for pit-death respawn
(`docs/design/spawning.md`). Not used: multi-worlds, external
level files, autotile rules, backgrounds, custom app commands.
Entities outside the four known identifiers fall through to
`SpawnMarker` - a generic escape hatch for future enemy types.

## See also

- `design/spawning.md` - the window rules the emitted markers run
- `development/tilesets.md` - SASET sheet and `tile_data` format
- `development/toolchain.md` - pinned version

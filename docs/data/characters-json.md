# Character data files

All character animation data lives in two JSON files under
`godot/assets/characters/` - the `.air`-style split: structure in
data, semantics referenced by name only (see
`tooling/anim-formats.md` for the MUGEN comparison).

| File | Owned by | Holds |
|---|---|---|
| `characters.json` | human-authored | character table: cells, anims, events, hit/hurt boxes |
| `anim_offsets.json` | tool-written | per-frame axis overrides (anim_editor `W` save) |

Both are written with `json_pretty()` (2-space indent, scalar
arrays inline) so they stay diff- and hand-editable. `W` in either
editor does read-modify-write on its own keys only.

## characters.json

```json
{
  "order": ["hunter", "hero", "skeleton", ...],
  "characters": {
    "<id>": {
      "cell": [62, 54],
      "sprite_y": -27,
      "shot_offset": [24, -30],
      "attack_time": 0.45,
      "hurt": {"default": [-10, -48, 10, 0]},
      "hit":  {"default": [0, 0, 0, 0]},
      "anims": { "<name>": { ... } }
    }
  }
}
```

Character-level keys:

| Key | Required | Meaning |
|---|---|---|
| `cell` | yes | `[w, h]` - uniform frame size for all strips of this character |
| `sprite_y` | yes | sprite Y offset (feet-origin); convention: `-cell_h / 2` |
| `playable` | no | `true` = included in the player's V-swap cycle (hunter, hero) |
| `shot_offset` | ranged only | muzzle position relative to origin, `[x, y]` |
| `attack_time` | no | seconds the attack lock holds (default `ATTACK_TIME` in player.gd) |
| `hit` / `hurt` | no | char-level box defaults, `{frame|"default": [x1,y1,x2,y2]}` |
| `anims` | yes | anim table (below) |

Per-anim keys (`anims.<name>`):

| Key | Required | Meaning |
|---|---|---|
| `strip` | yes | PNG path under `assets/characters/` (uniform-cell horizontal strip) |
| `frames` | yes | ordered cell indices - reuse/reorder freely |
| `fps` | yes | frames per second |
| `loop` | yes | bool |
| `axes` | no | `{frame: [x, y]}` - in-cell pivot px from top-left (baseline; `anim_offsets.json` overrides) |
| `events` | no | `{frame: "method"}` - dispatched on `frame_changed` |
| `hit` / `hurt` | no | anim-level boxes, override char defaults |

## Coordinates

- **axes**: px within the cell, origin top-left. Default is
  bottom-center `(cell_w/2, cell_h)` - the MUGEN standing-frame rule.
- **hit/hurt boxes**: `[x1, y1, x2, y2]` corners in character-origin
  space - feet pivot, `+x` toward facing, `+y` up-negative. Mirrored
  by `x * facing`. `hit` = attack box (MUGEN Clsn1), `hurt` =
  hittable body (Clsn2), `"default"` = the ClsnNDefault block.
- **Merge order for boxes**: char-level -> anim `"default"` ->
  per-frame.

## anim_offsets.json

```json
{ "hunter": { "idle": { "0": [37, 59] } } }
```

Same axis units and per-frame addressing as `axes` above; values
here *override* `characters.json`. Written only by the anim_editor
- treat it as generated output (revert via git), don't hand-edit.

## Registered characters

| id | role | anims |
|---|---|---|
| `hunter` | player (ranged) | idle, stand, run, jump, fall, dash, crouch, crouch-shoot, attack, hurt |
| `hero` | player (melee) | idle, run, jump, fall, dash, crouch, attack, hurt |
| `skeleton`, `skeleton-clothed` | enemy | walk, rise |
| `ghost`, `ghost-cemetery`, `ghost-halo` | enemy | float |
| `hell-gato` | enemy | walk |
| `spider` | enemy | walk |
| `thing` | enemy | walk |

Enemies carry no `shot_offset`/`attack_time` - those keys are read
only by code paths enemies never reach. Adding a character = a JSON
row + strip PNG under `assets/characters/`; no script changes.

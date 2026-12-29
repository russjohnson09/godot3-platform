# Character data files

All character data lives under `godot/assets/characters/` - the
`.air`-style split: structure in data, semantics referenced by
name only (see `tooling/anim-formats.md` for the MUGEN comparison).

| File | Owned by | Holds |
|---|---|---|
| `characters.mse.json` | authored in MSE | art data: axes, boxes, events, strips, fps/loop |
| `characters.json` | generated | runtime table: art fields regenerated, gameplay constants passed through |

`scripts/mse-to-characters.sh` regenerates `characters.json` from
the MSE project: it rewrites **only the art fields** (`anims`
contents + char-level `hit`/`hurt` + `shot_offset`) and passes
everything else through untouched (`cell`, `playable`, `sprite_y`,
`melee`, `attack_time`, `order`, and any future constants like
`contact_damage`). Rule: edit art data in MSE, edit constants in
the JSON, then run the script.

`characters.json` uses `json_pretty()` (2-space indent, scalar
arrays inline) so it stays diff-readable.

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
| `axes` | no | `{frame: [x, y]}` - in-cell pivot px from top-left (non-default frames only) |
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

## anim_offsets.json (retired)

Per-frame axis overrides previously lived in `anim_offsets.json`,
written by the (since removed) anim_editor test scene. Its values are folded into
`characters.json` `axes` at regeneration time, so the file is
gone; `player_frames.gd` still accepts it (a `user://`-style
override layer) if one reappears.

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

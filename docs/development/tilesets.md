# TileSets and TileMaps (Godot 3.x)

How environment collision is defined: paint cells in a `TileMap`; each
painted tile carries its own collision shapes from the `TileSet`. No
hand-placed `StaticBody2D` walls/floors.

## SASET tileset

`godot/assets/environment/saset/saset.tres` is generated, not
hand-edited:

```
godot --no-window --path godot -s tools/gen_saset_tileset.gd
```

The generator reads `gothic-side-scroller-tileset.json` (shipped next to
the sheet) and also prints the `tile_data` for the POC level from the
ASCII map at the bottom of the script - paste its stdout into
`poc_level.tscn` when the map changes.

### Blob-47 terrain -> autotile

The SASET sheet is a real 16x16 grid using the classic 47-shape blob
bitmask: every painted cell is solid earth and the 8-neighbour mask
(cardinals + diagonals, corners only when both sides solid) picks the
border art. That is the same system as Godot's
`BITMASK_3X3_MINIMAL` autotile, so tile id 0 is one `AUTO_TILE` over the
whole sheet:

- `masks` in the JSON map to Godot bind bits (SASET N=1 NE=2 E=4 SE=8
  S=16 SW=32 W=64 NW=128 -> Godot TOP=2 TOPRIGHT=4 RIGHT=32
  BOTTOMRIGHT=256 BOTTOM=128 BOTTOMLEFT=64 LEFT=8 TOPLEFT=1, +CENTER=16).
- Border subtiles get bindings (`autotile_set_bitmask`) so painting in
  the editor resolves edges automatically.
- Every solid subtile (borders, `centres` fills, `rises`) carries a
  full-cell `RectangleShape2D` - `shape_transform` is tile-local pixels
  from the subtile's top-left. Rises use `ConvexPolygonShape2D` wedges.
- `centres` (second/third/deep), `rises`, `stamps` and `fringe` have no
  mask binding - they are painted by explicit `autotile_coord` or as
  separate `SINGLE_TILE` ids (10+ = fringe/stamps).

### Depth variants

Interior cells (mask 255) pick a centre variant by depth under the
topmost solid cell in their column: `second` for the row right under
the surface, `third` for two rows under, `deep` below that.

## tile_data in .tscn files

`TileMap.tile_data` serializes as triplets per cell:

```
x | (y << 16), tile_id, autotile_coord
```

The tile id is the **second** int, not the third; `autotile_coord`
packs `coord.x | (coord.y << 16)` in the third. Get the id slot wrong
and cells land at wrong positions or read back tile 0. When editing
.tscn tile data by hand, verify with `get_cell()` in a headless run -
see `godot/test/test_poc_level.gd`.

## Notes

- `cell_size` only sets the paint grid (16px here). A tile's region
  may overhang many cells; only the anchor cell stores the tile.
- TileMap collision runs on `collision_layer`/`collision_mask` like
  any static body (default layer 1 = world).
- Decorative tiles (stamps, fringe) get no shapes.
- Autotile subtiles resolve on `set_cell` in the editor; scene-loaded
  `tile_data` keeps its stored `autotile_coord` until repainted.

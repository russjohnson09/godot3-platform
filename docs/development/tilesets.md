# TileSets and TileMaps (Godot 3.x)

How environment collision is defined: paint cells in a `TileMap`; each
painted tile carries its own collision shapes from the `TileSet`. No
hand-placed `StaticBody2D` walls/floors.

## Cemetery tileset

`godot/assets/environment/cemetery/cemetery.tres` is generated, not
hand-edited:

```
godot --no-window --path godot -s tools/gen_cemetery_tileset.gd
```

The pack's `tileset.png` is not a grid - it is decorative clumps
(grass strips, mound, pillar, vines). Each tile is a `SINGLE_TILE`
atlas entry over one clump's alpha bounds, plus `RectangleShape2D`
solids approximating the dense dirt body (the grass tufts above the
solid line overlap the character's feet, which is normal for this
pack). Shape transforms are in tile-local pixels from the region's
top-left.

## tile_data in .tscn files

`TileMap.tile_data` serializes as triplets per cell:

```
x | (y << 16), tile_id, autotile_coord
```

The tile id is the **second** int, not the third. Get it wrong and
cells land at wrong positions or read back tile 0. When editing
.tscn tile data by hand, verify with `get_cell()`/`get_used_rect()`
in a headless run - see `godot/test/test_poc_level.gd`.

## Notes

- `cell_size` only sets the paint grid (16px here). A tile's region
  may overhang many cells; only the anchor cell stores the tile.
- TileMap collision runs on `collision_layer`/`collision_mask` like
  any static body (default layer 1 = world).
- Decorative tiles simply get no shapes in the generator.

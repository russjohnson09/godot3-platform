# Generates res://assets/environment/saset/saset.tres + prints the
# poc_level TileMap tile_data for the ASCII map at the bottom of the file.
# Run: godot --no-window --path godot -s tools/gen_saset_tileset.gd
#
# The SASET sheet is a blob-47 terrain: every painted cell is solid
# earth, the 8-neighbour mask picks the border art. Godot's
# BITMASK_3X3_MINIMAL autotile is the same system, so one AUTO_TILE
# covers the whole sheet: mask binding selects border subtiles,
# fill/rise/stamp/fringe subtiles are painted by explicit
# autotile_coord in tile_data.
extends SceneTree

const JSON_PATH := "res://assets/environment/saset/gothic-side-scroller-tileset.json"
const TEX_PATH := "res://assets/environment/saset/earth_fog.png"
const TS_PATH := "res://assets/environment/saset/saset.tres"

# SASET neighbour bits -> Godot autotile bind bits
const G_MAP := {1:2, 2:4, 4:32, 8:256, 16:128, 32:64, 64:8, 128:1}
const G_CENTER := 16

var _j: Dictionary = {}

func _init() -> void:
	var f := File.new()
	f.open(JSON_PATH, File.READ)
	_j = JSON.parse(f.get_as_text()).result
	f.close()
	var ts := TileSet.new()
	var tex: Texture = load(TEX_PATH)
	_autotile(ts, tex)
	_decor_tiles(ts, tex)
	var err := ResourceSaver.save(TS_PATH, ts)
	print("saved ", TS_PATH, " err=", err)
	_paint()
	quit(err)

# --- TileSet ---

func _autotile(ts: TileSet, tex: Texture) -> void:
	ts.create_tile(0)
	ts.tile_set_name(0, "earth")
	ts.tile_set_texture(0, tex)
	ts.tile_set_tile_mode(0, TileSet.AUTO_TILE)
	ts.tile_set_region(0, Rect2(0, 0, 192, 224))
	ts.autotile_set_size(0, Vector2(16, 16))
	ts.autotile_set_bitmask_mode(0, TileSet.BITMASK_3X3_MINIMAL)
	var shapes: Dictionary = _j["grounds"]["earth"]["shapes"]
	var shape_dicts := []
	for mask_s in shapes.keys():
		var g := _godot_mask(int(mask_s))
		for pos in shapes[mask_s]:
			var c := Vector2(pos[0], pos[1])
			ts.autotile_set_bitmask(0, c, g)
			var r := RectangleShape2D.new()
			r.extents = Vector2(8, 8)
			shape_dicts.append(_dict(r, Vector2(8, 8), c))
	for depth in _j["grounds"]["earth"]["centres"].keys():
		for pos in _j["grounds"]["earth"]["centres"][depth]:
			var r := RectangleShape2D.new()
			r.extents = Vector2(8, 8)
			shape_dicts.append(_dict(r, Vector2(8, 8), Vector2(pos[0], pos[1])))
	for rname in ["steep_right", "steep_left", "gentle_right", "gentle_left"]:
		var e: Dictionary = _j["grounds"]["earth"]["rises"][rname]
		var c := Vector2(e["cell"][0], e["cell"][1])
		var w: float = e["size"][0] * 16
		var h: float = e["size"][1] * 16
		var s := ConvexPolygonShape2D.new()
		if rname.ends_with("right"):
			s.points = PoolVector2Array(
				[Vector2(0, h), Vector2(w, h - 16), Vector2(w, h)])
		else:
			s.points = PoolVector2Array(
				[Vector2(0, h - 16), Vector2(w, h), Vector2(0, h)])
		shape_dicts.append(_dict(s, c * 16, c))
	ts.tile_set_shapes(0, shape_dicts)

func _decor_tiles(ts: TileSet, tex: Texture) -> void:
	var id := 10
	for v in _j["grounds"]["earth"]["fringe"].keys():
		var pos: Array = _j["grounds"]["earth"]["fringe"][v]
		_single(ts, id, "fringe_" + v, tex,
			Rect2(pos[0] * 16, pos[1] * 16, 16, 16))
		id += 1
	for sname in _j["grounds"]["earth"]["stamps"].keys():
		var e: Dictionary = _j["grounds"]["earth"]["stamps"][sname]
		_single(ts, id, "stamp_" + sname, tex,
			Rect2(e["cell"][0] * 16, e["cell"][1] * 16,
				e["size"][0] * 16, e["size"][1] * 16))
		id += 1

func _single(ts: TileSet, id: int, tname: String, tex: Texture, r: Rect2) -> void:
	ts.create_tile(id)
	ts.tile_set_name(id, tname)
	ts.tile_set_texture(id, tex)
	ts.tile_set_region(id, r)

func _dict(s: Shape2D, pos: Vector2, coord: Vector2) -> Dictionary:
	return {"shape": s, "shape_transform": Transform2D(0.0, pos),
		"one_way": false, "one_way_margin": 1.0, "autotile_coord": coord}

func _godot_mask(saset: int) -> int:
	var g := G_CENTER
	for bit in G_MAP:
		if saset & bit:
			g |= G_MAP[bit]
	return g

# --- POC level paint ---
# 48x13 cells; '#' solid. Surface sits at row 9 (y144).
const MAP := [
	"                                                ",
	"                                                ",
	"                                                ",
	"                                                ",
	"                                                ",
	"     ######                                     ",
	"     ######             ##                      ",
	"                      ##                        ",
	"                      ##                        ",
	"##################  ######## ######    #########",
	"##################  ######## ######    #########",
	"##################  ######## ######    #########",
	"##################  ######## ######    #########",
]

func _paint() -> void:
	var tm := TileMap.new()
	root.add_child(tm)
	tm.tile_set = load(TS_PATH)
	tm.cell_size = Vector2(16, 16)
	var shape_tab: Dictionary = _j["grounds"]["earth"]["shapes"]
	for y in range(MAP.size()):
		for x in range(MAP[0].length()):
			if MAP[y][x] != '#':
				continue
			var m := _mask(x, y)
			var pos: Array
			if m == 255:
				pos = _depth_pos(x, y)
			elif shape_tab.has(str(m)):
				var opts: Array = shape_tab[str(m)]
				pos = opts[(x * 7 + y * 13) % opts.size()]
			else:
				push_error("no shape for mask %d at %d,%d" % [m, x, y])
				continue
			tm.set_cell(x, y, 0, false, false, false,
				Vector2(pos[0], pos[1]))
	var d: PoolIntArray = tm.get("tile_data")
	var ints := []
	for v in d:
		ints.append(str(v))
	print("TILE_DATA_START")
	print(", ".join(ints))
	print("TILE_DATA_END")

func _solid(x: int, y: int) -> bool:
	if x < 0 or y < 0 or y >= MAP.size() or x >= MAP[0].length():
		return false
	return MAP[y][x] == '#'

func _mask(x: int, y: int) -> int:
	var n := _solid(x, y - 1)
	var s := _solid(x, y + 1)
	var e := _solid(x + 1, y)
	var w := _solid(x - 1, y)
	var m := 0
	if n: m |= 1
	if n and e and _solid(x + 1, y - 1): m |= 2
	if e: m |= 4
	if s and e and _solid(x + 1, y + 1): m |= 8
	if s: m |= 16
	if s and w and _solid(x - 1, y + 1): m |= 32
	if w: m |= 64
	if n and w and _solid(x - 1, y - 1): m |= 128
	return m

func _depth_pos(x: int, y: int) -> Array:
	var depth := 0
	while _solid(x, y - depth - 1):
		depth += 1
	var c: Dictionary = _j["grounds"]["earth"]["centres"]
	var opts: Array
	if depth <= 1:
		opts = c["second"]
	elif depth <= 3:
		opts = c["third"]
	else:
		opts = c["deep"]
	return opts[(x * 11 + y * 5) % opts.size()]

extends SceneTree

# Converts an LDtk level into a playable .tscn:
#   IntGrid "Solid" -> Ground TileMap, art resolved through the SASET
#     blob-47 tables (same mask/depth logic as gen_saset_tileset.gd)
#   Tiles  "Decor"  -> same TileMap, explicit autotile_coords + flips
#   Entities        -> Spawns/SpawnManager markers, PlayerStart ->
#     player instance, MovingPlatform -> platform instance
# Run: godot --no-window --path godot -s tools/ldtk_to_level.gd -- \
#   res://levels/level_1.ldtk Level_0 res://scenes/ldtk_generated/_level_1.tscn
# Output goes under scenes/ldtk_generated/ - the `_` prefix marks
# generated scenes that must not be edited (docs/tooling/ldtk.md).

const SASET_JSON := "res://assets/environment/saset/gothic-side-scroller-tileset.json"
const TILE_EARTH := 0

var _args := []
var _saset: Dictionary = {}
var _solid := {}  # Vector2(x,y) -> true

func _init() -> void:
	_args = _script_args()
	if _args.size() != 3:
		print("usage: -s tools/ldtk_to_level.gd -- <ldtk> <level> <out.tscn>")
		quit(1)
		return
	_saset = _load_json(SASET_JSON)
	var ldtk: Dictionary = _load_json(_args[0])
	var level := _find_level(ldtk, _args[1])
	if level.empty():
		print("level '%s' not found in %s" % [_args[1], _args[0]])
		quit(1)
		return
	var tm := _build_tilemap(level)
	var text := _compose(level, _tile_data(tm))
	if _save(_args[2], text) != OK:
		quit(1)
		return
	print("saved ", _args[2], " (", tm.get_used_cells().size(), " cells)")
	quit(0)

func _script_args() -> Array:
	var a := OS.get_cmdline_args()
	var out := []
	var i := a.find("--")
	for j in range(i + 1, a.size()):
		out.append(a[j])
	return out if i >= 0 else []

func _load_json(path: String) -> Dictionary:
	var f := File.new()
	var err := f.open(path, File.READ)
	if err != OK:
		push_error("cannot open " + path)
		return {}
	var r = JSON.parse(f.get_as_text())
	f.close()
	return r.result if r.error == OK else {}

func _find_level(ldtk: Dictionary, ident: String) -> Dictionary:
	for l in ldtk.get("levels", []):
		if l.get("identifier") == ident:
			return l
	return {}

# --- TileMap ---

func _layer(level: Dictionary, ident: String) -> Dictionary:
	for l in level.get("layerInstances", []):
		if l.get("__identifier") == ident:
			return l
	return {}

func _build_tilemap(level: Dictionary) -> TileMap:
	var tm := TileMap.new()
	root.add_child(tm)
	tm.tile_set = load("res://assets/environment/saset/saset.tres")
	tm.cell_size = Vector2(16, 16)
	_paint_solid(tm, _layer(level, "Solid"))
	_paint_decor(tm, _layer(level, "Decor"))
	return tm

func _paint_solid(tm: TileMap, layer: Dictionary) -> void:
	var csv: Array = layer.get("intGridCsv", [])
	var w: int = layer.get("__cWid", 0)
	for i in csv.size():
		if csv[i]:
			_solid[Vector2(i % w, i / w)] = true
	var shapes: Dictionary = _saset["grounds"]["earth"]["shapes"]
	for c in _solid:
		var pos := _resolve_pos(c.x, c.y, shapes)
		if pos.x < 0:
			push_error("no shape for cell %s" % c)
			continue
		tm.set_cell(c.x, c.y, TILE_EARTH, false, false, false, pos)

func _resolve_pos(x: int, y: int, shapes: Dictionary) -> Vector2:
	var m := _mask(x, y)
	if m == 255:
		return _depth_pos(x, y)
	if shapes.has(str(m)):
		var opts: Array = shapes[str(m)]
		var p: Array = opts[(x * 7 + y * 13) % opts.size()]
		return Vector2(p[0], p[1])
	return Vector2(-1, -1)

func _is_solid(x: int, y: int) -> bool:
	return _solid.has(Vector2(x, y))

func _mask(x: int, y: int) -> int:
	var n := _is_solid(x, y - 1)
	var s := _is_solid(x, y + 1)
	var e := _is_solid(x + 1, y)
	var w := _is_solid(x - 1, y)
	var m := 0
	if n: m |= 1
	if n and e and _is_solid(x + 1, y - 1): m |= 2
	if e: m |= 4
	if s and e and _is_solid(x + 1, y + 1): m |= 8
	if s: m |= 16
	if s and w and _is_solid(x - 1, y + 1): m |= 32
	if w: m |= 64
	if n and w and _is_solid(x - 1, y - 1): m |= 128
	return m

func _depth_pos(x: int, y: int) -> Vector2:
	var depth := 0
	while _is_solid(x, y - depth - 1):
		depth += 1
	var c: Dictionary = _saset["grounds"]["earth"]["centres"]
	var opts: Array
	if depth <= 1:
		opts = c["second"]
	elif depth <= 3:
		opts = c["third"]
	else:
		opts = c["deep"]
	var p: Array = opts[(x * 11 + y * 5) % opts.size()]
	return Vector2(p[0], p[1])

func _paint_decor(tm: TileMap, layer: Dictionary) -> void:
	for t in layer.get("gridTiles", []):
		var f: int = t.get("f", 0)
		var src: Array = t["src"]
		tm.set_cell(t["px"][0] / 16, t["px"][1] / 16, TILE_EARTH,
			f & 1 == 1, f & 2 == 2, false,
			Vector2(src[0] / 16, src[1] / 16))

func _tile_data(tm: TileMap) -> String:
	var d: PoolIntArray = tm.get("tile_data")
	var ints := []
	for v in d:
		ints.append(str(v))
	return ", ".join(ints)

# --- scene text ---

func _compose(level: Dictionary, tile_data: String) -> String:
	var ents := _entities(level)
	var lines := [
		"[gd_scene load_steps=9 format=2]", "",
		"[ext_resource path=\"res://assets/environment/saset/saset.tres\" type=\"TileSet\" id=1]",
		"[ext_resource path=\"res://scenes/player.tscn\" type=\"PackedScene\" id=2]",
		"[ext_resource path=\"res://scenes/moving_platform.tscn\" type=\"PackedScene\" id=3]",
		"[ext_resource path=\"res://scripts/spawn_manager.gd\" type=\"Script\" id=4]",
		"[ext_resource path=\"res://scripts/spawn_marker.gd\" type=\"Script\" id=5]",
		"[ext_resource path=\"res://scenes/checkpoint.tscn\" type=\"PackedScene\" id=6]",
		"[ext_resource path=\"res://scenes/door.tscn\" type=\"PackedScene\" id=7]",
		"[ext_resource path=\"res://scenes/big_door.tscn\" type=\"PackedScene\" id=8]", "",
		"[node name=\"%s\" type=\"Node2D\"]" % _pascal(level["identifier"]), "",
		"[node name=\"Ground\" type=\"TileMap\" parent=\".\"]",
		"tile_set = ExtResource( 1 )",
		"cell_size = Vector2( 16, 16 )",
		"format = 1",
		"tile_data = PoolIntArray( %s )" % tile_data, "",
		"[node name=\"Spawns\" type=\"Node2D\" parent=\".\"]",
		"script = ExtResource( 4 )"]
	lines += ents["markers"] + ents["player"] + ents["checkpoints"] \
		+ ents["doors"] + ents["platforms"]
	return "\n".join(lines) + "\n"

func _entities(level: Dictionary) -> Dictionary:
	var out := {"markers": [], "player": [], "checkpoints": [],
		"doors": [], "platforms": []}
	var counts := {}
	for e in _layer(level, "Entities").get("entityInstances", []):
		var name: String = e["__identifier"]
		counts[name] = counts.get(name, 0) + 1
		var node_name := "%s_%d" % [name, counts[name]]
		var pos := Vector2(e["px"][0], e["px"][1])
		match name:
			"PlayerStart":
				out["player"] += _player_node(pos, level)
			"Checkpoint":
				out["checkpoints"] += _checkpoint_node(node_name, pos)
			"Door":
				out["doors"] += _door_node(node_name, pos, e)
			"BigDoor":
				out["doors"] += _big_door_node(node_name, pos, e)
			"MovingPlatform":
				out["platforms"] += _platform_node(node_name, pos, e)
			_:
				out["markers"] += _marker_node(node_name, pos, e)
	return out

func _fields(e: Dictionary) -> Dictionary:
	var f := {}
	for fi in e.get("fieldInstances", []):
		f[fi["__identifier"]] = fi["__value"]
	return f

func _marker_node(node_name: String, pos: Vector2, e: Dictionary) -> Array:
	var f := _fields(e)
	return ["", "[node name=\"%s\" type=\"Position2D\" parent=\"Spawns\"]" % node_name,
		"position = Vector2( %s, %s )" % [pos.x, pos.y],
		"script = ExtResource( 5 )",
		"character = \"%s\"" % f.get("character", "skeleton"),
		"hp = %d" % f.get("hp", 1),
		"speed = %s" % f.get("speed", 0.0),
		"patrol_min = %s" % f.get("patrol_min", 0),
		"patrol_max = %s" % f.get("patrol_max", 0),
		"facing = %d" % f.get("facing", -1),
		"respawn = %s" % str(f.get("respawn", true)).to_lower()]

func _player_node(pos: Vector2, level: Dictionary) -> Array:
	# Camera limits pin the view to the level bounds - without
	# limit_bottom the camera follows the player into pits and the
	# off-screen fall death (player.gd _check_fell) can never fire.
	return ["", "[node name=\"Player\" parent=\".\" instance=ExtResource( 2 )]",
		"position = Vector2( %s, %s )" % [pos.x, pos.y], "",
		"[node name=\"Camera\" parent=\"Player\" index=\"2\"]",
		"limit_left = 0",
		"limit_top = 0",
		"limit_right = %d" % level["pxWid"],
		"limit_bottom = %d" % level["pxHei"]]

func _checkpoint_node(node_name: String, pos: Vector2) -> Array:
	return ["",
		"[node name=\"%s\" parent=\".\" instance=ExtResource( 6 )]" % node_name,
		"position = Vector2( %s, %s )" % [pos.x, pos.y]]

func _door_node(node_name: String, pos: Vector2, e: Dictionary) -> Array:
	var f := _fields(e)
	return ["",
		"[node name=\"%s\" parent=\".\" instance=ExtResource( 7 )]" % node_name,
		"position = Vector2( %s, %s )" % [pos.x, pos.y],
		"id = \"%s\"" % f.get("id", ""),
		"to = \"%s\"" % f.get("to", ""),
		"requires = \"%s\"" % f.get("requires", "")]

func _big_door_node(node_name: String, pos: Vector2, e: Dictionary) -> Array:
	var f := _fields(e)
	return ["",
		"[node name=\"%s\" parent=\".\" instance=ExtResource( 8 )]" % node_name,
		"position = Vector2( %s, %s )" % [pos.x, pos.y],
		"id = \"%s\"" % f.get("id", ""),
		"to = \"%s\"" % f.get("to", ""),
		"requires = \"%s\"" % f.get("requires", "")]

func _platform_node(node_name: String, pos: Vector2, e: Dictionary) -> Array:
	var f := _fields(e)
	var off: Dictionary = f.get("offset", {"cx": 1, "cy": 0})
	return ["", "[node name=\"%s\" parent=\".\" instance=ExtResource( 3 )]" % node_name,
		"position = Vector2( %s, %s )" % [pos.x, pos.y],
		"offset = Vector2( %d, %d )" % [off["cx"] * 16, off["cy"] * 16],
		"speed = %s" % f.get("speed", 30.0),
		"wait = %s" % f.get("wait", 0.5)]

func _pascal(ident: String) -> String:
	var out := ""
	for part in ident.split("_"):
		out += part.capitalize()
	return out

func _save(path: String, text: String) -> int:
	var f := File.new()
	var err := f.open(path, File.WRITE)
	if err == OK:
		f.store_string(text)
		f.close()
	else:
		push_error("cannot write " + path)
	return err

# Generates res://assets/environment/cemetery/cemetery.tres
# Run: godot --no-window --path godot -s tools/gen_cemetery_tileset.gd
extends SceneTree

const TS_PATH := "res://assets/environment/cemetery/cemetery.tres"

func _init() -> void:
	var ts := TileSet.new()
	var tex: Texture = load("res://assets/environment/cemetery/tileset.png")
	_add(ts, 0, "ground_strip", tex, Rect2(64, 55, 96, 41), [Rect2(0, 16, 96, 25)])
	_add(ts, 1, "platform", tex, Rect2(304, 16, 96, 48), [Rect2(0, 14, 96, 34)])
	_add(ts, 2, "pillar", tex, Rect2(224, 48, 32, 96), [Rect2(0, 0, 32, 96)])
	_add(ts, 3, "clump_a", tex, Rect2(16, 64, 32, 48), [Rect2(0, 7, 32, 41)])
	_add(ts, 4, "clump_b", tex, Rect2(176, 64, 32, 48), [Rect2(0, 7, 32, 41)])
	_add(ts, 5, "vines", tex, Rect2(260, 64, 24, 32), [])
	_add(ts, 6, "mound", tex, Rect2(278, 71, 148, 73), [Rect2(0, 40, 148, 33)])
	var err := ResourceSaver.save(TS_PATH, ts)
	print("saved ", TS_PATH, " err=", err)
	quit(err)

func _add(ts: TileSet, id: int, tname: String, tex: Texture,
		region: Rect2, solids: Array) -> void:
	ts.create_tile(id)
	ts.tile_set_name(id, tname)
	ts.tile_set_texture(id, tex)
	ts.tile_set_region(id, region)
	var shapes := []
	for r in solids:
		var s := RectangleShape2D.new()
		s.extents = r.size / 2
		shapes.append({
			"shape": s,
			"shape_transform": Transform2D(0.0, r.position + r.size / 2),
			"one_way": false,
			"one_way_margin": 1.0,
			"autotile_coord": Vector2(),
		})
	ts.tile_set_shapes(id, shapes)

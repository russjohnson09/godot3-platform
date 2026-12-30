extends "res://addons/gut/test.gd"

# POC level: TileMap drives both visuals and collision - painted
# cells carry their TileSet shapes, no manual StaticBody2Ds.

const POC_SCENE := "res://scenes/tests/poc_level.tscn"

var _scene: Node2D = null

func before_each() -> void:
	_scene = add_child_autofree(load(POC_SCENE).instance())

func _settle(frames: int) -> void:
	for _i in frames:
		yield(get_tree(), "physics_frame")

func test_tilemap_paints_floor_and_features() -> void:
	var tm: TileMap = _scene.get_node("Ground")
	assert_eq(tm.tile_set.tile_get_name(tm.get_cell(0, 9)), "ground_strip")
	assert_eq(tm.tile_set.tile_get_name(tm.get_cell(42, 9)), "ground_strip")
	assert_eq(tm.tile_set.tile_get_name(tm.get_cell(5, 5)), "platform")
	assert_eq(tm.tile_set.tile_get_name(tm.get_cell(23, 6)), "pillar")

func test_player_lands_on_tile_floor() -> void:
	var p: KinematicBody2D = _scene.get_node("Player")
	yield(_settle(60), "completed")
	assert_true(p.is_on_floor())
	assert_almost_eq(p.position.y, 160.0, 2.0)

func test_pillar_blocks_movement() -> void:
	var p: KinematicBody2D = _scene.get_node("Player")
	yield(_settle(60), "completed")
	p.position = Vector2(360, 160)
	Input.action_press("ui_right")
	yield(_settle(60), "completed")
	Input.action_release("ui_right")
	assert_lt(p.position.x, 368.0)

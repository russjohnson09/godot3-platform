extends "res://addons/gut/test.gd"

# POC level: TileMap drives both visuals and collision - painted
# cells carry their TileSet shapes, no manual StaticBody2Ds. Terrain
# is the SASET blob-47 sheet painted as autotile subtiles.

const POC_SCENE := "res://scenes/tests/poc_level.tscn"

var _scene: Node2D = null

func before_each() -> void:
	_scene = add_child_autofree(load(POC_SCENE).instance())

func _settle(frames: int) -> void:
	for _i in frames:
		yield(get_tree(), "physics_frame")

func test_tilemap_paints_floor_and_features() -> void:
	var tm: TileMap = _scene.get_node("Ground")
	assert_eq(tm.get_cell(0, 9), 0)   # floor span
	assert_eq(tm.get_cell(44, 9), 0)  # right span
	assert_eq(tm.get_cell(7, 5), 0)   # shelf over the slide tunnel
	assert_eq(tm.get_cell(22, 7), 0)  # pillar
	assert_eq(tm.get_cell(18, 9), -1) # pit stays unpainted

func test_player_lands_on_tile_floor() -> void:
	var p: KinematicBody2D = _scene.get_node("Player")
	yield(_settle(60), "completed")
	assert_true(p.is_on_floor())
	# full-cell solids: surface is the flat top of row 9 -> y144
	assert_between(p.position.y, 143.0, 146.0)

func test_pillar_blocks_movement() -> void:
	var p: KinematicBody2D = _scene.get_node("Player")
	yield(_settle(60), "completed")
	p.position = Vector2(330, 120)
	yield(_settle(20), "completed")
	Input.action_press("ui_right")
	yield(_settle(60), "completed")
	Input.action_release("ui_right")
	# pillar face at x352; the player stops a half-width short of it
	assert_lt(p.position.x, 352.0)

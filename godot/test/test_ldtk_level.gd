extends "res://addons/gut/test.gd"

# LDtk pipeline: scenes/ldtk_generated/_level_1.tscn is generated
# from levels/level_1.ldtk by tools/ldtk_to_level.gd - terrain comes
# from the Solid IntGrid through the SASET mask tables, entities
# become SpawnManager markers (docs/design/spawning.md). The
# hand-editable wrapper is scenes/level_1.tscn (inherits the
# generated scene).

const LEVEL_SCENE := "res://scenes/ldtk_generated/_level_1.tscn"
const WRAPPER_SCENE := "res://scenes/level_1.tscn"

var _scene: Node2D = null

func before_each() -> void:
	_scene = add_child_autofree(load(LEVEL_SCENE).instance())

func _settle(frames: int) -> void:
	for _i in frames:
		yield(get_tree(), "physics_frame")

func _spawns() -> Node:
	return _scene.get_node("Spawns")

func _record(marker_name: String) -> Dictionary:
	for s in _spawns()._spawns:
		if s["marker"].name == marker_name:
			return s
	return {}

func test_terrain_cells_from_intgrid() -> void:
	var tm: TileMap = _scene.get_node("Ground")
	assert_eq(tm.get_cell(0, 13), 0)    # start floor
	assert_eq(tm.get_cell(58, 11), 0)   # plateau surface
	assert_eq(tm.get_cell(66, 7), 0)    # floating shelf
	assert_eq(tm.get_cell(166, 13), 0)  # floor after last pit
	assert_eq(tm.get_cell(33, 13), -1)  # first pit stays empty
	assert_eq(tm.get_cell(93, 13), -1)  # second pit
	assert_eq(tm.get_cell(162, 13), -1) # third pit

func test_spawn_markers_carry_ldtk_fields() -> void:
	var markers := _spawns().get_children()
	assert_eq(markers.size(), 8)
	var hell_gato: Position2D = _spawns().get_node("Enemy_5")
	assert_eq(hell_gato.character, "hell-gato")
	assert_false(hell_gato.respawn)

func test_spawn_gate_instances_and_frees() -> void:
	var s := _record("Enemy_1")
	var view := Rect2(s["marker"].global_position - Vector2(64, 64),
		Vector2(128, 128))
	_spawns()._sync(view)
	assert_not_null(s["instance"])
	_spawns()._sync(Rect2(Vector2(99999, 99999), view.size))
	yield(_settle(2), "completed")
	assert_null(s["instance"])

func test_dead_spawn_resets_only_after_window_exit() -> void:
	var s := _record("Enemy_1")
	var view := Rect2(s["marker"].global_position - Vector2(64, 64),
		Vector2(128, 128))
	_spawns()._sync(view)
	_spawns()._on_enemy_died(null, s)          # killed in view
	_spawns()._sync(view)
	assert_null(s["instance"])                  # no instant respawn
	_spawns()._sync(Rect2(Vector2(99999, 99999), view.size))
	assert_false(s["dead"])                     # window exit reset it

func test_non_respawning_stays_dead() -> void:
	var s := _record("Enemy_5")  # hell-gato: respawn=false
	_spawns()._on_enemy_died(null, s)
	_spawns()._sync(Rect2(Vector2(99999, 99999), Vector2(10, 10)))
	assert_true(s["dead"])

func test_wrapper_scene_inherits_generated() -> void:
	var w: Node2D = add_child_autofree(load(WRAPPER_SCENE).instance())
	assert_not_null(w.get_node_or_null("Ground"))
	assert_not_null(w.get_node_or_null("Spawns"))
	assert_not_null(w.get_node_or_null("Player"))

func test_player_lands_on_converted_floor() -> void:
	var p: KinematicBody2D = _scene.get_node("Player")
	yield(_settle(60), "completed")
	assert_true(p.is_on_floor())
	assert_between(p.position.y, 206.0, 210.0)  # feet on row-13 top

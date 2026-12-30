extends "res://addons/gut/test.gd"

# LDtk pipeline: scenes/ldtk_generated/_level_1.tscn is generated
# from levels/level_1.ldtk by tools/ldtk_to_level.gd - terrain comes
# from the Solid IntGrid through the SASET mask tables, entities
# become SpawnManager markers (docs/design/spawning.md). The
# hand-editable wrapper is scenes/level_1.tscn (inherits the
# generated scene).

const LEVEL_SCENE := "res://scenes/ldtk_generated/_level_1.tscn"
const LEVEL2_SCENE := "res://scenes/ldtk_generated/_level_2.tscn"
const OVERWORLD_SCENE := "res://scenes/ldtk_generated/_overworld.tscn"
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

func test_player_camera_limited_to_level() -> void:
	var cam: Camera2D = _scene.get_node("Player/Camera")
	assert_eq(cam.limit_right, 3072)
	assert_eq(cam.limit_bottom, 320)

func test_level2_emits_checkpoints() -> void:
	_scene.free()  # both levels sit at world origin - isolate level 2
	var s2: Node2D = add_child_autofree(load(LEVEL2_SCENE).instance())
	assert_eq(s2.get_node("Checkpoint_1").position, Vector2(376, 272))
	assert_eq(s2.get_node("Checkpoint_2").position, Vector2(1528, 272))
	assert_eq(s2.get_node("Checkpoint_3").position, Vector2(2440, 224))
	assert_eq(s2.get_node("Player/Camera").limit_bottom, 384)

func test_fall_below_view_respawns_at_start() -> void:
	var p: KinematicBody2D = _scene.get_node("Player")
	yield(_settle(30), "completed")
	watch_signals(p)
	p.position = Vector2(300, 2000)  # deep below the level
	p.velocity.y = 200
	yield(_settle(10), "completed")
	assert_true(p.position.y < 400)
	# death fires, then the teleported player lands -> "land" too;
	# index 0 checks the first emission.
	assert_signal_emitted_with_parameters(p, "sfx", ["death"], 0)

func test_checkpoint_touched_then_fall_respawns_there() -> void:
	_scene.free()  # both levels sit at world origin - isolate level 2
	var s2: Node2D = add_child_autofree(load(LEVEL2_SCENE).instance())
	var p: KinematicBody2D = s2.get_node("Player")
	var cp: Node2D = s2.get_node("Checkpoint_1")
	yield(_settle(5), "completed")
	cp._on_body_entered(p)
	assert_eq(cp.get_node("Lamp").animation, "lighting")
	p.position = Vector2(cp.position.x, 2000)
	p.velocity.y = 200
	yield(_settle(10), "completed")
	assert_almost_eq(p.position.x, cp.position.x, 1.0)
	assert_almost_eq(p.position.y, cp.position.y, 1.0)

func test_overworld_doors_target_levels() -> void:
	_scene.free()
	var ow: Node2D = add_child_autofree(load(OVERWORLD_SCENE).instance())
	assert_eq(ow.get_node("Door_1").id, "level_1")
	assert_eq(ow.get_node("Door_1").to, "level_1")
	assert_eq(ow.get_node("Door_2").to, "level_2")

func test_level_exit_returns_to_its_overworld_door() -> void:
	assert_eq(_scene.get_node("Door_1").id, "exit")
	assert_eq(_scene.get_node("Door_1").to, "overworld/level_1")

func test_level2_door_locked_until_level_1_cleared() -> void:
	Session.cleared.clear()
	var ow: Node2D = add_child_autofree(load(OVERWORLD_SCENE).instance())
	var d: Node2D = ow.get_node("Door_2")
	assert_eq(d.requires, "level_1")
	assert_true(d._locked)
	Session.cleared["level_1"] = true
	d._process(0.0)
	assert_false(d._locked)
	Session.cleared.erase("level_1")

func test_locked_door_does_not_travel() -> void:
	Session.cleared.clear()
	var ow: Node2D = add_child_autofree(load(OVERWORLD_SCENE).instance())
	var d: Node2D = ow.get_node("Door_2")
	Session.arrive_door = ""
	d._inside = true
	Input.action_press("move_up")
	d._process(0.0)
	Input.action_release("move_up")
	assert_eq(Session.arrive_door, "")

func test_big_door_needs_all_levels_cleared() -> void:
	Session.cleared.clear()
	var ow: Node2D = add_child_autofree(load(OVERWORLD_SCENE).instance())
	var d: Node2D = ow.get_node("BigDoor_1")
	assert_eq(d.requires, "level_1,level_2")
	assert_eq(d.to, "overworld_2")
	assert_eq(d.get_node("Gems").get_child_count(), 2)
	assert_true(d._locked)
	Session.cleared["level_1"] = true
	d._process(0.0)
	assert_true(d._locked) # one gem still dim
	Session.cleared["level_2"] = true
	d._process(0.0)
	assert_false(d._locked)
	assert_eq(d.get_node("Gate").texture.region, Rect2(0, 0, 160, 160))
	Session.cleared.clear()

func test_door_lamp_lit_when_target_cleared() -> void:
	Session.cleared.clear()
	Session.cleared["level_1"] = true
	var ow: Node2D = add_child_autofree(load(OVERWORLD_SCENE).instance())
	assert_eq(ow.get_node("Door_1/Lamp").animation, "burning")
	assert_eq(ow.get_node("Door_2/Lamp").animation, "off")
	Session.cleared.erase("level_1")

func test_door_labels_target_name() -> void:
	_scene.free()
	var ow: Node2D = add_child_autofree(load(OVERWORLD_SCENE).instance())
	assert_eq(ow.get_node("Door_1/Label").text, "LEVEL 1")

func test_overworld_wrapper_music_on_bgm_bus() -> void:
	var w: Node2D = add_child_autofree(load("res://scenes/overworld.tscn").instance())
	# level.gd enforces the bus in code - an editor re-save stripping
	# the tscn prop must not silently move music off the bgm bus.
	assert_eq(w.get_node("Music").bus, "bgm")

func test_wrapper_has_pause_and_music() -> void:
	var w: Node2D = add_child_autofree(load(WRAPPER_SCENE).instance())
	var music: AudioStreamPlayer = w.get_node("Music")
	assert_not_null(music.stream)
	assert_true(music.stream is AudioStreamOGGVorbis)
	assert_eq(music.bus, "bgm")
	assert_true(music.autoplay)
	yield(get_tree(), "idle_frame")
	var pause: CanvasLayer = w.get_node("PauseMenu")
	assert_not_null(pause)
	assert_eq(pause.exit_scene, "res://scenes/overworld.tscn")

func test_arrive_door_spawns_player_at_it() -> void:
	_scene.free()
	Session.arrive_door = "level_2"
	var ow: Node2D = add_child_autofree(load(OVERWORLD_SCENE).instance())
	var p: KinematicBody2D = ow.get_node("Player")
	var d: Node2D = ow.get_node("Door_2")
	assert_almost_eq(p.position.x, d.position.x, 0.5)
	assert_almost_eq(p.position.y, d.position.y, 0.5)
	Session.arrive_door = ""

extends "res://addons/gut/test.gd"

# Player movement/animation/SFX. Input is injected with Input.action_press.

const PLAYER_SCENE := "res://scenes/player.tscn"
const SETTLE_FRAMES := 30

var _player: KinematicBody2D = null

func before_each() -> void:
	var floor_body := StaticBody2D.new()
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.extents = Vector2(120, 5)
	col.shape = shape
	floor_body.add_child(col)
	add_child_autofree(floor_body)
	_player = add_child_autofree(load(PLAYER_SCENE).instance())
	_player.position = Vector2(0, -30)

func after_each() -> void:
	for action in ["move_left", "move_right", "jump", "dash", "fire"]:
		Input.action_release(action)

func _settle() -> void:
	for _i in SETTLE_FRAMES:
		yield(get_tree(), "physics_frame")

func _press(action: String, frames := 2) -> void:
	Input.action_press(action)
	for _i in frames:
		yield(get_tree(), "physics_frame")
	Input.action_release(action)

func test_scene_loads():
	assert_not_null(load(PLAYER_SCENE), "player.tscn loads")

func test_falls_lands_and_idles():
	watch_signals(_player)
	yield(_settle(), "completed")
	assert_true(_player.is_on_floor(), "player lands on floor")
	assert_eq(_player.get_state(), "idle")
	assert_signal_emitted(_player, "sfx", "land sfx played")

func test_run_moves_and_anims():
	yield(_settle(), "completed")
	var start_x: float = _player.position.x
	Input.action_press("move_right")
	yield(_settle(), "completed")
	Input.action_release("move_right")
	gut.p("DIAG x=%s start=%s axis=%s L=%s R=%s floor=%s phys=%s state=%s" % [
		_player.position.x, start_x,
		Input.get_axis("move_left", "move_right"),
		Input.is_action_pressed("move_left"),
		Input.is_action_pressed("move_right"),
		_player.is_on_floor(),
		_player.is_physics_processing(),
		_player.get_state()])
	assert_gt(_player.position.x, start_x, "player moved right")
	assert_eq(_player.get_state(), "run")

func test_jump_leaves_floor():
	yield(_settle(), "completed")
	watch_signals(_player)
	yield(_press("jump"), "completed")
	for _i in 40:
		yield(get_tree(), "physics_frame")
	assert_signal_emitted_with_parameters(_player, "sfx", ["jump"], 0)
	var params = get_signal_parameters(_player, "sfx")
	assert_eq(params, ["land"], "landed again after jump")

func test_dash_moves_faster_than_run():
	yield(_settle(), "completed")
	watch_signals(_player)
	var start_x: float = _player.position.x
	yield(_press("dash", 1), "completed")
	for _i in 12:
		yield(get_tree(), "physics_frame")
	var dash_dx: float = _player.position.x - start_x
	assert_gt(dash_dx, 25.0, "dash covers ground fast")
	assert_signal_emitted_with_parameters(_player, "sfx", ["dash"], 0)
	yield(_settle(), "completed")

func test_fire_spawns_shot():
	yield(_settle(), "completed")
	var before: int = get_tree().get_nodes_in_group("shots").size()
	yield(_press("fire"), "completed")
	var after: int = get_tree().get_nodes_in_group("shots").size()
	assert_eq(after, before + 1, "one shot spawned")
	yield(_settle(), "completed")

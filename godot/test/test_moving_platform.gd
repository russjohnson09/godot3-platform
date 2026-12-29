extends "res://addons/gut/test.gd"

# Moving platform: ping-pong travel, and riders carried by floor velocity.

const PLAYER_SCENE := "res://scenes/player.tscn"
const PLATFORM_SCENE := "res://scenes/moving_platform.tscn"
const SETTLE_FRAMES := 30

var _player: KinematicBody2D = null
var _platform: StaticBody2D = null

func before_each() -> void:
	for action in ["move_left", "move_right", "jump", "dash", "fire"]:
		Input.action_release(action)

func after_each() -> void:
	for action in ["move_left", "move_right", "jump", "dash", "fire"]:
		Input.action_release(action)

# position/exports are set before add - writing position after
# add_child leaves the physics shape at (0,0) for one frame.
func _setup(offset: Vector2, speed := 40.0, wait := 0.0) -> void:
	_platform = load(PLATFORM_SCENE).instance()
	_platform.offset = offset
	_platform.speed = speed
	_platform.wait = wait
	_platform.position = Vector2(0, -30)
	add_child_autofree(_platform)
	_player = load(PLAYER_SCENE).instance()
	_player.position = Vector2(0, -60)
	add_child_autofree(_player)

func _settle() -> void:
	for _i in SETTLE_FRAMES:
		yield(get_tree(), "physics_frame")

func test_player_rides_platform_horizontally():
	_setup(Vector2(80, 0))
	yield(_settle(), "completed")
	var start: float = _player.position.x
	for _i in 60:
		yield(get_tree(), "physics_frame")
	assert_gt(_player.position.x, start + 30.0, "carried with the platform")

func test_player_rides_platform_up():
	_setup(Vector2(0, -60))
	yield(_settle(), "completed")
	var start: float = _player.position.y
	for _i in 60:
		yield(get_tree(), "physics_frame")
	assert_lt(_player.position.y, start - 30.0, "lifted by the platform")

func test_player_rides_very_fast_platform():
	# 400 px/s (4x run speed): the wait lets the rider land first,
	# then the platform launches - floor velocity must carry at speed.
	_setup(Vector2(300, 0), 400.0, 0.6)
	_player.position = Vector2(0, -33)  # feet on the platform top
	yield(_settle(), "completed")
	assert_true(_player.is_on_floor(), "standing on the platform")
	var start: float = _player.position.x
	for _i in 30:
		yield(get_tree(), "physics_frame")
	assert_gt(_player.position.x, start + 150.0, "carried at 400 px/s")

func test_jump_keeps_platform_momentum():
	# Jumping off a fast platform keeps its horizontal velocity - the
	# rider follows the platform through the air instead of lagging off.
	_setup(Vector2(300, 0), 400.0, 0.6)
	_player.position = Vector2(0, -33)
	yield(_settle(), "completed")
	for _i in 10:
		yield(get_tree(), "physics_frame")  # riding at platform speed
	Input.action_press("jump")
	for _i in 3:
		yield(get_tree(), "physics_frame")
	Input.action_release("jump")
	var x0: float = _player.position.x
	for _i in 10:
		yield(get_tree(), "physics_frame")
	assert_gt(_player.position.x - x0, 55.0,
		"airborne momentum ~ platform speed (400 px/s)")

func test_platform_returns_to_start():
	_setup(Vector2(30, 0), 60.0, 0.0)
	var max_x := 0.0
	var returned := false
	for _i in 120:
		yield(get_tree(), "physics_frame")
		max_x = max(max_x, _platform.position.x)
		if max_x > 25.0 and _platform.position.x < 5.0:
			returned = true
	assert_true(returned, "platform ping-pongs back toward its start")

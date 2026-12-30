extends "res://addons/gut/test.gd"

# Player movement/animation/SFX. Input is injected with Input.action_press.

const PLAYER_SCENE := "res://scenes/player.tscn"
const SETTLE_FRAMES := 30

var _player: KinematicBody2D = null

func before_each() -> void:
	for action in ["move_left", "move_right", "jump", "dash", "fire"]:
		Input.action_release(action)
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
	assert_gt(_player.position.x, start_x, "player moved right")
	assert_eq(_player.get_state(), "run")

func _double_tap(action: String) -> void:
	Input.action_press(action)
	yield(get_tree(), "physics_frame")
	Input.action_release(action)
	yield(get_tree(), "physics_frame")
	Input.action_press(action)

func test_hold_direction_runs_at_1x():
	yield(_settle(), "completed")
	Input.action_press("move_right")
	yield(_settle(), "completed")
	assert_eq(_player._sprint_dir, 0)
	assert_eq(_player.velocity.x, _player.run_speed)

func test_double_tap_sprints_at_2x_until_release():
	yield(_settle(), "completed")
	yield(_double_tap("move_right"), "completed")
	yield(_settle(), "completed")
	assert_eq(_player._sprint_dir, 1)
	assert_eq(_player.velocity.x, _player.run_speed * 2)
	Input.action_release("move_right")
	yield(get_tree(), "physics_frame")
	assert_eq(_player._sprint_dir, 0)
	assert_eq(_player.velocity.x, 0.0)

func test_sprint_cancelled_on_direction_change():
	yield(_settle(), "completed")
	yield(_double_tap("move_right"), "completed")
	yield(_settle(), "completed")
	Input.action_release("move_right")
	Input.action_press("move_left")
	yield(get_tree(), "physics_frame")
	assert_eq(_player._sprint_dir, 0)
	assert_eq(_player.velocity.x, -_player.run_speed)

func test_jump_leaves_floor():
	yield(_settle(), "completed")
	watch_signals(_player)
	yield(_press("jump"), "completed")
	for _i in 70:
		yield(get_tree(), "physics_frame")
	assert_signal_emitted_with_parameters(_player, "sfx", ["jump"], 0)
	var params = get_signal_parameters(_player, "sfx")
	assert_eq(params, ["land"], "landed again after jump")

func _apex_after_jump(press_frames: int) -> float:
	Input.action_press("jump")
	for _i in press_frames:
		yield(get_tree(), "physics_frame")
	Input.action_release("jump")
	var apex := 0.0
	for _i in 70:
		yield(get_tree(), "physics_frame")
		apex = min(apex, _player.position.y)
	yield(_settle(), "completed")
	return apex

func test_jump_height_scales_with_press_time():
	# Held jump reaches full height; a tap cuts the rise short.
	yield(_settle(), "completed")
	var full: float = yield(_apex_after_jump(30), "completed")
	var tap: float = yield(_apex_after_jump(1), "completed")
	assert_gt(tap, full + 40.0, "released jump rises much lower than held")

func test_dash_retreats_backward():
	yield(_settle(), "completed")
	watch_signals(_player)
	var start_x: float = _player.position.x
	yield(_press("dash", 15), "completed")  # hold for the full dash
	for _i in 12:
		yield(get_tree(), "physics_frame")
	var dash_dx: float = _player.position.x - start_x
	assert_lt(dash_dx, -25.0, "dash retreats opposite to facing")
	assert_signal_emitted_with_parameters(_player, "sfx", ["dash"], 0)
	yield(_settle(), "completed")

func _dash_distance(press_frames: int) -> float:
	var start: float = _player.position.x
	Input.action_press("dash")
	for _i in press_frames:
		yield(get_tree(), "physics_frame")
	Input.action_release("dash")
	for _i in 15:
		yield(get_tree(), "physics_frame")
	yield(_settle(), "completed")
	return abs(_player.position.x - start)

func test_dash_length_scales_with_press_time():
	# Held dash runs the full DASH_TIME; a tap is cut to DASH_MIN_TIME.
	yield(_settle(), "completed")
	var tap: float = yield(_dash_distance(3), "completed")
	var held: float = yield(_dash_distance(15), "completed")
	assert_lt(tap, 28.0, "released dash is cut short")
	assert_gt(held, tap + 8.0, "held dash travels farther than a tap")

func _slab(center: Vector2, extents: Vector2) -> void:
	# Low ceiling: StaticBody2D on the world layer.
	var slab := StaticBody2D.new()
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.extents = extents
	col.shape = shape
	col.position = center
	slab.add_child(col)
	add_child_autofree(slab)

func test_walk_blocked_by_low_ceiling():
	# 30 px gap over the floor - the 55 px standing body can't fit.
	_slab(Vector2(65, -39), Vector2(35, 4))
	yield(_settle(), "completed")
	Input.action_press("move_right")
	for _i in 60:
		yield(get_tree(), "physics_frame")
	Input.action_release("move_right")
	assert_lt(_player.position.x, 30.0, "standing body can't fit the gap")

func test_slide_continues_until_standing_fits():
	# Same gap - the 24 px slide body fits; when the dash ends with
	# no headroom the slide keeps the last input direction until clear.
	# Dash is a backdash: face away from the tunnel to slide into it.
	_slab(Vector2(65, -39), Vector2(35, 4))
	yield(_settle(), "completed")
	Input.action_press("move_left")
	for _i in 3:
		yield(get_tree(), "physics_frame")
	Input.action_release("move_left")
	yield(_press("dash", 15), "completed")  # held dash reaches the tunnel mouth
	var saw_blocked := false
	for _i in 80:
		yield(get_tree(), "physics_frame")
		if _player._dash_timer <= 0 and _player._sliding:
			saw_blocked = true
			assert_eq(_player.get_state(), "crouch",
				"keeps sliding while the ceiling blocks standing")
	Input.action_release("move_right")
	assert_true(saw_blocked, "slide auto-continued past the dash timer")
	assert_gt(_player.position.x, 100.0, "slid under the ceiling to the far side")

func test_coyote_jump_fires_just_after_ledge():
	# Jump pressed shortly after stepping off the floor still fires.
	yield(_settle(), "completed")
	_player.position = Vector2(-110, -5)  # a step from the floor edge
	Input.action_press("move_left")
	for _i in 30:
		yield(get_tree(), "physics_frame")
		if not _player.is_on_floor():
			break
	Input.action_release("move_left")
	assert_false(_player.is_on_floor(), "walked off the ledge")
	for _i in 3:  # inside the coyote window
		yield(get_tree(), "physics_frame")
	yield(_press("jump"), "completed")
	for _i in 10:
		yield(get_tree(), "physics_frame")
	assert_lt(_player.velocity.y, 0.0, "coyote jump fired")
	assert_eq(_player.get_state(), "jump")

func test_late_jump_after_ledge_does_not_fire():
	# Past the coyote window the jump buffer alone doesn't lift you.
	yield(_settle(), "completed")
	_player.position = Vector2(-110, -5)
	Input.action_press("move_left")
	for _i in 30:
		yield(get_tree(), "physics_frame")
		if not _player.is_on_floor():
			break
	Input.action_release("move_left")
	for _i in 15:  # well past the coyote window
		yield(get_tree(), "physics_frame")
	yield(_press("jump"), "completed")
	for _i in 10:
		yield(get_tree(), "physics_frame")
	assert_gt(_player.velocity.y, 0.0, "kept falling - no late jump")

func test_airborne_slide_forces_stand_after_half_second():
	# A long-held dash keeps _sliding alive past the ledge; half a
	# second off the floor breaks the crouch and gravity takes over.
	_player.dash_time = 5.0
	yield(_settle(), "completed")
	_player.position = Vector2(-105, -5)  # a step from the floor edge
	Input.action_press("dash")
	var saw_airborne_slide := false
	for _i in 60:
		yield(get_tree(), "physics_frame")
		if _player._sliding and not _player.is_on_floor():
			saw_airborne_slide = true
	Input.action_release("dash")
	assert_true(saw_airborne_slide, "slide glided past the ledge")
	assert_false(_player._sliding, "air time broke the crouch")
	assert_eq(_player.get_state(), "fall")

func test_airborne_timeout_does_not_stand_into_ceiling():
	# Gliding under a ceiling past a ledge: the air timeout fires while
	# blocked - the headroom check must still prevent standing up.
	_slab(Vector2(-180, -39), Vector2(70, 4))  # ceiling over the floor edge and the void
	_player.dash_time = 5.0
	yield(_settle(), "completed")
	Input.action_press("dash")  # held dash slides left, under, then off the ledge
	var saw_timeout_blocked := false
	for _i in 90:
		yield(get_tree(), "physics_frame")
		if not _player.is_on_floor() and _player._air_time > 0.5:
			saw_timeout_blocked = true
			assert_true(_player._sliding,
				"air timeout fired while blocked - still sliding, no stand-up")
			break
	Input.action_release("dash")
	assert_true(saw_timeout_blocked,
		"slide was airborne past the timeout while under the ceiling")

func test_attack_stops_movement():
	# A swing roots the hero - run input is ignored while it plays out.
	yield(_settle(), "completed")
	Input.action_press("move_right")
	for _i in 5:
		yield(get_tree(), "physics_frame")
	var start_x: float = _player.position.x
	Input.action_press("fire")
	for _i in 10:
		yield(get_tree(), "physics_frame")
	assert_eq(_player.get_state(), "attack")
	assert_eq(_player.velocity.x, 0.0, "attack zeroes horizontal movement")
	assert_lt(_player.position.x - start_x, 2.0,
		"player did not advance during the swing")
	Input.action_release("fire")
	Input.action_release("move_right")

func test_fire_plays_melee_attack():
	yield(_settle(), "completed")
	watch_signals(_player)
	yield(_press("fire"), "completed")
	for _i in 12:
		yield(get_tree(), "physics_frame")
	assert_eq(_player.get_state(), "attack", "attack anim plays")
	assert_signal_emitted_with_parameters(_player, "sfx", ["attack"], 0)
	yield(_settle(), "completed")

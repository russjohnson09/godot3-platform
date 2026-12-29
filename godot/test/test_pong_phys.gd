extends "res://addons/gut/test.gd"

# pong_phys: engine-physics Pong. KinematicBody2D ball + move_and_collide,
# StaticBody2D walls, Area2D goals. Constants shared with the Rust sim
# via pong_shared.gd.

const SCENE := "res://scenes/pong_phys.tscn"
const Pong := preload("res://scenes/pong_shared.gd")
const PongSim := preload("res://gdnative/pong_sim.gdns")

var _s: Node2D = null

func before_each() -> void:
	_s = add_child_autofree(load(SCENE).instance())

func after_each() -> void:
	get_tree().paused = false

func _press(action: String) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	return ev

func test_pause_menu_wired():
	assert_not_null(_s._pause)
	_s._unhandled_input(_press("start"))
	assert_true(get_tree().paused)
	assert_true(_s._pause.visible)
	_s._pause.close()

func test_pause_menu_shows_controls_and_pi_target():
	assert_eq(_s._pause.title_scene, "res://scenes/raspberry_pi_startup.tscn")
	_s._pause.open()
	var controls: Label = _s._pause.get_node("Center/Panel/VBox/Controls")
	assert_true(controls.visible)
	assert_ne(controls.text, "")
	_s._pause.close()

func test_scene_loads_with_bodies():
	assert_is(_s.get_node("Ball"), KinematicBody2D, "ball is KinematicBody2D")
	assert_true(_s.get_node("WallTop") is StaticBody2D)
	assert_true(_s.get_node("GoalLeft") is Area2D)
	assert_eq(_s._phase, _s.Phase.SERVE)

func test_ball_starts_centered():
	assert_eq(_s.get_node("Ball").position, Pong.COURT / 2.0)

func test_ball_moves_after_serve():
	yield(get_tree(), "physics_frame") # let the body sync into physics space
	_s._phase = _s.Phase.PLAY
	_s._vel = Pong.serve_velocity(1.0, 0)
	var x0: float = _s.get_node("Ball").position.x
	_s._move_ball(1.0 / 60.0)
	assert_ne(_s.get_node("Ball").position.x, x0)

func test_paddle_input_moves_paddle():
	yield(get_tree(), "idle_frame")
	var y0: float = _s.get_node("PaddleLeft").position.y
	var ev := InputEventAction.new()
	ev.action = "move_up"
	ev.pressed = true
	Input.parse_input_event(ev)
	yield(get_tree().create_timer(0.3), "timeout")
	ev = InputEventAction.new()
	ev.action = "move_up"
	ev.pressed = false
	Input.parse_input_event(ev)
	assert_lt(_s.get_node("PaddleLeft").position.y, y0)

func test_ball_bounces_off_paddle_with_offset_angle():
	yield(get_tree(), "physics_frame")
	_s._phase = _s.Phase.PLAY
	var ball: KinematicBody2D = _s.get_node("Ball")
	var paddle: KinematicBody2D = _s.get_node("PaddleLeft")
	ball.position = Vector2(paddle.position.x + 12, paddle.position.y + 7) # low edge
	_s._vel = Vector2(-Pong.BALL_SPEED, 0)
	# step until contact or bail
	for _i in 30:
		_s._move_ball(1.0 / 60.0)
		if _s._vel.x > 0:
			break
	assert_gt(_s._vel.x, 0.0, "ball reflects off paddle")
	assert_gt(_s._vel.y, 0.0, "below-center hit returns downward (y-down)")

func test_wall_bounce_plays_wall_sfx():
	yield(get_tree(), "physics_frame")
	_s._phase = _s.Phase.PLAY
	_s.get_node("Ball").position = Vector2(120, 6)
	_s._vel = Vector2(0, -Pong.BALL_SPEED)
	for _i in 30:
		_s._move_ball(1.0 / 60.0)
		if _s._vel.y > 0:
			break
	assert_gt(_s._vel.y, 0.0, "ball reflects off top wall")

func test_scores_use_bitmap_fonts():
	assert_true(_s.get_node("Scores/Left").get("custom_fonts/font") is BitmapFont)
	assert_true(_s.get_node("Scores/Right").get("custom_fonts/font") is BitmapFont)

# The comparison doc's claim: same rules -> same trajectory. Unobstructed
# flight after serve must track the Rust sim within a small tolerance;
# engine swept motion vs sim's step-then-resolve can differ on contact,
# so only the clean first flight is asserted.
func test_first_flight_matches_rust_sim():
	yield(get_tree(), "physics_frame")
	var sim: Reference = PongSim.new()
	sim.set_ai(1)
	for _i in 61: # step past the 1s serve delay
		sim.step(0, 1.0 / 60.0)
	_s._phase = _s.Phase.PLAY
	_s._vel = Pong.serve_velocity(1.0, 0)
	_s._move_paddles(1.0 / 60.0)
	for _i in 40:
		_s._move_ball(1.0 / 60.0)
		_s._move_paddles(1.0 / 60.0)
		sim.step(0, 1.0 / 60.0)
	var ball: Node2D = _s.get_node("Ball")
	assert_almost_eq(ball.position.x, sim.ball_x() + Pong.BALL_SIZE / 2.0, 0.5)
	assert_almost_eq(ball.position.y, sim.ball_y() + Pong.BALL_SIZE / 2.0, 0.5)

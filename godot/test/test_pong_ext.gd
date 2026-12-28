extends "res://addons/gut/test.gd"

# pong_ext: GDNative-sim Pong. The Rust library owns game state; the
# scene forwards input and syncs sprites/score from it.

const SCENE := "res://scenes/pong_ext.tscn"
const COURT := Vector2(240, 160)
const BALL_SIZE := 8.0
const PADDLE_H := 18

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

func test_pause_menu_shows_controls_and_pi_target():
	assert_eq(_s._pause.title_scene, "res://scenes/raspberry_pi_startup.tscn")
	_s._pause.open()
	var controls: Label = _s._pause.get_node("Center/Panel/VBox/Controls")
	assert_true(controls.visible)
	assert_ne(controls.text, "")
	_s._pause.close()

func test_gdnative_sim_instantiates():
	assert_not_null(_s._sim, "PongSim NativeScript instantiates")
	assert_eq(_s._sim.phase(), 0, "starts in Serve phase")
	assert_eq(_s._sim.score(0), 0)
	assert_eq(_s._sim.score(1), 0)

func test_sim_ball_starts_centered():
	assert_almost_eq(_s._sim.ball_x(), (COURT.x - BALL_SIZE) / 2.0, 0.001)
	assert_almost_eq(_s._sim.ball_y(), (COURT.y - BALL_SIZE) / 2.0, 0.001)

func test_sprites_sync_to_sim_state():
	_s._sync()
	var ball: Sprite = _s.get_node("Ball")
	assert_almost_eq(ball.position.x, _s._sim.ball_x() - 0.5, 0.01)
	assert_eq(_s.get_node("PaddleLeft").position.y, _s._sim.paddle_left_y())
	assert_eq(_s.get_node("PaddleRight").position.y, _s._sim.paddle_right_y())

func test_ball_moves_after_serve_delay():
	yield(get_tree(), "idle_frame")
	var start_x: float = _s._sim.ball_x()
	# serve takes ~1s; step the sim enough frames to be past it
	for _i in 90:
		_s._sim.step(0, 1.0 / 60.0)
	_s._sync()
	assert_ne(_s._sim.ball_x(), start_x, "ball launches after serve delay")

func test_paddle_input_moves_paddle():
	yield(get_tree(), "idle_frame")
	var y0: float = _s._sim.paddle_left_y()
	var ev := InputEventAction.new()
	ev.action = "move_up"
	ev.pressed = true
	Input.parse_input_event(ev)
	yield(get_tree().create_timer(0.3), "timeout")
	ev = InputEventAction.new()
	ev.action = "move_up"
	ev.pressed = false
	Input.parse_input_event(ev)
	assert_lt(_s._sim.paddle_left_y(), y0, "move_up drives P1 paddle up")

func test_score_labels_use_bitmap_fonts():
	assert_true(_s.get_node("Scores/Left").get("custom_fonts/font") is BitmapFont)
	assert_true(_s.get_node("Scores/Right").get("custom_fonts/font") is BitmapFont)

func test_court_geometry_matches_sim():
	var ball: Sprite = _s.get_node("Ball")
	assert_eq(ball.region_rect.size.y, BALL_SIZE)
	assert_eq(_s.get_node("PaddleLeft").texture.get_size().y, PADDLE_H)

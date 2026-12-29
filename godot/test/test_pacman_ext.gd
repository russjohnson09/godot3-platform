extends "res://addons/gut/test.gd"

# pacman_ext: GDNative-sim Pac-Man. The Rust library owns all state;
# the scene forwards input, draws the maze, positions sprites, and
# plays audio from step() event flags.

const SCENE := "res://scenes/pacman_ext.tscn"
const TILE := 8.0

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
	assert_not_null(_s._sim, "PacmanSim NativeScript instantiates")
	assert_eq(_s._sim.phase(), 0, "starts in READY phase")
	assert_eq(_s._sim.score(), 0)
	assert_eq(_s._sim.dots_left(), 244)

func test_maze_view_data_built():
	# _build_maze caches wall segments + dot cells from sim.maze()
	assert_eq(_s._dots.size() + _s._pills.size(), 244)
	assert_eq(_s._pills.size(), 4)
	assert_gt(_s._wall_segs.size(), 100, "wall outline segments cached")

func test_sprites_sync_to_sim_state():
	_s._sync()
	assert_almost_eq(_s.get_node("Maze/Pac").position.x, _s._sim.pac_x(), 0.01)
	assert_almost_eq(_s.get_node("Maze/Pac").position.y, _s._sim.pac_y(), 0.01)
	for i in 4:
		var spr: Sprite = _s.get_node("Maze").get_child(i + 1)
		assert_almost_eq(spr.position.x, _s._sim.ghost_x(i), 0.01)
		assert_almost_eq(spr.position.y, _s._sim.ghost_y(i), 0.01)

func test_pac_moves_after_ready():
	var x0: float = _s._sim.pac_x()
	for _i in 200:
		_s._sim.step(1) # LEFT
	_s._sync()
	assert_eq(_s._sim.phase(), 1, "PLAY phase after READY")
	assert_lt(_s._sim.pac_x(), x0, "pac moved left")

func test_score_label_updates():
	for _i in 300:
		_s._sim.step(1)
	_s._sync()
	assert_eq(_s.get_node("Score").text, str(_s._sim.score()))
	assert_gt(_s._sim.score(), 0, "pac ate dots walking left")

func test_dot_removed_from_view_when_eaten():
	var before: int = _s._dots.size()
	for _i in 400:
		var events: int = _s._sim.step(1)
		if events & 1: # EV_DOT
			_s._remove_dot()
	_s._sync()
	assert_lt(_s._dots.size(), before, "eaten dots leave the view grid")

func test_banner_shows_ready_then_game_over():
	_s._sync()
	assert_eq(_s.get_node("Banner").text, "READY!")
	assert_true(_s.get_node("Banner").visible)
	# An idle pac loses all 3 lives to the ghosts within ~10k frames.
	for _i in 30000:
		_s._sim.step(0)
		if _s._sim.phase() == 4: # P_GAME_OVER
			break
	_s._sync()
	assert_eq(_s._sim.phase(), 4, "idle pac reaches game over")
	assert_eq(_s.get_node("Banner").text, "GAME OVER")

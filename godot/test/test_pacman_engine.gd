extends "res://addons/gut/test.gd"

# pacman_engine: pure-GDScript Pac-Man. pacman_engine_sim owns the
# same rules/state as the Rust sim but routes ghosts through Godot's
# AStar2D instead of the arcade's greedy tile-decision rule.

const SCENE := "res://scenes/pacman_engine.tscn"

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

func test_engine_sim_instantiates():
	assert_not_null(_s._sim, "GDScript engine sim instantiates")
	assert_eq(_s._sim.phase(), 0, "starts in READY phase")
	assert_eq(_s._sim.score(), 0)
	assert_eq(_s._sim.dots_left(), 244)

func test_maze_view_data_built():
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

func test_astar_routes_between_tiles():
	# AStar graph covers the walkable maze: a path exists across it
	# and the first hop is a real direction.
	var route: Array = _s._sim._route(Vector2(1, 1), Vector2(26, 29))
	assert_gt(route[0], 20.0, "path spans the maze")
	assert_between(route[1], 0, 3, "first hop is a DIR_* index")

func test_astar_prefers_tunnel_when_shorter():
	# From the left mouth to the right side of the maze the wrap
	# tunnel (~2 cost) beats walking around the long way.
	var dir: int = _s._sim._astar_dir(Vector2(0, 14), Vector2(20, 14))
	assert_eq(dir, 0, "at the left tunnel mouth the path dives LEFT")
	# And coming from the right mouth the mirror holds.
	dir = _s._sim._astar_dir(Vector2(27, 14), Vector2(7, 14))
	assert_eq(dir, 2, "at the right tunnel mouth the path dives RIGHT")

func test_ghosts_leave_house_and_navigate():
	# Ghosts pathfind out of the house and toward pac: after ~15s of
	# play at least one active ghost has closed in on the start lane.
	for _i in 1200:
		_s._sim.step(1)
	var states := []
	for i in 4:
		states.append(_s._sim.ghost_state(i))
	assert_has(states, 2, "at least one ghost is ACTIVE (out of the house)")

func test_banner_shows_ready_then_game_over():
	_s._sync()
	assert_eq(_s.get_node("Banner").text, "READY!")
	assert_true(_s.get_node("Banner").visible)
	# An idle pac loses all 3 lives to pathfinding ghosts even faster.
	for _i in 30000:
		_s._sim.step(0)
		if _s._sim.phase() == 4: # P_GAME_OVER
			break
	_s._sync()
	assert_eq(_s._sim.phase(), 4, "idle pac reaches game over")
	assert_eq(_s.get_node("Banner").text, "GAME OVER")

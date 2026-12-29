extends Node2D

# Pac-Man — shared view layer. Renders the board, positions sprites,
# and plays audio from step() event flags for any "sim" object that
# exposes the pacman-sim API (maze/pac_x/ghost_x/step/phase/...).
# Subclasses supply the brain via _make_sim(): the GDNative Rust sim
# for pacman_ext, the GDScript AStar core for pacman_engine.
# See docs/pacman/faithful-sim.md + engine-pathfinding.md.

const TOUCH_CONTROLS := preload("res://scenes/touch_controls.tscn")
const TOUCH_CONTROLS_GD := preload("res://scenes/touch_controls.gd")
const PAUSE_MENU := preload("res://scenes/pause_menu.tscn")

# mirror rust/pacman-sim/src/sim.rs
const IN_LEFT := 1
const IN_UP := 2
const IN_RIGHT := 4
const IN_DOWN := 8
const DIR_DXDY := [Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0), Vector2(0, 1)]
const EV_DOT := 1
const EV_ENERGIZER := 2
const EV_GHOST_EATEN := 4
const EV_FRUIT_SPAWN := 8
const EV_FRUIT_EATEN := 16
const EV_DEATH := 32
const EV_EXTRA_LIFE := 64
const EV_LEVEL_CLEAR := 128
const EV_GAME_OVER := 256
const T_DOT := 2
const T_ENERGIZER := 3
const T_DOOR := 4
const G_EYES := 3
const G_ENTERING := 4
const M_FRIGHT := 2
const P_READY := 0
const P_DYING := 2
const P_LEVEL_CLEAR := 3
const P_GAME_OVER := 4

const COLS := 28
const ROWS := 31
const TILE := 8.0
const MAZE_SCALE := 0.6
const SPRITE_SCALE := TILE * 1.6 / 64.0
const WALL_COLOR := Color(0.2, 0.27, 1.0)
const DOOR_COLOR := Color(1.0, 0.72, 0.85)
const DOT_COLOR := Color(1.0, 0.85, 0.6)
const FRIGHT_COLOR := Color(0.13, 0.26, 1.0)
const EYES_COLOR := Color(0.9, 0.9, 1.0, 0.55)
const DIR_ROT := [PI, -PI / 2, 0.0, PI / 2] # sprites face right
# Debug overlay: each ghost's target tile line + committed next-turn
# tick (rust sim). On by default; pause-menu "ghost debug" toggles.
var _debug_targets := true # ghost target/next-turn overlay; pause-menu toggle
const GHOST_COLORS := [
	Color(1.0, 0.1, 0.1), # blinky red
	Color(1.0, 0.7, 0.9), # pinky pink
	Color(0.1, 1.0, 1.0), # inky cyan
	Color(1.0, 0.7, 0.3), # clyde orange
]

var _sim: Object
var _pause: CanvasLayer
var _wall_segs: Array = []
var _dots := {} # "x,y" -> true for dot cells (energizers in _pills)
var _pills := {}
var _frame := 0
var _wakka_hi := false
var _shot_path := ""
var _shot_frames := 30

onready var _maze: Node2D = $Maze
onready var _pac: Sprite = $Maze/Pac
onready var _fruit: Sprite = $Maze/Fruit
onready var _banner: Label = $Banner
onready var _score: Label = $Score
onready var _lives: Node2D = $Lives
onready var _ghosts := [$Maze/Blinky, $Maze/Pinky, $Maze/Inky, $Maze/Clyde]

# Subclasses return the sim object (GDNative PacmanSim or the
# GDScript pacman_engine_sim) — the rest of the scene is identical.
func _make_sim() -> Object:
	return null


func _ready() -> void:
	_sim = _make_sim()
	_pause = PAUSE_MENU.instance()
	_pause.title_scene = "res://scenes/raspberry_pi_startup.tscn"
	_pause.controls_text = "d-pad/arrows steer - eat all dots"
	_pause.toggle_name = "ghost debug"
	_pause.toggle_on = _debug_targets
	_pause.connect("toggle_changed", self, "_on_debug_toggled")
	add_child(_pause)
	_score.add_font_override("font", load("res://assets/fonts/score-red.fnt"))
	_banner.add_font_override("font", load("res://assets/fonts/score-blue.fnt"))
	_build_maze()
	_add_touch_controls()
	call_deferred("_fit_window")
	var i: int = OS.get_cmdline_args().find("--screenshot")
	if i >= 0 and i + 1 < OS.get_cmdline_args().size():
		_shot_path = OS.get_cmdline_args()[i + 1]
		if i + 2 < OS.get_cmdline_args().size():
			_shot_frames = int(OS.get_cmdline_args()[i + 2])

# Dev aid: `--screenshot <path> [frames]` captures the window after N
# physics ticks (the render loop isn't vsynced here, so process frames
# don't measure game time) and quits.
func _process(_delta: float) -> void:
	if _shot_path == "" or _shot_frames > 0:
		return
	var img: Image = get_tree().root.get_texture().get_data()
	img.flip_y()
	img.save_png(_shot_path)
	get_tree().quit()

func _physics_process(_delta: float) -> void:
	var events: int = _sim.step(_input_mask())
	_play_events(events)
	_sync()
	if _shot_frames > 0:
		_shot_frames -= 1

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or _pause.visible:
		return
	if event.is_action_pressed("start"):
		if _sim.phase() == P_GAME_OVER:
			_sim.reset()
			_build_maze()
			_sync()
		else:
			_pause.open()
	elif event.is_action_pressed("select"):
		_pause.open()
	elif event.is_action_pressed("quit"):
		get_tree().quit()

func _input_mask() -> int:
	var mask := 0
	if Input.is_action_pressed("move_left"):
		mask |= IN_LEFT
	if Input.is_action_pressed("move_up"):
		mask |= IN_UP
	if Input.is_action_pressed("move_right"):
		mask |= IN_RIGHT
	if Input.is_action_pressed("move_down"):
		mask |= IN_DOWN
	return mask

# ---- maze ---------------------------------------------------------------

func _build_maze() -> void:
	_wall_segs.clear()
	_dots.clear()
	_pills.clear()
	update()
	for y in ROWS:
		for x in COLS:
			var t: int = _sim.maze(x, y)
			if t == T_DOT:
				_dots[Vector2(x, y)] = true
			elif t == T_ENERGIZER:
				_pills[Vector2(x, y)] = true
			elif t == 1: # wall
				_add_wall_edges(x, y)
	_maze.update()

# Outline each wall cell edge that faces open space (arcade line look).
func _add_wall_edges(x: int, y: int) -> void:
	var open := ["u", "d", "l", "r"]
	open[0] = _is_open(x, y - 1)
	open[1] = _is_open(x, y + 1)
	open[2] = _is_open(x - 1, y)
	open[3] = _is_open(x + 1, y)
	var x0 := x * TILE
	var y0 := y * TILE
	var x1 := x0 + TILE
	var y1 := y0 + TILE
	if open[0]:
		_wall_segs.append([Vector2(x0, y0), Vector2(x1, y0)])
	if open[1]:
		_wall_segs.append([Vector2(x0, y1), Vector2(x1, y1)])
	if open[2]:
		_wall_segs.append([Vector2(x0, y0), Vector2(x0, y1)])
	if open[3]:
		_wall_segs.append([Vector2(x1, y0), Vector2(x1, y1)])

func _is_open(x: int, y: int) -> bool:
	return _sim.maze(x, y) != 1

func _remove_dot() -> void:
	var tile := Vector2(
		int(_sim.pac_x() / TILE), int(_sim.pac_y() / TILE))
	if _dots.erase(tile) or _pills.erase(tile):
		update()

# ---- sync / draw ---------------------------------------------------------

func _sync() -> void:
	_frame += 1
	_pac.position = Vector2(_sim.pac_x(), _sim.pac_y())
	_pac.rotation = DIR_ROT[_sim.pac_dir()]
	_pac.visible = _sim.phase() != P_DYING or _frame % 8 < 4
	for i in 4:
		var spr: Sprite = _ghosts[i]
		spr.position = Vector2(_sim.ghost_x(i), _sim.ghost_y(i))
		var st: int = _sim.ghost_state(i)
		if st == G_EYES or st == G_ENTERING:
			spr.modulate = EYES_COLOR
		elif _sim.ghost_frightened(i) == 1:
			spr.modulate = Color.white if _sim.fright_flash() == 1 else FRIGHT_COLOR
		else:
			spr.modulate = Color.white
		# waddle: alternate the a/b frames
		spr.texture = _ghost_tex(i, (_frame >> 3) & 1)
	var fk: int = _sim.fruit_kind()
	_fruit.visible = fk >= 0
	if fk >= 0:
		_fruit.position = Vector2(_sim.fruit_x(), _sim.fruit_y())
		_fruit.texture = load(
			"res://assets/pacman/cherry.png" if fk == 0
			else "res://assets/pacman/banana.png")
	_score.text = str(_sim.score())
	_sync_banner()
	update()

func _sync_banner() -> void:
	match _sim.phase():
		P_READY:
			_banner.text = "READY!"
			_banner.add_font_override(
				"font", load("res://assets/fonts/score-blue.fnt"))
			_banner.visible = true
		P_GAME_OVER:
			_banner.text = "GAME OVER"
			_banner.add_font_override(
				"font", load("res://assets/fonts/score-red.fnt"))
			_banner.visible = true
		_:
			_banner.visible = false
	_sync_lives()

func _sync_lives() -> void:
	var want: int = _sim.lives()
	if want < 0:
		want = 0
	while _lives.get_child_count() > want:
		var old: Node = _lives.get_child(_lives.get_child_count() - 1)
		_lives.remove_child(old) # queue_free alone keeps the count until frame end
		old.queue_free()
	while _lives.get_child_count() < want:
		var s := Sprite.new()
		s.texture = load("res://assets/pacman/pac.png")
		s.scale = Vector2(0.1, 0.1)
		s.position = Vector2(8 + _lives.get_child_count() * 10, 152)
		_lives.add_child(s)

var _ghost_tex_cache := {}
func _ghost_tex(i: int, frame: int) -> Texture:
	var key := str(i) + ("" if frame == 0 else "b")
	if not _ghost_tex_cache.has(key):
		_ghost_tex_cache[key] = load(
			"res://assets/pacman/ghost%s.png" % (str(i + 1) + ("b" if frame == 1 else "")))
	return _ghost_tex_cache[key]

func _draw() -> void:
	# Walls + pellets draw in sim space: offset into the maze area and
	# scale to screen (same transform the Maze node gives its sprites).
	draw_set_transform(_maze.position, 0.0, Vector2(MAZE_SCALE, MAZE_SCALE))
	var wall: Color = WALL_COLOR
	if _sim != null and _sim.phase() == P_LEVEL_CLEAR and _frame % 16 < 8:
		wall = Color.white # maze flashes during the clear animation
	for seg in _wall_segs:
		draw_line(seg[0], seg[1], wall, 1.2)
	for cell in _dots.keys():
		draw_circle((cell + Vector2(0.5, 0.5)) * TILE, 1.0, DOT_COLOR)
	if _frame % 16 < 10: # energizers blink
		for cell in _pills.keys():
			draw_circle((cell + Vector2(0.5, 0.5)) * TILE, 2.5, DOT_COLOR)
	# ghost-house door
	draw_line(
		Vector2(13 * TILE, 12 * TILE + 4), Vector2(15 * TILE, 12 * TILE + 4),
		DOOR_COLOR, 2.0)
	if _debug_targets and _sim != null:
		for i in 4:
			var from := Vector2(_sim.ghost_x(i), _sim.ghost_y(i))
			# committed next turn (rust sim only): tick in the next_dir
			# direction, drawn when it differs from the current heading
			if _sim.has_method("ghost_next_dir"):
				var nd: int = _sim.ghost_next_dir(i)
				if nd != _sim.ghost_dir(i):
					var tip: Vector2 = from + DIR_DXDY[nd] * 7.0
					draw_line(from, tip, GHOST_COLORS[i], 2.0)
					draw_circle(tip, 1.5, Color.white)
			var tx: int = _sim.ghost_target_x(i)
			var ty: int = _sim.ghost_target_y(i)
			if tx < 0:
				continue # in house / frightened - no target
			var target := Vector2(tx, ty)
			draw_line(from, target, GHOST_COLORS[i], 1.0)
			draw_circle(target, 3.0, GHOST_COLORS[i])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _play_events(events: int) -> void:
	if events & EV_DOT:
		# arcade alternates two wakka tones
		_wakka_hi = not _wakka_hi
		$SFX/Wakka.pitch_scale = 1.0 if _wakka_hi else 0.8
		$SFX/Wakka.play()
		_remove_dot()
	if events & EV_ENERGIZER:
		$SFX/Wakka.play()
		_remove_dot()
	if events & EV_GHOST_EATEN:
		$SFX/GhostEaten.play()
	if events & EV_FRUIT_EATEN:
		$SFX/Fruit.play()
	if events & EV_DEATH:
		$SFX/Death.play()
	if events & EV_EXTRA_LIFE:
		$SFX/ExtraLife.play()
	if events & EV_LEVEL_CLEAR:
		$SFX/Start.play()
	if events & EV_GAME_OVER:
		$SFX/Death.play()

# ---- window / touch ------------------------------------------------------

func _add_touch_controls() -> void:
	if not TOUCH_CONTROLS_GD.wants_touch_ui():
		return
	var tc := TOUCH_CONTROLS.instance()
	tc.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	tc.connect("game_area_changed", self, "_on_game_area_changed")
	add_child(tc)

func _on_game_area_changed(area: Rect2) -> void:
	position = area.position
	update()

func _on_debug_toggled(on: bool) -> void:
	_debug_targets = on
	update()

func _fit_window() -> void:
	if get_tree().current_scene == self:
		TOUCH_CONTROLS_GD.fit_desktop_window()

extends Node2D

# Pong — external-sim implementation. The Rust GDNative library owns all
# game state (ball physics, paddle motion, scoring); this scene only
# forwards input, positions sprites, updates score labels, and plays SFX
# from step() event flags. See docs/pong/extension-sim.md.

const TOUCH_CONTROLS := preload("res://scenes/touch_controls.tscn")
const TOUCH_CONTROLS_GD := preload("res://scenes/touch_controls.gd")
const PAUSE_MENU := preload("res://scenes/pause_menu.tscn")
const PongSim := preload("res://gdnative/pong_sim.gdns")

# mirror rust/pong-sim/src/sim.rs constants (input mask + event flags)
const IN_P1_UP := 1
const IN_P1_DOWN := 2
const IN_P2_UP := 4
const IN_P2_DOWN := 8
const EV_PADDLE_HIT := 1
const EV_WALL_HIT := 2
const EV_SCORE := 4 | 8 # EV_SCORE_LEFT | EV_SCORE_RIGHT
const EV_WIN := 16
const PHASE_WIN := 2

onready var _ball: Sprite = $Ball
onready var _paddle_l: Sprite = $PaddleLeft
onready var _paddle_r: Sprite = $PaddleRight
onready var _score_l: Label = $Scores/Left
onready var _score_r: Label = $Scores/Right
onready var _banner: Label = $Banner

var _sim: Reference
var _pause: CanvasLayer
var _ai := true
var _last_score := [0, 0]
var _shot_path := ""
var _shot_frames := 30

func _ready() -> void:
	_sim = PongSim.new()
	_sim.set_ai(1)
	_pause = PAUSE_MENU.instance()
	_pause.title_scene = "res://scenes/raspberry_pi_startup.tscn"
	_pause.controls_text = "arrows/W-S move - 1 toggles AI"
	add_child(_pause)
	# .fnt can't be a tscn ext_resource - load + apply here instead.
	_score_l.add_font_override("font", load("res://assets/fonts/score-blue.fnt"))
	_score_r.add_font_override("font", load("res://assets/fonts/score-red.fnt"))
	_add_touch_controls()
	# current_scene is not set during _ready - resize deferred.
	call_deferred("_fit_window")
	var i: int = OS.get_cmdline_args().find("--screenshot")
	if i >= 0 and i + 1 < OS.get_cmdline_args().size():
		_shot_path = OS.get_cmdline_args()[i + 1]
		if i + 2 < OS.get_cmdline_args().size():
			_shot_frames = int(OS.get_cmdline_args()[i + 2])

# Dev aid: `--screenshot <path> [frames]` captures the window after it has
# settled and quits - lets headless review actually see the game.
func _process(_delta: float) -> void:
	if _shot_path == "":
		return
	_shot_frames -= 1
	if _shot_frames > 0:
		return
	var img: Image = get_tree().root.get_texture().get_data()
	img.flip_y()
	img.save_png(_shot_path)
	get_tree().quit()

func _physics_process(delta: float) -> void:
	var events: int = _sim.step(_input_mask(), delta)
	if events & EV_PADDLE_HIT:
		$SFX/Paddle.play()
	if events & EV_WALL_HIT:
		$SFX/Wall.play()
	if events & EV_SCORE:
		$SFX/Score.play()
	_sync()

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or _pause.visible:
		return
	if event.is_action_pressed("start"):
		if _sim.phase() == PHASE_WIN:
			_restart()
		else:
			_pause.open()
	elif event.is_action_pressed("select"):
		_pause.open()
	elif event.is_action_pressed("quit"):
		get_tree().quit()
	elif event is InputEventKey and event.scancode == KEY_1:
		_ai = not _ai
		_sim.set_ai(1 if _ai else 0)
		_banner.visible = false

func _input_mask() -> int:
	var mask := 0
	if _ai:
		if Input.is_action_pressed("move_up"):
			mask |= IN_P1_UP
		if Input.is_action_pressed("move_down"):
			mask |= IN_P1_DOWN
	else:
		if Input.is_key_pressed(KEY_W):
			mask |= IN_P1_UP
		if Input.is_key_pressed(KEY_S):
			mask |= IN_P1_DOWN
		if Input.is_key_pressed(KEY_UP):
			mask |= IN_P2_UP
		if Input.is_key_pressed(KEY_DOWN):
			mask |= IN_P2_DOWN
	return mask

func _sync() -> void:
	_ball.position = Vector2(_sim.ball_x() - 0.5, _sim.ball_y())
	_paddle_l.position.y = _sim.paddle_left_y()
	_paddle_r.position.y = _sim.paddle_right_y()
	var sl: int = _sim.score(0)
	var sr: int = _sim.score(1)
	if sl != _last_score[0] or sr != _last_score[1]:
		_last_score = [sl, sr]
		_score_l.text = str(sl)
		_score_r.text = str(sr)
	if _sim.phase() == PHASE_WIN:
		var blue_won: bool = sl > sr
		_banner.add_font_override("font",
				load("res://assets/fonts/score-blue.fnt" if blue_won
						else "res://assets/fonts/score-red.fnt"))
		_banner.text = "BLUE WINS" if blue_won else "RED WINS"
		_banner.visible = true

func _restart() -> void:
	_sim.reset()
	_last_score = [-1, -1]
	_banner.visible = false
	_sync()

func _add_touch_controls() -> void:
	if not TOUCH_CONTROLS_GD.wants_touch_ui():
		return
	var tc := TOUCH_CONTROLS.instance()
	tc.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	tc.connect("game_area_changed", self, "_on_game_area_changed")
	add_child(tc)

# Shift the whole court into the centered 240x160 game area so the pad
# margins stay clear (same trick as intro.gd).
func _on_game_area_changed(area: Rect2) -> void:
	position = area.position
	update()

func _fit_window() -> void:
	if get_tree().current_scene == self:
		TOUCH_CONTROLS_GD.fit_desktop_window()

func _draw() -> void:
	# dashed center net, 2px wide
	for y in range(4, 160, 12):
		draw_rect(Rect2(119, y, 2, 8), Color(0.8, 0.8, 0.85))

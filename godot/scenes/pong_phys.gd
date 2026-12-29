extends Node2D

# Pong — engine-physics implementation. KinematicBody2D ball driven by
# move_and_collide, static walls, Area2D goal zones. Physics constants
# shared with the Rust sim via pong_shared.gd so the comparison is fair.
# See docs/pong/engine-physics.md.

const TOUCH_CONTROLS := preload("res://scenes/touch_controls.tscn")
const TOUCH_CONTROLS_GD := preload("res://scenes/touch_controls.gd")
const PAUSE_MENU := preload("res://scenes/pause_menu.tscn")
const Pong := preload("res://scenes/pong_shared.gd")

enum Phase { SERVE, PLAY, WIN }

onready var _ball: KinematicBody2D = $Ball
onready var _paddle_l: KinematicBody2D = $PaddleLeft
onready var _paddle_r: KinematicBody2D = $PaddleRight
onready var _score_l: Label = $Scores/Left
onready var _score_r: Label = $Scores/Right
onready var _banner: Label = $Banner

var _phase: int = Phase.SERVE
var _vel := Vector2.ZERO
var _score := [0, 0]
var _serve_timer := 0.0
var _serve_dir := 1.0 # serve toward the player who was just scored on
var _pause: CanvasLayer
var _ai := true
var _shot_path := ""
var _shot_frames := 30

func _ready() -> void:
	_serve_timer = Pong.SERVE_DELAY
	_pause = PAUSE_MENU.instance()
	_pause.title_scene = "res://scenes/raspberry_pi_startup.tscn"
	_pause.controls_text = "arrows/W-S move - 1 toggles AI"
	add_child(_pause)
	# .fnt can't be a tscn ext_resource - load + apply here instead.
	_score_l.add_font_override("font", load("res://assets/fonts/score-blue.fnt"))
	_score_r.add_font_override("font", load("res://assets/fonts/score-red.fnt"))
	$GoalLeft.connect("body_entered", self, "_on_goal", [1])
	$GoalRight.connect("body_entered", self, "_on_goal", [0])
	_add_touch_controls()
	# current_scene is not set during _ready - resize deferred.
	call_deferred("_fit_window")
	var i: int = OS.get_cmdline_args().find("--screenshot")
	if i >= 0 and i + 1 < OS.get_cmdline_args().size():
		_shot_path = OS.get_cmdline_args()[i + 1]
		if i + 2 < OS.get_cmdline_args().size():
			_shot_frames = int(OS.get_cmdline_args()[i + 2])

func _physics_process(delta: float) -> void:
	match _phase:
		Phase.SERVE:
			_move_paddles(delta)
			_serve_timer -= delta
			if _serve_timer <= 0.0:
				_launch()
		Phase.PLAY:
			_move_paddles(delta)
			_move_ball(delta)

func _move_ball(delta: float) -> void:
	var col := _ball.move_and_collide(_vel * delta)
	if col == null:
		return
	var c: Object = col.collider
	if c.is_in_group("paddles"):
		# engine gives us the contact; the offset->angle rule is ours
		# (flat normal bounce would lose the classic paddle control).
		# Direction comes from WHICH paddle, not the incoming velocity.
		var offset: float = (_ball.position.y - (c as Node2D).position.y) / (Pong.PADDLE_SIZE.y / 2.0)
		var dir := 1.0 if c == _paddle_l else -1.0
		_vel = Pong.paddle_bounce(offset, dir, _vel.length())
		$SFX/Paddle.play()
	else:
		_vel = _vel.bounce(col.normal)
		$SFX/Wall.play()

func _move_paddles(delta: float) -> void:
	var clamp_lo := Pong.PADDLE_SIZE.y / 2.0
	var clamp_hi := Pong.COURT.y - clamp_lo
	var p := 0.0
	if _ai:
		if Input.is_action_pressed("move_up"):
			p -= 1.0
		if Input.is_action_pressed("move_down"):
			p += 1.0
	else:
		if Input.is_key_pressed(KEY_W):
			p -= 1.0
		if Input.is_key_pressed(KEY_S):
			p += 1.0
	_paddle_l.position.y = clamp(_paddle_l.position.y + p * Pong.PADDLE_SPEED * delta, clamp_lo, clamp_hi)

	if _ai:
		var max_step: float = Pong.PADDLE_SPEED_AI * delta
		var dy: float = clamp(_ball.position.y - _paddle_r.position.y, -max_step, max_step)
		_paddle_r.position.y = clamp(_paddle_r.position.y + dy, clamp_lo, clamp_hi)
	else:
		var p2 := 0.0
		if Input.is_key_pressed(KEY_UP):
			p2 -= 1.0
		if Input.is_key_pressed(KEY_DOWN):
			p2 += 1.0
		_paddle_r.position.y = clamp(_paddle_r.position.y + p2 * Pong.PADDLE_SPEED * delta, clamp_lo, clamp_hi)

func _launch() -> void:
	# serve angle parity = total points scored, same rule as sim.rs
	_vel = Pong.serve_velocity(_serve_dir, _score[0] + _score[1])
	_phase = Phase.PLAY

func _on_goal(body: Node, scorer: int) -> void:
	if body != _ball or _phase != Phase.PLAY:
		return
	_score[scorer] += 1
	_score_l.text = str(_score[0])
	_score_r.text = str(_score[1])
	_serve_dir = -1.0 if scorer == 1 else 1.0 # next serve toward the loser
	$SFX/Score.play()
	if _score[scorer] >= Pong.WIN_SCORE:
		_phase = Phase.WIN
		_vel = Vector2.ZERO
		var blue_won: bool = _score[0] > _score[1]
		_banner.add_font_override("font",
				load("res://assets/fonts/score-blue.fnt" if blue_won
						else "res://assets/fonts/score-red.fnt"))
		_banner.text = "BLUE WINS" if blue_won else "RED WINS"
		_banner.visible = true
	else:
		_reset_serve()

func _reset_serve() -> void:
	_ball.position = Pong.COURT / 2.0
	_vel = Vector2.ZERO
	_serve_timer = Pong.SERVE_DELAY
	_phase = Phase.SERVE

func _restart() -> void:
	_score = [0, 0]
	_score_l.text = "0"
	_score_r.text = "0"
	_banner.visible = false
	_paddle_l.position.y = Pong.COURT.y / 2.0
	_paddle_r.position.y = Pong.COURT.y / 2.0
	_reset_serve()

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed() or _pause.visible:
		return
	if event.is_action_pressed("start"):
		if _phase == Phase.WIN:
			_restart()
		else:
			_pause.open()
	elif event.is_action_pressed("select"):
		_pause.open()
	elif event.is_action_pressed("quit"):
		get_tree().quit()
	elif event is InputEventKey and event.scancode == KEY_1:
		_ai = not _ai
		_banner.visible = false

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

extends Node2D

# Touch-controls preview: placeholder game view + controller overlay in the
# pillarbox margins (see docs/platforms/android-touch-controls.md).
# Buttons are always visible so the layout is testable on desktop - mouse
# clicks drive them via Input.emulate_touch_from_mouse. Keys: q quit.

const GAME := Vector2(240, 160)
const ASSETS := "res://assets/ui/touch/"
const MARGIN_MIN := 40.0  # px of pillarbox needed to place clusters in the bars

# tex base name, InputMap action, cluster ("L"/"R"), offset in button-widths
const SPEC := [
	["dpad_up",    "move_up",        "L", Vector2( 0, -1.15)],
	["dpad_left",  "move_left",      "L", Vector2(-1.15,  0)],
	["dpad_right", "move_right",     "L", Vector2( 1.15,  0)],
	["dpad_down",  "move_down",      "L", Vector2( 0,  1.15)],
	["btn_x",      "dash",           "R", Vector2( 0, -1.15)],
	["btn_y",      "fire",           "R", Vector2(-1.15,  0)],
	["btn_a",      "swap_character", "R", Vector2( 1.15,  0)],
	["btn_b",      "jump",           "R", Vector2( 0,  1.15)],
]
const PILLS := [  # select under the d-pad, start under the actions
	["btn_select", "select", "L", Vector2(0, 2.15)],
	["btn_start",  "start",  "R", Vector2(0, 2.15)],
]
const ACTIONS := ["move_left", "move_right", "move_up", "move_down",
	"jump", "dash", "fire", "swap_character", "select", "start"]

var _margin := 0.0
var _btn_px := 24.0

onready var _layer: CanvasLayer = $TouchLayer
onready var _label: Label = $HUD/Label

func _ready() -> void:
	# Godot 3 only exposes this as a project setting; read at dispatch time.
	ProjectSettings.set_setting("input_devices/pointing/emulate_touch_from_mouse", true)
	# Widen the window when run standalone on desktop so the side margins
	# (and the control layout) exist. Deferred: current_scene is not set
	# until after _ready.
	call_deferred("_fit_window")
	for row in SPEC + PILLS:
		_layer.add_child(_button(row[0], row[1]))
	_layout()
	get_viewport().connect("size_changed", self, "_layout")
	set_process(true)

func _fit_window() -> void:
	if OS.get_name() != "Android" and get_tree().current_scene == self:
		OS.window_size = Vector2(1440, 480)

func _button(tex: String, action: String) -> TouchScreenButton:
	var b := TouchScreenButton.new()
	b.normal = load(ASSETS + tex + ".png")
	b.pressed = load(ASSETS + tex + "_pressed.png")
	b.action = action
	b.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	b.passby_press = true
	b.connect("pressed", self, "_on_button_pressed", [b])
	b.connect("released", self, "_on_button_released", [b])
	return b

func _on_button_pressed(b: TouchScreenButton) -> void:
	b.self_modulate = Color(0.55, 0.55, 0.55)

func _on_button_released(b: TouchScreenButton) -> void:
	b.self_modulate = Color(1, 1, 1)

func _layout() -> void:
	# All positions in canvas units. With stretch aspect "expand" the
	# visible rect grows past 240x160 on wide screens; the extra canvas
	# is drawable (that's where the buttons go). Pi stays exactly 240x160.
	var vis: Rect2 = get_viewport().get_visible_rect()
	var s: float = OS.window_size.x / vis.size.x
	# keep buttons inside the safe area (excludes notches/gesture bars);
	# safe area is in window px, canvas spans the whole window under expand
	var safe_px: Rect2 = OS.get_window_safe_area()
	var usable := vis.clip(Rect2(safe_px.position / s, safe_px.size / s))
	var xmin := usable.position.x
	var xmax := usable.end.x
	var ymin := usable.position.y
	var ymax := usable.end.y
	var bar_w: float = max((vis.size.x - GAME.x) / 2.0, 0.0)
	_margin = bar_w * s  # report screen px
	$Game.position.x = vis.position.x + bar_w  # center the 240x160 game area
	$HUD.offset.x = $Game.position.x
	var game_l: float = $Game.position.x
	var game_r: float = game_l + GAME.x
	var left_c: Vector2
	var right_c: Vector2
	if min(game_l - xmin, xmax - game_r) * s >= MARGIN_MIN:
		_btn_px = min(min(game_l - xmin, xmax - game_r) * 0.35, GAME.y * 0.15)
		left_c = Vector2((xmin + game_l) / 2.0, (ymin + ymax) / 2.0)
		right_c = Vector2((game_r + xmax) / 2.0, (ymin + ymax) / 2.0)
	else:  # no side margins
		_btn_px = min(xmax - xmin, ymax - ymin) * 0.12
		var below: float = ymax - GAME.y - $Game.position.y
		# portrait expansion: sit fully below the game; else bottom corners
		var row_y: float = GAME.y + $Game.position.y + below / 2.0 \
				if below > _btn_px * 4 else ymax - _btn_px / 2.0
		left_c = Vector2(xmin + (xmax - xmin) * 0.18, row_y)
		right_c = Vector2(xmin + (xmax - xmin) * 0.82, row_y)
	var i := 0
	for row in SPEC + PILLS:
		var b: TouchScreenButton = _layer.get_child(i)
		i += 1
		var center := left_c if row[2] == "L" else right_c
		var half := b.normal.get_size() * 0.5
		var target := _btn_px if half.x < 15 else _btn_px * 2.4
		b.scale = Vector2.ONE * (target / (half.x * 2.0))
		b.position = center + row[3] * _btn_px
		# keep the whole button inside the visible canvas rect
		half *= target / (half.x * 2.0)
		b.position.x = clamp(b.position.x, xmin + half.x, xmax - half.x)
		b.position.y = clamp(b.position.y, ymin + half.y, ymax - half.y)

func _process(_delta: float) -> void:
	_label.text = get_status() + " | held: " + PoolStringArray(_held()).join(",")

func _held() -> Array:
	var out := []
	for a in ACTIONS:
		if Input.is_action_pressed(a):
			out.append(a)
	return out

func get_status() -> String:
	return "TOUCH margin=%dpx | q quit" % _margin

func _unhandled_key_input(event: InputEventKey) -> void:
	if event.pressed and event.is_action_pressed("quit"):
		get_tree().quit()

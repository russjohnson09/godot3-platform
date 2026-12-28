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
const PILLS := [  # select with the action cluster, start below it
	["btn_select", "select", "R", Vector2(0, 2.15)],
	["btn_start",  "start",  "R", Vector2(0, 2.90)],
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
	# Widen the window when run standalone on desktop so the pillarbox
	# margins (and the control layout) are visible.
	if OS.get_name() != "Android" and get_tree().current_scene == self \
			and OS.window_size.x / OS.window_size.y < 2.0:
		OS.window_size = Vector2(1440, 480)
	for row in SPEC + PILLS:
		_layer.add_child(_button(row[0], row[1]))
	_layout()
	get_viewport().connect("size_changed", self, "_layout")
	set_process(true)

func _button(tex: String, action: String) -> TouchScreenButton:
	var b := TouchScreenButton.new()
	b.normal = load(ASSETS + tex + ".png")
	b.pressed = load(ASSETS + tex + "_pressed.png")
	b.action = action
	b.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	b.passby_press = true
	return b

func _layout() -> void:
	# All positions in canvas units. With stretch aspect "expand" the
	# visible rect grows past 240x160 on wide screens; the extra canvas
	# is drawable (that's where the buttons go). Pi stays exactly 240x160.
	var vis: Rect2 = get_viewport().get_visible_rect()
	var xmin := vis.position.x
	var xmax := vis.end.x
	var ymin := vis.position.y
	var ymax := vis.end.y
	var bar_w: float = max((vis.size.x - GAME.x) / 2.0, 0.0)
	_margin = bar_w * (OS.window_size.x / vis.size.x)  # report screen px
	$Game.position.x = xmin + bar_w  # center the 240x160 game area
	$HUD.offset.x = $Game.position.x
	var left_c: Vector2
	var right_c: Vector2
	if _margin >= MARGIN_MIN:
		_btn_px = min(bar_w * 0.35, GAME.y * 0.15)
		left_c = Vector2(xmin + bar_w / 2.0, (ymin + ymax) / 2.0)
		right_c = Vector2(xmax - bar_w / 2.0, (ymin + ymax) / 2.0)
	else:  # no side margins (portrait or square window) - bottom corners
		_btn_px = min(xmax - xmin, ymax - ymin) * 0.12
		left_c = Vector2(xmin + (xmax - xmin) * 0.18, ymax - _btn_px / 2.0)
		right_c = Vector2(xmin + (xmax - xmin) * 0.82, ymax - _btn_px / 2.0)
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

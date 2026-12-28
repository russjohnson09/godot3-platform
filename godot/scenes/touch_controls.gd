extends CanvasLayer

# On-screen touch controls: D-pad + Select in the left margin, action
# diamond + Start in the right margin (docs/platforms/android-touch-controls.md).
# Buttons drive the existing InputMap actions - pressing one emits an
# InputEventAction, so Input.get_axis()/is_action_just_pressed() callers
# work unchanged.
#
# Instance into any scene. Default visibility_mode hides everything on
# non-touch devices; set it to VISIBILITY_ALWAYS for desktop previews.

signal game_area_changed(rect)  # canvas-space rect of the 240x160 game area

export var visibility_mode := TouchScreenButton.VISIBILITY_TOUCHSCREEN_ONLY

const ASSETS := "res://assets/ui/touch/"
const GAME := Vector2(240, 160)
const MARGIN_MIN := 40.0  # px of side margin needed for margin placement
# Wide desktop window -> stretch/expand gives the pad side margins.
const DESKTOP_WINDOW_SIZE := Vector2(1440, 480)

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

var game_area := Rect2(Vector2(), GAME)  # canvas units
var margin_px := 0.0
var _btn_px := 24.0
var _buttons := []
var _panels := []  # black ColorRects under the pad clusters

# Platform model is "Pi vs not Pi": the FRT export template is the only
# build without the on-screen pad.
static func is_pi() -> bool:
	return OS.has_feature("FRT")

static func wants_touch_ui() -> bool:
	return not is_pi()

# Widen the window on desktop so expand-margins exist for the pad.
# Screen-clamped; no-op on Pi (FRT) and a no-op anyway on fullscreen
# mobile surfaces.
static func fit_desktop_window() -> void:
	if is_pi():
		return
	var want := DESKTOP_WINDOW_SIZE
	var screen := OS.get_screen_size()
	want.x = min(want.x, screen.x)
	want.y = min(want.y, screen.y)
	OS.set_window_size(want)
	OS.center_window()

func _ready() -> void:
	# Black panels first so they render under the buttons: they stop game
	# sprites from bleeding into the pad margins.
	for _i in 2:
		var p := ColorRect.new()
		p.color = Color(0, 0, 0)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.visible = false
		_panels.append(p)
		add_child(p)
	for row in SPEC + PILLS:
		var b := _button(row[0], row[1])
		_buttons.append(b)
		add_child(b)
	_layout()
	get_viewport().connect("size_changed", self, "_layout")

func _set_panel(i: int, rect: Rect2) -> void:
	var p: ColorRect = _panels[i]
	p.visible = rect.size.x > 0 and rect.size.y > 0
	if p.visible:
		p.rect_position = rect.position
		p.rect_size = rect.size

func _button(tex: String, action: String) -> TouchScreenButton:
	var b := TouchScreenButton.new()
	b.normal = load(ASSETS + tex + ".png")
	b.pressed = load(ASSETS + tex + "_pressed.png")
	b.action = action
	b.visibility_mode = visibility_mode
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
	margin_px = bar_w * s
	game_area = Rect2(vis.position.x + bar_w, 0, GAME.x, GAME.y)
	emit_signal("game_area_changed", game_area)
	var game_l := game_area.position.x
	var game_r := game_area.end.x
	var left_c: Vector2
	var right_c: Vector2
	if min(game_l - xmin, xmax - game_r) * s >= MARGIN_MIN:
		_btn_px = min(min(game_l - xmin, xmax - game_r) * 0.35, GAME.y * 0.15)
		left_c = Vector2((xmin + game_l) / 2.0, (ymin + ymax) / 2.0)
		right_c = Vector2((game_r + xmax) / 2.0, (ymin + ymax) / 2.0)
		# black out the margin columns behind the clusters
		_set_panel(0, Rect2(xmin, ymin, game_l - xmin, ymax - ymin))
		_set_panel(1, Rect2(game_r, ymin, xmax - game_r, ymax - ymin))
	else:  # no side margins
		_btn_px = min(xmax - xmin, ymax - ymin) * 0.12
		var below: float = ymax - game_area.end.y
		if below > _btn_px * 4:  # portrait: pad sits below the game
			left_c = Vector2(xmin + (xmax - xmin) * 0.18,
				game_area.end.y + below / 2.0)
			right_c = Vector2(xmin + (xmax - xmin) * 0.82,
				game_area.end.y + below / 2.0)
			_set_panel(0, Rect2(xmin, game_area.end.y,
				xmax - xmin, ymax - game_area.end.y))
			_set_panel(1, Rect2())
		else:  # bottom-corner overlay on the game itself
			left_c = Vector2(xmin + (xmax - xmin) * 0.18, ymax - _btn_px / 2.0)
			right_c = Vector2(xmin + (xmax - xmin) * 0.82, ymax - _btn_px / 2.0)
			_set_panel(0, Rect2())
			_set_panel(1, Rect2())
	for i in _buttons.size():
		var b: TouchScreenButton = _buttons[i]
		var row: Array = (SPEC + PILLS)[i]
		var center := left_c if row[2] == "L" else right_c
		var half := b.normal.get_size() * 0.5
		var target := _btn_px if half.x < 15 else _btn_px * 2.4
		b.scale = Vector2.ONE * (target / (half.x * 2.0))
		b.position = center + row[3] * _btn_px
		# keep the whole button inside the usable canvas rect
		half *= target / (half.x * 2.0)
		b.position.x = clamp(b.position.x, xmin + half.x, xmax - half.x)
		b.position.y = clamp(b.position.y, ymin + half.y, ymax - half.y)

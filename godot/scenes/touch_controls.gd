extends CanvasLayer

# On-screen touch controls in the RetroArch "flat" overlay style:
# D-pad cross + Select in the left margin, X/Y/A/B diamond + Start in
# the right margin (docs/platforms/android-touch-controls.md).
# Buttons drive the existing InputMap actions - pressing one emits an
# InputEventAction, so Input.get_axis()/is_action_just_pressed() callers
# work unchanged.
#
# Instance into any scene. Default visibility_mode hides everything on
# non-touch devices; set it to VISIBILITY_ALWAYS for desktop previews.

signal game_area_changed(rect)  # canvas-space rect of the 240x160 game area

export var visibility_mode := TouchScreenButton.VISIBILITY_TOUCHSCREEN_ONLY

const GAME := Vector2(240, 160)
const MARGIN_MIN := 40.0  # px of side margin needed for margin placement
# Wide desktop window -> stretch/expand gives the pad side margins.
const DESKTOP_WINDOW_SIZE := Vector2(1440, 480)
const IDLE_ALPHA := 0.55  # translucent like the RetroArch overlay

# RetroArch "neo-retropad" layout (gamepads/neo-retropad/neo-retropad.cfg):
# `u` is one face-button diameter. Cluster rows: node name, cluster
# ("L"/"R"), center offset in u, sprite size in u (scales the texture's
# long axis). D-pad arms are pentagons pointing inward - 1.75u pieces
# ~1.1u out, so the points nearly meet with thin gaps; face buttons are
# 1u circles in a wide diamond. Nodes themselves live in the .tscn.
const SPEC := [
	["DpadUp",    "L", Vector2( 0,    -1.05), 1.75],
	["DpadLeft",  "L", Vector2(-1.10,  0),    1.75],
	["DpadRight", "L", Vector2( 1.10,  0),    1.75],
	["DpadDown",  "L", Vector2( 0,     1.05), 1.75],
	["BtnX",      "R", Vector2( 0,    -1.24), 1.0],
	["BtnY",      "R", Vector2(-1.35,  0),    1.0],
	["BtnA",      "R", Vector2( 1.35,  0),    1.0],
	["BtnB",      "R", Vector2( 0,     1.24), 1.0],
]
# select (grey rect) and start (grey triangle) anchor to normalized
# positions within the usable rect: [node name, side, size_u, (fx,fy)].
const PILLS := [
	["BtnSelect", "L", 1.25, Vector2(0.0333, 0.8184)],
	["BtnStart",  "R", 1.25, Vector2(0.9667, 0.8184)],
]
# Cluster centers as fractions of the usable (safe-area) rect.
const CLUSTER_L := Vector2(0.0946, 0.5564)
const CLUSTER_R := Vector2(0.9054, 0.5564)

var game_area := Rect2(Vector2(), GAME)  # canvas units
var margin_px := 0.0
var _unit := 24.0  # `u`: one face-button diameter in canvas units
var _buttons := []  # TouchScreenButtons, ordered like SPEC + PILLS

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

onready var _panels := [$PanelLeft, $PanelRight]

func _ready() -> void:
	for row in SPEC + PILLS:
		var b: TouchScreenButton = get_node(row[0])
		b.visibility_mode = visibility_mode
		b.self_modulate = Color(1, 1, 1, IDLE_ALPHA)
		b.connect("pressed", self, "_on_button_pressed", [b])
		b.connect("released", self, "_on_button_released", [b])
		_buttons.append(b)
	_layout()
	get_viewport().connect("size_changed", self, "_layout")

func _set_panel(i: int, rect: Rect2) -> void:
	var p: ColorRect = _panels[i]
	p.visible = rect.size.x > 0 and rect.size.y > 0
	if p.visible:
		p.rect_position = rect.position
		p.rect_size = rect.size

func _on_button_pressed(b: TouchScreenButton) -> void:
	b.self_modulate = Color(1, 1, 1, 1)

func _on_button_released(b: TouchScreenButton) -> void:
	b.self_modulate = Color(1, 1, 1, IDLE_ALPHA)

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
	# Game centers inside the SAFE area, not the full window - with a
	# notch/cutout on one side the game shifts and the bars stay symmetric
	# within the usable rect (like the reference screenshot's layout).
	var bar_w: float = max((usable.size.x - GAME.x) / 2.0, 0.0)
	margin_px = bar_w * s
	game_area = Rect2(xmin + bar_w, ymin + (usable.size.y - GAME.y) / 2.0,
		GAME.x, GAME.y)
	emit_signal("game_area_changed", game_area)
	var game_l := game_area.position.x
	var game_r := game_area.end.x
	var left_c: Vector2
	var right_c: Vector2
	if min(game_l - xmin, xmax - game_r) * s >= MARGIN_MIN:
		# Side margins: clusters at the overlay's normalized positions -
		# near the screen edges, slightly below mid-height.
		_unit = min(min(game_l - xmin, xmax - game_r) * 0.22,
			(ymax - ymin) * 0.09)
		left_c = usable.position + CLUSTER_L * usable.size
		right_c = usable.position + CLUSTER_R * usable.size
		# black out the margin columns behind the clusters
		_set_panel(0, Rect2(xmin, ymin, game_l - xmin, ymax - ymin))
		_set_panel(1, Rect2(game_r, ymin, xmax - game_r, ymax - ymin))
	else:  # no side margins
		_unit = min(xmax - xmin, ymax - ymin) * 0.10
		var below: float = ymax - game_area.end.y
		if below > _unit * 4:  # portrait: pad sits below the game
			left_c = Vector2(xmin + (xmax - xmin) * 0.18,
				game_area.end.y + below / 2.0)
			right_c = Vector2(xmin + (xmax - xmin) * 0.82,
				game_area.end.y + below / 2.0)
			_set_panel(0, Rect2(xmin, game_area.end.y,
				xmax - xmin, ymax - game_area.end.y))
			_set_panel(1, Rect2())
		else:  # bottom-corner overlay on the game itself
			left_c = Vector2(xmin + (xmax - xmin) * 0.18, ymax - _unit)
			right_c = Vector2(xmin + (xmax - xmin) * 0.82, ymax - _unit)
			_set_panel(0, Rect2())
			_set_panel(1, Rect2())
	for i in _buttons.size():
		var row: Array = (SPEC + PILLS)[i]
		_place(_buttons[i], left_c, right_c, row,
			Rect2(xmin, ymin, xmax - xmin, ymax - ymin))

# Cluster rows: [name, "L"/"R", offset_u, size_u]; pill rows:
# [name, "L"/"R", size_u, normalized_pos]. row[2] being a Vector2
# distinguishes them.
func _place(b: TouchScreenButton, left_c: Vector2, right_c: Vector2,
		row: Array, usable: Rect2) -> void:
	var is_cluster: bool = row[2] is Vector2
	var size_u: float = row[3] if is_cluster else row[2]
	var tex_size := b.normal.get_size()
	b.scale = Vector2.ONE * (_unit * size_u / max(tex_size.x, tex_size.y))
	var half := tex_size * 0.5 * b.scale
	if is_cluster:  # offset in u from the cluster center
		var center := left_c if row[1] == "L" else right_c
		b.position = center + row[2] * _unit
	else:  # normalized position inside the usable rect
		b.position = usable.position + row[3] * usable.size
	# keep the whole button inside the usable canvas rect
	b.position.x = clamp(b.position.x,
		usable.position.x + half.x, usable.end.x - half.x)
	b.position.y = clamp(b.position.y,
		usable.position.y + half.y, usable.end.y - half.y)

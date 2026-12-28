extends Node2D

# Font picker: cycles candidate fonts over the printable charset.
# D-pad or arrows cycle font, q or select quit.

const TOUCH_CONTROLS := preload("res://scenes/touch_controls.tscn")
const TOUCH_CONTROLS_GD := preload("res://scenes/touch_controls.gd")

const FONTS := [
	{"name": "project default", "res": ""},
	{"name": "press start 2p 8", "res": "res://assets/fonts/press_start_2p_8.tres"},
	{"name": "dogica pixel 8", "res": "res://assets/fonts/dogica_pixel_8.tres"},
	{"name": "dogica 8", "res": "res://assets/fonts/dogica_8.tres"},
	{"name": "dogica pixel bold 8", "res": "res://assets/fonts/dogica_pixel_bold_8.tres"},
	{"name": "pixel operator 8", "res": "res://assets/fonts/pixel_operator_8.tres"},
	{"name": "early gameboy 16", "res": "res://assets/fonts/early_gameboy_16.tres"},
	{"name": "noto sans 11", "res": "res://assets/fonts/noto_sans_11.tres"},
	{"name": "silkscreen 8", "res": "res://assets/fonts/silkscreen_8.tres"},
	{"name": "silkscreen 16", "res": "res://assets/fonts/silkscreen_16.tres"},
	{"name": "jersey 15", "res": "res://assets/fonts/jersey_15.tres"},
	{"name": "dotgothic 16", "res": "res://assets/fonts/dotgothic_16.tres"},
	{"name": "vt323 18", "res": "res://assets/fonts/vt323_18.tres"},
	{"name": "micro 5 x3", "res": "res://assets/fonts/micro5_15.tres"},
	{"name": "pixelify 15", "res": "res://assets/fonts/pixelify_15.tres"},
	{"name": "ibm plex mono 12", "res": "res://assets/fonts/ibm_plex_mono_12.tres"},
	{"name": "anonymous pro 12", "res": "res://assets/fonts/anonymous_pro_12.tres"},
]
const PREVIEW_LINES := [
	"ABCDEFGHIJKLMNOPQRSTUVWXYZ",
	"abcdefghijklmnopqrstuvwxyz",
	"0123456789",
	"!@#$%^&*()-_=+[]{};:,.<>/?\\|`~'\"",
]

onready var _hud: CanvasLayer = $HUD
onready var _name_label: Label = $HUD/FontName
onready var _preview: VBoxContainer = $HUD/Preview
var _index := 0

func _ready() -> void:
	for line in PREVIEW_LINES:
		var label := Label.new()
		label.autowrap = true
		_preview.add_child(label)
	_apply()
	_add_touch_controls()
	# current_scene is not set during _ready - resize deferred.
	call_deferred("_fit_window")

func _fit_window() -> void:
	if get_tree().current_scene == self:
		TOUCH_CONTROLS_GD.fit_desktop_window()

func _add_touch_controls() -> void:
	if not TOUCH_CONTROLS_GD.wants_touch_ui():
		return
	var tc := TOUCH_CONTROLS.instance()
	tc.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	tc.connect("game_area_changed", self, "_on_game_area_changed")
	add_child(tc)

func _on_game_area_changed(area: Rect2) -> void:
	_hud.offset = area.position

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	if event.is_action_pressed("quit") or event.is_action_pressed("select"):
		get_tree().quit()
	elif event.is_action_pressed("move_right") or event.is_action_pressed("move_down"):
		_cycle(1)
	elif event.is_action_pressed("move_left") or event.is_action_pressed("move_up"):
		_cycle(-1)

func _cycle(dir: int) -> void:
	_index = posmod(_index + dir, FONTS.size())
	_apply()

func _apply() -> void:
	var entry: Dictionary = FONTS[_index]
	_name_label.text = "%d/%d  %s" % [_index + 1, FONTS.size(), entry["name"]]
	var font: Font = load(entry["res"]) if entry["res"] != "" else null
	for i in _preview.get_child_count():
		var label: Label = _preview.get_child(i)
		label.text = PREVIEW_LINES[i]
		if font:
			label.add_font_override("font", font)
		else:
			label.remove_font_override("font")

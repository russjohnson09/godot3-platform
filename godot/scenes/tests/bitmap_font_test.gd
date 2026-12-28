extends Node2D

# BitmapFont picker: cycles the .fnt gradient fonts over preview lines.
# D-pad or arrows cycle font, q or select quit.

const TOUCH_CONTROLS := preload("res://scenes/touch_controls.tscn")
const TOUCH_CONTROLS_GD := preload("res://scenes/touch_controls.gd")

const FONTS := [
	{"name": "score red (riclmbr)", "res": "res://assets/fonts/score-red.fnt"},
	{"name": "score blue (riclmbr)", "res": "res://assets/fonts/score-blue.fnt"},
	{"name": "metallic (literallyvoid)", "res": "res://assets/fonts/metallic.fnt"},
]
const PREVIEW_LINES := [
	"0123456789",
	"7   3",
	"ABCDEFGHIJKLMNOPQRSTUVWXYZ",
	"PONG",
]

onready var _hud: CanvasLayer = $HUD
onready var _name_label: Label = $HUD/FontName
onready var _preview: VBoxContainer = $HUD/Preview
var _index := 0

func _ready() -> void:
	for _line in PREVIEW_LINES:
		_preview.add_child(Label.new())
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
	var font: Font = load(entry["res"])
	for i in _preview.get_child_count():
		var label: Label = _preview.get_child(i)
		label.text = PREVIEW_LINES[i]
		label.add_font_override("font", font)

func get_status() -> String:
	return "font: %s" % FONTS[_index]["name"]

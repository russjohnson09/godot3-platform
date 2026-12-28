extends Node2D

# Game start screen (placeholder). Launched from the Pi startup menu.
# Keys: up/down select, enter activate (stub), q back to boot menu.

const ITEM_FONT := preload("res://assets/fonts/dogica_pixel_8.tres")
const ITEM_FONT_BOLD := preload("res://assets/fonts/dogica_pixel_bold_8.tres")
const BACK_SCENE := "res://scenes/raspberry_pi_startup.tscn"
const OPTIONS := [
	{"label": "Start", "bold": true},
	{"label": "Load"},
	{"label": "Options"},
]

onready var _menu: VBoxContainer = $HUD/Options
var _selected := 0

func _ready() -> void:
	for option in OPTIONS:
		var label := Label.new()
		label.align = Label.ALIGN_CENTER
		label.add_font_override("font", ITEM_FONT_BOLD if option.get("bold", false) else ITEM_FONT)
		_menu.add_child(label)
	_refresh()

func _unhandled_key_input(event: InputEventKey) -> void:
	if not event.pressed:
		return
	if event.is_action_pressed("quit"):
		get_tree().change_scene(BACK_SCENE)
	elif event.scancode == KEY_DOWN:
		_move(1)
	elif event.scancode == KEY_UP:
		_move(-1)
	elif event.scancode == KEY_ENTER or event.scancode == KEY_KP_ENTER:
		pass  # placeholder: options not wired yet

func _move(dir: int) -> void:
	_selected = posmod(_selected + dir, OPTIONS.size())
	_refresh()

func _refresh() -> void:
	for i in _menu.get_child_count():
		var label: Label = _menu.get_child(i)
		label.text = ("> " if i == _selected else "") + OPTIONS[i]["label"]

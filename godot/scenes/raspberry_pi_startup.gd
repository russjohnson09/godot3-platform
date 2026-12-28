extends Node2D

# Raspberry Pi boot menu: launches external programs.
# Keys: up/down select, enter launch, q quit.

const OPTIONS := [
	{"label": "Start", "scene": "res://scenes/raspberry_pi_start.tscn"},
	{"label": "RetroArch", "command": "retroarch"},
]
const QUIT_OPTION_COUNT := 10
const LAUNCH_DELAY := "1"

onready var _menu: VBoxContainer = $HUD/Scroll/Menu
onready var _scroll: ScrollContainer = $HUD/Scroll
var _selected := 0
var _options := []

func _ready() -> void:
	_options = OPTIONS + [
		{"label": "godot3-platform", "command": OS.get_executable_path()},
		{"label": "Font test", "command": "\"%s\" \"res://scenes/raspberry_pi_font_test.tscn\"" % OS.get_executable_path()},
	]
	for i in QUIT_OPTION_COUNT:
		_options.append({"label": "Quit %d" % (i + 1), "quit": true})
	for option in _options:
		_menu.add_child(Label.new())
	_refresh()

func _unhandled_key_input(event: InputEventKey) -> void:
	if not event.pressed:
		return
	if event.is_action_pressed("quit"):
		get_tree().quit()
	elif event.scancode == KEY_DOWN:
		_move(1)
	elif event.scancode == KEY_UP:
		_move(-1)
	elif event.scancode == KEY_ENTER or event.scancode == KEY_KP_ENTER:
		_activate(_selected)

func _move(dir: int) -> void:
	_selected = posmod(_selected + dir, _options.size())
	_refresh()

func _refresh() -> void:
	for i in _menu.get_child_count():
		var label: Label = _menu.get_child(i)
		label.text = ("> " if i == _selected else "  ") + _options[i]["label"]
	_scroll.ensure_control_visible(_menu.get_child(_selected))

func _activate(index: int) -> void:
	var option: Dictionary = _options[index]
	if option.get("quit", false):
		get_tree().quit()
		return
	if option.has("scene"):
		get_tree().change_scene(option["scene"])
		return
	# Detached so this app exits first — the program then gets KMS/DRM.
	OS.execute("sh", ["-c", "sleep %s; exec %s" % [LAUNCH_DELAY, option["command"]]], false)
	get_tree().quit()

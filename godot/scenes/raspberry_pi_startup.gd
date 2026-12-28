extends Node2D

# Raspberry Pi boot menu: launches external programs.
# Keys: up/down or d-pad select, enter/start launch, q quit.
# Pass --touch-controls to force the on-screen pad on desktop.

const TOUCH_CONTROLS := preload("res://scenes/touch_controls.tscn")
const TOUCH_CONTROLS_GD := preload("res://scenes/touch_controls.gd")

const OPTIONS := [
	{"label": "Start", "scene": "res://scenes/raspberry_pi_start.tscn"},
	{"label": "RetroArch", "command": "retroarch"},
]
const QUIT_OPTION_COUNT := 10
const LAUNCH_DELAY := "1"
# Wide desktop window -> stretch/expand gives the pad side margins.
const DESKTOP_WINDOW_SIZE := Vector2(1440, 480)

onready var _hud: CanvasLayer = $HUD
onready var _menu: VBoxContainer = $HUD/Scroll/Menu
onready var _scroll: ScrollContainer = $HUD/Scroll
var _selected := 0
var _options := []
var _controls: CanvasLayer = null

func _ready() -> void:
	_options = OPTIONS + [
		{"label": "godot3-platform", "command": OS.get_executable_path()},
		{"label": "Font test", "command": "\"%s\" \"res://scenes/raspberry_pi_font_test.tscn\"" % OS.get_executable_path()},
	]
	for i in QUIT_OPTION_COUNT:
		_options.append({"label": "Quit %d" % (i + 1), "quit": true})
	for option in _options:
		_menu.add_child(Label.new())
	_add_touch_controls()
	_refresh()
	get_viewport().connect("size_changed", self, "_center_hud")
	# current_scene is not set during _ready - resize deferred.
	call_deferred("_fit_window")
	call_deferred("_center_hud")

func _fit_window() -> void:
	if OS.get_name() in ["Android", "iOS", "HTML5"]:
		return
	var want := DESKTOP_WINDOW_SIZE
	var screen := OS.get_screen_size()
	# Pi panel is 480x320 - clamping to screen keeps it native.
	want.x = min(want.x, screen.x)
	want.y = min(want.y, screen.y)
	OS.set_window_size(want)
	OS.center_window()

func _add_touch_controls() -> void:
	var force := OS.get_cmdline_args().has("--touch-controls")
	if not (force or TOUCH_CONTROLS_GD.wants_touch_ui()):
		return
	_controls = TOUCH_CONTROLS.instance()
	if force:
		_controls.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	_controls.connect("game_area_changed", self, "_on_game_area_changed")
	add_child(_controls)

# The pad component defines the centered 240x160 game area; without it
# (desktop run, no flag) center the HUD the same way so the wide window
# keeps the menu clear of the margins.
func _on_game_area_changed(area: Rect2) -> void:
	_hud.offset = area.position

func _center_hud() -> void:
	if _controls:
		return  # game_area_changed drives the offset
	var vis := get_viewport().get_visible_rect()
	_hud.offset = Vector2(max(0.0, (vis.size.x - 240.0) * 0.5), 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	if event.is_action_pressed("quit"):
		get_tree().quit()
	elif event.is_action_pressed("move_down"):
		_move(1)
	elif event.is_action_pressed("move_up"):
		_move(-1)
	elif event.is_action_pressed("start"):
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
	# Detached so this app exits first - the program then gets KMS/DRM.
	OS.execute("sh", ["-c", "sleep %s; exec %s" % [LAUNCH_DELAY, option["command"]]], false)
	get_tree().quit()

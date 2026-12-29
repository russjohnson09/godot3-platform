extends Node2D

# Raspberry Pi boot menu: launches external programs.
# Keys: up/down or d-pad select, enter/start launch, q quit.
# The on-screen pad shows on every non-Pi build (phone + desktop tests).

const TOUCH_CONTROLS := preload("res://scenes/touch_controls.tscn")
const TOUCH_CONTROLS_GD := preload("res://scenes/touch_controls.gd")

const OPTIONS := [
	{"label": "Start", "scene": "res://scenes/game_start.tscn"},
	{"label": "RetroArch", "command": "retroarch"},
]
const QUIT_OPTION_COUNT := 10
const LAUNCH_DELAY := "1"

onready var _hud: CanvasLayer = $HUD
onready var _menu: VBoxContainer = $HUD/Scroll/Menu
onready var _scroll: ScrollContainer = $HUD/Scroll
var _selected := 0
var _options := []

func _ready() -> void:
	# Godot scenes switch in-process - instant, and they keep the debug
	# hints (collision shapes etc.) an F5/editor run sets. "command" +
	# re-exec is only for external programs (retroarch), which need this
	# process to exit first so they can take KMS/DRM on the Pi.
	_options = OPTIONS + [
		{"label": "godot3-platform", "scene": "res://scenes/raspberry_pi_startup.tscn"},
		{"label": "Font test", "scene": "res://scenes/raspberry_pi_font_test.tscn"},
		{"label": "Bitmap font test", "scene": "res://scenes/tests/bitmap_font_test.tscn"},
		{"label": "Pong (extension)", "scene": "res://scenes/pong_ext.tscn"},
		{"label": "Pong (physics)", "scene": "res://scenes/pong_phys.tscn"},
		{"label": "\"technically pacman\"", "scene": "res://scenes/pacman_ext.tscn"},
		{"label": "Pac-Man (engine)", "scene": "res://scenes/pacman_engine.tscn"},
	]
	for i in QUIT_OPTION_COUNT:
		_options.append({"label": "Quit %d" % (i + 1), "quit": true})
	for option in _options:
		_menu.add_child(Label.new())
	_add_touch_controls()
	_refresh()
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

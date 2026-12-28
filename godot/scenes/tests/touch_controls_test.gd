extends Node2D

# Preview for the reusable TouchControls overlay (scenes/touch_controls.tscn):
# placeholder game view in the centered 240x160 area, controls forced
# always-visible. Mouse clicks drive the buttons via
# emulate_touch_from_mouse (project setting). Keys: q quit.

const TOUCH_CONTROLS := preload("res://scenes/touch_controls.tscn")
const TOUCH_CONTROLS_GD := preload("res://scenes/touch_controls.gd")
const ACTIONS := ["move_left", "move_right", "move_up", "move_down",
	"jump", "dash", "fire", "swap_character", "select", "start"]

var _controls: CanvasLayer

onready var _label: Label = $HUD/Label

func _ready() -> void:
	# Same instancing pattern as production scenes, forced always-visible
	# for the desktop preview.
	_controls = TOUCH_CONTROLS.instance()
	_controls.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	add_child(_controls)
	_controls.connect("game_area_changed", self, "_on_area")
	get_viewport().connect("size_changed", self, "_sync_area")
	_sync_area()
	# Widen the window when run standalone on desktop so the side margins
	# exist. Deferred: current_scene is not set until after _ready.
	call_deferred("_fit_window")
	set_process(true)

func _fit_window() -> void:
	if get_tree().current_scene == self and not TOUCH_CONTROLS_GD.is_pi():
		OS.window_size = Vector2(1440, 480)

func _on_area(area: Rect2) -> void:
	$Game.position = area.position
	$HUD.offset.x = area.position.x

func _sync_area() -> void:
	_on_area(_controls.game_area)

func _process(_delta: float) -> void:
	_label.text = get_status() + " | held: " + PoolStringArray(_held()).join(",")

func _held() -> Array:
	var out := []
	for a in ACTIONS:
		if Input.is_action_pressed(a):
			out.append(a)
	return out

func get_status() -> String:
	return "TOUCH margin=%dpx | q quit" % _controls.margin_px

func _unhandled_key_input(event: InputEventKey) -> void:
	if event.pressed and event.is_action_pressed("quit"):
		get_tree().quit()

extends Node2D

# Hand-owned level layer over the LDtk-generated scene: pause menu
# on `start` with an "exit stage" route (docs/design/levels.md),
# and the home for per-scene dressing (Music node, parallax).
# Leave exit_scene empty for non-stage scenes like the overworld.

const PAUSE_MENU := preload("res://scenes/pause_menu.tscn")

export var exit_scene := ""

var _pause: CanvasLayer = null

func _ready() -> void:
	_pause = PAUSE_MENU.instance()
	_pause.exit_scene = exit_scene
	add_child(_pause)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("start") and _pause != null:
		_pause.open()
		get_tree().set_input_as_handled()

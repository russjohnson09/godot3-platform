extends Node2D

# Hand-owned level layer over the LDtk-generated scene: pause menu
# on `start` with an "exit stage" route (docs/design/levels.md),
# and the home for per-scene dressing (Music node, parallax).
# Leave exit_scene empty for non-stage scenes like the overworld.

const PAUSE_MENU := preload("res://scenes/pause_menu.tscn")

export var exit_scene := ""
export var level_id := "" # save-system key; exit-door travel marks it cleared
export var debug_levels := PoolStringArray() # pause-menu clear toggles (testing)

var _pause: CanvasLayer = null

func _ready() -> void:
	Session.current_level = level_id
	# Music must sit on the bgm bus - set in code too, since an
	# editor re-save can strip the tscn property if the editor's
	# AudioServer had not loaded the bus layout yet.
	var music := get_node_or_null("Music")
	if music != null:
		music.bus = "bgm"
	_pause = PAUSE_MENU.instance()
	_pause.exit_scene = exit_scene
	_pause.debug_levels = debug_levels
	add_child(_pause)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("start") and _pause != null:
		_pause.open()
		get_tree().set_input_as_handled()

extends Node2D

# Test lab: switchable capability/perf scenes.
# Keys: 1 graphics, 2 physics, 3 audio, 4 character, 5 anim viewer,
#       6 credits, 7 sprite gallery, 8 anim editor, 9 hitbox editor,
#       0 bitmap font test, M melee arena, q quit.

const SCENES := {
	KEY_1: preload("res://scenes/tests/graphics_test.tscn"),
	KEY_2: preload("res://scenes/tests/physics_test.tscn"),
	KEY_3: preload("res://scenes/tests/audio_test.tscn"),
	KEY_4: preload("res://scenes/tests/character_test.tscn"),
	KEY_5: preload("res://scenes/tests/anim_viewer.tscn"),
	KEY_6: preload("res://scenes/credits.tscn"),
	KEY_7: preload("res://scenes/tests/sprite_gallery.tscn"),
	KEY_8: preload("res://scenes/tests/anim_editor.tscn"),
	KEY_9: preload("res://scenes/tests/hitbox_editor.tscn"),
	KEY_0: preload("res://scenes/tests/bitmap_font_test.tscn"),
	KEY_M: preload("res://scenes/tests/melee_arena.tscn"),
}

onready var _container: Node2D = $TestContainer
onready var _label: Label = $HUD/Label

var _current: Node = null
var _fps_min := 999.0
var _fps_timer := 0.0

func _ready() -> void:
	_load_test(KEY_1)

func _unhandled_key_input(event: InputEventKey) -> void:
	if not event.pressed:
		return
	var scancode := event.scancode
	if scancode >= KEY_KP_0 and scancode <= KEY_KP_9:
		scancode += KEY_0 - KEY_KP_0  # numpad == number row
	if event.is_action_pressed("quit"):
		get_tree().quit()
	elif SCENES.has(scancode):
		_load_test(scancode)
	elif _current != null and _current.has_method("on_key"):
		_current.on_key(scancode)

func _process(delta: float) -> void:
	_fps_timer += delta
	_fps_min = min(_fps_min, float(Engine.get_frames_per_second()))
	if _fps_timer >= 0.5:
		_label.text = "fps: %d (min %d) | %s" % [Engine.get_frames_per_second(), _fps_min, _status()]
		_fps_min = 999.0
		_fps_timer = 0.0

func _load_test(key: int) -> void:
	if _current != null:
		_current.queue_free()
	_current = SCENES[key].instance()
	_container.add_child(_current)

func _status() -> String:
	if _current != null and _current.has_method("get_status"):
		return _current.get_status()
	return ""

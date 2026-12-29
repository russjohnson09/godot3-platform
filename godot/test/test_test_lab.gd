extends "res://addons/gut/test.gd"

const TEST_SCENES := [
	"res://scenes/tests/graphics_test.tscn",
	"res://scenes/tests/physics_test.tscn",
	"res://scenes/tests/audio_test.tscn",
	"res://scenes/tests/character_test.tscn",
	"res://scenes/tests/anim_viewer.tscn",
	"res://scenes/tests/sprite_gallery.tscn",
	"res://scenes/tests/melee_arena.tscn",
	"res://scenes/credits.tscn",
]

func test_main_scene_loads_and_starts_graphics():
	var inst = add_child_autofree(load("res://main.tscn").instance())
	assert_not_null(inst, "main.tscn instances")
	yield(get_tree(), "idle_frame")
	var hud: Label = inst.get_node("HUD/Label")
	assert_not_null(hud, "HUD label exists")

func test_test_scenes_load():
	for path in TEST_SCENES:
		assert_not_null(load(path), path)

func test_test_scenes_run_ready_and_frames():
	for path in TEST_SCENES:
		var inst = add_child_autofree(load(path).instance())
		yield(get_tree(), "idle_frame")
		yield(get_tree(), "physics_frame")
		assert_true(inst.has_method("get_status"), "%s has get_status()" % path)
		assert_typeof(inst.get_status(), TYPE_STRING, "%s status is a string" % path)

func _key(scancode: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.scancode = scancode
	ev.pressed = true
	return ev

func test_scene_switch_from_editor_while_editing():
	var lab = add_child_autofree(load("res://main.tscn").instance())
	lab._load_test(KEY_8)
	var editor: Node2D = lab._current
	editor.save_path = "user://lab_anim_offsets.json"
	editor.chars_path = "user://lab_characters.json"
	var src := File.new()
	src.open("res://assets/characters/characters.json", File.READ)
	var dst := File.new()
	dst.open(editor.chars_path, File.WRITE)
	dst.store_string(src.get_as_text())
	dst.close()
	src.close()
	editor._editing_event = true
	editor._edit.text = "foo"
	var anim: String = editor._sprite.animation
	var chars_path: String = editor.chars_path
	lab._unhandled_key_input(_key(KEY_4))
	assert_eq(lab._current.get_script().resource_path,
		"res://scenes/tests/character_test.gd", "4 reaches the lab")
	yield(get_tree(), "idle_frame")  # queue_free fires _exit_tree
	var events = load("res://scripts/player_frames.gd").anim_events(
		"hunter", chars_path)
	assert_eq(events.get(anim, {}).get(0), "foo",
		"in-progress event text committed on switch")

func test_numpad_scene_keys():
	var lab = add_child_autofree(load("res://main.tscn").instance())
	lab._unhandled_key_input(_key(KEY_KP_5))
	assert_eq(lab._current.get_script().resource_path,
		"res://scenes/tests/anim_viewer.gd", "numpad 5 switches")

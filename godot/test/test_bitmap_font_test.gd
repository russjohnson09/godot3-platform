extends "res://addons/gut/test.gd"

func _action(action: String, pressed := true) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)

func test_scene_loads_with_preview():
	var inst = add_child_autofree(load("res://scenes/tests/bitmap_font_test.tscn").instance())
	assert_not_null(inst, "scene instances")
	yield(get_tree(), "idle_frame")
	var preview = inst.get_node("HUD/Preview")
	assert_eq(preview.get_child_count(), inst.PREVIEW_LINES.size(), "one label per preview line")

func test_font_cycles_with_actions():
	var inst = add_child_autofree(load("res://scenes/tests/bitmap_font_test.tscn").instance())
	yield(get_tree(), "idle_frame")
	var name_label = inst.get_node("HUD/FontName")
	var first := name_label.text as String
	_action("move_right")
	yield(get_tree(), "idle_frame")
	_action("move_right", false)
	assert_ne(name_label.text, first, "move_right action cycles font")
	_action("move_left")
	yield(get_tree(), "idle_frame")
	_action("move_left", false)
	assert_eq(name_label.text, first, "move_left action cycles back")

func test_all_listed_fonts_load_as_bitmap():
	var script = load("res://scenes/tests/bitmap_font_test.gd").new()
	for entry in script.FONTS:
		var font = load(entry["res"])
		assert_true(font is BitmapFont, entry["name"] + " loads as BitmapFont")
		assert_gt(font.get_texture_count(), 0, entry["name"] + " has a glyph page")
		assert_gt(font.get_char_size(48).x, 0.0, entry["name"] + " has digit 0")
	script.free()

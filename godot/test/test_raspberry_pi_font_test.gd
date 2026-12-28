extends "res://addons/gut/test.gd"

func test_font_test_scene_loads_with_preview():
	var inst = add_child_autofree(load("res://scenes/raspberry_pi_font_test.tscn").instance())
	assert_not_null(inst, "scene instances")
	yield(get_tree(), "idle_frame")
	var preview = inst.get_node("HUD/Preview")
	assert_gt(preview.get_child_count(), 0, "preview has lines")

func test_all_listed_fonts_load():
	var script = load("res://scenes/raspberry_pi_font_test.gd").new()
	for entry in script.FONTS:
		if entry["res"] != "":
			assert_true(ResourceLoader.exists(entry["res"]), entry["name"] + " exists")
	script.free()

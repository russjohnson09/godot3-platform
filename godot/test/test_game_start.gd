extends "res://addons/gut/test.gd"

func test_game_start_loads_with_options_and_controls():
	var inst = add_child_autofree(load("res://scenes/game_start.tscn").instance())
	assert_not_null(inst, "scene instances")
	yield(get_tree(), "idle_frame")
	var menu = inst.get_node("HUD/Options")
	assert_eq(menu.get_child_count(), 3, "three menu options")
	assert_true(menu.get_child(0).text.find("intro") >= 0,
		"first option is intro")
	assert_true(menu.get_child(1).text.find("overworld") >= 0,
		"second option is overworld")
	assert_true(menu.get_child(2).text.find("character test") >= 0,
		"third option is character test")
	var tc = inst.get_node_or_null("TouchControls")
	assert_not_null(tc, "touch controls instanced on non-Pi")
	assert_gt(tc.get_child_count(), 0, "pad buttons built")

func test_options_point_to_existing_scenes():
	var script = load("res://scenes/game_start.gd").new()
	for opt in script.OPTIONS:
		assert_true(ResourceLoader.exists(opt["scene"]),
			"scene exists: %s" % opt["scene"])
	script.free()

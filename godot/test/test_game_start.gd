extends "res://addons/gut/test.gd"

func test_game_start_loads_with_option_and_controls():
	var inst = add_child_autofree(load("res://scenes/game_start.tscn").instance())
	assert_not_null(inst, "scene instances")
	yield(get_tree(), "idle_frame")
	var menu = inst.get_node("HUD/Options")
	assert_eq(menu.get_child_count(), 1, "one menu option")
	assert_true(menu.get_child(0).text.find("character test") >= 0,
		"option is character test")
	var tc = inst.get_node_or_null("TouchControls")
	assert_not_null(tc, "touch controls instanced on non-Pi")
	assert_gt(tc.get_child_count(), 0, "pad buttons built")

func test_character_test_option_points_to_scene():
	var script = load("res://scenes/game_start.gd").new()
	var opt: Dictionary = script.OPTIONS[0]
	assert_eq(opt["scene"], "res://scenes/tests/character_test.tscn",
		"character test option targets the character test scene")
	assert_true(ResourceLoader.exists(opt["scene"]), "scene file exists")
	script.free()

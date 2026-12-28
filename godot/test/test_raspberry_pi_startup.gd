extends "res://addons/gut/test.gd"

func test_startup_scene_loads_with_options():
	var inst = add_child_autofree(load("res://scenes/raspberry_pi_startup.tscn").instance())
	assert_not_null(inst, "scene instances")
	yield(get_tree(), "idle_frame")
	var menu = inst.get_node("HUD/Scroll/Menu")
	assert_gt(menu.get_child_count(), 0, "menu has options")

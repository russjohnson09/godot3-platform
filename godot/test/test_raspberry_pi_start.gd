extends "res://addons/gut/test.gd"

func test_start_scene_loads_with_options():
	var inst = add_child_autofree(load("res://scenes/raspberry_pi_start.tscn").instance())
	assert_not_null(inst, "scene instances")
	yield(get_tree(), "idle_frame")
	var menu = inst.get_node("HUD/Options")
	assert_eq(menu.get_child_count(), 3, "menu has Start/Load/Options")

func test_start_scene_selection_moves():
	var inst = add_child_autofree(load("res://scenes/raspberry_pi_start.tscn").instance())
	yield(get_tree(), "idle_frame")
	inst._move(1)
	assert_eq(inst._selected, 1)
	inst._move(-2)
	assert_eq(inst._selected, 2, "wraps around")

func test_parallax_scrolls():
	var inst = add_child_autofree(load("res://scenes/raspberry_pi_start.tscn").instance())
	yield(get_tree(), "idle_frame")
	var parallax = inst.get_node("Parallax")
	assert_eq(parallax.get_child_count(), 4, "4 parallax layers")
	inst._process(0.5)
	assert_gt(parallax.scroll_offset.x, 0.0, "scroll offset advances")
	var expected := {"Bg": 0.0, "Far": 0.3, "Mid": 0.6, "Fg": 1.0}
	for layer in parallax.get_children():
		assert_almost_eq(layer.motion_scale.x, expected[layer.name], 0.001)
		assert_gt(layer.motion_mirroring.x, 0.0, "%s mirrors" % layer.name)

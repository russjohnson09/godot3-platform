extends "res://addons/gut/test.gd"

func _action(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	Input.parse_input_event(ev)

func test_startup_scene_loads_with_options():
	var inst = add_child_autofree(load("res://scenes/raspberry_pi_startup.tscn").instance())
	assert_not_null(inst, "scene instances")
	yield(get_tree(), "idle_frame")
	var menu = inst.get_node("HUD/Scroll/Menu")
	assert_gt(menu.get_child_count(), 0, "menu has options")

func test_menu_navigates_with_actions():
	# TouchScreenButton emits InputEventAction, so menus must handle
	# action events (not just raw scancodes).
	var inst = add_child_autofree(load("res://scenes/raspberry_pi_startup.tscn").instance())
	yield(get_tree(), "idle_frame")
	var menu = inst.get_node("HUD/Scroll/Menu")
	_action("move_down")
	yield(get_tree(), "idle_frame")
	assert_true(menu.get_child(1).text.begins_with(">"),
		"move_down action moves selection")
	_action("move_up")
	yield(get_tree(), "idle_frame")
	assert_true(menu.get_child(0).text.begins_with(">"),
		"move_up action moves selection back")

func test_bitmap_font_test_is_a_menu_option():
	var inst = add_child_autofree(load("res://scenes/raspberry_pi_startup.tscn").instance())
	yield(get_tree(), "idle_frame")
	var menu = inst.get_node("HUD/Scroll/Menu")
	var labels := []
	for i in menu.get_child_count():
		labels.append(menu.get_child(i).text)
	assert_true(labels.has("  Bitmap font test") or labels.has("> Bitmap font test"),
		"bitmap font test appears in the boot menu")

func test_pong_scenes_are_menu_options():
	var inst = add_child_autofree(load("res://scenes/raspberry_pi_startup.tscn").instance())
	yield(get_tree(), "idle_frame")
	var menu = inst.get_node("HUD/Scroll/Menu")
	var labels := []
	for i in menu.get_child_count():
		labels.append(menu.get_child(i).text)
	assert_true(labels.has("  Pong (extension)") or labels.has("> Pong (extension)"),
		"pong extension-sim appears in the boot menu")
	assert_true(labels.has("  Pong (physics)") or labels.has("> Pong (physics)"),
		"pong engine-physics appears in the boot menu")

func test_pacman_scenes_are_menu_options():
	var inst = add_child_autofree(load("res://scenes/raspberry_pi_startup.tscn").instance())
	yield(get_tree(), "idle_frame")
	var menu = inst.get_node("HUD/Scroll/Menu")
	var labels := []
	for i in menu.get_child_count():
		labels.append(menu.get_child(i).text)
	assert_true(labels.has("  \"technically pacman\"") or labels.has("> \"technically pacman\""),
		"pacman extension-sim appears in the boot menu")
	assert_true(labels.has("  Pac-Man (engine)") or labels.has("> Pac-Man (engine)"),
		"pacman engine-pathfinding appears in the boot menu")

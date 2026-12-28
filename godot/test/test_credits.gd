extends "res://addons/gut/test.gd"

# Credits scene: loads CREDITS.txt and scrolls it upward.

const SCENE := "res://scenes/credits.tscn"

func test_scene_loads_text():
	var inst = add_child_autofree(load(SCENE).instance())
	yield(get_tree(), "idle_frame")
	var label: Label = inst.get_node("HUD/Text")
	assert_string_contains(label.text, "GothicVania")

func test_scrolls_upward():
	var inst = add_child_autofree(load(SCENE).instance())
	var label: Label = inst.get_node("HUD/Text")
	var start_y: float = label.rect_position.y
	# The scroll advances with real delta time, so wait on real time -
	# idle_frames tick much faster than 60fps in headless runs.
	yield(get_tree().create_timer(0.5), "timeout")
	assert_lt(label.rect_position.y, start_y - 3.0, "label scrolled up")

func test_get_status():
	var inst = add_child_autofree(load(SCENE).instance())
	assert_string_contains(inst.get_status(), "CREDITS")

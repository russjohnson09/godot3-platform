extends "res://addons/gut/test.gd"

# Touch controls scene: controller buttons in the side margins drive the
# existing InputMap actions via TouchScreenButton.

const SCENE := "res://scenes/tests/touch_controls_test.tscn"

func _touch(b: TouchScreenButton, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.pressed = pressed
	ev.position = pos
	b._input(ev)  # direct: exercises the real hit-test + action mapping

func after_each() -> void:
	for action in ["move_left", "move_right", "move_up", "move_down",
		"jump", "dash", "fire", "swap_character", "select", "start", "quit"]:
		Input.action_release(action)

func _find_button(inst: Node, action: String) -> TouchScreenButton:
	for b in inst.get_node("TouchLayer").get_children():
		if b.action == action:
			return b
	return null

func test_scene_loads_with_buttons():
	var inst = add_child_autofree(load(SCENE).instance())
	yield(get_tree(), "idle_frame")
	assert_eq(inst.get_node("TouchLayer").get_child_count(), 10, "all buttons built")
	assert_string_contains(inst.get_status(), "TOUCH")

func test_button_press_sets_action():
	var inst = add_child_autofree(load(SCENE).instance())
	yield(get_tree(), "idle_frame")
	var jump := _find_button(inst, "jump")
	assert_not_null(jump)
	var pos: Vector2 = jump.get_global_transform_with_canvas().origin
	_touch(jump, pos, true)
	assert_true(jump.is_pressed() and Input.is_action_pressed("jump"),
		"touch on button presses action")
	_touch(jump, pos, false)
	assert_false(jump.is_pressed() or Input.is_action_pressed("jump"),
		"release clears action")

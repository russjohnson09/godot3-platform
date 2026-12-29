extends "res://addons/gut/test.gd"

# TouchControls overlay (scenes/touch_controls.tscn): buttons in the side
# margins drive the existing InputMap actions via TouchScreenButton.

const SCENE := "res://scenes/touch_controls.tscn"
const TEST_SCENE := "res://scenes/tests/touch_controls_test.tscn"

func _controls() -> CanvasLayer:
	var inst = load(SCENE).instance()
	inst.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	return inst

func _touch(b: TouchScreenButton, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.pressed = pressed
	ev.position = pos
	b._input(ev)  # direct: exercises the real hit-test + action mapping

func after_each() -> void:
	for action in ["move_left", "move_right", "move_up", "move_down",
		"jump", "dash", "fire", "swap_character", "select", "start", "quit"]:
		Input.action_release(action)

func _all_buttons(n: Node, out: Array) -> Array:
	for c in n.get_children():
		if c is TouchScreenButton:
			out.append(c)
		_all_buttons(c, out)
	return out

func _find_button(inst: Node, action: String) -> TouchScreenButton:
	for b in _all_buttons(inst, []):
		if b.action == action:
			return b
	return null

func test_component_builds_all_buttons():
	var inst = add_child_autofree(_controls())
	yield(get_tree(), "idle_frame")
	var buttons := _all_buttons(inst, []).size()
	assert_eq(buttons, 10, "all buttons built")
	assert_eq(inst.game_area.size, Vector2(240, 160), "game area reported")

func test_controls_survive_pause():
	var inst = add_child_autofree(_controls())
	yield(get_tree(), "idle_frame")
	assert_eq(inst.pause_mode, Node.PAUSE_MODE_PROCESS,
		"pad keeps working while the tree is paused")
	var jump := _find_button(inst, "jump")
	get_tree().paused = true
	assert_true(jump.can_process(), "button still processes while paused")
	get_tree().paused = false

func test_button_press_sets_action():
	var inst = add_child_autofree(_controls())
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

func test_preview_scene_loads():
	var inst = add_child_autofree(load(TEST_SCENE).instance())
	yield(get_tree(), "idle_frame")
	assert_string_contains(inst.get_status(), "TOUCH")

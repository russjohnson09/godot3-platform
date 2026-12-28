extends "res://addons/gut/test.gd"

# Animation viewer: key cycling drives the player's SpriteFrames.

const VIEWER := "res://scenes/tests/anim_viewer.tscn"

func _key(scancode: int) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.scancode = scancode
		ev.pressed = pressed
		Input.parse_input_event(ev)

func after_each() -> void:
	for action in ["move_left", "move_right", "jump", "dash", "fire", "quit"]:
		Input.action_release(action)

func test_viewer_loads_and_shows_first_anim():
	var inst = add_child_autofree(load(VIEWER).instance())
	yield(get_tree(), "idle_frame")
	assert_string_contains(inst.get_status(), "idle")

func test_right_arrow_cycles_animation():
	var inst = add_child_autofree(load(VIEWER).instance())
	yield(get_tree(), "idle_frame")
	_key(KEY_RIGHT)
	yield(get_tree(), "idle_frame")
	assert_string_contains(inst.get_status(), "stand")

func test_cycle_wraps_around():
	var inst = add_child_autofree(load(VIEWER).instance())
	yield(get_tree(), "idle_frame")
	_key(KEY_LEFT)
	yield(get_tree(), "idle_frame")
	assert_string_contains(inst.get_status(), "hurt")

func test_t_key_spins_and_resets():
	var inst = add_child_autofree(load(VIEWER).instance())
	yield(get_tree(), "idle_frame")
	_key(KEY_T)
	for _i in 10:
		yield(get_tree(), "idle_frame")
	var s: AnimatedSprite = inst._sprites[0]
	assert_gt(abs(s.rotation_degrees), 0.0, "T starts spinning")
	_key(KEY_T)
	yield(get_tree(), "idle_frame")
	assert_eq(s.rotation_degrees, 0.0, "T again stops and resets rotation")

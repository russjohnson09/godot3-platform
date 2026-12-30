extends "res://addons/gut/test.gd"

# Pause menu: open() pauses the whole tree except the menu itself
# (pause_mode=PROCESS), select/start navigate options.

const SCENE := "res://scenes/tests/character_test.tscn"
const MENU_SCENE := "res://scenes/pause_menu.tscn"

var _s: Node2D = null

func before_each() -> void:
	_s = add_child_autofree(load(SCENE).instance())

func after_each() -> void:
	get_tree().paused = false

func _press(action: String) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	return ev

func test_open_pauses_tree():
	_s._pause.open()
	assert_true(get_tree().paused)
	assert_true(_s._pause.visible)

func test_close_unpauses_and_hides():
	_s._pause.open()
	_s._pause.close()
	assert_false(get_tree().paused)
	assert_false(_s._pause.visible)

func test_start_key_opens_menu():
	_s._unhandled_input(_press("start"))
	assert_true(_s._pause.visible)
	assert_true(get_tree().paused)

func test_menu_hidden_ignores_input():
	_s._pause._unhandled_input(_press("move_down"))
	assert_eq(_s._pause._selected, 0)

func test_menu_move_and_activate_resume():
	var menu: CanvasLayer = add_child_autofree(load(MENU_SCENE).instance())
	menu.open()
	menu._unhandled_input(_press("move_down"))
	assert_eq(menu._selected, 1)
	menu._unhandled_input(_press("move_up"))
	menu._unhandled_input(_press("start"))  # resume is selected
	assert_false(get_tree().paused)
	assert_false(menu.visible)

func test_exit_stage_row_gated_by_exit_scene():
	var menu: CanvasLayer = add_child_autofree(load(MENU_SCENE).instance())
	menu.open()
	assert_false(menu._exit.visible)
	assert_false(menu._nav().has(menu._exit))
	menu.exit_scene = "res://scenes/overworld.tscn"
	menu.open()
	assert_true(menu._exit.visible)
	assert_true(menu._nav().has(menu._exit))

func test_menu_pause_mode_survives_pause():
	var menu: CanvasLayer = add_child_autofree(load(MENU_SCENE).instance())
	menu.open()
	assert_eq(menu.pause_mode, Node.PAUSE_MODE_PROCESS)

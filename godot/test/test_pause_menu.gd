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

func test_volume_rows_adjust_bus_levels():
	var menu: CanvasLayer = add_child_autofree(load(MENU_SCENE).instance())
	menu.open()
	var sfx := AudioServer.get_bus_index("sfx")
	var bgm := AudioServer.get_bus_index("bgm")
	assert_ne(sfx, -1, "sfx bus exists")
	assert_ne(bgm, -1, "bgm bus exists")
	AudioServer.set_bus_volume_db(sfx, 0.0)
	menu._unhandled_input(_press("move_down"))
	menu._unhandled_input(_press("move_down")) # sfx vol row
	menu._unhandled_input(_press("move_left"))
	assert_lt(AudioServer.get_bus_volume_db(sfx), 0.0)
	assert_true(menu.get_node("Center/Panel/VBox/Options/SfxVol").text.find("90%") >= 0)
	menu._unhandled_input(_press("move_right"))
	assert_almost_eq(AudioServer.get_bus_volume_db(sfx), 0.0, 0.01)
	AudioServer.set_bus_volume_db(sfx, 0.0)

func test_debug_clear_rows_toggle_session():
	Session.save_path = "user://test_save_pause.cfg"
	Session.cleared = {}
	var menu: CanvasLayer = load(MENU_SCENE).instance()
	menu.debug_levels = PoolStringArray(["level_1"])
	add_child_autofree(menu)
	menu.open()
	var row: Label = menu._clear_rows[0]
	var idx: int = menu._nav().find(row)
	assert_gt(idx, -1)
	assert_true(row.text.find("level_1 clear: off") >= 0)
	menu._activate(idx)
	assert_true(Session.is_cleared("level_1"))
	menu._activate(idx)
	assert_false(Session.is_cleared("level_1"))
	var d := Directory.new()
	d.remove("user://test_save_pause.cfg")
	Session.save_path = Session.SAVE_PATH

func test_menu_pause_mode_survives_pause():
	var menu: CanvasLayer = add_child_autofree(load(MENU_SCENE).instance())
	menu.open()
	assert_eq(menu.pause_mode, Node.PAUSE_MODE_PROCESS)

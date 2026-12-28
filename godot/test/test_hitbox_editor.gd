extends "res://addons/gut/test.gd"

# Hitbox editor: drag-draw/move creates per-frame boxes, apply-to-all
# writes an anim default, save roundtrips through characters.json.

const EDITOR_SCENE := "res://scenes/tests/hitbox_editor.tscn"
const FRAMES_BUILDER: Script = preload("res://scripts/player_frames.gd")
const CHARS_TEST_PATH := "user://test_hitbox_characters.json"

var _editor: Control = null

func before_each() -> void:
	_editor = add_child_autofree(load(EDITOR_SCENE).instance())
	_editor.save_path = CHARS_TEST_PATH
	var src := File.new()
	src.open(FRAMES_BUILDER.CHARACTERS_PATH, File.READ)
	var text := src.get_as_text()
	src.close()
	var dst := File.new()
	dst.open(CHARS_TEST_PATH, File.WRITE)
	dst.store_string(text)
	dst.close()

func test_scene_loads():
	assert_not_null(_editor)

func test_panel_min_width_enforced():
	# Godot 3 serializes this as rect_min_size; custom_minimum_size is
	# silently ignored, which collapsed the sidebar in editor saves.
	assert_true(_editor.get_node("Root/Panel").rect_min_size.x >= 600.0)

func test_drag_draw_creates_hit_box():
	_editor._begin_drag(Vector2(10, -40))
	_editor._update_drag(Vector2(30, -20))
	_editor._end_drag(Vector2(30, -20))
	var anim: String = _editor._sprite.animation
	assert_eq(_editor._boxes[anim].hit[0], Rect2(10, -40, 20, 20))
	assert_true(_editor._dirty)

func test_drag_inside_moves_box():
	_editor._begin_drag(Vector2(10, -40))
	_editor._update_drag(Vector2(30, -20))
	_editor._end_drag(Vector2(30, -20))
	_editor._begin_drag(Vector2(20, -30))
	_editor._update_drag(Vector2(25, -25))
	_editor._end_drag(Vector2(25, -25))
	var anim: String = _editor._sprite.animation
	assert_eq(_editor._boxes[anim].hit[0].position, Vector2(15, -35))

func test_apply_all_frames_sets_default():
	_editor._begin_drag(Vector2(0, -30))
	_editor._update_drag(Vector2(20, -10))
	_editor._end_drag(Vector2(20, -10))
	_editor._on_all_frames()
	var anim: String = _editor._sprite.animation
	assert_eq(_editor._boxes[anim].hit["default"], Rect2(0, -30, 20, 20))

func test_save_boxes_roundtrip():
	_editor._begin_drag(Vector2(5, -35))
	_editor._update_drag(Vector2(40, -15))
	_editor._end_drag(Vector2(40, -15))
	_editor._save()
	var anim: String = _editor._sprite.animation
	var merged: Dictionary = FRAMES_BUILDER.anim_boxes("hunter", CHARS_TEST_PATH)
	assert_eq(merged[anim].hit[0], Rect2(5, -35, 35, 20))

func test_event_list_has_player_methods():
	var items := []
	for i in _editor._ev_list.get_item_count():
		items.append(_editor._ev_list.get_item_text(i))
	assert_has(items, "fire_projectile")
	assert_has(items, "melee_contact")

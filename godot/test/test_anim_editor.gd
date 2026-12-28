extends "res://addons/gut/test.gd"

# Anim offset editor: scene loads, nudging edits per-frame offsets,
# save writes JSON that anim_offs merges over the table defaults.

const EDITOR_SCENE := "res://scenes/tests/anim_editor.tscn"
const FRAMES_BUILDER: Script = preload("res://scripts/player_frames.gd")
const TEST_PATH := "user://test_anim_offsets.json"
const CHARS_TEST_PATH := "user://test_characters.json"

var _editor: Node2D = null

func before_each() -> void:
	_editor = add_child_autofree(load(EDITOR_SCENE).instance())
	_editor.save_path = TEST_PATH
	_editor.chars_path = CHARS_TEST_PATH
	_copy_chars_file()

func _copy_chars_file() -> void:
	var src := File.new()
	src.open(FRAMES_BUILDER.CHARACTERS_PATH, File.READ)
	var text := src.get_as_text()
	src.close()
	var dst := File.new()
	dst.open(CHARS_TEST_PATH, File.WRITE)
	dst.store_string(text)
	dst.close()

func test_scene_loads():
	assert_not_null(load(EDITOR_SCENE))

func test_nudge_sets_frame_offset():
	_editor._nudge(Vector2(1, 0))
	assert_eq(_editor._offs[_editor._sprite.animation][_editor._sprite.frame], Vector2(1, 0))
	assert_eq(_editor._sprite.offset.x, 1.0, "offset applied to sprite")

func test_reset_clears_offset():
	_editor._nudge(Vector2(2, 0))
	_editor._reset_frame()
	assert_false(_editor._offs[_editor._sprite.animation].has(_editor._sprite.frame))
	assert_eq(_editor._sprite.offset, Vector2.ZERO)

func test_save_and_merge_roundtrip():
	_editor._nudge(Vector2(3, 0))
	_editor._save()
	var merged: Dictionary = FRAMES_BUILDER.anim_offs("hunter", TEST_PATH)
	var anim: String = _editor._sprite.animation
	assert_eq(merged[anim][_editor._sprite.frame], Vector2(3, 0))

func test_save_writes_axis_units():
	_editor._nudge(Vector2(3, 0))
	_editor._save()
	var axes: Dictionary = FRAMES_BUILDER.anim_axes("hunter", TEST_PATH)
	var anim: String = _editor._sprite.animation
	# hunter cell 62x54: delta +3 right -> axis 28 (31-3), feet y stays 54
	assert_eq(axes[anim][_editor._sprite.frame], Vector2(28, 54))

func test_flip_mirrors_offset():
	_editor._nudge(Vector2(4, 0))
	_editor._flip()
	assert_eq(_editor._sprite.offset.x, -4.0, "flipped offset mirrors x")

func test_swap_character_reloads_offsets():
	assert_eq(_editor._character, "hunter")
	_editor._swap_character()
	assert_eq(_editor._character, "hero")
	assert_true(_editor._offs.has("attack"), "hero attack default offs loaded")

func test_commit_event_binds_frame():
	_editor._commit_event("foo")
	var anim: String = _editor._sprite.animation
	assert_eq(_editor._events[anim][_editor._sprite.frame], "foo")

func test_save_events_roundtrip():
	_editor._commit_event("fire_projectile")
	_editor._save()
	var merged: Dictionary = FRAMES_BUILDER.anim_events("hunter", CHARS_TEST_PATH)
	var anim: String = _editor._sprite.animation
	assert_eq(merged[anim][_editor._sprite.frame], "fire_projectile")

func test_invalid_method_warns_but_saves():
	_editor._editing_event = true
	_editor._edit.text = "not_a_real_method"
	assert_ne(_editor._event_warning(), "", "warns on unknown method")
	_editor._commit_event("not_a_real_method")
	_editor._save()
	var merged: Dictionary = FRAMES_BUILDER.anim_events("hunter", CHARS_TEST_PATH)
	var anim: String = _editor._sprite.animation
	assert_eq(merged[anim][_editor._sprite.frame], "not_a_real_method",
		"invalid method still saves")

func test_valid_method_no_warning():
	_editor._editing_event = true
	_editor._edit.text = "fire_projectile"
	assert_eq(_editor._event_warning(), "")

func test_clearing_event_removes_from_file():
	# hunter attack frame 1 carries fire_projectile in characters.json
	_editor._show(_editor._anims.find("attack"))
	_editor._step_frame(1)
	assert_eq(_editor._current_event(), "fire_projectile")
	_editor._commit_event("")
	_editor._save()
	var merged: Dictionary = FRAMES_BUILDER.anim_events("hunter", CHARS_TEST_PATH)
	assert_false(merged.get("attack", {}).has(1), "cleared event gone from file")

func test_exit_autosaves_dirty_edits():
	var f := File.new()
	f.open(TEST_PATH, File.WRITE)
	f.store_string("{}")
	f.close()
	_editor._nudge(Vector2(5, 0))
	var anim: String = _editor._sprite.animation
	_editor.free()
	var merged: Dictionary = FRAMES_BUILDER.anim_offs("hunter", TEST_PATH)
	assert_eq(merged[anim][0], Vector2(5, 0),
		"leaving the editor autosaves dirty edits")

func test_exit_clean_does_not_write():
	var f := File.new()
	f.open(TEST_PATH, File.WRITE)
	f.store_string("{}")
	f.close()
	_editor.free()
	f.open(TEST_PATH, File.READ)
	assert_eq(f.get_as_text(), "{}", "no edits, no autosave")
	f.close()

func test_anim_boxes_char_default_hurt():
	var boxes: Dictionary = FRAMES_BUILDER.anim_boxes("hunter")
	assert_eq(boxes.idle.hurt["default"], Rect2(-10, -48, 20, 48),
		"char-level hurt default reaches every anim")

func test_anim_boxes_anim_hit():
	var boxes: Dictionary = FRAMES_BUILDER.anim_boxes("hero")
	assert_eq(boxes.attack.hit[2], Rect2(5, -50, 40, 30), "strike frame hit box")
	assert_false(boxes.idle.has("hit"), "idle has no attack box")

func test_json_pretty_inline_scalar_arrays():
	var s: String = FRAMES_BUILDER.json_pretty({"a": [1, 2], "b": {"c": "x"}})
	assert_true(s.find('"a": [1, 2]') >= 0, "scalar arrays stay inline")
	assert_eq(str(parse_json(s).a), "[1, 2]", "output still parses")

func test_save_events_preserves_other_data():
	_editor._commit_event("foo")
	_editor._save()
	var f := File.new()
	f.open(CHARS_TEST_PATH, File.READ)
	var data: Dictionary = parse_json(f.get_as_text())
	f.close()
	assert_eq(str(data.characters.hunter.cell), "[62, 54]", "cell untouched")
	assert_eq(data.characters.hero.anims.attack.events["2"], "melee_contact",
		"other character's events untouched")

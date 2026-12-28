extends "res://addons/gut/test.gd"

# Anim offset editor: scene loads, nudging edits per-frame offsets,
# save writes JSON that anim_offs merges over the table defaults.

const EDITOR_SCENE := "res://scenes/tests/anim_editor.tscn"
const FRAMES_BUILDER: Script = preload("res://scripts/player_frames.gd")
const TEST_PATH := "user://test_anim_offsets.json"

var _editor: Node2D = null

func before_each() -> void:
	_editor = add_child_autofree(load(EDITOR_SCENE).instance())
	_editor.save_path = TEST_PATH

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

extends Node2D

# Anim editor: tune per-frame sprite.offset ("axis" data, like
# MUGEN's per-sprite axes) and frame-keyed events with live preview.
# Axes save to assets/characters/anim_offsets.json, events save into
# assets/characters/characters.json - merged/loaded by player_frames.gd.
# Dirty edits autosave on scene exit, so switching to character
# test (test-lab 4) and back keeps them live. W saves explicitly.
# Keys: ,/. anim, space next frame, A autoplay, arrows nudge 1px
#       (shift = 5px), R reset frame, E edit frame event, F flip,
#       V character, W save, q quit.

const FRAMES_BUILDER: Script = preload("res://scripts/player_frames.gd")
const PLAYER_SCRIPT: Script = preload("res://scripts/player.gd")
const FONT: DynamicFont = preload("res://assets/fonts/dogica_pixel_8.tres")
const BIG_SCALE := 3.0
const GROUND_Y := 140.0
# Wide dev window: with stretch "expand" the extra width becomes
# logical space to the right of the accurate 240x160 game area.
# Restored on exit; exports/deploys are untouched.
const WIDE_WINDOW := Vector2(1080, 480)

var save_path: String = FRAMES_BUILDER.OFFSETS_PATH
var chars_path: String = FRAMES_BUILDER.CHARACTERS_PATH
var _saved_window_size := Vector2.ZERO

var _character := FRAMES_BUILDER.DEFAULT
var _anims := []
var _anim_i := 0
var _offs := {}
var _events := {}
var _boxes := {}
var _box_lines := {}
var _sprite: AnimatedSprite = null
var _target: Object = null
var _flipped := false
var _autoplay := false
var _saved := false
var _dirty := false
var _markers := []
var _editing_event := false
var _edit: LineEdit = null
var _warn: Label = null

onready var _label: Label = $HUD/Label

func _ready() -> void:
	_enter_wide_window()
	_floor_band()
	_target = PLAYER_SCRIPT.new()
	_make_event_ui()
	_sprite = AnimatedSprite.new()
	_sprite.scale = Vector2(BIG_SCALE, BIG_SCALE)
	_sprite.connect("frame_changed", self, "_apply_offset")
	add_child(_sprite)
	_load_character()
	_show(0)
	call_deferred("_layout_ui")

func _exit_tree() -> void:
	if _editing_event:
		# data only - children are already out of the tree here
		_store_event(_edit.text)
		_editing_event = false
	if _dirty:
		_save()  # autosave so character_test sees the edits
	_target.free()
	if _saved_window_size != Vector2.ZERO:
		OS.window_size = _saved_window_size
		_saved_window_size = Vector2.ZERO

# Widen the window so stretch "expand" grants extra logical space
# on the right (height stays the 3x-fitting axis). The left 240x160
# remains the exact in-game render - accuracy by construction.
func _enter_wide_window() -> void:
	if OS.get_name() == "Server" or OS.window_size.x >= WIDE_WINDOW.x:
		return
	_saved_window_size = OS.window_size
	OS.window_size = WIDE_WINDOW
	OS.center_window()

# HUD moves to the right-side panel when the window is wide;
# falls back to the bottom strip (tests, small windows).
func _layout_ui() -> void:
	var wide := get_viewport().size.x > 300
	var px := 244.0 if wide else 4.0
	_label.rect_position = Vector2(px, 4 if wide else 144)
	_label.rect_size = Vector2(112 if wide else 232, 70 if wide else 14)
	_label.autowrap = wide
	_edit.rect_position = Vector2(px, 74 if wide else 114)
	_edit.rect_size = Vector2(112 if wide else 160, 12)
	_warn.rect_position = Vector2(px, 88 if wide else 128)
	_warn.rect_size.x = 112 if wide else 232
	_warn.autowrap = wide

func _unhandled_key_input(event: InputEventKey) -> void:
	if not event.pressed:
		return
	if _editing_event:
		match event.scancode:
			KEY_ESCAPE:
				_cancel_event_edit()
				get_tree().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER:
				_commit_event(_edit.text)
				get_tree().set_input_as_handled()
			# anything else propagates - e.g. test-lab scene keys;
			# _exit_tree commits the field if a switch happens
		return
	if event.is_action_pressed("quit"):
		get_tree().quit()
		return
	var step := 5.0 if event.shift else 1.0
	match event.scancode:
		KEY_COMMA: _show(_anim_i - 1)
		KEY_PERIOD: _show(_anim_i + 1)
		KEY_SPACE: _step_frame(1)
		KEY_A: _toggle_play()
		KEY_LEFT: _nudge(Vector2(-step, 0))
		KEY_RIGHT: _nudge(Vector2(step, 0))
		KEY_UP: _nudge(Vector2(0, -step))
		KEY_DOWN: _nudge(Vector2(0, step))
		KEY_R: _reset_frame()
		KEY_E: _begin_event_edit()
		KEY_F: _flip()
		KEY_V: _swap_character()
		KEY_W: _save()
		_: return
	get_tree().set_input_as_handled()

func get_status() -> String:
	return "ANIM EDITOR | %s" % _sprite.animation

func _floor_band() -> void:
	var band := Polygon2D.new()
	band.polygon = PoolVector2Array([
		Vector2(0, GROUND_Y), Vector2(240, GROUND_Y), Vector2(240, 160), Vector2(0, 160)])
	band.color = Color(0.2, 0.22, 0.3)
	add_child(band)
	# Panel backdrop + divider for the expanded area (x >= 240);
	# out of view when the window is not widened.
	var panel := Polygon2D.new()
	panel.polygon = PoolVector2Array([
		Vector2(241, 0), Vector2(360, 0), Vector2(360, 160), Vector2(241, 160)])
	panel.color = Color(0.12, 0.13, 0.17)
	add_child(panel)
	var divider := Line2D.new()
	divider.points = PoolVector2Array([Vector2(240, 0), Vector2(240, 160)])
	divider.width = 1
	divider.default_color = Color(0.35, 0.4, 0.55)
	add_child(divider)

func _make_event_ui() -> void:
	_edit = LineEdit.new()
	_edit.rect_position = Vector2(4, 114)
	_edit.rect_size = Vector2(160, 12)
	_edit.add_font_override("font", FONT)
	_edit.visible = false
	_edit.connect("text_entered", self, "_commit_event")
	_edit.connect("text_changed", self, "_on_event_text_changed")
	$HUD.add_child(_edit)
	_warn = Label.new()
	_warn.rect_position = Vector2(4, 128)
	_warn.add_font_override("font", FONT)
	_warn.add_color_override("font_color", Color(1.0, 0.45, 0.35))
	$HUD.add_child(_warn)

func _load_character() -> void:
	for m in _markers:
		m.queue_free()
	_markers.clear()
	_offs = FRAMES_BUILDER.anim_offs(_character)
	_events = FRAMES_BUILDER.anim_events(_character, chars_path)
	_boxes = FRAMES_BUILDER.anim_boxes(_character, chars_path)
	_sprite.frames = FRAMES_BUILDER.build(_character)
	var cell: Vector2 = FRAMES_BUILDER.cell_size(_character)
	_sprite.position = Vector2(120, GROUND_Y - cell.y * BIG_SCALE / 2.0)
	_anims = _sprite.frames.get_animation_names()
	_markers = _make_markers(cell)

func _make_markers(cell: Vector2) -> Array:
	var pos: Vector2 = _sprite.position
	var hw := cell.x * BIG_SCALE / 2.0
	var hh := cell.y * BIG_SCALE / 2.0
	var out := []
	var outline := Line2D.new()
	outline.points = PoolVector2Array([
		Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh),
		Vector2(-hw, hh), Vector2(-hw, -hh)])
	outline.width = 1
	outline.default_color = Color(0.35, 0.4, 0.55)
	outline.position = pos
	add_child(outline)
	out.append(outline)
	for pts in [[Vector2(-8, 0), Vector2(8, 0)], [Vector2(0, -8), Vector2(0, 8)]]:
		var c := Line2D.new()
		c.points = PoolVector2Array(pts)
		c.width = 1
		c.default_color = Color(1.0, 0.3, 0.3)
		c.position = pos
		add_child(c)
		out.append(c)
	# hit (red) / hurt (blue) boxes - MUGEN Clsn1/Clsn2 colors
	_box_lines.clear()
	for spec in [["hit", Color(1.0, 0.25, 0.25)], ["hurt", Color(0.3, 0.5, 1.0)]]:
		var b := Line2D.new()
		b.width = 1
		b.default_color = spec[1]
		b.position = pos
		add_child(b)
		_box_lines[spec[0]] = b
		out.append(b)
	return out

func _show(i: int) -> void:
	_anim_i = posmod(i, _anims.size())
	_sprite.animation = _anims[_anim_i]
	_sprite.frame = 0
	_sprite.playing = _autoplay
	_apply_offset()

func _step_frame(d: int) -> void:
	_autoplay = false
	_sprite.playing = false
	var n := _sprite.frames.get_frame_count(_sprite.animation)
	_sprite.frame = posmod(_sprite.frame + d, n)
	_apply_offset()

func _toggle_play() -> void:
	_autoplay = not _autoplay
	_sprite.playing = _autoplay
	_update_label()

func _nudge(d: Vector2) -> void:
	var anim: String = _sprite.animation
	if not _offs.has(anim):
		_offs[anim] = {}
	var f: int = _sprite.frame
	_offs[anim][f] = _offs[anim].get(f, Vector2.ZERO) + d
	_dirty = true
	_saved = false
	_apply_offset()

func _reset_frame() -> void:
	var anim: String = _sprite.animation
	if _offs.has(anim):
		_offs[anim].erase(_sprite.frame)
	_dirty = true
	_saved = false
	_apply_offset()

func _flip() -> void:
	_flipped = not _flipped
	_sprite.flip_h = _flipped
	_apply_offset()

func _swap_character() -> void:
	var ids := FRAMES_BUILDER.character_ids()
	_character = ids[(ids.find(_character) + 1) % ids.size()]
	_load_character()
	_show(_anim_i)

func _save() -> void:
	FRAMES_BUILDER.save_offsets(_character, _offs, save_path)
	FRAMES_BUILDER.save_events(_character, _events, chars_path)
	_saved = true
	_dirty = false
	_update_label()

func _current_event() -> String:
	return _events.get(_sprite.animation, {}).get(_sprite.frame, "")

func _begin_event_edit() -> void:
	_editing_event = true
	_edit.text = _current_event()
	_edit.visible = true
	_edit.grab_focus()
	_edit.caret_position = _edit.text.length()
	_update_label()

func _store_event(text: String) -> void:
	var anim: String = _sprite.animation
	if not _events.has(anim):
		_events[anim] = {}
	if text.empty():
		_events[anim].erase(_sprite.frame)
	else:
		_events[anim][_sprite.frame] = text
	_dirty = true
	_saved = false

func _commit_event(text: String) -> void:
	_store_event(text)
	_editing_event = false
	_edit.visible = false
	_edit.release_focus()
	_update_label()

func _cancel_event_edit() -> void:
	_editing_event = false
	_edit.visible = false
	_edit.release_focus()
	_update_label()

func _on_event_text_changed(_text: String) -> void:
	_update_label()

# Method names resolve at runtime on the player instance - a name
# that does not exist still saves, but shows a warning.
func _event_warning() -> String:
	var method := _edit.text if _editing_event else _current_event()
	if method == "" or _target.has_method(method):
		return ""
	return 'warn: "%s" is not a method on player.gd' % method

func _apply_offset() -> void:
	var a: Dictionary = _offs.get(_sprite.animation, {})
	var off: Vector2 = a.get(_sprite.frame, Vector2.ZERO)
	_sprite.offset = Vector2(off.x * (-1 if _flipped else 1), off.y)
	_update_boxes()
	_update_label()

func _update_boxes() -> void:
	var a: Dictionary = _boxes.get(_sprite.animation, {})
	for kind in _box_lines:
		var line: Line2D = _box_lines[kind]
		var b: Dictionary = a.get(kind, {})
		var r = b.get(_sprite.frame, b.get("default", null))
		if r == null:
			line.points = PoolVector2Array()
			continue
		var p: Vector2 = r.position * BIG_SCALE
		var s: Vector2 = r.size * BIG_SCALE
		if _flipped:
			p.x = -p.x - s.x
		line.points = PoolVector2Array(
				[p, p + Vector2(s.x, 0), p + s, p + Vector2(0, s.y), p])

func _update_label() -> void:
	var anim: String = _sprite.animation
	var a: Dictionary = _offs.get(anim, {})
	var off: Vector2 = a.get(_sprite.frame, Vector2.ZERO)
	var cell: Vector2 = FRAMES_BUILDER.cell_size(_character)
	var axis := Vector2(cell.x / 2 - off.x, cell.y - off.y)
	var ev := _current_event()
	var warn := _event_warning()
	_warn.text = warn
	_label.text = "%s | %s %d/%d | axis(%.0f,%.0f) | ev:%s%s%s\n" % [
		_character, anim, _sprite.frame + 1,
		_sprite.frames.get_frame_count(anim), axis.x, axis.y,
		ev if ev != "" else "-",
		"!" if warn != "" and not _editing_event else "",
		" saved" if _saved else ""] + \
		",/. anim  space frame  arrows nudge(shift 5)  A play  R reset  E event  F flip  V char  W save"

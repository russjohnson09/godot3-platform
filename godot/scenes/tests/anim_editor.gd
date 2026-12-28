extends Node2D

# Anim offset editor: tune per-frame sprite.offset ("axis" data, like
# MUGEN's per-sprite axes) with live preview. Saves to
# assets/characters/anim_offsets.json, merged by player_frames.gd.
# Keys: ,/. anim, space next frame, A autoplay, arrows nudge 1px
#       (shift = 5px), R reset frame, F flip, V character, W save, q quit.

const FRAMES_BUILDER: Script = preload("res://scripts/player_frames.gd")
const BIG_SCALE := 3.0
const GROUND_Y := 140.0

var save_path: String = FRAMES_BUILDER.OFFSETS_PATH

var _character := FRAMES_BUILDER.DEFAULT
var _anims := []
var _anim_i := 0
var _offs := {}
var _sprite: AnimatedSprite = null
var _flipped := false
var _autoplay := false
var _saved := false
var _markers := []

onready var _label: Label = $HUD/Label

func _ready() -> void:
	_floor_band()
	_sprite = AnimatedSprite.new()
	_sprite.scale = Vector2(BIG_SCALE, BIG_SCALE)
	_sprite.connect("frame_changed", self, "_apply_offset")
	add_child(_sprite)
	_load_character()
	_show(0)

func _unhandled_key_input(event: InputEventKey) -> void:
	if not event.pressed:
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
		KEY_F: _flip()
		KEY_V: _swap_character()
		KEY_W: _save()
		_: return
	get_tree().set_input_as_handled()

func get_status() -> String:
	return "OFFSET EDITOR | %s" % _sprite.animation

func _floor_band() -> void:
	var band := Polygon2D.new()
	band.polygon = PoolVector2Array([
		Vector2(0, GROUND_Y), Vector2(240, GROUND_Y), Vector2(240, 160), Vector2(0, 160)])
	band.color = Color(0.2, 0.22, 0.3)
	add_child(band)

func _load_character() -> void:
	for m in _markers:
		m.queue_free()
	_markers.clear()
	_offs = FRAMES_BUILDER.anim_offs(_character)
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
	_saved = false
	_apply_offset()

func _reset_frame() -> void:
	var anim: String = _sprite.animation
	if _offs.has(anim):
		_offs[anim].erase(_sprite.frame)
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
	_saved = true
	_update_label()

func _apply_offset() -> void:
	var a: Dictionary = _offs.get(_sprite.animation, {})
	var off: Vector2 = a.get(_sprite.frame, Vector2.ZERO)
	_sprite.offset = Vector2(off.x * (-1 if _flipped else 1), off.y)
	_update_label()

func _update_label() -> void:
	var anim: String = _sprite.animation
	var a: Dictionary = _offs.get(anim, {})
	var off: Vector2 = a.get(_sprite.frame, Vector2.ZERO)
	var cell: Vector2 = FRAMES_BUILDER.cell_size(_character)
	var axis := Vector2(cell.x / 2 - off.x, cell.y - off.y)
	_label.text = "%s | %s %d/%d | axis(%.0f,%.0f)%s\n" % [
		_character, anim, _sprite.frame + 1,
		_sprite.frames.get_frame_count(anim), axis.x, axis.y,
		" saved" if _saved else ""] + \
		",/. anim  space frame  arrows nudge(shift 5)  A play  R reset  F flip  V char  W save"

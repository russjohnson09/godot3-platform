extends Node2D

# Animation viewer: plays the player's SpriteFrames for manual inspection.
# Pure sprites - no physics objects. Run standalone or via the test lab (key 5).
# Keys: left/right cycle anim, space replay, F flip, S replay sfx,
#       T spin (pivot check), q quit.

const FRAMES_BUILDER: Script = preload("res://scripts/player_frames.gd")
# SpriteFrames returns animation names sorted; pin the presentation order.
const ANIM_ORDER := ["idle", "stand", "run", "jump", "fall", "dash", "crouch",
	"crouch-shoot", "attack", "hurt"]
const ANIM_SFX := {
	"jump": preload("res://audio/sfx/jump.wav"),
	"dash": preload("res://audio/sfx/dash.wav"),
	"attack": preload("res://audio/sfx/shoot.wav"),
	"crouch-shoot": preload("res://audio/sfx/shoot.wav"),
	"hurt": preload("res://audio/sfx/hit.wav"),
}
const BIG_SCALE := 2.0

var _anims := []
var _index := 0
var _sprites := []
var _sfx: AudioStreamPlayer = null
var _spinning := false

onready var _label: Label = $HUD/Label

func _ready() -> void:
	_floor_band()
	var frames: SpriteFrames = FRAMES_BUILDER.build()
	_add_preview(frames, Vector2(45, 117), 1.0)      # feet on the floor band
	_add_preview(frames, Vector2(150, 90), BIG_SCALE)
	_sfx = AudioStreamPlayer.new()
	add_child(_sfx)
	var names: Array = frames.get_animation_names()
	for a in ANIM_ORDER:
		if names.has(a):
			_anims.append(a)
	for a in names:
		if not _anims.has(a):
			_anims.append(a)
	_show(0)

func _process(delta: float) -> void:
	if _spinning:
		for s in _sprites:
			s.rotation_degrees += 120.0 * delta

func _unhandled_key_input(event: InputEventKey) -> void:
	if not event.pressed:
		return
	if event.is_action_pressed("quit"):
		get_tree().quit()
		return
	match event.scancode:
		KEY_RIGHT, KEY_UP: _show(_index + 1)
		KEY_LEFT, KEY_DOWN: _show(_index - 1)
		KEY_SPACE, KEY_ENTER: _show(_index)
		KEY_F: _flip()
		KEY_S: _play_sfx(_anims[_index])
		KEY_T: _toggle_spin()
		_: return
	get_tree().set_input_as_handled()

func get_status() -> String:
	if _anims.empty():
		return "ANIM viewer"
	return "ANIM %s (%d/%d) | <- -> anim, space replay, F flip, S sfx" % [
		_anims[_index], _index + 1, _anims.size()]

func _floor_band() -> void:
	var band := Polygon2D.new()
	band.polygon = PoolVector2Array([
		Vector2(0, 144), Vector2(240, 144), Vector2(240, 160), Vector2(0, 160)])
	band.color = Color(0.2, 0.22, 0.3)
	add_child(band)

func _toggle_spin() -> void:
	_spinning = not _spinning
	if not _spinning:
		for s in _sprites:
			s.rotation_degrees = 0.0

func _add_preview(frames: SpriteFrames, pos: Vector2, scale_: float) -> void:
	var s := AnimatedSprite.new()
	s.frames = frames
	s.position = pos
	s.scale = Vector2(scale_, scale_)
	add_child(s)
	_sprites.append(s)
	_pivot_marker(pos, scale_)

func _pivot_marker(pos: Vector2, scale_: float) -> void:
	var cell: Vector2 = FRAMES_BUILDER.cell_size()
	var w: float = cell.x
	var h: float = cell.y
	var outline := Line2D.new()
	outline.points = PoolVector2Array([
		Vector2(-w / 2, -h / 2), Vector2(w / 2, -h / 2),
		Vector2(w / 2, h / 2), Vector2(-w / 2, h / 2), Vector2(-w / 2, -h / 2)])
	outline.width = 1
	outline.default_color = Color(0.35, 0.4, 0.55)
	outline.position = pos
	outline.scale = Vector2(scale_, scale_)
	add_child(outline)
	var cross := Line2D.new()
	cross.points = PoolVector2Array([Vector2(-6, 0), Vector2(6, 0)])
	cross.width = 1
	cross.default_color = Color(1.0, 0.3, 0.3)
	cross.position = pos
	cross.scale = Vector2(scale_, scale_)
	add_child(cross)
	var cross_v := Line2D.new()
	cross_v.points = PoolVector2Array([Vector2(0, -6), Vector2(0, 6)])
	cross_v.width = 1
	cross_v.default_color = Color(1.0, 0.3, 0.3)
	cross_v.position = pos
	cross_v.scale = Vector2(scale_, scale_)
	add_child(cross_v)

func _show(i: int) -> void:
	_index = posmod(i, _anims.size())
	var anim: String = _anims[_index]
	for s in _sprites:
		s.animation = anim
		s.frame = 0
		s.playing = true
	_play_sfx(anim)
	_update_label()

func _flip() -> void:
	for s in _sprites:
		s.flip_h = not s.flip_h

func _play_sfx(anim: String) -> void:
	if ANIM_SFX.has(anim):
		_sfx.stream = ANIM_SFX[anim]
		_sfx.play()

func _update_label() -> void:
	var anim: String = _anims[_index]
	var f: SpriteFrames = _sprites[0].frames
	_label.text = "%s - %df @ %dfps%s\n<- -> anim  space replay  F flip  S sfx  T spin" % [
		anim,
		f.get_frame_count(anim),
		int(f.get_animation_speed(anim)),
		"" if f.get_animation_loop(anim) else " (once)",
	]

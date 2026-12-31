extends KinematicBody2D

# Killable enemy. Anims, sprite_y and hurt rects come from
# characters.json via player_frames.gd - the player's attack "hit"
# rects intersect our "hurt" rect to deal damage (integer HP, see
# docs/design/combat.md). Skeletons play "rise" on spawn.
#
# Placed as scenes/enemy.tscn - tune the exports per instance in
# the editor; the scene provides the $Sprite + $CollisionShape
# nodes this script drives.

signal died(enemy)

const FRAMES_BUILDER: Script = preload("res://scripts/player_frames.gd")

const GRAVITY := 1100.0
const DEATH_FADE := 0.7

export var character := "skeleton"
export var hp := 1
export var speed := 12.0
export var patrol_min := 0.0
export var patrol_max := 0.0  # patrol_max <= patrol_min = stand still
export var facing := -1
export var contact_damage := 1  # hurt rect doubles as the contact box; 0 = harmless
export var aggro_range := 0.0   # >0 = chase the player inside this radius

var _velocity := Vector2.ZERO
var _anim_offs := {}
var _anim_boxes := {}
var _dead := false
var _rising := false
var _death_timer := 0.0

onready var _sprite: AnimatedSprite = $Sprite
onready var _col: CollisionShape2D = $CollisionShape

func _ready() -> void:
	add_to_group("enemies")
	_sprite.frames = FRAMES_BUILDER.build(character)
	_sprite.position.y = FRAMES_BUILDER.char_meta(character).sprite_y
	_sprite.connect("frame_changed", self, "_on_frame_changed")
	_sprite.connect("animation_finished", self, "_on_anim_finished")
	_anim_offs = FRAMES_BUILDER.anim_offs(character)
	_anim_boxes = FRAMES_BUILDER.anim_boxes(character)
	_fit_body_shape()
	_sprite.flip_h = facing < 0
	if _sprite.frames.has_animation("rise"):
		_rising = true
		_sprite.play("rise")
	else:
		_sprite.play(_walk_anim())

func _walk_anim() -> String:
	return "walk" if _sprite.frames.has_animation("walk") else "float"

func _fit_body_shape() -> void:
	# Body-vs-geometry shape from the char-level hurt default so it
	# matches the sprite; refits the scene's CollisionShape node.
	var meta: Dictionary = FRAMES_BUILDER.char_meta(character)
	var r := Rect2(-8, -40, 16, 40)
	if meta.has("hurt") and meta.hurt.has("default"):
		var v: Array = meta.hurt["default"]
		r = Rect2(v[0], v[1], v[2] - v[0], v[3] - v[1])
	_col.position = r.position + r.size / 2
	(_col.shape as RectangleShape2D).extents = r.size / 2

func _physics_process(delta: float) -> void:
	if _dead:
		_death_timer -= delta
		modulate.a = max(0.0, _death_timer / DEATH_FADE)
		if _death_timer <= 0:
			queue_free()
		return
	_velocity.y += GRAVITY * delta
	var dir := 0
	if not _rising:
		dir = _steer()
	_velocity.x = dir * speed
	_velocity = move_and_slide(_velocity, Vector2.UP)
	_update_facing()

# AI: chase the player when aggroed, else walk the patrol bounds.
func _steer() -> int:
	var player := _find_player()
	if player != null and aggro_range > 0:
		var d: Vector2 = player.global_position - global_position
		if abs(d.x) <= aggro_range and abs(d.y) <= 64.0:
			if abs(d.x) < 8.0:
				return 0  # in contact range - hold position
			facing = int(sign(d.x))
			return facing
	if patrol_max > patrol_min:
		if position.x <= patrol_min:
			facing = 1
		elif position.x >= patrol_max:
			facing = -1
		return facing
	return 0

func _find_player() -> Node2D:
	var group := get_tree().get_nodes_in_group("player")
	return group[0] if not group.empty() else null

func is_dead() -> bool:
	return _dead

func hurt_rect() -> Rect2:
	# Hurt box for the current frame, in world space (authored +x
	# toward facing, feet origin - see data/characters-json.md).
	var kinds: Dictionary = _anim_boxes.get(_sprite.animation, {})
	var m: Dictionary = kinds.get("hurt", {})
	var r: Rect2 = m.get(_sprite.frame, m.get("default", Rect2(-8, -40, 8, 0)))
	return _to_world(r)

func _to_world(r: Rect2) -> Rect2:
	if facing < 0:
		r = Rect2(-r.end.x, r.position.y, r.size.x, r.size.y)
	return Rect2(r.position + position, r.size)

func take_damage(dmg: int) -> void:
	if _dead:
		return
	hp -= dmg
	if hp > 0:
		_hurt_flash()
		return
	_dead = true
	_death_timer = DEATH_FADE
	collision_layer = 0
	collision_mask = 0
	modulate = Color(1.0, 0.5, 0.5)
	_sprite.playing = false
	emit_signal("died", self)

func _hurt_flash() -> void:
	modulate = Color(1.0, 0.5, 0.5)
	yield(get_tree().create_timer(0.1), "timeout")
	if not _dead:
		modulate = Color.white

func _update_facing() -> void:
	_sprite.flip_h = facing < 0
	_apply_frame_offset()

func _on_frame_changed() -> void:
	_apply_frame_offset()

func _on_anim_finished() -> void:
	if _rising:
		_rising = false
		_sprite.play(_walk_anim())

func _apply_frame_offset() -> void:
	var anim_offs: Dictionary = _anim_offs.get(_sprite.animation, {})
	var off: Vector2 = anim_offs.get(_sprite.frame, Vector2.ZERO)
	_sprite.offset = Vector2(off.x * facing, off.y)

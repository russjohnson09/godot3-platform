extends KinematicBody2D

# Platformer character: run/jump/dash/attack with AnimatedSprite anims + SFX.

signal sfx(name)

const FRAMES_BUILDER: Script = preload("res://scripts/player_frames.gd")
const SFX := {
	"jump": preload("res://audio/sfx/jump.wav"),
	"land": preload("res://audio/sfx/land.wav"),
	"dash": preload("res://audio/sfx/dash.wav"),
	"attack": preload("res://audio/sfx/gothicvania/attack.wav"),
}

const GRAVITY := 1100.0
const RUN_SPEED := 70.0
const JUMP_SPEED := 260.0
const DASH_SPEED := 170.0
const DASH_TIME := 0.18
const ATTACK_TIME := 0.3
const JUMP_BUFFER := 0.12

export var character := "hero"  # FRAMES_BUILDER.DEFAULT

var velocity := Vector2.ZERO
var facing := 1

var _dash_timer := 0.0
var _attack_timer := 0.0
var _jump_buffer := 0.0
var _was_on_floor := false
var _anim_offs := {}
var _anim_events := {}
var _anim_boxes := {}
var _swing_hits := {}
var _last_event_key := ""

onready var _sprite: AnimatedSprite = $Sprite
onready var _col: CollisionShape2D = $CollisionShape

func _ready() -> void:
	_sprite.connect("frame_changed", self, "_on_frame_changed")
	_apply_character()
	_sprite.play("idle")

func _apply_character() -> void:
	_sprite.frames = FRAMES_BUILDER.build(character)
	_sprite.position.y = FRAMES_BUILDER.char_meta(character).sprite_y
	_anim_offs = FRAMES_BUILDER.anim_offs(character)
	_anim_events = FRAMES_BUILDER.anim_events(character)
	_anim_boxes = FRAMES_BUILDER.anim_boxes(character)
	_fit_body_shape()

func _fit_body_shape() -> void:
	# Body-vs-geometry shape from the char-level hurt default so it
	# matches the sprite (same as enemy.gd); refits the scene's
	# CollisionShape node.
	var meta: Dictionary = FRAMES_BUILDER.char_meta(character)
	if meta.has("hurt") and meta.hurt.has("default"):
		var v: Array = meta.hurt["default"]
		var r := Rect2(v[0], v[1], v[2] - v[0], v[3] - v[1])
		_col.position = r.position + r.size / 2
		(_col.shape as RectangleShape2D).extents = r.size / 2

func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	_update_velocity(delta)
	velocity = move_and_slide(velocity, Vector2.UP)
	_check_landed()
	_update_facing()
	_update_animation()

func get_state() -> String:
	return String(_sprite.animation)

func _tick_timers(delta: float) -> void:
	_dash_timer = max(0.0, _dash_timer - delta)
	_attack_timer = max(0.0, _attack_timer - delta)
	_jump_buffer = max(0.0, _jump_buffer - delta)

func _update_velocity(delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = JUMP_BUFFER
	if Input.is_action_just_pressed("dash") and _dash_timer <= 0:
		_dash_timer = DASH_TIME
		_play_sfx("dash")
	if Input.is_action_just_pressed("fire") and _attack_timer <= 0:
		_attack()
	if _dash_timer > 0:
		velocity = Vector2(facing * DASH_SPEED, 0)
		return
	velocity.x = dir * RUN_SPEED
	velocity.y += GRAVITY * delta
	if _jump_buffer > 0 and is_on_floor():
		velocity.y = -JUMP_SPEED
		_jump_buffer = 0
		_play_sfx("jump")

func _attack() -> void:
	var meta: Dictionary = FRAMES_BUILDER.char_meta(character)
	_attack_timer = meta.get("attack_time", ATTACK_TIME)
	_swing_hits.clear()

# Frame events (dispatched by _dispatch_frame_event).
func melee_contact() -> void:
	_play_sfx("attack")

# Each frame that carries a "hit" rect tests it against enemies'
# hurt rects - the rect data IS the active window (active frames
# only, per attack; each enemy takes at most one hit per swing).
func _apply_hit_box() -> void:
	var kinds: Dictionary = _anim_boxes.get(_sprite.animation, {})
	var hits: Dictionary = kinds.get("hit", {})
	if hits.empty():
		return
	var r: Rect2 = hits.get(_sprite.frame, hits.get("default", Rect2()))
	if r.size == Vector2.ZERO:
		return
	if facing < 0:
		r = Rect2(-r.end.x, r.position.y, r.size.x, r.size.y)
	var world := Rect2(r.position + position, r.size)
	for e in get_tree().get_nodes_in_group("enemies"):
		if not _swing_hits.has(e) and is_instance_valid(e) and e.has_method("hurt_rect") \
				and world.intersects(e.hurt_rect()):
			_swing_hits[e] = true
			e.take_damage(1)

func _check_landed() -> void:
	if not _was_on_floor and is_on_floor():
		_play_sfx("land")
	_was_on_floor = is_on_floor()

func _update_facing() -> void:
	var dir := Input.get_axis("move_left", "move_right")
	if dir != 0 and _dash_timer <= 0:
		facing = int(sign(dir))
	_sprite.flip_h = facing < 0
	_apply_frame_offset()

func _update_animation() -> void:
	if _attack_timer > 0:
		_set_anim("attack")
	elif _dash_timer > 0:
		_set_anim("dash")
	elif not is_on_floor():
		_set_anim("jump" if velocity.y < 0 else "fall")
	elif velocity.x != 0:
		_set_anim("run")
	else:
		_set_anim("idle")

func _set_anim(anim_name: String) -> void:
	if _sprite.animation != anim_name:
		_sprite.animation = anim_name
		_sprite.frame = 0
	_sprite.playing = true
	_on_frame_changed()

func _on_frame_changed() -> void:
	_apply_frame_offset()
	_dispatch_frame_event()
	_apply_hit_box()
	update()

# Debug overlay: with Visible Collision Shapes on, the engine draws
# the body shape - add the authored hit/hurt data rects so the actual
# combat geometry is visible (hit = active frames only).
func _draw() -> void:
	if not get_tree().debug_collisions_hint:
		return
	var kinds: Dictionary = _anim_boxes.get(_sprite.animation, {})
	_draw_box(kinds.get("hit", {}), Color(1, 0.3, 0.3, 0.5))
	_draw_box(kinds.get("hurt", {}), Color(0.3, 0.6, 1, 0.5))

func _draw_box(boxes: Dictionary, color: Color) -> void:
	if boxes.empty():
		return
	var r: Rect2 = boxes.get(_sprite.frame, boxes.get("default", Rect2()))
	if r.size == Vector2.ZERO:
		return
	if facing < 0:
		r = Rect2(-r.end.x, r.position.y, r.size.x, r.size.y)
	draw_rect(r, color, false)

func _apply_frame_offset() -> void:
	var anim_offs: Dictionary = _anim_offs.get(_sprite.animation, {})
	var off: Vector2 = anim_offs.get(_sprite.frame, Vector2.ZERO)
	_sprite.offset = Vector2(off.x * facing, off.y)

func _dispatch_frame_event() -> void:
	var events: Dictionary = _anim_events.get(_sprite.animation, {})
	var method: String = events.get(_sprite.frame, "")
	var key := "%s:%d" % [_sprite.animation, _sprite.frame]
	if method == "" or key == _last_event_key:
		return
	_last_event_key = key
	if has_method(method):
		call(method)

func _play_sfx(sfx_name: String) -> void:
	var p := AudioStreamPlayer2D.new()
	p.stream = SFX[sfx_name]
	p.connect("finished", p, "queue_free")
	add_child(p)
	p.play()
	emit_signal("sfx", sfx_name)

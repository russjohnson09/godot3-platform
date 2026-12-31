extends KinematicBody2D

# Platformer character: run/jump/dash/attack with AnimatedSprite anims + SFX.

signal sfx(name)
signal health_changed(hp, max_hp)
signal died

const FRAMES_BUILDER: Script = preload("res://scripts/player_frames.gd")
const SFX := {
	"jump": preload("res://audio/sfx/jump.wav"),
	"land": preload("res://audio/sfx/land.wav"),
	"dash": preload("res://audio/sfx/dash.wav"),
	"attack": preload("res://audio/sfx/gothicvania/attack.wav"),
	"hurt": preload("res://audio/sfx/voice/grunt_1.wav"),
	"death": preload("res://audio/sfx/voice/scream_1.wav"),
}

const GRAVITY := 1100.0
const JUMP_SPEED := 520.0
const ATTACK_TIME := 0.3
const JUMP_BUFFER := 0.12
const JUMP_CUT := 0.5
const COYOTE_TIME := 0.1
const SLIDE_AIR_TIME := 0.5
const FALL_MARGIN := 16.0
const SPRINT_WINDOW := 0.3
const SPRINT_MULT := 2.0
const HURT_TIME := 0.35
const HURT_KNOCK := 140.0
const INVULN_TIME := 1.0
const RESPAWN_INVULN := 1.5

export var character := "hero"  # FRAMES_BUILDER.DEFAULT
export var run_speed := 100.0
export var dash_speed := 170.0
export var dash_time := 0.18
export var dash_min_time := 0.06
export var max_hp := 10

var velocity := Vector2.ZERO
var facing := 1
var hp := 0

var _dash_timer := 0.0
var _attack_timer := 0.0
var _jump_buffer := 0.0
var _coyote := 0.0
var _was_on_floor := false
var _anim_offs := {}
var _anim_events := {}
var _anim_boxes := {}
var _swing_hits := {}
var _last_event_key := ""
var _sliding := false
var _slide_dir := 1
var _air_time := 0.0
var _air_carry := Vector2.ZERO
var _floor_vel := Vector2.ZERO
var _stand_rect := Rect2(-8, -44, 8, 0)
var _crouch_rect := Rect2()
var _respawn_point := Vector2.ZERO
var _sprint_dir := 0   # 0 = off; -1/+1 = sprinting that way
var _tap_dir := 0
var _tap_time := 0.0
var _hurt_timer := 0.0
var _invuln := 0.0

onready var _sprite: AnimatedSprite = $Sprite
onready var _col: CollisionShape2D = $CollisionShape

func _ready() -> void:
	add_to_group("player")
	_sprite.connect("frame_changed", self, "_on_frame_changed")
	_apply_character()
	_sprite.play("idle")
	_respawn_point = global_position
	hp = max_hp

func set_respawn(point: Vector2) -> void:
	_respawn_point = point

func _apply_character() -> void:
	_sprite.frames = FRAMES_BUILDER.build(character)
	_sprite.position.y = FRAMES_BUILDER.char_meta(character).sprite_y
	_anim_offs = FRAMES_BUILDER.anim_offs(character)
	_anim_events = FRAMES_BUILDER.anim_events(character)
	_anim_boxes = FRAMES_BUILDER.anim_boxes(character)
	_stand_rect = _anim_hurt("idle")
	if _stand_rect.size == Vector2.ZERO:
		_stand_rect = Rect2(-8, -44, 8, 0)
	_crouch_rect = _anim_hurt("crouch")
	if _crouch_rect.size == Vector2.ZERO:
		_crouch_rect = _stand_rect
	_set_body(_stand_rect)

func _anim_hurt(anim_name: String) -> Rect2:
	# Representative hurt rect for an anim: its "default", else frame
	# 0 (per-frame anims like idle still start standing).
	var m: Dictionary = _anim_boxes.get(anim_name, {}).get("hurt", {})
	return m.get("default", m.get(0, Rect2()))

func _set_body(r: Rect2) -> void:
	# Body-vs-geometry shape tracks the current stance rect (feet
	# origin - the rect only ever grows upward toward the head).
	_col.position = r.position + r.size / 2
	(_col.shape as RectangleShape2D).extents = r.size / 2

func _can_stand() -> bool:
	# Headroom test with the standing shape - the slide continues
	# until the tall body would fit (no depenetration ejects).
	var shape := RectangleShape2D.new()
	shape.extents = _stand_rect.size / 2
	var params := Physics2DShapeQueryParameters.new()
	params.set_shape(shape)
	params.transform = Transform2D(0.0,
		position + _stand_rect.position + _stand_rect.size / 2)
	params.collision_layer = 1  # world layer - enemies don't block standing
	params.exclude = [self]
	return get_world_2d().direct_space_state.intersect_shape(params).empty()

func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	_update_velocity(delta)
	# Platform momentum: carried motion is added to the move only while
	# airborne (the engine handles the carry while on the floor), so a
	# jump keeps following the platform instead of jumping "off" it.
	var carry: Vector2 = Vector2.ZERO if is_on_floor() else _air_carry
	velocity = move_and_slide(velocity + carry, Vector2.UP) - carry
	_coyote = COYOTE_TIME if is_on_floor() else max(0.0, _coyote - delta)
	if is_on_floor():
		_floor_vel = get_floor_velocity()
		_air_carry = Vector2.ZERO
	elif _air_carry == Vector2.ZERO:
		_air_carry = _floor_vel
	_check_landed()
	_check_enemy_contact()
	_update_facing()
	_update_animation()
	_update_invuln_flash()
	_check_fell()

func _check_fell() -> void:
	# Pit death: feet drop fully below the camera window -> respawn
	# at the last checkpoint touched (docs/design/spawning.md).
	# Only with an active 2D camera - its limits are what let the
	# player leave the window at all.
	var xf := get_viewport().get_canvas_transform()
	if xf == Transform2D() or velocity.y <= 0:
		return
	var view: Rect2 = xf.affine_inverse().xform(
		Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size))
	if global_position.y > view.end.y + FALL_MARGIN:
		_die()

func get_state() -> String:
	return String(_sprite.animation)

func _tick_timers(delta: float) -> void:
	_dash_timer = max(0.0, _dash_timer - delta)
	_attack_timer = max(0.0, _attack_timer - delta)
	_jump_buffer = max(0.0, _jump_buffer - delta)
	_tap_time = max(0.0, _tap_time - delta)
	_hurt_timer = max(0.0, _hurt_timer - delta)
	_invuln = max(0.0, _invuln - delta)

func _update_velocity(delta: float) -> void:
	if _hurt_timer > 0:
		# Hit stun: input is dead while the knockback plays out.
		if _sliding:
			_sliding = false
			_set_body(_stand_rect)
		velocity.y += GRAVITY * delta
		return
	var dir := Input.get_axis("move_left", "move_right")
	_track_sprint(dir)
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = JUMP_BUFFER
	if Input.is_action_just_pressed("dash") and _dash_timer <= 0 and not _sliding:
		_dash_timer = dash_time
		_slide_dir = -facing  # backdash: retreat while still facing forward
		_sliding = true
		_air_time = 0.0
		_play_sfx("dash")
	if Input.is_action_just_released("dash") and _dash_timer > dash_min_time:
		_dash_timer = dash_min_time  # release cuts the slide, tap still gets a hop
	if Input.is_action_just_pressed("fire") and _attack_timer <= 0 and not _sliding:
		_attack()
	if _sliding:
		_jump_buffer = 0
		_set_body(_crouch_rect)
		velocity = Vector2(_slide_dir * dash_speed, 0)
		_air_time = _air_time + delta if not is_on_floor() else 0.0
		# Dash end doesn't stand you up under a low ceiling - the
		# slide continues in the last input direction until the
		# standing body fits again. Half a second off the floor
		# breaks the crouch and gravity takes over. The headroom
		# check guards every stand-up, including the air timeout.
		if (_air_time >= SLIDE_AIR_TIME or _dash_timer <= 0) and _can_stand():
			_sliding = false
			_set_body(_stand_rect)
		return
	velocity.x = 0.0 if _attack_timer > 0 else \
		dir * (run_speed * SPRINT_MULT if _sprint_dir != 0 else run_speed)
	velocity.y += GRAVITY * delta
	if _jump_buffer > 0 and (is_on_floor() or _coyote > 0):
		velocity.y = -JUMP_SPEED
		_jump_buffer = 0
		_coyote = 0.0
		_play_sfx("jump")
	if Input.is_action_just_released("jump") and velocity.y < 0:
		velocity.y *= JUMP_CUT

# Sprint: a second tap in the same direction within SPRINT_WINDOW
# latches sprint on; it stays until the direction is released or
# reversed (MMX-style run button, retriggerable any time).
func _track_sprint(dir: float) -> void:
	for d in [-1, 1]:
		var a := "move_right" if d > 0 else "move_left"
		if Input.is_action_just_pressed(a):
			if _tap_dir == d and _tap_time > 0:
				_sprint_dir = d
			_tap_dir = d
			_tap_time = SPRINT_WINDOW
	if _sprint_dir != 0 and dir != _sprint_dir:
		_sprint_dir = 0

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

# Damage model (docs/design/combat.md): integer HP, hurt rect from
# the current anim frame. Enemy hurt rects double as contact
# boxes - overlap tests run here each physics frame (rect
# intersection, no Areas), gated by i-frames.
func take_damage(dmg: int, from: Node2D = null) -> void:
	if _invuln > 0.0 or hp <= 0:
		return
	hp = max(0, hp - dmg)
	emit_signal("health_changed", hp, max_hp)
	_invuln = INVULN_TIME
	if hp <= 0:
		_die()
		return
	_hurt_timer = HURT_TIME
	_attack_timer = 0.0
	_play_sfx("hurt")
	var kdir := -facing if from == null else \
		int(sign(global_position.x - from.global_position.x))
	if kdir == 0:
		kdir = -facing
	velocity = Vector2(kdir * HURT_KNOCK, -120.0)

# Death respawns at the last checkpoint with full HP - the
# game-over / lives flow comes later (docs/platformer/todo.md).
func _die() -> void:
	hp = 0
	emit_signal("health_changed", hp, max_hp)
	_play_sfx("death")
	emit_signal("died")
	global_position = _respawn_point
	velocity = Vector2.ZERO
	_air_carry = Vector2.ZERO
	_floor_vel = Vector2.ZERO
	_hurt_timer = 0.0
	_invuln = RESPAWN_INVULN
	hp = max_hp
	emit_signal("health_changed", hp, max_hp)

func hurt_rect() -> Rect2:
	var m: Dictionary = _anim_boxes.get(_sprite.animation, {}).get("hurt", {})
	var r: Rect2 = m.get(_sprite.frame, m.get("default", _stand_rect))
	if r.size == Vector2.ZERO:
		r = _stand_rect
	if facing < 0:
		r = Rect2(-r.end.x, r.position.y, r.size.x, r.size.y)
	return Rect2(r.position + position, r.size)

func _check_enemy_contact() -> void:
	if _invuln > 0.0 or hp <= 0:
		return
	var r := hurt_rect()
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not e.has_method("hurt_rect"):
			continue
		if e.has_method("is_dead") and e.is_dead():
			continue
		if r.intersects(e.hurt_rect()):
			var dmg = e.get("contact_damage")
			if dmg == null or dmg > 0:
				take_damage(dmg if dmg != null else 1, e)
			break

func _update_invuln_flash() -> void:
	if _invuln > 0.0:
		_sprite.modulate.a = 0.4 if int(_invuln * 10.0) % 2 == 0 else 1.0
	elif _sprite.modulate.a != 1.0:
		_sprite.modulate.a = 1.0

func _update_facing() -> void:
	var dir := Input.get_axis("move_left", "move_right")
	if dir != 0 and not _sliding:
		facing = int(sign(dir))
	_sprite.flip_h = facing < 0
	_apply_frame_offset()

func _update_animation() -> void:
	if _hurt_timer > 0 and _sprite.frames.has_animation("hurt"):
		_set_anim("hurt")
	elif _attack_timer > 0:
		_set_anim("attack")
	elif _sliding:
		_set_anim("crouch")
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
	p.bus = "sfx"
	p.stream = SFX[sfx_name]
	p.connect("finished", p, "queue_free")
	add_child(p)
	p.play()
	emit_signal("sfx", sfx_name)

extends KinematicBody2D

# Platformer character: run/jump/dash/attack with AnimatedSprite anims + SFX.
# Sheet layout + shot rect come from scripts/gen-player-assets.py — keep in sync.

signal sfx(name)

const SHEET: Texture = preload("res://assets/characters/player_sheet.png")
const SHOT_SCRIPT: Script = preload("res://scripts/player_shot.gd")
const CELL := Vector2(24, 24)
const ANIMS := {
	"idle": {"row": 0, "count": 2, "fps": 2.0, "loop": true},
	"run": {"row": 1, "count": 4, "fps": 10.0, "loop": true},
	"jump": {"row": 2, "count": 2, "fps": 1.0, "loop": false},
	"dash": {"row": 3, "count": 2, "fps": 10.0, "loop": true},
	"attack": {"row": 4, "count": 2, "fps": 8.0, "loop": false},
}
const SFX := {
	"jump": preload("res://audio/sfx/jump.wav"),
	"land": preload("res://audio/sfx/land.wav"),
	"dash": preload("res://audio/sfx/dash.wav"),
	"shoot": preload("res://audio/sfx/shoot.wav"),
}

const GRAVITY := 1100.0
const RUN_SPEED := 70.0
const JUMP_SPEED := 260.0
const DASH_SPEED := 170.0
const DASH_TIME := 0.18
const ATTACK_TIME := 0.25
const JUMP_BUFFER := 0.12

var velocity := Vector2.ZERO
var facing := 1

var _dash_timer := 0.0
var _attack_timer := 0.0
var _jump_buffer := 0.0
var _was_on_floor := false

onready var _sprite: AnimatedSprite = $Sprite

func _ready() -> void:
	SHEET.flags &= ~Texture.FLAG_FILTER
	_build_frames()

func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	_update_velocity(delta)
	velocity = move_and_slide(velocity, Vector2.UP)
	_check_landed()
	_update_facing()
	_update_animation()

func get_state() -> String:
	return String(_sprite.animation)

func _build_frames() -> void:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim in ANIMS:
		var a: Dictionary = ANIMS[anim]
		frames.add_animation(anim)
		frames.set_animation_speed(anim, a.fps)
		frames.set_animation_loop(anim, a.loop)
		for col in a.count:
			var atlas := AtlasTexture.new()
			atlas.atlas = SHEET
			atlas.region = Rect2(col * CELL.x, a.row * CELL.y, CELL.x, CELL.y)
			frames.add_frame(anim, atlas)
	_sprite.frames = frames
	_sprite.play("idle")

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
	_attack_timer = ATTACK_TIME
	_play_sfx("shoot")
	var shot: Node2D = SHOT_SCRIPT.new()
	shot.dir = facing
	shot.position = position + Vector2(16 * facing, -12)
	get_parent().add_child(shot)

func _check_landed() -> void:
	if not _was_on_floor and is_on_floor():
		_play_sfx("land")
	_was_on_floor = is_on_floor()

func _update_facing() -> void:
	var dir := Input.get_axis("move_left", "move_right")
	if dir != 0 and _dash_timer <= 0:
		facing = int(sign(dir))
	_sprite.flip_h = facing < 0

func _update_animation() -> void:
	if _attack_timer > 0:
		_set_anim("attack")
	elif _dash_timer > 0:
		_set_anim("dash")
	elif not is_on_floor():
		_set_anim("jump", true)
		_sprite.frame = 0 if velocity.y < 0 else 1
	elif velocity.x != 0:
		_set_anim("run")
	else:
		_set_anim("idle")

func _set_anim(anim_name: String, manual := false) -> void:
	if _sprite.animation != anim_name:
		_sprite.animation = anim_name
		_sprite.frame = 0
	_sprite.playing = not manual

func _play_sfx(sfx_name: String) -> void:
	var p := AudioStreamPlayer2D.new()
	p.stream = SFX[sfx_name]
	p.connect("finished", p, "queue_free")
	add_child(p)
	p.play()
	emit_signal("sfx", sfx_name)

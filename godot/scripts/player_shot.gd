extends KinematicBody2D

# Small projectile fired by Player. Flies straight, frees on impact.
# Sprites: drakzlin "Space soldier" shots (CC0) — see docs/assets/manifest.md.

const PLASMA: Texture = preload("res://assets/characters/trooper/plasma.png")
const HIT_FLASH: Texture = preload("res://assets/characters/trooper/hit_flash.png")
const HIT: AudioStreamSample = preload("res://audio/sfx/hit.wav")
const FRAME := 32
const SPEED := 190.0
const LIFE := 0.7

var dir := 1
var _life := LIFE

func _ready() -> void:
	add_to_group("shots")
	var sprite := _make_sprite(PLASMA, 2, 10.0, true)
	sprite.flip_h = dir < 0
	sprite.playing = true
	add_child(sprite)
	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 4.0
	col.shape = circle
	add_child(col)

func _physics_process(delta: float) -> void:
	_life -= delta
	var hit := move_and_collide(Vector2(dir * SPEED * delta, 0))
	if hit != null:
		_impact()
	elif _life <= 0:
		queue_free()

func _impact() -> void:
	var flash := _make_sprite(HIT_FLASH, 6, 20.0, false)
	get_parent().add_child(flash)
	flash.global_position = global_position
	flash.connect("animation_finished", flash, "queue_free")
	flash.playing = true
	var p := AudioStreamPlayer2D.new()
	p.stream = HIT
	p.connect("finished", p, "queue_free")
	get_parent().add_child(p)
	p.global_position = global_position
	p.play()
	queue_free()

func _make_sprite(tex: Texture, count: int, fps: float, loop: bool) -> AnimatedSprite:
	tex.flags &= ~Texture.FLAG_FILTER
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("play")
	frames.set_animation_speed("play", fps)
	frames.set_animation_loop("play", loop)
	for i in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * FRAME, 0, FRAME, FRAME)
		frames.add_frame("play", atlas)
	var s := AnimatedSprite.new()
	s.frames = frames
	s.animation = "play"
	return s

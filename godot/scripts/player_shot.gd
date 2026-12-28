extends KinematicBody2D

# Small projectile fired by Player. Flies straight, frees on impact.
# Sprites: ansimuz "GothicVania Swamp" fx (CC0) — see docs/assets/manifest.md.

const FIRE: Texture = preload("res://assets/fx/fire.png")
const ENEMY_DEATH: Texture = preload("res://assets/fx/enemy-death.png")
const HIT: AudioStreamSample = preload("res://audio/sfx/hit.wav")
const SPEED := 190.0
const LIFE := 0.7

var dir := 1
var _life := LIFE

func _ready() -> void:
	add_to_group("shots")
	var sprite := _make_sprite(FIRE, Vector2(25, 6), 2, 10.0, true)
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
	var burst := _make_sprite(ENEMY_DEATH, Vector2(39, 49), 4, 14.0, false)
	get_parent().add_child(burst)
	burst.global_position = global_position + Vector2(0, 24)
	burst.connect("animation_finished", burst, "queue_free")
	burst.playing = true
	var p := AudioStreamPlayer2D.new()
	p.stream = HIT
	p.connect("finished", p, "queue_free")
	get_parent().add_child(p)
	p.global_position = global_position
	p.play()
	queue_free()

func _make_sprite(tex: Texture, cell: Vector2, count: int, fps: float, loop: bool) -> AnimatedSprite:
	tex.flags &= ~Texture.FLAG_FILTER
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("play")
	frames.set_animation_speed("play", fps)
	frames.set_animation_loop("play", loop)
	for i in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * cell.x, 0, cell.x, cell.y)
		frames.add_frame("play", atlas)
	var s := AnimatedSprite.new()
	s.frames = frames
	s.animation = "play"
	return s

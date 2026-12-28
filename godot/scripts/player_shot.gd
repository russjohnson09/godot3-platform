extends KinematicBody2D

# Small projectile fired by Player. Flies straight, plays hit.wav on impact.

const SHEET: Texture = preload("res://assets/characters/player_sheet.png")
const ORB := Rect2(8, 128, 8, 8)  # 8x8 orb in cell (0,5) of the sheet
const HIT: AudioStreamSample = preload("res://audio/sfx/hit.wav")
const SPEED := 190.0
const LIFE := 0.7

var dir := 1
var _life := LIFE

func _ready() -> void:
	add_to_group("shots")
	var atlas := AtlasTexture.new()
	atlas.atlas = SHEET
	atlas.region = ORB
	var sprite := Sprite.new()
	sprite.texture = atlas
	add_child(sprite)
	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 3.0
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
	var p := AudioStreamPlayer2D.new()
	p.stream = HIT
	p.connect("finished", p, "queue_free")
	get_parent().add_child(p)
	p.global_position = global_position
	p.play()
	queue_free()

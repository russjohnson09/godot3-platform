extends Node2D

# Graphics stress: N scripted sprites bouncing. Up/Down = +/- 50.

const SPRITE_TEX: Texture = preload("res://assets/test_sprite.png")
const STEP := 50
const START := 200
const MAX_SPRITES := 2000
const SPEED := 120.0

var _velocities := []
var _bounds := Rect2(Vector2(8, 8), Vector2(224, 144))

func _ready() -> void:
	SPRITE_TEX.flags &= ~Texture.FLAG_FILTER
	randomize()
	_add_sprites(START)

func _process(delta: float) -> void:
	for i in get_child_count():
		var s := get_child(i) as Sprite
		s.position += _velocities[i] * delta
		if not _bounds.has_point(s.position):
			_bounce(s, i)

func on_key(scancode: int) -> void:
	match scancode:
		KEY_UP: _add_sprites(STEP)
		KEY_DOWN: _remove_sprites(STEP)

func get_status() -> String:
	return "GRAPHICS %d sprites (1/2/3 switch, up/down +/-%d)" % [get_child_count(), STEP]

func _add_sprites(n: int) -> void:
	for _i in n:
		if get_child_count() >= MAX_SPRITES:
			break
		var s := Sprite.new()
		s.texture = SPRITE_TEX
		s.position = Vector2(randf() * 224 + 8, randf() * 144 + 8)
		add_child(s)
		_velocities.append(Vector2(randf() - 0.5, randf() - 0.5) * SPEED)
	print("graphics_test: sprites=%d" % get_child_count())

func _remove_sprites(n: int) -> void:
	for _i in min(n, get_child_count()):
		get_child(get_child_count() - 1).queue_free()
		_velocities.remove(_velocities.size() - 1)
	print("graphics_test: sprites=%d" % get_child_count())

func _bounce(s: Sprite, i: int) -> void:
	var v: Vector2 = _velocities[i]
	if s.position.x < _bounds.position.x or s.position.x > _bounds.end.x:
		v.x = -v.x
	if s.position.y < _bounds.position.y or s.position.y > _bounds.end.y:
		v.y = -v.y
	_velocities[i] = v
	s.position.x = clamp(s.position.x, _bounds.position.x, _bounds.end.x)
	s.position.y = clamp(s.position.y, _bounds.position.y, _bounds.end.y)

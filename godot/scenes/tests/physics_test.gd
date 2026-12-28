extends Node2D

# Physics stress: N RigidBody2D balls in a walled box. Up/Down = +/- 10.

const BALL_TEX: Texture = preload("res://assets/test_sprite.png")
const STEP := 10
const START := 100
const MAX_BALLS := 500

var _ball_count := 0

func _ready() -> void:
	randomize()
	_build_walls()
	_add_balls(START)

func on_key(scancode: int) -> void:
	match scancode:
		KEY_UP: _add_balls(STEP)
		KEY_DOWN: _remove_balls(STEP)

func get_status() -> String:
	return "PHYSICS %d bodies (up/down +/-%d)" % [_ball_count, STEP]

func _build_walls() -> void:
	var body := StaticBody2D.new()
	for seg in [
		[Vector2(120, -5), Vector2(120, 5)],
		[Vector2(120, 165), Vector2(120, 5)],
		[Vector2(-5, 80), Vector2(5, 80)],
		[Vector2(245, 80), Vector2(5, 80)],
	]:
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.extents = seg[1]
		shape.shape = rect
		shape.position = seg[0]
		body.add_child(shape)
	add_child(body)

func _add_balls(n: int) -> void:
	for _i in n:
		if _ball_count >= MAX_BALLS:
			return
		add_child(_make_ball())
		_ball_count += 1

func _make_ball() -> RigidBody2D:
	var b := RigidBody2D.new()
	b.position = Vector2(30 + randf() * 180, 30 + randf() * 100)
	b.linear_velocity = Vector2(randf() - 0.5, randf() - 0.5) * 100
	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 3.0
	col.shape = circle
	var s := Sprite.new()
	s.texture = BALL_TEX
	s.scale = Vector2(0.4, 0.4)
	b.add_child(col)
	b.add_child(s)
	return b

func _remove_balls(n: int) -> void:
	for _i in min(n, _ball_count):
		get_child(get_child_count() - 1).queue_free()
		_ball_count -= 1

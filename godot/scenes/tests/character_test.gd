extends Node2D

# Character animation + SFX example: Player on a floor with platforms.
# Controls: arrows or A/D move, Z/Space jump, X fire, C/Shift dash.

const PLAYER: PackedScene = preload("res://scenes/player.tscn")

var _player: KinematicBody2D = null

func _ready() -> void:
	_build_level()
	_player = PLAYER.instance()
	_player.position = Vector2(40, 100)
	add_child(_player)

func get_status() -> String:
	var state: String = _player.get_state() if _player != null else ""
	return "CHARACTER %s | arrows move, Z jump, X fire, C dash" % state

func _build_level() -> void:
	_box(Rect2(0, 152, 240, 8), Color(0.25, 0.27, 0.35))   # floor
	_box(Rect2(140, 112, 48, 8), Color(0.3, 0.32, 0.42))   # mid platform
	_box(Rect2(8, 96, 16, 56), Color(0.3, 0.32, 0.42))     # left pillar
	_box(Rect2(216, 96, 16, 56), Color(0.3, 0.32, 0.42))   # right pillar

func _box(rect: Rect2, color: Color) -> void:
	var body := StaticBody2D.new()
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.extents = rect.size / 2
	col.shape = shape
	col.position = rect.position + rect.size / 2
	body.add_child(col)
	add_child(body)
	var vis := Polygon2D.new()
	vis.polygon = PoolVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])
	vis.color = color
	add_child(vis)

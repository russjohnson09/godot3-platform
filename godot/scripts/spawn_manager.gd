extends Node2D

# MMX-style spawn gating (docs/design/spawning.md): the spawn point
# is the unit of respawn - entering the camera window instances a
# fresh enemy, leaving it frees the instance, and a dead spawn only
# resets once its point has left and returned. SpawnMarker children
# come from tools/ldtk_to_level.gd; enemies instance under the
# level root (our parent).

const ENEMY_SCENE: PackedScene = preload("res://scenes/enemy.tscn")

# World space beyond the visible edge that still counts as in-frame.
export var margin := 48.0

var _spawns := []  # [{marker, instance, dead}]

func _ready() -> void:
	for child in get_children():
		_spawns.append({"marker": child, "instance": null, "dead": false})

func _process(_delta: float) -> void:
	_sync(_window())

func _window() -> Rect2:
	var vp := get_viewport()
	var xf := vp.get_canvas_transform().affine_inverse()
	var view: Rect2 = xf.xform(Rect2(Vector2.ZERO, vp.get_visible_rect().size))
	return view.grow(margin)

# Run one gating pass against an explicit rect (tests inject this).
func _sync(view: Rect2) -> void:
	for s in _spawns:
		var inside: bool = view.has_point(s["marker"].global_position)
		if inside and s["instance"] == null and not s["dead"]:
			s["instance"] = _spawn(s)
		elif not inside:
			if s["instance"] != null:
				s["instance"].queue_free()
				s["instance"] = null
			if s["marker"].respawn:
				s["dead"] = false

func _spawn(s: Dictionary) -> KinematicBody2D:
	var e: KinematicBody2D = ENEMY_SCENE.instance()
	get_parent().add_child(e)
	var m: Position2D = s["marker"]
	e.global_position = m.global_position
	e.character = m.character
	e.hp = m.hp
	e.patrol_min = m.patrol_min
	e.patrol_max = m.patrol_max
	e.facing = m.facing
	if m.speed > 0.0:
		e.speed = m.speed
	e.connect("died", self, "_on_enemy_died", [s])
	return e

func _on_enemy_died(_enemy: Node, s: Dictionary) -> void:
	s["dead"] = true
	s["instance"] = null  # the enemy frees itself after its death fade

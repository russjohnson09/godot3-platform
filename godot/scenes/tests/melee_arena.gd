extends "res://scenes/tests/character_test.gd"

# Melee arena: hero (playable default) vs patrolling enemies on a
# flat floor. X attack - attack "hit" rects intersect enemy "hurt"
# rects to deal damage. Kills counted on the HUD.

const ENEMY_SCRIPT: Script = preload("res://scripts/enemy.gd")

# Killable roster only - every hurt box here overlaps the hero
# swing band (y -50..-20). The spider's box tops out at y=-18, so
# a standing swing passes over it; it's excluded on purpose.
const ENEMIES := [
	{"c": "skeleton", "x": 150, "min": 130, "max": 200, "hp": 2},
	{"c": "skeleton-clothed", "x": 210, "min": 190, "max": 235, "hp": 2},
	{"c": "ghost", "x": 110, "min": 70, "max": 160, "hp": 1},
	{"c": "hell-gato", "x": 190, "min": 165, "max": 225, "hp": 3},
	{"c": "thing", "x": 90, "min": 60, "max": 110, "hp": 1},
]

var _kills := 0

func _ready() -> void:
	._ready()
	_player.character = "hero"
	_player._apply_character()
	_spawn_enemies()

func _build_level() -> void:
	_box(Rect2(0, 152, 240, 8), Color(0.25, 0.27, 0.35))   # floor
	_box(Rect2(8, 96, 16, 56), Color(0.3, 0.32, 0.42))     # left pillar
	_box(Rect2(216, 96, 16, 56), Color(0.3, 0.32, 0.42))   # right pillar

func _spawn_enemies() -> void:
	for cfg in ENEMIES:
		var e: KinematicBody2D = ENEMY_SCRIPT.new()
		e.character = cfg.c
		e.hp = cfg.hp
		e.patrol_min = cfg.min
		e.patrol_max = cfg.max
		e.facing = -1
		e.position = Vector2(cfg.x, 120)  # before add_child - see test_melee
		e.connect("died", self, "_on_enemy_died")
		add_child(e)

func _on_enemy_died(_e) -> void:
	_kills += 1

func get_status() -> String:
	var state: String = _player.get_state() if _player != null else ""
	return "MELEE %s | kills %d/%d | arrows move, Z jump, X attack" % [state, _kills, ENEMIES.size()]

extends Node2D

# Melee arena: a hero Player and one Enemy placed directly in the
# .tscn - behavior lives on their own scenes (player.tscn,
# enemy.tscn). This script only feeds the test-lab HUD line and
# counts kills.

var _kills := 0

func _ready() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.connect("died", self, "_on_enemy_died")

func _on_enemy_died(_e) -> void:
	_kills += 1

func get_status() -> String:
	return "MELEE | kills %d | arrows move, Z jump, X attack" % _kills

extends Node2D

# POC level: the arena mechanics dressed in real assets - cemetery
# parallax, tiled ground, prop sprites, six varied enemies, moving
# platforms, and a mixed BitmapFont/DynamicFont HUD. The look/feel
# checkpoint before real level building.

var _kills := 0

onready var _kills_label: Label = $HUD/KillsLabel
onready var _score_label: Label = $HUD/ScoreLabel

func _ready() -> void:
	# .fnt bitmap fonts have no import loader - they only resolve via
	# load() at runtime, so they can't be ext_resources in the .tscn.
	_score_label.add_font_override("font",
		load("res://assets/fonts/score-red.fnt"))
	for e in get_tree().get_nodes_in_group("enemies"):
		e.connect("died", self, "_on_enemy_died")

func _on_enemy_died(_e) -> void:
	_kills += 1
	_kills_label.text = "KILLS %d" % _kills

func get_status() -> String:
	return "POC LEVEL | kills %d | arrows move, Z jump, X attack" % _kills

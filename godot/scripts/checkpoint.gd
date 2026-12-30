extends Node2D

# Checkpoint lamp: lights on player touch and becomes the respawn
# point for pit deaths (docs/design/spawning.md).

var _lit := false

onready var _lamp: AnimatedSprite = $Lamp

func _ready() -> void:
	$Touch.connect("body_entered", self, "_on_body_entered")
	_lamp.connect("animation_finished", self, "_on_lamp_finished")

func _on_body_entered(body: Node) -> void:
	if body.has_method("set_respawn"):
		body.set_respawn(global_position)
	if not _lit:
		_lit = true
		_lamp.play("lighting")

func _on_lamp_finished() -> void:
	if _lamp.animation == "lighting":
		_lamp.play("burning")

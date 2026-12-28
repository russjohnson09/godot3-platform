extends Node2D

# Credits roll: scrolls res://CREDITS.txt upward in a loop.
# Keys: q quit.

const SCROLL_SPEED := 14.0  # px/s

var _offset := 0.0

onready var _label: Label = $HUD/Text

func _ready() -> void:
	var f := File.new()
	if f.open("res://CREDITS.txt", File.READ) == OK:
		_label.text = f.get_as_text()
		f.close()
	_label.rect_position = Vector2(8, 160)

func _process(delta: float) -> void:
	var text_height := int(_label.get_combined_minimum_size().y)
	_offset += SCROLL_SPEED * delta
	if _offset > 160 + text_height:
		_offset = 0.0
	_label.rect_position = Vector2(8, floor(160 - _offset))

func get_status() -> String:
	return "CREDITS | q quit"

func _unhandled_key_input(event: InputEventKey) -> void:
	if event.pressed and event.is_action_pressed("quit"):
		get_tree().quit()

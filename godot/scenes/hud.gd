extends CanvasLayer

# HUD layer: segmented health bar, integer steps only
# (docs/design/combat.md). level.gd wires the player's
# health_changed signal to set_hp.

const SEG_SIZE := Vector2(6, 10)
const ON_COLOR := Color(0.85, 0.2, 0.25)
const OFF_COLOR := Color(0.15, 0.15, 0.2)

onready var _bar: HBoxContainer = $Bar

func set_hp(hp: int, max_hp: int) -> void:
	while _bar.get_child_count() > max_hp:
		var c := _bar.get_child(_bar.get_child_count() - 1)
		_bar.remove_child(c)
		c.free()
	while _bar.get_child_count() < max_hp:
		var seg := ColorRect.new()
		seg.rect_min_size = SEG_SIZE
		seg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_child(seg)
	for i in _bar.get_child_count():
		_bar.get_child(i).color = ON_COLOR if i < hp else OFF_COLOR

extends Camera2D

# Level follow-camera: tracks the target node. Smoothing and limits
# are Camera2D settings tuned per scene instance - nothing here is
# player-specific, so levels own the view.

export var target_path: NodePath

onready var _target: Node2D = get_node_or_null(target_path)

func _process(_delta: float) -> void:
	if _target != null:
		global_position = _target.global_position

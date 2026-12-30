extends Node2D

# Door between scenes: press move_up inside it to travel to `to`
# ("scene" = spawn at PlayerStart, "scene/door_id" = at that door).
# A door whose own `id` matches Session.arrive_door becomes the
# player's spawn point on load (docs/design/levels.md).

export var id := ""
export var to := ""

var _inside := false

func _ready() -> void:
	$Area.connect("body_entered", self, "_on_body_entered")
	$Area.connect("body_exited", self, "_on_body_exited")
	var parts := to.split("/", false)
	$Label.text = parts[0].to_upper().replace("_", " ") if parts.size() > 0 else ""
	$Label.visible = to != ""
	# Lamp is the cleared-level indicator: burning = cleared, off = not.
	if parts.size() > 0 and Session.is_cleared(parts[0]):
		$Lamp.play("burning")
	if id != "" and id == Session.arrive_door:
		var p := get_parent().get_node_or_null("Player")
		if p:
			p.global_position = global_position
			p.set_respawn(global_position)

func _on_body_entered(_body: Node) -> void:
	_inside = true

func _on_body_exited(_body: Node) -> void:
	_inside = false

func _process(_delta: float) -> void:
	if _inside and to != "" and Input.is_action_just_pressed("move_up"):
		var parts := to.split("/", false)
		if parts[0] == "overworld":
			Session.mark_cleared(Session.current_level) # exiting a stage
		Session.arrive_door = parts[1] if parts.size() > 1 else ""
		get_tree().change_scene("res://scenes/%s.tscn" % parts[0])

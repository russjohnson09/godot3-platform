extends Node2D

# Door between scenes: press move_up inside it to travel to `to`
# ("scene" = spawn at PlayerStart, "scene/door_id" = at that door).
# A door whose own `id` matches Session.arrive_door becomes the
# player's spawn point on load (docs/design/levels.md).

export var id := ""
export var to := ""
export var requires := "" # comma-separated level ids that must be cleared

var _inside := false
var _target := "" # first segment of `to` - the scene/level id
var _cleared := false
var _locked := false

func _ready() -> void:
	$Area.connect("body_entered", self, "_on_body_entered")
	$Area.connect("body_exited", self, "_on_body_exited")
	var parts := to.split("/", false)
	_target = parts[0] if parts.size() > 0 else ""
	$Label.text = _target.to_upper().replace("_", " ")
	$Label.visible = to != ""
	_refresh_state()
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
	_refresh_state()
	if _inside and to != "" and not _locked and Input.is_action_just_pressed("move_up"):
		var parts := to.split("/", false)
		if parts[0] == "overworld":
			Session.mark_cleared(Session.current_level) # exiting a stage
		Session.arrive_door = parts[1] if parts.size() > 1 else ""
		get_tree().change_scene("res://scenes/%s.tscn" % parts[0])

func _refresh_state() -> void:
	# Re-check every frame: lamp = target cleared, dim label = locked.
	# Debug clear toggles update visuals without a scene reload.
	var c := Session.is_cleared(_target)
	var l := false
	for r in requires.split(",", false):
		if r.strip_edges() != "" and not Session.is_cleared(r.strip_edges()):
			l = true
	if c == _cleared and l == _locked:
		return
	_cleared = c
	_locked = l
	var anim := "burning" if _cleared else "off"
	if $Lamp.animation != anim:
		$Lamp.play(anim)
	$Label.add_color_override(
		"font_color", Color(0.45, 0.45, 0.5) if _locked else Color(1, 1, 1)
	)

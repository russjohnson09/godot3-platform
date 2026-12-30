extends Node2D

# Overworld gate: the big stone door between overworlds. One gem
# socket per required level - dim while uncleared, lit when that
# level is cleared. Locked (closed gate, no travel) until every
# required level's gem is lit. See docs/design/levels.md.

export var id := ""
export var to := ""
export var requires := "" # comma-separated level ids

const GEMS := [
	preload("res://assets/environment/gate/gem_green.png"),
	preload("res://assets/environment/gate/gem_blue.png"),
	preload("res://assets/environment/gate/gem_red.png"),
]
const GEM_GAP := 22.0
const CLOSED_REGION := Rect2(160, 0, 160, 160)
const OPEN_REGION := Rect2(0, 0, 160, 160) # open doorway frame

var _inside := false
var _target := ""
var _reqs := []
var _locked := true
var _gem_states := []

func _ready() -> void:
	$Area.connect("body_entered", self, "_on_body_entered")
	$Area.connect("body_exited", self, "_on_body_exited")
	var parts := to.split("/", false)
	_target = parts[0] if parts.size() > 0 else ""
	for r in requires.split(",", false):
		var s: String = r.strip_edges()
		if s != "":
			_reqs.append(s)
	$Label.text = _target.to_upper().replace("_", " ")
	$Label.visible = to != ""
	_build_gems()
	_refresh()
	if id != "" and id == Session.arrive_door:
		var p := get_parent().get_node_or_null("Player")
		if p:
			p.global_position = global_position
			p.set_respawn(global_position)

func _build_gems() -> void:
	_gem_states.resize(_reqs.size())
	var total := GEM_GAP * (_reqs.size() - 1)
	for i in _reqs.size():
		var g := Sprite.new()
		g.texture = GEMS[i % GEMS.size()]
		g.scale = Vector2(0.55, 0.55)
		g.position = Vector2(i * GEM_GAP - total / 2.0, 0)
		$Gems.add_child(g)
		_gem_states[i] = g

func _on_body_entered(_body: Node) -> void:
	_inside = true

func _on_body_exited(_body: Node) -> void:
	_inside = false

func _process(_delta: float) -> void:
	_refresh()
	if _inside and to != "" and not _locked and Input.is_action_just_pressed("move_up"):
		var parts := to.split("/", false)
		Session.arrive_door = parts[1] if parts.size() > 1 else ""
		get_tree().change_scene("res://scenes/%s.tscn" % parts[0])

func _refresh() -> void:
	var all := true
	for i in _reqs.size():
		var lit: bool = Session.is_cleared(_reqs[i])
		all = all and lit
		var g: Sprite = _gem_states[i]
		g.modulate = Color(1, 1, 1) if lit else Color(0.22, 0.22, 0.28)
	var l := _reqs.size() > 0 and not all
	if l != _locked:
		_locked = l
		$Gate.texture.region = CLOSED_REGION if _locked else OPEN_REGION

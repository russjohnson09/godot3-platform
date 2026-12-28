extends Node2D

# Intro level: the game's opening stage. Swamp arena with platforms,
# the player, background music, and the pause menu (start).
# Controls: arrows or A/D move, Z/Space jump, X fire, C/Shift dash.

const PLAYER: PackedScene = preload("res://scenes/player.tscn")
const PAUSE_MENU: PackedScene = preload("res://scenes/pause_menu.tscn")
const TOUCH_CONTROLS := preload("res://scenes/touch_controls.tscn")
const TOUCH_CONTROLS_GD := preload("res://scenes/touch_controls.gd")
# ansimuz "GothicVania Swamp" layers (CC0) - see docs/assets/manifest.md.
const BG_LAYERS := [
	{"tex": "res://assets/environment/swamp/background.png", "scale": 0.0},
	{"tex": "res://assets/environment/swamp/mid-layer-01.png", "scale": 0.4},
	{"tex": "res://assets/environment/swamp/mid-layer-02.png", "scale": 0.65},
]

var _player: KinematicBody2D = null
var _parallax: ParallaxBackground = null
var _pause: CanvasLayer = null

func _ready() -> void:
	_build_background()
	_build_level()
	_player = PLAYER.instance()
	_player.position = Vector2(40, 100)
	add_child(_player)
	_pause = PAUSE_MENU.instance()
	add_child(_pause)
	_add_touch_controls()
	# current_scene is not set during _ready - resize deferred.
	call_deferred("_fit_window")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("start"):
		_pause.open()
		get_tree().set_input_as_handled()

func _fit_window() -> void:
	if get_tree().current_scene == self:
		TOUCH_CONTROLS_GD.fit_desktop_window()

func _add_touch_controls() -> void:
	if not TOUCH_CONTROLS_GD.wants_touch_ui():
		return
	var tc := TOUCH_CONTROLS.instance()
	tc.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	tc.connect("game_area_changed", self, "_on_game_area_changed")
	add_child(tc)

# Shift the whole world into the centered 240x160 game area so the pad
# margins stay clear. The parallax CanvasLayer ignores the Node2D
# transform, so it needs its own offset.
func _on_game_area_changed(area: Rect2) -> void:
	position = area.position
	if _parallax != null:
		_parallax.offset = area.position

func _process(_delta: float) -> void:
	if _parallax != null and _player != null:
		_parallax.scroll_offset = Vector2(floor(_player.position.x * 0.6), 0)

func get_status() -> String:
	var state: String = _player.get_state() if _player != null else ""
	return "CHARACTER %s | arrows move, Z jump, X fire, C dash" % state

func _build_background() -> void:
	_parallax = ParallaxBackground.new()
	add_child(_parallax)
	for cfg in BG_LAYERS:
		var layer := ParallaxLayer.new()
		var tex: Texture = load(cfg.tex)
		tex.flags = 0
		layer.motion_scale = Vector2(cfg.scale, 1)
		layer.motion_mirroring = Vector2(tex.get_width(), 0)
		var sprite := Sprite.new()
		sprite.texture = tex
		sprite.centered = false
		sprite.position = Vector2(0, 164 - tex.get_height())
		layer.add_child(sprite)
		_parallax.add_child(layer)

func _build_level() -> void:
	_box(Rect2(0, 152, 240, 8), Color(0.25, 0.27, 0.35))   # floor
	_box(Rect2(140, 112, 48, 8), Color(0.3, 0.32, 0.42))   # mid platform
	_box(Rect2(8, 96, 16, 56), Color(0.3, 0.32, 0.42))     # left pillar
	_box(Rect2(216, 96, 16, 56), Color(0.3, 0.32, 0.42))   # right pillar

func _box(rect: Rect2, color: Color) -> void:
	var body := StaticBody2D.new()
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.extents = rect.size / 2
	col.shape = shape
	col.position = rect.position + rect.size / 2
	body.add_child(col)
	add_child(body)
	var vis := Polygon2D.new()
	vis.polygon = PoolVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])
	vis.color = color
	add_child(vis)

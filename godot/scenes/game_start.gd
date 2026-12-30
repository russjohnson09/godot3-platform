extends Node2D

# Game title screen - first option in the Pi startup menu.
# D-pad up/down select, start/enter activate, q or select back to boot menu.

const TOUCH_CONTROLS := preload("res://scenes/touch_controls.tscn")
const TOUCH_CONTROLS_GD := preload("res://scenes/touch_controls.gd")
const ITEM_FONT := preload("res://assets/fonts/dogica_pixel_8.tres")
const ITEM_FONT_BOLD := preload("res://assets/fonts/dogica_pixel_bold_8.tres")
const BACK_SCENE := "res://scenes/raspberry_pi_startup.tscn"
const OPTIONS := [
	{"label": "intro", "bold": true, "scene": "res://scenes/intro.tscn"},
	{"label": "overworld", "scene": "res://scenes/overworld.tscn"},
	{"label": "character test",
		"scene": "res://scenes/tests/character_test.tscn"},
]

const SCROLL_SPEED := 24.0  # px/s at the fastest (foreground) layer

# ansimuz "GothicVania Cemetery" layers (CC-BY-3.0) - docs/assets/manifest.md.
# Set here, not in the .tscn - the editor strips these props on save.
const PARALLAX := {
	"Bg": {"scale": Vector2(0, 0), "mirror": Vector2(384, 0)},
	"Far": {"scale": Vector2(0.3, 1), "mirror": Vector2(192, 0)},
	"Mid": {"scale": Vector2(0.6, 1), "mirror": Vector2(384, 0)},
	"Fg": {"mirror": Vector2(992, 0)},
}

onready var _hud: CanvasLayer = $HUD
onready var _menu: VBoxContainer = $HUD/Options
onready var _parallax: ParallaxBackground = $Parallax
var _selected := 0
var _scroll := 0.0

func _ready() -> void:
	for layer in _parallax.get_children():
		var sprite: Sprite = layer.get_node("Sprite")
		sprite.texture.flags = 0  # crisp pixels; no filtering/mipmaps
		sprite.position.y = 160 - sprite.texture.get_height()
		var cfg: Dictionary = PARALLAX.get(layer.name, {})
		if cfg.has("scale"):
			layer.motion_scale = cfg.scale
		if cfg.has("mirror"):
			layer.motion_mirroring = cfg.mirror
	for option in OPTIONS:
		var label := Label.new()
		label.align = Label.ALIGN_CENTER
		label.add_font_override("font", ITEM_FONT_BOLD if option.get("bold", false) else ITEM_FONT)
		_menu.add_child(label)
	_refresh()
	_add_touch_controls()
	# current_scene is not set during _ready - resize deferred.
	call_deferred("_fit_window")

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

func _on_game_area_changed(area: Rect2) -> void:
	_hud.offset = area.position

func _process(delta: float) -> void:
	_scroll = floor(_scroll + SCROLL_SPEED * delta)
	_parallax.scroll_offset = Vector2(_scroll, 0)

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	if event.is_action_pressed("quit") or event.is_action_pressed("select"):
		get_tree().change_scene(BACK_SCENE)
	elif event.is_action_pressed("move_down"):
		_move(1)
	elif event.is_action_pressed("move_up"):
		_move(-1)
	elif event.is_action_pressed("start"):
		_activate(_selected)

func _move(dir: int) -> void:
	_selected = posmod(_selected + dir, OPTIONS.size())
	_refresh()

func _refresh() -> void:
	for i in _menu.get_child_count():
		var label: Label = _menu.get_child(i)
		label.text = ("> " if i == _selected else "") + OPTIONS[i]["label"]

func _activate(index: int) -> void:
	var option: Dictionary = OPTIONS[index]
	if option.has("scene"):
		get_tree().change_scene(option["scene"])

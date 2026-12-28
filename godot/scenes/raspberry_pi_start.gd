extends Node2D

# Game start screen (placeholder). Launched from the Pi startup menu.
# Keys: up/down select, enter activate (stub), q back to boot menu.

const ITEM_FONT := preload("res://assets/fonts/dogica_pixel_8.tres")
const ITEM_FONT_BOLD := preload("res://assets/fonts/dogica_pixel_bold_8.tres")
const BACK_SCENE := "res://scenes/raspberry_pi_startup.tscn"
const OPTIONS := [
	{"label": "Start", "bold": true},
	{"label": "Load"},
	{"label": "Options"},
]

const SCROLL_SPEED := 24.0  # px/s at the fastest (foreground) layer

# Set here, not in the .tscn - the editor strips these props on save.
const PARALLAX := {
	"Bg": {"scale": Vector2(0, 0), "mirror": Vector2(272, 0)},
	"Far": {"scale": Vector2(0.3, 1), "mirror": Vector2(213, 0)},
	"Mid": {"scale": Vector2(0.6, 1), "mirror": Vector2(272, 0)},
	"Fg": {"mirror": Vector2(272, 0)},
}

onready var _menu: VBoxContainer = $HUD/Options
onready var _parallax: ParallaxBackground = $Parallax
var _selected := 0
var _scroll := 0.0

func _ready() -> void:
	for layer in _parallax.get_children():
		var sprite: Sprite = layer.get_node("Sprite")
		sprite.texture.flags = 0  # crisp pixels; no filtering/mipmaps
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

func _process(delta: float) -> void:
	_scroll = floor(_scroll + SCROLL_SPEED * delta)
	_parallax.scroll_offset = Vector2(_scroll, 0)

func _unhandled_key_input(event: InputEventKey) -> void:
	if not event.pressed:
		return
	if event.is_action_pressed("quit"):
		get_tree().change_scene(BACK_SCENE)
	elif event.scancode == KEY_DOWN:
		_move(1)
	elif event.scancode == KEY_UP:
		_move(-1)
	elif event.scancode == KEY_ENTER or event.scancode == KEY_KP_ENTER:
		pass  # placeholder: options not wired yet

func _move(dir: int) -> void:
	_selected = posmod(_selected + dir, OPTIONS.size())
	_refresh()

func _refresh() -> void:
	for i in _menu.get_child_count():
		var label: Label = _menu.get_child(i)
		label.text = ("> " if i == _selected else "") + OPTIONS[i]["label"]

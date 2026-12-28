extends Node2D

# Isolated repro of the pong win banner: same Label setup as
# pong_ext/pong_phys so the mangled-glyph issue can be verified
# without playing a round. q or select quit.

const TOUCH_CONTROLS := preload("res://scenes/touch_controls.tscn")
const TOUCH_CONTROLS_GD := preload("res://scenes/touch_controls.gd")

# Same rects/fonts as the pong scenes: first two mirror the $Banner
# node exactly, the third is the score font as a known-good reference.
const LINES := [
	{"text": "BLUE WINS", "font": "res://assets/fonts/metallic.fnt", "y": 40},
	{"text": "RED WINS", "font": "res://assets/fonts/metallic.fnt", "y": 70},
	{"text": "RED 7", "font": "res://assets/fonts/score-red.fnt", "y": 100},
]

var _shot_path := ""
var _shot_frames := 30

func _ready() -> void:
	for cfg in LINES:
		var l := Label.new()
		l.rect_position = Vector2(40, cfg["y"])
		l.rect_size = Vector2(160, 30)
		l.align = Label.ALIGN_CENTER
		l.add_font_override("font", load(cfg["font"]))
		l.text = cfg["text"]
		add_child(l)
	_add_touch_controls()
	# current_scene is not set during _ready - resize deferred.
	call_deferred("_fit_window")
	var i: int = OS.get_cmdline_args().find("--screenshot")
	if i >= 0 and i + 1 < OS.get_cmdline_args().size():
		_shot_path = OS.get_cmdline_args()[i + 1]
		if i + 2 < OS.get_cmdline_args().size():
			_shot_frames = int(OS.get_cmdline_args()[i + 2])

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
	position = area.position

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	if event.is_action_pressed("quit") or event.is_action_pressed("select"):
		get_tree().quit()

# Dev aid: `--screenshot <path> [frames]` captures the window after it has
# settled and quits.
func _process(_delta: float) -> void:
	if _shot_path == "":
		return
	_shot_frames -= 1
	if _shot_frames > 0:
		return
	var img: Image = get_tree().root.get_texture().get_data()
	img.flip_y()
	img.save_png(_shot_path)
	get_tree().quit()

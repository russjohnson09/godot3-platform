extends CanvasLayer

# Pause menu overlay: pauses the whole tree except itself
# (pause_mode = PROCESS in the .tscn). start/select navigate;
# scene hides itself until open(). Run standalone to preview.

const TITLE_SCENE := "res://scenes/game_start.tscn"
const NAMES := ["resume", "title screen", "quit"]

var title_scene := TITLE_SCENE # where "title screen" leads
var controls_text := "" # per-game instructions; shown while paused
var _selected := 0
var _shot_path := ""
var _frames := 0

onready var _options := [
	$Center/Panel/VBox/Options/Resume,
	$Center/Panel/VBox/Options/TitleScreen,
	$Center/Panel/VBox/Options/Quit,
]

func _ready() -> void:
	# Standalone run previews the real open() path (paused tree
	# included); instanced in-game it stays hidden until opened.
	if get_tree().current_scene != self:
		return
	open()
	var i: int = OS.get_cmdline_args().find("--screenshot")
	if i >= 0 and i + 1 < OS.get_cmdline_args().size():
		_shot_path = OS.get_cmdline_args()[i + 1]

func _process(_delta: float) -> void:
	if _shot_path == "":
		return
	_frames += 1
	if _frames < 30:
		return
	var img: Image = get_tree().root.get_texture().get_data()
	img.flip_y()
	img.save_png(_shot_path)
	get_tree().quit()

func open() -> void:
	_selected = 0
	_refresh()
	show()
	get_tree().paused = true

func close() -> void:
	get_tree().paused = false
	hide()

func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed():
		return
	get_tree().set_input_as_handled()
	if event.is_action_pressed("move_down"):
		_move(1)
	elif event.is_action_pressed("move_up"):
		_move(-1)
	elif event.is_action_pressed("select"):
		close()
	elif event.is_action_pressed("start"):
		_activate(_selected)

func _move(dir: int) -> void:
	_selected = posmod(_selected + dir, _options.size())
	_refresh()

func _refresh() -> void:
	var controls: Label = $Center/Panel/VBox/Controls
	controls.text = controls_text
	controls.visible = controls_text != ""
	for i in _options.size():
		var prefix := "> " if i == _selected else "  "
		_options[i].text = prefix + NAMES[i]

func _activate(index: int) -> void:
	match index:
		0:
			close()
		1:
			close()
			get_tree().change_scene(title_scene)
		2:
			get_tree().quit()

extends CanvasLayer

# Pause menu overlay: pauses the whole tree except itself
# (pause_mode = PROCESS in the .tscn). start/select navigate;
# scene hides itself until open(). Run standalone to preview.

signal toggle_changed(on)

const TITLE_SCENE := "res://scenes/game_start.tscn"
const NAMES := ["resume", "title screen", "exit stage", "sfx vol", "bgm vol", "quit"]
const VOL_STEP := 0.1 # linear, per left/right press

var title_scene := TITLE_SCENE # where "title screen" leads
var exit_scene := "" # non-empty adds an "exit stage" row
var controls_text := "" # per-game instructions; shown while paused
var toggle_name := "" # extra on/off row after "resume" when non-empty
var toggle_on := false
var debug_levels := PoolStringArray() # per-id clear toggles (testing)
var _selected := 0
var _clear_rows := [] # Labels, in debug_levels order
var _clear_ids := {} # Label -> level_id
var _shot_path := ""
var _frames := 0

onready var _options := [
	$Center/Panel/VBox/Options/Resume,
	$Center/Panel/VBox/Options/TitleScreen,
	$Center/Panel/VBox/Options/ExitStage,
	$Center/Panel/VBox/Options/SfxVol,
	$Center/Panel/VBox/Options/BgmVol,
	$Center/Panel/VBox/Options/Quit,
]
onready var _exit: Label = $Center/Panel/VBox/Options/ExitStage
onready var _toggle: Label = $Center/Panel/VBox/Options/Debug

func _ready() -> void:
	for level_id in debug_levels:
		var row := Label.new()
		row.name = "Clear_%s" % level_id
		row.align = Label.ALIGN_CENTER
		var opts := $Center/Panel/VBox/Options
		opts.add_child(row)
		opts.move_child(row, opts.get_node("Quit").get_index())
		_clear_rows.append(row)
		_clear_ids[row] = level_id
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
	elif event.is_action_pressed("move_left"):
		_adjust_vol(-VOL_STEP)
	elif event.is_action_pressed("move_right"):
		_adjust_vol(VOL_STEP)

func _nav() -> Array:
	var nav := _options.duplicate()
	if exit_scene == "":
		nav.erase(_exit)
	if toggle_name != "":
		nav.insert(1, _toggle)
	var quit_i: int = nav.find($Center/Panel/VBox/Options/Quit)
	for row in _clear_rows:
		nav.insert(quit_i, row)
		quit_i += 1
	return nav

func _move(dir: int) -> void:
	_selected = posmod(_selected + dir, _nav().size())
	_refresh()

func _refresh() -> void:
	var controls: Label = $Center/Panel/VBox/Controls
	controls.text = controls_text
	controls.visible = controls_text != ""
	_toggle.visible = toggle_name != ""
	_exit.visible = exit_scene != ""
	var nav := _nav()
	for i in nav.size():
		var name := ""
		var bus := _vol_bus(nav[i])
		if nav[i] == _toggle:
			name = "%s: %s" % [toggle_name, "on" if toggle_on else "off"]
		elif bus != "":
			name = "%s vol: %d%%" % [bus, round(_bus_level(bus) * 100)]
		elif _clear_ids.has(nav[i]):
			var lid: String = _clear_ids[nav[i]]
			name = "%s clear: %s" % [lid, "on" if Session.is_cleared(lid) else "off"]
		else:
			name = NAMES[_options.find(nav[i])]
		nav[i].text = ("> " if i == _selected else "  ") + name

func _activate(index: int) -> void:
	var nav := _nav()
	if nav[index] == _toggle:
		toggle_on = not toggle_on
		emit_signal("toggle_changed", toggle_on)
		_refresh()
		return
	if _vol_bus(nav[index]) != "":
		return # volume rows adjust with left/right, not start
	if _clear_ids.has(nav[index]):
		var lid: String = _clear_ids[nav[index]]
		Session.set_cleared(lid, not Session.is_cleared(lid))
		_refresh()
		return
	match _options.find(nav[index]):
		0:
			close()
		1:
			close()
			get_tree().change_scene(title_scene)
		2:
			close()
			get_tree().change_scene(exit_scene)
		5:
			get_tree().quit()

func _vol_bus(node: Label) -> String:
	if node == $Center/Panel/VBox/Options/SfxVol:
		return "sfx"
	if node == $Center/Panel/VBox/Options/BgmVol:
		return "bgm"
	return ""

func _bus_level(bus: String) -> float:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return 1.0
	return clamp(db2linear(AudioServer.get_bus_volume_db(i)), 0.0, 1.0)

func _adjust_vol(delta: float) -> void:
	var nav := _nav()
	var bus := _vol_bus(nav[_selected])
	if bus == "":
		return
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	var v := clamp(_bus_level(bus) + delta, 0.0, 1.0)
	Session.set_volume(bus, v) # applies the bus + persists to save.cfg
	_refresh()

extends Node

# Cross-scene state carried through get_tree().change_scene(),
# persisted to user://save.cfg: audio volumes (pause menu) and
# cleared levels (exit-door travel). Loaded once at startup -
# every later _save() rewrites the whole file (tiny, safe per
# slider tick or clear).

const SAVE_PATH := "user://save.cfg"
const BUSES := ["sfx", "bgm"]

var save_path := SAVE_PATH # tests redirect to a scratch file

var arrive_door := ""
var current_level := "" # level id of the active stage, "" on overworld/title
var cleared := {} # level_id -> true

func _ready() -> void:
	_load()

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return
	for b in BUSES:
		_set_bus(b, cfg.get_value("audio", b, 1.0))
	for level_id in cfg.get_value("progress", "cleared", []):
		cleared[level_id] = true

func _save() -> void:
	var cfg := ConfigFile.new()
	for b in BUSES:
		var i := AudioServer.get_bus_index(b)
		if i >= 0:
			cfg.set_value("audio", b, db2linear(AudioServer.get_bus_volume_db(i)))
	cfg.set_value("progress", "cleared", cleared.keys())
	cfg.save(save_path)

func _set_bus(bus: String, linear: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	linear = clamp(linear, 0.0, 1.0)
	AudioServer.set_bus_volume_db(i, -80.0 if linear <= 0.0 else linear2db(linear))

func set_volume(bus: String, linear: float) -> void:
	_set_bus(bus, linear)
	_save()

func is_cleared(level_id: String) -> bool:
	return cleared.has(level_id)

func mark_cleared(level_id: String) -> void:
	set_cleared(level_id, true)

func set_cleared(level_id: String, on: bool) -> void:
	if level_id == "":
		return
	if on:
		cleared[level_id] = true
	else:
		cleared.erase(level_id)
	_save()

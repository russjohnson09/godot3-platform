extends "res://addons/gut/test.gd"

# Session save system: volumes + cleared levels persist to
# user://save.cfg (docs/design/levels.md). Tests redirect
# save_path to a scratch file so the real save is untouched.

const TEST_SAVE := "user://test_save.cfg"

func before_each() -> void:
	Session.save_path = TEST_SAVE
	Session.cleared = {}

func after_each() -> void:
	var d := Directory.new()
	if d.file_exists(TEST_SAVE):
		d.remove(TEST_SAVE)
	Session.save_path = Session.SAVE_PATH
	Session.cleared = {}
	Session.set_volume("sfx", 1.0)

func test_cleared_persists_to_save_file():
	Session.mark_cleared("level_1")
	assert_true(Session.is_cleared("level_1"))
	assert_false(Session.is_cleared("level_2"))
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(TEST_SAVE), OK)
	assert_eq(cfg.get_value("progress", "cleared"), ["level_1"])

func test_mark_cleared_idempotent_and_ignores_empty():
	Session.mark_cleared("")
	assert_true(Session.cleared.empty())
	Session.mark_cleared("level_1")
	Session.mark_cleared("level_1")
	assert_eq(Session.cleared.size(), 1)

func test_volume_persists_and_reload():
	Session.set_volume("sfx", 0.5)
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(TEST_SAVE), OK)
	assert_almost_eq(cfg.get_value("audio", "sfx", 1.0), 0.5, 0.01)
	var i := AudioServer.get_bus_index("sfx")
	AudioServer.set_bus_volume_db(i, 0.0)
	Session._load()
	assert_almost_eq(db2linear(AudioServer.get_bus_volume_db(i)), 0.5, 0.01)

func test_empty_save_loads_clean():
	Session._load() # TEST_SAVE absent after before_each
	assert_true(Session.cleared.empty())

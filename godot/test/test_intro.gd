extends "res://addons/gut/test.gd"

# Intro level: shares character_test's arena via script inheritance;
# first option in game_start.

const INTRO_SCENE := "res://scenes/intro.tscn"
const GAME_START: Script = preload("res://scenes/game_start.gd")

var _s: Node2D = null

func before_each() -> void:
	_s = add_child_autofree(load(INTRO_SCENE).instance())

func after_each() -> void:
	get_tree().paused = false

func test_scene_loads_with_player():
	assert_not_null(_s._player)

func test_pause_menu_wired():
	_s._pause.open()
	assert_true(get_tree().paused)
	assert_true(_s._pause.visible)

func test_music_plays():
	var music: AudioStreamPlayer = _s.get_node("Music")
	assert_not_null(music.stream)
	assert_true(music.stream is AudioStreamOGGVorbis)

func test_intro_is_first_game_start_option():
	assert_eq(GAME_START.OPTIONS[0].scene, INTRO_SCENE)
	assert_eq(GAME_START.OPTIONS[0].label, "intro")

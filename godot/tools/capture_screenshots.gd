extends Node
## Game HAT screenshot capture harness
## (tools/capture_screenshots.tscn).
##
## This scene is a test/tooling scene, not part of the game: it
## instances the real wrapper scenes one at a time, runs a fixed
## number of physics frames so the player lands and enemies patrol
## into a stable pose, and saves the root viewport as PNGs at the
## Game HAT panel resolution (480x320 = 2x the 240x160 canvas -
## see docs/platforms/game-hat.md). Run it via
## scripts/capture-screenshots.sh; do not open it as the game:
##
##   xvfb-run -a -s "-screen 0 800x600x24" godot \
##       --audio-driver Dummy --path godot \
##       tools/capture_screenshots.tscn
##
## Screens captured, in order:
##   01-game-start.png      -- the title menu
##   02-overworld.png       -- hub: door lamps + BigDoor (unlit -
##                             capture wipes cleared flags first)
##   03-level-1.png         -- level start, HUD bar full
##   04-level-1-pause.png   -- pause menu open on level_1 (volumes,
##                             debug clear toggles, exit stage)
##   05-level-2.png         -- level 2 start
##
## Needs a real renderer: under --headless the dummy driver returns
## empty viewport images, so captures must run under Xvfb (or a
## real display). Do not pass --rendering-driver: a driver the
## binary lacks makes Godot demote the positional scene arg to a
## plain project run (the main scene opens, capture never runs).
##
## Determinism: Session is redirected to a throwaway path and
## cleared flags are wiped, so shots do not depend on the real
## user://save.cfg; no input is pressed; Dummy audio keeps music
## silent; physics steps a fixed frame count.
##
## Configuration via environment variables:
##   GAMEHAT_SCREENSHOT_SIZE=480x320   window/viewport pixels
##   GAMEHAT_SCREENSHOT_DIR=res://screenshots/gamehat
##                                   output directory
##   GAMEHAT_SCREENSHOT_SCALE=1.0      shrink the physical window
##                                   below the capture size (viewport
##                                   stretch keeps PNG resolution)

const DEFAULT_SIZE := Vector2(480, 320)
const DEFAULT_DIR := "res://screenshots/gamehat"
const SETTLE_PHYSICS := 120
const SETTLE_IDLE := 4

# Per entry: shot name, scene, physics settle frames, freeze _process.
# game_start scrolls its parallax by wall-clock delta in _process;
# freezing it before the first rendered frame pins _scroll at 0.
const SCENES := [
	["01-game-start", "res://scenes/game_start.tscn", 0, true],
	["02-overworld", "res://scenes/overworld.tscn", SETTLE_PHYSICS, false],
	["03-level-1", "res://scenes/level_1.tscn", SETTLE_PHYSICS, false],
	["04-level-1-pause", "res://scenes/level_1.tscn", SETTLE_PHYSICS, false],
	["05-level-2", "res://scenes/level_2.tscn", SETTLE_PHYSICS, false],
]

var target_size: Vector2 = DEFAULT_SIZE
var output_dir: String = DEFAULT_DIR
var save_dir: String = DEFAULT_DIR
var window_scale := 1.0
var failures := 0

func _ready() -> void:
	_parse_env()
	_resolve_output_dir()
	# Deterministic state: the real save.cfg can carry cleared
	# levels, which changes door lamps between runs.
	Session.save_path = "user://capture-save.cfg"
	Session.cleared.clear()
	Session.current_level = ""
	OS.window_size = Vector2(
		target_size.x * window_scale, target_size.y * window_scale)
	if window_scale != 1.0:
		get_tree().set_screen_stretch(
			SceneTree.STRETCH_MODE_VIEWPORT,
			SceneTree.STRETCH_ASPECT_KEEP,
			target_size
		)
	_run()

func _parse_env() -> void:
	var env_size := OS.get_environment("GAMEHAT_SCREENSHOT_SIZE")
	if env_size != "":
		var parts := env_size.split("x")
		if parts.size() == 2 and parts[0].is_valid_integer() \
				and parts[1].is_valid_integer():
			target_size = Vector2(int(parts[0]), int(parts[1]))
	var env_dir := OS.get_environment("GAMEHAT_SCREENSHOT_DIR")
	if env_dir != "":
		output_dir = env_dir
	var env_scale := OS.get_environment("GAMEHAT_SCREENSHOT_SCALE")
	if env_scale.is_valid_float() and env_scale.to_float() > 0.0:
		window_scale = env_scale.to_float()

func _resolve_output_dir() -> void:
	# save_png() wants a res:// or user:// path - a bare absolute
	# path outside the project does not land reliably.
	if output_dir.begins_with("res://") or output_dir.begins_with("user://"):
		save_dir = output_dir
	else:
		save_dir = "res://" + output_dir

func _run() -> void:
	var dir := Directory.new()
	var abs_dir: String = ProjectSettings.globalize_path(save_dir)
	if not dir.dir_exists(abs_dir) and dir.make_dir_recursive(abs_dir) != OK:
		push_error("capture_screenshots: cannot create %s" % abs_dir)
		get_tree().quit(1)
		return
	print("capture_screenshots: window=%s -> %s" % [OS.window_size, abs_dir])
	for entry in SCENES:
		yield(_capture_scene(entry[0], entry[1], entry[2], entry[3]),
			"completed")
	get_tree().quit(1 if failures > 0 else 0)

func _capture_scene(shot: String, scene_path: String,
		physics_frames: int, freeze_process: bool) -> void:
	var scene: Node = (load(scene_path) as PackedScene).instance()
	add_child(scene)
	if freeze_process:
		scene.set_process(false)
	yield(_settle(physics_frames), "completed")
	# AnimatedSprite frames advance on wall-clock delta; stop() pins
	# every sprite to frame 0 so the shot cannot race anim boundaries.
	_freeze_sprites(scene)
	if shot == "04-level-1-pause":
		scene._pause.open()
		yield(_settle(SETTLE_IDLE), "completed")
		_capture(shot + ".png")
		get_tree().paused = false
	else:
		_capture(shot + ".png")
	scene.queue_free()
	yield(_settle(SETTLE_IDLE), "completed")

# Fixed settle: physics frames advance the world deterministically
# (player falls to the floor, enemies patrol), idle frames then let
# a rendered frame land before readback - reading the viewport in
# the frame a change was made can return the previous frame.
func _settle(frames: int) -> void:
	for _i in frames:
		yield(get_tree(), "physics_frame")
	for _i in SETTLE_IDLE:
		yield(get_tree(), "idle_frame")

func _freeze_sprites(root: Node) -> void:
	for child in root.get_children():
		if child is AnimatedSprite:
			child.stop()
		_freeze_sprites(child)

func _capture(file_name: String) -> void:
	var image := get_viewport().get_texture().get_data()
	if image == null or image.is_empty():
		push_error("capture_screenshots: empty viewport image for %s" % file_name)
		failures += 1
		return
	image.flip_y()  # GLES readback is bottom-up
	var path := save_dir.plus_file(file_name)
	var err := image.save_png(path)
	if err != OK or not File.new().file_exists(path):
		push_error("capture_screenshots: save_png(%s) failed (err %d)" % [path, err])
		failures += 1
		return
	print("capture_screenshots: saved %s (%dx%d)" % [
		file_name, image.get_width(), image.get_height()])

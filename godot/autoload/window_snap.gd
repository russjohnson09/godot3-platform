extends Node

# Quantizes the OS window to integer multiples of the 240x160 base
# resolution. Stretch mode "2d" scales the canvas to whatever the window
# is - a fractional scale resamples every sprite unevenly (the visible
# "pixel jitter"), so the allowed window sizes are exactly 1x, 2x, 3x...
#
# Skipped on FRT (fullscreen KMS/DRM), HTML5, and headless test runs.

const BASE := Vector2(240, 160)

var _busy := false

func _ready() -> void:
	if OS.has_feature("FRT") or OS.get_name() == "HTML5" or OS.get_name() == "Server":
		return
	get_tree().connect("screen_resized", self, "_snap")
	_snap()

func _snap() -> void:
	if _busy or OS.window_fullscreen:
		return
	_busy = true
	var s: Vector2 = OS.window_size / BASE
	var k: int = int(max(1.0, round(min(s.x, s.y))))
	var want: Vector2 = BASE * k
	if want != OS.window_size:
		OS.window_size = want
	_busy = false

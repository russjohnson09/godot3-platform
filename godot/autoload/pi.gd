extends Node

# Raspberry Pi (FRT) specific runtime setup.

func _ready() -> void:
	if OS.has_feature("FRT"):
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
		# Request real fullscreen so SDL/KMSDRM uses the native display
		# mode; otherwise FRT creates a 240x160 window and SDL picks the
		# closest mode, which defeats stretch/aspect letterboxing.
		OS.set_window_fullscreen(true)

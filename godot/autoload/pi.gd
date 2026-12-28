extends Node

# Raspberry Pi (FRT) specific runtime setup.
# PLAYTEST_PERF=1 (set by scripts/pi-playtest.sh) prints a periodic
# in-engine perf line - fps + memory - that lands in the run log.

var _perf_accum := 0.0

func _ready() -> void:
	if OS.has_feature("FRT"):
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
		# Request real fullscreen so SDL/KMSDRM uses the native display
		# mode; otherwise FRT creates a 240x160 window and SDL picks the
		# closest mode, which defeats stretch/aspect letterboxing.
		OS.set_window_fullscreen(true)

func _process(delta: float) -> void:
	if not OS.has_environment("PLAYTEST_PERF"):
		return
	_perf_accum += delta
	if _perf_accum < 5.0:
		return
	_perf_accum = 0.0
	# no memory figure: OS.*_memory_usage() is compiled out of release
	# templates; the playtest monitor logs real RSS from the OS instead.
	print("perf[engine]: fps=%d" % Engine.get_frames_per_second())

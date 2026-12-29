extends Camera2D

# Pixel-quantized follow: lerps toward the parent's global position, then
# floors the result so the rendered view only ever sits on whole pixels.
# The engine's own smoothing stays off - a smoothed transform lands
# mid-lerp on fractional offsets, which defeats use_pixel_snap.

export var speed := 8.0

var _pos := Vector2.ZERO
var _init := false

func _process(delta: float) -> void:
	var target: Vector2 = get_parent().global_position
	if not _init:
		_pos = target
		_init = true
	_pos = _pos.linear_interpolate(target, min(speed * delta, 1.0))
	global_position = _pos.floor()

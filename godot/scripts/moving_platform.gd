extends StaticBody2D

# Ping-pong platform: travels from its placed position to
# position+offset and back, pausing at each end. Riders are carried via
# constant_linear_velocity - it reports the platform's motion to bodies
# standing on it (their move_and_slide applies it as floor velocity), and
# the scripted path is never blocked by riders.
#
# World layer, collides with nothing itself. Place as
# scenes/moving_platform.tscn and set offset/speed/wait per instance.

export var offset := Vector2(100, 0)
export var speed := 30.0
export var wait := 0.5

var _a := Vector2.ZERO
var _b := Vector2.ZERO
var _dir := 1.0
var _t := 0.0
var _wait_timer := 0.0

func _ready() -> void:
	_a = position
	_b = _a + offset
	_wait_timer = wait  # idle at the start point before the first launch

func _physics_process(delta: float) -> void:
	if _wait_timer > 0.0:
		_wait_timer -= delta
	elif _a != _b:
		var span := _a.distance_to(_b)
		_t += _dir * speed * delta / span
		if _t >= 1.0 or _t <= 0.0:
			_t = clamp(_t, 0.0, 1.0)
			_dir = -_dir
			_wait_timer = wait
	var target: Vector2 = _a.linear_interpolate(_b, _t)
	constant_linear_velocity = (target - position) / delta
	position = target

extends "res://addons/gut/test.gd"

# Follow camera: tracks its target node each frame.

const CAMERA_SCENE := "res://scenes/camera.tscn"

func _cam(target: Node2D) -> Camera2D:
	var cam: Camera2D = load(CAMERA_SCENE).instance()
	if target != null:
		cam.target_path = target.get_path()
	return add_child_autofree(cam)

func test_camera_follows_target():
	var target := Node2D.new()
	target.position = Vector2(50, 40)
	add_child_autofree(target)
	var cam: Camera2D = _cam(target)
	target.position = Vector2(90, 70)
	yield(get_tree(), "idle_frame")
	assert_eq(cam.global_position, Vector2(90, 70), "camera tracks target")

func test_camera_without_target_does_nothing():
	var cam: Camera2D = _cam(null)
	yield(get_tree(), "idle_frame")
	assert_eq(cam.global_position, Vector2.ZERO, "no target, no movement")

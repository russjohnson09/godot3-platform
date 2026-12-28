extends "res://addons/gut/test.gd"

# Sprite gallery: lays out all asset strips/images on one canvas.

const SCENE := "res://scenes/tests/sprite_gallery.tscn"

func _count_sprites(node: Node) -> int:
	var n := 0
	for c in node.get_children():
		n += _count_sprites(c)
	if node is AnimatedSprite or node is Sprite:
		n += 1
	return n

func test_scene_lays_out_all_assets():
	var inst = add_child_autofree(load(SCENE).instance())
	yield(get_tree(), "idle_frame")
	assert_gt(_count_sprites(inst), 50, "all strips + images placed")

func test_zoom_in_out_and_reset():
	var inst = add_child_autofree(load(SCENE).instance())
	yield(get_tree(), "idle_frame")
	var cam: Camera2D = inst.get_node("Camera")
	assert_eq(cam.zoom, Vector2.ONE)
	inst.on_key(KEY_PERIOD)
	assert_almost_eq(cam.zoom.x, 2.0, 0.01, ". zooms in")
	inst.on_key(KEY_COMMA)
	assert_almost_eq(cam.zoom.x, 1.0, 0.01, ", zooms back out")
	for _i in 5:
		inst.on_key(KEY_COMMA)
	assert_almost_eq(cam.zoom.x, 0.25, 0.01, ", clamps at min zoom")
	cam.position = Vector2(500, 400)
	inst.on_key(KEY_R)
	assert_eq(cam.zoom, Vector2.ONE, "R resets zoom")
	assert_eq(cam.position, Vector2(120, 80), "R resets pan")

func test_get_status():
	var inst = add_child_autofree(load(SCENE).instance())
	yield(get_tree(), "idle_frame")
	assert_string_contains(inst.get_status(), "SPRITES")

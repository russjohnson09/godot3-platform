extends "res://addons/gut/test.gd"

# Hero melee: attack "hit" rects intersect enemy "hurt" rects.
# An enemy takes at most one hit per swing; death removes it.

const PLAYER_SCENE := "res://scenes/player.tscn"
const ENEMY_SCENE := "res://scenes/enemy.tscn"
const SETTLE_FRAMES := 30

var _player: KinematicBody2D = null
var _enemy: KinematicBody2D = null

func before_each() -> void:
	Input.action_release("fire")
	var floor_body := StaticBody2D.new()
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.extents = Vector2(120, 5)
	col.shape = shape
	floor_body.add_child(col)
	add_child_autofree(floor_body)
	_player = add_child_autofree(load(PLAYER_SCENE).instance())
	_player.character = "hero"
	_player._apply_character()
	_player.position = Vector2(0, -30)
	_enemy = _spawn("skeleton", 1, Vector2(28, -30))

func after_each() -> void:
	Input.action_release("fire")

func _settle() -> void:
	for _i in SETTLE_FRAMES:
		yield(get_tree(), "physics_frame")

func _press_fire(frames := 2) -> void:
	Input.action_press("fire")
	for _i in frames:
		yield(get_tree(), "physics_frame")
	Input.action_release("fire")

func _run_frames(n := 40) -> void:
	for _i in n:
		yield(get_tree(), "physics_frame")

func _spawn(character: String, hp: int, pos: Vector2) -> KinematicBody2D:
	# position is set before add - a position written after
	# add_child leaves the physics shape at (0,0) for one frame and
	# it can eject whatever it overlaps
	var e: KinematicBody2D = load(ENEMY_SCENE).instance()
	e.character = character
	e.hp = hp
	e.position = pos
	return add_child_autofree(e)

func test_player_does_not_collide_with_enemy():
	# Player/enemy are on separate physics layers - bodies overlap
	# freely; contact damage is rect data, not body physics. This
	# enemy is harmless so the walk-through isn't stopped by hurt
	# knockback (contact damage itself is covered in test_combat).
	_enemy.contact_damage = 0
	yield(_settle(), "completed")
	Input.action_press("move_right")
	yield(_run_frames(60), "completed")
	Input.action_release("move_right")
	assert_gt(_player.position.x, _enemy.position.x + 5,
		"walked through the enemy")

func test_enemy_loads_with_hurt_rect():
	yield(_settle(), "completed")
	assert_true(_enemy.hurt_rect().size.x > 0, "enemy exposes a world-space hurt rect")

func test_attack_kills_enemy_in_reach():
	yield(_settle(), "completed")
	watch_signals(_enemy)
	yield(_press_fire(), "completed")
	yield(_run_frames(), "completed")
	assert_signal_emitted(_enemy, "died", "one hit kills a 1hp enemy")

func test_enemy_out_of_reach_survives():
	_enemy.position.x = 90
	yield(_settle(), "completed")
	yield(_press_fire(), "completed")
	yield(_run_frames(), "completed")
	assert_eq(_enemy.hp, 1, "enemy beyond the hit box is untouched")

func test_hit_applies_once_per_swing():
	_enemy.hp = 3
	yield(_settle(), "completed")
	yield(_press_fire(), "completed")
	yield(_run_frames(), "completed")
	assert_eq(_enemy.hp, 2, "one swing deals exactly one hit")

func test_short_enemy_whiffs_under_the_swing():
	# Spider hurt tops out at y=-18; the swing's bottom edge is
	# y=-20 - the box geometry honestly misses (no minimum-reach
	# fudge). Crouch attack would be needed to hit it.
	_enemy.queue_free()
	yield(get_tree(), "idle_frame")
	_enemy = _spawn("spider", 1, Vector2(28, -30))
	yield(_settle(), "completed")
	yield(_press_fire(), "completed")
	yield(_run_frames(), "completed")
	assert_eq(_enemy.hp, 1, "low hurt box passes under the standing swing")

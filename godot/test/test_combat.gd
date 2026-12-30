extends "res://addons/gut/test.gd"

# Player damage: integer HP, i-frames, knockback, enemy contact
# damage (hurt rect doubles as the contact box), aggro chase AI,
# death -> checkpoint respawn, and the segmented HUD bar.

const PLAYER_SCENE := "res://scenes/player.tscn"
const ENEMY_SCENE := "res://scenes/enemy.tscn"
const HUD_SCENE := "res://scenes/hud.tscn"

var _player: KinematicBody2D = null

func before_each() -> void:
	var floor_body := StaticBody2D.new()
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.extents = Vector2(400, 5)
	col.shape = shape
	floor_body.add_child(col)
	add_child_autofree(floor_body)
	_player = add_child_autofree(load(PLAYER_SCENE).instance())
	_player.position = Vector2(0, -30)

func _frames(n: int) -> void:
	for _i in n:
		yield(get_tree(), "physics_frame")

func _spawn_enemy(pos: Vector2) -> KinematicBody2D:
	var e: KinematicBody2D = load(ENEMY_SCENE).instance()
	e.character = "skeleton"
	e.position = pos
	return add_child_autofree(e)

func test_take_damage_reduces_hp_and_emits() -> void:
	watch_signals(_player)
	_player.take_damage(3)
	assert_eq(_player.hp, 7)
	assert_signal_emitted_with_parameters(_player,
		"health_changed", [7, 10])

func test_iframes_block_repeat_hit() -> void:
	_player.take_damage(3)
	_player.take_damage(2)
	assert_eq(_player.hp, 7)

func test_hit_stun_plays_hurt_and_knocks_back() -> void:
	var e := _spawn_enemy(Vector2(30, -30))
	yield(_frames(1), "completed")
	_player.take_damage(1, e)
	yield(_frames(1), "completed")
	assert_lt(_player.velocity.x, 0)  # knocked away from the enemy
	assert_eq(_player.get_state(), "hurt")

func test_death_respawns_with_full_hp() -> void:
	watch_signals(_player)
	_player.global_position = Vector2(200, -30)
	_player.take_damage(10)
	assert_eq(_player.hp, _player.max_hp)
	assert_eq(_player.global_position, _player._respawn_point)
	assert_signal_emitted(_player, "died")

func test_enemy_contact_damage() -> void:
	_spawn_enemy(Vector2(0, -30))
	yield(_frames(30), "completed")
	assert_lt(_player.hp, _player.max_hp)

func test_passive_enemy_no_contact_damage() -> void:
	var e := _spawn_enemy(Vector2(0, -30))
	e.contact_damage = 0
	yield(_frames(30), "completed")
	assert_eq(_player.hp, _player.max_hp)

func test_aggro_enemy_chases_player() -> void:
	var e := _spawn_enemy(Vector2(150, -30))
	e.aggro_range = 200.0
	var start_x: float = e.global_position.x
	yield(_frames(90), "completed")
	assert_lt(e.global_position.x, start_x)

func test_hud_segments_match_hp() -> void:
	var hud: CanvasLayer = add_child_autofree(load(HUD_SCENE).instance())
	hud.set_hp(4, 10)
	var bar: HBoxContainer = hud.get_node("Bar")
	assert_eq(bar.get_child_count(), 10)
	assert_eq(bar.get_child(3).color, hud.ON_COLOR)
	assert_eq(bar.get_child(4).color, hud.OFF_COLOR)

extends Control

# Hitbox/event workbench - Windows dev scene, run directly.
# Big window + root stretch disabled (restored on exit) so the UI
# renders at native resolution; the preview stays a 240x160
# viewport - the exact in-game render. Edits write events +
# hit/hurt boxes into characters.json; dirty state autosaves on
# exit. UI lives in the .tscn; this script binds it.

const FRAMES_BUILDER: Script = preload("res://scripts/player_frames.gd")
const PLAYER_SCRIPT: Script = preload("res://scripts/player.gd")
const WINDOW_SIZE := Vector2(1440, 900)
const ORIGIN := Vector2(120, 130)  # feet pivot in preview space
const SPRITE_SCALE := 2.0

var save_path: String = FRAMES_BUILDER.CHARACTERS_PATH

var _character := FRAMES_BUILDER.DEFAULT
var _boxes := {}
var _events := {}
var _offs := {}
var _sprite: AnimatedSprite = null
var _target: Object = null
var _kind := "hit"
var _dirty := false
var _drag := {}
var _drag_rect = null
var _box_lines := {}
var _drag_line: Line2D = null
var _saved_window := Vector2.ZERO
var _shot_path := ""
var _frames := 0

onready var _view: Viewport = $Root/Left/PreviewArea/GameView
onready var _container: TextureRect = $Root/Left/PreviewArea/Preview
onready var _info: Label = $Root/Left/InfoLabel
onready var _char_opt: OptionButton = $Root/Panel/VBox/CharOpt
onready var _anim_opt: OptionButton = $Root/Panel/VBox/AnimOpt
onready var _frame_label: Label = $Root/Panel/VBox/FrameRow/FrameLabel
onready var _kind_hit: Button = $Root/Panel/VBox/KindRow/KindHit
onready var _kind_hurt: Button = $Root/Panel/VBox/KindRow/KindHurt
onready var _ev_list: ItemList = $Root/Panel/VBox/EvList
onready var _ev_frame: Label = $Root/Panel/VBox/EvFrameLabel
onready var _ev_edit: LineEdit = $Root/Panel/VBox/EvRow/EvEdit
onready var _status: Label = $Root/Panel/VBox/Status

func _ready() -> void:
	_enter_window()
	$Root/Panel.rect_min_size = Vector2(600, 0)
	_target = PLAYER_SCRIPT.new()
	_sprite = AnimatedSprite.new()
	_sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	_sprite.connect("frame_changed", self, "_on_frame_changed")
	_view.add_child(_sprite)
	_make_box_lines()
	for id in FRAMES_BUILDER.character_ids():
		_char_opt.add_item(id)
	for m in _allowed_methods():
		_ev_list.add_item(m)
	_load_character()
	_container.texture = _view.get_texture()
	call_deferred("_fit_preview")
	var i: int = OS.get_cmdline_args().find("--screenshot")
	if i >= 0 and i + 1 < OS.get_cmdline_args().size():
		_shot_path = OS.get_cmdline_args()[i + 1]

# Dev aid: `--screenshot <path>` captures the window after it has
# settled and quits - lets headless review actually see the UI.
func _process(_delta: float) -> void:
	if _shot_path == "":
		return
	_frames += 1
	if _frames < 30:
		return
	var img: Image = get_tree().root.get_texture().get_data()
	img.flip_y()
	img.save_png(_shot_path)
	get_tree().quit()

# PreviewArea resizes with the window; the ViewportContainer is
# centered inside at the largest INTEGER scale - pixel-exact,
# aspect-preserving, still the 240x160 game render.
func _fit_preview() -> void:
	var avail: Vector2 = _container.get_parent().rect_size
	if avail.x < 1 or avail.y < 1:
		return
	var scale := max(1, int(min(avail.x / 240.0, avail.y / 160.0)))
	_container.rect_size = Vector2(240, 160) * scale
	_container.rect_position = (avail - _container.rect_size) / 2.0

func _exit_tree() -> void:
	if _dirty:
		_save()
	_target.free()
	if _saved_window != Vector2.ZERO:
		OS.window_size = _saved_window
		get_tree().set_screen_stretch(SceneTree.STRETCH_MODE_2D,
				SceneTree.STRETCH_ASPECT_EXPAND, Vector2(240, 160))

func _enter_window() -> void:
	if OS.get_name() == "Server":
		return
	_saved_window = OS.window_size
	if OS.window_size != WINDOW_SIZE:
		OS.window_size = WINDOW_SIZE
		OS.center_window()
	get_tree().set_screen_stretch(SceneTree.STRETCH_MODE_DISABLED,
			SceneTree.STRETCH_ASPECT_IGNORE, Vector2(240, 160))

func _allowed_methods() -> Array:
	var out := []
	for m in PLAYER_SCRIPT.get_script_method_list():
		if not m.name.begins_with("_"):
			out.append(m.name)
	out.sort()
	return out

func _make_box_lines() -> void:
	for spec in [["hit", Color(1.0, 0.25, 0.25)], ["hurt", Color(0.3, 0.5, 1.0)]]:
		var b := Line2D.new()
		b.width = 1
		b.default_color = spec[1]
		b.position = ORIGIN
		_view.add_child(b)
		_box_lines[spec[0]] = b
	_drag_line = Line2D.new()
	_drag_line.width = 1
	_drag_line.default_color = Color(1.0, 1.0, 1.0, 0.7)
	_drag_line.position = ORIGIN
	_view.add_child(_drag_line)

func _load_character() -> void:
	_offs = FRAMES_BUILDER.anim_offs(_character)
	_events = FRAMES_BUILDER.anim_events(_character)
	_boxes = FRAMES_BUILDER.anim_boxes(_character)
	_sprite.frames = FRAMES_BUILDER.build(_character)
	var cell: Vector2 = FRAMES_BUILDER.cell_size(_character)
	_sprite.position = ORIGIN - Vector2(0, cell.y * SPRITE_SCALE / 2.0)
	_fill_anims()
	_show_anim(0)

func _fill_anims() -> void:
	_anim_opt.clear()
	for a in _sprite.frames.get_animation_names():
		_anim_opt.add_item(a)
	_char_opt.select(FRAMES_BUILDER.character_ids().find(_character))

func _show_anim(i: int) -> void:
	_anim_opt.select(posmod(i, _anim_opt.get_item_count()))
	_sprite.animation = _anim_opt.get_item_text(posmod(i, _anim_opt.get_item_count()))
	_sprite.frame = 0
	_refresh()

func _step_frame(d: int) -> void:
	var n := _sprite.frames.get_frame_count(_sprite.animation)
	_sprite.frame = posmod(_sprite.frame + d, n)
	_on_frame_changed()

func _on_frame_changed() -> void:
	var a: Dictionary = _offs.get(_sprite.animation, {})
	_sprite.offset = a.get(_sprite.frame, Vector2.ZERO)
	_refresh()

func _refresh() -> void:
	_frame_label.text = "frame %d/%d" % [_sprite.frame + 1,
			_sprite.frames.get_frame_count(_sprite.animation)]
	_kind_hit.pressed = _kind == "hit"
	_kind_hurt.pressed = _kind == "hurt"
	var ev: String = _events.get(_sprite.animation, {}).get(_sprite.frame, "")
	_ev_frame.text = "frame event: %s" % (ev if ev != "" else "-")
	var lines := []
	for kind in ["hit", "hurt"]:
		var r = _resolved_box(kind)
		lines.append("%s: %s" % [kind, _rect_text(r)])
	_info.text = PoolStringArray(lines).join("\n")
	_update_box_lines()

func _rect_text(r) -> String:
	if r == null:
		return "-"
	return "[%d, %d, %d, %d]" % [r.position.x, r.position.y, r.end.x, r.end.y]

func _resolved_box(kind: String):
	var b: Dictionary = _boxes.get(_sprite.animation, {}).get(kind, {})
	return b.get(_sprite.frame, b.get("default", null))

func _update_box_lines() -> void:
	for kind in _box_lines:
		var r = _resolved_box(kind)
		_box_lines[kind].points = _rect_points(r)
		_box_lines[kind].width = 2 if kind == _kind else 1
	_drag_line.points = _rect_points(_drag_rect)

func _rect_points(r) -> PoolVector2Array:
	if r == null:
		return PoolVector2Array()
	var p: Vector2 = r.position * SPRITE_SCALE
	var s: Vector2 = r.size * SPRITE_SCALE
	return PoolVector2Array(
			[p, p + Vector2(s.x, 0), p + s, p + Vector2(0, s.y), p])

# --- box drag ---

func _to_origin(local: Vector2) -> Vector2:
	var game: Vector2 = local * _view.size / _container.rect_size
	return (game - ORIGIN) / SPRITE_SCALE

func _on_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == BUTTON_LEFT:
		if event.pressed:
			_begin_drag(_to_origin(event.position))
		elif not _drag.empty():
			_end_drag(_to_origin(event.position))
	elif event is InputEventMouseMotion and not _drag.empty():
		_update_drag(_to_origin(event.position))

func _begin_drag(p: Vector2) -> void:
	var r = _resolved_box(_kind)
	if r != null and r.has_point(p):
		_ensure_frame_box(_kind, r)
		_drag = {"mode": "move", "grab": p - r.position}
	else:
		_drag = {"mode": "draw", "anchor": p}
		_drag_rect = Rect2(p, Vector2.ZERO)

func _ensure_frame_box(kind: String, r) -> void:
	var anim: String = _sprite.animation
	if not _boxes.has(anim):
		_boxes[anim] = {}
	if not _boxes[anim].has(kind):
		_boxes[anim][kind] = {}
	var b: Dictionary = _boxes[anim][kind]
	if not b.has(_sprite.frame):
		b[_sprite.frame] = r

func _update_drag(p: Vector2) -> void:
	if _drag.mode == "draw":
		_drag_rect = Rect2(_drag.anchor, Vector2.ZERO).expand(p)
	else:
		var b: Dictionary = _boxes[_sprite.animation][_kind]
		var r: Rect2 = b[_sprite.frame]
		r.position = p - _drag.grab
		b[_sprite.frame] = r
	_refresh()

func _end_drag(p: Vector2) -> void:
	if _drag.mode == "draw":
		var r := Rect2(_drag.anchor, Vector2.ZERO).expand(p)
		r.size.x = max(1, r.size.x)
		r.size.y = max(1, r.size.y)
		_set_frame_box(Rect2(r.position.round(), r.size.round()))
	_drag = {}
	_drag_rect = null
	_refresh()

func _set_frame_box(r: Rect2) -> void:
	var anim: String = _sprite.animation
	if not _boxes.has(anim):
		_boxes[anim] = {}
	if not _boxes[anim].has(_kind):
		_boxes[anim][_kind] = {}
	_boxes[anim][_kind][_sprite.frame] = r
	_dirty = true

# --- panel callbacks ---

func _on_char_selected(idx: int) -> void:
	_character = _char_opt.get_item_text(idx)
	_load_character()

func _on_anim_selected(idx: int) -> void:
	_sprite.animation = _anim_opt.get_item_text(idx)
	_sprite.frame = 0
	_on_frame_changed()

func _on_frame_prev() -> void:
	_step_frame(-1)

func _on_frame_next() -> void:
	_step_frame(1)

func _on_kind_hit() -> void:
	_kind = "hit"
	_refresh()

func _on_kind_hurt() -> void:
	_kind = "hurt"
	_refresh()

func _on_all_frames() -> void:
	var r = _resolved_box(_kind)
	if r == null:
		_status.text = "no %s box on this frame" % _kind
		return
	_boxes[_sprite.animation][_kind] = {"default": r}
	_dirty = true
	_refresh()

func _on_clear_box() -> void:
	var b: Dictionary = _boxes.get(_sprite.animation, {}).get(_kind, {})
	b.erase(_sprite.frame)
	_dirty = true
	_refresh()

func _on_ev_selected(idx: int) -> void:
	_ev_edit.text = _ev_list.get_item_text(idx)
	_on_ev_text(_ev_edit.text)

func _on_ev_text(text: String) -> void:
	if text != "" and not _target.has_method(text):
		_status.text = 'warn: "%s" not a method on player.gd' % text
	else:
		_status.text = ""

func _on_ev_assign() -> void:
	var anim: String = _sprite.animation
	if not _events.has(anim):
		_events[anim] = {}
	if _ev_edit.text.empty():
		_events[anim].erase(_sprite.frame)
	else:
		_events[anim][_sprite.frame] = _ev_edit.text
	_dirty = true
	_refresh()

func _on_save() -> void:
	_save()

func _save() -> void:
	FRAMES_BUILDER.save_events(_character, _events, save_path)
	FRAMES_BUILDER.save_boxes(_character, _boxes, save_path)
	_dirty = false
	_status.text = "saved"

func _unhandled_key_input(event: InputEventKey) -> void:
	if not event.pressed:
		return
	match event.scancode:
		KEY_W:
			_save()
			get_tree().set_input_as_handled()
		KEY_Q:
			get_tree().quit()

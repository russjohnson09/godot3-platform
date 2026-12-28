extends Node2D

# Sprite gallery: every strip/texture under assets/ on one pannable
# canvas for visual inspection. Strips play animated.
# Keys: arrows pan, Z zoom cycle, R reset view, q quit.

const FONT: DynamicFont = preload("res://assets/fonts/dogica_pixel_8.tres")
const FONT_BOLD: DynamicFont = preload("res://assets/fonts/dogica_pixel_bold_8.tres")
const WRAP_W := 720.0
const PAD := 24.0
const PAN_SPEED := 240.0
const ZOOMS := [0.25, 0.5, 1.0, 2.0, 4.0]
const ZOOM_DEFAULT := 2
# Groups: "cell" = strip frame size (null -> static image). Frame counts
# are derived from texture width / cell width.
const GROUPS := [
	{"title": "HUNTER (GothicVania Swamp)", "dir": "res://assets/characters/hunter",
	 "cell": Vector2(62, 54),
	 "strips": ["idle", "stand", "run", "jump", "fall", "crouch", "crouch-shoot", "shoot", "hurt"]},
	{"title": "HERO (GothicVania Cemetery)", "dir": "res://assets/characters/hero",
	 "cell": Vector2(100, 59),
	 "strips": ["idle", "run", "jump", "attack", "crouch", "hurt"]},
	{"title": "ENEMIES", "dir": "res://assets/characters/enemies",
	 "items": [
		{"f": "ghost", "cell": Vector2(31, 44)}, {"f": "spider", "cell": Vector2(32, 21)},
		{"f": "thing", "cell": Vector2(33, 45)}, {"f": "ghost-cemetery", "cell": Vector2(37, 65)},
		{"f": "ghost-halo", "cell": Vector2(37, 65)}, {"f": "hell-gato", "cell": Vector2(96, 53)},
		{"f": "skeleton", "cell": Vector2(44, 52)}, {"f": "skeleton-clothed", "cell": Vector2(44, 52)},
		{"f": "skeleton-rise", "cell": Vector2(44, 52)}, {"f": "skeleton-rise-clothed", "cell": Vector2(44, 52)}]},
	{"title": "FX", "dir": "res://assets/fx",
	 "items": [{"f": "fire", "cell": Vector2(25, 6)}, {"f": "enemy-death", "cell": Vector2(39, 49)}]},
	{"title": "ENV SWAMP", "dir": "res://assets/environment/swamp",
	 "images": ["background", "mid-layer-01", "mid-layer-02", "props", "tileset", "trees"]},
	{"title": "ENV CEMETERY", "dir": "res://assets/environment/cemetery",
	 "images": ["background", "graveyard", "mountains", "tileset", "objects"]},
	{"title": "ENV CEMETERY PROPS", "dir": "res://assets/environment/cemetery/sliced-objects",
	 "images": ["bush-large", "bush-small", "statue", "stone-1", "stone-2",
		"stone-3", "stone-4", "tree-1", "tree-2", "tree-3"]},
	{"title": "PARALLAX INDUSTRIAL", "dir": "res://assets/parallax/industrial",
	 "images": ["bg", "far", "mid", "fg"]},
	{"title": "MISC", "dir": "res://assets", "images": ["test_sprite"]},
]

var _cam: Camera2D = null
var _zoom_i := ZOOM_DEFAULT
var _n_strips := 0
var _n_images := 0

func _ready() -> void:
	_cam = Camera2D.new()
	_cam.name = "Camera"
	_cam.current = true
	_cam.position = Vector2(120, 80)
	add_child(_cam)
	_build()

func _process(delta: float) -> void:
	var dir := Vector2(
		float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_UP)))
	if dir != Vector2.ZERO:
		_cam.position += dir * PAN_SPEED * _cam.zoom.x * delta

func _unhandled_key_input(event: InputEventKey) -> void:
	if not event.pressed:
		return
	if event.is_action_pressed("quit"):
		get_tree().quit()
		return
	on_key(event.scancode)
	get_tree().set_input_as_handled()

func on_key(scancode: int) -> void:
	match scancode:
		KEY_COMMA:
			_zoom(-1)
		KEY_PERIOD:
			_zoom(1)
		KEY_R:
			_cam.position = Vector2(120, 80)
			_zoom_i = ZOOM_DEFAULT
			_cam.zoom = Vector2.ONE

func _zoom(dir: int) -> void:
	_zoom_i = int(clamp(_zoom_i + dir, 0, ZOOMS.size() - 1))
	_cam.zoom = Vector2(ZOOMS[_zoom_i], ZOOMS[_zoom_i])

func get_status() -> String:
	return "SPRITES %d strips, %d images | arrows pan, ,/. zoom, R reset" % [_n_strips, _n_images]

func _build() -> void:
	var y := 0.0
	for g in GROUPS:
		var hdr := _label(g.title, true)
		hdr.rect_position = Vector2(0, y)
		add_child(hdr)
		y += 18
		var x := 0.0
		var row_h := 0.0
		for it in _items(g):
			if x + it.size.x > WRAP_W and x > 0:
				x = 0
				y += row_h + PAD
				row_h = 0
			_place(it, Vector2(x, y))
			x += it.size.x + PAD
			row_h = max(row_h, it.size.y + 12)
		y += row_h + PAD * 2

func _items(g: Dictionary) -> Array:
	var out := []
	for name_ in g.get("strips", []):
		out.append({"tex": load("%s/%s.png" % [g.dir, name_]), "cell": g.cell, "name": name_})
	for it in g.get("items", []):
		out.append({"tex": load("%s/%s.png" % [g.dir, it.f]), "cell": it.cell, "name": it.f})
	for name_ in g.get("images", []):
		var t: Texture = load("%s/%s.png" % [g.dir, name_])
		out.append({"tex": t, "cell": Vector2.ZERO, "name": name_})
	for it in out:
		it.size = it.cell if it.cell != Vector2.ZERO else it.tex.get_size()
	return out

func _place(it: Dictionary, pos: Vector2) -> void:
	var center: Vector2 = pos + it.size / 2
	var node: CanvasItem
	if it.cell != Vector2.ZERO:
		node = _anim_sprite(it.tex, it.cell)
		_n_strips += 1
	else:
		var s := Sprite.new()
		s.texture = it.tex
		node = s
		_n_images += 1
	node.position = center
	add_child(node)
	var lbl := _label(it.name, false)
	lbl.rect_position = Vector2(pos.x, pos.y + it.size.y + 1)
	lbl.rect_size.x = it.size.x
	lbl.align = Label.ALIGN_CENTER
	add_child(lbl)

func _anim_sprite(tex: Texture, cell: Vector2) -> AnimatedSprite:
	tex.flags &= ~Texture.FLAG_FILTER
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("play")
	frames.set_animation_speed("play", 8.0)
	var count := int(tex.get_width() / cell.x)
	for i in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * cell.x, 0, cell.x, cell.y)
		frames.add_frame("play", atlas)
	var s := AnimatedSprite.new()
	s.frames = frames
	s.animation = "play"
	s.playing = true
	return s

func _label(text: String, bold: bool) -> Label:
	var l := Label.new()
	l.text = text
	l.add_font_override("font", FONT_BOLD if bold else FONT)
	return l

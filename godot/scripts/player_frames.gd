# Builds SpriteFrames from uniform-cell strips, per character.
# hunter: ansimuz "GothicVania Swamp" (public domain)
# hero: ansimuz "GothicVania Cemetery" (CC-BY-3.0)
# See docs/assets/manifest.md. "frames" lists the cell indices used.

const HUNTER_IDLE: Texture = preload("res://assets/characters/hunter/idle.png")
const HUNTER_STAND: Texture = preload("res://assets/characters/hunter/stand.png")
const HUNTER_RUN: Texture = preload("res://assets/characters/hunter/run.png")
const HUNTER_JUMP: Texture = preload("res://assets/characters/hunter/jump.png")
const HUNTER_FALL: Texture = preload("res://assets/characters/hunter/fall.png")
const HUNTER_CROUCH: Texture = preload("res://assets/characters/hunter/crouch.png")
const HUNTER_CROUCH_SHOOT: Texture = preload("res://assets/characters/hunter/crouch-shoot.png")
const HUNTER_SHOOT: Texture = preload("res://assets/characters/hunter/shoot.png")
const HUNTER_HURT: Texture = preload("res://assets/characters/hunter/hurt.png")

const HERO_IDLE: Texture = preload("res://assets/characters/hero/idle.png")
const HERO_RUN: Texture = preload("res://assets/characters/hero/run.png")
const HERO_JUMP: Texture = preload("res://assets/characters/hero/jump.png")
const HERO_CROUCH: Texture = preload("res://assets/characters/hero/crouch.png")
const HERO_ATTACK: Texture = preload("res://assets/characters/hero/attack.png")
const HERO_HURT: Texture = preload("res://assets/characters/hero/hurt.png")

const DEFAULT := "hunter"
const CHARACTERS := {
	"hunter": {
		"cell": Vector2(62, 54),
		"sprite_y": -27.0,
		"melee": false,
		"shot_offset": Vector2(24, -30),
		"attack_sfx": "shoot",
		"anims": {
			"idle": {"tex": HUNTER_IDLE, "frames": [0, 1, 2, 3, 4, 5], "fps": 6.0, "loop": true},
			"stand": {"tex": HUNTER_STAND, "frames": [0], "fps": 1.0, "loop": false},
			"run": {"tex": HUNTER_RUN, "frames": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13], "fps": 14.0, "loop": true},
			"jump": {"tex": HUNTER_JUMP, "frames": [0, 1], "fps": 8.0, "loop": false},
			"fall": {"tex": HUNTER_FALL, "frames": [0, 1], "fps": 6.0, "loop": true},
			"dash": {"tex": HUNTER_CROUCH, "frames": [1, 2], "fps": 8.0, "loop": true},
			"crouch": {"tex": HUNTER_CROUCH, "frames": [0, 1, 2], "fps": 6.0, "loop": true},
			"crouch-shoot": {"tex": HUNTER_CROUCH_SHOOT, "frames": [0, 1, 2], "fps": 8.0, "loop": false},
			"attack": {"tex": HUNTER_SHOOT, "frames": [0, 1, 2], "fps": 12.0, "loop": false,
				"events": {1: "fire_projectile"}},
			"hurt": {"tex": HUNTER_HURT, "frames": [0, 1], "fps": 8.0, "loop": false},
		},
	},
	"hero": {
		"cell": Vector2(100, 59),
		"sprite_y": -29.5,
		"melee": true,
		"attack_time": 0.45,
		"anims": {
			"idle": {"tex": HERO_IDLE, "frames": [0, 1, 2, 3], "fps": 6.0, "loop": true},
			"run": {"tex": HERO_RUN, "frames": [0, 1, 2, 3, 4, 5], "fps": 10.0, "loop": true},
			"jump": {"tex": HERO_JUMP, "frames": [0, 1], "fps": 8.0, "loop": false},
			"fall": {"tex": HERO_JUMP, "frames": [2, 3], "fps": 4.0, "loop": true},
			"dash": {"tex": HERO_CROUCH, "frames": [0], "fps": 8.0, "loop": true},
			"crouch": {"tex": HERO_CROUCH, "frames": [0], "fps": 6.0, "loop": true},
			"attack": {"tex": HERO_ATTACK, "frames": [0, 1, 2, 3, 4], "fps": 12.0, "loop": false,
				"axes": {0: Vector2(40, 59)},
				"events": {2: "melee_contact"}},
			"hurt": {"tex": HERO_HURT, "frames": [0], "fps": 8.0, "loop": false},
		},
	},
}

static func build(character := DEFAULT) -> SpriteFrames:
	var cfg: Dictionary = CHARACTERS[character]
	var cell: Vector2 = cfg.cell
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim in cfg.anims:
		var a: Dictionary = cfg.anims[anim]
		var tex: Texture = a.tex
		tex.flags &= ~Texture.FLAG_FILTER
		frames.add_animation(anim)
		frames.set_animation_speed(anim, a.fps)
		frames.set_animation_loop(anim, a.loop)
		for fi in a.frames:
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(fi * cell.x, 0, cell.x, cell.y)
			frames.add_frame(anim, atlas)
	return frames

# Per-frame axis data, {anim: {frame_idx: Vector2}} - MUGEN-style:
# the point in the cell (px from top-left) that lands on the sprite
# origin. Default axis is feet-bottom-center (cell_w/2, cell_h), the
# same convention MUGEN uses for standing frames.
# Table "axes" are defaults; anim_offsets.json (written by the
# anim_editor test scene) overrides them.
const OFFSETS_PATH := "res://assets/characters/anim_offsets.json"

static func anim_axes(character := DEFAULT, path := OFFSETS_PATH) -> Dictionary:
	var out := {}
	var cfg: Dictionary = CHARACTERS[character]
	for anim in cfg.anims:
		var a: Dictionary = cfg.anims[anim]
		if a.has("axes"):
			out[anim] = a.axes.duplicate()
	var f := File.new()
	if f.file_exists(path):
		f.open(path, File.READ)
		var parsed = parse_json(f.get_as_text())
		f.close()
		if typeof(parsed) == TYPE_DICTIONARY and parsed.has(character):
			for anim in parsed[character]:
				if not out.has(anim):
					out[anim] = {}
				for fi in parsed[character][anim]:
					var v: Array = parsed[character][anim][fi]
					out[anim][int(fi)] = Vector2(v[0], v[1])
	return out

static func anim_offs(character := DEFAULT, path := OFFSETS_PATH) -> Dictionary:
	var cell: Vector2 = CHARACTERS[character].cell
	var out := {}
	var axes: Dictionary = anim_axes(character, path)
	for anim in axes:
		out[anim] = {}
		for fi in axes[anim]:
			var axis: Vector2 = axes[anim][fi]
			out[anim][fi] = Vector2(cell.x / 2 - axis.x, cell.y - axis.y)
	return out

static func save_offsets(character: String, offs: Dictionary, path := OFFSETS_PATH) -> void:
	# offs are content deltas (editor nudges); the file stores axes:
	# delta d moves content right/down, so axis = center - d.
	var cell: Vector2 = CHARACTERS[character].cell
	var data := {}
	var f := File.new()
	if f.file_exists(path):
		f.open(path, File.READ)
		var parsed = parse_json(f.get_as_text())
		f.close()
		if typeof(parsed) == TYPE_DICTIONARY:
			data = parsed
	var entry := {}
	for anim in offs:
		var a := {}
		for fi in offs[anim]:
			var v: Vector2 = offs[anim][fi]
			if v != Vector2.ZERO:
				a[str(fi)] = [cell.x / 2 - v.x, cell.y - v.y]
		if not a.empty():
			entry[anim] = a
	data[character] = entry
	if f.open(path, File.WRITE) == OK:
		f.store_line(to_json(data))
		f.close()

# Frame-keyed events, {anim: {frame_idx: "method"}} - gameplay
# constants, deliberately table-only (never in anim_offsets.json,
# which is art data). Dispatched on AnimatedSprite.frame_changed.
static func anim_events(character := DEFAULT) -> Dictionary:
	var out := {}
	var cfg: Dictionary = CHARACTERS[character]
	for anim in cfg.anims:
		var a: Dictionary = cfg.anims[anim]
		if a.has("events"):
			out[anim] = a.events.duplicate()
	return out

static func char_meta(character := DEFAULT) -> Dictionary:
	return CHARACTERS[character]

static func cell_size(character := DEFAULT) -> Vector2:
	return CHARACTERS[character].cell

static func character_ids() -> Array:
	return CHARACTERS.keys()

# Loads character anim data from assets/characters/characters.json and
# builds SpriteFrames from uniform-cell strips.
# hunter: ansimuz "GothicVania Swamp" (public domain)
# hero: ansimuz "GothicVania Cemetery" (CC-BY-3.0)
# See docs/assets/manifest.md. Adding a character is a JSON row, no code.

const CHARACTERS_PATH := "res://assets/characters/characters.json"
const ASSET_BASE := "res://assets/characters/"
const DEFAULT := "hunter"

# Per-frame axis data, {anim: {frame_idx: Vector2}} - MUGEN-style:
# the point in the cell (px from top-left) that lands on the sprite
# origin. Default axis is feet-bottom-center (cell_w/2, cell_h), the
# same convention MUGEN uses for standing frames.
# Table "axes" are authoritative (generated into characters.json
# from characters.mse.json by mse-to-characters.sh). An optional
# anim_offsets.json (written by the legacy anim_editor test scene,
# slated for removal) overrides them if present.
const OFFSETS_PATH := "res://assets/characters/anim_offsets.json"

static func _data() -> Dictionary:
	var f := File.new()
	f.open(CHARACTERS_PATH, File.READ)
	var data: Dictionary = parse_json(f.get_as_text())
	f.close()
	for cid in data.characters:
		var cfg: Dictionary = data.characters[cid]
		cfg.cell = Vector2(cfg.cell[0], cfg.cell[1])
		if cfg.has("shot_offset"):
			cfg.shot_offset = Vector2(cfg.shot_offset[0], cfg.shot_offset[1])
		for anim in cfg.anims:
			var a: Dictionary = cfg.anims[anim]
			if a.has("axes"):
				var axes := {}
				for fi in a.axes:
					var v: Array = a.axes[fi]
					axes[int(fi)] = Vector2(v[0], v[1])
				a.axes = axes
			if a.has("events"):
				var events := {}
				for fi in a.events:
					events[int(fi)] = a.events[fi]
				a.events = events
	return data

static func build(character := DEFAULT) -> SpriteFrames:
	var cfg: Dictionary = _data().characters[character]
	var cell: Vector2 = cfg.cell
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim in cfg.anims:
		var a: Dictionary = cfg.anims[anim]
		var tex: Texture = load(ASSET_BASE + a.strip)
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

static func anim_axes(character := DEFAULT, path := OFFSETS_PATH) -> Dictionary:
	var out := {}
	var cfg: Dictionary = _data().characters[character]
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
	var cell: Vector2 = _data().characters[character].cell
	var out := {}
	var axes: Dictionary = anim_axes(character, path)
	for anim in axes:
		out[anim] = {}
		for fi in axes[anim]:
			var axis: Vector2 = axes[anim][fi]
			out[anim][fi] = Vector2(cell.x / 2 - axis.x, cell.y - axis.y)
	return out

# Frame-keyed events, {anim: {frame_idx: "method"}} - gameplay
# constants in characters.json, dispatched on frame_changed.
static func anim_events(character := DEFAULT, path := CHARACTERS_PATH) -> Dictionary:
	var out := {}
	var f := File.new()
	f.open(path, File.READ)
	var data: Dictionary = parse_json(f.get_as_text())
	f.close()
	var cfg: Dictionary = data.characters[character]
	for anim in cfg.anims:
		var a: Dictionary = cfg.anims[anim]
		if a.has("events"):
			var events := {}
			for fi in a.events:
				events[int(fi)] = a.events[fi]
			out[anim] = events
	return out

# Hit/hurt boxes, {anim: {"hit"|"hurt": {frame_idx|"default": Rect2}}}.
# The .air Clsn1/Clsn2 roles: "hit" = attack box, "hurt" = hittable
# body. Corners are character-origin relative (feet), +x toward
# facing, y up-negative. Character-level entries are defaults;
# anim-level entries override per frame or via their own "default".
static func anim_boxes(character := DEFAULT, path := CHARACTERS_PATH) -> Dictionary:
	var f := File.new()
	f.open(path, File.READ)
	var data: Dictionary = parse_json(f.get_as_text())
	f.close()
	var cfg: Dictionary = data.characters[character]
	var out := {}
	for anim in cfg.anims:
		var entry := {}
		for kind in ["hit", "hurt"]:
			var boxes := {}
			if cfg.has(kind):
				for fi in cfg[kind]:
					boxes[_box_key(fi)] = _rect2(cfg[kind][fi])
			var a: Dictionary = cfg.anims[anim]
			if a.has(kind):
				for fi in a[kind]:
					boxes[_box_key(fi)] = _rect2(a[kind][fi])
			if not boxes.empty():
				entry[kind] = boxes
		if not entry.empty():
			out[anim] = entry
	return out

static func _box_key(fi):
	return "default" if fi == "default" else int(fi)

static func _rect2(v: Array) -> Rect2:
	return Rect2(v[0], v[1], v[2] - v[0], v[3] - v[1])

static func char_meta(character := DEFAULT) -> Dictionary:
	return _data().characters[character]

static func cell_size(character := DEFAULT) -> Vector2:
	return _data().characters[character].cell

static func character_ids() -> Array:
	return _data().order

# Characters the player swap (V) may cycle through - enemies live in
# the same table but are AI-driven.
static func playable_ids() -> Array:
	var data := _data()
	var out := []
	for cid in data.order:
		if data.characters[cid].get("playable", false):
			out.append(cid)
	return out

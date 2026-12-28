# Builds the player's SpriteFrames from the sprite sheet.
# Sheet layout mirrors scripts/gen-player-assets.py — keep in sync.

const SHEET: Texture = preload("res://assets/characters/player_sheet.png")
const CELL := Vector2(24, 24)
const ANIMS := {
	"idle": {"row": 0, "count": 2, "fps": 2.0, "loop": true},
	"run": {"row": 1, "count": 4, "fps": 10.0, "loop": true},
	"jump": {"row": 2, "count": 2, "fps": 1.0, "loop": false},
	"dash": {"row": 3, "count": 2, "fps": 10.0, "loop": true},
	"attack": {"row": 4, "count": 2, "fps": 8.0, "loop": false},
}

static func build() -> SpriteFrames:
	SHEET.flags &= ~Texture.FLAG_FILTER
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim in ANIMS:
		var a: Dictionary = ANIMS[anim]
		frames.add_animation(anim)
		frames.set_animation_speed(anim, a.fps)
		frames.set_animation_loop(anim, a.loop)
		for col in a.count:
			var atlas := AtlasTexture.new()
			atlas.atlas = SHEET
			atlas.region = Rect2(col * CELL.x, a.row * CELL.y, CELL.x, CELL.y)
			frames.add_frame(anim, atlas)
	return frames

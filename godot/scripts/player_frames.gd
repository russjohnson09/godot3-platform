# Builds the player's SpriteFrames from the hunter strips.
# Assets: ansimuz "GothicVania Swamp" (CC0) - see docs/assets/manifest.md.
# Each strip is N x 62x54 frames; "frames" lists the cell indices used.

const CELL_W := 62
const CELL_H := 54
const IDLE: Texture = preload("res://assets/characters/hunter/idle.png")
const STAND: Texture = preload("res://assets/characters/hunter/stand.png")
const RUN: Texture = preload("res://assets/characters/hunter/run.png")
const JUMP: Texture = preload("res://assets/characters/hunter/jump.png")
const FALL: Texture = preload("res://assets/characters/hunter/fall.png")
const CROUCH: Texture = preload("res://assets/characters/hunter/crouch.png")
const CROUCH_SHOOT: Texture = preload("res://assets/characters/hunter/crouch-shoot.png")
const SHOOT: Texture = preload("res://assets/characters/hunter/shoot.png")
const HURT: Texture = preload("res://assets/characters/hunter/hurt.png")
const ANIMS := {
	"idle": {"tex": IDLE, "frames": [0, 1, 2, 3, 4, 5], "fps": 6.0, "loop": true},
	"stand": {"tex": STAND, "frames": [0], "fps": 1.0, "loop": false},
	"run": {"tex": RUN, "frames": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13], "fps": 14.0, "loop": true},
	"jump": {"tex": JUMP, "frames": [0, 1], "fps": 8.0, "loop": false},
	"fall": {"tex": FALL, "frames": [0, 1], "fps": 6.0, "loop": true},
	"dash": {"tex": CROUCH, "frames": [1, 2], "fps": 8.0, "loop": true},
	"crouch": {"tex": CROUCH, "frames": [0, 1, 2], "fps": 6.0, "loop": true},
	"crouch-shoot": {"tex": CROUCH_SHOOT, "frames": [0, 1, 2], "fps": 8.0, "loop": false},
	"attack": {"tex": SHOOT, "frames": [0, 1, 2], "fps": 12.0, "loop": false},
	"hurt": {"tex": HURT, "frames": [0, 1], "fps": 8.0, "loop": false},
}

static func build() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim in ANIMS:
		var a: Dictionary = ANIMS[anim]
		var tex: Texture = a.tex
		tex.flags &= ~Texture.FLAG_FILTER
		frames.add_animation(anim)
		frames.set_animation_speed(anim, a.fps)
		frames.set_animation_loop(anim, a.loop)
		for fi in a.frames:
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(fi * CELL_W, 0, CELL_W, CELL_H)
			frames.add_frame(anim, atlas)
	return frames

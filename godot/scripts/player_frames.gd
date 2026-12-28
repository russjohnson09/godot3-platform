# Builds the player's SpriteFrames from the trooper strips.
# Assets: drakzlin "Space soldier" (CC0) — see docs/assets/manifest.md.
# Each strip is N x 32x32 frames; "frames" lists the cell indices used.

const FRAME_SIZE := 32
const IDLE: Texture = preload("res://assets/characters/trooper/idle.png")
const WALK: Texture = preload("res://assets/characters/trooper/walk.png")
const RUN: Texture = preload("res://assets/characters/trooper/run.png")
const JUMP: Texture = preload("res://assets/characters/trooper/jump.png")
const CROUCH: Texture = preload("res://assets/characters/trooper/crouch.png")
const ATTACK: Texture = preload("res://assets/characters/trooper/attack.png")
const KILLED: Texture = preload("res://assets/characters/trooper/killed.png")
const ANIMS := {
	"idle": {"tex": IDLE, "frames": [0, 1, 2, 3], "fps": 4.0, "loop": true},
	"walk": {"tex": WALK, "frames": [0, 1, 2, 3, 4, 5, 6, 7], "fps": 10.0, "loop": true},
	"run": {"tex": RUN, "frames": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], "fps": 14.0, "loop": true},
	"jump": {"tex": JUMP, "frames": [2, 3, 4], "fps": 8.0, "loop": false},
	"fall": {"tex": JUMP, "frames": [5, 6, 7], "fps": 6.0, "loop": true},
	"dash": {"tex": CROUCH, "frames": [3, 4], "fps": 8.0, "loop": true},
	"attack": {"tex": ATTACK, "frames": [1, 2, 3, 4, 5, 6], "fps": 20.0, "loop": false},
	"killed": {"tex": KILLED, "frames": [0, 1, 2, 3], "fps": 8.0, "loop": false},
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
			atlas.region = Rect2(fi * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)
			frames.add_frame(anim, atlas)
	return frames

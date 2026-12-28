extends Reference

# Shared Pong rules - the single source both implementations mirror
# (rust/pong-sim/src/sim.rs constants must stay in sync by hand; the
# extension-sim's view layer only reads state so it doesn't need these).

const COURT := Vector2(240, 160)
const PADDLE_SIZE := Vector2(8, 18)
const PADDLE_X := Vector2(8, 224) # left/right, left-edge coords
const PADDLE_SPEED := 90.0
const PADDLE_SPEED_AI := 70.0 # below ball speed so the AI is beatable

const BALL_SIZE := 8.0
const BALL_SPEED := 90.0
const BALL_SPEED_MAX := 220.0
const BALL_SPEEDUP := 1.06 # per paddle hit, classic speed-up
const MAX_BOUNCE_ANGLE := 1.0472 # ~60 deg from horizontal

const SERVE_DELAY := 1.0
const WIN_SCORE := 11

# serve velocity for a given horizontal direction and vertical parity
static func serve_velocity(dir_x: float, parity: int) -> Vector2:
	var angle := PI / 4.0 * (1.0 if parity % 2 == 0 else -1.0)
	return Vector2(dir_x * BALL_SPEED * cos(angle), -BALL_SPEED * sin(angle))

# bounce velocity off a paddle given ball-center offset in [-1, 1]
static func paddle_bounce(offset: float, dir_x: float, speed: float) -> Vector2:
	offset = clamp(offset, -1.0, 1.0)
	var angle := offset * MAX_BOUNCE_ANGLE
	speed = min(speed * BALL_SPEEDUP, BALL_SPEED_MAX)
	return Vector2(dir_x * speed * cos(angle), speed * sin(angle))

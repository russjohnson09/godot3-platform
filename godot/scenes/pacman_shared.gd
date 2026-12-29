extends Object

# Shared Pac-Man rules - the single source both implementations mirror
# (rust/pacman-sim/src/sim.rs constants must stay in sync by hand; the
# extension-sim's view layer only reads state so it doesn't need these).

const COLS := 28
const ROWS := 31
const TILE := 8.0

# Tile codes returned by maze(x,y).
const T_EMPTY := 0
const T_WALL := 1
const T_DOT := 2
const T_ENERGIZER := 3
const T_DOOR := 4

# Input bits for step().
const IN_LEFT := 1
const IN_UP := 2
const IN_RIGHT := 4
const IN_DOWN := 8

# Event bits returned by step().
const EV_DOT := 1
const EV_ENERGIZER := 2
const EV_GHOST_EATEN := 4
const EV_FRUIT_SPAWN := 8
const EV_FRUIT_EATEN := 16
const EV_DEATH := 32
const EV_EXTRA_LIFE := 64
const EV_LEVEL_CLEAR := 128
const EV_GAME_OVER := 256

# Ghost states returned by ghost_state(i).
const G_HOUSE := 0
const G_LEAVING := 1
const G_ACTIVE := 2
const G_EYES := 3
const G_ENTERING := 4

# Global ghost modes returned by mode().
const M_SCATTER := 0
const M_CHASE := 1
const M_FRIGHT := 2

# Phases returned by phase().
const P_READY := 0
const P_PLAY := 1
const P_DYING := 2
const P_LEVEL_CLEAR := 3
const P_GAME_OVER := 4

# Directions (indexes into DIR_DXDY).
const DIR_LEFT := 0
const DIR_UP := 1
const DIR_RIGHT := 2
const DIR_DOWN := 3
const DIR_DXDY := [Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0), Vector2(0, 1)]
const DIR_FROM_BIT := {IN_LEFT: DIR_LEFT, IN_UP: DIR_UP, IN_RIGHT: DIR_RIGHT, IN_DOWN: DIR_DOWN}

# '#' wall, '.' dot, 'o' energizer, '-' ghost-house door, ' ' open.
# Verified identical to rust/pacman-sim/src/sim.rs MAZE (240 dots + 4
# energizers, taken from the arcade layout).
const MAZE := [
	"############################",
	"#............##............#",
	"#.####.#####.##.#####.####.#",
	"#o####.#####.##.#####.####o#",
	"#.####.#####.##.#####.####.#",
	"#..........................#",
	"#.####.##.########.##.####.#",
	"#.####.##.########.##.####.#",
	"#......##....##....##......#",
	"######.##### ## #####.######",
	"     #.##### ## #####.#     ",
	"     #.##          ##.#     ",
	"     #.## ###--### ##.#     ",
	"######.## #      # ##.######",
	"      .   #      #   .      ",
	"######.## #      # ##.######",
	"     #.## ######## ##.#     ",
	"     #.##          ##.#     ",
	"     #.## ######## ##.#     ",
	"######.## ######## ##.######",
	"#............##............#",
	"#.####.#####.##.#####.####.#",
	"#.####.#####.##.#####.####.#",
	"#o..##.......  .......##..o#",
	"###.##.##.########.##.##.###",
	"###.##.##.########.##.##.###",
	"#......##....##....##......#",
	"#.##########.##.##########.#",
	"#.##########.##.##########.#",
	"#..........................#",
	"############################",
]

# Ghosts may not choose UP while centered on these tiles.
const NO_UP_TILES := [Vector2(12, 14), Vector2(15, 14), Vector2(12, 26), Vector2(15, 26)]

const DOOR_X := 14.0 * TILE # lane between cols 13/14
const DOOR_Y := 11.0 * TILE + 4.0 # row 11 center, above the door
const HOUSE_Y := 14.0 * TILE + 4.0


# Byte in the pristine maze as a tile code; out-of-bounds is wall
# except the tunnel row, which is open.
static func base_cell(x: int, y: int) -> int:
	if x < 0 or x >= COLS or y < 0 or y >= ROWS:
		return T_EMPTY if y == 14 else T_WALL
	match MAZE[y][x]:
		"#":
			return T_WALL
		".":
			return T_DOT
		"o":
			return T_ENERGIZER
		"-":
			return T_DOOR
		_:
			return T_EMPTY


# Walls and the ghost-house door block all tile-based travel (house
# entry/exit is scripted, not tile-chosen).
static func is_solid_cell(c: int) -> bool:
	return c == T_WALL or c == T_DOOR


static func lane_center(p: float) -> float:
	return floor(p / TILE) * TILE + 4.0


# Next tile center along an axis in direction d (+1/-1).
static func next_axis_center(p: float, d: int) -> float:
	var c := lane_center(p)
	if d > 0:
		return c if p < c else c + TILE
	return c if p > c else c - TILE


# Next center point on the movement axis; the perpendicular axis snaps
# to its lane center. `dir` is a DIR_* index.
static func next_center(x: float, y: float, dir: int) -> Vector2:
	var d: Vector2 = DIR_DXDY[dir]
	return Vector2(
		lane_center(x) if d.x == 0 else next_axis_center(x, int(d.x)),
		lane_center(y) if d.y == 0 else next_axis_center(y, int(d.y)))


static func dir_reverse(dir: int) -> int:
	match dir:
		DIR_LEFT:
			return DIR_RIGHT
		DIR_RIGHT:
			return DIR_LEFT
		DIR_UP:
			return DIR_DOWN
		_:
			return DIR_UP

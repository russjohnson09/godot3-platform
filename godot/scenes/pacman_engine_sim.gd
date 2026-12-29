extends Reference

# Engine-pathfinding Pac-Man core. Same rules, maze, speeds, phase
# flow, and ghost target tiles as rust/pacman-sim/src/sim.rs (the
# up-direction targeting quirk included) — the ONLY difference is how
# a ghost picks its direction at a tile center: the arcade sim
# greedily minimizes straight-line distance to the target, while this
# core asks Godot's AStar2D for the real shortest path and follows
# it. See docs/pacman/engine-pathfinding.md.

const Shared := preload("res://scenes/pacman_shared.gd")

const SCHED_L1 := [420, 1200, 420, 1200, 300, 1200, 300, 2147483647]
const SCHED_L2 := [420, 1200, 420, 1200, 300, 1033 * 60, 1, 2147483647]
const SCHED_L5 := [300, 1200, 300, 1200, 300, 1037 * 60, 1, 2147483647]
const FRIGHT_SECS := [6, 5, 4, 3, 2, 5, 2, 2, 1, 5, 2, 1, 1, 3, 1, 1, 0, 1, 1, 0, 0]
const FRUIT_KIND := [0, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 6]
const FRUIT_POINTS := [100, 300, 500, 500, 700, 700, 1000, 1000, 2000, 2000, 3000, 3000, 5000]

const FULL_SPEED := 1.25 # px/frame at 60 Hz (arcade ~75.75 px/s)
const EYES_SPEED := 2.0
const COLLIDE_DIST2 := 64.0 # <8px between centers
const FRUIT_TTL := 600 # ROM fruit_reset_timer = 10.0s
# Death->respawn on hardware: 126f kill->move (anim ~90f + READY ~36f).
# Level entry holds ~118f while READY! displays.
const READY_FRAMES := 36
const LEVEL_READY_FRAMES := 120
const DYING_FRAMES := 90
const CLEAR_FRAMES := 150
const EAT_PAUSE_FRAMES := 55 # ghost-eaten freeze, measured on hardware
const TUNNEL_COST := 2.0 # tile-equivalents through the wrap edge
const TUNNEL_MOUTHS := [Vector2(0, 14), Vector2(27, 14)]

var _cells := []
var _astar := AStar2D.new()
var _pac := {"x": 0.0, "y": 0.0, "dir": Shared.DIR_LEFT, "wish": Shared.DIR_LEFT, "freeze": 0}
var _ghosts := []
var _mode := Shared.M_SCATTER
var _mode_idx := 0
var _mode_timer := 0
var _fright_timer := 0
var _ghost_chain := 0
var _dots_left := 0
var _dots_eaten_level := 0
var _dots_eaten_life := 0
var _dot_idle := 0
var _global_counter := 0
var _use_global := false
var _score := 0
var _lives := 2
var _level := 1
var _fruit_active := false
var _fruit_ttl := 0
var _phase := Shared.P_READY
var _phase_timer := 0
var _eat_pause := 0
# Energizer eaten this frame: fright takes effect after the collision
# check — on hardware a live ghost on the tile still kills that frame.
var _pending_fright := false
var _frame := 0
var _extra_given := false


func _init() -> void:
	_deal_level()


func reset() -> void:
	_score = 0
	_lives = 2
	_level = 1
	_extra_given = false
	_phase = Shared.P_READY
	_phase_timer = LEVEL_READY_FRAMES
	_frame = 0
	_deal_level()


# ---- FFI-mirror API (same names as rust/pacman-sim methods) ---------

func maze(x: int, y: int) -> int:
	return _cell(x, y)


func pac_x() -> float:
	return _pac.x


func pac_y() -> float:
	return _pac.y


func pac_dir() -> int:
	return _pac.dir


func ghost_x(i: int) -> float:
	return _ghosts[i].x


func ghost_y(i: int) -> float:
	return _ghosts[i].y


func ghost_dir(i: int) -> int:
	return _ghosts[i].dir


func ghost_state(i: int) -> int:
	return _ghosts[i].state


# Per-ghost fright flag (arcade tracks fright per ghost — a
# regenerated ghost re-emerges unfrightened and lethal mid-fright).
func ghost_frightened(i: int) -> int:
	return 1 if _ghosts[i].frightened else 0


func mode() -> int:
	return _mode


func fright_timer() -> int:
	return _fright_timer


func dots_left() -> int:
	return _dots_left


func score() -> int:
	return _score


func lives() -> int:
	return _lives


func level() -> int:
	return _level


func phase() -> int:
	return _phase


func fruit_x() -> float:
	return Shared.DOOR_X


func fruit_y() -> float:
	return 17.0 * Shared.TILE + 4.0


func fruit_kind() -> int:
	return _fruit_kind(_level) if _fruit_active else -1


# Ghost's current target tile center in sim pixels, for the debug
# overlay. -1 when in the house or frightened (no meaningful target).
func ghost_target_x(i: int) -> int:
	var t: Vector2 = _target_px(i)
	return int(t.x)


func ghost_target_y(i: int) -> int:
	var t: Vector2 = _target_px(i)
	return int(t.y)


func _target_px(i: int) -> Vector2:
	var g: Dictionary = _ghosts[i]
	if g.state == Shared.G_EYES:
		return Vector2(13 * Shared.TILE + 4, 11 * Shared.TILE + 4)
	if g.state != Shared.G_ACTIVE or g.frightened:
		return Vector2(-1, -1)
	var t: Vector2 = ghost_target(i)
	return t * Shared.TILE + Vector2(4, 4)


# Whether frightened ghosts render the white flash phase — 5 on/off
# flashes of 7 frames each at the end of fright (engine sim uses one
# flash count; the rust sim's is per-level).
func fright_flash() -> int:
	return 1 if _fright_timer > 0 and _fright_timer <= 5 * 14 \
		and int(_fright_timer / 7) % 2 == 0 else 0


# ---- internals ------------------------------------------------------

func _cell(x: int, y: int) -> int:
	if x < 0 or x >= Shared.COLS or y < 0 or y >= Shared.ROWS:
		return Shared.T_EMPTY if y == 14 else Shared.T_WALL
	return _cells[y * Shared.COLS + x]


func _is_solid(x: int, y: int) -> bool:
	return Shared.is_solid_cell(_cell(x, y))


func _fruit_kind(lvl: int) -> int:
	return FRUIT_KIND[int(clamp(lvl, 1, 13)) - 1]


func _schedule() -> Array:
	if _level == 1:
		return SCHED_L1
	if _level <= 4:
		return SCHED_L2
	return SCHED_L5


func _fright_secs() -> int:
	return FRIGHT_SECS[int(clamp(_level, 1, 21)) - 1]


# (pac, pac_fright, ghost, ghost_fright, tunnel) px/frame.
func _speeds() -> Array:
	var s: Array
	if _level == 1:
		s = [0.80, 0.90, 0.75, 0.50, 0.40]
	elif _level <= 4:
		s = [0.90, 0.95, 0.85, 0.55, 0.45]
	elif _level <= 20:
		s = [1.00, 1.00, 0.95, 0.60, 0.50]
	else:
		s = [0.90, 0.95, 0.95, 0.60, 0.50]
	for i in s.size():
		s[i] *= FULL_SPEED
	return s


func _deal_level() -> void:
	_cells.resize(Shared.COLS * Shared.ROWS)
	for y in Shared.ROWS:
		for x in Shared.COLS:
			_cells[y * Shared.COLS + x] = Shared.base_cell(x, y)
	_build_astar()
	_dots_left = 240 + 4
	_dots_eaten_level = 0
	_use_global = false
	_global_counter = 0
	_fruit_active = false
	_mode_idx = 0
	_mode = Shared.M_SCATTER
	_mode_timer = _schedule()[0]
	_fright_timer = 0
	_ghost_chain = 0
	_deal_positions()


func _deal_positions() -> void:
	_pac.x = Shared.DOOR_X
	_pac.y = 23.0 * Shared.TILE + 4.0
	_pac.dir = Shared.DIR_LEFT
	_pac.wish = Shared.DIR_LEFT
	_pac.freeze = 0
	_eat_pause = 0
	_pending_fright = false
	_dots_eaten_life = 0
	_dot_idle = 0
	var g := Shared
	_ghosts = [
		{"x": g.DOOR_X, "y": g.DOOR_Y, "dir": g.DIR_LEFT, "state": g.G_ACTIVE, "house_timer": 0, "frightened": false, "pending_reverse": false, "exit_right": false},
		{"x": g.DOOR_X, "y": g.HOUSE_Y, "dir": g.DIR_DOWN, "state": g.G_HOUSE, "house_timer": 0, "frightened": false, "pending_reverse": false, "exit_right": false},
		{"x": g.DOOR_X - 16.0, "y": g.HOUSE_Y, "dir": g.DIR_UP, "state": g.G_HOUSE, "house_timer": 0, "frightened": false, "pending_reverse": false, "exit_right": false},
		{"x": g.DOOR_X + 16.0, "y": g.HOUSE_Y, "dir": g.DIR_UP, "state": g.G_HOUSE, "house_timer": 0, "frightened": false, "pending_reverse": false, "exit_right": false},
	]


# AStar2D over the walkable tile graph: 4-connected, door solid, and
# the four no-up tiles lose their upward edge (arriving from above is
# still allowed). The wrap tunnel isn't a graph edge — a path that
# uses it is costed by hand in _astar_dir.
func _build_astar() -> void:
	_astar.clear()
	for y in Shared.ROWS:
		for x in Shared.COLS:
			if not Shared.is_solid_cell(_cell(x, y)):
				_astar.add_point(y * Shared.COLS + x, Vector2(x, y))
	for y in Shared.ROWS:
		for x in Shared.COLS:
			var id: int = y * Shared.COLS + x
			if not _astar.has_point(id):
				continue
			for d in [Shared.DIR_RIGHT, Shared.DIR_DOWN]:
				var delta: Vector2 = Shared.DIR_DXDY[d]
				var nid: int = (y + int(delta.y)) * Shared.COLS + x + int(delta.x)
				if _astar.has_point(nid):
					_astar.connect_points(id, nid, true)
	for t in Shared.NO_UP_TILES:
		var a := int(t.y) * Shared.COLS + int(t.x)
		var b := (int(t.y) - 1) * Shared.COLS + int(t.x)
		if _astar.has_point(a) and _astar.has_point(b):
			_astar.disconnect_points(a, b)
			_astar.connect_points(b, a, false) # keep down-entry only


# Advance one 60 Hz frame. Returns EV_* event bits.
func step(input: int) -> int:
	_frame += 1
	for bit in Shared.DIR_FROM_BIT:
		if input & bit:
			_pac.wish = Shared.DIR_FROM_BIT[bit]
	match _phase:
		Shared.P_READY:
			_phase_timer -= 1
			if _phase_timer <= 0:
				_phase = Shared.P_PLAY
			return 0
		Shared.P_DYING:
			_phase_timer -= 1
			if _phase_timer > 0:
				return 0
			if _lives < 0:
				_phase = Shared.P_GAME_OVER
				return Shared.EV_GAME_OVER
			_deal_positions()
			_phase = Shared.P_READY
			_phase_timer = READY_FRAMES
			return 0
		Shared.P_LEVEL_CLEAR:
			_phase_timer -= 1
			if _phase_timer <= 0:
				_level += 1
				_deal_level()
				_phase = Shared.P_READY
				_phase_timer = LEVEL_READY_FRAMES
			return 0
		Shared.P_GAME_OVER:
			return 0
		_:
			return _play()


func _play() -> int:
	# Ghost-eaten freeze (~55 frames on hardware): everything halts but
	# the collision check so chain-eats during the pause still land.
	if _eat_pause > 0:
		_eat_pause -= 1
		return _collide()
	var ev := 0
	_tick_modes()
	ev |= _move_pac()
	ev |= _tick_fruit()
	_move_ghosts()
	ev |= _collide()
	if _pending_fright:
		_pending_fright = false
		_enter_fright()
	if _dots_left == 0:
		_phase = Shared.P_LEVEL_CLEAR
		_phase_timer = CLEAR_FRAMES
		ev |= Shared.EV_LEVEL_CLEAR
	return ev


func _tick_modes() -> void:
	if _fright_timer > 0:
		_fright_timer -= 1
		if _fright_timer == 0:
			_mode = Shared.M_SCATTER if _mode_idx % 2 == 0 else Shared.M_CHASE
			_ghost_chain = 0
			for g in _ghosts:
				g.frightened = false
				# Fright-end is a mode change for house exit
				# direction, but does NOT force a reversal.
				if g.state == Shared.G_HOUSE or g.state == Shared.G_LEAVING \
						or g.state == Shared.G_ENTERING:
					g.exit_right = true
		return
	_mode_timer -= 1
	if _mode_timer <= 0 and _mode_idx < 7:
		_mode_idx += 1
		_mode_timer = _schedule()[_mode_idx]
		_mode = Shared.M_SCATTER if _mode_idx % 2 == 0 else Shared.M_CHASE
		# Mode switches queue a reversal; it fires at the next tile
		# entry (verified on hardware: ghosts keep heading to the tile
		# center, then flip).
		for g in _ghosts:
			if g.state == Shared.G_ACTIVE:
				g.pending_reverse = true
			elif g.state == Shared.G_HOUSE or g.state == Shared.G_LEAVING \
					or g.state == Shared.G_ENTERING:
				g.exit_right = true


func _enter_fright() -> void:
	# Even at 0s duration the arcade still signals a reversal.
	for g in _ghosts:
		if g.state == Shared.G_ACTIVE:
			g.pending_reverse = true
		elif g.state == Shared.G_HOUSE or g.state == Shared.G_LEAVING \
				or g.state == Shared.G_ENTERING:
			g.exit_right = true
	_ghost_chain = 0
	if _fright_secs() > 0:
		_mode = Shared.M_FRIGHT
		_fright_timer = _fright_secs() * 60
		# Energizers only affect bodied ghosts — eyes heading home are
		# unaffected and regenerate lethal while the timer still runs.
		for g in _ghosts:
			if g.state == Shared.G_ACTIVE or g.state == Shared.G_HOUSE \
					or g.state == Shared.G_LEAVING:
				g.frightened = true


func _tick_fruit() -> int:
	if _fruit_active:
		_fruit_ttl -= 1
		if _fruit_ttl <= 0:
			_fruit_active = false
		return 0
	if _dots_eaten_level == 70 or _dots_eaten_level == 170:
		_fruit_active = true
		_fruit_ttl = FRUIT_TTL
		return Shared.EV_FRUIT_SPAWN
	return 0


# ---- pac ------------------------------------------------------------

func _move_pac() -> int:
	if _pac.wish == Shared.dir_reverse(_pac.dir):
		_pac.dir = _pac.wish # arcade allows instant reversal
	if _pac.freeze > 0:
		_pac.freeze -= 1
		return 0
	var spd: float = _speeds()[1] if _mode == Shared.M_FRIGHT else _speeds()[0]
	# Already centered (e.g. blocked last frame): resolve the turn /
	# wall stop before moving so pac can't creep into a wall.
	if _pac.x == Shared.lane_center(_pac.x) and _pac.y == Shared.lane_center(_pac.y):
		var tx := int(_pac.x / Shared.TILE)
		var ty := int(_pac.y / Shared.TILE)
		if not _try_pac_turn(tx, ty):
			return _eat_here()
	var rem := spd
	while rem > 0.0:
		var c: Vector2 = Shared.next_center(_pac.x, _pac.y, _pac.dir)
		var d: float = max(abs(c.x - _pac.x), abs(c.y - _pac.y))
		if d > rem:
			var delta: Vector2 = Shared.DIR_DXDY[_pac.dir]
			_pac.x += delta.x * rem
			_pac.y += delta.y * rem
			break
		_pac.x = c.x
		_pac.y = c.y
		rem -= d
		if not _try_pac_turn(int(c.x / Shared.TILE), int(c.y / Shared.TILE)):
			break
	_wrap_x(_pac)
	return _eat_here()


func _try_pac_turn(tx: int, ty: int) -> bool:
	if _pac.wish != _pac.dir:
		var wd: Vector2 = Shared.DIR_DXDY[_pac.wish]
		if not _is_solid(tx + int(wd.x), ty + int(wd.y)):
			_pac.dir = _pac.wish
	var d: Vector2 = Shared.DIR_DXDY[_pac.dir]
	return not _is_solid(tx + int(d.x), ty + int(d.y))


func _eat_here() -> int:
	var tx := int(_pac.x / Shared.TILE)
	var ty := int(_pac.y / Shared.TILE)
	if tx < 0 or tx >= Shared.COLS or ty < 0 or ty >= Shared.ROWS:
		return 0
	var idx := ty * Shared.COLS + tx
	match _cells[idx]:
		Shared.T_DOT:
			_cells[idx] = Shared.T_EMPTY
			return Shared.EV_DOT | _eat_common(10, 1)
		Shared.T_ENERGIZER:
			_cells[idx] = Shared.T_EMPTY
			_pending_fright = true
			return Shared.EV_ENERGIZER | _eat_common(50, 3)
		_:
			if _fruit_active \
					and abs(_pac.x - fruit_x()) < 7.0 \
					and abs(_pac.y - fruit_y()) < 7.0:
				_fruit_active = false
				_score += FRUIT_POINTS[_fruit_kind(_level)]
				return Shared.EV_FRUIT_EATEN | _check_extra_life()
			return 0


func _eat_common(points: int, freeze: int) -> int:
	_dots_left -= 1
	_dots_eaten_level += 1
	_dots_eaten_life += 1
	_dot_idle = 0
	if _use_global:
		_global_counter += 1
	_score += points
	_pac.freeze = int(max(_pac.freeze, freeze))
	return _check_extra_life()


func _check_extra_life() -> int:
	if not _extra_given and _score >= 10000:
		_extra_given = true
		_lives += 1
		return Shared.EV_EXTRA_LIFE
	return 0


func _wrap_x(e: Dictionary) -> void:
	var w := Shared.COLS * 8.0
	if e.x < -4.0:
		e.x += w
	elif e.x > w + 4.0:
		e.x -= w


# ---- ghosts ---------------------------------------------------------

func _move_ghosts() -> void:
	# Shared idle-since-last-dot clock: force the lowest-index housed
	# ghost out when pac hasn't eaten for a while (4s L1, 3s L2-5,
	# 2s L6+ on hardware).
	_dot_idle += 1
	var idle_limit := 240
	if _level >= 6:
		idle_limit = 120
	elif _level >= 2:
		idle_limit = 180
	if _dot_idle >= idle_limit:
		for i in 4:
			if _ghosts[i].state == Shared.G_HOUSE:
				_ghosts[i].state = Shared.G_LEAVING
				break
		_dot_idle = 0
	for i in 4:
		var g: Dictionary = _ghosts[i]
		match g.state:
			Shared.G_HOUSE:
				_house_bounce(g, i)
			Shared.G_LEAVING:
				_leave_house(g)
			Shared.G_ENTERING:
				_enter_house(g)
			Shared.G_EYES:
				_travel_eyes(i)
			_:
				_travel_ghost(i)
		_wrap_x(g)


func _house_bounce(g: Dictionary, i: int) -> void:
	g.house_timer += 1
	var dy: float = Shared.DIR_DXDY[g.dir].y
	var ny: float = g.y + dy * 0.4
	if ny > Shared.HOUSE_Y + 4.0:
		g.dir = Shared.DIR_UP
		ny = Shared.HOUSE_Y + 4.0
	elif ny < Shared.HOUSE_Y - 4.0:
		g.dir = Shared.DIR_DOWN
		ny = Shared.HOUSE_Y - 4.0
	g.y = ny
	if _should_release(i):
		g.state = Shared.G_LEAVING


func _should_release(i: int) -> bool:
	if i == 0:
		return true # Blinky is never held in the house
	# Release is driven by the shared idle clock (_move_ghosts) and
	# the dot counters below -- not by time spent inside.
	if _use_global:
		return _global_counter >= [7, 17, 32][i - 1]
	var thresholds: Array = [0, 30, 60] if _level == 1 \
		else [0, 0, 50] if _level == 2 else [0, 0, 0]
	return _dots_eaten_life >= thresholds[i - 1]


func _leave_house(g: Dictionary) -> void:
	var step := FULL_SPEED * 0.5
	if abs(g.x - Shared.DOOR_X) > step:
		g.x += sign(Shared.DOOR_X - g.x) * step
	else:
		g.x = Shared.DOOR_X
		g.y -= step
		if g.y <= Shared.DOOR_Y:
			g.y = Shared.DOOR_Y
			g.state = Shared.G_ACTIVE
			g.dir = Shared.DIR_LEFT


func _enter_house(g: Dictionary) -> void:
	g.y += EYES_SPEED * 0.5
	if g.y >= Shared.HOUSE_Y:
		g.y = Shared.HOUSE_Y
		g.house_timer = 0
		g.dir = Shared.DIR_DOWN
		g.state = Shared.G_HOUSE


func _travel_eyes(i: int) -> void:
	if _travel_to(i, EYES_SPEED, 14, 11):
		_ghosts[i].x = Shared.DOOR_X
		_ghosts[i].state = Shared.G_ENTERING


func _travel_ghost(i: int) -> void:
	var s: Array = _speeds()
	var g: Dictionary = _ghosts[i]
	var tx := int(g.x / Shared.TILE)
	var ty := int(g.y / Shared.TILE)
	var in_tunnel: bool = ty == 14 and (tx < 6 or tx > 22)
	var spd: float = s[3] if g.frightened else s[2]
	if in_tunnel:
		spd = s[4]
	# Cruise Elroy: Blinky speeds up late in the level.
	if i == 0 and not g.frightened:
		if _dots_left <= 10:
			spd = s[2] * 1.15
		elif _dots_left <= 20:
			spd = s[2] * 1.075
	_travel_to(i, spd, -1, -1)


# Move ghost `i` `spd` px, deciding direction at each tile center.
# When (land_x, land_y) >= 0, returns true once centered on it.
func _travel_to(i: int, spd: float, land_x: int, land_y: int) -> bool:
	var rem := spd
	while rem > 0.0:
		var g: Dictionary = _ghosts[i]
		var c: Vector2 = Shared.next_center(g.x, g.y, g.dir)
		var d: float = max(abs(c.x - g.x), abs(c.y - g.y))
		if d > rem:
			var delta: Vector2 = Shared.DIR_DXDY[g.dir]
			g.x += delta.x * rem
			g.y += delta.y * rem
			return false
		g.x = c.x
		g.y = c.y
		rem -= d
		var tx := int(c.x / Shared.TILE)
		var ty := int(c.y / Shared.TILE)
		if land_x >= 0 and tx == land_x and ty == land_y:
			return true
		if g.pending_reverse:
			g.dir = Shared.dir_reverse(g.dir)
			g.pending_reverse = false
		else:
			g.dir = _choose_ghost_dir(i, tx, ty)
	return false


func _choose_ghost_dir(i: int, tx: int, ty: int) -> int:
	var g: Dictionary = _ghosts[i]
	if g.frightened and g.state != Shared.G_EYES:
		return _fright_dir(g, tx, ty)
	var target: Vector2 = ghost_target(i)
	var pick := _astar_dir(Vector2(tx, ty), target)
	if pick < 0:
		return Shared.dir_reverse(g.dir)
	return pick


# Deterministic pseudo-random turn among non-reverse open directions
# (same hash as the rust sim: stable for tests/replays, pseudo-random
# for players).
func _fright_dir(g: Dictionary, tx: int, ty: int) -> int:
	var options := []
	for d in 4:
		if d == Shared.dir_reverse(g.dir):
			continue
		var delta: Vector2 = Shared.DIR_DXDY[d]
		if _is_solid(tx + int(delta.x), ty + int(delta.y)):
			continue
		# No-up zones don't apply while frightened (ROM fright legality
		# check only tests wall/reverse).
		options.append(d)
	if options.empty():
		return Shared.dir_reverse(g.dir)
	var s := int((_frame * 2654435761 + _ghosts.find(g) * 7919 + tx * 31 + ty) & 0x7fffffff)
	s ^= (s << 13) & 0x7fffffff
	s ^= s >> 17
	s ^= (s << 5) & 0x7fffffff
	return options[s % options.size()]


# Shortest-path direction from `from` toward `to` over the tile graph,
# costing the wrap tunnel by hand since it isn't a graph edge.
# Returns -1 when already on the target tile.
func _astar_dir(from: Vector2, to: Vector2) -> int:
	var best: Array = _route(from, to)
	for m in TUNNEL_MOUTHS:
		var out: Vector2 = TUNNEL_MOUTHS[1 - TUNNEL_MOUTHS.find(m)]
		var leg1: Array = _route(from, m)
		var leg2: Array = _route(out, to)
		if leg1[1] < 0 and from != m:
			continue
		var cost: float = leg1[0] + TUNNEL_COST + leg2[0]
		if cost < best[0]:
			var dir: int = leg1[1]
			if dir < 0: # already at the mouth: dive into the tunnel
				dir = Shared.DIR_LEFT if m.x == 0 else Shared.DIR_RIGHT
			best = [cost, dir]
	return best[1]


# [hops, first DIR_*] for the AStar path between two tiles; targets
# outside the maze (scatter corners) snap to the closest graph point.
func _route(from: Vector2, to: Vector2) -> Array:
	var fid := _astar.get_closest_point(from)
	var tid := _astar.get_closest_point(to)
	if fid < 0 or tid < 0:
		return [INF, -1]
	var path := _astar.get_id_path(fid, tid)
	if path.size() < 2:
		return [0.0, -1]
	var d: Vector2 = _astar.get_point_position(path[1]) - _astar.get_point_position(path[0])
	var dir := Shared.DIR_RIGHT if d.x > 0 else Shared.DIR_LEFT if d.x < 0 \
		else Shared.DIR_DOWN if d.y > 0 else Shared.DIR_UP
	return [float(path.size() - 1), dir]


# Same target rules as the arcade sim — up-direction quirk included.
func ghost_target(i: int) -> Vector2:
	if _ghosts[i].state == Shared.G_EYES:
		return Vector2(14, 11)
	var ptx := int(_pac.x / Shared.TILE)
	var pty := int(_pac.y / Shared.TILE)
	var scatter: bool = _mode == Shared.M_SCATTER and not (i == 0 and _dots_left <= 20)
	if scatter:
		return [Vector2(25, 0), Vector2(2, 0), Vector2(27, 30), Vector2(0, 30)][i]
	var pd: Vector2 = Shared.DIR_DXDY[_pac.dir]
	match i:
		0:
			return Vector2(ptx, pty)
		1:
			# Arcade bug: UP also subtracts 4 on x.
			return Vector2(ptx - 4, pty - 4) if _pac.dir == Shared.DIR_UP \
				else Vector2(ptx + 4 * pd.x, pty + 4 * pd.y)
		2:
			var px := ptx - 2 if _pac.dir == Shared.DIR_UP else int(ptx + 2 * pd.x)
			var py := pty - 2 if _pac.dir == Shared.DIR_UP else int(pty + 2 * pd.y)
			var bx := int(_ghosts[0].x / Shared.TILE)
			var by := int(_ghosts[0].y / Shared.TILE)
			return Vector2(px * 2 - bx, py * 2 - by)
		_:
			var cx := int(_ghosts[3].x / Shared.TILE)
			var cy := int(_ghosts[3].y / Shared.TILE)
			var d2 := (cx - ptx) * (cx - ptx) + (cy - pty) * (cy - pty)
			return Vector2(ptx, pty) if d2 > 64 else Vector2(0, 30)


func _collide() -> int:
	var ev := 0
	for i in 4:
		var g: Dictionary = _ghosts[i]
		if g.state != Shared.G_ACTIVE:
			continue
		# Tile-occupancy collision: also reproduces the arcade's
		# simultaneous-swap pass-through behavior.
		if int(g.x / Shared.TILE) != int(_pac.x / Shared.TILE) \
			or int(g.y / Shared.TILE) != int(_pac.y / Shared.TILE):
			continue
		if g.frightened:
			# Becoming eyes drops mode-change bookkeeping and keeps the
			# current heading until the next decision.
			g.state = Shared.G_EYES
			g.frightened = false
			g.pending_reverse = false
			_score += 200 << int(min(_ghost_chain, 3))
			_ghost_chain += 1
			_eat_pause = EAT_PAUSE_FRAMES
			ev |= Shared.EV_GHOST_EATEN | _check_extra_life()
		else:
			_lives -= 1
			_use_global = true
			_global_counter = 0
			_phase = Shared.P_DYING
			_phase_timer = DYING_FRAMES
			ev |= Shared.EV_DEATH
			break
	return ev

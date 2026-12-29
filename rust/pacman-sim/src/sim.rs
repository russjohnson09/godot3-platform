//! Faithful Pac-Man arcade simulation core - engine-free, deterministic.
//!
//! Positions live in the arcade's logical pixel space: maze is 28x31
//! tiles of 8px each (224x248). One `step()` = one 60 Hz frame.
//!
//! Fidelity notes (per the standard arcade behavior references):
//! - Ghost targeting: Blinky chases the pac tile, Pinky aims 4 ahead,
//!   Inky doubles the Blinky->pivot vector, Clyde retreats inside 8.
//! - The famous targeting bug is preserved: when pac faces UP, the
//!   "ahead" vector also subtracts on x (Pinky's pivot becomes
//!   pac+(-4,-4), Inky's pac+(-2,-2)).
//! - Scatter/chase schedule per level; mode switches force reversal.
//! - Frightened mode pauses the schedule; junction turns are picked
//!   pseudo-randomly but deterministically (frame-seeded hash) so
//!   tests and replays are stable.
//! - Ghost house: personal dot counters (L1: 0/30/60), global counter
//!   (7/17/32) after a death, plus an inactivity release timer.
//! - No-up zones at (12/15, 14) and (12/15, 26); tunnel slowdown on
//!   row 14 outside cols 6..21; Cruise Elroy for Blinky.
//! - Fruit at 70 and 170 dots eaten, ~9.5s lifetime.

pub const COLS: i32 = 28;
pub const ROWS: i32 = 31;
pub const TILE: f32 = 8.0;

// Tile codes returned by `maze(x,y)`.
pub const T_EMPTY: i64 = 0;
pub const T_WALL: i64 = 1;
pub const T_DOT: i64 = 2;
pub const T_ENERGIZER: i64 = 3;
pub const T_DOOR: i64 = 4;

// Ghost states returned by `ghost_state(i)`.
pub const G_HOUSE: i64 = 0;
pub const G_LEAVING: i64 = 1;
pub const G_ACTIVE: i64 = 2;
pub const G_EYES: i64 = 3;
pub const G_ENTERING: i64 = 4;

// Global ghost modes returned by `mode()`.
pub const M_SCATTER: i64 = 0;
pub const M_CHASE: i64 = 1;
pub const M_FRIGHT: i64 = 2;

// Phases returned by `phase()`.
pub const P_READY: i64 = 0;
pub const P_PLAY: i64 = 1;
pub const P_DYING: i64 = 2;
pub const P_LEVEL_CLEAR: i64 = 3;
pub const P_GAME_OVER: i64 = 4;

// Event bits returned by `step()`.
pub const EV_DOT: i64 = 1;
pub const EV_ENERGIZER: i64 = 2;
pub const EV_GHOST_EATEN: i64 = 4;
pub const EV_FRUIT_SPAWN: i64 = 8;
pub const EV_FRUIT_EATEN: i64 = 16;
pub const EV_DEATH: i64 = 32;
pub const EV_EXTRA_LIFE: i64 = 64;
pub const EV_LEVEL_CLEAR: i64 = 128;
pub const EV_GAME_OVER: i64 = 256;

const MAZE: [&str; 31] = [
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
];

// Ghosts may not choose UP while centered on these tiles.
const NO_UP_TILES: [(i32, i32); 4] = [(12, 14), (15, 14), (12, 26), (15, 26)];

// Scatter/chase schedule in seconds; alternates scatter,chase. Last
// entry is chase forever.
const SCHED_L1: [i32; 8] = [7, 20, 7, 20, 5, 20, 5, i32::MAX];
const SCHED_L2: [i32; 8] = [7, 20, 7, 20, 5, 1033, 1, i32::MAX];
const SCHED_L5: [i32; 8] = [5, 20, 5, 20, 5, 1037, 1, i32::MAX];

// Frightened seconds per level (level 1..=21+, extras clamp).
const FRIGHT_SECS: [i32; 21] = [6, 5, 4, 3, 2, 5, 2, 2, 1, 5, 2, 1, 1, 3, 1, 1, 0, 1, 1, 0, 0];

// Fruit symbol index per level band (0=cherry, 1=strawberry,
// 2=orange, 3=apple, 4=melon, 5=galboss, 6=key). We only ship
// cherry + banana sprites; the view maps any kind>0 to banana.
const FRUIT_KIND: [i32; 13] = [0, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 6];
const FRUIT_POINTS: [i32; 13] =
    [100, 300, 500, 500, 700, 700, 1000, 1000, 2000, 2000, 3000, 3000, 5000];

const FULL_SPEED: f32 = 1.25; // px/frame at 60 Hz (arcade ~75.75 px/s)
const EYES_SPEED: f32 = 2.0;
const DOOR_X: f32 = 14.0 * TILE; // lane between cols 13/14
const DOOR_Y: f32 = 11.0 * TILE + 4.0; // row 11 center, above the door
const HOUSE_Y: f32 = 14.0 * TILE + 4.0;
const COLLIDE_DIST2: f32 = 64.0; // <8px between centers
const FRUIT_TTL: i32 = 570; // ~9.5s
const READY_FRAMES: i32 = 150;
const DYING_FRAMES: i32 = 150;
const CLEAR_FRAMES: i32 = 150;

#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Dir {
    Left = 0,
    Up = 1,
    Right = 2,
    Down = 3,
}

impl Dir {
    fn dxdy(self) -> (i32, i32) {
        match self {
            Dir::Left => (-1, 0),
            Dir::Up => (0, -1),
            Dir::Right => (1, 0),
            Dir::Down => (0, 1),
        }
    }
    fn reverse(self) -> Dir {
        match self {
            Dir::Left => Dir::Right,
            Dir::Right => Dir::Left,
            Dir::Up => Dir::Down,
            Dir::Down => Dir::Up,
        }
    }
    fn from_bit(bit: u32) -> Option<Dir> {
        match bit {
            1 => Some(Dir::Left),
            2 => Some(Dir::Up),
            4 => Some(Dir::Right),
            8 => Some(Dir::Down),
            _ => None,
        }
    }
}

#[derive(Clone, Copy)]
pub struct Ghost {
    pub x: f32,
    pub y: f32,
    pub dir: Dir,
    pub state: i64,
    pub house_timer: i32,
}

pub struct Sim {
    cells: [u8; (COLS * ROWS) as usize],
    pub pac_x: f32,
    pub pac_y: f32,
    pub pac_dir: Dir,
    wish_dir: Dir,
    freeze: i32,
    pub ghosts: [Ghost; 4],
    pub mode: i64,
    mode_idx: usize,
    mode_timer: i32,
    pub fright_timer: i32,
    ghost_chain: i32,
    pub dots_left: i32,
    pub dots_eaten_level: i32,
    pub dots_eaten_life: i32,
    pub global_counter: i32,
    pub use_global: bool,
    pub score: i32,
    pub lives: i32, // spare lives shown as icons (2 at start)
    pub level: i32,
    fruit_active: bool,
    fruit_ttl: i32,
    pub phase: i64,
    phase_timer: i32,
    frame: u32,
    extra_given: bool,
}

fn cell_index(x: i32, y: i32) -> usize {
    (y * COLS + x) as usize
}

fn fruit_kind(level: i32) -> i32 {
    FRUIT_KIND[(level.clamp(1, 13) - 1) as usize]
}

fn dist(x: f32, y: f32, tx: f32, ty: f32) -> f32 {
    (tx - x).abs().max((ty - y).abs())
}

/// Center of the lane `p` sits in.
fn lane_center(p: f32) -> f32 {
    (p / TILE).floor() * TILE + 4.0
}

/// Next tile center along an axis in direction `d` (+1/-1).
fn next_axis_center(p: f32, d: i32) -> f32 {
    let c = lane_center(p);
    if d > 0 {
        if p < c {
            c
        } else {
            c + TILE
        }
    } else if p > c {
        c
    } else {
        c - TILE
    }
}

impl Sim {
    pub fn new() -> Sim {
        let mut sim = Sim {
            cells: [0; (COLS * ROWS) as usize],
            pac_x: 0.0,
            pac_y: 0.0,
            pac_dir: Dir::Left,
            wish_dir: Dir::Left,
            freeze: 0,
            ghosts: [Ghost { x: 0.0, y: 0.0, dir: Dir::Left, state: G_HOUSE, house_timer: 0 }; 4],
            mode: M_SCATTER,
            mode_idx: 0,
            mode_timer: 0,
            fright_timer: 0,
            ghost_chain: 0,
            dots_left: 0,
            dots_eaten_level: 0,
            dots_eaten_life: 0,
            global_counter: 0,
            use_global: false,
            score: 0,
            lives: 2,
            level: 1,
            fruit_active: false,
            fruit_ttl: 0,
            phase: P_READY,
            phase_timer: READY_FRAMES,
            frame: 0,
            extra_given: false,
        };
        sim.deal_level();
        sim
    }

    fn schedule(&self) -> &'static [i32; 8] {
        match self.level {
            1 => &SCHED_L1,
            2..=4 => &SCHED_L2,
            _ => &SCHED_L5,
        }
    }

    fn fright_secs(&self) -> i32 {
        FRIGHT_SECS[(self.level.clamp(1, 21) - 1) as usize]
    }

    /// (pac, pac_fright, ghost, ghost_fright, tunnel) px/frame.
    fn speeds(&self) -> (f32, f32, f32, f32, f32) {
        let (p, pf, g, gf, t) = match self.level {
            1 => (0.80, 0.90, 0.75, 0.50, 0.40),
            2..=4 => (0.90, 0.95, 0.85, 0.55, 0.45),
            5..=20 => (1.00, 1.00, 0.95, 0.60, 0.50),
            _ => (0.90, 0.95, 0.95, 0.60, 0.50),
        };
        (p * FULL_SPEED, pf * FULL_SPEED, g * FULL_SPEED, gf * FULL_SPEED, t * FULL_SPEED)
    }

    fn deal_level(&mut self) {
        for y in 0..ROWS {
            for x in 0..COLS {
                self.cells[cell_index(x, y)] = base_cell(x, y);
            }
        }
        self.dots_left = 240 + 4;
        self.dots_eaten_level = 0;
        self.use_global = false;
        self.global_counter = 0;
        self.fruit_active = false;
        self.mode_idx = 0;
        self.mode = M_SCATTER;
        self.mode_timer = self.schedule()[0] * 60;
        self.fright_timer = 0;
        self.ghost_chain = 0;
        self.deal_positions();
    }

    fn deal_positions(&mut self) {
        self.pac_x = DOOR_X;
        self.pac_y = 23.0 * TILE + 4.0;
        self.pac_dir = Dir::Left;
        self.wish_dir = Dir::Left;
        self.freeze = 0;
        self.dots_eaten_life = 0;
        let g = |x: f32, y: f32, dir: Dir, state: i64| Ghost {
            x,
            y,
            dir,
            state,
            house_timer: 0,
        };
        self.ghosts = [
            g(DOOR_X, DOOR_Y, Dir::Left, G_ACTIVE),  // Blinky
            g(DOOR_X, HOUSE_Y, Dir::Down, G_HOUSE),  // Pinky
            g(DOOR_X - 16.0, HOUSE_Y, Dir::Up, G_HOUSE), // Inky
            g(DOOR_X + 16.0, HOUSE_Y, Dir::Up, G_HOUSE), // Clyde
        ];
    }

    /// Tile code for the view: T_WALL/T_DOT/T_ENERGIZER/T_DOOR/T_EMPTY.
    /// Eaten dots return T_EMPTY.
    pub fn maze(&self, x: i32, y: i32) -> i64 {
        match self.raw_cell(x, y) {
            b'#' => T_WALL,
            b'.' => T_DOT,
            b'o' => T_ENERGIZER,
            b'-' => T_DOOR,
            _ => T_EMPTY,
        }
    }

    /// Current (mutated) cell byte; out-of-bounds is wall except the
    /// tunnel row, which is open.
    fn raw_cell(&self, x: i32, y: i32) -> u8 {
        if x < 0 || x >= COLS || y < 0 || y >= ROWS {
            return if y == 14 { b' ' } else { b'#' };
        }
        self.cells[cell_index(x, y)]
    }

    /// Walls and the ghost-house door block all tile-based travel
    /// (house entry/exit is scripted, not tile-chosen).
    fn is_solid(&self, x: i32, y: i32) -> bool {
        let c = self.raw_cell(x, y);
        c == b'#' || c == b'-'
    }

    pub fn fruit_x(&self) -> f32 {
        DOOR_X
    }
    pub fn fruit_y(&self) -> f32 {
        17.0 * TILE + 4.0
    }
    pub fn fruit_kind(&self) -> i64 {
        if self.fruit_active {
            fruit_kind(self.level) as i64
        } else {
            -1
        }
    }
    pub fn pac_dir_i(&self) -> i64 {
        self.pac_dir as i64
    }
    pub fn ghost_dir_i(&self, i: usize) -> i64 {
        self.ghosts[i].dir as i64
    }

    /// Advance one 60 Hz frame. `input` bits 1/2/4/8 = L/U/R/D queued
    /// turns. Returns EV_* event bits fired this frame.
    pub fn step(&mut self, input: u32) -> i64 {
        self.frame += 1;
        for bit in [1u32, 2, 4, 8] {
            if input & bit != 0 {
                if let Some(d) = Dir::from_bit(bit) {
                    self.wish_dir = d;
                }
            }
        }
        match self.phase {
            P_READY => {
                self.phase_timer -= 1;
                if self.phase_timer <= 0 {
                    self.phase = P_PLAY;
                }
                0
            }
            P_DYING => {
                self.phase_timer -= 1;
                if self.phase_timer > 0 {
                    0
                } else if self.lives < 0 {
                    self.phase = P_GAME_OVER;
                    EV_GAME_OVER
                } else {
                    self.deal_positions();
                    self.phase = P_READY;
                    self.phase_timer = READY_FRAMES;
                    0
                }
            }
            P_LEVEL_CLEAR => {
                self.phase_timer -= 1;
                if self.phase_timer <= 0 {
                    self.level += 1;
                    self.deal_level();
                    self.phase = P_READY;
                    self.phase_timer = READY_FRAMES;
                }
                0
            }
            P_GAME_OVER => 0,
            _ => self.play(),
        }
    }

    fn play(&mut self) -> i64 {
        let mut ev = 0i64;
        self.tick_modes();
        ev |= self.move_pac();
        self.tick_fruit(&mut ev);
        self.move_ghosts();
        ev |= self.collide();
        if self.dots_left == 0 {
            self.phase = P_LEVEL_CLEAR;
            self.phase_timer = CLEAR_FRAMES;
            ev |= EV_LEVEL_CLEAR;
        }
        ev
    }

    pub fn tick_modes(&mut self) {
        if self.fright_timer > 0 {
            self.fright_timer -= 1;
            if self.fright_timer == 0 {
                self.mode = if self.mode_idx % 2 == 0 { M_SCATTER } else { M_CHASE };
                self.ghost_chain = 0;
            }
            return;
        }
        self.mode_timer -= 1;
        if self.mode_timer <= 0 && self.mode_idx < 7 {
            self.mode_idx += 1;
            self.mode_timer = self.schedule()[self.mode_idx].min(i32::MAX / 60) * 60;
            self.mode = if self.mode_idx % 2 == 0 { M_SCATTER } else { M_CHASE };
            // Mode switches force every active ghost to reverse.
            for g in self.ghosts.iter_mut() {
                if g.state == G_ACTIVE {
                    g.dir = g.dir.reverse();
                }
            }
        }
    }

    fn enter_fright(&mut self) {
        // Even at 0s duration the arcade still forces a reversal.
        for g in self.ghosts.iter_mut() {
            if g.state == G_ACTIVE {
                g.dir = g.dir.reverse();
            }
        }
        self.ghost_chain = 0;
        if self.fright_secs() > 0 {
            self.mode = M_FRIGHT;
            self.fright_timer = self.fright_secs() * 60;
        }
    }

    fn tick_fruit(&mut self, ev: &mut i64) {
        if self.fruit_active {
            self.fruit_ttl -= 1;
            if self.fruit_ttl <= 0 {
                self.fruit_active = false;
            }
            return;
        }
        if self.dots_eaten_level == 70 || self.dots_eaten_level == 170 {
            self.fruit_active = true;
            self.fruit_ttl = FRUIT_TTL;
            *ev |= EV_FRUIT_SPAWN;
        }
    }

    // ---- pac -----------------------------------------------------------

    fn move_pac(&mut self) -> i64 {
        if self.wish_dir == self.pac_dir.reverse() {
            // Arcade allows instant reversal.
            self.pac_dir = self.wish_dir;
        }
        if self.freeze > 0 {
            self.freeze -= 1;
            return 0;
        }
        let (pac_spd, pac_fright, _, _, _) = self.speeds();
        let spd = if self.mode == M_FRIGHT { pac_fright } else { pac_spd };
        // Already centered (e.g. blocked last frame): resolve the turn
        // / wall stop before moving so pac can't creep into a wall.
        if self.pac_x == lane_center(self.pac_x) && self.pac_y == lane_center(self.pac_y) {
            let tx = (self.pac_x / TILE).floor() as i32;
            let ty = (self.pac_y / TILE).floor() as i32;
            if !self.try_pac_turn(tx, ty) {
                return self.eat_here();
            }
        }
        let mut rem = spd;
        while rem > 0.0 {
            let (cx, cy) = self.next_center(self.pac_x, self.pac_y, self.pac_dir);
            let d = dist(self.pac_x, self.pac_y, cx, cy);
            if d > rem {
                let (dx, dy) = self.pac_dir.dxdy();
                self.pac_x += dx as f32 * rem;
                self.pac_y += dy as f32 * rem;
                break;
            }
            self.pac_x = cx;
            self.pac_y = cy;
            rem -= d;
            let tx = (cx / TILE).floor() as i32;
            let ty = (cy / TILE).floor() as i32;
            if !self.try_pac_turn(tx, ty) {
                break; // facing a wall: stop at the center
            }
        }
        self.wrap_x_pac();
        self.eat_here()
    }

    /// Next center point on the movement axis; perpendicular axis
    /// snaps to its lane center.
    fn next_center(&self, x: f32, y: f32, dir: Dir) -> (f32, f32) {
        let (dx, dy) = dir.dxdy();
        (
            if dx == 0 { lane_center(x) } else { next_axis_center(x, dx) },
            if dy == 0 { lane_center(y) } else { next_axis_center(y, dy) },
        )
    }

    /// At a tile center: apply the queued turn if open, then report
    /// whether pac can keep moving in its facing direction.
    fn try_pac_turn(&mut self, tx: i32, ty: i32) -> bool {
        if self.wish_dir != self.pac_dir {
            let (dx, dy) = self.wish_dir.dxdy();
            if !self.is_solid(tx + dx, ty + dy) {
                self.pac_dir = self.wish_dir;
            }
        }
        let (dx, dy) = self.pac_dir.dxdy();
        !self.is_solid(tx + dx, ty + dy)
    }

    fn eat_here(&mut self) -> i64 {
        let tx = (self.pac_x / TILE).floor() as i32;
        let ty = (self.pac_y / TILE).floor() as i32;
        if tx < 0 || tx >= COLS || ty < 0 || ty >= ROWS {
            return 0;
        }
        let idx = cell_index(tx, ty);
        match self.cells[idx] {
            b'.' => {
                self.cells[idx] = b' ';
                EV_DOT | self.eat_common(10, 1)
            }
            b'o' => {
                self.cells[idx] = b' ';
                self.enter_fright();
                EV_ENERGIZER | self.eat_common(50, 3)
            }
            _ => {
                if self.fruit_active
                    && (self.pac_x - self.fruit_x()).abs() < 7.0
                    && (self.pac_y - self.fruit_y()).abs() < 7.0
                {
                    self.fruit_active = false;
                    self.score += FRUIT_POINTS[fruit_kind(self.level) as usize];
                    EV_FRUIT_EATEN | self.check_extra_life()
                } else {
                    0
                }
            }
        }
    }

    fn eat_common(&mut self, points: i32, freeze: i32) -> i64 {
        self.dots_left -= 1;
        self.dots_eaten_level += 1;
        self.dots_eaten_life += 1;
        if self.use_global {
            self.global_counter += 1;
        }
        self.score += points;
        self.freeze = self.freeze.max(freeze);
        self.check_extra_life()
    }

    fn check_extra_life(&mut self) -> i64 {
        if !self.extra_given && self.score >= 10000 {
            self.extra_given = true;
            self.lives += 1;
            EV_EXTRA_LIFE
        } else {
            0
        }
    }

    fn wrap_x_pac(&mut self) {
        let w = (COLS * 8) as f32;
        if self.pac_x < -4.0 {
            self.pac_x += w;
        } else if self.pac_x > w + 4.0 {
            self.pac_x -= w;
        }
    }

    // ---- ghosts ---------------------------------------------------------

    fn move_ghosts(&mut self) {
        for i in 0..4 {
            match self.ghosts[i].state {
                G_HOUSE => self.house_bounce(i),
                G_LEAVING => self.leave_house(i),
                G_ENTERING => self.enter_house(i),
                G_EYES => self.travel_eyes(i),
                _ => self.travel_ghost(i),
            }
            let g = &mut self.ghosts[i];
            let w = (COLS * 8) as f32;
            if g.x < -4.0 {
                g.x += w;
            } else if g.x > w + 4.0 {
                g.x -= w;
            }
        }
    }

    fn house_bounce(&mut self, i: usize) {
        let g = &mut self.ghosts[i];
        g.house_timer += 1;
        let (_, dy) = g.dir.dxdy();
        let mut ny = g.y + dy as f32 * 0.4;
        if ny > HOUSE_Y + 4.0 {
            g.dir = Dir::Up;
            ny = HOUSE_Y + 4.0;
        } else if ny < HOUSE_Y - 4.0 {
            g.dir = Dir::Down;
            ny = HOUSE_Y - 4.0;
        }
        g.y = ny;
        let release = self.should_release(i);
        if release {
            self.ghosts[i].state = G_LEAVING;
        }
    }

    fn should_release(&self, i: usize) -> bool {
        if i == 0 {
            return true; // Blinky is never held in the house
        }
        let limit = if self.level >= 5 { 180 } else { 240 };
        if self.ghosts[i].house_timer > limit {
            return true;
        }
        if self.use_global {
            return self.global_counter >= [7, 17, 32][i - 1];
        }
        let thresholds: [i32; 3] = match self.level {
            1 => [0, 30, 60],
            2 => [0, 0, 50],
            _ => [0, 0, 0],
        };
        self.dots_eaten_life >= thresholds[i - 1]
    }

    fn leave_house(&mut self, i: usize) {
        let g = &mut self.ghosts[i];
        let step = FULL_SPEED * 0.5;
        if (g.x - DOOR_X).abs() > step {
            g.x += (DOOR_X - g.x).signum() * step;
        } else {
            g.x = DOOR_X;
            g.y -= step;
            if g.y <= DOOR_Y {
                g.y = DOOR_Y;
                g.state = G_ACTIVE;
                g.dir = Dir::Left;
            }
        }
    }

    fn enter_house(&mut self, i: usize) {
        let g = &mut self.ghosts[i];
        g.y += EYES_SPEED * 0.5;
        if g.y >= HOUSE_Y {
            g.y = HOUSE_Y;
            g.house_timer = 0;
            g.dir = Dir::Down;
            g.state = G_HOUSE;
        }
    }

    fn travel_eyes(&mut self, i: usize) {
        if self.travel_to(i, EYES_SPEED, 14, 11) {
            let g = &mut self.ghosts[i];
            g.x = DOOR_X;
            g.state = G_ENTERING;
        }
    }

    fn travel_ghost(&mut self, i: usize) {
        let (_, _, g_spd, gf_spd, t_spd) = self.speeds();
        let g = self.ghosts[i];
        let tx = (g.x / TILE).floor() as i32;
        let ty = (g.y / TILE).floor() as i32;
        let in_tunnel = ty == 14 && (tx < 6 || tx > 21);
        let mut spd = if self.mode == M_FRIGHT { gf_spd } else { g_spd };
        if in_tunnel {
            spd = t_spd;
        }
        // Cruise Elroy: Blinky speeds up late in the level.
        if i == 0 && self.mode != M_FRIGHT {
            if self.dots_left <= 10 {
                spd = g_spd * 1.15;
            } else if self.dots_left <= 20 {
                spd = g_spd * 1.075;
            }
        }
        self.travel_to(i, spd, -1, -1);
    }

    /// Move ghost `i` `spd` px, deciding direction at each tile center.
    /// When (land_x, land_y) >= 0, returns true once centered on it.
    fn travel_to(&mut self, i: usize, spd: f32, land_x: i32, land_y: i32) -> bool {
        let mut rem = spd;
        while rem > 0.0 {
            let g = self.ghosts[i];
            let (cx, cy) = self.next_center(g.x, g.y, g.dir);
            let d = dist(g.x, g.y, cx, cy);
            if d > rem {
                let (dx, dy) = g.dir.dxdy();
                self.ghosts[i].x += dx as f32 * rem;
                self.ghosts[i].y += dy as f32 * rem;
                return false;
            }
            self.ghosts[i].x = cx;
            self.ghosts[i].y = cy;
            rem -= d;
            let tx = (cx / TILE).floor() as i32;
            let ty = (cy / TILE).floor() as i32;
            if land_x >= 0 && tx == land_x && ty == land_y {
                return true;
            }
            self.ghosts[i].dir = self.choose_ghost_dir(i, tx, ty);
        }
        false
    }

    pub fn choose_ghost_dir(&self, i: usize, tx: i32, ty: i32) -> Dir {
        let g = self.ghosts[i];
        let frightened = self.mode == M_FRIGHT && g.state != G_EYES;
        let mut options: Vec<Dir> = Vec::with_capacity(4);
        for d in [Dir::Left, Dir::Up, Dir::Right, Dir::Down] {
            if d == g.dir.reverse() {
                continue;
            }
            let (dx, dy) = d.dxdy();
            if self.is_solid(tx + dx, ty + dy) {
                continue;
            }
            if d == Dir::Up && NO_UP_TILES.contains(&(tx, ty)) {
                continue;
            }
            options.push(d);
        }
        if options.is_empty() {
            return g.dir.reverse();
        }
        if frightened {
            // Deterministic hash of frame+ghost+position - stable for
            // tests/replays, pseudo-random for players.
            let mut s = self.frame
                .wrapping_mul(2_654_435_761)
                .wrapping_add(i as u32 * 7919)
                .wrapping_add((tx * 31 + ty) as u32);
            s ^= s << 13;
            s ^= s >> 17;
            s ^= s << 5;
            return options[(s % options.len() as u32) as usize];
        }
        let target = self.ghost_target(i);
        let mut pick = options[0];
        let mut best_d2 = i32::MAX;
        for d in options {
            let (dx, dy) = d.dxdy();
            let ex = tx + dx - target.0;
            let ey = ty + dy - target.1;
            let d2 = ex * ex + ey * ey;
            if d2 < best_d2 {
                best_d2 = d2;
                pick = d;
            }
        }
        pick
    }

    pub fn ghost_target(&self, i: usize) -> (i32, i32) {
        if self.ghosts[i].state == G_EYES {
            return (14, 11);
        }
        let ptx = (self.pac_x / TILE).floor() as i32;
        let pty = (self.pac_y / TILE).floor() as i32;
        let scatter = self.mode == M_SCATTER && !(i == 0 && self.dots_left <= 20);
        if scatter {
            return [(25, 0), (2, 0), (27, 30), (0, 30)][i];
        }
        let (dx, dy) = self.pac_dir.dxdy();
        match i {
            0 => (ptx, pty),
            1 => {
                // Arcade bug: UP also subtracts 4 on x.
                if self.pac_dir == Dir::Up {
                    (ptx - 4, pty - 4)
                } else {
                    (ptx + 4 * dx, pty + 4 * dy)
                }
            }
            2 => {
                let (px, py) = if self.pac_dir == Dir::Up {
                    (ptx - 2, pty - 2)
                } else {
                    (ptx + 2 * dx, pty + 2 * dy)
                };
                let bx = (self.ghosts[0].x / TILE).floor() as i32;
                let by = (self.ghosts[0].y / TILE).floor() as i32;
                (px * 2 - bx, py * 2 - by)
            }
            _ => {
                let cx = (self.ghosts[3].x / TILE).floor() as i32;
                let cy = (self.ghosts[3].y / TILE).floor() as i32;
                let d2 = (cx - ptx) * (cx - ptx) + (cy - pty) * (cy - pty);
                if d2 > 64 {
                    (ptx, pty)
                } else {
                    (0, 30)
                }
            }
        }
    }

    fn collide(&mut self) -> i64 {
        let mut ev = 0i64;
        for i in 0..4 {
            let g = self.ghosts[i];
            if g.state != G_ACTIVE {
                continue;
            }
            let dx = g.x - self.pac_x;
            let dy = g.y - self.pac_y;
            if dx * dx + dy * dy >= COLLIDE_DIST2 {
                continue;
            }
            if self.mode == M_FRIGHT {
                self.ghosts[i].state = G_EYES;
                let chain = self.ghost_chain.min(3);
                self.score += 200 << chain;
                self.ghost_chain += 1;
                ev |= EV_GHOST_EATEN | self.check_extra_life();
            } else {
                self.lives -= 1;
                self.use_global = true;
                self.global_counter = 0;
                self.phase = P_DYING;
                self.phase_timer = DYING_FRAMES;
                ev |= EV_DEATH;
                break;
            }
        }
        ev
    }
}

/// Byte in the pristine maze (walls, dots, door).
fn base_cell(x: i32, y: i32) -> u8 {
    if x < 0 || x >= COLS || y < 0 || y >= ROWS {
        return if y == 14 { b' ' } else { b'#' };
    }
    MAZE[y as usize].as_bytes()[x as usize]
}

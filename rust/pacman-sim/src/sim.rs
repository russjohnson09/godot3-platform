//! Faithful Pac-Man arcade simulation core - engine-free, deterministic.
//!
//! Positions are integer pixels in the arcade's logical space: 28x31
//! tiles of 8px each (224x248). One `step()` = one frame (arcade ~60.61
//! fps; we step at 60 Hz, a uniform ~1% slow with all relative speeds
//! preserved).
//!
//! Fidelity model (per the Pac-Man Dossier + the arcade rules tables
//! extracted from the ROM):
//! - Movement is the ROM's own mechanism: each actor advances a
//!   rotating 32-bit pattern once per frame; a set bit = move 2px.
//!   Speed % = ones/20 (20 ones = 100% = 1.25 px/frame). Positions are
//!   therefore always even pixels.
//! - Ghosts decide one tile ahead: on entering a tile they commit the
//!   exit of the NEXT tile (walls + reverse excluded, up>left>down>
//!   right tie-break). Mode-change reversals are queued and applied on
//!   the next tile entry - never instant.
//! - Collision is tile occupancy: pac dies/eats iff his center tile ==
//!   the ghost's center tile (reproduces the pass-through bug).
//! - Pac cornering: pre/post-turn windows (3px/4px, asymmetric) with
//!   diagonal movement until the new lane's centerline is reached.
//! - Ghost targeting: Blinky -> pac tile, Pinky 4 ahead, Inky doubles
//!   the Blinky->pivot vector, Clyde retreats inside 8 tiles; the
//!   up-direction target overflow bug is preserved.
//! - Ghost house: one personal dot counter active at a time
//!   (Pinky>Inky>Clyde), counters keep value on release; global counter
//!   (7/17/32 equality checks vs ghosts inside, Clyde-inside-at-32 to
//!   deactivate) after a death; shared idle-since-last-dot timer.
//! - No-up tiles (12,11),(15,11),(12,23),(15,23) apply in chase/scatter
//!   only - ignored while frightened, eyes exempt.
//! - House exit: ghosts veer left; right if a mode change occurred
//!   while they were inside.
//! - Frightened turns replay the ROM's own direction stream
//!   (`fright_seq`): routine 0x2A23's n=(n*5+1)&0x1FFF index into the
//!   low ROM — one value per frightened ghost per tile entry.

use crate::fright_seq::FRIGHT_SEQ;

pub const COLS: i32 = 28;
pub const ROWS: i32 = 31;
pub const TILE: f32 = 8.0;
const TILE_I: i32 = 8;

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

// Tiles where ghosts may not choose UP in chase/scatter (frightened
// mode ignores them; eyes are exempt). Verified against the ROM
// metadata: ghost_deny_up=12,14;15,14;12,26;15,26 on the 36-row
// playfield grid = these maze rows.
const NO_UP_TILES: [(i32, i32); 4] = [(12, 11), (15, 11), (12, 23), (15, 23)];

// Scatter/chase schedule in 60 Hz frames; alternates scatter,chase.
// ROM phase thresholds (frames at 60.61 Hz) converted to durations:
// L1 [7,20,7,20,5,20,5]; L2-4 S4 is a single frame; L5+ scatter 5s.
// Wave durations in frames (L1 verified frame-exact on hardware).
// The L2+ wave-7 scatter lasts exactly ONE frame on hardware - the
// famous single-tick scatter before permanent chase.
const SCHED_L1: [i32; 8] = [420, 1200, 420, 1200, 300, 1200, 300, i32::MAX];
const SCHED_L2: [i32; 8] = [420, 1200, 420, 1200, 300, 1033 * 60, 1, i32::MAX];
const SCHED_L5: [i32; 8] = [300, 1200, 300, 1200, 300, 1037 * 60, 1, i32::MAX];

// Frightened seconds per level (level 1..=21+, extras clamp). From
// ROM frightened_timer_ticks at 120 Hz.
const FRIGHT_SECS: [i32; 21] = [6, 5, 4, 3, 2, 5, 2, 2, 1, 5, 2, 1, 1, 3, 1, 1, 0, 1, 0, 0, 0];

// White flashes at fright end, per level (0 = no fright).
const FRIGHT_FLASHES: [i32; 21] = [5, 5, 5, 5, 5, 5, 5, 5, 3, 5, 5, 3, 3, 5, 3, 3, 0, 3, 0, 0, 0];

// Personal dot limits (Pinky,Inky,Clyde) per level band. From ROM
// personal_dot_groups.
const DOT_LIMITS_L1: [i32; 3] = [0, 30, 60];
const DOT_LIMITS_L2: [i32; 3] = [0, 0, 50];
const DOT_LIMITS_L3: [i32; 3] = [0, 0, 0];

// Cruise Elroy dots-left thresholds per level (elroy1, elroy2), from
// ROM elroy_dot_groups indexed by difficulty_entries.
const ELROY_DOTS: [[i32; 2]; 8] = [
    [20, 10],
    [30, 15],
    [40, 20],
    [50, 25],
    [60, 30],
    [80, 40],
    [100, 50],
    [120, 60],
];
fn elroy_dots(level: i32) -> [i32; 2] {
    let idx = match level {
        1 => 0,
        2 => 1,
        3..=5 => 2,
        6..=8 => 3,
        9..=11 => 4,
        12..=14 => 5,
        15..=18 => 6,
        _ => 7,
    };
    ELROY_DOTS[idx]
}

// ROM move-pattern groups: rotating 32-bit masks consumed MSB-first,
// two ticks per frame; a set bit = one 1px move. Columns:
// [pac, pac_fright, elroy2, elroy1, ghost, ghost_fright, tunnel].
// Groups 0-2 are used by attract/other modes; gameplay uses 3-6.
const MOVE_GROUPS: [[u32; 7]; 7] = [
    [0x552a552a, 0x55555555, 0x552a552a, 0x524aa594, 0x25252525, 0x22222222, 0x01010101],
    [0x524aa594, 0xaa2a5555, 0x552a552a, 0x524aa594, 0x92242549, 0x48242291, 0x01010101],
    [0x552a552a, 0x55555555, 0xaa2a5555, 0x552a552a, 0x524aa594, 0x48242291, 0x21444408],
    [0x55555555, 0xd56ad56a, 0xaa6a55d5, 0x55555555, 0xaa2a5555, 0x92249224, 0x22222222],
    [0xd56ad56a, 0xd65aadb5, 0xd65aadb5, 0xd56ad56a, 0xaa6a55d5, 0x92242549, 0x48242291],
    [0x6d6d6d6d, 0x6d6d6d6d, 0xb66d6ddb, 0x6d6d6d6d, 0xd65aadb5, 0x25252525, 0x92249224],
    [0xd56ad56a, 0xd56ad56a, 0xb66d6ddb, 0x6d6d6d6d, 0xd65aadb5, 0x48242291, 0x92249224],
];
const PAT_PAC: usize = 0;
const PAT_PAC_FRIGHT: usize = 1;
const PAT_ELR2: usize = 2;
const PAT_ELR1: usize = 3;
const PAT_GHOST: usize = 4;
const PAT_GHOST_FRIGHT: usize = 5;
const PAT_TUNNEL: usize = 6;

fn move_group(level: i32) -> usize {
    match level {
        1 => 3,
        2..=4 => 4,
        5..=20 => 5,
        _ => 6,
    }
}

/// Advance a pattern register one bit (MSB first, rotating); true =
/// move this frame.
fn pat_advance(cur: &mut u32) -> bool {
    let mv = *cur & 0x8000_0000 != 0;
    *cur = cur.rotate_left(1);
    mv
}

// Fruit symbol index per level band (0=cherry, 1=strawberry,
// 2=orange, 3=apple, 4=melon, 5=galboss, 6=key). We only ship
// cherry + banana sprites; the view maps any kind>0 to banana.
const FRUIT_KIND: [i32; 13] = [0, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 6];
const FRUIT_POINTS: [i32; 13] =
    [100, 300, 500, 500, 700, 700, 1000, 1000, 2000, 2000, 3000, 3000, 5000];

const STEP: i32 = 1; // px moved per set pattern bit (2 bits per frame)
const DOOR_X: i32 = 112; // lane between cols 13/14
const YARD_Y: i32 = 11 * TILE_I + 4; // corridor lane in front of the door
const HOUSE_Y: i32 = 14 * TILE_I + 4; // interior bob line
const FRUIT_TTL: i32 = 600; // 10s (ROM fruit_reset_timer = 10.0s)
// Death->respawn measured on hardware: kill -> +10f positions re-dealt
// -> ~116f frozen -> pac moves (126f total). Level entry deals then
// holds ~118f while READY! displays.
const READY_FRAMES: i32 = 36;
const LEVEL_READY_FRAMES: i32 = 120;
const DYING_FRAMES: i32 = 90;
const CLEAR_FRAMES: i32 = 150;
// All actors freeze while the ghost-eaten score displays; restarts
// per eat. Measured on hardware (MAME): ~55 frames per eat.
const EAT_PAUSE_FRAMES: i32 = 55;
// Idle-since-last-dot force-release: 4s L1, 3s L2-5, 2s L6+
// (ROM release_timer_frames = 240,180,120 frames at 60.61 fps).
const IDLE_RELEASE_L1: i32 = 240;
const IDLE_RELEASE_L2: i32 = 180;
const IDLE_RELEASE_L6: i32 = 120;
// Fright flash half-period from the ROM constant (14 ticks at
// 120 Hz = 7 frames at 60 Hz).
const FLASH_HALF_FRAMES: i32 = 14 / 2;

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
    /// Next direction when rotating clockwise (up->right->down->left).
    fn cw(self) -> Dir {
        match self {
            Dir::Up => Dir::Right,
            Dir::Right => Dir::Down,
            Dir::Down => Dir::Left,
            Dir::Left => Dir::Up,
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
    /// ROM fright direction index -> Dir. The hardware table at
    /// 0x32FF orders indices as up, right, down, left.
    fn from_fright_idx(v: u8) -> Dir {
        match v {
            0 => Dir::Up,
            1 => Dir::Right,
            2 => Dir::Down,
            _ => Dir::Left,
        }
    }
}

#[derive(Clone, Copy)]
pub struct Ghost {
    pub x: i32,
    pub y: i32,
    pub dir: Dir,
    /// Committed direction to apply when next entering a tile.
    pub next_dir: Dir,
    /// Mode-change reversal queued; applied on next tile entry.
    pub pending_reverse: bool,
    /// A mode change happened while inside; exit veering right.
    pub exit_right: bool,
    pub state: i64,
    /// Per-ghost fright flag (the arcade tracks this per ghost, not
    /// globally): set by an energizer on every bodied ghost, cleared
    /// when the ghost is eaten or the fright timer expires. A
    /// regenerated ghost re-emerges unfrightened and lethal while the
    /// fright timer still runs.
    pub frightened: bool,
    /// Pattern rotation state: normal, fright, tunnel, elroy1, elroy2.
    pat: [u32; 5],
    /// Personal dot counter (ghosts 1-3); counts only while active.
    pub dot_counter: i32,
}

pub struct Sim {
    cells: [u8; (COLS * ROWS) as usize],
    pub pac_x: i32,
    pub pac_y: i32,
    pub pac_dir: Dir,
    wish_dir: Dir,
    freeze: i32,
    /// Some(dir) while cutting a corner diagonally onto `dir`'s lane.
    corner: Option<Dir>,
    pac_pat: [u32; 2], // normal, fright
    pub ghosts: [Ghost; 4],
    pub mode: i64,
    mode_idx: usize,
    pub mode_timer: i32,
    pub fright_timer: i32,
    ghost_chain: i32,
    pub dots_left: i32,
    pub dots_eaten_level: i32,
    pub global_counter: i32,
    pub use_global: bool,
    /// Frames since pac last ate a dot (shared house release timer).
    dot_idle: i32,
    pub score: i32,
    pub lives: i32, // spare lives shown as icons (2 at start)
    pub level: i32,
    fruit_active: bool,
    fruit_ttl: i32,
    pub phase: i64,
    phase_timer: i32,
    /// Ghost-eaten score display: freezes every actor and the
    /// mode/fright timers (measured ~55 frames per eat on hardware).
    eat_pause: i32,
    frame: u32,
    extra_given: bool,
    /// Index into FRIGHT_SEQ — the arcade's ROM-derived direction
    /// stream (routine 0x2A23: n=(n*5+1)&0x1FFF, value=ROM[n]&3).
    /// Advances once per frightened ghost tile-entry; reset each
    /// level and each life like the arcade's 0x4DC9 counter.
    fright_i: u16,
    /// Energizer eaten this frame: fright takes effect after the
    /// collision check (a live ghost on the tile still kills).
    pending_fright: bool,
}

fn cell_index(x: i32, y: i32) -> usize {
    (y * COLS + x) as usize
}

fn fruit_kind(level: i32) -> i32 {
    FRUIT_KIND[(level.clamp(1, 13) - 1) as usize]
}

/// Tile index of a pixel coordinate (arithmetic shift floors
/// negatives correctly).
fn tile_of(px: i32) -> i32 {
    px >> 3
}

fn lane_center(px: i32) -> i32 {
    tile_of(px) * TILE_I + 4
}

impl Sim {
    pub fn new() -> Sim {
        let mut sim = Sim {
            cells: [0; (COLS * ROWS) as usize],
            pac_x: 0,
            pac_y: 0,
            eat_pause: 0,
            pac_dir: Dir::Left,
            wish_dir: Dir::Left,
            freeze: 0,
            corner: None,
            pac_pat: [0; 2],
            ghosts: [Ghost {
                x: 0,
                y: 0,
                dir: Dir::Left,
                next_dir: Dir::Left,
                pending_reverse: false,
                exit_right: false,
                state: G_HOUSE,
                frightened: false,
                pat: [0; 5],
                dot_counter: 0,
            }; 4],
            mode: M_SCATTER,
            mode_idx: 0,
            mode_timer: 0,
            fright_timer: 0,
            ghost_chain: 0,
            dots_left: 0,
            dots_eaten_level: 0,
            global_counter: 0,
            use_global: false,
            dot_idle: 0,
            score: 0,
            lives: 2,
            level: 1,
            fruit_active: false,
            fruit_ttl: 0,
            phase: P_READY,
            phase_timer: LEVEL_READY_FRAMES,
            frame: 0,
            extra_given: false,
            fright_i: 0,
            pending_fright: false,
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

    fn fright_flashes(&self) -> i32 {
        FRIGHT_FLASHES[(self.level.clamp(1, 21) - 1) as usize]
    }

    fn idle_release(&self) -> i32 {
        // Dossier: pac must keep eating or a ghost is forced out --
        // 4s on level 1, 3s on levels 2-5, 2s on level 6+.
        if self.level >= 6 {
            IDLE_RELEASE_L6
        } else if self.level >= 2 {
            IDLE_RELEASE_L2
        } else {
            IDLE_RELEASE_L1
        }
    }

    fn dot_limits(&self) -> [i32; 3] {
        match self.level {
            1 => DOT_LIMITS_L1,
            2 => DOT_LIMITS_L2,
            _ => DOT_LIMITS_L3,
        }
    }

    /// Reset the move-pattern registers for this level (fresh ROM
    /// group each level; patterns restart each life).
    fn reset_patterns(&mut self) {
        let g = MOVE_GROUPS[move_group(self.level)];
        self.pac_pat = [g[PAT_PAC], g[PAT_PAC_FRIGHT]];
        for ghost in self.ghosts.iter_mut() {
            ghost.pat = [
                g[PAT_GHOST],
                g[PAT_GHOST_FRIGHT],
                g[PAT_TUNNEL],
                g[PAT_ELR1],
                g[PAT_ELR2],
            ];
        }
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
        self.mode_timer = self.schedule()[0];
        self.fright_timer = 0;
        self.ghost_chain = 0;
        self.dot_idle = 0;
        self.fright_i = 0;
        for g in self.ghosts.iter_mut() {
            g.dot_counter = 0; // personal counters reset per level
        }
        self.deal_positions();
    }

    fn deal_positions(&mut self) {
        self.pac_x = DOOR_X;
        self.pac_y = 23 * TILE_I + 4;
        self.eat_pause = 0;
        self.pac_dir = Dir::Left;
        self.wish_dir = Dir::Left;
        self.freeze = 0;
        self.corner = None;
        self.dot_idle = 0;
        self.fright_i = 0;
        self.pending_fright = false;
        // Schedule resets to wave 1 on every life lost.
        self.mode_idx = 0;
        self.mode = M_SCATTER;
        self.mode_timer = self.schedule()[0];
        self.fright_timer = 0;
        self.ghost_chain = 0;
        let g = |x: i32, y: i32, dir: Dir, state: i64, counter: i32| Ghost {
            x,
            y,
            dir,
            next_dir: dir,
            pending_reverse: false,
            exit_right: false,
            state,
            frightened: false,
            pat: [0; 5],
            dot_counter: counter,
        };
        let keep = [self.ghosts[1].dot_counter, self.ghosts[2].dot_counter, self.ghosts[3].dot_counter];
        self.ghosts = [
            g(DOOR_X, YARD_Y, Dir::Left, G_ACTIVE, 0),        // Blinky
            g(DOOR_X, HOUSE_Y, Dir::Down, G_HOUSE, keep[0]),  // Pinky
            g(DOOR_X - 20, HOUSE_Y, Dir::Up, G_HOUSE, keep[1]), // Inky (x=92)
            g(DOOR_X + 12, HOUSE_Y, Dir::Up, G_HOUSE, keep[2]), // Clyde (x=124)
        ];
        self.reset_patterns();
        // Prime Blinky's first committed direction.
        let (dx, dy) = self.ghosts[0].dir.dxdy();
        let (tx, ty) = (tile_of(self.ghosts[0].x) + dx, tile_of(self.ghosts[0].y) + dy);
        let next = self.choose_ghost_dir(0, tx, ty);
        self.ghosts[0].next_dir = next;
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

    /// Walls and the ghost-house door block tile-based travel (house
    /// entry/exit is scripted). The ' ' interior is open on paper but
    /// sealed by walls/door - unreachable for tile movement.
    fn is_solid(&self, x: i32, y: i32) -> bool {
        let c = self.raw_cell(x, y);
        c == b'#' || c == b'-'
    }

    fn solid_px(&self, px: i32, py: i32) -> bool {
        self.is_solid(tile_of(px), tile_of(py))
    }

    pub fn fruit_x(&self) -> i32 {
        DOOR_X
    }
    pub fn fruit_y(&self) -> i32 {
        17 * TILE_I + 4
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
    /// Committed direction applied at the next tile entry (the
    /// look-ahead pick); for the debug overlay.
    pub fn ghost_next_dir_i(&self, i: usize) -> i64 {
        self.ghosts[i].next_dir as i64
    }
    /// Ghost's current target tile in pixels (for the debug overlay);
    /// -1 while in the house/leaving (no target) or frightened.
    pub fn ghost_target_px(&self, i: usize) -> (i32, i32) {
        let g = &self.ghosts[i];
        if g.state == G_EYES {
            return (13 * TILE_I + 4, YARD_Y);
        }
        if g.state != G_ACTIVE || g.frightened {
            return (-1, -1);
        }
        let (tx, ty) = self.ghost_target(i);
        (tx * TILE_I + 4, ty * TILE_I + 4)
    }
    /// Whether frightened ghosts should render the white flash phase:
    /// the last `flashes` full on/off cycles of the fright period.
    pub fn fright_flash_on(&self) -> bool {
        let window = self.fright_flashes() * (2 * FLASH_HALF_FRAMES);
        self.fright_timer > 0
            && self.fright_timer <= window
            && (self.fright_timer / FLASH_HALF_FRAMES) % 2 == 0
    }

    /// Advance one frame. `input` bits 1/2/4/8 = L/U/R/D queued turns.
    /// Returns EV_* event bits fired this frame.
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
                    self.phase_timer = LEVEL_READY_FRAMES;
                }
                0
            }
            P_GAME_OVER => 0,
            _ => self.play(),
        }
    }

    fn play(&mut self) -> i64 {
        // Ghost-eaten freeze: everything halts but the collision check,
        // so a frightened ghost sharing pac's tile is still eaten (and
        // restarts the pause).
        if self.eat_pause > 0 {
            self.eat_pause -= 1;
            return self.collide();
        }
        let mut ev = 0i64;
        self.tick_modes();
        ev |= self.move_pac();
        self.tick_fruit(&mut ev);
        self.tick_house();
        self.move_ghosts();
        ev |= self.collide();
        if self.pending_fright {
            self.pending_fright = false;
            self.enter_fright();
        }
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
                for g in self.ghosts.iter_mut() {
                    g.frightened = false;
                }
                // Fright-end is a mode change for house exit
                // direction, but does NOT force a reversal.
                self.flag_exit_right();
            }
            return;
        }
        self.mode_timer -= 1;
        if self.mode_timer <= 0 && self.mode_idx < 7 {
            self.mode_idx += 1;
            self.mode_timer = self.schedule()[self.mode_idx];
            self.mode = if self.mode_idx % 2 == 0 { M_SCATTER } else { M_CHASE };
            self.signal_mode_change(true);
        }
    }

    /// Queue reversal on active ghosts and flag housed ghosts to exit
    /// right-ward. `reverse` distinguishes forced reversals (mode wave
    /// changes and fright entry) from the fright-expiry transition.
    fn signal_mode_change(&mut self, reverse: bool) {
        for g in self.ghosts.iter_mut() {
            match g.state {
                G_ACTIVE => {
                    if reverse {
                        g.pending_reverse = true;
                    }
                }
                G_HOUSE | G_LEAVING | G_ENTERING => g.exit_right = true,
                _ => {}
            }
        }
    }

    fn flag_exit_right(&mut self) {
        for g in self.ghosts.iter_mut() {
            if g.state == G_HOUSE || g.state == G_LEAVING || g.state == G_ENTERING {
                g.exit_right = true;
            }
        }
    }

    fn enter_fright(&mut self) {
        // Even at 0s duration the arcade still signals a reversal.
        self.signal_mode_change(true);
        self.ghost_chain = 0;
        if self.fright_secs() > 0 {
            self.mode = M_FRIGHT;
            self.fright_timer = self.fright_secs() * 60;
            // Energizers only affect bodied ghosts - a ghost already
            // disembodied (eyes heading home) is unaffected and
            // regenerates lethal, even if the timer is still running.
            for g in self.ghosts.iter_mut() {
                if g.state == G_ACTIVE || g.state == G_HOUSE || g.state == G_LEAVING {
                    g.frightened = true;
                }
            }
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
        // Instant reversal any time (cancels a corner in progress).
        if self.wish_dir == self.pac_dir.reverse() {
            self.pac_dir = self.wish_dir;
            self.corner = None;
        }
        if self.freeze > 0 {
            self.freeze -= 1;
            return 0;
        }
        let mut ev = 0i64;
        let idx = if self.mode == M_FRIGHT { PAT_PAC_FRIGHT } else { PAT_PAC };
        for _ in 0..2 {
            if pat_advance(&mut self.pac_pat[idx]) {
                if self.corner.is_none() {
                    self.try_corner();
                }
                ev |= self.pac_move_step();
            }
        }
        self.wrap_pac();
        ev
    }

    /// One pattern-bit move: diagonal while cornering, else a 1px
    /// step in the facing direction (blocked by wall tiles).
    fn pac_move_step(&mut self) -> i64 {
        if let Some(wd) = self.corner {
            let (wx, wy) = wd.dxdy();
            // Per move: 1px in the new direction + 1px along the old
            // axis toward the new lane's centerline.
            if wx != 0 {
                let c = lane_center(self.pac_y);
                self.pac_x += wx * STEP;
                self.pac_y += (c - self.pac_y).clamp(-STEP, STEP);
                if self.pac_y == c {
                    self.pac_dir = wd;
                    self.corner = None;
                }
            } else {
                let c = lane_center(self.pac_x);
                self.pac_y += wy * STEP;
                self.pac_x += (c - self.pac_x).clamp(-STEP, STEP);
                if self.pac_x == c {
                    self.pac_dir = wd;
                    self.corner = None;
                }
            }
        } else {
            let (dx, dy) = self.pac_dir.dxdy();
            let (nx, ny) = (self.pac_x + dx * STEP, self.pac_y + dy * STEP);
            if !self.solid_px(nx, ny) {
                self.pac_x = nx;
                self.pac_y = ny;
            }
        }
        self.pac_arrive()
    }

    /// Enter the cornering diagonal if pac is within the asymmetric
    /// pre/post-turn window and the wish corridor is open.
    fn try_corner(&mut self) {
        if self.wish_dir == self.pac_dir || self.wish_dir == self.pac_dir.reverse() {
            return;
        }
        let (dx, dy) = self.pac_dir.dxdy();
        let axis = if dx != 0 { self.pac_x } else { self.pac_y };
        let c = lane_center(axis);
        // Approaching from left/top (moving +): pre 3px, post 4px.
        // From right/bottom (moving -): pre 4px, post 3px.
        let (pre, post) = if dx + dy > 0 { (3, 4) } else { (4, 3) };
        let ahead = (c - axis) * (dx + dy);
        // A stopped pac turns whenever the side lane is open - the
        // window only gates turns while moving. Without this, pac
        // pinned at c-4 (a left/up wall face) sits outside the post
        // window and can never turn.
        let blocked = self.solid_px(self.pac_x + dx * STEP, self.pac_y + dy * STEP);
        if !blocked
            && !(ahead > 0 && ahead <= pre || ahead <= 0 && -ahead <= post)
        {
            return;
        }
        // The turn lane runs through the tile holding center `c`.
        let (wx, wy) = self.wish_dir.dxdy();
        let (ttx, tty) = if dx != 0 {
            (tile_of(c), tile_of(self.pac_y))
        } else {
            (tile_of(self.pac_x), tile_of(c))
        };
        if self.is_solid(ttx + wx, tty + wy) {
            return;
        }
        self.corner = Some(self.wish_dir);
    }

    /// Eat whatever the occupied tile holds, plus the fruit.
    fn pac_arrive(&mut self) -> i64 {
        let tx = tile_of(self.pac_x);
        let ty = tile_of(self.pac_y);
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
                // Fright applies AFTER this frame's collision check:
                // on hardware a live ghost sharing the energizer tile
                // still kills pac that frame (the fright then shows
                // during the death animation).
                self.pending_fright = true;
                EV_ENERGIZER | self.eat_common(50, 3)
            }
            _ => {
                if self.fruit_active && tx == tile_of(self.fruit_x()) && ty == tile_of(self.fruit_y())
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
        self.dot_idle = 0;
        self.score += points;
        self.freeze = self.freeze.max(freeze);
        if self.use_global {
            self.global_counter += 1;
            // Equality-at-count-time against ghosts actually inside.
            match self.global_counter {
                7 if self.ghosts[1].state == G_HOUSE => self.release_house(1),
                17 if self.ghosts[2].state == G_HOUSE => self.release_house(2),
                32 if self.ghosts[3].state == G_HOUSE => {
                    self.release_house(3);
                    self.use_global = false;
                }
                _ => {}
            }
        } else if let Some(i) = self.preferred_counter_ghost() {
            // Only the single active counter increments.
            self.ghosts[i].dot_counter += 1;
        }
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

    fn wrap_pac(&mut self) {
        let w = COLS * TILE_I;
        if self.pac_x < -8 {
            self.pac_x += w + 8;
        } else if self.pac_x > w + 7 {
            self.pac_x -= w + 8;
        }
    }

    // ---- ghosts ---------------------------------------------------------

    /// Lowest-index ghost waiting inside the house (idle-timer
    /// releases pick from all four: a returned eyes Blinky gets out
    /// the same way).
    fn preferred_house_ghost(&self) -> Option<usize> {
        (0..=3).find(|&i| self.ghosts[i].state == G_HOUSE)
    }

    /// Lowest-index of Pinky>Inky>Clyde waiting inside - the single
    /// active personal dot counter (Blinky has none).
    fn preferred_counter_ghost(&self) -> Option<usize> {
        (1..=3).find(|&i| self.ghosts[i].state == G_HOUSE)
    }

    fn release_house(&mut self, i: usize) {
        self.ghosts[i].state = G_LEAVING;
    }

    /// Per-frame house bookkeeping: the shared idle timer and
    /// counter-limit releases.
    fn tick_house(&mut self) {
        self.dot_idle += 1;
        if self.dot_idle >= self.idle_release() {
            if let Some(i) = self.preferred_house_ghost() {
                self.release_house(i);
            }
            self.dot_idle = 0;
        }
        if !self.use_global {
            if let Some(i) = self.preferred_counter_ghost() {
                // The active counter releases when it reaches its
                // limit - including 0-limit ghosts (released
                // immediately without dots).
                let limit = self.dot_limits()[i - 1];
                if self.ghosts[i].dot_counter >= limit {
                    self.release_house(i);
                }
            }
        }
    }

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
            let w = COLS * TILE_I;
            if g.x < -8 {
                g.x += w + 8;
            } else if g.x > w + 7 {
                g.x -= w + 8;
            }
        }
    }

    fn house_bounce(&mut self, i: usize) {
        // Gentle bob: 1px every other frame, clamped +-4 around the
        // house line.
        if (self.frame & 1) == 0 {
            return;
        }
        let g = &mut self.ghosts[i];
        let (_, dy) = g.dir.dxdy();
        let ny = g.y + dy;
        if ny > HOUSE_Y + 4 {
            g.dir = Dir::Up;
            g.y = HOUSE_Y + 4;
        } else if ny < HOUSE_Y - 4 {
            g.dir = Dir::Down;
            g.y = HOUSE_Y - 4;
        } else {
            g.y = ny;
        }
    }

    fn leave_house(&mut self, i: usize) {
        let g = &mut self.ghosts[i];
        if (g.x - DOOR_X).abs() > STEP {
            g.x += (DOOR_X - g.x).signum() * STEP;
        } else {
            g.x = DOOR_X;
            g.y -= STEP;
            if g.y <= YARD_Y {
                g.y = YARD_Y;
                g.state = G_ACTIVE;
                g.dir = if g.exit_right { Dir::Right } else { Dir::Left };
                g.exit_right = false;
                // Prime the lookahead for the tile being entered.
                let (dx, dy) = g.dir.dxdy();
                let (tx, ty) = (tile_of(g.x) + dx, tile_of(g.y) + dy);
                self.ghosts[i].next_dir = self.choose_ghost_dir(i, tx, ty);
            }
        }
    }

    fn enter_house(&mut self, i: usize) {
        let g = &mut self.ghosts[i];
        if (g.x - DOOR_X).abs() > STEP {
            g.x += (DOOR_X - g.x).signum() * STEP;
            return;
        }
        g.x = DOOR_X;
        g.y += STEP;
        if g.y >= HOUSE_Y {
            g.y = HOUSE_Y;
            g.dir = Dir::Down;
            g.state = G_HOUSE;
        }
    }

    fn travel_eyes(&mut self, i: usize) {
        // Eyes move 2px every frame (faster than any pattern).
        self.ghost_move_bit(i);
        self.ghost_move_bit(i);
        let g = self.ghosts[i];
        let (tx, ty) = (tile_of(g.x), tile_of(g.y));
        if ty == 11 && (tx == 13 || tx == 14) {
            self.ghosts[i].state = G_ENTERING;
        }
    }

    fn travel_ghost(&mut self, i: usize) {
        let g = self.ghosts[i];
        let (tx, ty) = (tile_of(g.x), tile_of(g.y));
        let in_tunnel = ty == 14 && (tx < 6 || tx > 22);
        // Indices into Ghost.pat: 0 normal, 1 fright, 2 tunnel,
        // 3 elroy1, 4 elroy2 (see reset_patterns).
        let idx = if in_tunnel {
            2
        } else if g.frightened {
            1
        } else if i == 0 {
            let e = elroy_dots(self.level);
            if self.dots_left <= e[1] {
                4
            } else if self.dots_left <= e[0] {
                3
            } else {
                0
            }
        } else {
            0
        };
        for _ in 0..2 {
            if pat_advance(&mut self.ghosts[i].pat[idx]) {
                self.ghost_move_bit(i);
            }
        }
    }

    /// One 1px move plus the tile-entry decision machinery.
    fn ghost_move_bit(&mut self, i: usize) {
        let g = self.ghosts[i];
        let (dx, dy) = g.dir.dxdy();
        let (nx, ny) = (g.x + dx * STEP, g.y + dy * STEP);
        if self.solid_px(nx, ny) {
            // Unreachable in faithful play (committed directions are
            // always legal) - only test-forced states can get here.
            return;
        }
        self.ghosts[i].x = nx;
        self.ghosts[i].y = ny;
        if (tile_of(nx), tile_of(ny)) != (tile_of(g.x), tile_of(g.y)) {
            self.on_ghost_tile_entry(i);
        }
    }

    /// Fired when the ghost's center enters a new tile: apply a queued
    /// reversal, else the committed direction, then decide the exit of
    /// the next tile (one-tile lookahead).
    fn on_ghost_tile_entry(&mut self, i: usize) {
        let g = self.ghosts[i];
        if g.pending_reverse {
            self.ghosts[i].dir = g.dir.reverse();
            self.ghosts[i].pending_reverse = false;
        } else {
            self.ghosts[i].dir = g.next_dir;
        }
        let g = self.ghosts[i];
        let (dx, dy) = g.dir.dxdy();
        let (tx, ty) = (tile_of(g.x) + dx, tile_of(g.y) + dy);
        self.ghosts[i].next_dir = self.choose_ghost_dir(i, tx, ty);
    }

    /// Evaluate the exits of tile (tx,ty) and pick a direction:
    /// discards walls and the ghost's reverse, applies the no-up rule
    /// (chase/scatter only), then minimizes distance to the target
    /// with the up>left>down>right tie-break - or, when frightened,
    /// the PRNG first-try + clockwise scan.
    pub fn choose_ghost_dir(&mut self, i: usize, tx: i32, ty: i32) -> Dir {
        let g = self.ghosts[i];
        let frightened = g.frightened;
        let eyes = g.state == G_EYES;
        let mut options: Vec<Dir> = Vec::with_capacity(4);
        // Iteration order is the arcade tie-break: up>left>down>right.
        for d in [Dir::Up, Dir::Left, Dir::Down, Dir::Right] {
            if d == g.dir.reverse() {
                continue;
            }
            let (dx, dy) = d.dxdy();
            if self.is_solid(tx + dx, ty + dy) {
                continue;
            }
            if d == Dir::Up && !frightened && !eyes && NO_UP_TILES.contains(&(tx, ty)) {
                continue;
            }
            options.push(d);
        }
        // The ROM's fright routine calls the RNG unconditionally at
        // entry — the value is consumed even before legality checks.
        let first_try = if frightened {
            let v = FRIGHT_SEQ[(self.fright_i as usize) & 8191];
            self.fright_i = self.fright_i.wrapping_add(1);
            Some(v)
        } else {
            None
        };
        if options.is_empty() {
            return g.dir.reverse();
        }
        if let Some(v) = first_try {
            // First-try direction from the ROM stream, then rotate
            // clockwise (up->right->down->left) until a legal exit.
            let mut d = Dir::from_fright_idx(v);
            loop {
                if options.contains(&d) {
                    return d;
                }
                d = d.cw();
            }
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
            return (13, 11); // above the left side of the door
        }
        let ptx = tile_of(self.pac_x);
        let pty = tile_of(self.pac_y);
        let e = elroy_dots(self.level);
        let scatter = self.mode == M_SCATTER && !(i == 0 && self.dots_left <= e[0]);
        if scatter {
            // Dead-space targets the ghosts can never reach.
            return [(25, -3), (2, -3), (27, 35), (0, 35)][i];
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
                let bx = tile_of(self.ghosts[0].x);
                let by = tile_of(self.ghosts[0].y);
                (px * 2 - bx, py * 2 - by)
            }
            _ => {
                let cx = tile_of(self.ghosts[3].x);
                let cy = tile_of(self.ghosts[3].y);
                let d2 = (cx - ptx) * (cx - ptx) + (cy - pty) * (cy - pty);
                if d2 > 64 {
                    (ptx, pty)
                } else {
                    (0, 35) // his dead-space scatter corner
                }
            }
        }
    }

    fn collide(&mut self) -> i64 {
        let mut ev = 0i64;
        let pt = (tile_of(self.pac_x), tile_of(self.pac_y));
        for i in 0..4 {
            let g = self.ghosts[i];
            if g.state != G_ACTIVE {
                continue;
            }
            // Tile-occupancy collision: also reproduces the arcade's
            // simultaneous-swap pass-through behavior.
            if (tile_of(g.x), tile_of(g.y)) != pt {
                continue;
            }
            if g.frightened {
                // Becoming eyes drops mode-change bookkeeping, keeps
                // the current heading until the next decision, and
                // clears the fright flag so the ghost regenerates
                // lethal when it leaves the house again.
                self.ghosts[i].state = G_EYES;
                self.ghosts[i].frightened = false;
                self.ghosts[i].pending_reverse = false;
                self.ghosts[i].next_dir = g.dir;
                let chain = self.ghost_chain.min(3);
                self.score += 200 << chain;
                self.ghost_chain += 1;
                self.eat_pause = EAT_PAUSE_FRAMES;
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

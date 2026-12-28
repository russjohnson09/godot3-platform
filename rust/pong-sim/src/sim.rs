//! Pong simulation core - pure Rust, zero Godot dependencies.
//!
//! Coordinates are Godot screen space: x right, y DOWN, origin top-left,
//! court is COURT_W x COURT_H (the project's native 240x160).
//! All motion is px/s; `step` takes the frame dt - the sim never reads
//! a clock, so identical input sequences reproduce identically.

pub const COURT_W: f32 = 240.0;
pub const COURT_H: f32 = 160.0;

pub const PADDLE_W: f32 = 8.0;
pub const PADDLE_H: f32 = 18.0;
pub const PADDLE_X_L: f32 = 8.0; // left edge of the left paddle
pub const PADDLE_X_R: f32 = COURT_W - 8.0 - PADDLE_W; // left edge of right paddle
pub const PADDLE_SPEED: f32 = 90.0;
pub const PADDLE_SPEED_AI: f32 = 70.0; // below ball speed so the AI is beatable

pub const BALL_SIZE: f32 = 8.0;
pub const BALL_SPEED: f32 = 90.0;
pub const BALL_SPEED_MAX: f32 = 220.0;
pub const BALL_SPEEDUP: f32 = 1.06; // per paddle hit, classic speed-up
pub const MAX_BOUNCE_ANGLE: f32 = 1.0472; // ~60 deg from horizontal

pub const SERVE_DELAY: f32 = 1.0;
pub const WIN_SCORE: i32 = 11;

// input mask bits
pub const IN_P1_UP: u32 = 1;
pub const IN_P1_DOWN: u32 = 2;
pub const IN_P2_UP: u32 = 4;
pub const IN_P2_DOWN: u32 = 8;

// event bitflags returned by step()
pub const EV_PADDLE_HIT: u32 = 1;
pub const EV_WALL_HIT: u32 = 2;
pub const EV_SCORE_LEFT: u32 = 4; // ball exited left - right player scores
pub const EV_SCORE_RIGHT: u32 = 8; // ball exited right - left player scores
pub const EV_WIN: u32 = 16;

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Phase {
    Serve, // ball parked at center, serve_timer counting down
    Play,
    Win,
}

pub struct Sim {
    pub ball: [f32; 2],   // top-left corner
    pub vel: [f32; 2],    // px/s
    pub paddle_y: [f32; 2], // [P1 left, P2 right] top edges
    pub score: [i32; 2],
    pub phase: Phase,
    pub ai: bool, // P2 AI enabled
    serve_timer: f32,
    serve_dir: f32, // +1 serve right, -1 serve left
}

impl Sim {
    pub fn new() -> Self {
        let mut s = Sim {
            ball: [0.0; 2],
            vel: [0.0; 2],
            paddle_y: [(COURT_H - PADDLE_H) / 2.0; 2],
            score: [0; 2],
            phase: Phase::Serve,
            ai: true,
            serve_timer: 0.0,
            serve_dir: 1.0,
        };
        s.park_ball();
        s
    }

    fn park_ball(&mut self) {
        self.ball = [
            (COURT_W - BALL_SIZE) / 2.0,
            (COURT_H - BALL_SIZE) / 2.0,
        ];
        self.vel = [0.0; 2];
        self.serve_timer = SERVE_DELAY;
        self.phase = Phase::Serve;
    }

    fn launch(&mut self) {
        // 45 deg up-or-down alternating on serve parity for variety,
        // horizontal toward the player who was just scored on
        let angle: f32 = std::f32::consts::FRAC_PI_4
            * if (self.score[0] + self.score[1]) % 2 == 0 { 1.0 } else { -1.0 };
        self.vel = [
            self.serve_dir * BALL_SPEED * angle.cos(),
            -BALL_SPEED * angle.sin(),
        ];
        self.phase = Phase::Play;
    }

    /// Advance the simulation one frame. `input` is IN_* bits for P1
    /// (and P2 when ai == false). Returns EV_* bitflags for audio/UI.
    pub fn step(&mut self, input: u32, dt: f32) -> u32 {
        self.move_paddles(input, dt);
        match self.phase {
            Phase::Serve => {
                self.serve_timer -= dt;
                if self.serve_timer <= 0.0 {
                    self.launch();
                }
                0
            }
            Phase::Play => self.step_ball(dt),
            Phase::Win => 0,
        }
    }

    fn move_paddles(&mut self, input: u32, dt: f32) {
        let mut p1: f32 = 0.0;
        if input & IN_P1_UP != 0 {
            p1 -= 1.0;
        }
        if input & IN_P1_DOWN != 0 {
            p1 += 1.0;
        }
        self.paddle_y[0] = (self.paddle_y[0] + p1 * PADDLE_SPEED * dt)
            .clamp(0.0, COURT_H - PADDLE_H);

        if self.ai {
            // track the ball's center, capped below its speed
            let target = self.ball[1] + BALL_SIZE / 2.0 - PADDLE_H / 2.0;
            let dy = target - self.paddle_y[1];
            let max = PADDLE_SPEED_AI * dt;
            self.paddle_y[1] = (self.paddle_y[1] + dy.clamp(-max, max))
                .clamp(0.0, COURT_H - PADDLE_H);
        } else {
            let mut p2: f32 = 0.0;
            if input & IN_P2_UP != 0 {
                p2 -= 1.0;
            }
            if input & IN_P2_DOWN != 0 {
                p2 += 1.0;
            }
            self.paddle_y[1] = (self.paddle_y[1] + p2 * PADDLE_SPEED * dt)
                .clamp(0.0, COURT_H - PADDLE_H);
        }
    }

    fn step_ball(&mut self, dt: f32) -> u32 {
        let mut events = 0u32;
        self.ball[0] += self.vel[0] * dt;
        self.ball[1] += self.vel[1] * dt;

        // top/bottom walls
        if self.ball[1] < 0.0 {
            self.ball[1] = -self.ball[1];
            self.vel[1] = self.vel[1].abs();
            events |= EV_WALL_HIT;
        } else if self.ball[1] + BALL_SIZE > COURT_H {
            self.ball[1] = 2.0 * (COURT_H - BALL_SIZE) - self.ball[1];
            self.vel[1] = -self.vel[1].abs();
            events |= EV_WALL_HIT;
        }

        // paddles (AABB overlap + moving toward the paddle)
        for side in 0..2 {
            let px = [PADDLE_X_L, PADDLE_X_R][side];
            let toward = if side == 0 { self.vel[0] < 0.0 } else { self.vel[0] > 0.0 };
            let overlap_x = self.ball[0] < px + PADDLE_W
                && self.ball[0] + BALL_SIZE > px;
            let overlap_y = self.ball[1] < self.paddle_y[side] + PADDLE_H
                && self.ball[1] + BALL_SIZE > self.paddle_y[side];
            if toward && overlap_x && overlap_y {
                self.reflect_from_paddle(side, px);
                events |= EV_PADDLE_HIT;
            }
        }

        // goals
        if self.ball[0] + BALL_SIZE < 0.0 {
            self.score[1] += 1;
            self.serve_dir = -1.0; // left player was scored on
            events |= EV_SCORE_LEFT;
        } else if self.ball[0] > COURT_W {
            self.score[0] += 1;
            self.serve_dir = 1.0; // right player was scored on
            events |= EV_SCORE_RIGHT;
        }
        if events & (EV_SCORE_LEFT | EV_SCORE_RIGHT) != 0 {
            if self.score.iter().any(|&s| s >= WIN_SCORE) {
                self.phase = Phase::Win;
            } else {
                self.park_ball();
            }
        }
        events
    }

    /// Reflect the ball off `side`'s paddle. Contact position on the
    /// paddle face sets the return angle (design.md): center = flat,
    /// edges = +-MAX_BOUNCE_ANGLE. Small speed-up per hit.
    fn reflect_from_paddle(&mut self, side: usize, px: f32) {
        let offset = (self.ball[1] + BALL_SIZE / 2.0
            - (self.paddle_y[side] + PADDLE_H / 2.0))
            / (PADDLE_H / 2.0); // -1.0 .. 1.0 (clamped: corner hits)
        let angle = offset.clamp(-1.0, 1.0) * MAX_BOUNCE_ANGLE;
        let dir = if side == 0 { 1.0 } else { -1.0 };
        let speed = (self.speed() * BALL_SPEEDUP).min(BALL_SPEED_MAX);
        // y is DOWN: offset>0 (ball below paddle center) -> angle>0 -> vy>0
        self.vel = [dir * speed * angle.cos(), speed * angle.sin()];
        // push the ball out of the paddle so it can't double-hit
        self.ball[0] = if side == 0 {
            px + PADDLE_W
        } else {
            px - BALL_SIZE
        };
    }

    fn speed(&self) -> f32 {
        (self.vel[0] * self.vel[0] + self.vel[1] * self.vel[1]).sqrt()
    }
}

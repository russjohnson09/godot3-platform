use pong_sim::sim::*;

const DT: f32 = 1.0 / 60.0;

/// Run until the ball launches (serve timer expires).
fn step_to_play(sim: &mut Sim) {
    for _ in 0..120 {
        if sim.step(0, DT) != 0 || sim.phase == Phase::Play {
            break;
        }
    }
    assert_eq!(sim.phase, Phase::Play);
}

#[test]
fn serve_parks_ball_then_launches() {
    let mut s = Sim::new();
    assert_eq!(s.phase, Phase::Serve);
    assert_eq!(s.vel, [0.0, 0.0]);
    step_to_play(&mut s);
    assert!(s.vel[0] != 0.0, "ball has horizontal velocity after serve");
}

#[test]
fn ball_moves_with_dt() {
    let mut s = Sim::new();
    step_to_play(&mut s);
    let (x0, v) = (s.ball[0], s.vel[0]);
    s.step(0, DT);
    let expected = x0 + v * DT;
    assert!((s.ball[0] - expected).abs() < 1e-4);
}

#[test]
fn top_wall_reflects() {
    let mut s = Sim::new();
    s.phase = Phase::Play;
    s.ball = [120.0, 1.0];
    s.vel = [50.0, -90.0];
    let ev = s.step(0, DT);
    assert!(ev & EV_WALL_HIT != 0);
    assert!(s.vel[1] > 0.0, "vy points down after top bounce");
    assert!(s.ball[1] >= 0.0);
}

#[test]
fn center_paddle_hit_returns_flat() {
    let mut s = Sim::new();
    s.phase = Phase::Play;
    s.paddle_y[0] = (COURT_H - PADDLE_H) / 2.0; // centered
    s.ball = [PADDLE_X_L + PADDLE_W, (COURT_H - BALL_SIZE) / 2.0];
    s.vel = [-90.0, 0.0];
    let ev = s.step(0, DT);
    assert!(ev & EV_PADDLE_HIT != 0);
    assert!(s.vel[0] > 0.0, "vx flips toward right");
    assert!(s.vel[1].abs() < 1.0, "center hit ~flat return");
}

#[test]
fn edge_paddle_hit_steepens_angle() {
    let mut s = Sim::new();
    s.phase = Phase::Play;
    s.paddle_y[0] = (COURT_H - PADDLE_H) / 2.0;
    // ball arrives at the paddle's TOP edge
    s.ball = [PADDLE_X_L + PADDLE_W, s.paddle_y[0]];
    s.vel = [-90.0, 0.0];
    s.step(0, DT);
    let angle = (-s.vel[1]).atan2(s.vel[0].abs()); // up = negative y
    assert!(angle > 0.5, "edge hit returns steep, got {}", angle);
    assert!(angle <= MAX_BOUNCE_ANGLE + 1e-3, "angle is capped");
    assert!(s.vel[1] < 0.0, "top-edge hit sends ball up");
}

#[test]
fn paddle_hit_speeds_up_to_cap() {
    let mut s = Sim::new();
    s.phase = Phase::Play;
    s.paddle_y[0] = (COURT_H - PADDLE_H) / 2.0;
    s.ball = [PADDLE_X_L + PADDLE_W, (COURT_H - BALL_SIZE) / 2.0];
    s.vel = [-200.0, 0.0];
    s.step(0, DT);
    let sp = (s.vel[0].powi(2) + s.vel[1].powi(2)).sqrt();
    assert!(sp <= BALL_SPEED_MAX + 1e-3);
    assert!(sp > 200.0, "speed-up applied before the cap");
}

/// Step until a score event appears (the ball takes a few frames to
/// fully cross the goal line) or give up.
fn step_to_score(sim: &mut Sim) -> u32 {
    let mut ev = 0;
    for _ in 0..10 {
        ev |= sim.step(0, DT);
        if ev & (EV_SCORE_LEFT | EV_SCORE_RIGHT) != 0 {
            break;
        }
    }
    ev
}

#[test]
fn left_goal_scores_right_and_reserves() {
    let mut s = Sim::new();
    s.phase = Phase::Play;
    s.ball = [1.0, 80.0];
    s.vel = [-60.0, 0.0];
    let ev = step_to_score(&mut s);
    assert!(ev & EV_SCORE_LEFT != 0);
    assert_eq!(s.score[1], 1);
    assert_eq!(s.phase, Phase::Serve, "serve reset after a point");
}

#[test]
fn winning_point_ends_match() {
    let mut s = Sim::new();
    s.phase = Phase::Play;
    s.score[1] = WIN_SCORE - 1;
    s.ball = [1.0, 80.0];
    s.vel = [-60.0, 0.0];
    let ev = step_to_score(&mut s);
    assert!(ev & EV_SCORE_LEFT != 0);
    assert_eq!(s.phase, Phase::Win);
}

#[test]
fn paddle_input_moves_and_clamps() {
    let mut s = Sim::new();
    let y0 = s.paddle_y[0];
    s.step(IN_P1_UP, DT);
    assert!(s.paddle_y[0] < y0, "up moves paddle up");
    for _ in 0..600 {
        s.step(IN_P1_UP, DT);
    }
    assert_eq!(s.paddle_y[0], 0.0, "clamped at the top");
    for _ in 0..600 {
        s.step(IN_P1_DOWN, DT);
    }
    assert_eq!(s.paddle_y[0], COURT_H - PADDLE_H, "clamped at the bottom");
}

#[test]
fn ai_tracks_ball_capped_speed() {
    let mut s = Sim::new();
    assert!(s.ai);
    s.ball = [120.0, 140.0]; // well below the AI paddle
    let y0 = s.paddle_y[1];
    s.step(0, DT);
    let moved = s.paddle_y[1] - y0;
    assert!(moved > 0.0, "AI moves toward the ball");
    assert!(moved <= PADDLE_SPEED_AI * DT + 1e-4, "AI speed is capped");
}

#[test]
fn ai_off_uses_input() {
    let mut s = Sim::new();
    s.ai = false;
    s.ball = [120.0, 140.0];
    let y0 = s.paddle_y[1];
    s.step(0, DT);
    assert_eq!(s.paddle_y[1], y0, "no AI movement when ai=false");
    s.step(IN_P2_DOWN, DT);
    assert!(s.paddle_y[1] > y0, "P2 input works when ai=false");
}

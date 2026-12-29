use pacman_sim::sim::*;

const LEFT: u32 = 1;
const UP: u32 = 2;
const RIGHT: u32 = 4;
const DOWN: u32 = 8;

/// Step until the READY phase ends (PLAY).
fn into_play(s: &mut Sim) {
    for _ in 0..200 {
        if s.phase == P_PLAY {
            return;
        }
        s.step(0);
    }
    panic!("never reached PLAY");
}

/// Park the ghosts somewhere harmless so pac can roam freely.
fn park_ghosts(s: &mut Sim) {
    for g in s.ghosts.iter_mut() {
        g.x = 4.0;
        g.y = 4.0;
        g.state = G_ACTIVE;
        g.dir = Dir::Right;
    }
}

fn tile_of(x: f32, y: f32) -> (i32, i32) {
    ((x / TILE).floor() as i32, (y / TILE).floor() as i32)
}

#[test]
fn maze_has_240_dots_and_4_energizers() {
    let s = Sim::new();
    let mut dots = 0;
    let mut pills = 0;
    for y in 0..ROWS {
        for x in 0..COLS {
            match s.maze(x, y) {
                T_DOT => dots += 1,
                T_ENERGIZER => pills += 1,
                _ => {}
            }
        }
    }
    assert_eq!(dots, 240);
    assert_eq!(pills, 4);
    assert_eq!(s.dots_left, 244);
}

#[test]
fn ready_phase_then_play() {
    let mut s = Sim::new();
    assert_eq!(s.phase, P_READY);
    into_play(&mut s);
    assert_eq!(s.phase, P_PLAY);
}

#[test]
fn pac_moves_and_eats_dots() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    let x0 = s.pac_x;
    let mut dots = 0;
    for _ in 0..60 {
        if s.step(LEFT) & EV_DOT != 0 {
            dots += 1;
        }
    }
    assert!(s.pac_x < x0, "pac should have moved left");
    assert!(dots > 0, "pac should have eaten dots");
    assert_eq!(s.score, dots * 10);
}

#[test]
fn pac_queued_turn_takes_effect_at_opening() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    // pac spawns at (112,188) moving left on row 23; the corridor at
    // col 6 opens downward - queue DOWN the whole time.
    for _ in 0..120 {
        s.step(LEFT | DOWN);
    }
    assert_eq!(s.pac_dir_i(), Dir::Down as i64, "queued turn never applied");
}

#[test]
fn pac_stops_at_walls_not_inside() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    for _ in 0..200 {
        s.step(LEFT);
    }
    let (tx, ty) = tile_of(s.pac_x, s.pac_y);
    assert_ne!(s.maze(tx, ty), T_WALL, "pac ended inside a wall");
    // row 23's left corridor ends at col 6 (cols 4-5 are wall)
    assert_eq!((tx, ty), (6, 23));
    assert!((s.pac_x - 52.0).abs() < 0.01);
}

#[test]
fn blinky_targets_pac_tile_in_chase() {
    let mut s = Sim::new();
    s.mode = M_CHASE;
    s.pac_x = 10.0 * TILE + 4.0;
    s.pac_y = 8.0 * TILE + 4.0;
    assert_eq!(s.ghost_target(0), (10, 8));
}

#[test]
fn pinky_aims_four_ahead_with_up_overflow_bug() {
    let mut s = Sim::new();
    s.mode = M_CHASE;
    s.pac_x = 10.0 * TILE + 4.0;
    s.pac_y = 8.0 * TILE + 4.0;
    s.pac_dir = Dir::Right;
    assert_eq!(s.ghost_target(1), (14, 8));
    s.pac_dir = Dir::Down;
    assert_eq!(s.ghost_target(1), (10, 12));
    // The famous bug: facing UP also shifts 4 left.
    s.pac_dir = Dir::Up;
    assert_eq!(s.ghost_target(1), (6, 4));
}

#[test]
fn inky_doubles_blinky_to_pivot_vector() {
    let mut s = Sim::new();
    s.mode = M_CHASE;
    s.pac_x = 10.0 * TILE + 4.0;
    s.pac_y = 8.0 * TILE + 4.0;
    s.pac_dir = Dir::Right;
    s.ghosts[0].x = 2.0 * TILE + 4.0; // Blinky tile (2,5)
    s.ghosts[0].y = 5.0 * TILE + 4.0;
    // pivot = pac + 2*dir = (12,8); target = pivot*2 - blinky = (22,11)
    assert_eq!(s.ghost_target(2), (22, 11));
    // Up-facing bug applies to the pivot too: pivot=(8,6), target=(14,7).
    s.pac_dir = Dir::Up;
    assert_eq!(s.ghost_target(2), (14, 7));
}

#[test]
fn clyde_retreats_within_eight_tiles() {
    let mut s = Sim::new();
    s.mode = M_CHASE;
    s.pac_x = 10.0 * TILE + 4.0;
    s.pac_y = 8.0 * TILE + 4.0;
    s.ghosts[3].x = 20.0 * TILE + 4.0; // >8 tiles away -> chase
    s.ghosts[3].y = 8.0 * TILE + 4.0;
    assert_eq!(s.ghost_target(3), (10, 8));
    s.ghosts[3].x = 15.0 * TILE + 4.0; // 5 tiles -> retreat to (0,30)
    assert_eq!(s.ghost_target(3), (0, 30));
}

#[test]
fn scatter_corners() {
    let mut s = Sim::new();
    s.mode = M_SCATTER;
    assert_eq!(s.ghost_target(0), (25, 0));
    assert_eq!(s.ghost_target(1), (2, 0));
    assert_eq!(s.ghost_target(2), (27, 30));
    assert_eq!(s.ghost_target(3), (0, 30));
}

#[test]
fn elroy_blinky_ignores_scatter() {
    let mut s = Sim::new();
    s.mode = M_SCATTER;
    s.dots_left = 15; // elroy1 threshold
    s.pac_x = 10.0 * TILE + 4.0;
    s.pac_y = 8.0 * TILE + 4.0;
    assert_eq!(s.ghost_target(0), (10, 8), "elroy should keep chasing");
}

#[test]
fn scatter_chase_schedule_switches_and_reverses() {
    let mut s = Sim::new();
    s.ghosts[0].state = G_ACTIVE;
    s.ghosts[0].dir = Dir::Left;
    // First scatter is 7s = 420 ticks.
    for _ in 0..420 {
        s.tick_modes();
    }
    assert_eq!(s.mode, M_CHASE, "should be in first chase wave");
    assert_eq!(s.ghosts[0].dir, Dir::Right, "mode switch must reverse ghosts");
    // L1 schedule: [7,20,7,20,5,20,5,chase-forever]
    for _ in 0..20 * 60 {
        s.tick_modes();
    }
    assert_eq!(s.mode, M_SCATTER);
    for _ in 0..7 * 60 {
        s.tick_modes();
    }
    assert_eq!(s.mode, M_CHASE);
    for _ in 0..20 * 60 {
        s.tick_modes();
    }
    assert_eq!(s.mode, M_SCATTER);
    for _ in 0..5 * 60 {
        s.tick_modes();
    }
    assert_eq!(s.mode, M_CHASE);
    for _ in 0..120 * 60 {
        s.tick_modes();
    }
    assert_eq!(s.mode, M_CHASE, "final chase wave is permanent");
}

#[test]
fn no_up_zones_exclude_up() {
    let mut s = Sim::new();
    s.mode = M_CHASE;
    for &(tx, ty) in &[(12, 14), (15, 14), (12, 26), (15, 26)] {
        s.ghosts[0].x = tx as f32 * TILE + 4.0;
        s.ghosts[0].y = ty as f32 * TILE + 4.0;
        s.ghosts[0].state = G_ACTIVE;
        s.ghosts[0].dir = Dir::Left;
        let d = s.choose_ghost_dir(0, tx, ty);
        assert_ne!(d, Dir::Up, "ghost chose up at forbidden tile ({},{})", tx, ty);
    }
}

#[test]
fn energizer_triggers_fright_and_ghost_eating_chain() {
    let mut s = Sim::new();
    into_play(&mut s);
    // Put pac on the bottom-left energizer (1,23) and park ghosts.
    s.pac_x = TILE + 4.0;
    s.pac_y = 23.0 * TILE + 4.0;
    park_ghosts(&mut s);
    let ev = s.step(0);
    assert!(ev & EV_ENERGIZER != 0);
    assert_eq!(s.mode, M_FRIGHT);
    assert_eq!(s.fright_timer, 6 * 60);
    // Drop Blinky on pac - he should be eaten for 200.
    s.ghosts[0].x = s.pac_x;
    s.ghosts[0].y = s.pac_y;
    let ev = s.step(0);
    assert!(ev & EV_GHOST_EATEN != 0);
    assert_eq!(s.ghosts[0].state, G_EYES);
    assert!(s.score >= 50 + 200);
    // Chain doubles: next ghost is worth 400.
    let before = s.score;
    s.ghosts[1].state = G_ACTIVE;
    s.ghosts[1].x = s.pac_x;
    s.ghosts[1].y = s.pac_y;
    s.step(0);
    assert_eq!(s.score - before, 400);
}

#[test]
fn frightened_ghosts_cannot_kill() {
    let mut s = Sim::new();
    into_play(&mut s);
    s.pac_x = TILE + 4.0;
    s.pac_y = 23.0 * TILE + 4.0;
    park_ghosts(&mut s);
    s.step(0); // eat the energizer
    let lives = s.lives;
    s.ghosts[2].state = G_ACTIVE;
    s.ghosts[2].x = s.pac_x;
    s.ghosts[2].y = s.pac_y;
    let ev = s.step(0);
    assert!(ev & EV_DEATH == 0);
    assert_eq!(s.lives, lives);
}

#[test]
fn fright_expires_back_to_schedule() {
    let mut s = Sim::new();
    into_play(&mut s);
    s.pac_x = TILE + 4.0;
    s.pac_y = 23.0 * TILE + 4.0;
    park_ghosts(&mut s);
    s.step(0);
    for _ in 0..6 * 60 + 2 {
        s.step(0);
    }
    assert_ne!(s.mode, M_FRIGHT);
}

#[test]
fn death_cycle_then_global_counter() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    s.ghosts[0].x = s.pac_x;
    s.ghosts[0].y = s.pac_y;
    let ev = s.step(0);
    assert!(ev & EV_DEATH != 0);
    assert_eq!(s.phase, P_DYING);
    assert_eq!(s.lives, 1);
    assert!(s.use_global, "global dot counter should engage after death");
    // Wait out dying; check the respawn during READY (pac doesn't
    // move until PLAY).
    while s.phase == P_DYING {
        s.step(0);
    }
    assert_eq!(s.phase, P_READY);
    assert_eq!(tile_of(s.pac_x, s.pac_y), (14, 23));
}

#[test]
fn ghost_house_release_by_dot_counters() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    // Force Pinky/Inky/Clyde back into the house.
    s.ghosts[1].state = G_HOUSE;
    s.ghosts[2].state = G_HOUSE;
    s.ghosts[3].state = G_HOUSE;
    s.step(0);
    // Pinky releases immediately (threshold 0).
    assert_eq!(s.ghosts[1].state, G_LEAVING);
    s.dots_eaten_life = 29;
    s.step(0);
    assert_eq!(s.ghosts[2].state, G_HOUSE);
    s.dots_eaten_life = 30;
    s.step(0);
    assert_eq!(s.ghosts[2].state, G_LEAVING);
    s.dots_eaten_life = 60;
    s.step(0);
    assert_eq!(s.ghosts[3].state, G_LEAVING);
}

#[test]
fn fruit_spawns_at_70_and_170_dots() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    s.dots_eaten_level = 69;
    s.step(0);
    assert_eq!(s.fruit_kind(), -1);
    s.dots_eaten_level = 70;
    let ev = s.step(0);
    assert!(ev & EV_FRUIT_SPAWN != 0);
    assert_eq!(s.fruit_kind(), 0); // cherry on level 1
}

#[test]
fn fruit_eaten_for_points() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    s.dots_eaten_level = 70;
    s.step(0);
    s.pac_x = s.fruit_x();
    s.pac_y = s.fruit_y();
    let before = s.score;
    let ev = s.step(0);
    assert!(ev & EV_FRUIT_EATEN != 0);
    assert_eq!(s.score - before, 100);
}

#[test]
fn extra_life_at_10000() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    s.score = 9990;
    // eat one dot
    s.pac_x = TILE + 4.0;
    s.pac_y = TILE + 4.0;
    let ev = s.step(0);
    assert!(ev & EV_EXTRA_LIFE != 0);
    assert_eq!(s.lives, 3);
}

#[test]
fn tunnel_wraps_pac() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    s.pac_x = 4.0; // left edge of the tunnel row
    s.pac_y = 14.0 * TILE + 4.0;
    s.pac_dir = Dir::Left;
    for _ in 0..20 {
        s.step(LEFT);
    }
    assert!(s.pac_x > 20.0 * TILE, "pac should have wrapped to the right side");
}

#[test]
fn level_clear_advances_level() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    s.dots_left = 1;
    s.pac_x = TILE + 4.0; // dot at (1,1)
    s.pac_y = TILE + 4.0;
    let ev = s.step(0);
    assert!(ev & EV_LEVEL_CLEAR != 0);
    assert_eq!(s.phase, P_LEVEL_CLEAR);
    // Level increments + dots refill once the clear phase ends. Pac
    // resumes eating afterward, so don't require exactly 244.
    while s.phase == P_LEVEL_CLEAR || s.phase == P_READY {
        s.step(0);
    }
    assert_eq!(s.level, 2);
    assert!(s.dots_left > 200);
}

#[test]
fn game_over_after_all_lives() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    s.lives = 0;
    s.ghosts[0].x = s.pac_x;
    s.ghosts[0].y = s.pac_y;
    s.step(0);
    for _ in 0..400 {
        s.step(0);
    }
    assert_eq!(s.phase, P_GAME_OVER);
}

#[test]
fn ghosts_reverse_on_mode_switch_not_in_fright_expiry() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    s.ghosts[0].dir = Dir::Right;
    // eat energizer -> fright (immediate reversal happens then)
    s.pac_x = TILE + 4.0;
    s.pac_y = 23.0 * TILE + 4.0;
    s.step(0);
    assert_eq!(s.ghosts[0].dir, Dir::Left, "energizer must reverse ghosts");
    // fright expiry should NOT reverse again
    for _ in 0..6 * 60 + 2 {
        s.step(0);
    }
    assert_eq!(s.ghosts[0].dir, Dir::Left);
}

#[test]
fn ghosts_navigate_maze_and_reach_pac() {
    let mut s = Sim::new();
    into_play(&mut s);
    // Idle pac is prey: within ~30s at least one ghost should catch him
    // (proves house exit + tile navigation end-to-end).
    let mut died = false;
    for _ in 0..30 * 60 {
        if s.step(0) & EV_DEATH != 0 {
            died = true;
            break;
        }
        for g in s.ghosts.iter() {
            if g.state == G_ACTIVE || g.state == G_EYES {
                let (tx, ty) = tile_of(g.x, g.y);
                assert_ne!(s.maze(tx, ty), T_WALL, "ghost inside wall at ({},{})", tx, ty);
            }
        }
    }
    assert!(died, "no ghost reached an idle pac in 30s");
}

#[test]
fn eyes_return_home_and_ghost_revives() {
    let mut s = Sim::new();
    into_play(&mut s);
    s.pac_x = TILE + 4.0;
    s.pac_y = 23.0 * TILE + 4.0;
    park_ghosts(&mut s);
    s.step(0); // energizer
    s.ghosts[0].x = s.pac_x;
    s.ghosts[0].y = s.pac_y;
    s.step(0); // eaten -> eyes
    assert_eq!(s.ghosts[0].state, G_EYES);
    // Eyes travel home, enter the house, then leave again. The
    // inactivity timer (240 frames) guarantees re-release.
    let mut revived = false;
    for _ in 0..1200 {
        s.step(0);
        if s.ghosts[0].state == G_ACTIVE {
            revived = true;
            break;
        }
    }
    assert!(revived, "eaten ghost never made it back out");
}

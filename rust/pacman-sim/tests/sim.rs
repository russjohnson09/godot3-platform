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

/// Park the ghosts in the sealed ghost-house interior so pac can roam
/// freely. The pocket is open cells surrounded by walls: a parked
/// ghost in G_ACTIVE quickly blocks against the interior wall and
/// freezes, and can never reach pac.
fn park_ghosts(s: &mut Sim) {
    for g in s.ghosts.iter_mut() {
        g.x = 108; // tile (13,14) - interior pocket, sealed
        g.y = 116;
        g.state = G_ACTIVE;
        g.dir = Dir::Left;
        g.next_dir = Dir::Left;
        g.pending_reverse = false;
    }
}

fn tile_of(x: i32, y: i32) -> (i32, i32) {
    (x / 8, y / 8)
}

/// Park pac on an open corridor tile center.
fn park_pac(s: &mut Sim, tx: i32, ty: i32) {
    s.pac_x = tx * 8 + 4;
    s.pac_y = ty * 8 + 4;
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

/// The ROM speed mechanism: L1 pac is pattern 0x55555555 = 16 moves
/// per 32-frame cycle = 1.0 px/frame avg (80% of full 1.25). Over one
/// full rotation on an empty stretch he covers exactly 32 px.
#[test]
fn pac_speed_follows_move_pattern() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    // The under-pen corridor (row 17) has no dots - no eat freezes.
    park_pac(&mut s, 10, 17);
    s.pac_dir = Dir::Right;
    for _ in 0..32 {
        s.step(RIGHT); // keep the wish aligned so no reversal fires
    }
    assert_eq!(s.pac_x, 10 * 8 + 4 + 32, "one pattern cycle = 16x2px");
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

/// Cornering: a DOWN wish while moving left on row 23 turns pac down
/// the col-9 corridor, ending exactly on its centerline (x=76).
#[test]
fn pac_cuts_corner_onto_centerline() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    for _ in 0..400 {
        s.step(LEFT | DOWN);
        if s.pac_dir_i() == Dir::Down as i64 {
            break;
        }
    }
    assert_eq!(s.pac_dir_i(), Dir::Down as i64);
    assert_eq!(s.pac_x, 76, "corner must end on the lane centerline");
    assert!(s.pac_y > 188, "pac should be below row 23");
}

#[test]
fn pac_stops_at_walls_not_inside() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    for _ in 0..400 {
        s.step(LEFT);
    }
    let (tx, ty) = tile_of(s.pac_x, s.pac_y);
    assert_ne!(s.maze(tx, ty), T_WALL, "pac ended inside a wall");
    // row 23's left corridor ends at col 6 (cols 4-5 are wall); with
    // 2px moves the center stops on the tile's edge pixel.
    assert_eq!((tx, ty), (6, 23));
    assert_eq!(s.pac_x, 48);
}

#[test]
fn blinky_targets_pac_tile_in_chase() {
    let mut s = Sim::new();
    s.mode = M_CHASE;
    park_pac(&mut s, 10, 8);
    assert_eq!(s.ghost_target(0), (10, 8));
}

#[test]
fn pinky_aims_four_ahead_with_up_overflow_bug() {
    let mut s = Sim::new();
    s.mode = M_CHASE;
    park_pac(&mut s, 10, 8);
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
    park_pac(&mut s, 10, 8);
    s.pac_dir = Dir::Right;
    s.ghosts[0].x = 2 * 8 + 4; // Blinky tile (2,5)
    s.ghosts[0].y = 5 * 8 + 4;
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
    park_pac(&mut s, 10, 8);
    s.ghosts[3].x = 20 * 8 + 4; // >8 tiles away -> chase
    s.ghosts[3].y = 8 * 8 + 4;
    assert_eq!(s.ghost_target(3), (10, 8));
    s.ghosts[3].x = 15 * 8 + 4; // 5 tiles -> retreat to dead space
    assert_eq!(s.ghost_target(3), (0, 35));
}

#[test]
fn scatter_targets_are_in_dead_space() {
    let mut s = Sim::new();
    s.mode = M_SCATTER;
    assert_eq!(s.ghost_target(0), (25, -3));
    assert_eq!(s.ghost_target(1), (2, -3));
    assert_eq!(s.ghost_target(2), (27, 35));
    assert_eq!(s.ghost_target(3), (0, 35));
}

#[test]
fn elroy_blinky_ignores_scatter() {
    let mut s = Sim::new();
    s.mode = M_SCATTER;
    s.dots_left = 15; // L1 elroy1 threshold is 20
    park_pac(&mut s, 10, 8);
    assert_eq!(s.ghost_target(0), (10, 8), "elroy should keep chasing");
}

#[test]
fn scatter_chase_schedule_switches_and_queues_reversal() {
    let mut s = Sim::new();
    s.ghosts[0].state = G_ACTIVE;
    s.ghosts[0].dir = Dir::Left;
    // First scatter is 7s = 420 ticks.
    for _ in 0..420 {
        s.tick_modes();
    }
    assert_eq!(s.mode, M_CHASE, "should be in first chase wave");
    assert!(
        s.ghosts[0].pending_reverse,
        "mode switch queues a reversal (applied at next tile entry)"
    );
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
fn reversal_applies_on_tile_entry_not_instantly() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    // Free ghost on the long top corridor, mid-tile.
    s.ghosts[0].x = 100;
    s.ghosts[0].y = 12;
    s.ghosts[0].dir = Dir::Left;
    s.ghosts[0].next_dir = Dir::Left;
    s.ghosts[0].state = G_ACTIVE;
    // Trigger a mode wave flip by forcing the timer.
    s.mode_timer = 1;
    s.tick_modes();
    assert!(s.ghosts[0].pending_reverse);
    assert_eq!(s.ghosts[0].dir, Dir::Left, "reversal is queued, not instant");
    // Step until he crosses into tile 11 (x=92 boundary at 96).
    for _ in 0..32 {
        s.step(0);
        if s.ghosts[0].dir == Dir::Right {
            break;
        }
    }
    assert_eq!(s.ghosts[0].dir, Dir::Right, "reversal never applied");
}

#[test]
fn no_up_zones_exclude_up_but_not_in_fright() {
    let mut s = Sim::new();
    s.mode = M_CHASE;
    for &(tx, ty) in &[(12, 11), (15, 11), (12, 23), (15, 23)] {
        s.ghosts[0].x = tx * 8 + 4;
        s.ghosts[0].y = ty * 8 + 4;
        s.ghosts[0].state = G_ACTIVE;
        s.ghosts[0].dir = Dir::Left;
        let d = s.choose_ghost_dir(0, tx, ty);
        assert_ne!(d, Dir::Up, "ghost chose up at forbidden tile ({},{})", tx, ty);
    }
    // Frightened mode ignores the zones entirely: over many PRNG
    // decisions up must appear at least once.
    s.mode = M_FRIGHT;
    s.ghosts[0].frightened = true;
    s.ghosts[0].dir = Dir::Left;
    let ups = (0..40)
        .filter(|_| s.choose_ghost_dir(0, 12, 11) == Dir::Up)
        .count();
    assert!(ups > 0, "frightened ghost can never turn up at (12,11)");
}

#[test]
fn up_wins_direction_ties() {
    let mut s = Sim::new();
    s.mode = M_CHASE;
    s.ghosts[0].state = G_ACTIVE;
    // dir=Up -> only Down (the reverse) is excluded. At tile (6,5)
    // Up, Left, and Right are all open. (The (12,11) junction is a
    // no-up tile, so it can't host this test.)
    s.ghosts[0].dir = Dir::Up;
    // Pac at (5,4): Up exit (6,4) and Left exit (5,5) are both
    // distance^2 = 1 from the target - a tie that Up must win.
    park_pac(&mut s, 5, 4);
    s.ghosts[0].x = 6 * 8 + 4;
    s.ghosts[0].y = 5 * 8 + 4;
    let d = s.choose_ghost_dir(0, 6, 5);
    assert_eq!(d, Dir::Up, "up>left>down>right tie-break lost to left");
}

#[test]
fn energizer_triggers_fright_and_ghost_eating_chain() {
    let mut s = Sim::new();
    into_play(&mut s);
    // Put pac on the bottom-left energizer (1,23) and park ghosts.
    park_pac(&mut s, 1, 23);
    park_ghosts(&mut s);
    let mut ev = 0;
    for _ in 0..8 {
        ev |= s.step(0);
        if ev & EV_ENERGIZER != 0 {
            break;
        }
    }
    assert!(ev & EV_ENERGIZER != 0);
    assert_eq!(s.mode, M_FRIGHT);
    assert_eq!(s.fright_timer, 6 * 60);
    // Drop Blinky on pac's tile - tile occupancy eats him for 200.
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
    park_pac(&mut s, 1, 23);
    park_ghosts(&mut s);
    for _ in 0..8 {
        if s.step(0) & EV_ENERGIZER != 0 {
            break;
        }
    }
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
    park_pac(&mut s, 1, 23);
    park_ghosts(&mut s);
    for _ in 0..8 {
        if s.step(0) & EV_ENERGIZER != 0 {
            break;
        }
    }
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
    // Park pac frozen at the interior pocket's left edge (facing the
    // wall at tile 10) so he doesn't move before the occupancy check.
    s.pac_x = 88; // tile 11 edge - next px enters wall tile 10
    s.pac_y = 116;
    s.pac_dir = Dir::Left;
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
    // The scatter/chase schedule resets to wave 1 on death.
    assert_eq!(s.mode, M_SCATTER);
}

/// Collision is tile occupancy: pac survives a ghost 2px away in the
/// adjacent tile (proximity alone never kills). Sharing a tile does.
#[test]
fn tile_occupancy_collision_not_proximity() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    // Both actors facing DOWN on row 1: two 2px steps put them at
    // y=14, then row 2 walls freeze them 2px apart in adjacent tiles
    // (6 and 7).
    s.pac_x = 54;
    s.pac_y = 12;
    s.pac_dir = Dir::Down;
    s.ghosts[0].x = 56;
    s.ghosts[0].y = 12;
    s.ghosts[0].dir = Dir::Down;
    s.ghosts[0].next_dir = Dir::Down;
    s.ghosts[0].state = G_ACTIVE;
    let lives = s.lives;
    for _ in 0..60 {
        s.step(DOWN);
    }
    assert_eq!(s.lives, lives, "adjacent-tile proximity must not kill");
    // Sharing pac's tile kills immediately.
    s.ghosts[0].x = s.pac_x;
    s.ghosts[0].y = s.pac_y;
    let ev = s.step(0);
    assert!(ev & EV_DEATH != 0);
}

#[test]
fn ghost_house_single_active_counter() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    // Pinky already on his way out -> Inky holds the single active
    // counter; Clyde's stays at zero while Inky is preferred.
    s.ghosts[1].state = G_LEAVING;
    s.ghosts[2].state = G_HOUSE;
    s.ghosts[3].state = G_HOUSE;
    park_pac(&mut s, 2, 1);
    for _ in 0..8 {
        if s.step(0) & EV_DOT != 0 {
            break;
        }
    }
    assert!(s.ghosts[2].dot_counter >= 1, "Inky should hold the active counter");
    assert_eq!(s.ghosts[3].dot_counter, 0, "Clyde's counter is inactive while Inky waits");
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
    // Pinky releases immediately (L1 limit 0).
    assert_eq!(s.ghosts[1].state, G_LEAVING);
    // Inky needs 30 dots on his own counter (0 so far).
    s.step(0);
    assert_eq!(s.ghosts[2].state, G_HOUSE);
    s.ghosts[2].dot_counter = 30;
    s.step(0);
    assert_eq!(s.ghosts[2].state, G_LEAVING);
    s.ghosts[3].dot_counter = 60;
    s.step(0);
    assert_eq!(s.ghosts[3].state, G_LEAVING);
}

/// With no dots eaten, the shared idle timer force-releases the
/// preferred ghost every 240 frames (L1-4). Pac is parked in the
/// sealed interior pocket where he can't eat.
#[test]
fn house_idle_timer_releases_ghosts() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    s.pac_x = 88; // interior pocket's left edge - frozen, no dots inside
    s.pac_y = 116;
    s.pac_dir = Dir::Left;
    // Send Blinky the other way so he freezes at the pocket's right
    // edge instead of wandering into pac's tile.
    s.ghosts[0].dir = Dir::Right;
    s.ghosts[0].next_dir = Dir::Right;
    s.ghosts[1].state = G_HOUSE;
    s.ghosts[2].state = G_HOUSE;
    s.ghosts[3].state = G_HOUSE;
    s.step(0);
    assert_eq!(s.ghosts[1].state, G_LEAVING, "Pinky's 0 limit fires first");
    for _ in 0..250 {
        s.step(0);
    }
    assert_eq!(s.ghosts[2].state, G_LEAVING, "idle timer should free Inky");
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
    // 2px past the fruit center: the first move step lands pac's
    // center back on the fruit tile for the occupancy check.
    s.pac_x = s.fruit_x() + 2;
    s.pac_y = s.fruit_y();
    let before = s.score;
    let mut ev = 0;
    for _ in 0..8 {
        ev |= s.step(0);
        if ev & EV_FRUIT_EATEN != 0 {
            break;
        }
    }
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
    park_pac(&mut s, 1, 1);
    let mut ev = 0;
    for _ in 0..8 {
        ev |= s.step(0);
        if ev & EV_EXTRA_LIFE != 0 {
            break;
        }
    }
    assert!(ev & EV_EXTRA_LIFE != 0);
    assert_eq!(s.lives, 3);
}

#[test]
fn tunnel_wraps_pac() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    s.pac_x = 4; // left edge of the tunnel row
    s.pac_y = 14 * 8 + 4;
    s.pac_dir = Dir::Left;
    for _ in 0..20 {
        s.step(LEFT);
    }
    assert!(s.pac_x > 20 * 8, "pac should have wrapped to the right side");
}

#[test]
fn level_clear_advances_level() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    s.dots_left = 1;
    park_pac(&mut s, 1, 1); // dot at (1,1)
    let mut ev = 0;
    for _ in 0..8 {
        ev |= s.step(0);
        if ev & EV_LEVEL_CLEAR != 0 {
            break;
        }
    }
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
fn fright_expiry_does_not_reverse_ghosts() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    // Free ghost on the top corridor.
    s.ghosts[0].x = 60;
    s.ghosts[0].y = 12;
    s.ghosts[0].dir = Dir::Left;
    s.ghosts[0].next_dir = Dir::Left;
    s.ghosts[0].state = G_ACTIVE;
    // eat energizer -> fright (reversal is queued then applied at the
    // next tile entry)
    park_pac(&mut s, 1, 23);
    s.pac_dir = Dir::Left;
    for _ in 0..32 {
        s.step(0);
        if s.mode != M_FRIGHT && s.fright_timer == 0 {
            break;
        }
    }
    // Whatever direction he's in now must persist through fright
    // expiry - no reversal flag may be queued by the expiry itself.
    for _ in 0..6 * 60 + 4 {
        s.step(0);
    }
    assert!(!s.ghosts[0].pending_reverse, "fright expiry queued a reversal");
}

#[test]
fn ghosts_navigate_maze_and_reach_pac() {
    let mut s = Sim::new();
    into_play(&mut s);
    // Idle pac is prey: within ~45s at least one ghost should catch him
    // (proves house exit + tile navigation end-to-end).
    let mut died = false;
    for _ in 0..45 * 60 {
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
    assert!(died, "no ghost reached an idle pac in 45s");
}

#[test]
fn eyes_return_home_and_ghost_revives() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_pac(&mut s, 1, 23);
    park_ghosts(&mut s);
    for _ in 0..8 {
        if s.step(0) & EV_ENERGIZER != 0 {
            break;
        }
    }
    s.ghosts[0].x = s.pac_x;
    s.ghosts[0].y = s.pac_y;
    s.ghosts[0].dir = Dir::Right; // eyes head right, into open corridor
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

/// Housed ghosts veer left by default, right if a mode change
/// happened while they were inside.
#[test]
fn house_exit_veers_right_after_mode_change() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    s.ghosts[1].state = G_HOUSE;
    s.ghosts[1].x = 112;
    s.ghosts[1].y = 116;
    s.ghosts[1].dir = Dir::Down;
    // A mode wave flip while Pinky is inside -> exit_right.
    s.mode_timer = 1;
    s.tick_modes();
    assert!(s.ghosts[1].exit_right);
    // Force his release and wait for him to clear the door.
    s.ghosts[1].dot_counter = 60;
    for _ in 0..60 {
        s.step(0);
        if s.ghosts[1].state == G_ACTIVE {
            break;
        }
    }
    assert_eq!(s.ghosts[1].state, G_ACTIVE);
    assert_eq!(s.ghosts[1].dir, Dir::Right, "exit should veer right after mode change");
}

/// The famous safe spot: the upward alley at col 15 (right of spawn)
/// below the ghost house. Pac parked at its dead-end top facing north
/// is unreachable during normal play - the no-up tile at (15,23) blocks
/// pursuit from below, pac's UP facing scatters Pinky/Inky's targets
/// into walls via the overflow bug, and Clyde retreats inside 8 tiles.
/// (Arcade caveat: the 4th-scatter->chase switch ~84s can let Blinky
/// in from above, so the window is capped below that.)
#[test]
fn safe_spot_below_house_survives() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_pac(&mut s, 15, 23);
    // climb the alley; dead end at (15,20) leaves him facing Up
    // (dot-eat pauses slow the climb, so give it plenty of frames)
    for _ in 0..40 {
        s.step(UP);
    }
    assert_eq!(tile_of(s.pac_x, s.pac_y), (15, 20));
    assert_eq!(s.pac_dir, Dir::Up);
    // Ghosts idle-release (~4s each, no dots eaten) then roam through
    // several scatter/chase waves - none should ever touch him.
    for f in 0..4500 {
        s.step(0);
        assert_eq!(s.phase, P_PLAY, "pac died in the safe spot at frame {}", f);
    }
    // Arcade caveat: past the 4th scatter (~5050f) Blinky can enter
    // the alley from the row-20 corridor above. In our sim his
    // permanent-chase loop never routes there - held through 9000f.
    // Minor divergence in the failure window only.
    for f in 4500..9000 {
        s.step(0);
        if s.phase != P_PLAY {
            eprintln!("safe spot broken at frame {}", f);
            break;
        }
    }
    if s.phase == P_PLAY {
        eprintln!("safe spot held through 9000 frames");
    }
}

/// Sweep: park pac against every wall face in the maze, press each
/// open perpendicular direction, and verify he turns. Regression for
/// the dead-zone bug: a pac pinned at c-4 (left/up wall face) sat
/// outside the post-turn window and could never turn while stopped.
#[test]
fn blocked_pac_turns_onto_any_open_lane() {
    let dirs: &[(Dir, u32)] = &[
        (Dir::Left, LEFT),
        (Dir::Up, UP),
        (Dir::Right, RIGHT),
        (Dir::Down, DOWN),
    ];
    let dxy = |d: Dir| match d {
        Dir::Left => (-1, 0),
        Dir::Up => (0, -1),
        Dir::Right => (1, 0),
        Dir::Down => (0, 1),
    };
    let mut cases = 0;
    for ty in 1..30 {
        for tx in 1..27 {
            // house interior is unreachable - skip it
            if (13..=15).contains(&ty) && (10..=17).contains(&tx) {
                continue;
            }
            let mut probe = Sim::new();
            if probe.maze(tx, ty) == 1 {
                continue;
            }
            for &(d, dbit) in dirs {
                let (dx, dy) = dxy(d);
                if probe.maze(tx + dx, ty + dy) != 1 {
                    continue; // not a wall face
                }
                for &(w, wbit) in dirs {
                    if w == d {
                        continue;
                    }
                    let (wx, wy) = dxy(w);
                    // only real perpendicular escapes, not reversals
                    if wx == -dx && wy == -dy {
                        continue;
                    }
                    if probe.maze(tx + wx, ty + wy) == 1 {
                        continue;
                    }
                    cases += 1;
                    let mut s = Sim::new();
                    into_play(&mut s);
                    park_ghosts(&mut s);
                    park_pac(&mut s, tx, ty);
                    s.pac_dir = d;
                    for _ in 0..30 {
                        s.step(dbit); // push into the wall
                    }
                    for i in 0..40 {
                        s.step(wbit);
                        assert_eq!(s.phase, P_PLAY);
                        if s.pac_dir == w {
                            break;
                        }
                        assert!(i < 39, "no turn at ({},{}) facing {:?} pressed {:?}", tx, ty, d, w);
                    }
                    assert_eq!(s.pac_dir, w, "blocked at ({},{}) facing {:?}, {:?} never took", tx, ty, d, w);
                }
            }
        }
    }
    assert!(cases > 800, "sweep covered only {} cases", cases);
}

/// The arcade tracks fright per ghost: an eaten ghost's eyes return
/// home and the ghost regenerates NORMAL and lethal, even while the
/// fright timer still runs. Regression for the global-mode bug where
/// a regenerated ghost stayed edible and could be double-eaten.
#[test]
fn regenerated_ghost_is_lethal_mid_fright() {
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    // Eat the bottom-right energizer: fright flags on all bodied.
    park_pac(&mut s, 26, 23);
    let mut ev = 0;
    for _ in 0..10 {
        ev = s.step(0);
        if ev & EV_ENERGIZER != 0 {
            break;
        }
    }
    assert!(ev & EV_ENERGIZER != 0, "never reached energizer");
    assert_eq!(s.mode, M_FRIGHT);
    assert!(s.fright_timer > 0);
    for g in s.ghosts.iter() {
        assert!(g.frightened, "bodied ghost should be frightened");
    }
    // Eat ghost 1: park it on pac's tile.
    s.ghosts[1].x = s.pac_x;
    s.ghosts[1].y = s.pac_y;
    let ev = s.step(0);
    assert!(ev & EV_GHOST_EATEN != 0);
    assert_eq!(s.ghosts[1].state, G_EYES);
    assert!(!s.ghosts[1].frightened, "eaten ghost loses fright flag");
    // Regenerate: back on pac's tile active while fright timer runs.
    s.ghosts[1].state = G_ACTIVE;
    s.ghosts[1].x = s.pac_x;
    s.ghosts[1].y = s.pac_y;
    let ev = s.step(0);
    assert!(
        ev & EV_DEATH != 0,
        "regenerated ghost must kill, not be re-eaten"
    );
    assert_eq!(s.phase, P_DYING);
}

#[test]
fn ghost_eat_freezes_all_actors() {
    let mut s = Sim::new();
    while s.phase == P_READY {
        s.step(0);
    }
    // Stand on the (26,23) energizer so fright starts on the eat frame.
    s.pac_x = 26 * 8 + 4;
    s.pac_y = 23 * 8 + 4;
    let mut ev = 0;
    for _ in 0..10 {
        ev |= s.step(0);
    }
    assert!(ev & EV_ENERGIZER != 0);
    assert!(s.fright_timer > 0);
    // Drop a frightened ghost on pac: eaten, pause starts.
    s.ghosts[0].x = s.pac_x;
    s.ghosts[0].y = s.pac_y;
    s.ghosts[0].state = G_ACTIVE;
    let ev = s.step(0);
    assert!(ev & EV_GHOST_EATEN != 0);
    let fright_at_eat = s.fright_timer;
    let pac_at_eat = (s.pac_x, s.pac_y);
    let gx = s.ghosts[1].x;
    let gy = s.ghosts[1].y;
    // For the pause window nothing moves and the fright timer holds.
    for _ in 0..50 {
        s.step(0);
    }
    assert_eq!((s.pac_x, s.pac_y), pac_at_eat);
    assert_eq!(s.fright_timer, fright_at_eat);
    assert_eq!(s.ghosts[1].x, gx);
    assert_eq!(s.ghosts[1].y, gy);
    // After the pause, actors move again and fright resumes counting.
    for _ in 0..60 {
        s.step(0);
    }
    assert!(s.fright_timer < fright_at_eat);
}

#[test]
fn level_clear_advances_to_level_2() {
    let mut s = Sim::new();
    while s.phase == P_READY {
        s.step(0);
    }
    // One dot left; park pac on a surviving dot tile.
    s.dots_left = 1;
    s.pac_x = 2 * 8 + 4;
    s.pac_y = 1 * 8 + 4;
    let mut ev = 0;
    for _ in 0..10 {
        ev |= s.step(0);
    }
    assert!(ev & EV_LEVEL_CLEAR != 0, "last dot must fire EV_LEVEL_CLEAR");
    assert_eq!(s.phase, P_LEVEL_CLEAR);
    while s.phase == P_LEVEL_CLEAR {
        s.step(0);
    }
    assert_eq!(s.phase, P_READY);
    while s.phase == P_READY {
        s.step(0);
    }
    assert_eq!(s.level, 2);
    assert_eq!(s.dots_left, 244);
    assert_eq!(s.mode, M_SCATTER);
    assert_eq!(s.dots_eaten_level, 0);
    // Maze restored: the eaten tile holds a dot again.
    assert_eq!(s.maze(2, 1), T_DOT);
}

#[test]
fn tunnel_zone_boundary() {
    // Hardware-measured: cols 0-5 & 23-27 run at the tunnel pattern
    // (~0.5px/f); cols 6-22 are full speed.
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);

    // Ghost at col 22 moving left stays full speed through cols 22-18.
    s.ghosts[0].x = 22 * 8 + 4;
    s.ghosts[0].y = 14 * 8 + 4;
    s.ghosts[0].dir = Dir::Left;
    s.ghosts[0].next_dir = Dir::Left;
    let x0 = s.ghosts[0].x;
    for _ in 0..16 {
        s.step(0);
    }
    let fast = x0 - s.ghosts[0].x;
    assert!(fast >= 12, "col22 should be full speed, moved {}px", fast);

    // Ghost at col 23 moving right stays in the slow zone.
    s.ghosts[0].x = 23 * 8 + 4;
    s.ghosts[0].y = 14 * 8 + 4;
    s.ghosts[0].dir = Dir::Right;
    s.ghosts[0].next_dir = Dir::Right;
    let x0 = s.ghosts[0].x;
    for _ in 0..16 {
        s.step(0);
    }
    let slow = s.ghosts[0].x - x0;
    assert!(slow <= 10 && slow >= 4, "col23 should be ~0.5px/f, moved {}px", slow);
}

#[test]
fn fright_uses_rom_direction_stream() {
    use pacman_sim::fright_seq::FRIGHT_SEQ;
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    // Frightened ghost at an open junction; decisions consume the ROM
    // stream in order: FRIGHT_SEQ[0], [1], ... mapped up/right/down/left.
    s.ghosts[0].x = 13 * 8 + 4;
    s.ghosts[0].y = 20 * 8 + 4; // row 20 corridor
    s.ghosts[0].dir = Dir::Left;
    s.ghosts[0].next_dir = Dir::Left;
    s.ghosts[0].frightened = true;
    let map = |v: u8| match v {
        0 => Dir::Up, 1 => Dir::Right, 2 => Dir::Down, _ => Dir::Left,
    };
    let dxdy = |d: Dir| match d {
        Dir::Up => (0, -1), Dir::Right => (1, 0),
        Dir::Down => (0, 1), Dir::Left => (-1, 0),
    };
    let cw = |d: Dir| match d {
        Dir::Up => Dir::Right, Dir::Right => Dir::Down,
        Dir::Down => Dir::Left, Dir::Left => Dir::Up,
    };
    for k in 0..8usize {
        let d = s.choose_ghost_dir(0, 13, 20);
        let mut expect = map(FRIGHT_SEQ[k]);
        // rotate clockwise until a legal non-reverse exit
        for _ in 0..4 {
            let (dx, dy) = dxdy(expect);
            let c = s.maze(13 + dx, 20 + dy);
            if expect != Dir::Right && c != T_WALL && c != T_DOOR {
                break;
            }
            expect = cw(expect);
        }
        assert_eq!(d, expect, "fright pick #{k} diverged from ROM stream");
        s.ghosts[0].dir = d;
    }
}

#[test]
fn energizer_frame_ghost_still_kills() {
    // Hardware-verified: a live ghost sharing the energizer tile on
    // the eat frame kills pac; the fright still triggers (ghosts go
    // blue during the death animation).
    let mut s = Sim::new();
    into_play(&mut s);
    park_ghosts(&mut s);
    // Energizer at (1,23): park pac next to it, ghost ON the tile.
    park_pac(&mut s, 2, 23);
    s.pac_dir = Dir::Left;
    s.ghosts[0].x = 1 * 8 + 4;
    s.ghosts[0].y = 23 * 8 + 4;
    s.ghosts[0].dir = Dir::Left; // col 0 is a wall -> stays pinned
    s.ghosts[0].next_dir = Dir::Left;
    let mut ev = 0;
    for _ in 0..32 {
        ev |= s.step(LEFT);
        if ev & EV_DEATH != 0 || s.phase == P_DYING {
            break;
        }
    }
    assert!(ev & EV_DEATH != 0, "live ghost on energizer tile must kill");
    assert!(s.fright_timer > 0 || s.ghosts[1].frightened
        || s.ghosts[2].frightened || s.ghosts[3].frightened,
        "fright should still trigger during the death animation");
}

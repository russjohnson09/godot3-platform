//! Replay a MAME input trace against the sim and diff positions.
//! Segments split wherever MAME pac teleports >24px (death/respawn).
//! Usage: replay <mame_trace.csv>
use pacman_sim::sim::*;

fn main() {
    let args: Vec<String> = std::env::args().collect();
    let path = args.get(1).map(|s| s.as_str()).unwrap_or("D:/mame/mame_trace_h.csv");
    let data = std::fs::read_to_string(path).expect("read trace");

    let mut sim = Sim::new();
    while sim.phase == P_READY { sim.step(0); }

    let mut seg = 0usize;
    let mut prev_mx = -1i32;
    let mut prev_my = 0i32;
    let mut rows = 0usize;
    let mut err_sum = [0i64; 5];
    let mut err_max = [0i32; 5];
    let mut sim_deaths = 0usize;
    for line in data.lines() {
        let v: Vec<i32> = line.split(',').map(|t| t.parse().unwrap_or(0)).collect();
        if v.len() < 12 { continue; }
        let f = v[0];
        let (mx, my) = (v[2], v[3]);
        let jump = (mx - prev_mx).abs() + (my - prev_my).abs();
        if jump > 24 && prev_mx >= 0 {
            println!("seg{} f<{}: rows={} mean_err pac={} g={:?} max={:?} sim_deaths={}",
                seg, f, rows,
                if rows > 0 { err_sum[0] / rows as i64 } else { 0 },
                [err_sum[1]/rows.max(1) as i64, err_sum[2]/rows.max(1) as i64,
                 err_sum[3]/rows.max(1) as i64, err_sum[4]/rows.max(1) as i64],
                err_max, sim_deaths);
            seg += 1; rows = 0; err_sum = [0; 5]; err_max = [0; 5];
        }
        prev_mx = mx; prev_my = my;

        let ev = sim.step(v[1] as u32);
        if ev & EV_DEATH != 0 { sim_deaths += 1; }
        if sim.phase == P_READY { // ride out death/level resets silently
            while sim.phase == P_READY { sim.step(0); }
            prev_mx = -1; continue;
        }
        let sx = [sim.pac_x, sim.ghosts[0].x, sim.ghosts[1].x, sim.ghosts[2].x, sim.ghosts[3].x];
        let sy = [sim.pac_y, sim.ghosts[0].y, sim.ghosts[1].y, sim.ghosts[2].y, sim.ghosts[3].y];
        let ax = [v[2], v[4], v[6], v[8], v[10]];
        let ay = [v[3], v[5], v[7], v[9], v[11]];
        for i in 0..5 {
            let mut dx = (sx[i] - ax[i]).abs();
            if dx > 128 { dx = 256 - dx; } // tunnel wrap
            let d = dx + (sy[i] - ay[i]).abs();
            err_sum[i] += d as i64;
            if d > err_max[i] { err_max[i] = d; }
        }
        rows += 1;
    }
    println!("seg{}: rows={} mean_err pac={} g={:?} max={:?} sim_deaths={}",
        seg, rows, err_sum[0] / rows.max(1) as i64,
        [err_sum[1]/rows.max(1) as i64, err_sum[2]/rows.max(1) as i64,
         err_sum[3]/rows.max(1) as i64, err_sum[4]/rows.max(1) as i64],
        err_max, sim_deaths);
}

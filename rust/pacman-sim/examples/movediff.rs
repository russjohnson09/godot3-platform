//! Per-frame move/no-move comparison on the first aligned segment.
//! Isolates speed-pattern/pause diffs from pathing divergence.
use pacman_sim::sim::*;

fn main() {
    let data = std::fs::read_to_string("D:/mame/mame_trace_h.csv").unwrap();
    let mut sim = Sim::new();
    while sim.phase == P_READY { sim.step(0); }

    let mut pprev = (0i32, 0i32);
    let mut sprev = (0i32, 0i32);
    let mut mism = 0;
    let mut n = 0;
    for line in data.lines().take(148) { // seg before first death
        let v: Vec<i32> = line.split(',').map(|t| t.parse().unwrap_or(0)).collect();
        if v.len() < 12 { continue; }
        let f = v[0];
        sim.step(v[1] as u32);
        if sim.phase == P_READY { continue; }
        let m = (v[2], v[3]);
        let s = (sim.pac_x, sim.pac_y);
        if n > 0 {
            let mm = m != pprev;
            let sm = s != sprev;
            if mm != sm {
                mism += 1;
                if mism <= 30 {
                    println!("f{}: mame={} sim={}  pac sim=({},{}) mame=({},{}) inp={}",
                        f, mm, sm, s.0, s.1, m.0, m.1, v[1]);
                }
            }
        }
        pprev = m; sprev = s; n += 1;
    }
    println!("move mismatches: {}/{}", mism, n);
}

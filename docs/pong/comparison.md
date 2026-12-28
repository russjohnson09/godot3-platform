# Extension vs engine physics: comparison plan

Same game, two backends - the deltas are the point.

## To measure

- **Pi frame cost**: `pi-playtest.sh` perf[engine] fps + perf[os]
  cpu on both scenes at identical ball speed; also a stress variant
  (N balls) to find the per-object cost slope. Baseline first after
  the PSU fix - current numbers are throttle-floored.
- **Correctness**: scripted rally - serve at a fixed angle, assert
  bounce positions match between backends frame-for-frame (both take
  fixed dt, so they should agree within float error).
- **Code size/ownership**: LOC in the sim + binding vs the physics
  script; where would a rule change land?

## Expected differences to verify, not assume

- Ball speed ceiling before tunneling (physics backend);
  the Rust sim has no ceiling but also no swept collision - check its
  step behavior at the same speeds for fairness.
- Physics server jitter vs exact arithmetic.
- What a Pi build costs per backend (cargo aarch64 toolchain vs nothing).

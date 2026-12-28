# TODO

- [ ] Windows installer — package `godot/builds/windows/godot3-platform.exe` (+ `.pck`) into an installer (e.g. Inno Setup or NSIS) once the Windows export is stable.
- [x] FRT templates for Pi — `scripts/fetch-frt.sh` downloads FRT 3.6.3-1-trixie arm64 into `templates/frt/`; the `Raspberry Pi` preset uses them as `custom_template/*`. Verified running via KMS/DRM. See docs/platforms/raspberry-pi.md.
- [ ] CI — once the repo has a remote, run `scripts/run-tests.sh` + `scripts/build-all.sh` on pushes.
- [ ] CREDITS file — needed once the first attribution-required (CC-BY etc.) asset lands; ship it with builds. See docs/assets/licensing.md.
- [ ] Pi performance baseline — once a playable scene exists, measure fps + RAM on the Pi 3B against the target in docs/quality/goals.md (60 fps @ 240×160, <512 MB).
- [ ] Pong game using Godot physics — paddles move up/down and also rotate slightly to angle returns and "flick" the ball (rotation imparts direction/extra energy on contact). Candidate playable scene for the Pi perf baseline above.
- [ ] Platformer level 1 (Mega Man Zero-like) — original character (OC) with own graphics, sound, and gameplay. Level 1 introduces all major mechanics (run/dash, jump, wall mechanics, attack). Dialogue uses a corner mugshot portrait like Mega Man ZX Advent. Second candidate playable scene for the Pi perf baseline.

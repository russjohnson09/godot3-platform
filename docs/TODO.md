# TODO

- [ ] Pac-Man sim frame-exactness - six known deltas vs the arcade (fixed-point positions, 60.61 Hz timebase, cornering window, ghost lookahead, sprite-box collision, decision tie-break order). See docs/pacman/faithful-sim.md#known-deltas-vs-the-arcade-todo.
- [ ] Android touch controls - CanvasLayer + TouchScreenButton overlay in the expanded canvas margins (`stretch=2d/expand`); uses existing InputMap actions, invisible on non-touch devices. Layout + sprites proven in `scenes/tests/touch_controls_test.tscn`; remaining: production autoload + backdrops. See docs/platforms/android-touch-controls.md.
- [x] Windows installer - `scripts/build-windows-installer.sh` packages the Windows export into `godot3-platform-setup.exe` via NSIS (`installer/godot3-platform.nsi`); CI uploads it as `godot3-platform-windows-installer`. See docs/development/builds.md.
- [x] Linux installer - `scripts/build-linux-installer.sh` packages the Linux export into a self-extracting `godot3-platform-installer.run` (`installer/godot3-platform-linux-installer.sh` + tar.gz); CI uploads it as `godot3-platform-linux-installer`. See docs/development/builds.md.
- [x] FRT templates for Pi - `scripts/fetch-frt.sh` downloads FRT 3.6.3-1-trixie arm64 into `templates/frt/`; the `Raspberry Pi` preset uses them as `custom_template/*`. Verified running via KMS/DRM. See docs/platforms/raspberry-pi.md.
- [x] CI - `.github/workflows/build.yml` runs `scripts/run-tests.sh` + `scripts/build-all.sh` on pushes/PRs. See docs/development/ci.md.
- [x] CREDITS file - `godot/CREDITS.txt` ships with builds; first CC-BY asset (GothicVania Cemetery pack) landed. See docs/assets/licensing.md.
- [ ] Pi performance baseline - once a playable scene exists, measure fps + RAM on the Pi 3B against the target in docs/quality/goals.md (60 fps @ 240x160, <512 MB).
- [ ] Pong game using Godot physics - paddles move up/down and also rotate slightly to angle returns and "flick" the ball (rotation imparts direction/extra energy on contact). Candidate playable scene for the Pi perf baseline above.
- [ ] Platformer level 1 (Mega Man Zero-like) - original character (OC) with own graphics, sound, and gameplay. Level 1 introduces all major mechanics (run/dash, jump, wall mechanics, attack). Dialogue uses a corner mugshot portrait like Mega Man ZX Advent. Second candidate playable scene for the Pi perf baseline.
- [ ] Character animations and sound effects - sprite animations for the OC (idle, run, dash, jump, wall mechanics, attack) plus WAV SFX wired to actions. See docs/design/art-direction.md and docs/design/audio.md.

# TODO

- [ ] Windows installer — package `godot/builds/windows/godot3-platform.exe` (+ `.pck`) into an installer (e.g. Inno Setup or NSIS) once the Windows export is stable.
- [ ] FRT templates for Pi — build or download FRT (KMS/DRM) binaries for Godot 3.6 arm64 and set them as `custom_template/*` in the `Raspberry Pi` export preset. See docs/platforms/raspberry-pi.md.
- [ ] CI — once the repo has a remote, run `scripts/run-tests.sh` + `scripts/build-all.sh` on pushes.
- [ ] CREDITS file — needed once the first attribution-required (CC-BY etc.) asset lands; ship it with builds. See docs/assets/licensing.md.
- [ ] Pi performance baseline — once a playable scene exists, measure fps + RAM on the Pi 3B against the target in docs/quality/goals.md (60 fps @ 240×160, <512 MB).

# Pi playtest log review - 2026-12-28 21:35 UTC

Findings from reviewing `playtest-20261228-212325.log` (46 s game run on
Pi 3B, commit `4c652e7`), verified against `playtest-20261228-213337.log`
(15 s `graphics_test` run under the patched monitor). Both full logs are
committed alongside this file.

## Findings

1. **Export data files missing - fixed.** The 21:18 run failed to open
   `characters.json` inside the .pck (`.json` is not an engine resource,
   so `export_filter="all_resources"` skipped it). SpriteFrames came out
   empty - ~950 `no animation with name` errors, invisible sprite. Fixed
   by `include_filter="*.json,*.txt"` on all presets (`4c652e7`); the
   21:23 log is error-free.

2. **Active under-voltage throttling (hardware).** `throttled=0x50005`
   on every `perf[os]` sample = undervolt + throttle currently active.
   fps declined 40 -> 26 over the run. The PSU/cable cannot sustain load;
   re-baseline on a known-good 5V/2.5A supply before any perf work - the
   fps numbers cannot be attributed to game cost while this is set.

3. **perf[os] measured the wrong process - fixed.** `cmd | tee &` put
   tee's PID in `$!`, so cpu/mem sampled tee (0.0% while the game ran
   ~30 fps). Monitor now uses `exec` + process substitution and logs
   real game cpu/mem/rss.

4. **static_mem was a dead metric - removed.** `OS.*_memory_usage()` is
   compiled out of release templates (always 0.0MB). `perf[engine]` is
   fps-only; RSS in `perf[os]` covers memory.

5. **graphics_test monitoring - added.** `--seconds N` auto-terminates
   (standalone test scenes have no quit key) and a bare scene name maps
   to `res://scenes/tests/<name>.tscn`. Verified:
   `./scripts/pi-playtest.sh --no-build --seconds 15 graphics_test`
   logged `sprites=200`, fps ~34-35, cpu ~55-65%, rss ~122MB - still
   under active throttling, so treat as a lower bound.

6. **Pre-existing test flake (unrelated).** `test_player.gd`
   `test_swap_to_hero_melee_no_shot` fails on the clean tree under
   xvfb/llvmpipe: the hero attack frame event must land within 12
   physics frames (~0.2 s) and misses on slow renderers. Worth widening
   the window or keying off the event itself.

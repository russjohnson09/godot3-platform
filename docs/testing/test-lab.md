# Test lab

Capability/perf scenes to find platform limits early. `main.tscn` is the
lab - run the project and switch tests with **1-5**; **q** quits.

## Run a single scene directly

Any scene can be the entrypoint - pass it as a positional arg and
`run/main_scene` is ignored:

```
./godot3-platform.arm64 "res://scenes/tests/physics_test.tscn"
```

Works on every export (Pi/FRT, Windows, X11) and editor runs. Note the
1/2/3 switcher and **q** quit live in the test-lab scene - a scene launched
directly only gets quit via `FRT_EXIT_SHORTCUT` (Pi) or window close.

On the Pi, run a scene under the playtest monitor (game cpu/mem/temp/
throttle + fps sampled into the log; `--seconds` kills it for you since
a standalone test scene has no quit key):

```
./scripts/pi-playtest.sh --no-build --seconds 60 graphics_test
```

| Key | Scene | Stress | Controls |
|---|---|---|---|
| 1 | `graphics_test.tscn` | N scripted sprites bouncing | Up/Down = +/-50 |
| 2 | `physics_test.tscn` | N `RigidBody2D` balls in a walled box | Up/Down = +/-10 |
| 3 | `audio_test.tscn` | WAV voices, overlap, positional pan | A = beep, S = x10, L = loop |
| 4 | `character_test.tscn` | Player anim/SFX example (`scenes/player.tscn`) | arrows/A,D move, Z/Space jump, X fire/attack, C/Shift dash, V swap character |
| 5 | `anim_viewer.tscn` | Player animation viewer (1x + 2x preview) | <-/-> cycle anim, Space replay, F flip, S sfx |
| 6 | `credits.tscn` | CREDITS.txt slow vertical scroll | - |
| 7 | `sprite_gallery.tscn` | All asset strips/images on one pannable canvas | arrows pan, ,/. zoom, R reset |
| 8 | `anim_editor.tscn` | **Deprecated** - axis/event authoring moved to Modular Sprite Editor (`characters.mse.json` -> `mse-to-characters.sh`); this scene is slated for removal (see TODO). Per-frame axis + frame-event editor (saves `anim_offsets.json` + `characters.json`; dirty edits autosave on exit so 8<->4 round-trips stay live). Widens the window - left 240x160 is the exact in-game render, right panel holds the UI | ,/. anim, Space frame, arrows nudge (Shift x5), A play, R reset, E edit frame event (Enter commit, Esc cancel), F flip, V char, W save |
| 9 | `hitbox_editor.tscn` | **Deprecated** - box/event authoring moved to Modular Sprite Editor; slated for removal (see TODO). Mouse-driven hit/hurt box + event workbench (writes `characters.json`). Standalone-friendly: opens its own 900x720 window at native UI resolution with a 240x160-accurate preview viewport | drag empty = draw box, drag inside box = move, panel: char/anim/frame pickers, hit/hurt kind, apply-to-all-frames, clear, event assign; W save |
| 0 | `bitmap_font_test.tscn` | BitmapFont (.fnt) preview: gradient score-red/score-blue | arrows/dpad cycle font, q/sel quit |
| M | `melee_arena.tscn` | Hero vs a killable enemy placed in the scene - no spawn script; attack `hit` rects vs enemy `hurt` rects (one hit per swing, integer HP). Enemies are `enemy.tscn` instances with `character`/`hp`/`patrol_*` exports | arrows/A,D move, Z/Space jump, X attack, C/Shift dash, V swap |

HUD shows live fps + worst fps per 0.5 s window.

## Targets

- Graphics: start at 200 sprites; on the Pi, watch where fps drops below 60
- Physics: start at 100 bodies; RigidBody2D count is the likely Pi limiter
- Audio: confirms WAV decode, ~10+ simultaneous voices, AudioStreamPlayer2D panning

## Notes

- Test assets are generated (`test_sprite.png`, `beep.wav`), CC0; the player
  sprites and SFX come from OGA packs - see `docs/assets/manifest.md`
- GUT smoke-covers the scenes (`godot/test/test_test_lab.gd`): loads each,
  runs a frame, checks `get_status()`

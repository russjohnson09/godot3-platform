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
| 4 | `character_test.tscn` | Player anim/SFX example (`scenes/player.tscn`) | arrows/A,D move, Z/Space jump, X attack, C/Shift dash |
| 5 | `anim_viewer.tscn` | Player animation viewer (1x + 2x preview) | <-/-> cycle anim, Space replay, F flip, S sfx |
| 6 | `credits.tscn` | CREDITS.txt slow vertical scroll | - |
| 7 | `sprite_gallery.tscn` | All asset strips/images on one pannable canvas | arrows pan, ,/. zoom, R reset |
| 8 | ~~`anim_editor.tscn`~~ | **Removed** - axis/event authoring lives in Modular Sprite Editor (`characters.mse.json` -> `mse-to-characters.sh`) | - |
| 9 | ~~`hitbox_editor.tscn`~~ | **Removed** - box/event authoring lives in Modular Sprite Editor | - |
| 0 | `bitmap_font_test.tscn` | BitmapFont (.fnt) preview: gradient score-red/score-blue | arrows/dpad cycle font, q/sel quit |
| P | `poc_level.tscn` | Dressed POC of the platformer loop - cemetery parallax, tiled ground, prop sprites, six enemy types, moving platforms, mixed BitmapFont/DynamicFont HUD (font coverage) | same as melee arena |
| M | `melee_arena.tscn` | Hero vs a killable enemy placed in the scene - no spawn script; attack `hit` rects vs enemy `hurt` rects (one hit per swing, integer HP). Enemies are `enemy.tscn` instances with `character`/`hp`/`patrol_*` exports. Low ceiling mid-floor: standing can't fit - dash to slide under (slide continues until there's headroom) | arrows/A,D move, Z/Space jump, X attack, C/Shift dash (slide) |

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

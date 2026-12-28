# Android touch controls

Use the extra width on wide phone screens for RetroArch-style touch
buttons, with zero rendering changes on the Game HAT / Pi target.

## Key mechanism: stretch `2d` + aspect `expand`

The project renders a fixed **240x160** base with
`window/stretch/mode="2d"` + `window/stretch/aspect="expand"`.

Important discovery from prototyping: under `aspect="keep"` the
pillarbox bars are **window padding, not drawable canvas** - the root
viewport only covers the content rect and canvas items positioned in the
bars are clipped (verified: `get_visible_rect()` stays `(0,0,240,160)`
and a sprite at canvas x=-60 does not render). `viewport` mode has the
same limit.

`aspect="expand"` instead **grows the canvas** to the window's aspect:

- Game HAT 480x320: aspects equal (3:2) - canvas stays exactly 240x160,
  render is unchanged.
- Phone 2400x1080: canvas becomes ~355x160 - the ~115 extra canvas units
  are real drawable space that hosts the control clusters.
- Portrait 1080x2400: canvas becomes 240x~533 - controls anchor in the
  bottom region instead. Same overlay, different anchor.
- `mode="2d"` (vs `viewport`) renders at window resolution, so the
  button sprites stay crisp in the expanded area.

The extra space shows more of the game world - it is not dead space
like the bars under `keep`. Controls overlay the expanded area at the
screen edges (the standard mobile layout); a dim backdrop panel behind
each cluster keeps them readable over the world.

## Approach

**`TouchScreenButton` cluster on a `CanvasLayer`**, laid out in canvas
units against `get_viewport().get_visible_rect()`:

```
TouchControls (scenes/touch_controls.tscn - instanced anywhere;
               preview in scenes/tests/touch_controls_test.tscn)
+- CanvasLayer (above the game)
   +- LeftCluster   - D-pad in the left margin
   |   +- TouchScreenButton -> move_up/left/right/down
   |   +- TouchScreenButton -> select (below the pad)
   +- RightCluster  - action diamond + pill in the right margin
       +- TouchScreenButton -> dash (X), fire (Y), swap_character (A), jump (B)
       +- TouchScreenButton -> start (below the diamond)
```

Platform model is "Pi vs not Pi" (`is_pi()` = `OS.has_feature("FRT")`,
the export template's feature tag): the Pi build has no pad; every other
build - Android and the desktop test builds - instances it with
`visibility_mode=VISIBILITY_ALWAYS`. `export var visibility_mode`
defaults to `touchscreen only` for direct use. Emits
`game_area_changed` (canvas rect of the centered 240x160 area) so hosts
can align a game view.

- `TouchScreenButton.action` feeds the **existing InputMap actions**
  directly - `Input.get_axis()` / `is_action_just_pressed()` in
  `player.gd` work unchanged. No gameplay code touched.
- Multitouch is per-button - D-pad + jump at the same time works.
- `passby_press` gives slide-between-buttons thumb feel.
- `pause_mode=PROCESS` (children inherit) + layer 15 - above the pause
  menu (layer 10), so the pad stays visible and live while paused;
  d-pad/select/start navigate the pause menu.
- Black `ColorRect` panels fill the pad areas (margin columns, or the
  below-game band in portrait) so game sprites never bleed under the
  buttons; none in the no-margin bottom-corner overlay.
- Clusters clamp into `get_visible_rect()` intersected with
  `OS.get_window_safe_area()`
  (converted window px -> canvas units), so notch/hole-punch and gesture
  bars never cover a button; on desktop the safe area is the full window.
- New InputMap actions added: `move_up` (up arrow, W), `move_down`
  (down arrow, S), `select` (Backspace), `start` (Enter) - keyboard
  bindings keep HAT GPIO keys and desktop working.

## Buttons and art

Using **EverCrazy Onscreen Controls** (CC0, OGA): 20 sprites in
`godot/assets/ui/touch/` (`dpad_{up,down,left,right}`,
`btn_{a,b,x,y,select,start}` + `_pressed` for each). Registered in
`docs/assets/manifest.md`. Dark navy palette - recolor/tint if too
muted over the world.

## Test scene

`scenes/tests/touch_controls_test.tscn` - placeholder game view (bg +
sprite + border frame inside the centered 240x160 area) with the full
control layout in the side margins. Run standalone on Windows: it
widens the window to 1440x480 so the margins appear (deferred - 
`current_scene` is unset during `_ready`). Mouse clicks drive the
buttons via `input_devices/pointing/emulate_touch_from_mouse=true` in
`project.godot` - it must be a startup setting: the flag is read once at
boot in `main.cpp` and is not exposed to GDScript at runtime. Harmless
globally: GUI still receives normal mouse events; the setting only adds
synthesized ScreenTouch copies. Pressed buttons swap to their `_pressed` sprite and dim
(self_modulate 0.55) for clear feedback; HUD shows live held actions.
`q` quits.

GUT coverage in `test/test_touch_controls.gd` - asserts all 10 buttons
build and that an `InputEventScreenTouch` on the B button presses and
releases `jump` (button `_input` called directly: viewport event
injection is unreliable for release events).

## Cost on the Pi build

Zero visible change: `is_pi()` (`OS.has_feature("FRT")`) skips
instancing entirely, and equal aspect on 480x320 keeps the canvas at
240x160. `mode="2d"` skips the offscreen-render+blit pass that
`viewport` mode does, so it is if anything slightly cheaper.

## Decided

- Platform tiers: Pi (FRT) is the main release - no pad, native
  240x160; phone is secondary - pad always on; Windows/Linux is the
  test tier - pad always on + wide window so the margins exist.
- Layout: D-pad + Select left; action diamond + Start right.
- Always visible on every non-Pi build; instanced per-scene for now
  (autoload still an option when gameplay scenes want it).
- `stretch/aspect="expand"` - required for the extra canvas to be
  drawable; Pi output identical.

## Open questions

- What `start`/`select` should do in game (pause menu? level select?).
- Button tint/opacity and dim backdrops over the world (test on a real
  phone).
- Portrait layout tuning.

## Implementation status

- [x] Stretch settings: `mode="2d"` + `aspect="expand"`.
- [x] InputMap actions `move_up`, `move_down`, `select`, `start`.
- [x] Button sprites + manifest entry.
- [x] Reusable `scenes/touch_controls.tscn` component (buttons, layout,
      safe-area clamps, press feedback, `game_area_changed` signal).
- [x] `scenes/tests/touch_controls_test.tscn` preview wrapper + GUT test.
- [x] `raspberry_pi_startup` (now the main scene) instances the overlay
      on every non-Pi build, widens the desktop window to 1440x480 so
      the margins exist, and centers its HUD via `game_area_changed`.
      Menu input uses action events (`_unhandled_input` +
      `is_action_pressed`) so d-pad/buttons and keys both navigate.
- [x] `raspberry_pi_font_test` instances the overlay the same way;
      `select` quits back out so touch users can leave the scene.
- [x] `game_start` (title screen, first Pi-menu option) and
      `scenes/tests/character_test.tscn` have the overlay. Gameplay
      scenes shift their world root (and parallax `CanvasLayer.offset`)
      into `game_area` so margins stay clear.
- [x] Black backdrop panels behind clusters + `pause_mode=PROCESS`
      (pad stays live over the pause menu; layer 15 > menu's 10).

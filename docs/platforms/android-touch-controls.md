# Android touch controls (plan)

Use the pillarbox margins on wide phone screens for RetroArch-style
touch buttons, with zero rendering changes on the Game HAT / Pi target.

## Why this works for free

The project renders a fixed **240x160** viewport with
`window/stretch/mode="viewport"` + `window/stretch/aspect="keep"`.
Godot preserves the 3:2 aspect and fills the leftover area with bars:

- Game HAT 480x320: exact 2x scale, no bars (unchanged).
- Phone 2400x1080 (~20:9): content is 1620x1080, leaving ~390px of
  pillarbox per side - the touch-control space.
- Portrait 1080x2400: content fills width, controls sit in the bottom
  letterbox instead. Same overlay, different anchor.

The bars are part of the root viewport's screen space, so a screen-space
`CanvasLayer` can draw controls into them without touching the game's
rendering path at all.

## Recommended approach

**Overlay CanvasLayer + `TouchScreenButton` nodes** (Godot 3's built-in
node for exactly this):

```
TouchControls (autoload or child of gameplay scenes)
+- CanvasLayer (screen space, above the game)
   +- LeftCluster   - anchored in left pillarbox margin
   |   +- TouchScreenButton -> "move_left"
   |   +- TouchScreenButton -> "move_right"
   +- RightCluster  - anchored in right pillarbox margin
       +- TouchScreenButton -> "jump"
       +- TouchScreenButton -> "dash"
       +- TouchScreenButton -> "fire"
```

- `TouchScreenButton.action` feeds the **existing InputMap actions**
  directly - pressing one emits an `InputEventAction`, so
  `Input.get_axis()` / `is_action_just_pressed()` in `player.gd` work
  unchanged. No gameplay code touched.
- `visibility_mode="touchscreen only"` (the default) hides the whole
  overlay on non-touch devices - Pi, desktop, and CI see literally
  nothing. This is what guarantees "no change on the main target."
- Multitouch is per-button - D-pad + jump at the same time works, like
  RetroArch overlays.
- `passby_press` on the directional buttons gives slide-between-buttons
  thumb feel instead of discrete taps.

Layout math (in the overlay's `_ready`, once):
`scale = min(win_w/240, win_h/160)`; pillarbox margin =
`(win_w - 240*scale)/2` (or vertical equivalent for portrait). Cluster
controls anchor inside those margin rects. Recompute on
`NOTIFICATION_WM_SIZE_CHANGED` (rotation).

## Rejected alternative

**Viewport-in-ViewportContainer + `stretch/aspect="expand"`** - put the
game in a fixed-size Viewport and lay out controls as siblings in real
UI space. More layout control, but it restructures the rendering for
every platform and forces all scenes through a Viewport - violates the
"don't change the main target" constraint. The overlay gives the same
result additively.

## Buttons and art

Buttons need pixel-art sprites (D-pad cluster + round A/B/C buttons) at
low opacity over the bars, matching `docs/design/art-direction.md`.
Any new art must pass `docs/assets/licensing.md` and register in
`docs/assets/manifest.md`. RetroArch's overlay packs are a style
reference, not a source.

## Open questions

- Exact cluster layout: 4-way D-pad vs. 2-button left/right pad; is a
  `quit`/pause button needed on-screen.
- Show controls only on Android (`OS.get_name()`) or any touchscreen
  (laptop touchscreens too)?
- Desktop testing: `emulate_touch_from_mouse` lets mouse clicks drive
  the buttons; decide whether to leave a debug toggle.
- Placement: autoload (works everywhere incl. test scenes) vs. only
  gameplay scenes. Autoload is simplest and self-hides.

## Implementation sketch (not started)

1. `scenes/touch_controls.tscn` - CanvasLayer + Control + button cluster.
2. Button textures + manifest entries.
3. Autoload registration in `project.godot`.
4. Layout script computing pillarbox margins at startup/resize.
5. GUT test: scene loads, buttons hidden without touchscreen,
   `InputEventScreenTouch` injection toggles action state.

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
node for exactly this), autoloaded so it is always present on Android:

```
TouchControls (autoload)
+- CanvasLayer (screen space, above the game)
   +- LeftCluster    - D-pad anchored in left pillarbox margin
   |   +- TouchScreenButton -> "move_left" / "move_right"
   |   +- (up/down only if a scene needs them)
   +- RightCluster   - action buttons anchored in right margin
       +- TouchScreenButton -> "jump" (A)
       +- TouchScreenButton -> "dash" (X)
       +- TouchScreenButton -> "fire" (B)
       +- TouchScreenButton -> "select" beside the cluster
       +- TouchScreenButton -> "start"/"quit" centered below
```

Layout: D-pad left, Select + action buttons right, Start below -
SNES-style, per the design decision.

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

Button sprites must be pixel-art at low opacity over the bars, matching
`docs/design/art-direction.md`. Any new art must pass
`docs/assets/licensing.md` and register in `docs/assets/manifest.md`.

Candidates surveyed (all CC0 unless noted, downloads in
`local/touch-controls-candidates/`):

| Pack | Contents | Fit |
|---|---|---|
| **EverCrazy Onscreen Controls** (OGA) | 9-state D-pads (incl. diagonals), ABXY + XOST, Start/Select/Pause, Big+Small, **pressed states for all** | Best single source - covers the whole layout, no attribution |
| Pixel Arcade Buttons (OGA, OptimusGnu) | 32px arcade buttons incl. SFC-labeled ABXY + depressed frames, DawnBringer palette | Brighter action buttons; no D-pad - pair with EverCrazy pad |
| Pixel virtual gamepad (OGA, Rombus) | Blue retro overlay: arrows, letter buttons, TALK/READ/PAUSE labels | Purpose-built but wrong labels; would need edits |
| Pixel SNES Controller Pack (itch.io, Dead Revolver) | SNES+SFC face buttons, D-pad, Select & Start, shoulders, animated | Closest SNES match but paid (~$1-2, CC0 once bought) |
| Kenney Mobile Controls (OGA) | 45 sprites, 8 styles, icons, SVG | Modern flat style - clashes with pixel direction |

Recommendation: **EverCrazy** as the base; recolor/tint if the dark
palette reads too muted over the bars. The $1 SNES pack is the upgrade
path if authentic SNES-labeled buttons matter.

## Cost on the Pi build

Effectively zero, and literally zero with a guard:

- `TouchScreenButton` with `visibility_mode="touchscreen only"` renders
  nothing and processes no input on non-touch devices - the Pi sees a
  handful of idle nodes only.
- For literal-zero, the autoload can skip instancing entirely when
  `OS.get_name() != "Android"` (FRT/Pi reports no touchscreen), so the
  overlay costs nothing on the main target.

## Decided

- Layout: D-pad left; Select + action buttons right; Start below.
- Always visible on Android; autoloaded (not per-scene).
- Pi/desktop unaffected (visibility_mode or the OS-name guard above).

## Open questions

- Which InputMap actions Start/Select map to (`quit`? a future
  `pause`/`menu` action?).
- Button tint/opacity over the bars (test on a real phone).
- Desktop testing: `emulate_touch_from_mouse` lets mouse clicks drive
  the buttons; decide whether to leave a debug toggle.

## Implementation sketch (not started)

1. `scenes/touch_controls.tscn` - CanvasLayer + Control + button cluster.
2. Button textures + manifest entries.
3. Autoload registration in `project.godot`.
4. Layout script computing pillarbox margins at startup/resize.
5. GUT test: scene loads, buttons hidden without touchscreen,
   `InputEventScreenTouch` injection toggles action state.

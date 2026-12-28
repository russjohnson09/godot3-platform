# Pong design (shared)

Classic single-screen Pong at the project's native 240x160. Both
implementations present identically - same sprites, same controls,
same sounds. Only the simulation backend differs.

## Rules

- Ball serves from center toward the player who was just scored on
- Paddle contact reflects the ball; hit position on the paddle sets
  the return angle (center = flat, edges = steep, capped ~60 deg)
- Top/bottom walls reflect the ball
- Ball exiting left or right = point for the other side; serve resets
- First to 11 wins, then a win banner + restart on `start`

## Presentation

- `paddle-blue.png` (left) vs `paddle-red.png` (right), 8x18 small
  variant; `-big` reserved for a handicap option
- `balls.png` sheet - fixed frame, no ball spin
- `tiles.png` border tiles frame the court; center net drawn as a
  dashed line (2px, every 6px)
- Score in `score-blue.fnt` / `score-red.fnt` BitmapFonts, one digit
  cluster per side of the net
- SFX: `paddle.wav` on paddle contact, `wall.wav` on top/bottom,
  `score.wav` on a point

## Controls

- P1 (left): `move_up`/`move_down` (arrows or left d-pad)
- P2 (right): AI by default - tracks the ball with a capped speed so
  it is beatable. `1` toggles 2P mode: P1 takes W/S keys, P2 takes
  the arrow keys (raw scancodes, no input-map changes)
- `start`/`select`: opens the shared pause menu (instructions shown
  there via `controls_text`, hidden during play); its `title_scene`
  points at `raspberry_pi_startup.tscn` so it returns to the Pi boot
  menu. `start` also restarts after a win; `quit` exits directly

## Fixed update

Ball + paddle logic runs in `_physics_process` (60 Hz) in both
implementations - same timestep, so behavior differences come from
the simulation, not the clock.

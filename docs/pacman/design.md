# Shared design — both implementations

Goal: recreate the original arcade Pac-Man. Both variants show the same
maze, same rules, same UI — the difference is only where ghost
navigation logic lives.

## Maze

- 28 x 31 tile grid, faithful layout (including the horizontal tunnel
  rows and the ghost house with its door). Layout is stored as data
  (row strings) so both implementations read identical geometry.
- 240 dots + 4 energizers = 244 pellets.
- Screen fit: 240x160 canvas, maze is portrait — ~5px tiles
  (140x155 maze) centered, side margins hold score/lives/level HUD.

## Rules (shared)

- Pac-Man: tile movement, queued turns, faster with mouth empty,
  slower while eating.
- Energizers frighten ghosts for a level-scaled duration (flashing
  near the end); eating a frightened ghost yields 200/400/800/1600
  chained per energizer.
- Fruit appears under the ghost house at 70 and 170 pellets, worth
  the arcade amount for the level symbol.
- Extra life at 10,000. Start with 3 lives.
- Death: contact with a non-frightened ghost; animate, deduct a life,
  re-deal positions. Game over at 0 lives.

## Controls

- arrows / d-pad / touch stick steer (turns are queued until the next
  valid tile, like the arcade).
- `start`/`select` pause menu; `q`/`quit` exit.
- Same pause-menu wiring as pong (`title_scene` back to the Pi menu).

## Presentation

- Lookalike assets only — the actual arcade sprites/sounds are Namco
  property, so all art is open-license approximations (see
  `docs/assets/manifest.md`). The maze layout itself is recreated as
  data, not copied art.
- Sprites (`godot/assets/pacman/`, Blitzblaster "Pacman Tiles", CC0):
  `pac.png`, `ghost1-4.png` + `ghost*b.png` alt-anim frames,
  `block1-3.png` wall pieces, `dot.png` / `dotitem.png` pellets,
  `cherry.png` / `banana.png` fruit. All 64x64, scaled down to tile
  size at draw time. Frightened ghosts are a runtime `modulate` tint
  (no dedicated sprite in the pack).
- Audio: `wakka.wav` + `pacman-bgm.ogg` (remaxim, CC BY-SA 3.0 —
  credited in `CREDITS.txt`); death/fruit/ghost-eaten/extra-life/
  start/frightened are generated square-wave WAVs.

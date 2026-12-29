# Platformer TODO

Work items toward a playable Mega Man Zero-like platformer. The hero
is the single playable character; enemies are `enemy.tscn` instances.
Pipeline (MSE -> `mse-to-characters.sh` -> `characters.json`), the
hit/hurt box model, and `melee_arena.tscn` are done - what remains is
the game around them.

## Damage loop (blocks a playable game)

- [ ] Player HP + `take_damage` + `hurt` anim + death/game-over -
  `player.gd` has no HP today; the authored `hurt` anim never plays.
  Integer steps per `design/combat.md`.
- [ ] Enemy contact damage - convention agreed: an enemy's `hurt`
  rect doubles as its contact-damage box unless a `hit` rect is
  authored for that frame. Add a `contact_damage` bool to
  `characters.json` (gameplay constant - converter passes it through).
- [ ] Enemy attacks - anims carrying `hit` rects + windup, aggro /
  engage range. Enemies only patrol today; `rise`-on-spawn exists.
- [ ] Spider/crawler reachability - the standing swing bottoms out at
  y=-20, spider's hurt top is -18 (asserted as an honest whiff in
  `test_melee.gd`). Needs a crouch attack or a lower authored hit box.

## Level structure

- [ ] Camera2D - every scene is a fixed 240x160 viewport; nothing
  scrolls.
- [ ] Level 1 (Mega Man Zero-like) - original character (OC) with own
  graphics, sound, and gameplay; introduces all major mechanics
  (run/dash, jump, wall mechanics, attack). Dialogue uses a corner
  mugshot portrait like Mega Man ZX Advent. Second candidate playable
  scene for the Pi perf baseline.
- [ ] Wall mechanics - referenced by the level-1 design; nothing
  implemented (no wall slide/jump).
- [ ] Hazards + checkpoints + respawn/game-over flow.
- [ ] HUD - health display in integer steps (per `design/combat.md`);
  only the test-lab fps line exists today.

## Design debt

- [ ] Body/brain refactor per `architecture/characters.md` -
  `player.gd` reads `Input` inside `_update_velocity`; fine while it
  is the only brain, but blocks sharing the body with enemy AI.
- [ ] `intro.gd` programmatic `_box` level -> scene nodes (same
  scenes-over-scripts cleanup done for `character_test`; see
  `development/conventions.md`).
- [ ] `evt_fire_projectile` / `ptype_muzzle` are still registered in
  `characters.mse.json` name tables - keep for a future ranged enemy
  or remove if the game stays melee-only.
- [ ] `shoot.wav`, `hit.wav`, `assets/fx/{fire,enemy-death}.png`
  shipped but unused since `player_shot.gd` was dropped - reuse for
  combat feedback or prune the manifest rows.

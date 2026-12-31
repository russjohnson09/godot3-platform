# Platformer TODO

Work items toward a playable Mega Man Zero-like platformer. The hero
is the single playable character; enemies are `enemy.tscn` instances.
Done so far: MSE pipeline, hit/hurt boxes, melee, scrolling follow
camera with level limits, run/jump/backdash-slide/attack + double-tap
sprint, pit-death respawn with lamp checkpoints, LDtk pipeline
(level_1, level_2, overworld, overworld_2 stub), door travel with
cleared-level gating (BigDoor gem gate), save file (clears + volume),
sfx/bgm buses + pause-menu sliders + debug clear toggles.

## Damage loop (blocks a playable game)

- [x] Player HP + `take_damage` + `hurt` anim + knockback + i-frames -
  `player.gd` has integer `max_hp`; hit = hurt anim + stun + knockback
  + 1s i-frames with flicker; `health_changed`/`died` signals.
- [x] Enemy contact damage - an enemy's `hurt` rect doubles as its
  contact box; `contact_damage` export on `enemy.gd` (0 = harmless).
  Player-side overlap test each physics frame.
- [x] Enemy AI (basic) - `aggro_range` > 0 chases the player
  horizontally in range, stops at contact distance, else patrols.
- [ ] Enemy attacks - anims carrying `hit` rects + windup. Enemies
  chase and touch today; authored attack frames don't exist yet
  (MSE work + engage logic in `enemy.gd`).
- [ ] `contact_damage` per character in `characters.json` - lives on
  the enemy scene today; should become a gameplay constant the
  converter passes through.
- [ ] Spider/crawler reachability - the standing swing bottoms out at
  y=-20, spider's hurt top is -18 (asserted as an honest whiff in
  `test_melee.gd`). Needs a crouch attack or a lower authored hit box.
- [ ] Game-over flow - HP death currently respawns at the last
  checkpoint with full HP (same as pit falls). Needs lives -> game
  over screen -> restart/exit; voice barks exist (`you_lose`,
  `game_over`, `phrase_*`).

## Level structure

- [x] Camera2D - follow camera on `player.tscn`; converter emits
  `limit_*` from level `pxWid`/`pxHei` (also gates pit death).
- [x] Hazards/checkpoints/respawn - pit death below camera window
  respawns at last touched lamp checkpoint (defaults to PlayerStart).
- [x] Level hubs - `overworld.ldtk` + `overworld_2.ldtk` (stub);
  `Door`/`BigDoor` entities with `to`/`id`/`requires`, arrive-at-door
  spawns, cleared gating, gem indicators.
- [ ] Level 1 (Mega Man Zero-like) - original character (OC) with own
  graphics, sound, and gameplay; introduces all major mechanics
  (run/dash, jump, wall mechanics, attack). Dialogue uses a corner
  mugshot portrait like Mega Man ZX Advent. Current levels reuse the
  ansimuz hero as placeholder. Second candidate playable scene for
  the Pi perf baseline.
- [ ] Wall mechanics - referenced by the level-1 design; nothing
  implemented (no wall slide/jump).
- [x] HUD - `scenes/hud.tscn` segmented bar (integer steps) wired by
  `level.gd` to `health_changed`; boss bar reserved per
  `design/bosses.md`.
- [ ] Bosses + arena locks - `design/bosses.md`: geometry-first
  lockdown (skull-lock pit/wall), `ArenaLock` camera-clamp trigger,
  `Boss` entity, boss bar. Not started.
- [ ] Real overworld content - `overworld_2` is a terrain clone with
  one return door; each overworld wants its own theme/levels, and
  `overworld` itself is bare (no NPCs, no decoration beyond doors).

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
- [ ] Voice SFX largely unwired - only pit death plays `scream_1`;
  jump/attack/hurt barks (`type1-3`, `grunt_*`, trooper pack) and
  `phrase_*` lines await gameplay hooks.

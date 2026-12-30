# Combat / health

- **Integer values only.** HP and damage are always whole numbers -
  for the player, enemies, and bosses. No fractional damage, no
  half-hearts style ticks; the health bar shows integer steps.
- **Hit resolution is rect intersection**, not physics Areas: each
  attack frame that carries a `hit` rect tests it against enemies'
  `hurt` rects (feet-origin, mirrored by facing - see
  `data/characters-json.md`). A rect on only some frames IS the
  active window. One hit per enemy per swing. No Area2D / rigid
  bodies - deterministic and cheap enough for the Pi.
- The geometry is honest: a low hurt box under a high hit box
  whiffs (spider vs the standing swing), so per-enemy boxes matter.
  `scenes/tests/melee_arena.tscn` (test lab `M`) is the live demo.
- **Player damage** mirrors the enemy side: `take_damage(dmg)`
  drops integer HP, plays the `hurt` anim during a short stun
  with knockback away from the source, then 1s of i-frames
  (sprite flicker). HP 0 is death: `died` fires and the player
  respawns at the last checkpoint with full HP - the lives /
  game-over flow is still open (`docs/platformer/todo.md`).
- **Contact damage** reuses the same geometry: an enemy's `hurt`
  rect IS its contact box (the agreed convention). The player
  tests overlap against `enemies` group hurt rects each physics
  frame - no Area2D. `contact_damage` on the enemy is the damage
  amount (0 = harmless).
- **Enemy AI** is still simple: `aggro_range` > 0 makes an enemy
  leave its patrol and chase the player horizontally while in
  range (stops at contact distance); otherwise it patrols.
  Attack anims do not exist yet - contact damage is the whole
  threat model until MSE authors windup/hit frames.
- **HUD** is a CanvasLayer with an integer-step segmented bar
  (`scenes/hud.tscn`); `level.gd` instances it and wires the
  player's `health_changed` signal. Boss bar slot is reserved
  for the arena work (`design/bosses.md`).

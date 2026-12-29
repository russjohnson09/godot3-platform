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

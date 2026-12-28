# Art direction

SNES-era 16-bit 2D pixel art. Mega Man X is the fidelity reference;
reference sprites live in `local/` (ignored, not committed).

## Technical settings (already in `godot/project.godot`)

- Base resolution **240×160** — GBA-native; exact ×2 integer scale to the
  Game HAT's 480×320 panel, ×6 letterboxed on 1080p desktop
  - Authentic MMX alternative: 256×224, but it letterboxes on 16:9 and
    doesn't fit the HAT's 3:2 panel
- Stretch: `viewport` mode + `keep` aspect — nearest-neighbor pixels
- `quality/2d/use_pixel_snap` enabled

## Import rules for future sprites

- Use the **"2D Pixel"** import preset: filter OFF, no mipmaps
- Keep sprites on whole-pixel bounds; animations via `AnimatedSprite`/`SpriteFrames` or `AnimationPlayer`

## Performance note

This fidelity level is trivial for the Pi 3B — the GPU is not the
constraint; CPU/RAM remain the things to budget.

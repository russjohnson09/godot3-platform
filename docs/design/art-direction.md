# Art direction

SNES-era 16-bit 2D pixel art. Mega Man X is the fidelity reference;
reference sprites live in `local/` (ignored, not committed).

## Technical settings (already in `godot/project.godot`)

- Base resolution **384×216** — integer-scales ×5 exactly to 1920×1080
  - Authentic MMX alternative: 256×224, but it letterboxes on 16:9
- Stretch: `viewport` mode + `keep` aspect — nearest-neighbor pixels
- `quality/2d/use_pixel_snap` enabled

## Import rules for future sprites

- Use the **"2D Pixel"** import preset: filter OFF, no mipmaps
- Keep sprites on whole-pixel bounds; animations via `AnimatedSprite`/`SpriteFrames` or `AnimationPlayer`

## Performance note

This fidelity level is trivial for the Pi 3B — the GPU is not the
constraint; CPU/RAM remain the things to budget.

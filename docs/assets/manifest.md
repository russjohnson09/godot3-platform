# Asset manifest

Every file committed under `godot/assets/`, `godot/audio/` (and any other
shipped art) must be registered here. Add a row when the asset is added —
not later.

| File | Source | Author | License | Attribution required |
|---|---|---|---|---|
| `godot/assets/test_sprite.png` | generated in-repo (python) | Devin | CC0 | no |
| `godot/audio/beep.wav` | generated in-repo (python) | Devin | CC0 | no |

## Reference-only (never shipped)

Files in repo-root `local/` are dev references, not assets. They are not
licensed for use and must never be committed to `godot/` or exported.

| File | Purpose |
|---|---|
| `local/mmx_intro.png`, `local/mmx_x.png` | MMX art-direction reference |

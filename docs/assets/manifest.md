# Asset manifest

Every file committed under `godot/assets/`, `godot/audio/` (and any other
shipped art) must be registered here. Add a row when the asset is added —
not later.

| File | Source | Author | License | Attribution required |
|---|---|---|---|---|
| `godot/assets/test_sprite.png` | generated in-repo (python) | Devin | CC0 | no |
| `godot/audio/beep.wav` | generated in-repo (python) | Devin | CC0 | no |
| `godot/assets/fonts/NotoSans-Regular.ttf` | [noto-fonts](https://github.com/googlefonts/noto-fonts) hinted TTF | The Noto Project Authors | OFL 1.1 | no |
| `godot/assets/fonts/NotoSans-Bold.ttf` | [noto-fonts](https://github.com/googlefonts/noto-fonts) hinted TTF | The Noto Project Authors | OFL 1.1 | no |
| `godot/assets/fonts/NotoSans-OFL.txt` | [google/fonts](https://github.com/google/fonts) `ofl/notosans` | The Noto Project Authors | OFL 1.1 (license text) | n/a |
| `godot/assets/fonts/PressStart2P-Regular.ttf` | [google/fonts](https://github.com/google/fonts) `ofl/pressstart2p` | The Press Start 2P Project Authors | OFL 1.1 | no |
| `godot/assets/fonts/PressStart2P-OFL.txt` | [google/fonts](https://github.com/google/fonts) `ofl/pressstart2p` | The Press Start 2P Project Authors | OFL 1.1 (license text) | n/a |

## Reference-only (never shipped)

Files in repo-root `local/` are dev references, not assets. They are not
licensed for use and must never be committed to `godot/` or exported.

| File | Purpose |
|---|---|
| `local/mmx_intro.png`, `local/mmx_x.png` | MMX art-direction reference |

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
| `godot/assets/fonts/Silkscreen-Regular.ttf` | [google/fonts](https://github.com/google/fonts) `ofl/silkscreen` | The Silkscreen Project Authors (Jason Kottke) | OFL 1.1 | no |
| `godot/assets/fonts/Jersey15-Regular.ttf` | [google/fonts](https://github.com/google/fonts) `ofl/jersey15` | The Soft Type Project Authors | OFL 1.1 | no |
| `godot/assets/fonts/DotGothic16-Regular.ttf` | [google/fonts](https://github.com/google/fonts) `ofl/dotgothic16` | The DotGothic16 Project Authors | OFL 1.1 | no |
| `godot/assets/fonts/VT323-Regular.ttf` | [google/fonts](https://github.com/google/fonts) `ofl/vt323` | The VT323 Project Authors | OFL 1.1 | no |
| `godot/assets/fonts/Micro5-Regular.ttf` | [google/fonts](https://github.com/google/fonts) `ofl/micro5` | The Soft Type Project Authors | OFL 1.1 | no |
| `godot/assets/fonts/PixelifySans-VF.ttf` | [google/fonts](https://github.com/google/fonts) `ofl/pixelifysans` (variable font) | The Pixelify Sans Project Authors | OFL 1.1 | no |
| `godot/assets/fonts/IBMPlexMono-Regular.ttf` | [google/fonts](https://github.com/google/fonts) `ofl/ibmplexmono` | IBM Corp | OFL 1.1 | no |
| `godot/assets/fonts/*-OFL.txt` (per-family license texts) | [google/fonts](https://github.com/google/fonts) `ofl/<family>` | respective authors | OFL 1.1 (license text) | n/a |

## Reference-only (never shipped)

Files in repo-root `local/` are dev references, not assets. They are not
licensed for use and must never be committed to `godot/` or exported.

| File | Purpose |
|---|---|
| `local/mmx_intro.png`, `local/mmx_x.png` | MMX art-direction reference |

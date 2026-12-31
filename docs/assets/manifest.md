# Asset manifest

Every file committed under `godot/assets/`, `godot/audio/` (and any other
shipped art) must be registered here. Add a row when the asset is added -
not later.

| File | Source | Author | License | Attribution required |
|---|---|---|---|---|
| `godot/assets/test_sprite.png` | generated in-repo (python) | Devin | CC0 | no |
| `godot/audio/beep.wav` | generated in-repo (python) | Devin | CC0 | no |
| `godot/assets/pong/{balls,numbers,tiles}.png`, `paddle-{blue,red}{,-big}.png` | [OpenGameArt Pong Pixel Art](https://opengameart.org/content/pong-pixel-art) | ElectDraw | CC0 | no |
| `godot/audio/sfx/pong/{paddle,wall,score}.wav` | [OpenGameArt 3 Ping Pong Sounds 8 bit](https://opengameart.org/content/3-ping-pong-sounds-8-bit-style) (ogg→wav via ffmpeg) | captaincrunch80 | CC0 | no |
| `godot/assets/fonts/score-{red,blue}.png` | [itch.io Pixel Floating Text free pack](https://riclmbr.itch.io/pixel-floating-text-damage-numbers-free-pack) (Critical/Mana Big) | Riclmbr | CC0 | no |
| `godot/assets/fonts/score-{red,blue}.fnt` | same pack; `file=` line repointed to the renamed png | Riclmbr | CC0 | no |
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
| `godot/assets/fonts/dogica.ttf`, `dogicapixel.ttf`, `dogicapixelbold.ttf` | [dafont](https://www.dafont.com/dogica.font) | Roberto Mocci | OFL 1.1 | no |
| `godot/assets/fonts/Dogica-OFL.txt`, `DogicaPixel-OFL.txt` | bundled in dogica download | Roberto Mocci | OFL 1.1 (license text) | n/a |
| `godot/assets/fonts/PixelOperator8.ttf` | [dafont](https://www.dafont.com/pixel-operator.font) | HarvettFox96 | CC0 1.0 | no |
| `godot/assets/fonts/PixelOperator-CC0.txt` | bundled in PixelOperator download | HarvettFox96 | CC0 1.0 (license text) | n/a |
| `godot/assets/fonts/EarlyGameBoy.ttf` | [dafont](https://www.dafont.com/early-gameboy.font) | LDEJRuff (FontStruct) | CC BY-SA 3.0 | **yes** - credit "LDEJRuff" |
| `godot/assets/fonts/EarlyGameBoy-license.txt` | written in-repo from font metadata | Devin | n/a | n/a |
| `godot/assets/parallax/industrial/{bg,far,mid,fg}.png` | [OpenGameArt industrial parallax pack](https://opengameart.org/content/industrial-parallax-background) | Luis Zuno (ansimuz) | CC0 | no |
| `godot/assets/parallax/industrial/license.txt` | bundled in the pack | Luis Zuno (ansimuz) | CC0 (license text) | n/a |
| `godot/assets/characters/hero/*.png`, `godot/assets/characters/enemies/{ghost-cemetery,ghost-halo,hell-gato,skeleton,skeleton-clothed,skeleton-rise,skeleton-rise-clothed}.png` | [OpenGameArt GothicVania Cemetery pack](https://opengameart.org/content/gothicvania-cemetery-pack) (`gothicvania-cemetery-files.zip`, frames stitched to strips) | Luis Zuno (ansimuz) | CC-BY-3.0 (bundled `public-license.txt`; OGA page lists CC0 - bundled text wins) | **yes** - credit "Luis Zuno (@ansimuz)" |
| `godot/assets/characters/enemies/{ghost,spider,thing}.png`, `godot/assets/fx/{fire,enemy-death}.png`, `godot/assets/environment/swamp/*.png` | [OpenGameArt GothicVania Swamp pack](https://opengameart.org/content/gotthicvania-swamp) | Luis Zuno (ansimuz) | public domain (bundled `license.txt`) | no (appreciated) |
| `godot/assets/environment/cemetery/*.png`, `godot/assets/environment/cemetery/sliced-objects/*.png` | [OpenGameArt GothicVania Cemetery pack](https://opengameart.org/content/gothicvania-cemetery-pack) | Luis Zuno (ansimuz) | CC-BY-3.0 | **yes** - credit "Luis Zuno (@ansimuz)" |
| `godot/assets/environment/cemetery/CC-BY-3.0-license.txt`, `godot/assets/environment/swamp/license.txt` | bundled `public-license.txt` from each pack | Luis Zuno (ansimuz) | license text | n/a |
| `godot/assets/environment/saset/{earth_fog.png,checkpoint_lamp_fog_{off,lighting,burning}.png,gothic-side-scroller-tileset.json}` | [SASET Gothic Side-Scroller tileset](https://saset.itch.io/gothic-side-scroller-tileset) free demo (`gothic-side-scroller-tileset-free.zip`) | SASET | royalty-free for games, no asset redistribution (bundled `LICENSE.txt`) | appreciated - credit "Tiles by SASET" |
| `godot/assets/environment/saset/LICENSE.txt` | bundled `LICENSE.txt` from the pack | SASET | license text | n/a |
| `godot/assets/environment/gate/stone_gate.png` | [Animated Pixel Art Stone Gate](https://opengameart.org/content/animated-pixel-art-stone-gate) (`stone_gate.png`, 4x4 160px frames - we use the closed + open frames) | Sevarihk | CC-BY 4.0 | **yes** - credit "Sevarihk" + link |
| `godot/assets/environment/gate/gem_{green,blue,red}.png` | [CC0 Gem Icons](https://opengameart.org/content/cc0-gem-icons) -> software_atelier set (`gem-software_atelier.zip`, 32x32 jewels) | software_atelier | CC0 | no |
| `godot/icon.png`, `godot/assets/ui/icon_192.png`, `godot/assets/ui/icon_adaptive_{fg,bg}_432.png` | derived in-repo: ghost-halo.png frame (GothicVania Cemetery pack) upscaled on a solid backdrop | Luis Zuno (ansimuz) | CC-BY-3.0 | **yes** - credit "Luis Zuno (@ansimuz)" |
| `godot/audio/sfx/{jump,land,dash,shoot,hit}.wav` | [OpenGameArt 512 Sound Effects (8-bit style)](https://opengameart.org/content/512-sound-effects-8-bit-style) | Juhani Junkala (SubspaceAudio) | CC0 | no |
| `godot/audio/sfx/gothicvania/{attack,hurt,jump,kill,rise}.wav` | GothicVania Cemetery pack bundled SFX (bfxr, OGG->WAV 22050Hz mono) | Luis Zuno (ansimuz) | CC-BY-3.0 | **yes** - credit "Luis Zuno (@ansimuz)" |
| `godot/audio/music/sci_fi_platformer04_main_loop.ogg` | GothicVania Cemetery pack bundled demo music | Pascal Belisle | free for commercial projects (bundled `music-credits.txt`) | appreciated - credit "Pascal Belisle" |
| `godot/audio/music/sci_fi_platformer04-credits.txt` | bundled `music-credits.txt` from the pack | Luis Zuno (ansimuz) | license text | n/a |
| `godot/audio/music/ghost-town.ogg` | [OpenGameArt Gothicvania Ghost Town](https://opengameart.org/content/gothicvania-ghost-town) (`Ghost-Town-Files.zip`, 16-bit chiptune loop) | Luis Zuno (ansimuz) | CC0 | no (appreciated) |
| `godot/CREDITS.txt` | written in-repo (shipped credit roll) | Devin | n/a | n/a |
| `godot/assets/ui/touch/{dpad_{up,down,left,right},btn_{a,b,x,y,select,start}}.png` | [libretro common-overlays](https://github.com/libretro/common-overlays) `gamepads/neo-retropad/img/default/` (renamed) | sergio-br2 (based on PPSSPP overlay) | CC BY 4.0 | **yes** - credit "sergio-br2" |
| `godot/assets/pacman/{pac,ghost1,ghost1b,ghost2,ghost2b,ghost3,ghost3b,ghost4,ghost4b,block1,block2,block3,dot,dotitem,cherry,banana}.png` | [OpenGameArt Pacman Tiles](https://opengameart.org/content/pacman-tiles) (`pactiles.zip`; `ghost*b` = alt anim frames) | Blitzblaster | CC0 | no |
| `godot/audio/sfx/pacman/wakka.wav` | [OpenGameArt Pacman-clone wakka sound](https://opengameart.org/content/pacman-clone-wakka-sound) (stereo→mono 22050Hz via ffmpeg) | remaxim | CC BY-SA 3.0 | **yes** - credit "remaxim" |
| `godot/audio/music/pacman-bgm.ogg` | [OpenGameArt Pacman-clone Background Music](https://opengameart.org/content/pacman-clone-background-music) | remaxim | CC BY-SA 3.0 | **yes** - credit "remaxim" |
| `godot/audio/sfx/pacman/{death,extra_life,frightened,fruit,ghost_eaten,start}.wav` | generated in-repo (python wav synth) | Devin | CC0 | no |
| `godot/audio/sfx/voice/phrase_*.ogg` | [OpenGameArt Voiceover Pack (40+ lines)](https://opengameart.org/content/voiceover-pack-40-lines) (male voice subset) | Kenney | CC0 | no |
| `godot/audio/sfx/voice/{scream,yell,grunt}_*.wav` | [OpenGameArt Male Grunt/Yelling sounds](https://opengameart.org/content/male-gruntyelling-sounds) (vocalist-1 + grunt subset, renamed) | HaelDB | CC0 | no |
| `godot/audio/sfx/voice/trooper/*.ogg` | [OpenGameArt Sci-Fi Trooper Voice Pack (54 lines)](https://opengameart.org/content/sci-fi-trooper-voice-pack-54-lines) (snake_case renames) | Angus Macnaughton | CC-BY 4.0 | **yes** - credit "Angus Macnaughton" |
| `godot/audio/sfx/voice/type{1,2,3}/*.wav` | [OpenGameArt Female RPG Voice Starter Pack](https://opengameart.org/content/female-rpg-voice-starter-pack) (three voices: cutesy/medium/tomboy) | cicifyre | CC0 | no |

## Reference-only (never shipped)

Files in repo-root `local/` are dev references, not assets. They are not
licensed for use and must never be committed to `godot/` or exported.

| File | Purpose |
|---|---|
| `local/mmx_intro.png`, `local/mmx_x.png` | MMX art-direction reference |

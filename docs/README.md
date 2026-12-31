# Documentation

Small, single-topic files grouped by category. Update this index when adding or moving files.

## Index

| Path | Contents |
|---|---|
| `architecture/animation.md` | Animation<->gameplay separation (state machine, anim table, frame events) |
| `architecture/pivot.md` | Sprite pivots/registration - transforms vs content centering |
| `architecture/characters.md` | Shared character body vs player/enemy brains |
| `assets/licensing.md` | Allowed licenses, attribution rules |
| `assets/manifest.md` | Registry of every shipped asset |
| `assets/researched.md` | Evaluated external packs - picks and passes |
| `design/art-direction.md` | Target visual fidelity (SNES 16-bit pixel art) |
| `design/audio.md` | WAV SFX rules and playback nodes |
| `design/backgrounds.md` | Parallax convention - default scene in wrappers, dev tweaks visuals |
| `design/bosses.md` | Boss arenas: geometry-first lockdown, camera lock trigger, skull-lock idea |
| `design/combat.md` | Health/damage model (integer-only values) |
| `design/levels.md` | Overworld-as-level, door travel, exits, arrive-at-door state |
| `design/movement.md` | Player movement decisions so far - run/jump/backdash-slide/attack feel, engine-independent |
| `design/spawning.md` | MMX scroll-respawn: spawn points gate enemy instances by camera window |
| `carbon_footprint/README.md` | Devin CLI CO2e estimate from measured token usage (+ methodology, results) |
| `data/characters-json.md` | characters.json / characters.mse.json schema, coordinates, registry |
| `development/artifacts.md` | Artifact chain: design -> source -> builds; reproducibility rule |
| `development/builds.md` | Export/verify commands per platform |
| `development/ci.md` | GitHub Actions workflow (tests + exports) |
| `development/toolchain.md` | Pinned Godot/FRT/GUT versions and coupling rules |
| `development/wasm-gdnative.md` | HTML5 GDNative-over-wasm build history: toolchain pins, locateFile bug, `.so` naming fix |
| `development/conventions.md` | GDScript style and project layout |
| `development/git-flow.md` | Branching + squash-merge rules; Rust crate dep discipline |
| `development/moving-platforms.md` | Moving-platform body choice for Godot 3.x (StaticBody2D + constant_linear_velocity) |
| `development/tilesets.md` | TileMap-driven environment collision; cemetery TileSet generator + tile_data format |
| `platformer/todo.md` | Work items toward the playable hero platformer (damage loop, level 1, HUD, design debt) |
| `platforms/android-emulator.md` | Build + boot + install + screenshot on the Android emulator |
| `platforms/android-touch-controls.md` | Touch buttons in the pillarbox margins (plan) |
| `platforms/game-hat.md` | Waveshare Game HAT display/input specs |
| `platforms/raspberry-pi.md` | Pi 3B constraints and the FRT/KMS decision |
| `pacman/README.md` | Pac-Man build-twice comparison (faithful Rust sim vs engine pathfinding) + design docs |
| `pong/README.md` | Pong build-twice comparison (extension vs engine physics) + design docs |
| `quality/goals.md` | Measurable quality requirements (arc42 model) |
| `reference/ldtk-1.5.3.schema.json` | Pinned LDtk JSON schema - authoritative .ldtk field reference |
| `reports/2026-12-28-pi-playtest-monitor.md` | Playtest log findings: undervolt throttling, monitor PID fix, graphics_test benchmark (+ full logs) |
| `testing/gut.md` | GUT test framework, layout, commands |
| `testing/test-lab.md` | Graphics/physics/audio capability scenes |
| `testing/screenshots.md` | Game HAT screenshot baselines + CI visual diff |
| `tooling/anim-formats.md` | Sprite anim data formats + open-source editor survey |
| `tooling/ldtk.md` | LDtk map editor decision: layer convention + .ldtk -> .tscn converter |
| `tooling/ldtk-features.md` | What LDtk does/doesn't provide toward the final game |
| `tooling/mse.md` | Modular Sprite Editor: external art-data editor decision + field mapping |
| `TODO.md` | Outstanding tasks |

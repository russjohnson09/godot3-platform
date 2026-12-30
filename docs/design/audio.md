# Audio

Simple WAV sound effects. Music is OGG (compressed, looped via the
`.ogg.import` `loop` flag) in `godot/audio/music/` - intro plays
`ghost-town.ogg` via an `AudioStreamPlayer`
(non-positional, autoplay in the scene file). LDtk stages do the
same: each hand-owned wrapper scene (`scenes/level_*.tscn`,
`overworld.tscn`) carries its own `Music` AudioStreamPlayer - the
generated scene stays silent, the track choice is per-stage.

## Rules

- Keep clips short - WAV is uncompressed, memory cost scales with length
- Long clips: enable **IMA-ADPCM** in the WAV import options (~4x smaller in RAM, trivial CPU cost)
- Music: OGG, `godot/audio/music/`, `AudioStreamPlayer` (not 2D - BGM is non-positional)
- Voice: `godot/audio/sfx/voice/` - `phrase_*` (OGG, Kenney),
  `trooper/` (OGG, processed sci-fi voice incl. literal yes/no),
  `type1-3/` (WAV, three female RPG voices), `scream_*/yell_*/grunt_*`
  (WAV); played via `_play_sfx` name keys (e.g. pit death = "death")
- Files live in `godot/audio/` when they arrive
- Packs arrive with wildly different gains - normalize new WAVs to
  -1dB peak (`ffmpeg -af volume`) and check balance with
  `./scripts/audio-levels.sh` (peak/RMS table, flags quiet/hot files,
  exit 1 when flagged; `--min-peak-db`/`--max-peak-db` tune the bands)

## Buses and volume

`godot/default_bus_layout.tres` (auto-loaded - the filename is the
convention Godot picks up; no project setting needed) defines two
buses feeding Master:

- `sfx` - all effects. Set `bus = "sfx"` on every SFX player
  (`player.gd` sets it in `_play_sfx`; .tscn nodes set the `bus` prop)
- `bgm` - music. `bus = "bgm"` on each wrapper scene's `Music` player

Bus volume lives in `AudioServer`, which is engine-global, not
per-scene - so `set_bus_volume_db` survives `change_scene` and one
slider in the pause menu covers every scene. Levels persist via
`Session` -> `user://save.cfg` `[audio]` section, loaded back onto
the buses at startup (see `levels.md` for the save file).

Pause menu rows `sfx vol` / `bgm vol`: selected row adjusts with
`move_left`/`move_right` in 10% linear steps, stored as
`linear2db(v)` (0% = -80dB mute). `start` on a volume row does
nothing - adjustment is directional only.

## Playback nodes (Godot 3)

- `AudioStreamPlayer` - UI/global sounds
- `AudioStreamPlayer2D` - positional/world sounds
- Samples import automatically as `AudioStreamSample`; set `edit/loop` only for seamless loops

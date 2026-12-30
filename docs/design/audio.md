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
- Files live in `godot/audio/` when they arrive

## Playback nodes (Godot 3)

- `AudioStreamPlayer` - UI/global sounds
- `AudioStreamPlayer2D` - positional/world sounds
- Samples import automatically as `AudioStreamSample`; set `edit/loop` only for seamless loops

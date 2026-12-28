# Audio

Simple WAV sound effects. No music format decided yet.

## Rules

- Keep clips short — WAV is uncompressed, memory cost scales with length
- Long clips: enable **IMA-ADPCM** in the WAV import options (~4x smaller in RAM, trivial CPU cost)
- Files live in `godot/audio/` when they arrive

## Playback nodes (Godot 3)

- `AudioStreamPlayer` — UI/global sounds
- `AudioStreamPlayer2D` — positional/world sounds
- Samples import automatically as `AudioStreamSample`; set `edit/loop` only for seamless loops

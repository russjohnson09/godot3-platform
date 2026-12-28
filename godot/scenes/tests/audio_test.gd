extends Node2D

# Audio capability: WAV playback, overlapping voices, positional panning.
# Keys: A = one beep, S = 10 beeps, L = toggle looped beep.

const BEEP: AudioStreamSample = preload("res://audio/beep.wav")

var _panner: AudioStreamPlayer2D = null
var _loop_player: AudioStreamPlayer = null
var _time := 0.0
var _active := 0

func _ready() -> void:
	_panner = AudioStreamPlayer2D.new()
	_panner.stream = BEEP
	_panner.max_distance = 2000.0
	_panner.connect("finished", self, "_on_panner_finished")
	add_child(_panner)
	_panner.play()

func _process(delta: float) -> void:
	_time += delta
	_panner.position = Vector2(120.0 + sin(_time) * 100.0, 80.0)

func on_key(scancode: int) -> void:
	match scancode:
		KEY_A: _play_beeps(1)
		KEY_S: _play_beeps(10)
		KEY_L: _toggle_loop()

func get_status() -> String:
	var looping := "on" if _loop_player != null else "off"
	return "AUDIO %d beeps, loop %s (A beep, S x10, L loop)" % [_active, looping]

func _play_beeps(n: int) -> void:
	for _i in n:
		var p := AudioStreamPlayer.new()
		p.stream = BEEP
		p.pitch_scale = 0.8 + randf() * 0.4
		p.connect("finished", self, "_on_beep_finished", [p])
		add_child(p)
		p.play()
		_active += 1

func _on_beep_finished(p: AudioStreamPlayer) -> void:
	_active -= 1
	p.queue_free()

func _on_panner_finished() -> void:
	_panner.play()

func _toggle_loop() -> void:
	if _loop_player != null:
		_loop_player.queue_free()
		_loop_player = null
		return
	var s: AudioStreamSample = BEEP.duplicate()
	s.loop_mode = AudioStreamSample.LOOP_FORWARD
	_loop_player = AudioStreamPlayer.new()
	_loop_player.stream = s
	add_child(_loop_player)
	_loop_player.play()

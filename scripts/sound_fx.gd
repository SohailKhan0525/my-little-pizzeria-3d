extends Node

const MIX_RATE := 22050.0

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _queue: Array = []


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.25
	_player.stream = gen
	_player.volume_db = -8.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func _process(_delta: float) -> void:
	if _playback == null:
		return
	var frames_avail: int = _playback.get_frames_available()
	if frames_avail <= 0:
		return
	for _i in range(frames_avail):
		var sample: float = 0.0
		var idx: int = _queue.size() - 1
		while idx >= 0:
			var note: Dictionary = _queue[idx]
			var t: float = float(note["t"])
			var dur: float = float(note["dur"])
			var f0: float = float(note["f0"])
			var f1: float = float(note["f1"])
			var vol: float = float(note["vol"])
			var delay: float = float(note["delay"])
			if delay > 0.0:
				note["delay"] = delay - (1.0 / MIX_RATE)
				idx -= 1
				continue
			var p: float = clampf(t / maxf(dur, 0.001), 0.0, 1.0)
			var freq: float = lerpf(f0, f1, p)
			var phase: float = float(note["phase"]) + TAU * freq / MIX_RATE
			note["phase"] = phase
			var env: float = sin(p * PI) * (1.0 - p * 0.35)
			var wave: float = sin(phase)
			if String(note["wave"]) == "tri":
				wave = asin(sin(phase)) * (2.0 / PI)
			sample += wave * env * vol
			t += 1.0 / MIX_RATE
			note["t"] = t
			if t >= dur:
				_queue.remove_at(idx)
			idx -= 1
		sample = clampf(sample, -0.85, 0.85)
		_playback.push_frame(Vector2(sample, sample))


func _enqueue(f0: float, f1: float, dur: float, vol: float = 0.35, delay: float = 0.0, wave: String = "sine") -> void:
	if not GameState.sound_enabled or _playback == null:
		return
	if _queue.size() > 16:
		_queue.pop_front()
	_queue.append({
		"f0": f0,
		"f1": f1,
		"dur": dur,
		"vol": vol,
		"delay": delay,
		"wave": wave,
		"t": 0.0,
		"phase": 0.0,
	})


func play_pickup() -> void:
	_enqueue(420.0, 680.0, 0.085, 0.30, 0.0, "sine")


func play_serve() -> void:
	_enqueue(523.0, 587.0, 0.09, 0.30, 0.0, "tri")
	_enqueue(784.0, 880.0, 0.12, 0.32, 0.07, "sine")


func play_cash() -> void:
	_enqueue(988.0, 1318.0, 0.08, 0.28, 0.0, "sine")
	_enqueue(1318.0, 1568.0, 0.11, 0.26, 0.06, "sine")


func play_oven_done() -> void:
	_enqueue(660.0, 660.0, 0.10, 0.18, 0.0, "sine")


func play_tick(progress: float = 0.5) -> void:
	var f: float = lerpf(420.0, 860.0, clampf(progress, 0.0, 1.0))
	_enqueue(f, f * 1.08, 0.045, 0.18, 0.0, "tri")


func play_unlock() -> void:
	_enqueue(523.25, 523.25, 0.11, 0.32, 0.00, "tri")
	_enqueue(659.25, 659.25, 0.11, 0.32, 0.09, "tri")
	_enqueue(783.99, 783.99, 0.12, 0.34, 0.18, "tri")
	_enqueue(1046.5, 1046.5, 0.22, 0.36, 0.27, "sine")


func play_error() -> void:
	_enqueue(220.0, 160.0, 0.12, 0.25, 0.0, "tri")

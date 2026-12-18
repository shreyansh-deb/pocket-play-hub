class_name BluffSfx
extends Node
## Zero-asset procedural PCM AudioStreamWAV sound effect synthesizer for Bluff.

const SAMPLE_RATE := 22050
const POOL_SIZE := 4

var muted: bool = false
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _pool_index: int = 0


func _ready() -> void:
	for _i in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.volume_db = -4.0
		add_child(player)
		_players.append(player)
	_build_buffers()


func set_muted(is_muted: bool) -> void:
	muted = is_muted


func play_sfx(sfx_name: String) -> void:
	if muted or _players.is_empty():
		return
	var stream: AudioStreamWAV = _streams.get(sfx_name, null)
	if stream == null:
		return
	var player := _players[_pool_index]
	_pool_index = (_pool_index + 1) % _players.size()
	player.stream = stream
	player.play()


func _build_buffers() -> void:
	_streams["select"] = _synth_tone_sweep(0.036, 880.0, 1320.0, 0.30, 12.0)
	_streams["play"] = _synth_snap(0.068)
	_streams["pass"] = _synth_tone_sweep(0.085, 195.0, 92.0, 0.32, 9.0)
	_streams["bluff"] = _synth_bluff_sting(0.26)
	_streams["win"] = _synth_win_chime(0.42)


func _synth_tone_sweep(duration: float, f0: float, f1: float, amp: float, decay: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	for i in range(n):
		var progress := float(i) / float(maxi(1, n))
		var freq := lerpf(f0, f1, progress)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := exp(-decay * progress) * minf(1.0, float(i) / 40.0)
		samples[i] = sin(phase) * env * amp
	return _pack_pcm16(samples)


func _synth_snap(duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4219
	var phase := 0.0
	for i in range(n):
		var progress := float(i) / float(maxi(1, n))
		var freq := lerpf(280.0, 120.0, progress)
		phase += TAU * freq / float(SAMPLE_RATE)
		var body := sin(phase) * exp(-10.0 * progress) * 0.28
		var transient := rng.randf_range(-1.0, 1.0) * exp(-28.0 * progress) * 0.26
		samples[i] = clampf(body + transient, -0.95, 0.95)
	return _pack_pcm16(samples)


func _synth_bluff_sting(duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var progress := float(i) / float(maxi(1, n))
		var second_half := progress >= 0.45
		var f_a := 523.25 if second_half else 440.0
		var f_b := 739.99 if second_half else 622.25
		var local_p := (progress - (0.45 if second_half else 0.0)) / 0.55
		var env := exp(-4.8 * local_p) * minf(1.0, float(i) / 60.0)
		var wave := (sin(TAU * f_a * t) + 0.75 * sin(TAU * f_b * t)) * 0.20 * env
		samples[i] = clampf(wave, -0.95, 0.95)
	return _pack_pcm16(samples)


func _synth_win_chime(duration: float) -> AudioStreamWAV:
	var notes := [523.25, 659.25, 783.99, 1046.50]
	var n := int(SAMPLE_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var step_len := float(n) / float(notes.size())
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var acc := 0.0
		for k in range(notes.size()):
			var start_idx := float(k) * step_len * 0.65
			if float(i) >= start_idx:
				var dt := (float(i) - start_idx) / float(SAMPLE_RATE)
				var env := exp(-6.5 * dt) * minf(1.0, dt * 120.0)
				acc += sin(TAU * notes[k] * t) * env * 0.18
		samples[i] = clampf(acc, -0.95, 0.95)
	return _pack_pcm16(samples)


func _pack_pcm16(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var pcm := clampi(int(round(samples[i] * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav

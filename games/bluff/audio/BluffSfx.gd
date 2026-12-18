class_name BluffSfx
extends Node
## Zero-asset procedural PCM AudioStreamWAV sound synthesizer tuned for mobile speakers (380-920 Hz).

const SAMPLE_RATE := 22050
const POOL_SIZE := 6

var muted: bool = false
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _pool_index: int = 0


func _ready() -> void:
	for _i in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.volume_db = -3.0
		add_child(player)
		_players.append(player)
	_build_buffers()
	if has_node("/root/ThemeManager"):
		var tm := get_node("/root/ThemeManager")
		muted = bool(tm.get("sound_muted"))
		if tm.has_signal("sound_setting_changed"):
			tm.connect("sound_setting_changed", Callable(self, "set_muted"))


func set_muted(is_muted: bool) -> void:
	muted = is_muted


func play_sfx(sfx_name: String, haptic_ms: int = 0) -> void:
	if haptic_ms > 0 and has_node("/root/ThemeManager"):
		get_node("/root/ThemeManager").call("vibrate_tap", haptic_ms)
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
	_streams["select"] = _synth_card_flick(0.044)
	_streams["play"] = _synth_felt_snap(0.072)
	_streams["pass"] = _synth_wood_knock(0.078)
	_streams["bluff"] = _synth_bluff_sting(0.26)
	_streams["win"] = _synth_win_chime(0.44)


func _synth_card_flick(duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var attack_n := int(SAMPLE_RATE * 0.004)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	for i in range(n):
		var progress := float(i) / float(maxi(1, n))
		var freq := lerpf(480.0, 790.0, sqrt(progress))
		phase += TAU * freq / float(SAMPLE_RATE)
		var atk := _raised_cosine_attack(i, attack_n)
		var env := exp(-10.5 * progress) * atk
		samples[i] = sin(phase) * env * 0.34
	_apply_lowpass(samples, 920.0)
	return _pack_pcm16(samples)


func _synth_felt_snap(duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var attack_n := int(SAMPLE_RATE * 0.003)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4219
	var phase := 0.0
	for i in range(n):
		var progress := float(i) / float(maxi(1, n))
		var freq := lerpf(510.0, 380.0, progress)
		phase += TAU * freq / float(SAMPLE_RATE)
		var atk := _raised_cosine_attack(i, attack_n)
		var body := sin(phase) * exp(-11.0 * progress) * 0.30
		var brush := rng.randf_range(-1.0, 1.0) * exp(-24.0 * progress) * 0.22
		samples[i] = (body + brush) * atk
	_apply_lowpass(samples, 860.0)
	return _pack_pcm16(samples)


func _synth_wood_knock(duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var attack_n := int(SAMPLE_RATE * 0.004)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	for i in range(n):
		var progress := float(i) / float(maxi(1, n))
		p1 += TAU * lerpf(420.0, 380.0, progress) / float(SAMPLE_RATE)
		p2 += TAU * lerpf(630.0, 560.0, progress) / float(SAMPLE_RATE)
		var atk := _raised_cosine_attack(i, attack_n)
		var env := exp(-12.5 * progress) * atk
		samples[i] = (sin(p1) * 0.26 + sin(p2) * 0.14) * env
	_apply_lowpass(samples, 760.0)
	return _pack_pcm16(samples)


func _synth_bluff_sting(duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var attack_n := int(SAMPLE_RATE * 0.007)
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var progress := float(i) / float(maxi(1, n))
		var second_half := progress >= 0.44
		var f_a := 440.0 if second_half else 392.0
		var f_b := 659.25 if second_half else 554.37
		var local_i := i - (int(0.44 * n) if second_half else 0)
		var local_p := clampf(float(local_i) / float(maxi(1, int(0.56 * n))), 0.0, 1.0)
		var atk := _raised_cosine_attack(local_i, attack_n)
		var env := exp(-5.2 * local_p) * atk
		samples[i] = (sin(TAU * f_a * t) * 0.24 + sin(TAU * f_b * t) * 0.19) * env
	_apply_lowpass(samples, 900.0)
	return _pack_pcm16(samples)


func _synth_win_chime(duration: float) -> AudioStreamWAV:
	var notes := [440.0, 554.37, 659.25, 880.0]
	var n := int(SAMPLE_RATE * duration)
	var attack_n := int(SAMPLE_RATE * 0.008)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var step_len := float(n) * 0.16
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var acc := 0.0
		for k in range(notes.size()):
			var start_idx := int(float(k) * step_len)
			if i >= start_idx:
				var li := i - start_idx
				var dt := float(li) / float(SAMPLE_RATE)
				var atk := _raised_cosine_attack(li, attack_n)
				var env := exp(-6.2 * dt) * atk
				acc += sin(TAU * notes[k] * t) * env * 0.21
		samples[i] = acc
	_apply_lowpass(samples, 920.0)
	return _pack_pcm16(samples)


func _raised_cosine_attack(idx: int, attack_samples: int) -> float:
	if attack_samples <= 1 or idx >= attack_samples:
		return 1.0
	var p := clampf(float(idx) / float(attack_samples), 0.0, 1.0)
	return 0.5 * (1.0 - cos(PI * p))


func _apply_lowpass(samples: PackedFloat32Array, cutoff_hz: float) -> void:
	# Cascaded 2-pass RC low-pass keeps mobile speaker playback smooth and click-free.
	var dt := 1.0 / float(SAMPLE_RATE)
	var rc := 1.0 / (TAU * maxf(100.0, cutoff_hz))
	var alpha := clampf(dt / (rc + dt), 0.02, 0.98)
	var y1 := 0.0
	var y2 := 0.0
	for i in range(samples.size()):
		y1 += alpha * (samples[i] - y1)
		y2 += alpha * (y1 - y2)
		samples[i] = clampf(y2, -0.92, 0.92)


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

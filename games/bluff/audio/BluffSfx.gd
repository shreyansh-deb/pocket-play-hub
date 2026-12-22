class_name BluffSfx
extends Node
## Zero-asset procedural PCM AudioStreamWAV sound synthesizer tuned for warm phone speakers (360-920 Hz).
## Uses raised-cosine attacks and cascaded 2-pass RC low-pass filtering for crisp wooden/velvety foley.

const SAMPLE_RATE := 22050
const POOL_SIZE := 6

var muted: bool = false
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _pool_index: int = 0


func _ready() -> void:
	for _i in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.volume_db = -2.5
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
		stream = _streams.get("select", null)
	if stream == null:
		return
	var player := _players[_pool_index]
	_pool_index = (_pool_index + 1) % _players.size()
	player.stream = stream
	player.play()


func _build_buffers() -> void:
	_streams["select"] = _synth_wood_flick(0.048, 430.0, 710.0, 880.0, 0.30)
	_streams["deselect"] = _synth_wood_flick(0.042, 540.0, 380.0, 780.0, 0.25)
	_streams["toggle_on"] = _synth_wood_flick(0.052, 460.0, 660.0, 860.0, 0.26)
	_streams["toggle_off"] = _synth_wood_flick(0.048, 600.0, 395.0, 760.0, 0.24)
	_streams["flip"] = _synth_card_flip(0.062)
	_streams["play"] = _synth_felt_snap(0.082)
	_streams["pass"] = _synth_wood_knock(0.095)
	_streams["bluff"] = _synth_bluff_sting(0.28)
	_streams["win"] = _synth_win_chime(0.46)
	_streams["startup"] = _synth_startup_chime(0.44)


func _synth_wood_flick(duration: float, f_start: float, f_end: float, lp_hz: float, gain: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var attack_n := int(SAMPLE_RATE * 0.005)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	var harm := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f_start * 13.0)
	for i in range(n):
		var p := float(i) / float(maxi(1, n))
		var freq := lerpf(f_start, f_end, sqrt(p))
		phase += TAU * freq / float(SAMPLE_RATE)
		harm += TAU * minf(920.0, freq * 1.48) / float(SAMPLE_RATE)
		var atk := _raised_cosine_attack(i, attack_n)
		var env := exp(-9.5 * p) * atk
		var brush := rng.randf_range(-1.0, 1.0) * exp(-28.0 * p) * 0.10
		samples[i] = ((sin(phase) * 0.78 + sin(harm) * 0.22) * env * gain) + brush * atk
	_apply_lowpass(samples, clampf(lp_hz, 360.0, 920.0))
	return _pack_pcm16(samples)


func _synth_card_flip(duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var attack_n := int(SAMPLE_RATE * 0.004)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7711
	var phase := 0.0
	for i in range(n):
		var p := float(i) / float(maxi(1, n))
		var freq := lerpf(420.0, 790.0, p)
		phase += TAU * freq / float(SAMPLE_RATE)
		var atk := _raised_cosine_attack(i, attack_n)
		var paper := rng.randf_range(-1.0, 1.0) * sin(PI * clampf(p * 1.15, 0.0, 1.0)) * 0.20
		var body := sin(phase) * exp(-12.0 * p) * 0.24
		samples[i] = (paper + body) * atk
	_apply_lowpass(samples, 900.0)
	return _pack_pcm16(samples)


func _synth_felt_snap(duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var attack_n := int(SAMPLE_RATE * 0.004)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4219
	var phase := 0.0
	for i in range(n):
		var p := float(i) / float(maxi(1, n))
		var freq := lerpf(500.0, 365.0, p)
		phase += TAU * freq / float(SAMPLE_RATE)
		var atk := _raised_cosine_attack(i, attack_n)
		var body := sin(phase) * exp(-10.5 * p) * 0.32
		var brush := rng.randf_range(-1.0, 1.0) * exp(-21.0 * p) * 0.24
		samples[i] = (body + brush) * atk
	_apply_lowpass(samples, 840.0)
	return _pack_pcm16(samples)


func _synth_wood_knock(duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var attack_n := int(SAMPLE_RATE * 0.005)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	for i in range(n):
		var progress := float(i) / float(maxi(1, n))
		var second := progress >= 0.48
		var local_i := i - (int(0.48 * n) if second else 0)
		var lp := clampf(float(local_i) / float(maxi(1, int(0.52 * n))), 0.0, 1.0)
		var f_base := 395.0 if second else 430.0
		p1 += TAU * lerpf(f_base, 365.0, lp) / float(SAMPLE_RATE)
		p2 += TAU * lerpf(f_base * 1.48, 540.0, lp) / float(SAMPLE_RATE)
		var atk := _raised_cosine_attack(local_i, attack_n)
		var env := exp(-11.5 * lp) * atk * (0.78 if second else 1.0)
		samples[i] = (sin(p1) * 0.26 + sin(p2) * 0.12) * env
	_apply_lowpass(samples, 740.0)
	return _pack_pcm16(samples)


func _synth_bluff_sting(duration: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * duration)
	var attack_n := int(SAMPLE_RATE * 0.008)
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
		var env := exp(-5.0 * local_p) * atk
		samples[i] = (sin(TAU * f_a * t) * 0.25 + sin(TAU * f_b * t) * 0.17) * env
	_apply_lowpass(samples, 880.0)
	return _pack_pcm16(samples)


func _synth_win_chime(duration: float) -> AudioStreamWAV:
	var notes := [440.0, 554.37, 659.25, 880.0]
	var n := int(SAMPLE_RATE * duration)
	var attack_n := int(SAMPLE_RATE * 0.009)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var step_len := float(n) * 0.15
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var acc := 0.0
		for k in range(notes.size()):
			var start_idx := int(float(k) * step_len)
			if i >= start_idx:
				var li := i - start_idx
				var dt := float(li) / float(SAMPLE_RATE)
				var atk := _raised_cosine_attack(li, attack_n)
				var env := exp(-6.0 * dt) * atk
				acc += sin(TAU * notes[k] * t) * env * 0.22
		samples[i] = acc
	_apply_lowpass(samples, 920.0)
	return _pack_pcm16(samples)


func _synth_startup_chime(duration: float) -> AudioStreamWAV:
	var notes := [392.0, 523.25, 659.25]
	var n := int(SAMPLE_RATE * duration)
	var attack_n := int(SAMPLE_RATE * 0.012)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var step_len := float(n) * 0.14
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var acc := 0.0
		for k in range(notes.size()):
			var start_idx := int(float(k) * step_len)
			if i >= start_idx:
				var li := i - start_idx
				var dt := float(li) / float(SAMPLE_RATE)
				var atk := _raised_cosine_attack(li, attack_n)
				var env := exp(-5.2 * dt) * atk
				acc += (sin(TAU * notes[k] * t) * 0.80 + sin(TAU * notes[k] * 0.5 * t) * 0.20) * env * 0.18
		samples[i] = acc
	_apply_lowpass(samples, 920.0)
	return _pack_pcm16(samples)


func _raised_cosine_attack(idx: int, attack_samples: int) -> float:
	if attack_samples <= 1 or idx >= attack_samples:
		return 1.0
	var p := clampf(float(idx) / float(attack_samples), 0.0, 1.0)
	return 0.5 * (1.0 - cos(PI * p))


func _apply_lowpass(samples: PackedFloat32Array, cutoff_hz: float) -> void:
	var dt := 1.0 / float(SAMPLE_RATE)
	var rc := 1.0 / (TAU * maxf(180.0, cutoff_hz))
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

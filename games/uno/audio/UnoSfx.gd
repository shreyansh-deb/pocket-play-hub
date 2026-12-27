class_name UnoSfx
extends Node
## Zero-asset procedural PCM AudioStreamWAV synthesizer tuned cleanly for mobile speakers (360-920 Hz).

const SAMPLE_RATE := 22050
const POOL_SIZE := 6

var muted: bool = false
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _pool_index: int = 0


func _ready() -> void:
	for _i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = -2.5
		add_child(p)
		_players.append(p)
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
	var stream: AudioStreamWAV = _streams.get(sfx_name, _streams.get("select", null))
	if stream == null:
		return
	var p := _players[_pool_index]
	_pool_index = (_pool_index + 1) % _players.size()
	p.stream = stream
	p.play()


func _build_buffers() -> void:
	_streams["select"] = _synth_tone(0.048, 440.0, 680.0, 880.0, 0.28)
	_streams["flip"] = _synth_tone(0.056, 390.0, 740.0, 900.0, 0.26)
	_streams["draw"] = _synth_tone(0.072, 360.0, 520.0, 840.0, 0.28)
	_streams["play"] = _synth_snap(0.078, 520.0, 760.0)
	_streams["action"] = _synth_snap(0.115, 420.0, 840.0)
	_streams["wild"] = _synth_chord([440.0, 554.37, 659.25], 0.22, 0.25)
	_streams["uno"] = _synth_arpeggio([587.33, 880.0], 0.085, 0.30)
	_streams["penalty"] = _synth_arpeggio([392.0, 311.13], 0.11, 0.28)
	_streams["win"] = _synth_arpeggio([523.25, 659.25, 783.99, 880.0], 0.105, 0.32)


func _synth_tone(dur: float, f0: float, f1: float, lp_hz: float, gain: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var atk_n := int(SAMPLE_RATE * 0.005)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in range(n):
		var p := float(i) / float(maxi(1, n))
		var freq := lerpf(f0, f1, sqrt(p))
		ph += TAU * freq / float(SAMPLE_RATE)
		var atk := 0.5 - 0.5 * cos(PI * float(i) / float(atk_n)) if i < atk_n else 1.0
		s[i] = sin(ph) * exp(-9.5 * p) * atk * gain
	_lowpass(s, lp_hz)
	return _pack(s)


func _synth_snap(dur: float, f0: float, f1: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var atk_n := int(SAMPLE_RATE * 0.004)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4096
	for i in range(n):
		var p := float(i) / float(maxi(1, n))
		ph += TAU * lerpf(f0, f1, p) / float(SAMPLE_RATE)
		var atk := 0.5 - 0.5 * cos(PI * float(i) / float(atk_n)) if i < atk_n else 1.0
		var body := sin(ph) * exp(-10.0 * p) * 0.30
		var crisp := rng.randf_range(-1.0, 1.0) * exp(-28.0 * p) * 0.18
		s[i] = (body + crisp) * atk
	_lowpass(s, 910.0)
	return _pack(s)


func _synth_chord(freqs: Array, dur: float, gain: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var atk_n := int(SAMPLE_RATE * 0.01)
	var s := PackedFloat32Array()
	s.resize(n)
	var phases: Array[float] = []
	phases.resize(freqs.size())
	for i in range(n):
		var p := float(i) / float(maxi(1, n))
		var atk := 0.5 - 0.5 * cos(PI * float(i) / float(atk_n)) if i < atk_n else 1.0
		var acc := 0.0
		for k in range(freqs.size()):
			phases[k] += TAU * float(freqs[k]) / float(SAMPLE_RATE)
			acc += sin(phases[k])
		s[i] = (acc / float(maxi(1, freqs.size()))) * exp(-6.5 * p) * atk * gain
	_lowpass(s, 920.0)
	return _pack(s)


func _synth_arpeggio(freqs: Array, note_dur: float, gain: float) -> AudioStreamWAV:
	var n_note := int(SAMPLE_RATE * note_dur)
	var total_n := n_note * freqs.size()
	var atk_n := int(SAMPLE_RATE * 0.006)
	var s := PackedFloat32Array()
	s.resize(total_n)
	var ph := 0.0
	for k in range(freqs.size()):
		var f := float(freqs[k])
		for i in range(n_note):
			var idx := k * n_note + i
			var p := float(i) / float(maxi(1, n_note))
			ph += TAU * f / float(SAMPLE_RATE)
			var atk := 0.5 - 0.5 * cos(PI * float(i) / float(atk_n)) if i < atk_n else 1.0
			s[idx] = sin(ph) * exp(-7.2 * p) * atk * gain
	_lowpass(s, 920.0)
	return _pack(s)


func _lowpass(samples: PackedFloat32Array, cutoff_hz: float) -> void:
	var dt := 1.0 / float(SAMPLE_RATE)
	var rc := 1.0 / (TAU * clampf(cutoff_hz, 360.0, 920.0))
	var alpha := dt / (rc + dt)
	for _pass in range(2):
		var prev := 0.0
		for i in range(samples.size()):
			prev += alpha * (samples[i] - prev)
			samples[i] = prev


func _pack(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var val := clampi(int(round(clampf(samples[i], -0.96, 0.96) * 32767.0)), -32768, 32767)
		bytes[i * 2] = val & 0xFF
		bytes[i * 2 + 1] = (val >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = bytes
	return stream

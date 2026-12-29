extends Node
## Placeholder SFX synthesised at runtime (no audio assets needed).
## Autoload: AudioManager. Usage: AudioManager.play("click", pitch, volume_db)

const MIX_RATE := 22050
const VOICES := 8

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	_streams["click"] = _tone(880.0, 0.05, "square", 0.30)
	_streams["place"] = _tone(740.0, 0.09, "sine", 0.40)
	_streams["box_full"] = _tone(1046.5, 0.20, "sine", 0.45)
	_streams["unlock"] = _tone(587.33, 0.16, "sine", 0.40)
	_streams["rotate"] = _tone(360.0, 0.045, "square", 0.20)
	_streams["link"] = _tone(987.77, 0.09, "sine", 0.28)
	_streams["toggle_on"] = _tone(659.25, 0.06, "sine", 0.34)
	_streams["toggle_off"] = _tone(440.0, 0.06, "sine", 0.34)
	_streams["shoot"] = _tone(1046.5, 0.04, "square", 0.14)
	_streams["pop"] = _tone(660.0, 0.08, "sine", 0.36)
	_streams["send"] = _tone(392.0, 0.09, "sine", 0.30)
	_streams["sand"] = _tone(420.0, 0.035, "sine", 0.15)
	_streams["plate_fall"] = _thud()
	_streams["win"] = _arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.10)
	_streams["invalid"] = _tone(165.0, 0.08, "square", 0.22)
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if not _streams.has(sound):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _streams[sound]
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()


func _wav(bytes: PackedByteArray) -> AudioStreamWAV:
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = MIX_RATE
	s.stereo = false
	s.data = bytes
	return s


func _tone(freq: float, dur: float, wave: String, amp: float) -> AudioStreamWAV:
	var n := int(MIX_RATE * dur)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var attack := 0.004
	var release := maxf(dur * 0.35, 0.005)
	for i in n:
		var t := float(i) / MIX_RATE
		var env := minf(1.0, t / attack) * minf(1.0, (dur - t) / release)
		var phase := fmod(t * freq, 1.0)
		var v: float
		if wave == "square":
			v = 1.0 if phase < 0.5 else -1.0
		else:
			v = sin(TAU * t * freq)
		v *= env * amp
		bytes.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(bytes)


func _thud() -> AudioStreamWAV:
	var dur := 0.28
	var n := int(MIX_RATE * dur)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var phase := 0.0
	for i in n:
		var t := float(i) / MIX_RATE
		var env := exp(-t * 14.0) * minf(1.0, t / 0.004)
		phase += TAU * (110.0 - 60.0 * t / dur) / MIX_RATE
		var v := (sin(phase) * 0.8 + rng.randf_range(-1.0, 1.0) * 0.35 * exp(-t * 30.0)) * env * 0.5
		bytes.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(bytes)


func _arpeggio(freqs: Array, step: float) -> AudioStreamWAV:
	var dur := step * freqs.size() + 0.22
	var n := int(MIX_RATE * dur)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var t := float(i) / MIX_RATE
		var note := int(t / step)
		if note >= freqs.size():
			continue
		var nt := t - note * step
		var env := minf(1.0, nt / 0.004) * exp(-nt * 9.0)
		var v := sin(TAU * float(freqs[note]) * nt) * env * 0.35
		bytes.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(bytes)

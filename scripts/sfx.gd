extends Node
## Procedural sound: every effect and the score are synthesized at startup (no audio files needed).
const RATE := 22050
var lib = {}
var players: Array = []
var idx = 0
var music: AudioStreamPlayer
var lp: AudioEffectLowPassFilter
var rate = 1.0
var _thread: Thread
var _music_stream: AudioStreamWAV

func _ready() -> void:
	_buses()
	for i in 24:
		var p = AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		players.append(p)
	music = AudioStreamPlayer.new()
	music.bus = "Music"
	add_child(music)
	_build_sfx()
	_thread = Thread.new()
	_thread.start(_build_music)

func _exit_tree() -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()

func _buses() -> void:
	AudioServer.add_bus(1)
	AudioServer.set_bus_name(1, "SFX")
	AudioServer.set_bus_send(1, "Master")
	var rv = AudioEffectReverb.new()
	rv.room_size = 0.6
	rv.damping = 0.55
	rv.wet = 0.16
	rv.dry = 1.0
	AudioServer.add_bus_effect(1, rv)
	AudioServer.add_bus(2)
	AudioServer.set_bus_name(2, "Music")
	AudioServer.set_bus_send(2, "Master")
	lp = AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 20000
	AudioServer.add_bus_effect(2, lp)
	AudioServer.set_bus_volume_db(2, -7.0)
	var comp = AudioEffectCompressor.new()
	comp.threshold = -12.0
	comp.ratio = 4.0
	AudioServer.add_bus_effect(0, comp)

# ---------- synthesis helpers ----------
static func _coef(fc: float) -> float:
	return 1.0 - exp(-TAU * fc / RATE)

static func _noise(dur: float, lp0: float, lp1: float, decay: float, gain: float, attack := 0.002, hp := 0.0) -> PackedFloat32Array:
	var n = int(dur * RATE)
	var out = PackedFloat32Array()
	out.resize(n)
	var y = 0.0
	var h = 0.0
	var hc = _coef(hp) if hp > 0.0 else 0.0
	for i in n:
		var t = float(i) / RATE
		var k = t / dur
		var fc = lp0 * pow(lp1 / lp0, k)
		y += _coef(fc) * (randf() * 2.0 - 1.0 - y)
		var s = y
		if hp > 0.0:
			h += hc * (s - h)
			s -= h
		var env: float = min(1.0, t / attack) * exp(-t * decay)
		out[i] = s * env * gain * 2.2
	return out

static func _tone(dur: float, f0: float, f1: float, decay: float, gain: float, wave := 0, attack := 0.003) -> PackedFloat32Array:
	var n = int(dur * RATE)
	var out = PackedFloat32Array()
	out.resize(n)
	var ph = 0.0
	for i in n:
		var t = float(i) / RATE
		var f = f0 * pow(f1 / f0, t / dur)
		ph += f / RATE
		var x = fmod(ph, 1.0)
		var s = 0.0
		match wave:
			0: s = sin(TAU * x)
			1: s = 1.0 if x < 0.5 else -1.0
			2: s = 2.0 * x - 1.0
			3: s = 4.0 * abs(x - 0.5) - 1.0
		var env: float = min(1.0, t / attack) * exp(-t * decay)
		out[i] = s * env * gain
	return out

static func _mix(arrs: Array, delays: Array = []) -> PackedFloat32Array:
	var n = 0
	for j in arrs.size():
		var d = int((delays[j] if j < delays.size() else 0.0) * RATE)
		n = max(n, arrs[j].size() + d)
	var out = PackedFloat32Array()
	out.resize(n)
	for j in arrs.size():
		var d = int((delays[j] if j < delays.size() else 0.0) * RATE)
		var a: PackedFloat32Array = arrs[j]
		for i in a.size():
			out[i + d] += a[i]
	return out

static func _wav(s: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data = PackedByteArray()
	data.resize(s.size() * 2)
	for i in s.size():
		data.encode_s16(i * 2, int(clamp(s[i], -1.0, 1.0) * 32000.0))
	var w = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = s.size()
	return w

func _build_sfx() -> void:
	lib.shot = _wav(_mix([_noise(0.10, 9000, 1400, 40, 0.8, 0.001, 300), _noise(0.5, 2200, 180, 7, 0.55), _tone(0.26, 150, 36, 13, 0.95)]))
	lib.eshot = _wav(_mix([_noise(0.08, 9000, 2000, 50, 0.5, 0.001, 600), _noise(0.4, 2600, 260, 9, 0.35), _tone(0.18, 200, 60, 16, 0.4)]))
	lib.shotgun = _wav(_mix([_noise(0.14, 7000, 900, 28, 0.9, 0.001, 200), _noise(0.7, 1600, 120, 5, 0.7), _tone(0.35, 110, 30, 9, 1.0)]))
	lib.shell = _wav(_mix([_tone(0.05, 4200, 3900, 60, 0.12), _tone(0.05, 3400, 3300, 60, 0.1), _tone(0.04, 5100, 5000, 70, 0.08)], [0.0, 0.09, 0.17]))
	lib.punch = _wav(_mix([_noise(0.14, 1400, 200, 22, 0.95), _tone(0.16, 120, 45, 18, 0.8)]))
	lib.flesh = _wav(_mix([_noise(0.12, 800, 160, 24, 0.7), _tone(0.1, 95, 50, 25, 0.4)]))
	lib.head = _wav(_mix([_noise(0.16, 1600, 250, 18, 0.8, 0.001, 200), _tone(0.2, 75, 35, 14, 0.7)]))
	lib.wall = _wav(_mix([_noise(0.06, 9000, 5000, 60, 0.3, 0.001, 2500), _tone(0.22, 2600, 1500, 12, 0.05, 3)]))
	lib.whoosh = _wav(_noise(0.28, 500, 3200, 9, 0.35, 0.09))
	lib.slow_in = _wav(_mix([_tone(1.0, 420, 50, 3.5, 0.45), _noise(0.9, 3500, 180, 3, 0.3, 0.05)]))
	lib.slow_out = _wav(_noise(0.6, 200, 3000, 5, 0.25, 0.25))
	lib.tick = _wav(_tone(0.03, 2600, 2600, 90, 0.15, 1))
	lib.tock = _wav(_tone(0.03, 2100, 2100, 90, 0.15, 1))
	lib.laser = _wav(_tone(0.09, 1900, 1900, 25, 0.12))
	lib.reload = _wav(_mix([_noise(0.03, 9000, 6000, 80, 0.4, 0.001, 3000), _noise(0.04, 5000, 3000, 60, 0.45, 0.001, 1500), _tone(0.04, 900, 900, 60, 0.12, 3)], [0.0, 0.55, 0.56]))
	lib.empty = _wav(_tone(0.025, 1700, 1700, 100, 0.15, 1))
	lib.hurt = _wav(_mix([_noise(0.2, 600, 90, 14, 0.9), _tone(0.16, 90, 50, 14, 0.25, 2)]))
	lib.beat = _wav(_mix([_tone(0.16, 62, 40, 18, 0.7), _tone(0.16, 58, 38, 18, 0.5)], [0.0, 0.2]))
	lib.perfect = _wav(_mix([_tone(0.8, 1320, 1320, 3.5, 0.18, 3), _tone(0.9, 1980, 1980, 3.5, 0.08, 3)], [0.0, 0.05]))
	lib.knife = _wav(_noise(0.15, 4000, 8000, 14, 0.3, 0.03, 2500))
	lib.glass = _wav(_mix([_noise(0.2, 9000, 7000, 16, 0.35, 0.001, 4000), _tone(0.15, 4300, 4200, 20, 0.06), _tone(0.15, 6100, 6000, 22, 0.05)], [0.0, 0.03, 0.07]))
	lib.door = _wav(_noise(0.35, 400, 90, 9, 0.6))
	lib.slam = _wav(_mix([_noise(0.45, 700, 60, 8, 0.9), _tone(0.4, 70, 30, 8, 0.9)]))
	lib.logo = _wav(_mix([_tone(3.4, 55, 27, 1.1, 0.95, 0, 0.01), _noise(2.4, 1000, 60, 1.6, 0.6), _tone(3.6, 110, 110, 0.7, 0.05, 2, 0.8), _tone(3.0, 880, 880, 1.0, 0.04, 0, 1.2)], [0, 0, 0, 0.3]))
	lib.title = _wav(_mix([_tone(2.6, 46, 30, 1.2, 0.85), _noise(1.8, 4500, 250, 2.0, 0.35), _tone(2.4, 1760, 1760, 1.4, 0.05, 3)]))
	lib.ui = _wav(_tone(0.05, 1200, 1200, 50, 0.08, 3))

func _build_music() -> void:
	# 8 bars of a dark D-minor pulse at 100 bpm; loops seamlessly.
	var bpm = 100.0
	var step = 60.0 / bpm / 4.0
	var steps = 16 * 8
	var n = int(steps * step * RATE)
	var buf = PackedFloat32Array()
	buf.resize(n)
	var N = func(m: float) -> float: return 440.0 * pow(2.0, (m - 69.0) / 12.0)
	var bass = [38, 0, 38, 0, 38, 41, 0, 38, 36, 0, 36, 0, 33, 0, 36, 0]
	var chords = [[62, 65, 69], [58, 62, 65], [60, 64, 67], [57, 60, 64]]
	var arp = [74, 77, 81, 77, 74, 72, 69, 72]
	for s in steps:
		var t0 = int(s * step * RATE)
		var st = s % 16
		var bar = int(s / 16) % 4
		if st % 4 == 0: _add(buf, t0, _tone(0.35, 130, 42, 9, 0.75))
		if st % 2 == 1: _add(buf, t0, _noise(0.04, 9000, 9000, 80, 0.08, 0.001, 6000))
		if st == 4 or st == 12: _add(buf, t0, _noise(0.2, 2400, 900, 16, 0.3, 0.001, 500))
		var b: int = bass[st]
		if b > 0:
			var f: float = N.call(float(b - 12))
			_add(buf, t0, _lp(_mix([_tone(step * 1.8, f, f, 3.0, 0.22, 2), _tone(step * 1.8, f * 1.006, f * 1.006, 3.0, 0.16, 1)]), 650.0))
		if st == 0:
			for m in chords[bar]:
				var fp: float = N.call(float(m - 12))
				_add(buf, t0, _lp(_tone(step * 16.0, fp, fp, 0.25, 0.045, 3, 0.4), 1800.0))
		if s >= 64 and st % 2 == 0:
			var fa: float = N.call(float(arp[(st / 2 + bar) % 8]))
			_add(buf, t0, _lp(_tone(step * 1.2, fa, fa, 6.0, 0.035, 1), 2400.0))
	# fold the tail of long notes back to the start so the loop is seamless
	_music_stream = _wav(buf, true)

static func _lp(a: PackedFloat32Array, fc: float) -> PackedFloat32Array:
	var c = _coef(fc)
	var y = 0.0
	for i in a.size():
		y += c * (a[i] - y)
		a[i] = y
	return a

static func _add(buf: PackedFloat32Array, at: int, a: PackedFloat32Array) -> void:
	var n = buf.size()
	for i in a.size():
		buf[(at + i) % n] += a[i]

# ---------- playback ----------
func play(name: String, vol_db := 0.0, pitch_var := 0.06) -> void:
	if not lib.has(name):
		return
	var p: AudioStreamPlayer = players[idx]
	idx = (idx + 1) % players.size()
	p.stream = lib[name]
	p.volume_db = vol_db
	p.pitch_scale = max(0.3, rate * (1.0 + randf_range(-pitch_var, pitch_var)))
	p.play()

func set_time(ts: float) -> void:
	rate = 0.55 + 0.45 * ts
	lp.cutoff_hz = 380.0 + 19000.0 * ts * ts

func music_on(on: bool, vol_db := -7.0) -> void:
	if on:
		if _thread and _thread.is_started() and not _thread.is_alive():
			_thread.wait_to_finish()
		if _music_stream and not music.playing:
			music.stream = _music_stream
			music.play()
		AudioServer.set_bus_volume_db(2, vol_db)
	else:
		music.stop()

func music_ready() -> bool:
	return _music_stream != null

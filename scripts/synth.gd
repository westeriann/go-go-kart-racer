extends Node
## Tiny software synth (autoload "Synth"): engine drone, sound effects and a looping
## chip-style soundtrack, all generated at 22 kHz for a lo-fi early-2000s feel.

const RATE := 22050.0
const PROGS := [
	[[0, 4, 7], [7, 11, 14], [9, 12, 16], [5, 9, 12]],      # menu: I V vi IV
	[[0, 4, 7], [5, 9, 12], [7, 11, 14], [9, 12, 16]],      # beach: I IV V vi
	[[9, 12, 16], [5, 9, 12], [0, 4, 7], [7, 11, 14]],      # night: vi IV I V
	[[0, 4, 7], [5, 9, 12], [7, 11, 14], [0, 4, 12]],       # victory: I IV V I
	[[2, 5, 9], [0, 4, 7], [7, 11, 14], [5, 9, 12]],        # snow: ii I V IV
	[[0, 4, 7], [9, 12, 16], [2, 5, 9], [7, 11, 14]],       # candy: I vi ii V
	[[9, 12, 16], [7, 11, 14], [5, 9, 12], [7, 11, 14]],    # neon: vi V IV V
	[[9, 12, 16], [2, 5, 9], [4, 8, 11], [9, 12, 16]],      # haunted: vi ii III vi
	[[0, 3, 7], [10, 14, 17], [8, 12, 15], [7, 11, 14]],    # battle: i VII VI V
]
const TEMPOS := [118.0, 152.0, 140.0, 168.0, 146.0, 160.0, 172.0, 128.0, 176.0]
const ARP := [0, 1, 2, 1, 2, 0, 1, 2]

var master := 0.8
var engine_on := false
var engine_rpm := 0.0
var music_on := true
var music_style := 0
var music_vol := 0.55
var sfx_vol := 1.0
## Music level while the announcer talks (Voice moves it between 0.4 and 1).
var duck := 1.0

var _player: AudioStreamPlayer
var _pb: AudioStreamGeneratorPlayback
var _voices: Array = []
var _rng := RandomNumberGenerator.new()
var _rpm_s := 0.0
var _eph := 0.0
var _eph2 := 0.0
var _sample := 0
var _step := -1
var _bph := 0.0
var _lph := 0.0
var _kph := 0.0
var _bf := 0.0
var _lf := 0.0
var _benv := 0.0
var _lenv := 0.0
var _kenv := 0.0
var _henv := 0.0
var _senv := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.15
	_player.stream = gen
	_player.volume_db = -4.0
	add_child(_player)
	_player.play()
	_pb = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func _process(_delta: float) -> void:
	if _pb == null:
		return
	var n := _pb.get_frames_available()
	if n <= 0:
		return
	var buf := PackedVector2Array()
	buf.resize(n)
	for i in n:
		var s := _next() * master
		s = clampf(s, -1.0, 1.0)
		buf[i] = Vector2(s, s)
	_pb.push_buffer(buf)


static func _midi(n: float) -> float:
	return 440.0 * pow(2.0, (n - 69.0) / 12.0)


func _next() -> float:
	var out := 0.0
	# Engine drone: saw + square, pitch follows speed.
	if engine_on:
		_rpm_s += (engine_rpm - _rpm_s) * 0.0008
		var f := 42.0 + _rpm_s * 105.0
		_eph = fmod(_eph + f / RATE, 1.0)
		_eph2 = fmod(_eph2 + f * 0.502 / RATE, 1.0)
		var saw := _eph * 2.0 - 1.0
		var sq := 1.0 if _eph2 < 0.5 else -1.0
		out += (saw * 0.55 + sq * 0.45) * 0.09
	# One-shot voices: [kind, freq, phase, t, dur, vol, slide_per_sample, held, env_mode]
	var i := _voices.size() - 1
	while i >= 0:
		var v: Array = _voices[i]
		v[3] += 1.0 / RATE
		var t: float = v[3]
		if t >= v[4]:
			_voices.remove_at(i)
		elif t >= 0.0:
			var x: float = t / v[4]
			var amp := 0.0
			match int(v[8]):
				0: amp = (1.0 - x) * (1.0 - x)          # hit: fast decay
				1: amp = x * x * minf(1.0, (1.0 - x) * 12.0)  # swell, then cut
				_: amp = 1.0 - x * x * x                # held note, late fade
			v[1] *= v[6]
			var np: float = v[2] + v[1] / RATE
			var wrapped := np >= 1.0
			v[2] = fmod(np, 1.0)
			var ph: float = v[2]
			var w := 0.0
			match int(v[0]):
				0: w = 1.0 if ph < 0.5 else -1.0
				1: w = _rng.randf() * 2.0 - 1.0
				2: w = sin(ph * TAU)
				3: w = absf(ph * 4.0 - 2.0) - 1.0
				4:
					# Pitched noise: hold a random value for one cycle (crunchy whooshes).
					if wrapped:
						v[7] = _rng.randf() * 2.0 - 1.0
					w = v[7]
				5:
					# Drum roll: noise struck once per cycle.
					w = (_rng.randf() * 2.0 - 1.0) * (1.0 - ph) * (1.0 - ph)
			out += w * amp * float(v[5])
		i -= 1
	out *= sfx_vol
	if music_on:
		out += _music() * music_vol * duck
	return out


func _music() -> float:
	var style := clampi(music_style, 0, PROGS.size() - 1)
	var step_len := int(RATE * 60.0 / TEMPOS[style] / 4.0)
	if _sample % step_len == 0:
		_step += 1
		var prog: Array = PROGS[style]
		var chord: Array = prog[(_step / 16) % 4]
		var s16 := _step % 16
		if s16 in [0, 3, 6, 8, 11, 14]:
			_bf = _midi(36 + chord[0] + (12 if s16 == 6 or s16 == 14 else 0))
			_benv = 1.0
		var arp_i: int = ARP[_step % 8]
		_lf = _midi(72 + chord[arp_i] + (12 if (_step / 32) % 2 == 1 and s16 >= 12 else 0))
		_lenv = 1.0
		if s16 % 4 == 0:
			_kenv = 1.0
		if s16 % 2 == 1:
			_henv = 1.0
		if s16 == 4 or s16 == 12:
			_senv = 1.0
	_sample += 1
	_bph = fmod(_bph + _bf / RATE, 1.0)
	_lph = fmod(_lph + _lf / RATE, 1.0)
	_kph = fmod(_kph + (45.0 + 110.0 * _kenv) / RATE, 1.0)
	var o := 0.0
	o += (1.0 if _bph < 0.5 else -1.0) * 0.07 * _benv
	o += (1.0 if _lph < 0.25 else -1.0) * 0.035 * _lenv
	o += sin(_kph * TAU) * 0.16 * _kenv
	var nz := _rng.randf() * 2.0 - 1.0
	o += nz * 0.025 * _henv + nz * 0.06 * _senv
	_benv *= 0.99985
	_lenv *= 0.9996
	_kenv *= 0.9993
	_henv *= 0.997
	_senv *= 0.9992
	return o


## kind: 0 square, 1 noise, 2 sine, 3 triangle, 4 pitched noise, 5 drum roll.
## slide: frequency multiplier per second. env: 0 hit, 1 swell, 2 held.
func voice(kind: int, freq: float, dur: float, vol: float, slide := 1.0, delay := 0.0, env := 0) -> void:
	if _voices.size() > 40:
		return
	_voices.append([kind, freq, 0.0, -delay, dur, vol, pow(slide, 1.0 / RATE), 0.0, env])


static func _hz(semi: float) -> float:
	return 440.0 * pow(2.0, (semi - 69.0) / 12.0)


## Orchestra-hit style stab: a stacked chord, a noise snap and a sub drop.
func _stab(root: int, chord: Array, vol: float, delay := 0.0) -> void:
	for n: int in chord:
		voice(0, _hz(root + n), 0.34, vol, 1.0, delay)
		voice(0, _hz(root + n) * 1.006, 0.34, vol * 0.6, 1.0, delay)
	voice(3, _hz(root - 12), 0.45, vol * 1.4, 1.0, delay)
	voice(4, 5000, 0.12, 0.12, 0.7, delay)
	voice(2, 120, 0.4, 0.28, 0.25, delay)


## Gibberish "voice" in the spirit of era cartoon racers: 2-4 blippy syllables whose
## pitch is the character's and whose glide follows the mood.
func chatter(pitch: float, mood: String, vol := 0.1) -> void:
	var n := randi_range(2, 4)
	var t := 0.0
	for i in n:
		var f := 240.0 * pitch * randf_range(0.85, 1.3)
		var d := randf_range(0.05, 0.09)
		var slide := randf_range(0.8, 1.4)
		match mood:
			"happy":
				slide = 2.6
			"excited":
				slide = 4.0
				f *= 1.2
			"angry":
				slide = 0.55
				f *= 0.8
			"hurt":
				slide = 0.3
				f *= 1.35
			"sad":
				slide = 0.6
				f *= 0.75
				d *= 1.6
		if i == n - 1:
			d *= 1.5
		voice(0, f, d, vol, slide, t)
		voice(3, f * 2.01, d, vol * 0.6, slide, t)
		t += d + randf_range(0.015, 0.04)


func play(sfx: String, arg := 0) -> void:
	match sfx:
		"count":
			voice(0, 440, 0.2, 0.18)
		"go":
			voice(0, 880, 0.55, 0.16)
			voice(0, 1320, 0.55, 0.08)
			_stab(60, [0, 4, 7, 12], 0.04)
			play("crash")
		"boost":
			voice(1, 0, 0.45, 0.16)
			voice(0, 180, 0.4, 0.07, 4.0)
		"item_get":
			voice(0, 520, 0.12, 0.12)
			voice(0, 780, 0.12, 0.12, 1.0, 0.08)
			voice(0, 1040, 0.18, 0.12, 1.0, 0.16)
		"roulette":
			voice(0, 1400, 0.03, 0.06)
		"shoot":
			voice(1, 0, 0.3, 0.14)
			voice(0, 900, 0.3, 0.07, 0.25)
		"drop":
			voice(2, 300, 0.2, 0.2, 0.4)
		"hit":
			voice(1, 0, 0.5, 0.22)
			voice(0, 320, 0.55, 0.1, 0.15)
		"shield":
			voice(3, 600, 0.4, 0.15, 2.5)
		"bump":
			voice(1, 0, 0.12, 0.18)
			voice(2, 110, 0.18, 0.25, 0.5)
		"tier":
			voice(2, 900.0 + arg * 350.0, 0.1, 0.13)
		"trick":
			voice(0, 500, 0.3, 0.1, 3.5)
		"lap":
			voice(0, 784, 0.15, 0.14)
			voice(0, 1047, 0.3, 0.14, 1.0, 0.15)
		"final":
			for k in 4:
				voice(0, 660.0 + k * 110.0, 0.12, 0.14, 1.0, k * 0.12)
			voice(4, 400, 0.5, 0.08, 10.0, 0.0, 1)
			_stab(62, [0, 3, 7, 10], 0.035, 0.5)
		"finish":
			var notes := [523.0, 659.0, 784.0, 1047.0, 784.0, 1047.0]
			for k in notes.size():
				voice(0, notes[k], 0.25 if k < 5 else 0.6, 0.14, 1.0, k * 0.13)
			play("crash")
			play("cheer")
		"select":
			voice(0, 990, 0.06, 0.12)
		"confirm":
			voice(0, 660, 0.08, 0.14)
			voice(0, 990, 0.18, 0.14, 1.0, 0.08)
		"wipeout":
			voice(0, 500, 0.5, 0.12, 0.2)
		"whoosh":
			# Front-end panel swoosh: a short rising noise sweep.
			voice(4, 900, 0.16, 0.035, 5.0)
		# ---- Callouts and the podium ----
		"letter":
			# Each popup letter blips in a little higher than the last.
			voice(0, 520.0 * pow(1.09, arg), 0.045, 0.045, 1.6)
		"callout":
			# Small callouts: a chord stab plus a slide whistle, varied per word.
			var roots := [60, 63, 65, 67, 58]
			var chords := [[0, 4, 7, 12], [0, 5, 9, 12], [0, 4, 9, 14], [0, 3, 7, 10]]
			_stab(roots[arg % roots.size()], chords[(arg / 5) % chords.size()], 0.03)
			if arg % 2 == 0:
				voice(2, 500, 0.28, 0.08, 4.0)
			else:
				voice(2, 1400, 0.28, 0.08, 0.3)
		"callout_big":
			# Big callouts: a whoosh, a double stab, a boom and a cymbal.
			voice(4, 600, 0.22, 0.1, 14.0)
			_stab(60 + arg % 5, [0, 4, 7, 12], 0.035)
			_stab(67 + arg % 5, [0, 4, 7, 12], 0.035, 0.16)
			voice(2, 90, 0.7, 0.32, 0.3)
			play("crash")
		"crash":
			voice(4, 7500, 1.3, 0.1, 0.9)
			voice(1, 0, 0.2, 0.08)
		"drumroll":
			var d := 0.1 * maxf(arg, 8)
			voice(5, 24.0, d, 0.22, 1.0, 0.0, 1)
			voice(5, 19.0, d, 0.12, 1.0, 0.0, 1)
		"boing":
			voice(2, 140, 0.5, 0.24, 4.5)
			voice(3, 280, 0.35, 0.08, 3.5)
			voice(1, 0, 0.08, 0.12)
		"fanfare":
			# Brassy: two detuned squares and a triangle an octave down per note.
			var mel := [[67, 0.0, 0.14], [72, 0.15, 0.14], [76, 0.3, 0.14], [79, 0.45, 0.38], [76, 0.85, 0.14], [79, 1.0, 0.9]]
			for nt: Array in mel:
				var hz := _hz(nt[0])
				voice(0, hz, nt[2], 0.07, 1.0, nt[1], 2)
				voice(0, hz * 1.008, nt[2], 0.05, 1.0, nt[1], 2)
				voice(3, hz * 0.5, nt[2], 0.09, 1.0, nt[1], 2)
		"airhorn":
			for b in 3:
				var at := b * 0.22
				var dur := 0.16 if b < 2 else 0.7
				voice(0, 455, dur, 0.06, 0.985, at, 2)
				voice(0, 462, dur, 0.06, 0.985, at, 2)
				voice(0, 690, dur, 0.04, 0.985, at, 2)
		"cheer":
			voice(4, 2400, 3.2, 0.06, 0.95, 0.0, 2)
			voice(4, 1500, 2.8, 0.05, 1.0, 0.15, 2)
			voice(2, 1700, 0.35, 0.05, 1.8, 0.5)
			voice(2, 1900, 0.4, 0.05, 1.7, 1.3)
		"firework":
			voice(2, 700, 0.55, 0.04, 3.2)
			voice(4, 240, 0.9, 0.2, 0.4, 0.55)
			voice(4, 6000, 0.7, 0.05, 0.6, 0.75)

extends Node
## Sound player (autoload "Synth"). Every tune and effect is original, composed and rendered
## ahead of time by tools/bake_audio.mjs, so playing them costs next to nothing per frame.
## Other code talks to it through Sfx: play a sound by name, or set one of the values below.

const TUNES := ["menu", "beach", "gorge", "victory", "snow", "candy", "neon", "haunted", "battle"]
## Sounds with several takes: the caller's number picks one, or a random take without one.
const TAKES := {"callout": 8, "callout_big": 5, "bump": 3, "tier": 3}
## Playback level per sound where the baked level needs a nudge, in decibels.
const TRIM := {"letter": -2.0, "select": 1.0, "hit": -3.0, "bump": -5.0, "drumroll": -5.0, "land": -5.0,
	"callout": -3.0, "callout_big": -4.0, "fanfare": -2.0, "firework": -5.0, "shoot": -5.0, "wipeout": -4.0, "boost": -2.0, "nitro": -3.0, "finish": -1.0}
const POOL := 24
const FADE := 0.45

var master := 0.8
var music_on := true
var music_style := 0
var music_vol := 0.55
## 1 is normal; the last lap runs a little faster and higher.
var music_rate := 1.0
var sfx_vol := 1.0
## Music level while the announcer talks (Voice moves it between 0.4 and 1).
var duck := 1.0
## Engine: on or off, revs from 0 to about 1.7, and how hard it is boosting or sliding (0 to 1).
var engine_on := false
var engine_rpm := 0.0
var boost_level := 0.0
var skid_level := 0.0

var _sounds := {}
var _pool: Array[AudioStreamPlayer] = []
var _next_player := 0
var _music: Array[AudioStreamPlayer] = []
var _front := 0
var _fade := 1.0
var _tune := -1
var _engine: AudioStreamPlayer
var _roar: AudioStreamPlayer
var _skid: AudioStreamPlayer
var _rpm := 0.0
var _boost := 0.0
var _slide := 0.0
## Chatter syllables waiting for their turn: [seconds left, clip, pitch, volume].
var _later: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Nothing may clip, however much happens at once.
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.6
	AudioServer.add_bus_effect(0, limiter)
	for f in ResourceLoader.list_directory("res://audio/sfx"):
		_sounds[f.get_basename()] = load("res://audio/sfx/" + f)
	for t: String in TUNES:
		ResourceLoader.load_threaded_request(_tune_path(t))
	for i in POOL:
		_pool.append(_new_player())
	for i in 2:
		_music.append(_new_player())
	_engine = _new_player("loop_engine")
	_roar = _new_player("loop_roar")
	_skid = _new_player("loop_skid")


func _new_player(clip := "") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = _sounds.get(clip)
	add_child(p)
	return p


static func _tune_path(t: String) -> String:
	return "res://audio/music/%s.res" % t


func _process(delta: float) -> void:
	_update_music(delta)
	_update_engine(delta)
	for i in range(_later.size() - 1, -1, -1):
		var s: Array = _later[i]
		s[0] -= delta
		if s[0] <= 0.0:
			_start(s[1], s[2], s[3])
			_later.remove_at(i)


func _update_music(delta: float) -> void:
	var want := clampi(music_style, 0, TUNES.size() - 1)
	if want != _tune:
		_tune = want
		_front = 1 - _front
		_music[_front].stream = ResourceLoader.load_threaded_get(_tune_path(TUNES[want])) if ResourceLoader.load_threaded_get_status(_tune_path(TUNES[want])) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED] else load(_tune_path(TUNES[want]))
		_music[_front].pitch_scale = music_rate
		_music[_front].play()
		_fade = 0.0
	_fade = minf(1.0, _fade + delta / FADE)
	var level := master * music_vol * duck * (1.0 if music_on else 0.0)
	_music[_front].volume_db = _db(level * _fade)
	_music[_front].pitch_scale = move_toward(_music[_front].pitch_scale, music_rate, delta * 0.08)
	var back := _music[1 - _front]
	if back.playing:
		back.volume_db = _db(level * (1.0 - _fade))
		if _fade >= 1.0:
			back.stop()


func _update_engine(delta: float) -> void:
	_rpm = lerpf(_rpm, engine_rpm, 1.0 - exp(-delta * 9.0))
	_boost = move_toward(_boost, boost_level, delta * 5.0)
	_slide = move_toward(_slide, skid_level, delta * 7.0)
	var on := 1.0 if engine_on else 0.0
	var vol := master * sfx_vol * on
	# A little unevenness keeps a steady speed from sounding like a test tone.
	var flutter := 1.0 + sin(Time.get_ticks_msec() * 0.031) * 0.006
	_loop(_engine, vol * (0.13 + 0.1 * clampf(_rpm, 0.0, 1.2)), (0.5 + 1.25 * _rpm) * flutter)
	_loop(_roar, vol * _boost * 0.6, 0.85 + 0.35 * _rpm)
	_loop(_skid, vol * _slide * 0.09, 0.9 + 0.25 * _rpm)


func _loop(p: AudioStreamPlayer, vol: float, pitch: float) -> void:
	if vol < 0.002:
		if p.playing:
			p.stop()
		return
	p.volume_db = _db(vol)
	p.pitch_scale = maxf(0.05, pitch)
	if not p.playing:
		p.play()


static func _db(level: float) -> float:
	return linear_to_db(maxf(level, 0.0001))


func _start(clip: String, pitch: float, vol: float) -> void:
	var s: AudioStream = _sounds.get(clip)
	if s == null:
		push_warning("no sound called " + clip)
		return
	# Take the next free player; when all are busy the oldest one gives way.
	var p := _pool[_next_player]
	for i in POOL:
		var q := _pool[(_next_player + i) % POOL]
		if not q.playing:
			p = q
			_next_player = (_next_player + i) % POOL
			break
	_next_player = (_next_player + 1) % POOL
	p.stream = s
	p.pitch_scale = pitch
	p.volume_db = _db(vol * master * sfx_vol)
	p.play()


func play(sfx: String, arg := -1) -> void:
	var clip := sfx
	var pitch := 1.0
	if TAKES.has(sfx):
		var n: int = TAKES[sfx]
		clip = "%s_%d" % [sfx, posmod(arg, n) if arg >= 0 else randi() % n]
	if sfx == "letter":
		# Each popup letter blips in a little higher than the last.
		pitch = pow(1.09, maxi(arg, 0))
	elif sfx in ["bump", "hit", "land", "boost", "firework", "whoosh", "drop"]:
		pitch = randf_range(0.94, 1.07)
	_start(clip, pitch, db_to_linear(TRIM.get(sfx, 0.0)))


## Gibberish "voice" in the spirit of era cartoon racers: a few quick syllables whose pitch is
## the character's and whose shape follows the mood.
func chatter(pitch: float, mood: String, vol := 0.1) -> void:
	if _later.size() > 12:
		return
	var m := mood if _sounds.has("chat_%s_0" % mood) else "happy"
	var n := randi_range(2, 4)
	var t := 0.0
	for i in n:
		_later.append([t, "chat_%s_%d" % [m, randi() % 3], pitch * randf_range(0.86, 1.22) * (0.88 if i == n - 1 else 1.0), vol * 2.6])
		t += randf_range(0.085, 0.13) * (1.5 if m == "sad" else 1.0)

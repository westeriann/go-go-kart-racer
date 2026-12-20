class_name Voice
extends Node
## The race announcer. Clips come from Kenney's Voiceover Pack (CC0, audio/announcer/) and
## run through a fighting-game announcer chain on their own bus: pitched down, low end
## pushed, compressed hard, a slapback echo and a big hall reverb. Music ducks under it.
##
## Call the static helpers from anywhere: Voice.say("final_round"), Voice.say("3", true).
## The node adds itself to the root the first time it is needed.

const BUS := "Announcer"
const LINES := ["1", "2", "3", "4", "5", "6", "go", "ready", "round", "final_round", "you_win",
	"you_lose", "congratulations", "new_highscore", "time_over", "hurry_up", "its_a_tie",
	"power_up", "game_over", "go_go_go", "target_destroyed", "look_out"]
## Per voice: [player pitch (also slows it), pitch shift (keeps speed), low boost dB].
const TONE := {"male": [0.9, 0.84, 6.0], "female": [0.96, 0.92, 3.0]}
## Seconds of silence between queued lines.
const GAP := 0.08

var _player: AudioStreamPlayer
var _queue: Array[String] = []
var _cache := {}
var _gap := 0.0
var _pitch_fx: AudioEffectPitchShift
var _eq: AudioEffectEQ6


static func _node() -> Voice:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	var v := tree.root.get_node_or_null("Voice") as Voice
	if v == null:
		v = Voice.new()
		v.name = "Voice"
		tree.root.add_child.call_deferred(v)
	return v


## Queue a line. `now` cuts off whatever is playing (countdown numbers, GO).
static func say(line: String, now := false) -> void:
	if voice_name() == "":
		return
	var v := _node()
	if v:
		v._say(line, now)


## Several lines in a row, e.g. ["round", "2"].
static func say_all(lines: Array, now := false) -> void:
	for i in lines.size():
		say(String(lines[i]), now and i == 0)


## "male", "female", or "" when the announcer is off.
static func voice_name() -> String:
	match Settings.announcer:
		0: return "male"
		1: return "female"
	return ""


static func path_for(voice: String, line: String) -> String:
	return "res://audio/announcer/%s/%s.ogg" % [voice, line]


static func is_talking() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var v := tree.root.get_node_or_null("Voice") as Voice if tree else null
	return v != null and v._player != null and v._player.playing


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_bus()
	_player = AudioStreamPlayer.new()
	_player.bus = BUS
	add_child(_player)


func _make_bus() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, "Master")
	# Deeper voice without dragging the words out.
	_pitch_fx = AudioEffectPitchShift.new()
	_pitch_fx.pitch_scale = 0.84
	_pitch_fx.oversampling = 8
	AudioServer.add_bus_effect(i, _pitch_fx)
	# Chest and boom: lift the lows, take the fizz off the top.
	_eq = AudioEffectEQ6.new()
	_eq.set_band_gain_db(0, 2.0)
	_eq.set_band_gain_db(1, 6.0)
	_eq.set_band_gain_db(2, 3.0)
	_eq.set_band_gain_db(3, 0.0)
	_eq.set_band_gain_db(4, 1.5)
	_eq.set_band_gain_db(5, -5.0)
	AudioServer.add_bus_effect(i, _eq)
	# A touch of grit, then squash it so every word hits at full size.
	var drive := AudioEffectDistortion.new()
	drive.mode = AudioEffectDistortion.MODE_OVERDRIVE
	drive.drive = 0.12
	drive.pre_gain = 0.0
	drive.post_gain = -2.0
	AudioServer.add_bus_effect(i, drive)
	var comp := AudioEffectCompressor.new()
	comp.threshold = -20.0
	comp.ratio = 6.0
	comp.attack_us = 200.0
	comp.release_ms = 120.0
	comp.gain = 12.0
	AudioServer.add_bus_effect(i, comp)
	# Slapback off the arena walls.
	var echo := AudioEffectDelay.new()
	echo.dry = 1.0
	echo.tap1_active = true
	echo.tap1_delay_ms = 150.0
	echo.tap1_level_db = -9.0
	echo.tap1_pan = -0.25
	echo.tap2_active = true
	echo.tap2_delay_ms = 310.0
	echo.tap2_level_db = -15.0
	echo.tap2_pan = 0.25
	echo.feedback_active = false
	AudioServer.add_bus_effect(i, echo)
	# The big hall.
	var hall := AudioEffectReverb.new()
	hall.room_size = 0.88
	hall.damping = 0.3
	hall.spread = 0.9
	hall.predelay_msec = 45.0
	hall.predelay_feedback = 0.25
	hall.hipass = 0.15
	hall.dry = 0.9
	hall.wet = 0.42
	AudioServer.add_bus_effect(i, hall)
	AudioServer.add_bus_effect(i, AudioEffectHardLimiter.new())


func _say(line: String, now: bool) -> void:
	if now:
		_queue.clear()
		if _player:
			_player.stop()
		_gap = 0.0
	if _queue.size() < 4:
		_queue.append(line)


func _process(delta: float) -> void:
	if _player == null:
		return
	# Music ducks under the voice and comes back up after.
	var target := 0.4 if _player.playing else 1.0
	var duck: float = Sfx.get_value("duck", 1.0)
	Sfx.set_value("duck", move_toward(duck, target, delta * (6.0 if target < duck else 1.5)))
	if _player.playing:
		return
	if _gap > 0.0:
		_gap -= delta
		return
	if _queue.is_empty():
		return
	var voice := voice_name()
	var line: String = _queue.pop_front()
	if voice == "":
		_queue.clear()
		return
	var stream := _stream(voice, line)
	if stream == null:
		return
	var tone: Array = TONE[voice]
	_player.pitch_scale = tone[0]
	var i := AudioServer.get_bus_index(BUS)
	var pfx := AudioServer.get_bus_effect(i, 0) as AudioEffectPitchShift
	if pfx:
		pfx.pitch_scale = tone[1]
	var eq := AudioServer.get_bus_effect(i, 1) as AudioEffectEQ6
	if eq:
		eq.set_band_gain_db(1, tone[2])
	var vol := (Settings.master / 100.0) * (Settings.effects / 100.0)
	_player.volume_db = linear_to_db(maxf(vol, 0.0001)) + 1.0
	_player.stream = stream
	_player.play()
	_gap = GAP


func _stream(voice: String, line: String) -> AudioStream:
	var key := voice + "/" + line
	if not _cache.has(key):
		var p := path_for(voice, line)
		_cache[key] = load(p) if ResourceLoader.exists(p) else null
	return _cache[key]

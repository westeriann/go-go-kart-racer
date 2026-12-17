class_name Intro
extends Node3D
## Pre-race intro, in the style of era TV-broadcast openers: a flyover of the track with its
## title card, a close-up of every rival on the grid with a name card and their catchphrase,
## your racer last, then the camera swings down into the chase view. Enter skips it.

signal finished

const FLY := 3.0
const RIVAL := 1.05
const YOU := 2.0
const LAND := 0.8

var race: Race
var hud: Hud
var cam: Camera3D
var shots: Array = []       # [kart, start time, duration, side]
var t := 0.0
var total := 0.0
var done := false
var _shot := -1
var _land_from := Transform3D()
var _land_fov := 60.0


func setup(r: Race) -> void:
	race = r
	hud = r.hud
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam = Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.1
	cam.far = 900.0
	add_child(cam)
	cam.current = true
	# Pole sitter first, down the grid; you get the last and longest shot.
	var at := FLY
	var side := 1.0
	for k in race.karts:
		if k == race.player:
			continue
		shots.append([k, at, RIVAL, side])
		at += RIVAL
		side = -side
	shots.append([race.player, at, YOU, 1.0])
	total = at + YOU + LAND
	if hud:
		hud.begin_intro()
		var td: Dictionary = GameData.TRACKS[race.track_index]
		var where := "Beach, daytime" if td["theme"] == "beach" else "Canyon, night"
		hud.intro_title(td["name"], "%d %s  ·  %s" % [race.laps, "lap" if race.laps == 1 else "laps", where])
	_update_camera(0.0)


func skip() -> void:
	if done:
		return
	_finish()


func _finish() -> void:
	done = true
	if hud:
		hud.end_intro()
	race.camera.current = true
	finished.emit()
	queue_free()


func _process(delta: float) -> void:
	if done:
		return
	t += delta
	# Which close-up are we on?
	var idx := -1
	for i in shots.size():
		if t >= shots[i][1]:
			idx = i
	if idx != _shot:
		_shot = idx
		if idx >= 0:
			_start_shot(idx)
	_update_camera(delta)
	if t >= total:
		_finish()


func _start_shot(i: int) -> void:
	var k: Kart = shots[i][0]
	var r: Dictionary = k.racer
	var mood := "happy"
	if float(r.get("aggro", 0.0)) > 0.7:
		mood = "angry"
	elif float(r.get("drifty", 0.0)) > 0.8:
		mood = "excited"
	k.rig.emote("cheer" if k == race.player else mood, shots[i][2])
	if Settings.chatter:
		Sfx.chatter(float(r.get("pitch", 1.0)), mood, 0.12)
	if hud:
		var you := k == race.player
		var grid := "You" if you else Hud.ordinal(race.karts.find(k) + 1) + " on the grid"
		hud.intro_card(r["full"], r["quote"], "%s  ·  %s" % [grid, r["blurb"]], k.color, int(r.get("number", 0)))


func _update_camera(delta: float) -> void:
	var tr := race.track
	if t < FLY or _shot < 0:
		# Flyover: sweep along the back half of the lap and arrive behind the grid.
		var p := clampf(t / FLY, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - p, 2.0)
		var o := tr.wrap_off(lerpf(tr.length * 0.62, tr.length - 46.0, e))
		var pos := tr.point_at(o) + Vector3.UP * lerpf(22.0, 9.0, e) + tr.right_at(o) * lerpf(18.0, 6.0, e)
		var look := tr.point_at(tr.wrap_off(o + 45.0)) + Vector3.UP * 1.0
		cam.fov = 58.0
		cam.look_at_from_position(pos, look, Vector3.UP)
		return
	var s: Array = shots[_shot]
	var k: Kart = s[0]
	var lt: float = (t - s[1]) / s[2]
	var fwd := k.forward()
	var rgt := k.right()
	var head := k.global_position + Vector3.UP * 1.3
	if k == race.player and t >= s[1] + s[2]:
		# Land: glide from the last close-up into the chase camera.
		var lp := clampf((t - s[1] - s[2]) / LAND, 0.0, 1.0)
		var e := 1.0 - pow(1.0 - lp, 3.0)
		var to := race.camera.global_transform
		cam.global_transform = _land_from.interpolate_with(to, e)
		cam.fov = lerpf(_land_fov, race.camera.fov, e)
		return
	var side: float = s[3]
	if k == race.player:
		# Orbit from the front round to the side as the shot plays out.
		var ang := lerpf(0.2, 0.8, ease_out(lt))
		var dir := (fwd * cos(ang) + rgt * sin(ang)).normalized()
		cam.fov = lerpf(44.0, 52.0, lt)
		cam.look_at_from_position(head + dir * lerpf(3.6, 4.6, lt) + Vector3.UP * 0.6, head, Vector3.UP)
		_land_from = cam.global_transform
		_land_fov = cam.fov
	else:
		# A slow push-in from the front three-quarter view.
		var dist := lerpf(4.6, 3.7, ease_out(lt))
		var pos := head + fwd * dist + rgt * side * 1.6 + Vector3.UP * 0.5
		cam.fov = 46.0
		cam.look_at_from_position(pos, head + Vector3.UP * 0.1, Vector3.UP)


static func ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)

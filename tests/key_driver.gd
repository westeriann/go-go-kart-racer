class_name KeyDriver
extends RefCounted
## A stand-in for a person on a keyboard, for tests: it only has left, nothing and right,
## decides ten times a second and reacts a tenth of a second late. It drifts round real
## corners. `hold_in` is the clumsy version that keeps the steer key down all through.

var skill := 1.0
var kart: Kart
var track: Track
var hold_in := false
var drifts := 0
## Drifts that hit a wall, during the slide or just after letting go.
var crashes := 0
var _queue: Array = []
var _t := 0.0
var _key := 0.0
var _drift_key := false
var _was := false
var _since := 9.0
var _counted := true


func _init(k: Kart, tr: Track, clumsy := false) -> void:
	kart = k
	track = tr
	hold_in = clumsy


func update(delta: float, _race: Race) -> void:
	_t += delta
	if _t >= 0.1:
		_t = 0.0
		_queue.append(_decide())
		if _queue.size() > 1:
			var d: Array = _queue.pop_front()
			_key = d[0]
			_drift_key = d[1]
	var rate := 13.0 if _key == 0.0 or signf(_key) != signf(kart.in_steer) else 7.5
	kart.in_steer = move_toward(kart.in_steer, _key, rate * delta)
	kart.in_throttle = 1.0
	kart.in_brake = 0.0
	kart.in_nitro = false
	kart.in_drift = _drift_key
	if kart.drifting:
		if not _was:
			drifts += 1
			_counted = false
		_since = 0.0
	else:
		_since += delta
	_was = kart.drifting
	if kart.wall_hit > 0.15 and _since < 0.6 and not _counted:
		_counted = true
		crashes += 1


func _decide() -> Array:
	var o := kart.track_offset
	var v := absf(kart.speed)
	var to := track.point_at(o + 6.0 + v * 0.5) - kart.global_position
	to.y = 0.0
	var ang := -kart.forward().signed_angle_to(to.normalized(), Vector3.UP)
	var bend := -track.tangent_at(o + 4.0).signed_angle_to(track.tangent_at(o + 4.0 + v * 0.9), Vector3.UP)
	var slide := absf(bend) > 0.45 and v > 15.0
	if _drift_key:
		slide = absf(bend) > 0.2 and (not kart.drifting or signf(bend) == float(kart.drift_dir))
	var key := 0.0
	if slide and not kart.drifting:
		key = signf(bend)
	elif kart.drifting and hold_in:
		key = float(kart.drift_dir) if absf(ang) < 0.5 or signf(ang) == float(kart.drift_dir) else 0.0
	elif absf(ang) > 0.07:
		key = signf(ang)
	return [key, slide]

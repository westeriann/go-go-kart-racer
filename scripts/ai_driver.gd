class_name AIDriver
extends RefCounted
## Follows the track spline with a wandering lane, drifts through tight corners,
## dodges traps and fires items with a little hesitation so it feels human.

var kart: Kart
var track: Track
var lane := 0.0
var phase := 0.0
var skill := 1.0
var _t := 0.0
var _item_wait := 0.0
var _stuck := 0.0
var _drift_time := 0.0
var _drift_cooldown := 0.0
var _rng := RandomNumberGenerator.new()
# Personality, from the racer's data.
var aggro := 0.4
var drifty := 0.5
var patience := 0.5


func _init(k: Kart, tr: Track, seed_val: int, skill_val := 1.0) -> void:
	kart = k
	track = tr
	skill = skill_val
	_rng.seed = seed_val
	lane = _rng.randf_range(-3.0, 3.0)
	phase = _rng.randf() * TAU
	aggro = float(k.racer.get("aggro", 0.4))
	drifty = float(k.racer.get("drifty", 0.5))
	patience = float(k.racer.get("patience", 0.5))


func update(delta: float, race: Race) -> void:
	_t += delta
	_drift_cooldown = maxf(0.0, _drift_cooldown - delta)
	var o := kart.track_offset
	var look := 7.0 + absf(kart.speed) * 0.42
	var lat := lane + sin(_t * 0.35 + phase) * 2.0
	# Dodge traps sitting on our line.
	for h in race.hazards:
		if h is Trap:
			var gap := track.wrap_delta(h.offset - o)
			if gap > 0.0 and gap < 30.0 and absf(h.lateral - lat) < 2.6:
				lat += 4.0 if lat >= h.lateral else -4.0
	# Bullies steer into rivals just ahead of them.
	if aggro > 0.6:
		for other in race.karts:
			if other == kart or other.finished:
				continue
			var gap2 := track.wrap_delta(other.track_offset - o)
			if gap2 > 2.0 and gap2 < 14.0:
				lat = lerpf(lat, other.lateral, (aggro - 0.5) * 1.4)
				break
	lat = clampf(lat, -Track.ROAD_HALF + 1.4, Track.ROAD_HALF - 1.4)
	var target := track.point_at(o + look) + track.right_at(o + look) * lat
	var to := target - kart.global_position
	to.y = 0.0
	var fwd := kart.forward()
	var ang := fwd.signed_angle_to(to.normalized(), Vector3.UP)
	kart.in_steer = clampf(-ang * 2.6, -1.0, 1.0)
	kart.in_throttle = 1.0
	kart.in_brake = 0.0
	if absf(ang) > 1.0 and kart.speed > 14.0:
		kart.in_brake = 0.6
		kart.in_throttle = 0.0
	# Drift through corners that bend more than ~30 degrees.
	var curv := track.tangent_at(o + 8.0).signed_angle_to(track.tangent_at(o + 34.0), Vector3.UP)
	if kart.drifting:
		_drift_time += delta
		var still_bending := absf(track.tangent_at(o + 4.0).signed_angle_to(track.tangent_at(o + 22.0), Vector3.UP)) > 0.22
		var wrong_way := (-signf(curv)) != float(kart.drift_dir) and absf(curv) > 0.2
		kart.in_drift = still_bending and _drift_time < 3.2 and not wrong_way
		if not kart.in_drift:
			_drift_cooldown = 0.6
	else:
		_drift_time = 0.0
		kart.in_drift = false
		if absf(curv) > lerpf(0.65, 0.32, drifty) and kart.speed > 16.0 and _drift_cooldown <= 0.0:
			kart.in_drift = true
			kart.in_steer = -signf(curv)
	# Nitro on straights when the meter is healthy.
	kart.in_nitro = kart.nitro > 45.0 and absf(curv) < 0.15 and not kart.drifting
	# Items.
	if kart.item != "" and kart.item_roll <= 0.0:
		_item_wait += delta
		var use := false
		var battle := race.mode == "battle"
		match kart.item:
			"rocket":
				use = _item_wait > 0.2 + patience * 1.2 and (kart.place > 1 or battle) and (not battle or race.rocket_target(kart) != null)
			"comet":
				use = _item_wait > 0.3 + patience * 0.6
			"trap", "decoy":
				use = _item_wait > 2.0 + patience * 5.0 or (_item_wait > 0.4 + patience and race.kart_behind_within(kart, 25.0))
			"shrink", "ink":
				use = _item_wait > 0.5 + patience * 1.5 and (kart.place > 1 or battle)
			"shield":
				use = _item_wait > 0.15 + patience * 0.8 and kart.shield_time <= 0.0
			_:
				use = _item_wait > 0.15 + patience * 0.8
		if use:
			race.use_item(kart)
			_item_wait = 0.0
	# Unstick.
	if absf(kart.speed) < 2.0 and not kart.frozen and kart.spin_time <= 0.0 and kart.stall_time <= 0.0:
		_stuck += delta
		if _stuck > 2.5:
			race.respawn(kart)
			_stuck = 0.0
	else:
		_stuck = 0.0

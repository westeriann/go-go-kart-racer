class_name AIDriver
extends RefCounted
## Follows the track spline with a wandering lane, drifts through tight corners,
## dodges traps and fires items with a little hesitation so it feels human.

var kart: Kart
var track: Track
## The most speed (m/s) a kart can carry into a shortcut entrance.
const FORK_SPEED := 41.0

var lane_pos := 0.0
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
var cutter := 0.4
## The shortcut lane being driven, if any, and the lap the last fork decision was for.
var lane: Dictionary = {}
var _lane_lap := -99
var _lane_go := false
## Tests can force the choice: 1 always takes shortcuts, 0 never, -1 decides by personality.
var force_shortcut := -1
var _lane_in := false


func _init(k: Kart, tr: Track, seed_val: int, skill_val := 1.0) -> void:
	kart = k
	track = tr
	skill = skill_val
	_rng.seed = seed_val
	lane_pos = _rng.randf_range(-3.0, 3.0)
	phase = _rng.randf() * TAU
	aggro = float(k.racer.get("aggro", 0.4))
	drifty = float(k.racer.get("drifty", 0.5))
	patience = float(k.racer.get("patience", 0.5))
	cutter = float(k.racer.get("cutter", 0.4))


func update(delta: float, race: Race) -> void:
	_t += delta
	_drift_cooldown = maxf(0.0, _drift_cooldown - delta)
	var o := kart.track_offset
	var look := 7.0 + absf(kart.speed) * 0.42
	var lat := lane_offset() + sin(_t * 0.35 + phase) * 2.0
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
	var cutting := _shortcut_target(o, look)
	if cutting != Vector3.INF:
		target = cutting
	var to := target - kart.global_position
	to.y = 0.0
	var fwd := kart.forward()
	var ang := fwd.signed_angle_to(to.normalized(), Vector3.UP)
	kart.in_steer = clampf(-ang * 2.6, -1.0, 1.0)
	kart.in_throttle = 1.0
	kart.in_brake = 0.0
	if absf(ang) > (0.6 if not self.lane.is_empty() else 1.0) and kart.speed > 14.0:
		kart.in_brake = 0.6
		kart.in_throttle = 0.0
	# Brake for a shortcut entrance: flat out, a fast kart cannot turn in tightly enough.
	if not self.lane.is_empty() and not kart.on_shortcut and not _lane_in and kart.speed > FORK_SPEED:
		kart.in_throttle = 0.0
		kart.in_brake = 0.6
	# Drift through corners that bend more than ~30 degrees.
	var curv := track.tangent_at(o + 8.0).signed_angle_to(track.tangent_at(o + 34.0), Vector3.UP)
	if not self.lane.is_empty():
		curv = 0.0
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
	# A drift follows the road; let go of it to turn into a shortcut.
	if not self.lane.is_empty() or _lane_go:
		kart.in_drift = false
	# Nitro on straights when the meter is healthy.
	# Not on the way into a shortcut: arriving too fast means missing the turn.
	var turning_off := _lane_go or (not self.lane.is_empty() and not kart.on_shortcut)
	kart.in_nitro = (kart.nitro > 45.0 and absf(curv) < 0.15 and not kart.drifting and not turning_off) or (not self.lane.is_empty() and kart.on_shortcut and kart.nitro > 5.0)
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


func lane_offset() -> float:
	return lane_pos


## Before each fork the driver decides whether to cut through this lap: likelier with
## nitro or a soda to burn, and for racers who like back roads. While cutting, it
## steers along the lane instead of the road. Returns Vector3.INF when not cutting.
func _shortcut_target(o: float, look: float) -> Vector3:
	if track.shortcuts.is_empty():
		return Vector3.INF
	if lane.is_empty():
		var s: Dictionary = track.shortcuts[0]
		var to_fork := track.wrap_delta(float(s["o0"]) - o)
		if to_fork > 0.0 and to_fork < 110.0 and _lane_lap != kart.raw_lap:
			_lane_lap = kart.raw_lap
			var chance := 0.15 + cutter * 0.45
			var boosted := kart.nitro > 30.0 or kart.item == "soda" or kart.boost_time > 0.0
			if boosted:
				chance += 0.35
			elif String(s["kind"]) == "ice":
				chance *= 0.4
			_lane_go = force_shortcut == 1 or (force_shortcut == -1 and _rng.randf() < chance * skill)
		if _lane_go and to_fork > -3.0 and to_fork < look + 4.0:
			lane = s
			_lane_in = false
			_lane_go = false
			if kart.item == "soda":
				_item_wait = 99.0
		elif _lane_go and to_fork > 0.0 and to_fork < 112.0:
			# Move over to the inside of the road early: a gentle turn-in, and past any ramp
			# that would fly it over the entrance.
			var at := o + minf(look, to_fork)
			return track.point_at(at) + track.right_at(at) * float(s["side"]) * (Track.ROAD_HALF - 2.5)
		else:
			return Vector3.INF
	var c: Curve3D = lane["curve"]
	var plen: float = lane["length"]
	var d := c.get_closest_offset(kart.global_position)
	# Progress is measured along the lane: the nearest road point can jump to another
	# part of the track while cutting across a hairpin.
	var q := c.get_closest_point(kart.global_position)
	var off_lane := Vector2(q.x - kart.global_position.x, q.z - kart.global_position.z).length() > Track.SC_HALF + 5.0
	if d > 3.0 and Vector2(q.x - kart.global_position.x, q.z - kart.global_position.z).length() < Track.SC_HALF + 1.0:
		_lane_in = true
	# Until the kart is through the gap it only gives up once it has clearly overshot.
	var past := track.wrap_delta(o - float(lane["o0"]))
	var missed := (not _lane_in and past > 25.0) or (d < 6.0 and past > 30.0)
	if d > plen - 3.0 or (off_lane and _lane_in) or missed or past < -45.0:
		lane = {}
		return Vector3.INF
	var ahead := d + look * 0.6
	if ahead <= plen:
		return c.sample_baked(ahead, true)
	return track.point_at(float(lane["o1"]) + ahead - plen) + track.right_at(float(lane["o1"])) * float(lane["side"]) * (Track.ROAD_HALF - 2.5)
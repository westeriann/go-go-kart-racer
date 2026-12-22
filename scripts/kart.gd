class_name Kart
extends CharacterBody3D
## Arcade kart: fake-but-fun physics. A driver (player or AI) writes the in_* inputs,
## the kart turns them into speed, hop-drifts, boosts, tricks and spin-outs.

signal popup(text: String, color: Color)
signal boosted
signal spoke(kart: Kart, text: String, kind: String)

const GRAVITY := 24.0
const DRIFT_TIERS := [0.6, 1.25, 2.0]
const DRIFT_BOOST := [0.6, 1.0, 1.55]
## Drift arcs, as turning radii in metres, so a drift takes the same line in every class.
## Hands off, a drift follows the road's own bend (DRIFT_ARC on open ground), between
## DRIFT_TIGHT and DRIFT_WIDE. The stick then tightens or widens it by DRIFT_IN / DRIFT_OUT.
const DRIFT_ARC := 48.0
const DRIFT_TIGHT := 15.0
const DRIFT_WIDE := 110.0
const DRIFT_IN := 34.0
const DRIFT_OUT := 30.0
## How far from the middle of the road a drift may be heading, on the inside and outside
## of the bend, before it is eased back. Steering in all the way hugs the inside kerb.
const GUARD_IN := 5.5
const GUARD_OUT := 8.5
## A kart's footprint: a capsule this long (half) and this wide (radius).
const HALF_LEN := 0.75
const RADIUS := 0.85
const DRIFT_NAMES := ["DRIFT BOOST!", "SUPER DRIFT!", "ULTRA DRIFT!"]
const TIER_COLORS := [Color(0.35, 0.7, 1.0), Color(1.0, 0.55, 0.1), Color(1.0, 0.3, 1.0)]
const BASE_SPEED := 27.0
const SPIN_TIME := 1.1
const GRACE := 1.5
const BASE_ACCEL := 15.0
const BASE_TURN := 2.0

# Identity and stats
var racer: Dictionary
var racer_name := ""
var color := Color.WHITE
var is_player := false
## Which gamepad rumbles for this kart.
var pad_slot := 0
var max_speed := BASE_SPEED
var accel := BASE_ACCEL
var turn_rate := BASE_TURN
var weight := 1.0
## Engine class multiplier (50cc = 1.0); see Settings.CLASSES.
var class_mult := 1.0

# Inputs written by a driver every physics frame
var in_throttle := 0.0
var in_brake := 0.0
var in_steer := 0.0
var in_drift := false
var in_nitro := false

# The road here, written by Race each frame: its direction, how it bends (radians per
# metre, right is positive) and whether that is worth following.
var road_known := false
var road_yaw := 0.0
var road_curv := 0.0
## Steering towards the mouth of a shortcut: nothing should hold the kart on the road.
var turning_off := false

# Motion state
## Knocked sideways or backwards by another kart; fades in a fraction of a second.
var knock := Vector3.ZERO
var _drift_rate := 0.0
## Seconds left of the easing that carries on after a drift is let go.
var _ease_out := 0.0
var _stuck_t := 0.0
var speed := 0.0
var yaw := 0.0
var frozen := true
var surface_mult := 1.0
var rubber := 1.0
var drifting := false
var drift_dir := 0
var drift_charge := 0.0
var drift_tier := -1
var boost_time := 0.0
var boost_mult := 1.0
var nitro := 0.0
var nitro_active := false
var spin_time := 0.0
var stall_time := 0.0
## Untouchable for a moment after a spin-out, so one hit can never chain into the next.
var grace_time := 0.0
var shield_time := 0.0
var rush_time := 0.0
## Shrink Zap: tiny and slow while > 0. Ink Splat: blots for players, wobbly steering for AI.
var shrink_time := 0.0
var ink_time := 0.0
## On an ice patch: velocity lags behind where the kart points.
var on_ice := false
## In a shortcut lane (set by Race each frame).
var on_shortcut := false
## Per-race stats that challenges read.
var times_hit := 0
var items_used := 0
var tricks := 0
var bumps := 0
var rings_hit := 0
var shortcut_laps := 0
var shortcut_this_lap := false
var drift_time := 0.0
var best_drift := 0.0
var _ice_h := Vector3.ZERO
## Sideways push from conveyor belts, in m/s along right().
var push := 0.0
## Battle points.
var score := 0
var airtime := 0.0
var trick_time := -1.0
var trick_done := false
var slip_time := 0.0
var pad_cooldown := 0.0
var _drift_prev := false
var _drift_hold := 0.0
var _was_grounded := true
var _hop := 0.0
var _hop_v := 0.0
## Squash and stretch: below 1 is squashed. A damped spring pulls it back to 1.
var _squash := 1.0
var _squash_v := 0.0
var _size := 1.0
## Set by Race when this rival is so close to the camera that it would fill the view.
var hidden_from_camera := false
var _vis_yaw := 0.0
var _vis_spin := 0.0
var _wheel_rot := 0.0
var _up := Vector3.UP
var wall_hit := 0.0

# Race bookkeeping (owned by Race)
var track_offset := 0.0
var lateral := 0.0
var raw_lap := 0
var sector_mask := 0
var total_progress := 0.0
var place := 1
var finished := false
var finish_time := 0.0
var last_good_offset := 0.0
var item := ""
var item_roll := 0.0
var lap_start := 0.0
var lap_times: Array[float] = []
var respawns := 0

# Visual parts
var visual: Node3D
var rig: DriverRig
var bubble: Label3D
var _speak_cd := 0.0
var _bubble_t := 0.0
var wheels: Array[Node3D] = []
var front_wheels: Array[Node3D] = []
var sparks: Array[CPUParticles3D] = []
var flames: Array[CPUParticles3D] = []
var smoke: Array[CPUParticles3D] = []
var body: KartBody
## Colour of what the wheels kick up off the road; alpha 0 on clean tarmac (set by Race).
var dust := Color(0, 0, 0, 0)
var shield_mesh: MeshInstance3D
var blob: MeshInstance3D
var _ray_params: PhysicsRayQueryParameters3D


func setup(data: Dictionary, player := false) -> void:
	racer = data
	racer_name = data["full"]
	color = data.get("paint", data["color"])
	is_player = player
	max_speed = BASE_SPEED * float(data["speed"])
	accel = BASE_ACCEL * float(data["accel"])
	turn_rate = BASE_TURN * float(data["handling"])
	weight = float(data["weight"])
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(50.0)
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.55
	cs.shape = sphere
	cs.position = Vector3(0, 0.55, 0)
	add_child(cs)
	build_visual()


## Apply an engine class: faster top speed, punchier acceleration and a little more
## steering so corners stay makeable as the speed goes up.
func set_speed_class(mult: float) -> void:
	max_speed = max_speed / class_mult * mult
	accel = accel / pow(class_mult, 1.15) * pow(mult, 1.15)
	turn_rate = turn_rate / pow(class_mult, 0.5) * pow(mult, 0.5)
	class_mult = mult


func forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func right() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


func teleport(pos: Vector3, new_yaw: float) -> void:
	position = pos
	yaw = new_yaw
	rotation = Vector3(0, yaw, 0)
	speed = 0.0
	velocity = Vector3.ZERO
	knock = Vector3.ZERO
	_stuck_t = 0.0
	drifting = false
	drift_charge = 0.0
	trick_time = -1.0
	reset_physics_interpolation()


func airborne() -> bool:
	return not is_on_floor() and airtime > 0.12


func add_nitro(v: float) -> void:
	nitro = clampf(nitro + v, 0.0, 100.0)


func say(text: String, c := Color(1, 0.9, 0.2)) -> void:
	popup.emit(text, c)


func apply_boost(duration: float, mult: float) -> void:
	if boost_time <= 0.0:
		boost_mult = 1.0
	boost_time = maxf(boost_time, duration)
	boost_mult = maxf(boost_mult, mult)
	speed = maxf(speed, max_speed * minf(mult, 1.18))
	if mult > 1.33 and duration >= 0.5:
		_squash_v = minf(_squash_v, -2.4)
	boosted.emit()


## Returns true when the hit landed.
func spin_out() -> bool:
	if rush_time > 0.0 or grace_time > 0.0 or spin_time > 0.0:
		return false
	if shield_time > 0.0:
		shield_time = 0.0
		say("BLOCKED!", Color(0.4, 0.9, 1.0))
		react("happy", 0.6)
		return false
	spin_time = SPIN_TIME
	grace_time = SPIN_TIME + GRACE
	times_hit += 1
	react("hurt")
	drifting = false
	drift_charge = 0.0
	boost_time = 0.0
	nitro_active = false
	return true


func _physics_process(delta: float) -> void:
	if frozen:
		velocity = Vector3(0.0, velocity.y - GRAVITY * delta, 0.0)
		move_and_slide()
		if is_on_floor():
			velocity.y = 0.0
		_update_visual(delta)
		return
	_tick_timers(delta)
	var grounded := is_on_floor()
	var fwd := forward()
	var rgt := right()

	# --- Hop, drift and trick input ---
	var drift_pressed := in_drift and not _drift_prev
	_drift_prev = in_drift
	_drift_hold = _drift_hold + delta if in_drift else 0.0
	if spin_time > 0.0:
		drifting = false
		drift_charge = 0.0
	if grounded:
		if drift_pressed and spin_time <= 0.0:
			_hop_v = 3.4
			_squash_v = 2.6
		# Hold drift and steer to start sliding, any time after the hop.
		if in_drift and not drifting and absf(in_steer) > 0.35 and speed > 10.0 and spin_time <= 0.0 and _hop <= 0.05:
			drifting = true
			drift_dir = 1 if in_steer > 0.0 else -1
			drift_charge = 0.0
			drift_tier = -1
			drift_time = 0.0
			# Carry on from the turn already being made, so the slide eases in.
			_drift_rate = turn_rate * 0.5
	elif drift_pressed and airtime > 0.05 and trick_time < 0.0 and not trick_done and spin_time <= 0.0:
		trick_time = 0.0
		if is_player:
			Sfx.play("trick")
	if turning_off:
		_ease_out = 0.0
	if drifting:
		if not in_drift:
			_release_drift()
		elif speed < 7.0:
			drifting = false
			drift_charge = 0.0
		else:
			# Sparks charge with time, faster the harder you work the stick either way.
			if grounded:
				drift_charge += delta * (0.8 + 0.55 * absf(in_steer))
			drift_time += delta
			best_drift = maxf(best_drift, drift_time)
			add_nitro(5.0 * delta)
			var tier := _tier_for(drift_charge)
			if tier != drift_tier:
				drift_tier = tier
				if is_player and tier >= 0:
					Sfx.play("tier", tier)
	if trick_time >= 0.0:
		trick_time += delta
		if trick_time >= 0.42:
			trick_time = -1.0
			trick_done = true

	# --- Nitro (Burnout-style: you earn it by driving dangerously) ---
	var was_nitro := nitro_active
	nitro_active = in_nitro and nitro > 0.0 and spin_time <= 0.0 and stall_time <= 0.0
	if nitro_active and not was_nitro and is_player:
		Sfx.play("nitro")
	if nitro_active:
		nitro = maxf(0.0, nitro - 32.0 * delta)
		apply_boost(0.12, 1.32)

	# --- Steering ---
	var rate := 0.0
	if spin_time <= 0.0 and stall_time <= 0.0:
		if drifting:
			_drift_rate = lerpf(_drift_rate, _drift_turn(), 1.0 - exp(-9.0 * delta))
			rate = drift_dir * _drift_rate
		else:
			var steer_scale := clampf(absf(speed) / 6.0, 0.0, 1.0)
			var high := clampf(absf(speed) / (max_speed * 1.4), 0.0, 1.0)
			rate = in_steer * turn_rate * steer_scale * (1.0 - 0.3 * high)
			if speed < -0.5:
				rate = -rate
			elif _ease_out > 0.0 and road_known:
				# Straightening up: no diving off the inside with the wheel still turned.
				var ease := maxf(0.0, _edge_ease(-angle_difference(road_yaw, yaw) * drift_dir, speed))
				rate -= drift_dir * ease * minf(1.0, _ease_out * 4.0)
	if not grounded:
		rate *= 0.4
	yaw -= rate * delta
	# Wedged against something with the throttle down: swing the nose back to the road.
	if in_throttle > 0.5 and spin_time <= 0.0 and stall_time <= 0.0 and grounded and Vector2(get_real_velocity().x, get_real_velocity().z).length() < 3.0:
		_stuck_t += delta
	else:
		_stuck_t = maxf(0.0, _stuck_t - delta * 3.0)
	if _stuck_t > 0.3 and road_known:
		yaw = rotate_toward(yaw, road_yaw, 3.2 * delta)

	# --- Speed ---
	var top := max_speed * surface_mult * rubber * (0.72 if shrink_time > 0.0 else 1.0)
	if boost_time > 0.0:
		top = maxf(top, max_speed * boost_mult * (1.0 if surface_mult >= 1.0 else 0.85))
	if spin_time > 0.0 or stall_time > 0.0:
		speed = move_toward(speed, 0.0, 30.0 * delta)
	elif grounded:
		if in_brake > 0.1 and in_throttle < 0.5:
			if speed > 0.5:
				speed = move_toward(speed, 0.0, 34.0 * in_brake * delta)
			else:
				speed = move_toward(speed, -9.0, 12.0 * delta)
		elif in_throttle > 0.05:
			if speed < top:
				var curve := 1.3 - 0.65 * clampf(speed / max_speed, 0.0, 1.0)
				speed = minf(speed + accel * curve * in_throttle * delta, top)
		else:
			speed = move_toward(speed, 0.0, 7.0 * delta)
		if speed > top:
			speed = move_toward(speed, top, 16.0 * delta)
	else:
		speed = move_toward(speed, 0.0, 1.0 * delta)

	# --- Move ---
	# A little outward slide sells the drift without dragging the kart off its line.
	var slide := rgt * (-drift_dir * 1.1 * clampf(speed / max_speed, 0.0, 1.0)) if drifting else Vector3.ZERO
	slide += rgt * push
	var h := fwd * speed + slide
	if on_ice and grounded:
		_ice_h = _ice_h.lerp(h, minf(1.0, 1.6 * delta))
		h = _ice_h
	else:
		_ice_h = h
	h += knock
	knock *= exp(-5.0 * delta)
	if grounded:
		var n := get_floor_normal()
		var hv := h - n * h.dot(n)
		if hv.length() > 0.01:
			hv = hv.normalized() * h.length()
		velocity = hv
	else:
		velocity = Vector3(h.x, velocity.y - GRAVITY * delta, h.z)
	rotation = Vector3(0.0, yaw, 0.0)
	move_and_slide()
	# Shortcut lanes have low rails: do not let the lip at the entrance throw a
	# boosting kart over them. (The usual floor snap is skipped going uphill.)
	if on_shortcut and grounded and not is_on_floor():
		floor_snap_length = 1.5
		apply_floor_snap()
		floor_snap_length = 0.6

	# Walls: lose speed by how square the hit was, then glance off.
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		if absf(n.y) < 0.55:
			# A wall soaks up the knock instead of holding the kart against it.
			knock -= n * minf(0.0, knock.dot(n))
			var impact := -fwd.dot(n)
			if impact > 0.15:
				speed *= 1.0 - 0.6 * impact
				wall_hit = maxf(wall_hit, impact)
				if impact > 0.6 and rig:
					rig.emote("angry", 0.7)
				var along := (fwd - n * fwd.dot(n))
				along.y = 0.0
				if along.length() > 0.05 and _stuck_t < 0.3:
					var target_yaw := atan2(-along.x, -along.z)
					yaw = lerp_angle(yaw, target_yaw, 0.35 * impact)
				if drifting and impact > 0.5:
					drifting = false
					drift_charge = 0.0

	# Air time, tricks and landings.
	var now_grounded := is_on_floor()
	if not now_grounded:
		airtime += delta
	elif not _was_grounded:
		_on_land()
	_was_grounded = now_grounded
	_update_visual(delta)


## Turn rate of the current drift, positive into the drift.
func _drift_turn() -> float:
	var v := maxf(absf(speed), 8.0)
	var handling := clampf(turn_rate / (BASE_TURN * sqrt(class_mult)), 0.85, 1.2)
	var arc := v / DRIFT_ARC
	# How far the nose points into the bend compared with the road.
	var lean := 0.0
	if road_known:
		arc = clampf(road_curv * drift_dir * v, v / DRIFT_WIDE, v / DRIFT_TIGHT)
		lean = -angle_difference(road_yaw, yaw) * drift_dir
	var into_amt := clampf(in_steer * drift_dir, -1.0, 1.0)
	var want := arc
	if into_amt >= 0.0:
		# Less and less extra bite as the nose swings across the road.
		want += into_amt * v / DRIFT_IN * handling * clampf(1.1 - lean * 2.4, 0.0, 1.0)
	else:
		want = maxf(arc + into_amt * v / DRIFT_OUT * handling, -v / 60.0)
	if road_known:
		want -= _edge_ease(lean, v)
	return want


## Where the kart will be across the road in half a second, seen from the bend it is
## drifting round. Heading for a wall, this much turn brings it back.
func _edge_ease(lean: float, v: float) -> float:
	var there := lateral * drift_dir + sin(lean) * v * 0.5
	var over := maxf(0.0, there - GUARD_IN) + minf(0.0, there + GUARD_OUT)
	return clampf(over * 0.35, -1.0, 1.0) * v / 18.0


## Shove the kart across the ground, stopping at walls. Returns how far it really went.
func shove(by: Vector3) -> Vector3:
	var from := global_position
	var c := move_and_collide(by, false, 0.001, true)
	if c:
		# Slide what is left along the ground or the wall.
		move_and_collide(c.get_remainder().slide(c.get_normal()), false, 0.001, true)
	return global_position - from


## Another kart hit this one: along its nose that changes its speed, across it slides.
func take_knock(dv: Vector3) -> void:
	var fwd := forward()
	var along := dv.dot(fwd)
	speed = clampf(speed + along, -5.0, maxf(speed, max_speed * 1.15))
	knock = (knock + dv - fwd * along).limit_length(8.0)


func _tick_timers(delta: float) -> void:
	boost_time = maxf(0.0, boost_time - delta)
	if boost_time <= 0.0:
		boost_mult = 1.0
	spin_time = maxf(0.0, spin_time - delta)
	stall_time = maxf(0.0, stall_time - delta)
	_ease_out = maxf(0.0, _ease_out - delta)
	grace_time = maxf(0.0, grace_time - delta)
	shield_time = maxf(0.0, shield_time - delta)
	rush_time = maxf(0.0, rush_time - delta)
	shrink_time = maxf(0.0, shrink_time - delta)
	ink_time = maxf(0.0, ink_time - delta)
	pad_cooldown = maxf(0.0, pad_cooldown - delta)
	wall_hit = maxf(0.0, wall_hit - delta * 3.0)
	_speak_cd = maxf(0.0, _speak_cd - delta)
	if _bubble_t > 0.0:
		_bubble_t -= delta
		if _bubble_t <= 0.0 and bubble:
			bubble.visible = false


func _tier_for(charge: float) -> int:
	var t := -1
	for i in DRIFT_TIERS.size():
		if charge >= DRIFT_TIERS[i]:
			t = i
	return t


func _release_drift() -> void:
	var tier := _tier_for(drift_charge)
	_ease_out = 0.55
	drifting = false
	drift_charge = 0.0
	drift_tier = -1
	if tier >= 0:
		apply_boost(DRIFT_BOOST[tier], 1.3 + 0.06 * tier)
		add_nitro(4.0 * (tier + 1))
		say(DRIFT_NAMES[tier], TIER_COLORS[tier])
		if tier >= 1:
			react("boost", 0.35)
		if is_player:
			Sfx.play("boost")
			GameInput.rumble(self, 0.3, 0.1 + 0.15 * tier, 0.18)


func _on_land() -> void:
	if airtime > 0.25:
		_squash_v = -clampf(airtime * 7.0, 2.0, 5.5)
		if is_inside_tree() and is_visible_in_tree():
			Fx.burst(get_parent(), global_position + Vector3.UP * 0.2, "puff", Color(0.9, 0.88, 0.84, 0.6), 10, 4.5, 0.7, 0.5)
		if is_player:
			Sfx.play("land")
			GameInput.rumble(self, 0.3, 0.5, 0.16)
	if trick_time >= 0.0:
		trick_time = -1.0
		trick_done = false
		speed *= 0.45
		spin_time = 0.5
		say("WIPEOUT!", Color(1, 0.3, 0.3))
		react("hurt")
		if is_player:
			Sfx.play("wipeout")
	elif trick_done:
		trick_done = false
		apply_boost(0.8, 1.38)
		add_nitro(20.0)
		tricks += 1
		say("TRICK! +NITRO", Color(0.3, 1.0, 0.6))
		react("happy", 0.5)
		if is_player:
			Sfx.play("boost")
	elif airtime > 0.45:
		apply_boost(0.5, 1.25)
		say("BIG AIR!", Color(0.5, 0.85, 1.0))
		if rig:
			rig.emote("excited", 0.8)
	airtime = 0.0
	_hop = 0.0


# ---------------------------------------------------------------- visuals

const REACT_EMOTION := {"taunt": "happy", "hurt": "dizzy", "happy": "happy", "angry": "angry",
	"boost": "excited", "win": "cheer", "lose": "sad"}


## Emote, and sometimes say a line (rate-limited). Race decides who hears it.
func react(kind: String, chance := 1.0) -> void:
	var e: String = REACT_EMOTION.get(kind, "happy")
	if rig:
		var dur := 1.4
		if kind == "win" or kind == "lose":
			dur = 999.0
		elif e == "dizzy":
			dur = 1.1
		rig.emote(e, dur)
	if _speak_cd > 0.0 or randf() > chance:
		return
	var lines: Dictionary = racer.get("lines", {})
	var opts: Array = lines.get(kind, [])
	if opts.is_empty():
		return
	_speak_cd = 3.0
	spoke.emit(self, opts[randi() % opts.size()], kind)


func show_bubble(text: String) -> void:
	if bubble == null:
		return
	bubble.text = text
	bubble.visible = true
	_bubble_t = 1.8
	bubble.scale = Vector3.ONE * 0.3
	create_tween().tween_property(bubble, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Point the driver's head at another kart for a moment.
func look_at_kart(other: Node3D, dur := 0.8) -> void:
	if rig:
		rig.look_local(global_transform.basis.inverse() * (other.global_position - global_position), dur)


func build_visual() -> void:
	visual = Node3D.new()
	add_child(visual)
	body = KartBody.create(racer, color, racer.get("trim", racer.get("accent", Color.WHITE)), visual)
	for at in body.exhausts:
		flames.append(Fx.flame(visual, at))
	# Racing number: one plate on the nose, read from the front, and one for the chase cam.
	var num := int(racer.get("number", 0))
	if num > 0:
		_plate(body.front_plate, num, true)
		_plate(body.rear_plate, num, false)
	rig = DriverRig.new(racer)
	rig.position = Vector3(0, 0.55, 0.3)
	visual.add_child(rig)
	for w: Array in body.wheels:
		var pivot := Node3D.new()
		pivot.position = Vector3(w[0], w[2], w[1])
		visual.add_child(pivot)
		var tire := MeshInstance3D.new()
		tire.mesh = body.wheel_mesh(w[2], w[3])
		pivot.add_child(tire)
		wheels.append(tire)
		if w[1] < 0.0:
			front_wheels.append(pivot)
		else:
			var at := Vector3(w[0], 0.1, w[1] + 0.3)
			sparks.append(Fx.sparks(visual, at))
			smoke.append(Fx.smoke(visual, at))
	# Shield bubble
	shield_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.8
	sm.height = 3.2
	sm.radial_segments = 10
	sm.rings = 5
	shield_mesh.mesh = sm
	shield_mesh.material_override = Retro.transparent(Retro.glow(Color(0.4, 0.85, 1.0, 0.3), 1.2))
	shield_mesh.position = Vector3(0, 0.9, 0)
	shield_mesh.visible = false
	visual.add_child(shield_mesh)
	# Speech bubble for rivals' one-liners.
	bubble = Label3D.new()
	bubble.font = Retro.font()
	bubble.font_size = 64
	bubble.pixel_size = 0.009
	bubble.outline_size = 16
	bubble.modulate = Color(1, 1, 1)
	bubble.outline_modulate = color.darkened(0.55)
	bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bubble.position = Vector3(0, 3.1, 0)
	bubble.visible = false
	add_child(bubble)
	# Blob shadow (no real-time shadows in 2002).
	blob = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(2.7, 3.9)
	blob.mesh = q
	var bm := Retro.transparent(Retro.unshaded(Color.WHITE, Retro.blob()))
	bm.render_priority = -1
	blob.material_override = bm
	blob.top_level = true
	blob.visible = false
	add_child(blob)


## A white plate with the racing number. spec is [position, tilt, height] from KartBody.
func _plate(spec: Array, num: int, front: bool) -> void:
	var holder := Node3D.new()
	holder.position = spec[0]
	# Labels face +Z; the front one turns round and leans back.
	holder.basis = Basis(Vector3.UP, PI if front else 0.0) * Basis(Vector3.RIGHT, -float(spec[1]))
	visual.add_child(holder)
	var h: float = spec[2]
	var mi := MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(h * 1.6, h, 0.03)
	mi.mesh = q
	mi.material_override = Retro.mat(Color(0.97, 0.97, 0.94))
	holder.add_child(mi)
	var l := Label3D.new()
	l.text = str(num)
	l.font = Retro.font()
	l.font_size = 64
	l.pixel_size = h * 0.0128
	l.modulate = Color(0.08, 0.08, 0.12)
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	l.position = Vector3(0, 0, 0.022)
	holder.add_child(l)


func _update_visual(delta: float) -> void:
	if visual == null:
		return
	# Hop
	_hop_v -= 28.0 * delta
	_hop = maxf(0.0, _hop + _hop_v * delta)
	if _hop <= 0.0:
		_hop_v = maxf(_hop_v, 0.0)
	# Tilt toward the ground normal.
	var target_up := get_floor_normal() if is_on_floor() else Vector3.UP
	_up = _up.lerp(target_up, 1.0 - exp(-10.0 * delta)).normalized()
	var local_up := (global_transform.basis.inverse() * _up).normalized()
	# Drift angle, spin-out and trick spins.
	var target_vis := -drift_dir * 0.45 if drifting else 0.0
	_vis_yaw = lerp_angle(_vis_yaw, target_vis, 1.0 - exp(-9.0 * delta))
	if spin_time > 0.0:
		_vis_spin += delta * 14.0
	elif trick_time >= 0.0:
		_vis_spin = trick_time / 0.42 * TAU
	else:
		_vis_spin = lerp_angle(_vis_spin, 0.0, 1.0 - exp(-12.0 * delta))
	var tilt := Quaternion(Vector3.UP, local_up)
	var b := Basis(tilt) * Basis(Vector3.UP, _vis_yaw + _vis_spin)
	# Body roll in turns: a cheap but effective trick.
	b = b * Basis(Vector3.FORWARD, -in_steer * 0.06 * clampf(speed / max_speed, 0.0, 1.0))
	_size = lerpf(_size, 0.55 if shrink_time > 0.0 else 1.0, 1.0 - exp(-10.0 * delta))
	_squash_v += ((1.0 - _squash) * 260.0 - _squash_v * 13.0) * delta
	_squash = clampf(_squash + _squash_v * delta, 0.62, 1.3)
	var wide := 1.0 / sqrt(_squash)
	visual.transform = Transform3D(b * Basis.from_scale(Vector3(wide, _squash, wide) * _size), Vector3(0, _hop, 0))
	# Blink while nothing can hit us, and get out of the way when a camera is inside us.
	visual.visible = not hidden_from_camera and not (grace_time > 0.0 and spin_time <= 0.0 and fmod(grace_time, 0.16) < 0.07)
	# Wheels
	_wheel_rot -= speed * delta / 0.4
	for w in wheels:
		w.rotation = Vector3(_wheel_rot, 0, 0)
	for fw in front_wheels:
		fw.rotation = Vector3(0, -in_steer * 0.45, 0)
	# Sparks show drift tier, flames show boost.
	var tier := _tier_for(drift_charge) if drifting else -1
	var down := is_on_floor()
	for s in sparks:
		s.emitting = tier >= 0 and down
		if tier >= 0:
			s.color = TIER_COLORS[tier].lightened(0.25)
	# Tyre smoke in a slide, dust or snow off the road, a puff from a spin.
	var rolling := down and absf(speed) > 8.0
	for s in smoke:
		s.emitting = rolling and (drifting or dust.a > 0.0 or spin_time > 0.0)
		s.color = dust if dust.a > 0.0 else Color(0.92, 0.92, 0.95, 0.55)
	var boosting := boost_time > 0.0
	for f in flames:
		f.emitting = boosting
		f.color = Color(0.55, 0.75, 1.0) if nitro_active else Color.WHITE
	shield_mesh.visible = shield_time > 0.0 or rush_time > 0.0
	if rig:
		rig.steer = in_steer if spin_time <= 0.0 else 0.0
		rig.speed_frac = clampf(absf(speed) / max_speed, 0.0, 1.4)
		rig.boosting = boost_time > 0.0
		rig.drifting = drifting
		rig.airborne = not is_on_floor() and airtime > 0.15
		if spin_time > 0.0:
			rig.emote("dizzy", spin_time)
		rig.animate(delta)
	# Blob shadow follows the ground under the kart.
	if is_inside_tree():
		if _ray_params == null:
			_ray_params = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1)
		_ray_params.from = global_position + Vector3.UP * 0.5
		_ray_params.to = global_position + Vector3.DOWN * 20.0
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray_params)
		if hit:
			var n: Vector3 = hit["normal"]
			blob.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, yaw), hit["position"] + n * 0.04)
			blob.visible = true
		else:
			blob.visible = false

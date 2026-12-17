class_name Race
extends Node3D
## One race: builds the world, runs countdown, laps, places, items, bumps and results.

signal exit_requested(action: String)

const KART_COUNT := 8
const PLAYER_GRID_SLOT := 5

var laps := 3
var track: Track
var karts: Array[Kart] = []
var player: Kart
var drivers := {}
var camera: ChaseCamera
var hud: Hud
var item_boxes: Array[ItemBox] = []
var hazards: Array = []
var state := "intro"
var timer := 0.0
var race_time := 0.0
var finish_order: Array[Kart] = []
var track_index := 0
var racer_index := 0
var autopilot := false
var results_shown := false
var podium: Podium
var intro: Intro
## Racing numbers for the AI karts, by racer index.
const AI_NUMBERS := [3, 12, 21, 5, 44, 9, 17, 88]
var rng := RandomNumberGenerator.new()
var _last_count := 4
var _accel_hold := -1.0
var _after_finish := 0.0
var _near_cd := {}


func setup(t_index: int, r_index: int, opts := {}) -> void:
	track_index = t_index
	racer_index = r_index
	laps = int(opts.get("laps", 3))
	autopilot = bool(opts.get("autopilot", false))
	rng.seed = int(opts.get("seed", Time.get_ticks_usec()))
	process_mode = Node.PROCESS_MODE_ALWAYS
	var td: Dictionary = GameData.TRACKS[t_index]
	_build_env(td)
	track = Track.new()
	_add(track)
	track.build(td)
	_spawn_karts(r_index)
	for o in track.item_offsets:
		for lat in [-5.0, -2.5, 0.0, 2.5, 5.0]:
			var box := ItemBox.new()
			box.position = track.point_at(o) + track.right_at(o) * lat + Vector3.UP * 1.1
			_add(box)
			item_boxes.append(box)
	camera = ChaseCamera.new()
	camera.target = player
	_add(camera)
	camera.current = true
	camera.snap_to_target()
	if not bool(opts.get("no_hud", false)):
		hud = Hud.new()
		hud.race = self
		add_child(hud)
		player.popup.connect(hud.popup)
		hud.action.connect(_on_hud_action)
	Sfx.set_value("music_style", int(td["music"]))
	Sfx.set_value("engine_on", true)
	if bool(opts.get("skip_countdown", false)):
		_start_race()
	elif hud and not bool(opts.get("skip_intro", false)):
		intro = Intro.new()
		add_child(intro)
		intro.setup(self)
		intro.finished.connect(func() -> void:
			intro = null
			state = "countdown"
			timer = 3.0)


func _add(n: Node) -> void:
	n.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(n)


func _build_env(td: Dictionary) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = td["sky_top"]
	sm.sky_horizon_color = td["sky_horizon"]
	sm.ground_horizon_color = td["sky_horizon"]
	sm.ground_bottom_color = td["ground_bottom"]
	sm.sky_curve = 0.12
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = td["ambient"]
	env.ambient_light_energy = td["ambient_energy"]
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = td["fog"]
	env.fog_density = 0.0042
	env.fog_sky_affect = 0.15
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = td["sun_rot"]
	sun.light_color = td["sun_color"]
	sun.light_energy = td["sun_energy"]
	sun.shadow_enabled = false
	add_child(sun)


func _spawn_karts(r_index: int) -> void:
	var order: Array[int] = []
	for i in GameData.RACERS.size():
		if i != r_index:
			order.append(i)
	order.insert(PLAYER_GRID_SLOT, r_index)
	for slot in KART_COUNT:
		var k := Kart.new()
		var ri: int = order[slot]
		var is_p := ri == r_index
		var data: Dictionary
		if is_p:
			data = Settings.player_racer(ri)
		else:
			data = GameData.RACERS[ri].duplicate()
			data["number"] = AI_NUMBERS[ri % AI_NUMBERS.size()]
		k.setup(data, is_p)
		k.spoke.connect(_on_spoke)
		var row := slot / 2
		var o := track.length - 6.0 - row * 7.0 - (3.0 if slot % 2 == 1 else 0.0)
		var lat := -3.2 if slot % 2 == 0 else 3.2
		var pos := track.point_at(o) + track.right_at(o) * lat + Vector3.UP * 0.3
		_add(k)
		k.teleport(pos, track.yaw_at(o))
		k.track_offset = o
		k.last_good_offset = o
		karts.append(k)
		if is_p:
			player = k
			drivers[k] = AIDriver.new(k, track, 999, 1.0) if autopilot else null
		else:
			var pace := Settings.ai_pace()
			drivers[k] = AIDriver.new(k, track, rng.randi(), rng.randf_range(pace[0], pace[1]))


# ---------------------------------------------------------------- loop

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	match state:
		"intro":
			# With a HUD the intro cutscene runs and ends the intro itself.
			if intro == null:
				timer += delta
				if timer > 1.0:
					state = "countdown"
					timer = 3.0
		"countdown":
			timer -= delta
			var c := int(ceil(timer))
			if c != _last_count and c > 0:
				_last_count = c
				Sfx.play("count")
				if hud:
					hud.show_center(str(c), Color(1, 0.9, 0.2))
			if Input.is_action_pressed("accelerate"):
				if _accel_hold < 0.0:
					_accel_hold = timer
			else:
				_accel_hold = -1.0
			if timer <= 0.0:
				_start_race()
		"racing":
			race_time += delta
			_race_step(delta)
		"results":
			race_time += delta
			if podium == null:
				_race_step(delta)
	if player:
		Sfx.set_value("engine_rpm", clampf(absf(player.speed) / player.max_speed, 0.0, 1.5) + (0.15 if player.boost_time > 0.0 else 0.0))


func _start_race() -> void:
	state = "racing"
	race_time = 0.0
	Sfx.play("go")
	if hud:
		hud.show_center("GO!", Color(0.3, 1.0, 0.4))
	for k in karts:
		k.frozen = false
		k.rig.emote("excited", 1.2)
	# Turbo start: start holding accelerate in the right window before GO.
	if not autopilot and _accel_hold >= 0.0:
		if _accel_hold <= 1.3 and _accel_hold >= 0.45:
			player.apply_boost(1.0, 1.4)
			player.say("TURBO START!", Color(1, 0.6, 0.1))
			Sfx.play("boost")
		elif _accel_hold > 2.2:
			player.stall_time = 0.8
			player.say("TOO EARLY!", Color(1, 0.3, 0.3))
	for k in karts:
		if k != player and rng.randf() < 0.45:
			k.apply_boost(0.8, 1.35)


func _race_step(delta: float) -> void:
	for k in karts:
		var d = drivers.get(k)
		if d != null:
			d.update(delta, self)
		else:
			_player_input(k)
		_update_progress(k)
		_update_surface(k)
		_check_pickups(k)
		if k.item_roll > 0.0:
			k.item_roll -= delta
			if k == player and hud:
				hud.roulette_tick(delta)
	_update_places()
	_update_rubber()
	for k in karts:
		if k != player and k.rig.look_time <= 0.0:
			var rel := k.global_transform.basis.inverse() * (player.global_position - k.global_position)
			if rel.length() < 8.0 and rel.z > -2.0:
				k.look_at_kart(player, 0.3)
	_kart_interactions(delta)
	_update_hazards(delta)
	if state == "racing":
		var all_done := true
		for k in karts:
			if not k.finished:
				all_done = false
		if player.finished:
			_after_finish += delta
		if all_done or _after_finish > 9.0:
			_show_results()


func _player_input(k: Kart) -> void:
	if k.frozen:
		return
	k.in_throttle = Input.get_action_strength("accelerate")
	k.in_brake = Input.get_action_strength("brake")
	k.in_steer = Input.get_axis("steer_left", "steer_right")
	k.in_drift = Input.is_action_pressed("drift")
	k.in_nitro = Input.is_action_pressed("nitro")
	if Input.is_action_just_pressed("item"):
		use_item(k)


func _update_progress(k: Kart) -> void:
	var L := track.length
	var o := track.offset_of(k.global_position)
	var prev := k.track_offset
	if prev > L * 0.75 and o < L * 0.25:
		if k.raw_lap == 0 or k.sector_mask == 14:
			k.raw_lap += 1
			k.sector_mask = 0
			_on_lap(k)
	elif prev < L * 0.25 and o > L * 0.75:
		if k.raw_lap > 0 and k.sector_mask == 0:
			k.raw_lap -= 1
			k.sector_mask = 14
	var sector := int(o / L * 4.0)
	if sector >= 1 and sector <= 3:
		# Sectors must be visited in order.
		if sector == 1 or (k.sector_mask & (1 << (sector - 1))) != 0:
			k.sector_mask |= 1 << sector
	k.track_offset = o
	k.lateral = track.lateral_of(k.global_position, o)
	if k.raw_lap == 0:
		k.total_progress = o - L
	else:
		k.total_progress = (k.raw_lap - 1) * L + o
	# Fell off or escaped: put it back.
	var below := k.global_position.y < track.point_at(o).y - 5.0
	if below or absf(k.lateral) > Track.EDGE + 2.5:
		respawn(k)
	elif k.is_on_floor():
		k.last_good_offset = o


func _on_lap(k: Kart) -> void:
	if k.raw_lap == 1:
		k.lap_start = race_time
		return
	k.lap_times.append(race_time - k.lap_start)
	k.lap_start = race_time
	if k.raw_lap > laps and not k.finished:
		k.finished = true
		k.finish_time = race_time
		finish_order.append(k)
		k.react("win" if finish_order.size() <= 3 else "lose")
		if k == player:
			Sfx.play("finish")
			if hud:
				hud.show_center("FINISH!", Color(1, 0.85, 0.2))
			# Let the AI bring the player's kart home.
			drivers[k] = AIDriver.new(k, track, 4242, 0.9)
	elif k == player:
		if k.raw_lap == laps:
			Sfx.play("final")
			if hud:
				hud.show_center("FINAL LAP!", Color(1, 0.4, 0.3))
		else:
			Sfx.play("lap")
			if hud:
				hud.show_center("LAP %d" % k.raw_lap, Color(1, 1, 1))


func _update_surface(k: Kart) -> void:
	var on_road := absf(k.lateral) <= Track.ROAD_HALF + Track.CURB + 0.3
	k.surface_mult = 1.0 if on_road else 0.58
	if k.pad_cooldown <= 0.0 and k.is_on_floor():
		for pad in track.pads:
			var d := track.wrap_delta(k.track_offset - float(pad[0]))
			if d >= 0.0 and d <= float(pad[3]) and k.lateral >= float(pad[1]) - 0.6 and k.lateral <= float(pad[2]) + 0.6:
				k.apply_boost(1.0, 1.45)
				k.pad_cooldown = 0.6
				if k == player:
					Sfx.play("boost")
					k.say("BOOST PAD!", Color(1, 0.6, 0.1))


func _check_pickups(k: Kart) -> void:
	for box in item_boxes:
		if box.active and k.global_position.distance_squared_to(box.global_position) < 4.4:
			box.take()
			if k.item == "" and k.item_roll <= 0.0:
				k.item = Items.roll(k.place, karts.size(), rng)
				k.item_roll = 1.1
				if k == player:
					Sfx.play("item_get")


func use_item(k: Kart) -> void:
	if k.item == "" or k.item_roll > 0.0 or k.frozen:
		return
	var it := k.item
	k.item = ""
	match it:
		"soda":
			k.apply_boost(1.3, 1.45)
			if k == player:
				Sfx.play("boost")
		"rush":
			k.rush_time = 3.0
			k.apply_boost(3.0, 1.62)
			if k == player:
				Sfx.play("boost")
		"shield":
			k.shield_time = 9.0
			if k == player:
				Sfx.play("shield")
		"rocket":
			var r := Rocket.new()
			_add(r)
			r.launch(self, k, kart_ahead(k))
			k.rig.emote("excited", 0.8)
			hazards.append(r)
			if _near_player(k):
				Sfx.play("shoot")
		"trap":
			var t := Trap.new()
			_add(t)
			t.drop(self, k)
			k.rig.look_local(Vector3(1.5, 0, 4.0), 0.7)
			hazards.append(t)
			if k == player:
				Sfx.play("drop")


func kart_ahead(k: Kart) -> Kart:
	for o in karts:
		if o.place == k.place - 1:
			return o
	return null


func kart_behind_within(k: Kart, dist: float) -> bool:
	for o in karts:
		if o != k:
			var gap := k.total_progress - o.total_progress
			if gap > 0.0 and gap < dist:
				return true
	return false


func _near_player(k: Kart) -> bool:
	return k == player or k.global_position.distance_to(player.global_position) < 40.0


func respawn(k: Kart) -> void:
	var o := k.last_good_offset
	k.teleport(track.point_at(o) + Vector3.UP * 1.0, track.yaw_at(o))
	k.track_offset = o
	k.respawns += 1
	k.react("angry", 0.5)
	if k == player and camera:
		camera.snap_to_target()


func _update_places() -> void:
	var sorted := karts.duplicate()
	sorted.sort_custom(func(a: Kart, b: Kart) -> bool:
		if a.finished != b.finished:
			return a.finished
		if a.finished:
			return a.finish_time < b.finish_time
		return a.total_progress > b.total_progress)
	var old := {}
	for k in karts:
		old[k] = k.place
	for i in sorted.size():
		sorted[i].place = i + 1
	if state != "racing" or race_time < 3.0:
		return
	# Overtakes: the passer gloats, the passed one fumes.
	for i in sorted.size() - 1:
		var passer: Kart = sorted[i]
		var passed: Kart = sorted[i + 1]
		if passer.finished or passed.finished:
			continue
		if old[passer] > passer.place and old[passed] < passed.place and passer.global_position.distance_to(passed.global_position) < 10.0:
			passer.look_at_kart(passed, 0.7)
			passer.react("taunt", 0.45)
			passed.react("angry", 0.35)


func _update_rubber() -> void:
	var lead := player.total_progress
	for k in karts:
		var d = drivers.get(k)
		if k == player:
			k.rubber = 1.0
		elif d != null:
			var diff := k.total_progress - lead
			var band: float = Settings.ai_pace()[2]
			k.rubber = clampf(1.0 - diff * 0.0009 * band, 1.0 - 0.12 * band, 1.0 + 0.12 * band) * d.skill


func _kart_interactions(delta: float) -> void:
	for key in _near_cd.keys():
		_near_cd[key] -= delta
		if _near_cd[key] <= 0.0:
			_near_cd.erase(key)
	for i in karts.size():
		for j in range(i + 1, karts.size()):
			var a := karts[i]
			var b := karts[j]
			var d := b.global_position - a.global_position
			if absf(d.y) > 1.5:
				continue
			d.y = 0.0
			var dist := d.length()
			if dist < 1.7 and dist > 0.001:
				var n := d / dist
				var overlap := 1.7 - dist
				var wa := b.weight / (a.weight + b.weight)
				var wb := a.weight / (a.weight + b.weight)
				a.global_position -= n * overlap * wa
				b.global_position += n * overlap * wb
				var closing := (a.velocity - b.velocity).dot(n)
				if closing > 1.0:
					a.speed *= 1.0 - 0.12 * wa
					b.speed *= 1.0 - 0.12 * wb
					var heavier := a if a.weight >= b.weight else b
					var lighter := b if heavier == a else a
					heavier.add_nitro(4.0)
					heavier.react("happy", 0.2)
					lighter.react("angry", 0.25)
					lighter.look_at_kart(heavier, 0.6)
					if a == player or b == player:
						Sfx.play("bump")
						if camera:
							camera.add_trauma(0.25)
			elif dist < 3.2 and a.speed > 18.0 and b.speed > 18.0:
				var key := "%d_%d" % [i, j]
				if not _near_cd.has(key):
					_near_cd[key] = 2.0
					for k in [a, b]:
						k.add_nitro(7.0)
						if k == player:
							k.say("NEAR MISS!", Color(0.6, 1.0, 1.0))
	# Slipstream: sit in someone's wake to charge a boost.
	for k in karts:
		var drafting := false
		if k.speed > 15.0:
			for o in karts:
				if o == k:
					continue
				var rel := o.global_position - k.global_position
				rel.y = 0.0
				var dist := rel.length()
				if dist > 3.0 and dist < 14.0 and k.forward().dot(rel / dist) > 0.96:
					drafting = true
					break
		if drafting:
			k.slip_time += delta
			if k.slip_time > 1.3:
				k.slip_time = 0.0
				k.apply_boost(0.8, 1.3)
				k.add_nitro(8.0)
				k.say("SLIPSTREAM!", Color(0.7, 0.9, 1.0))
		else:
			k.slip_time = maxf(0.0, k.slip_time - delta * 2.0)


func _update_hazards(delta: float) -> void:
	for h in hazards.duplicate():
		var alive: bool = h.update(delta)
		if alive:
			for k in karts:
				if h.can_hit(k) and k.global_position.distance_to(h.global_position) < h.radius:
					_hit(k, h.owner_kart)
					alive = false
					break
		if alive and h is Rocket:
			for other in hazards:
				if other is Trap and other.global_position.distance_to(h.global_position) < 1.6:
					hazards.erase(other)
					other.queue_free()
					alive = false
					break
		if not alive:
			hazards.erase(h)
			h.queue_free()


func _hit(k: Kart, attacker: Kart) -> void:
	if k.spin_out():
		if attacker and attacker != k:
			attacker.look_at_kart(k, 1.0)
			attacker.react("taunt", 0.8)
		if _near_player(k):
			Sfx.play("hit")
		if k == player and camera:
			camera.add_trauma(0.6)
		if attacker == player and k != player:
			player.add_nitro(10.0)
			player.say("HIT!", Color(1, 0.4, 0.2))
	elif k == player:
		Sfx.play("shield")


func _show_results() -> void:
	state = "results"
	results_shown = true
	var rows: Array = []
	var ordered := finish_order.duplicate()
	var rest: Array = []
	for k in karts:
		if not k.finished:
			rest.append(k)
	rest.sort_custom(func(a: Kart, b: Kart) -> bool: return a.total_progress > b.total_progress)
	for k: Kart in rest:
		# Estimate a finish time for racers still on track.
		var remaining: float = laps * track.length - k.total_progress
		k.finish_time = race_time + maxf(0.0, remaining) / 24.0
		ordered.append(k)
	for i in ordered.size():
		var k: Kart = ordered[i]
		rows.append({"place": i + 1, "name": k.racer_name, "short": k.racer["name"], "time": k.finish_time, "player": k == player, "color": k.color})
	# Freeze the race and cut to the victory ceremony.
	for k in karts:
		k.frozen = true
		k.speed = 0.0
		k.velocity = Vector3.ZERO
	podium = Podium.new()
	podium.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	podium.position = Vector3(0, 400, 0)
	add_child(podium)
	podium.setup(self, ordered)
	podium.finished.connect(func() -> void:
		if hud:
			hud.show_results(rows))


func _unhandled_input(event: InputEvent) -> void:
	if state == "intro" and intro:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			intro.skip()
		return
	if state == "results":
		if podium and not podium.done:
			if event.is_action_pressed("ui_accept") or event.is_action_pressed("pause"):
				podium.skip()
			return
		# With a HUD, the focused results button takes Enter; these are shortcuts.
		if hud == null and event.is_action_pressed("ui_accept"):
			exit_requested.emit("retry")
		elif event.is_action_pressed("next_track"):
			exit_requested.emit("next")
		elif event.is_action_pressed("to_menu") or event.is_action_pressed("pause"):
			exit_requested.emit("menu")
		return
	if event.is_action_pressed("pause") and state != "intro":
		get_viewport().set_input_as_handled()
		_set_paused(not get_tree().paused)
	elif get_tree().paused and event.is_action_pressed("to_menu"):
		get_tree().paused = false
		exit_requested.emit("menu")


func _set_paused(p: bool) -> void:
	if get_tree().paused == p:
		return
	get_tree().paused = p
	Sfx.set_value("engine_on", not p)
	if hud:
		hud.set_paused(p)


func _on_hud_action(name: String) -> void:
	match name:
		"resume":
			_set_paused(false)
		"restart":
			get_tree().paused = false
			exit_requested.emit("retry")
		"next":
			get_tree().paused = false
			exit_requested.emit("next")
		"menu":
			get_tree().paused = false
			exit_requested.emit("menu")


const MOODS := {"taunt": "happy", "hurt": "hurt", "happy": "happy", "angry": "angry",
	"boost": "excited", "win": "excited", "lose": "sad"}


func _on_spoke(k: Kart, text: String, kind: String) -> void:
	if not Settings.chatter:
		return
	var mood: String = MOODS.get(kind, "happy")
	var pitch := float(k.racer.get("pitch", 1.0))
	if k == player:
		if hud:
			hud.speech(text, k.color)
		Sfx.chatter(pitch, mood, 0.11)
		return
	var d := k.global_position.distance_to(player.global_position)
	if d < 60.0:
		k.show_bubble(text)
	if d < 35.0:
		Sfx.chatter(pitch, mood, 0.09 * (1.0 - d / 40.0))
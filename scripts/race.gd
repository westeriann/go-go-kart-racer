class_name Race
extends Node3D
## One race: builds the world, runs countdown, laps, places, items, bumps and results.
## Modes: "race" (quick race), "gp" (one race of a cup), "tt" (time trial, alone with
## a ghost), "battle" (arena, most hits in two minutes) and "demo" (attract mode).
## With opts.players == 2 the screen splits top and bottom.

signal exit_requested(action: String)

const KART_COUNT := 8
const PLAYER_GRID_SLOT := 5
const BATTLE_TIME := 120.0
const TT_SODAS := 3

var laps := 3
var mode := "race"
var mirror := false
## Engine class (index into Settings.CLASSES) and its speed multiplier.
var speed_class := 1
var cc_mult := 1.0
var td: Dictionary
var track: Track
var karts: Array[Kart] = []
var player: Kart
## Human players: one, or two in split-screen.
var humans: Array[Kart] = []
var drivers := {}
var kart_ri := {}
var camera: ChaseCamera
var cameras: Array[ChaseCamera] = []
var hud: Hud
var split_huds: Array[SplitHud] = []
var split_layer: CanvasLayer
var weather: Weather
var item_boxes: Array[ItemBox] = []
var hazards: Array = []
var state := "intro"
var timer := 0.0
var race_time := 0.0
var battle_left := BATTLE_TIME
var finish_order: Array[Kart] = []
var track_index := 0
var racer_index := 0
var autopilot := false
var results_shown := false
## Challenges the player finished this race: [texts, unlock keys].
var challenge_news: Array = [[], []]
var podium: Podium
var intro: Intro
var opts := {}
## Racing numbers for the AI karts, by racer index.
const AI_NUMBERS := [3, 12, 21, 5, 44, 9, 17, 88, 1, 7]
var rng := RandomNumberGenerator.new()
## Results for whoever runs the session (main): racer indices in finishing order.
var result_order: Array[int] = []
var points_gained := {}
var tt_new_record := false
var tt_sodas := 0
var _last_count := 4
var _accel_hold: Array[float] = [-1.0, -1.0]
var _after_finish := 0.0
var _near_cd := {}
var _ghost_rec := PackedFloat32Array()
var _ghost_play := PackedFloat32Array()
var _ghost: Node3D
var _ghost_t := 0.0
var _demo_t := 0.0
var _demo_cam_t := 0.0
var _hazard_cd := {}
## Keeps the announcer's 'target destroyed' from repeating every hit.
var _voice_cd := 0.0
var skids: SkidMarks
var _bubble_free_at := 0


func setup(t_index: int, r_index: int, options := {}) -> void:
	opts = options
	track_index = t_index
	racer_index = r_index
	mode = String(opts.get("mode", "race"))
	mirror = bool(opts.get("mirror", false))
	laps = int(opts.get("laps", 3))
	autopilot = bool(opts.get("autopilot", false)) or mode == "demo"
	speed_class = Settings.TT_CLASS if mode == "tt" else clampi(int(opts.get("cc", 1)), 0, Settings.CLASSES.size() - 1)
	cc_mult = Settings.CLASS_SPEED[speed_class]
	rng.seed = int(opts.get("seed", Time.get_ticks_usec()))
	process_mode = Node.PROCESS_MODE_ALWAYS
	var base: Dictionary = GameData.ARENA if mode == "battle" else GameData.TRACKS[t_index]
	td = Weather.adjust(base, String(opts.get("weather", "default")), String(opts.get("time", "default")))
	if mode == "battle":
		laps = 999
	var env := _build_env(td)
	var psx := PsxScreen.new()
	psx.layer = 1
	add_child(psx)
	track = Track.new()
	_add(track)
	track.build(td, mirror)
	weather = Weather.new()
	_add(weather)
	weather.setup(String(td.get("weather", "clear")), env)
	var two := int(opts.get("players", 1)) == 2 and mode != "tt" and mode != "demo"
	_spawn_karts(r_index, int(opts.get("racer2", -1)) if two else -1)
	if mode != "tt":
		var lats := [-5.0, -2.5, 0.0, 2.5, 5.0]
		for o in track.item_offsets:
			for lat: float in lats:
				var box := ItemBox.new()
				box.position = track.point_at(o) + track.right_at(o) * lat + Vector3.UP * 1.1
				_add(box)
				item_boxes.append(box)
	if humans.size() == 2:
		_build_split()
	else:
		camera = ChaseCamera.new()
		camera.target = player
		_add(camera)
		camera.current = true
		camera.snap_to_target()
		cameras.append(camera)
		weather.attach(camera)
	if mode == "tt":
		tt_sodas = TT_SODAS
		player.item = "soda"
		_load_ghost()
	if not bool(opts.get("no_hud", false)) and mode != "demo":
		hud = Hud.new()
		hud.race = self
		add_child(hud)
		hud.action.connect(_on_hud_action)
		if humans.size() == 2:
			hud.set_split(true)
		else:
			player.popup.connect(hud.popup)
	if mode == "demo":
		add_child(DemoBanner.new())
	skids = SkidMarks.new()
	_add(skids)
	Sfx.set_value("music_style", int(td["music"]))
	Sfx.set_value("music_rate", 1.0)
	Sfx.set_value("engine_on", true)
	var no_intro := bool(opts.get("skip_intro", false)) or humans.size() == 2 or mode in ["tt", "battle", "demo"]
	if bool(opts.get("skip_countdown", false)) or mode == "demo":
		_start_race()
	elif hud and not no_intro:
		intro = Intro.new()
		add_child(intro)
		intro.setup(self)
		intro.finished.connect(func() -> void:
			intro = null
			_begin_countdown())


func _add(n: Node) -> void:
	n.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(n)


func _build_env(d: Dictionary) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = PaintedSky.make(d)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = d["ambient"]
	env.ambient_light_energy = d["ambient_energy"]
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = d["fog"]
	env.fog_density = 0.0042
	env.fog_sky_affect = 0.15
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = d["sun_rot"]
	sun.light_color = d["sun_color"]
	sun.light_energy = d["sun_energy"]
	sun.shadow_enabled = false
	add_child(sun)
	return env


## The AI field: unlocked racers other than the humans, always in the same order,
## so a cup has the same rivals from race to race.
func _field(exclude: Array[int]) -> Array[int]:
	var out: Array[int] = []
	for i in GameData.RACERS.size():
		if i in exclude:
			continue
		if not SaveData.is_unlocked(String(GameData.RACERS[i].get("locked", ""))):
			continue
		out.append(i)
	return out


func _spawn_karts(r_index: int, r2_index: int) -> void:
	var human_ri: Array[int] = [r_index]
	if r2_index >= 0:
		human_ri.append(r2_index if r2_index != r_index else (r_index + 1) % GameData.GRID_RACERS)
	var order: Array[int] = []
	if mode == "tt":
		order = [r_index]
	else:
		order = _field(human_ri)
		order.resize(mini(order.size(), KART_COUNT - human_ri.size()))
		order.insert(mini(PLAYER_GRID_SLOT, order.size()), human_ri[0])
		if human_ri.size() > 1:
			order.insert(mini(PLAYER_GRID_SLOT + 1, order.size()), human_ri[1])
	for slot in order.size():
		var k := Kart.new()
		var ri: int = order[slot]
		var hi := human_ri.find(ri)
		var data: Dictionary
		if hi == 0:
			data = Settings.player_racer(ri)
		else:
			data = GameData.RACERS[ri].duplicate()
			data["number"] = AI_NUMBERS[ri % AI_NUMBERS.size()]
		k.setup(data, hi >= 0)
		k.set_speed_class(cc_mult)
		k.spoke.connect(_on_spoke)
		var row := slot / 2
		var o := track.length - 6.0 - row * 7.0 - (3.0 if slot % 2 == 1 else 0.0)
		var lat := -3.2 if slot % 2 == 0 else 3.2
		if mode == "battle":
			# Spread around the arena loop instead of a grid.
			o = track.length * float(slot) / float(order.size())
			lat = 0.0
		var pos := track.point_at(o) + track.right_at(o) * lat + Vector3.UP * 0.3
		_add(k)
		k.teleport(pos, track.yaw_at(o))
		k.track_offset = o
		k.last_good_offset = o
		karts.append(k)
		kart_ri[k] = ri
		if hi >= 0:
			if hi == 0:
				player = k
			humans.append(k)
			k.pad_slot = humans.size() - 1
			drivers[k] = AIDriver.new(k, track, 999 + hi, 1.0) if autopilot else null
		else:
			var pace := Settings.ai_pace()
			drivers[k] = AIDriver.new(k, track, rng.randi(), rng.randf_range(pace[0], pace[1]))
	# Keep humans in player 1, player 2 order.
	if humans.size() == 2 and humans[0] != player:
		humans.reverse()


## Two views stacked top and bottom, each with its own chase camera and small HUD.
func _build_split() -> void:
	split_layer = CanvasLayer.new()
	split_layer.layer = 0
	add_child(split_layer)
	for i in 2:
		var box := SubViewportContainer.new()
		box.stretch = true
		box.position = Vector2(0, 240 * i)
		box.size = Vector2(854, 240)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		split_layer.add_child(box)
		var vp := SubViewport.new()
		vp.size = Vector2i(854, 240)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		box.add_child(vp)
		var cam := ChaseCamera.new()
		cam.target = humans[i]
		cam.process_mode = Node.PROCESS_MODE_PAUSABLE
		vp.add_child(cam)
		cam.current = true
		cam.snap_to_target()
		cam.fov_base = 60.0
		cameras.append(cam)
		weather.attach(cam)
		var sh := SplitHud.new()
		sh.setup(self, humans[i], i)
		sh.position = Vector2(0, 240 * i)
		split_layer.add_child(sh)
		split_huds.append(sh)
		humans[i].popup.connect(sh.flash)
	camera = cameras[0]
	var line := ColorRect.new()
	line.color = UI.OUTLINE
	line.position = Vector2(0, 238)
	line.size = Vector2(854, 4)
	split_layer.add_child(line)


func human_index(k: Kart) -> int:
	return humans.find(k)


func camera_for(k: Kart) -> ChaseCamera:
	var i := humans.find(k)
	return cameras[i] if i >= 0 and i < cameras.size() else null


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
					_begin_countdown()
		"countdown":
			timer -= delta
			var c := int(ceil(timer))
			if c != _last_count and c > 0 and c <= 3:
				_last_count = c
				Sfx.play("count")
				_voice(str(c), true)
				_center(str(c), Color(1, 0.9, 0.2))
			for i in humans.size():
				if Input.is_action_pressed(_act(i, "accelerate")):
					if _accel_hold[i] < 0.0:
						_accel_hold[i] = timer
				else:
					_accel_hold[i] = -1.0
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
		var p := player
		var revs := clampf(absf(p.speed) / p.max_speed, 0.0, 1.5) + (0.15 if p.boost_time > 0.0 else 0.0)
		# On the grid, blip the throttle.
		if state == "countdown" and p.stall_time <= 0.0:
			revs = 0.12 + (0.5 + sin(timer * 22.0) * 0.06 if Input.is_action_pressed(_act(0, "accelerate")) else 0.0)
		elif p.airborne():
			revs += 0.18
		Sfx.set_value("engine_rpm", revs)
		Sfx.set_value("boost_level", 1.0 if p.boost_time > 0.0 and state == "racing" else 0.0)
		Sfx.set_value("skid_level", 1.0 if p.drifting and p.is_on_floor() and p.dust.a <= 0.0 else 0.0)
	_view_effects()


## Skid marks, and rivals that would fill the camera step aside.
func _view_effects() -> void:
	for k in karts:
		var sliding := (k.drifting or k.spin_time > 0.0) and k.is_on_floor() and k.dust.a <= 0.0 and absf(k.speed) > 6.0
		var n := k.get_floor_normal() if sliding else Vector3.UP
		for w in k.body.wheels.size():
			var spec: Array = k.body.wheels[w]
			if spec[1] < 0.0:
				continue
			skids.track(k.wheels[w], sliding, k.visual.global_transform * Vector3(spec[0], 0.0, spec[1]) if sliding else Vector3.ZERO, n)
		k.hidden_from_camera = cameras.size() == 1 and k != player and cameras[0].current and cameras[0].global_position.distance_squared_to(k.global_position + Vector3.UP) < 24.0


## Input action for human `i`: shared actions alone, p1_/p2_ ones in split-screen.
func _act(i: int, action: String) -> String:
	if humans.size() < 2:
		return action
	return "p%d_%s" % [i + 1, action]


## GP races open with "Round N", fighting-game style; others with "Ready?". The extra time
## runs before the 3-2-1, which only shows from 3 down.
func _begin_countdown() -> void:
	state = "countdown"
	if mode == "gp":
		_voice("round", true)
		_voice(str(clampi(int(opts.get("gp_race", 1)), 1, 6)))
		timer = 4.8
	else:
		_voice("ready", true)
		timer = 3.9


## The announcer, kept quiet in the attract-mode demo.
func _voice(line: String, now := false) -> void:
	if mode != "demo":
		Voice.say(line, now)


func _center(text: String, c: Color) -> void:
	if split_huds.size() > 0:
		for sh in split_huds:
			sh.center(text, c)
	elif hud:
		hud.show_center(text, c)


func _announce(k: Kart, text: String, c: Color) -> void:
	var i := humans.find(k)
	if i < 0:
		return
	if split_huds.size() > 0:
		split_huds[i].center(text, c)
	elif hud:
		hud.show_center(text, c)


func _start_race() -> void:
	state = "racing"
	race_time = 0.0
	Sfx.play("go")
	_voice("go", true)
	_center("GO!", Color(0.3, 1.0, 0.4))
	for k in karts:
		k.frozen = false
		k.rig.emote("excited", 1.2)
	# Turbo start: start holding accelerate in the right window before GO.
	if not autopilot:
		for i in humans.size():
			var h := humans[i]
			var held := _accel_hold[i]
			if held < 0.0:
				continue
			if held <= 1.3 and held >= 0.45:
				h.apply_boost(1.0, 1.4)
				h.say("TURBO START!", Color(1, 0.6, 0.1))
				_voice("go_go_go")
				Sfx.play("boost")
			elif held > 2.2:
				h.stall_time = 0.8
				h.say("TOO EARLY!", Color(1, 0.3, 0.3))
	for k in karts:
		if not k in humans and rng.randf() < 0.45:
			k.apply_boost(0.8, 1.35)


func _race_step(delta: float) -> void:
	_voice_cd -= delta
	for k in karts:
		var d = drivers.get(k)
		if d != null:
			d.update(delta, self)
		else:
			_player_input(k)
		if k.ink_time > 0.0 and d != null and not k in humans:
			# Ink on the visor: the AI weaves.
			k.in_steer = clampf(k.in_steer + sin(race_time * 7.0 + float(k.get_instance_id() % 7)) * 0.6, -1.0, 1.0)
		_update_progress(k)
		_update_surface(k)
		_check_pickups(k)
		if k.item_roll > 0.0:
			k.item_roll -= delta
			if k == player and hud and split_huds.is_empty():
				hud.roulette_tick(delta)
	_update_places()
	_update_rubber()
	for k in karts:
		if not k in humans and k.rig.look_time <= 0.0:
			var rel := k.global_transform.basis.inverse() * (player.global_position - k.global_position)
			if rel.length() < 8.0 and rel.z > -2.0:
				k.look_at_kart(player, 0.3)
	_kart_interactions(delta)
	_update_hazards(delta)
	_track_hazards(delta)
	if weather and state == "racing":
		weather.race_progress(player.total_progress / maxf(1.0, track.length * laps) if mode != "battle" else race_time / BATTLE_TIME)
	match mode:
		"tt":
			_tt_step(delta)
		"battle":
			_battle_step(delta)
		"demo":
			_demo_step(delta)
	if state == "racing" and mode != "battle":
		var all_done := true
		for k in karts:
			if not k.finished:
				all_done = false
		var humans_done := true
		for h in humans:
			if not h.finished:
				humans_done = false
		if humans_done:
			_after_finish += delta
		if all_done or _after_finish > (0.6 if mode == "tt" else 9.0):
			_show_results()


func _player_input(k: Kart) -> void:
	if k.frozen:
		return
	var i := maxi(0, humans.find(k))
	k.in_throttle = Input.get_action_strength(_act(i, "accelerate"))
	k.in_brake = Input.get_action_strength(_act(i, "brake"))
	# Ease the wheel over instead of snapping it: a tap is a nudge, a hold is full lock.
	var want := Input.get_axis(_act(i, "steer_left"), _act(i, "steer_right"))
	var rate := 13.0 if want == 0.0 or signf(want) != signf(k.in_steer) else 7.5
	k.in_steer = move_toward(k.in_steer, want, rate * get_physics_process_delta_time())
	k.in_drift = Input.is_action_pressed(_act(i, "drift"))
	k.in_nitro = Input.is_action_pressed(_act(i, "nitro"))
	if Input.is_action_just_pressed(_act(i, "item")):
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
	k.on_shortcut = absf(k.lateral) > Track.ROAD_HALF and not track.shortcut_at(k.global_position, 1.5).is_empty()
	if below or (absf(k.lateral) > Track.EDGE + 2.5 and not k.on_shortcut):
		respawn(k)
	elif k.is_on_floor():
		k.last_good_offset = o


func _on_lap(k: Kart) -> void:
	if mode == "battle":
		return
	if k.raw_lap == 1:
		k.lap_start = race_time
		k.shortcut_this_lap = false
		return
	k.lap_times.append(race_time - k.lap_start)
	if k.shortcut_this_lap:
		k.shortcut_laps += 1
		k.shortcut_this_lap = false
	k.lap_start = race_time
	if k.raw_lap > laps and not k.finished:
		k.finished = true
		k.finish_time = race_time
		finish_order.append(k)
		k.react("win" if finish_order.size() <= 3 else "lose")
		if k in humans:
			Sfx.play("finish")
			_announce(k, "FINISH!", Color(1, 0.85, 0.2))
			if mode != "tt":
				var place := finish_order.size()
				_voice("you_win" if place == 1 else ("congratulations" if place <= 3 else "you_lose"))
			# Let the AI bring the player's kart home.
			drivers[k] = AIDriver.new(k, track, 4242, 0.9)
	elif k in humans:
		if k.raw_lap == laps:
			Sfx.play("final")
			Sfx.set_value("music_rate", 1.09)
			_voice("final_round")
			_announce(k, "FINAL LAP!", Color(1, 0.4, 0.3))
		else:
			Sfx.play("lap")
			_announce(k, "LAP %d" % k.raw_lap, Color(1, 1, 1))


func _update_surface(k: Kart) -> void:
	var on_road := absf(k.lateral) <= Track.ROAD_HALF + Track.CURB + 0.3
	var kind: String = track.surface_at(k.track_offset, k.lateral) if on_road else ""
	var drag := 0.72 if kind == "sand" else (0.66 if kind == "mud" else (0.6 if kind == "caramel" else 1.0))
	k.surface_mult = (1.0 if on_road else 0.58) * drag
	# A shortcut lane has its own surface; its drag means it pays off most with a boost.
	if not on_road and k.on_shortcut:
		var lane := track.shortcut_at(k.global_position, 1.5)
		if not lane.is_empty():
			kind = String(lane["kind"])
			k.surface_mult = float(lane["drag"])
			if not k.shortcut_this_lap:
				k.shortcut_this_lap = true
				if k in humans:
					k.say("SHORTCUT!", Color(1.0, 0.9, 0.3))
	k.on_ice = kind == "ice" and k.is_on_floor()
	if k in humans and kind != String(k.get_meta("surface", "")) and kind != "":
		match kind:
			"ice": k.say("SLIPPERY!", Color(0.6, 0.9, 1.0))
			"caramel", "mud": k.say("STICKY!", Color(0.9, 0.6, 0.3))
	k.set_meta("surface", kind)
	_read_road(k)
	k.dust = _dust_color(kind, on_road)
	k.push = track.conveyor_push(k.track_offset, k.lateral) if k.is_on_floor() else 0.0
	_bumpers_and_rings(k)
	if k.pad_cooldown <= 0.0 and k.is_on_floor():
		for pad in track.pads:
			var d := track.wrap_delta(k.track_offset - float(pad[0]))
			if d >= 0.0 and d <= float(pad[3]) and k.lateral >= float(pad[1]) - 0.6 and k.lateral <= float(pad[2]) + 0.6:
				k.apply_boost(1.0, 1.45)
				k.pad_cooldown = 0.6
				if k in humans:
					Sfx.play("boost")
					k.say("BOOST PAD!", Color(1, 0.6, 0.1))


## Tell a kart how the road runs where it is, for drifting round bends and for getting
## unstuck. Off on shortcut lanes, at a fork it is steering into, and driving backwards.
func _read_road(k: Kart) -> void:
	var o := k.track_offset
	var t := track.tangent_at(o)
	k.road_yaw = atan2(-t.x, -t.z)
	var with_road := k.forward().dot(t) > 0.0
	k.road_known = with_road or k.speed < 3.0
	k.turning_off = false
	if k.on_shortcut:
		k.road_known = false
	for s: Dictionary in track.shortcuts:
		var to_fork := track.wrap_delta(float(s["o0"]) - o)
		if to_fork < 40.0 and to_fork > -25.0 and k.in_steer * float(s["side"]) > 0.05 and k.lateral * float(s["side"]) > 0.0:
			k.road_known = false
			k.turning_off = true
	# The bend just ahead, where the kart will be by the time it has turned.
	var ahead := o + k.speed * 0.12
	k.road_curv = -track.tangent_at(ahead - 4.0).signed_angle_to(track.tangent_at(ahead + 5.0), Vector3.UP) / 9.0 if with_road else 0.0


## What the tyres throw up here; transparent on hard road.
func _dust_color(kind: String, on_road: bool) -> Color:
	match kind:
		"sand": return Color(0.95, 0.82, 0.56, 0.75)
		"mud", "dirt": return Color(0.5, 0.36, 0.24, 0.75)
		"caramel": return Color(0.85, 0.55, 0.25, 0.75)
		"ice": return Color(0.88, 0.96, 1.0, 0.7)
	var td := track.data
	if String(td["theme"]) == "snow":
		return Color(0.95, 0.97, 1.0, 0.75)
	return Color(0, 0, 0, 0) if on_road or kind != "" else Color(Color(td["grass"]).lerp(Color(td["ground"]), 0.35).lightened(0.12), 0.7)


## Candy Canyon gumdrops bounce karts away; Neon Overdrive arches give a boost.
func _bumpers_and_rings(k: Kart) -> void:
	for b: Array in track.bumpers:
		var c: Vector3 = b[0]
		var d := k.global_position - c
		d.y = 0.0
		var r: float = float(b[1]) + 0.9
		if d.length_squared() < r * r and d.length_squared() > 0.0001:
			var n := d.normalized()
			k.global_position = Vector3(c.x, k.global_position.y, c.z) + n * (r + 0.05)
			var fwd := k.forward()
			if fwd.dot(n) < 0.0:
				var refl := fwd - 2.0 * fwd.dot(n) * n
				k.yaw = lerp_angle(k.yaw, atan2(-refl.x, -refl.z), 0.6)
				# Bounce down the road, not over the wall.
				if k.road_known:
					k.yaw = k.road_yaw + clampf(angle_difference(k.road_yaw, k.yaw), -0.45, 0.45)
			k.speed = maxf(minf(k.speed * 0.75, 26.0), 8.0)
			k.velocity.y = 3.6
			k.drifting = false
			k.drift_charge = 0.0
			if _near_human(k):
				Sfx.play("boing")
			k.bumps += 1
			if k in humans:
				k.say("BOING!", Color(1.0, 0.5, 0.8))
				var cam := camera_for(k)
				if cam:
					cam.add_trauma(0.25)
	if k.pad_cooldown > 0.0 or not k.is_on_floor():
		return
	for rg: Array in track.rings:
		var dd := track.wrap_delta(k.track_offset - float(rg[0]))
		if dd >= 0.0 and dd <= 2.5 and absf(k.lateral - float(rg[1])) < 2.7:
			k.apply_boost(1.3, 1.55)
			k.pad_cooldown = 0.6
			k.rings_hit += 1
			if k in humans:
				Sfx.play("boost")
				k.say("RING BOOST!", Color(0.3, 1.0, 1.0))


func _check_pickups(k: Kart) -> void:
	for box in item_boxes:
		if box.active and k.global_position.distance_squared_to(box.global_position) < 4.4:
			box.take()
			if k.item == "" and k.item_roll <= 0.0:
				k.item = Items.roll(k.place, karts.size(), rng, mode == "battle")
				k.item_roll = 1.1
				if k in humans:
					Sfx.play("item_get")
					if k.item in ["rush", "comet"]:
						_voice("power_up")


func use_item(k: Kart) -> void:
	if k.item == "" or k.item_roll > 0.0 or k.frozen:
		return
	var it := k.item
	k.item = ""
	k.items_used += 1
	match it:
		"soda":
			k.apply_boost(1.3, 1.45)
			if k in humans:
				Sfx.play("boost")
			if mode == "tt" and k == player:
				tt_sodas -= 1
				if tt_sodas > 0:
					k.item = "soda"
		"rush":
			k.rush_time = 3.0
			k.apply_boost(3.0, 1.62)
			if k in humans:
				Sfx.play("boost")
		"shield":
			k.shield_time = 9.0
			if k in humans:
				Sfx.play("shield")
		"rocket":
			var r := Rocket.new()
			_add(r)
			r.launch(self, k, rocket_target(k))
			k.rig.emote("excited", 0.8)
			hazards.append(r)
			if _near_human(k):
				Sfx.play("shoot")
		"comet":
			var c := Rocket.new()
			_add(c)
			c.launch_comet(self, k)
			k.rig.emote("excited", 1.0)
			hazards.append(c)
			Sfx.play("shoot")
			if c.target and c.target in humans:
				c.target.say("COMET INCOMING!", Color(0.5, 0.7, 1.0))
				_voice("look_out")
		"trap", "decoy":
			var t := Trap.new()
			_add(t)
			t.drop(self, k, it == "decoy")
			k.rig.look_local(Vector3(1.5, 0, 4.0), 0.7)
			hazards.append(t)
			if k in humans:
				Sfx.play("drop")
		"shrink":
			# Everyone ahead of you shrinks; shields and Rocket Rush protect.
			for o in karts:
				if o == k or (mode != "battle" and o.place > k.place) or o.finished:
					continue
				if o.shield_time > 0.0 or o.rush_time > 0.0:
					continue
				o.shrink_time = 5.0
				o.react("hurt", 0.6)
				if o in humans:
					o.say("SHRUNK!", Color(0.8, 0.5, 1.0))
			Sfx.play("trick")
			Sfx.play("wipeout")
			if k in humans:
				k.say("SHRINK ZAP!", Color(0.8, 0.5, 1.0))
		"ink":
			for o in karts:
				if o == k or (mode != "battle" and o.place > k.place) or o.finished:
					continue
				o.ink_time = 4.0
				o.react("angry", 0.5)
				if o in humans:
					Sfx.play("drop")
			if k in humans:
				k.say("INK SPLAT!", Color(0.6, 0.6, 0.8))


func kart_ahead(k: Kart) -> Kart:
	for o in karts:
		if o.place == k.place - 1:
			return o
	return null


## Rockets chase the racer ahead; in battle, the nearest rival in front.
func rocket_target(k: Kart) -> Kart:
	if mode != "battle":
		return kart_ahead(k)
	var best: Kart = null
	var best_d := 60.0
	for o in karts:
		if o == k:
			continue
		var rel := o.global_position - k.global_position
		var d := rel.length()
		if d < best_d and k.forward().dot(rel / maxf(d, 0.01)) > 0.4:
			best = o
			best_d = d
	return best


## The comet goes for first place, or second place when you are leading.
func leader_for_comet(src: Kart) -> Kart:
	for o in karts:
		if o.place == (2 if src.place == 1 else 1) and not o.finished:
			return o
	return null


func kart_behind_within(k: Kart, dist: float) -> bool:
	for o in karts:
		if o != k:
			var gap := k.total_progress - o.total_progress
			if gap > 0.0 and gap < dist:
				return true
	return false


func _near_human(k: Kart) -> bool:
	for h in humans:
		if k == h or k.global_position.distance_to(h.global_position) < 40.0:
			return true
	return false


func respawn(k: Kart) -> void:
	var o := k.last_good_offset
	k.teleport(track.point_at(o) + Vector3.UP * 1.0, track.yaw_at(o))
	k.track_offset = o
	k.respawns += 1
	k.react("angry", 0.5)
	var cam := camera_for(k)
	if cam:
		cam.snap_to_target()


func _update_places() -> void:
	var sorted := karts.duplicate()
	if mode == "battle":
		sorted.sort_custom(func(a: Kart, b: Kart) -> bool:
			if a.score != b.score:
				return a.score > b.score
			return kart_ri[a] < kart_ri[b])
	else:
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
	if state != "racing" or race_time < 3.0 or mode == "battle":
		return
	# Overtakes: the passer gloats, the passed one fumes.
	for i in sorted.size() - 1:
		var passer: Kart = sorted[i]
		var passed: Kart = sorted[i + 1]
		if passer.finished or passed.finished:
			continue
		if old[passer] > passer.place and old[passed] < passed.place and passer.global_position.distance_to(passed.global_position) < 10.0:
			passer.look_at_kart(passed, 0.7)
			if passer in humans:
				Sfx.play("pass")
			passer.react("taunt", 0.45)
			passed.react("angry", 0.35)


func _update_rubber() -> void:
	var lead := -INF
	for h in humans:
		lead = maxf(lead, h.total_progress)
	for k in karts:
		var d = drivers.get(k)
		if k in humans or mode == "battle":
			k.rubber = 1.0 if k in humans else (d.skill if d != null else 1.0)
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
			var gap_y := b.global_position.y - a.global_position.y
			if absf(gap_y) > 1.5 or a.global_position.distance_squared_to(b.global_position) > 36.0:
				continue
			var size_a := 0.6 if a.shrink_time > 0.0 else 1.0
			var size_b := 0.6 if b.shrink_time > 0.0 else 1.0
			# Nose-to-tail capsules, so karts touch where their bodywork does.
			var pa := Vector3(a.global_position.x, 0, a.global_position.z)
			var pb := Vector3(b.global_position.x, 0, b.global_position.z)
			var ax := a.forward() * Kart.HALF_LEN * size_a
			var bx := b.forward() * Kart.HALF_LEN * size_b
			var near := Geometry3D.get_closest_points_between_segments(pa - ax, pa + ax, pb - bx, pb + bx)
			var d := near[1] - near[0]
			if d.length_squared() < 0.0001:
				d = pb - pa if pa.distance_squared_to(pb) > 0.0001 else a.right()
				d = d.normalized() * 0.01
			var dist := d.length()
			var reach := Kart.RADIUS * (size_a + size_b)
			if dist < reach:
				var n := d / dist
				var overlap := reach - dist
				var wa := b.weight / (a.weight + b.weight)
				var wb := a.weight / (a.weight + b.weight)
				# Big karts flatten shrunken ones.
				if a.shrink_time > 0.0 and b.shrink_time <= 0.0 and a.spin_time <= 0.0:
					_hit(a, b)
				elif b.shrink_time > 0.0 and a.shrink_time <= 0.0 and b.spin_time <= 0.0:
					_hit(b, a)
				# Part them without pushing either through a wall: what one cannot give,
				# the other does.
				var room_a := -a.shove(-n * overlap * wa).dot(n)
				var room_b := b.shove(n * (overlap - room_a)).dot(n)
				if room_a + room_b < overlap - 0.01:
					a.shove(-n * (overlap - room_a - room_b))
				var closing := (a.velocity - b.velocity).dot(n)
				if closing > 0.0:
					# One clean bounce, shared by weight. It leaves them moving apart, so
					# they cannot grind each other to a halt.
					var push := n * (closing * 1.25 + 0.8)
					a.take_knock(-push * wa)
					b.take_knock(push * wb)
					a.velocity -= push * wa
					b.velocity += push * wb
				# Nose first into someone: glance off to the side they are not on.
				for e: Array in [[a, n, pb - pa], [b, -n, pa - pb]]:
					var k: Kart = e[0]
					var square := k.forward().dot(e[1])
					if square > 0.45 and k.spin_time <= 0.0 and not k.drifting:
						var away := signf(k.right().dot(e[2]))
						k.yaw += (away if away != 0.0 else 1.0) * square * 1.3 * delta
				var bump_key := "b%d_%d" % [i, j]
				if closing > 2.0 and not _near_cd.has(bump_key):
					_near_cd[bump_key] = 0.45
					_near_cd["%d_%d" % [i, j]] = 2.0
					var heavier := a if a.weight >= b.weight else b
					var lighter := b if heavier == a else a
					heavier.add_nitro(4.0)
					heavier.react("happy", 0.2)
					lighter.react("angry", 0.25)
					lighter.look_at_kart(heavier, 0.6)
					if a in humans or b in humans:
						Sfx.play("bump")
						Fx.burst(self, (a.global_position + b.global_position) * 0.5 + Vector3.UP * 0.5, "spark", Color(1.0, 0.9, 0.6), 8, 5.0, 0.4, 0.3)
						for h in [a, b]:
							GameInput.rumble(h, 0.4, 0.2, 0.12)
							var cam := camera_for(h)
							if cam:
								cam.add_trauma(0.25)
			elif dist < 3.0 and a.speed > 18.0 and b.speed > 18.0:
				var key := "%d_%d" % [i, j]
				if not _near_cd.has(key):
					_near_cd[key] = 2.0
					for k in [a, b]:
						k.add_nitro(7.0)
						if k in humans:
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
					if h is Rocket and h.blast > 0.0:
						_blast(h.global_position, h.blast, k, h.owner_kart)
					alive = false
					break
		if alive and h is Rocket and not h.comet:
			for other in hazards:
				if other is Trap and other.global_position.distance_to(h.global_position) < 1.6:
					hazards.erase(other)
					other.queue_free()
					alive = false
					break
		if not alive:
			hazards.erase(h)
			h.queue_free()


## Comet blast: everyone near the target spins too.
func _blast(at: Vector3, r: float, already: Kart, attacker: Kart) -> void:
	Sfx.play("callout_big", 3)
	Sfx.play("firework")
	Fx.burst(self, at + Vector3.UP, "fire", Color(0.6, 0.75, 1.0), 30, 14.0, 2.2, 0.6)
	Fx.burst(self, at + Vector3.UP, "puff", Color(0.85, 0.88, 1.0, 0.8), 20, 9.0, 1.8, 0.9)
	for k in karts:
		if k != already and k != attacker and k.global_position.distance_to(at) < r:
			_hit(k, attacker)
	for cam in cameras:
		if cam.global_position.distance_to(at) < 40.0:
			cam.add_trauma(0.5)


## Snowballs, ghosts and trains spin out anyone they touch.
func _track_hazards(delta: float) -> void:
	for key in _hazard_cd.keys():
		_hazard_cd[key] -= delta
		if _hazard_cd[key] <= 0.0:
			_hazard_cd.erase(key)
	for hz in track.hazard_nodes:
		if hz.warning_now() and not _hazard_cd.has(hz):
			_hazard_cd[hz] = 1.0
			for h in humans:
				if absf(track.wrap_delta(hz.offset - h.track_offset)) < 120.0:
					Sfx.play("airhorn")
					break
		for k in karts:
			if _hazard_cd.has(k):
				continue
			if hz.hits(k):
				_hazard_cd[k] = 1.5
				_hit(k, null)
				if hz.kind == "train" and k.shield_time <= 0.0:
					k.speed *= 0.2


func _hit(k: Kart, attacker: Kart) -> void:
	# Still spinning or just recovered: nothing lands, and nothing is announced.
	if k.grace_time > 0.0:
		return
	if k.spin_out():
		if _near_human(k):
			Fx.burst(self, k.global_position + Vector3.UP * 0.8, "spark", Color(1.0, 0.85, 0.4), 16, 9.0, 0.7, 0.5)
			Fx.burst(self, k.global_position + Vector3.UP * 0.6, "puff", Color(0.95, 0.93, 0.9, 0.8), 12, 5.0, 1.0, 0.7)
		if k in humans:
			GameInput.rumble(k, 0.8, 1.0, 0.4)
		if attacker and attacker != k:
			attacker.look_at_kart(k, 1.0)
			attacker.react("taunt", 0.8)
			if mode == "battle" and state == "racing":
				attacker.score += 1
				if attacker in humans:
					attacker.say("+1 POINT", Color(1, 0.85, 0.2))
		if _near_human(k):
			Sfx.play("hit")
		var cam := camera_for(k)
		if cam:
			cam.add_trauma(0.6)
		if attacker in humans and k != attacker:
			attacker.add_nitro(10.0)
			attacker.say("HIT!", Color(1, 0.4, 0.2))
			if _voice_cd <= 0.0 and rng.randf() < 0.4:
				_voice_cd = 8.0
				_voice("target_destroyed")
	elif k in humans:
		Sfx.play("shield")


# ---------------------------------------------------------------- modes

func _tt_step(_delta: float) -> void:
	# Record the player and replay the best run's ghost, both at GHOST_HZ.
	if state != "racing" or player.finished:
		return
	# One sample per tick of the ghost clock, so sample i is at time i / GHOST_HZ.
	var step := 1.0 / SaveData.GHOST_HZ
	while float(_ghost_rec.size() / 4) * step <= race_time:
		var p := player.global_position
		_ghost_rec.append_array(PackedFloat32Array([p.x, p.y, p.z, player.yaw]))
	if _ghost and _ghost_play.size() >= 8:
		var f := race_time * SaveData.GHOST_HZ
		var i := int(f)
		var n := _ghost_play.size() / 4
		if i >= n - 1:
			_ghost.visible = false
		else:
			var a := i * 4
			var b := a + 4
			var t := f - i
			_ghost.global_position = Vector3(lerpf(_ghost_play[a], _ghost_play[b], t), lerpf(_ghost_play[a + 1], _ghost_play[b + 1], t), lerpf(_ghost_play[a + 2], _ghost_play[b + 2], t))
			_ghost.rotation = Vector3(0, lerp_angle(_ghost_play[a + 3], _ghost_play[b + 3], t), 0)


func _load_ghost() -> void:
	SaveData.ensure_loaded()
	var key := SaveData.track_key(track_index, mirror)
	if not SaveData.ghosts.has(key):
		return
	_ghost_play = SaveData.ghosts[key]
	var rec: Dictionary = SaveData.best.get(key, {})
	var ri := clampi(int(rec.get("racer", racer_index)), 0, GameData.RACERS.size() - 1)
	var g := Kart.new()
	g.setup(GameData.RACERS[ri].duplicate(), false)
	g.collision_layer = 0
	g.collision_mask = 0
	g.set_physics_process(false)
	g.process_mode = Node.PROCESS_MODE_DISABLED
	var ghost_m := Retro.transparent(Retro.unshaded(Color(0.6, 0.85, 1.0, 0.4)))
	for m in g.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = ghost_m
	for p in g.find_children("*", "CPUParticles3D", true, false):
		(p as CPUParticles3D).emitting = false
	for l in g.find_children("*", "Label3D", true, false):
		(l as Label3D).visible = false
	if g.blob:
		g.blob.visible = false
	# A plain holder moves; the kart inside stays frozen in its pose.
	_ghost = Node3D.new()
	_ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_ghost)
	_ghost.add_child(g)
	g.position = Vector3.ZERO
	g.rotation = Vector3.ZERO
	_ghost.global_position = Vector3(_ghost_play[0], _ghost_play[1], _ghost_play[2])


func _battle_step(delta: float) -> void:
	if state != "racing":
		return
	var was := battle_left
	battle_left = maxf(0.0, battle_left - delta)
	if was > 10.0 and battle_left <= 10.0:
		_voice("hurry_up")
	if battle_left <= 10.0 and int(battle_left + delta) != int(battle_left):
		Sfx.play("count")
		_center(str(int(ceil(battle_left))), Color(1, 0.5, 0.3))
	if battle_left <= 0.0:
		Sfx.play("finish")
		_voice("time_over", true)
		_center("TIME!", Color(1, 0.85, 0.2))
		_show_results()


func _demo_step(delta: float) -> void:
	_demo_t += delta
	_demo_cam_t += delta
	if _demo_cam_t > 8.0 and camera:
		_demo_cam_t = 0.0
		camera.target = karts[rng.randi() % karts.size()]
		camera.snap_to_target()
	if _demo_t > 45.0:
		exit_requested.emit("menu")


func _show_results() -> void:
	state = "results"
	results_shown = true
	var ordered: Array = []
	if mode == "battle":
		# Rank by score now: places were last sorted a frame ago.
		ordered = karts.duplicate()
		ordered.sort_custom(func(a: Kart, b: Kart) -> bool:
			if a.score != b.score:
				return a.score > b.score
			return kart_ri[a] < kart_ri[b])
	else:
		ordered = finish_order.duplicate()
		var rest: Array = []
		for k in karts:
			if not k.finished:
				rest.append(k)
		rest.sort_custom(func(a: Kart, b: Kart) -> bool: return a.total_progress > b.total_progress)
		for k: Kart in rest:
			# Estimate a finish time for racers still on track.
			var remaining: float = laps * track.length - k.total_progress
			k.finish_time = race_time + maxf(0.0, remaining) / (24.0 * cc_mult)
			ordered.append(k)
	result_order.clear()
	for k: Kart in ordered:
		result_order.append(int(kart_ri[k]))
	var gp_before: Dictionary = opts.get("gp_points", {})
	var rows: Array = []
	for i in ordered.size():
		var k: Kart = ordered[i]
		var ri: int = kart_ri[k]
		var row := {"place": i + 1, "name": k.racer_name, "short": k.racer["name"], "time": k.finish_time,
			"player": k in humans, "color": k.color, "ri": ri}
		if mode == "battle":
			row["score"] = k.score
		if mode == "gp":
			var pts: int = GameData.POINTS[i] if i < GameData.POINTS.size() else 0
			points_gained[ri] = pts
			row["points"] = pts
			row["total"] = int(gp_before.get(ri, 0)) + pts
		rows.append(row)
	if mode == "gp":
		rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if a["total"] != b["total"]:
				return a["total"] > b["total"]
			return a["place"] < b["place"])
	SaveData.ensure_loaded()
	SaveData.races += 1
	if player and ordered.find(player) == 0:
		SaveData.wins += 1
	for k in karts:
		k.frozen = true
		k.speed = 0.0
		k.velocity = Vector3.ZERO
	if player and mode in ["race", "gp", "tt"]:
		challenge_news = Challenges.evaluate(self, player, ordered.find(player) + 1)
	if mode == "tt":
		_tt_results()
		return
	_announce_challenges(null)
	if mode == "demo":
		exit_requested.emit("menu")
		return
	# The cup's last race crowns the cup standings, not the race.
	if mode == "gp" and bool(opts.get("gp_final", false)):
		var by_total: Array = []
		for r: Dictionary in rows:
			for k in karts:
				if int(kart_ri[k]) == int(r["ri"]):
					by_total.append(k)
		ordered = by_total
	if split_layer:
		split_layer.visible = false
	podium = Podium.new()
	podium.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	podium.position = Vector3(0, 400, 0)
	add_child(podium)
	podium.setup(self, ordered)
	podium.finished.connect(func() -> void:
		if hud:
			hud.show_results(rows))


func _tt_results() -> void:
	var key := SaveData.track_key(track_index, mirror)
	var best_lap := INF
	for t in player.lap_times:
		best_lap = minf(best_lap, t)
	var old: Dictionary = SaveData.best.get(key, {})
	tt_new_record = SaveData.record_time(key, player.finish_time, best_lap, racer_index, _ghost_rec)
	if tt_new_record:
		_voice("new_highscore")
	if hud:
		hud.show_tt_results(player.lap_times, player.finish_time, float(old.get("time", INF)), tt_new_record)
	if tt_new_record:
		Sfx.play("fanfare")
		var mc := MemCard.new("save")
		_announce_challenges(mc)
		add_child(mc)
	else:
		_announce_challenges(null)


## Shows finished challenges and anything they unlocked on a memory card save.
func _announce_challenges(mc: MemCard) -> void:
	var done: Array = challenge_news[0]
	if done.is_empty():
		return
	var own := mc == null
	if own:
		mc = MemCard.new("save")
	for t: String in done:
		mc.notes.append("STAR: %s" % t)
	for key: String in challenge_news[1]:
		mc.notes.append("%s unlocked" % SaveData.unlock_name(key))
	if player:
		_announce(player, "CHALLENGE COMPLETE!", Color(1.0, 0.85, 0.2))
	Sfx.play("fanfare")
	if own:
		add_child(mc)


func _unhandled_input(event: InputEvent) -> void:
	if mode == "demo":
		if event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
			get_viewport().set_input_as_handled()
			exit_requested.emit("menu")
		return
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
		elif event.is_action_pressed("next_track") and mode in ["race", "battle"]:
			exit_requested.emit("next")
		elif hud == null and (event.is_action_pressed("to_menu") or event.is_action_pressed("pause")):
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
	if name != "resume":
		get_tree().paused = false
	match name:
		"resume":
			_set_paused(false)
		"restart":
			exit_requested.emit("retry")
		"next":
			exit_requested.emit("next")
		"continue":
			exit_requested.emit("continue")
		"menu":
			exit_requested.emit("menu")


const MOODS := {"taunt": "happy", "hurt": "hurt", "happy": "happy", "angry": "angry",
	"boost": "excited", "win": "excited", "lose": "sad"}


func _on_spoke(k: Kart, text: String, kind: String) -> void:
	if not Settings.chatter:
		return
	var mood: String = MOODS.get(kind, "happy")
	var pitch := float(k.racer.get("pitch", 1.0))
	if k in humans:
		if hud and split_huds.is_empty():
			hud.speech(text, k.color)
		elif split_huds.size() > 0:
			k.show_bubble(text)
		Sfx.chatter(pitch, mood, 0.11)
		return
	var d := INF
	for h in humans:
		d = minf(d, k.global_position.distance_to(h.global_position))
	# One rival talks at a time, close enough to read, so balloons never pile up.
	var now := Time.get_ticks_msec()
	if d < 32.0 and now > _bubble_free_at:
		_bubble_free_at = now + 1900
		k.show_bubble(text)
	if d < 32.0:
		Sfx.chatter(pitch, mood, 0.09 * (1.0 - d / 40.0))

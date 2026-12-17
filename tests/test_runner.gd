# godot --headless --path . --fixed-fps 60 --script res://tests/test_runner.gd
extends SceneTree

var passed := 0
var failed := 0


func _initialize() -> void:
	GameInput.setup()
	# Never read or write the player's real settings file.
	Settings.path = "user://test_settings.cfg"
	Settings._loaded = true
	await process_frame
	for t: String in ["test_track_geometry", "test_item_weights", "test_characters", "test_drift_boost",
			"test_lap_logic", "test_settings_file", "test_menu_screens", "test_custom_kart", "test_intro"]:
		if await call(t) != true:
			failed += 1
			push_error("FAIL %s: did not finish" % t)
	for ti in GameData.TRACKS.size():
		if await test_ai_race(ti) != true:
			failed += 1
			push_error("FAIL ai race %d did not finish" % ti)
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("  ok   ", label)
	else:
		failed += 1
		push_error("FAIL " + label)
		print("  FAIL ", label)


func test_settings_file() -> bool:
	Settings.master = 30
	Settings.laps = 5
	Settings.chatter = false
	Settings.paint = 4
	Settings.number = 42
	Settings.save()
	Settings.master = 80
	Settings.laps = 3
	Settings.chatter = true
	Settings.paint = 0
	Settings.number = 7
	Settings.load_file()
	check(Settings.master == 30 and Settings.laps == 5 and not Settings.chatter, "settings survive a save and load")
	check(Settings.paint == 4 and Settings.number == 42, "kart customization survives a save and load")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	_reset_settings()
	return true


func _reset_settings() -> void:
	Settings.master = 80
	Settings.music = 70
	Settings.effects = 90
	Settings.laps = 3
	Settings.difficulty = 1
	Settings.chatter = true
	Settings.shake = true
	Settings.racer = 0
	Settings.track = 0
	Settings.paint = 0
	Settings.trim = 0
	Settings.number = 7


## Every menu screen opens with something focused (gamepad players are never stuck),
## stays inside the 854x480 canvas, and Back returns focus to where it was.
func test_menu_screens() -> bool:
	var menu := Menu.new()
	root.add_child(menu)
	await _frames(3)
	var screen := Rect2(Vector2(-1, -1), Vector2(856, 482))
	var opens := {"title": Callable(), "race": menu._open_race, "customize": menu._open_customize,
		"howto": menu._open_howto, "settings": menu._open_settings}
	for name: String in opens:
		if opens[name].is_valid():
			opens[name].call()
		await _frames(3)
		var top: Control = menu._stack.back()
		var f := root.gui_get_focus_owner()
		check(f != null and top.is_ancestor_of(f), "menu %s: something on the screen has focus" % name)
		var off := 0
		for n in top.find_children("*", "Control", true, false):
			var c := n as Control
			if c.is_visible_in_tree() and c.size.x > 0.0 and not screen.encloses(c.get_global_rect()):
				off += 1
				print("    off-screen: %s %s" % [c.get_class(), c.get_global_rect()])
		check(off == 0, "menu %s: everything fits on screen" % name)
		if name != "title":
			menu._pop()
			await _frames(2)
			var back := root.gui_get_focus_owner()
			check(back != null and menu._stack[0].is_ancestor_of(back), "menu %s: back returns focus to the title" % name)
	# Settings rows chain through both columns so a gamepad reaches all of them.
	var panel := SettingsPanel.new()
	root.add_child(panel)
	await _frames(2)
	var seen := {}
	var cur: Control = panel.rows[0]
	for i in panel.rows.size():
		seen[cur] = true
		cur = cur.get_node(cur.focus_neighbor_bottom)
	check(seen.size() == panel.rows.size(), "settings: down reaches every row (%d)" % seen.size())
	panel.free()
	menu.free()
	return true


func test_custom_kart() -> bool:
	Settings.paint = 2
	Settings.trim = 3
	Settings.number = 42
	var race := Race.new()
	root.add_child(race)
	race.setup(0, 3, {"laps": 1, "no_hud": true, "seed": 5})
	check(race.player.color == Settings.PAINTS[2][1], "your kart wears your paint")
	check(int(race.player.racer["number"]) == 42, "your kart carries your number")
	var rival: Kart = race.karts[0] if race.karts[0] != race.player else race.karts[1]
	check(rival.color == rival.racer["color"] and int(rival.racer["number"]) > 0, "rivals keep their own paint and number")
	race.free()
	_reset_settings()
	return true


## The intro cutscene plays every racer, hands over to the countdown, and can be skipped.
func test_intro() -> bool:
	var race := Race.new()
	root.add_child(race)
	race.setup(1, 0, {"laps": 1, "autopilot": true, "seed": 9})
	await _frames(2)
	var intro := race.intro
	check(intro != null and intro.shots.size() == race.karts.size(), "intro has a shot for every racer")
	check(intro != null and intro.shots.back()[0] == race.player, "your racer gets the last shot")
	var limit := int((intro.total + 1.0) * 60.0) if intro else 0
	var f := 0
	while race.state == "intro" and f < limit:
		await process_frame
		f += 1
	check(race.state == "countdown", "intro hands over to the countdown (%.1f s)" % (f / 60.0))
	check(race.camera.current, "the chase camera takes over after the intro")
	race.free()
	race = Race.new()
	root.add_child(race)
	race.setup(0, 0, {"laps": 1, "autopilot": true, "seed": 9})
	await _frames(30)
	race.intro.skip()
	await _frames(2)
	check(race.state == "countdown" and race.intro == null, "Enter skips the intro")
	race.free()
	return true


func test_track_geometry() -> bool:
	for ti in GameData.TRACKS.size():
		var tr := Track.new()
		root.add_child(tr)
		tr.build(GameData.TRACKS[ti])
		var name: String = GameData.TRACKS[ti]["name"]
		print(name, " length ", snappedf(tr.length, 0.1))
		check(tr.length > 700.0 and tr.length < 1400.0, "%s length sane" % name)
		var t := tr.tangent_at(200.0)
		var r := tr.right_at(200.0)
		check(absf(t.dot(r)) < 0.05, "%s right is perpendicular to tangent" % name)
		check(absf(tr.offset_of(tr.point_at(300.0)) - 300.0) < 1.0, "%s offset_of inverts point_at" % name)
		# The track must never pass close to itself (no overlaps of the drivable strip).
		var worst := INF
		var o := 0.0
		while o < tr.length:
			var p := tr.point_at(o)
			var o2 := o + 60.0
			while o2 < o + tr.length - 60.0:
				var d := Vector2(p.x, p.z).distance_to(Vector2(tr.point_at(o2).x, tr.point_at(o2).z))
				worst = minf(worst, d)
				o2 += 4.0
			o += 8.0
		print("  closest approach of separate sections: ", snappedf(worst, 0.1))
		check(worst > Track.EDGE * 2.0 + 2.0, "%s sections do not overlap" % name)
		tr.free()
	return true


func test_item_weights() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var first := {}
	var last := {}
	for i in 4000:
		var a := Items.roll(1, 8, rng)
		var b := Items.roll(8, 8, rng)
		first[a] = first.get(a, 0) + 1
		last[b] = last.get(b, 0) + 1
	check(not first.has("rush"), "leader never gets Rocket Rush")
	check(last.get("rush", 0) > 400, "last place gets Rocket Rush often")
	check(last.get("rocket", 0) > first.get("rocket", 0) * 2, "rockets favour trailing racers")
	check(first.get("trap", 0) > last.get("trap", 0) * 2, "traps favour the leader")
	return true


func test_characters() -> bool:
	var kinds := ["taunt", "hurt", "happy", "angry", "boost", "win", "lose"]
	var styles := {}
	for r: Dictionary in GameData.RACERS:
		var lines: Dictionary = r["lines"]
		var missing := kinds.filter(func(k: String) -> bool: return not lines.has(k) or (lines[k] as Array).is_empty())
		check(missing.is_empty(), "%s has lines for every reaction %s" % [r["name"], missing])
		styles[r["style"]] = true
	check(styles.size() == GameData.RACERS.size(), "every racer has a different look")
	var k := Kart.new()
	k.setup(GameData.RACERS[2], false)
	root.add_child(k)
	k.set_physics_process(false)
	var said: Array = []
	k.spoke.connect(func(_k: Kart, text: String, kind: String) -> void: said.append([text, kind]))
	k.react("hurt")
	check(k.rig.emotion == "dizzy", "getting hit makes the driver dizzy")
	check(said.size() == 1 and said[0][1] == "hurt", "the driver says a 'hurt' line")
	k.react("taunt")
	check(k.rig.emotion == "dizzy", "a taunt does not override being dizzy")
	check(said.size() == 1, "lines are rate-limited")
	for i in 90:
		k.rig.animate(1.0 / 60.0)
	check(k.rig.emotion == "idle", "emotions wear off")
	k.react("win")
	for i in 120:
		k.rig.animate(1.0 / 60.0)
	check(k.rig.emotion == "cheer" and k.rig.arm_l.rotation.x > 1.5, "winners keep cheering with arms up")
	k.free()
	return true


func _flat_test_world() -> Array:
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2000, 1, 2000)
	cs.shape = box
	cs.position = Vector3(0, -0.5, 0)
	floor_body.add_child(cs)
	world.add_child(floor_body)
	var k := Kart.new()
	k.setup(GameData.RACERS[0], false)
	world.add_child(k)
	k.teleport(Vector3(0, 0.2, 0), 0.0)
	k.frozen = false
	return [world, k]


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func test_drift_boost() -> bool:
	var w := _flat_test_world()
	var world: Node3D = w[0]
	var k: Kart = w[1]
	k.in_throttle = 1.0
	await _frames(150)
	print("  speed after 2.5 s: ", snappedf(k.speed, 0.1), " / ", snappedf(k.max_speed, 0.1))
	check(k.speed > k.max_speed * 0.9, "kart reaches near top speed in 2.5 s")
	check(k.is_on_floor(), "kart sits on the floor")
	# Hop-drift right, hold long enough for the top tier, release.
	k.in_steer = 1.0
	k.in_drift = true
	await _frames(4)
	check(k.drifting and k.drift_dir == 1, "pressing drift while steering starts a right drift")
	await _frames(int(Kart.DRIFT_TIERS[2] * 60.0 / 0.8) + 30)
	check(k.drift_tier == 2, "holding the drift reaches the third spark tier")
	k.in_drift = false
	k.in_steer = 0.0
	await _frames(2)
	check(not k.drifting, "releasing ends the drift")
	check(k.boost_time > 1.0 and k.boost_mult > 1.3, "ultra drift gives a long boost")
	await _frames(20)
	check(k.speed > k.max_speed * 1.05, "boost pushes past normal top speed")
	# A hit spins the kart out and a shield blocks one hit.
	k.shield_time = 5.0
	check(not k.spin_out(), "shield blocks a hit")
	check(k.spin_out() and k.spin_time > 0.0, "unshielded hit spins out")
	world.free()
	return true


func test_lap_logic() -> bool:
	var race := Race.new()
	root.add_child(race)
	race.setup(0, 0, {"laps": 2, "no_hud": true, "seed": 1})
	await process_frame
	var k := race.karts[0]
	var L := race.track.length
	# Simulate the kart moving along the line without physics.
	race.state = "test"
	for k2 in race.karts:
		k2.set_physics_process(false)
	var lap_before := k.raw_lap
	var o := L - 20.0
	while o < L + 10.0:
		k.global_position = race.track.point_at(o) + Vector3.UP * 0.5
		race._update_progress(k)
		o += 5.0
	check(k.raw_lap == lap_before + 1, "crossing the line from the grid starts lap 1")
	# Cutting straight back over the line must not count.
	k.global_position = race.track.point_at(L - 5.0) + Vector3.UP * 0.5
	race._update_progress(k)
	k.global_position = race.track.point_at(5.0) + Vector3.UP * 0.5
	race._update_progress(k)
	check(k.raw_lap == 1, "reversing over the line and back does not add a lap")
	# A full proper lap counts.
	o = 10.0
	while o < L + 10.0:
		k.global_position = race.track.point_at(o) + Vector3.UP * 0.5
		race._update_progress(k)
		o += 5.0
	check(k.raw_lap == 2, "a full lap through all sectors counts")
	check(absf(k.total_progress - (L + 10.0)) < 6.0, "total progress tracks laps")
	race.free()
	return true


func test_ai_race(ti: int) -> bool:
	var race := Race.new()
	root.add_child(race)
	race.setup(ti, 1, {"laps": 1, "autopilot": true, "no_hud": true, "seed": 7})
	var frames := 0
	while race.state != "results" and frames < 60 * 150:
		await physics_frame
		frames += 1
	var name: String = GameData.TRACKS[ti]["name"]
	var finishers := race.finish_order.size()
	var total_respawns := 0
	for k in race.karts:
		total_respawns += k.respawns
	var best := INF
	for k in race.finish_order:
		best = minf(best, k.finish_time)
	print("  %s: %d/%d finished, winner %.1f s, %d respawns, %.0f s simulated" % [name, finishers, race.karts.size(), best, total_respawns, frames / 60.0])
	check(race.state == "results", "%s: race reaches results" % name)
	check(finishers >= 6, "%s: most AI karts finish a lap" % name)
	check(best > 25.0 and best < 75.0, "%s: winning lap time is sane" % name)
	check(total_respawns <= 4, "%s: AI rarely needs respawning" % name)
	# Victory ceremony: the top three land on their steps and the ceremony ends.
	var pod := race.podium
	check(pod != null and pod.stage_karts.size() == 3, "%s: podium shows the top three" % name)
	if pod:
		var done_at := [-1.0]  # lambdas capture locals by value, so use an array
		pod.finished.connect(func() -> void: done_at[0] = pod.t)
		if ti == 1:
			pod.skip()  # what ENTER does mid-ceremony
		for f in (60 if ti == 1 else 60 * 9):
			await process_frame
		check(pod.done and done_at[0] > 6.0, "%s: podium ceremony finishes" % name)
		var landed := true
		for i in pod.stage_karts.size():
			landed = landed and absf(pod.stage_karts[i].position.y - Podium.STEP_H[i]) < 0.05
		check(landed, "%s: all three karts landed on their steps" % name)
		check(pod.stage_karts[0].rig.emotion == "cheer", "%s: the winner is cheering" % name)
		check(pod.player_place > 3 or pod.loser == null, "%s: off-podium player kart only when needed" % name)
	race.free()
	return true

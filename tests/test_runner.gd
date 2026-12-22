# godot --headless --path . --fixed-fps 60 --script res://tests/test_runner.gd
extends SceneTree

var passed := 0
var failed := 0


const TESTS := ["test_track_geometry", "test_mirror_and_hazards", "test_track_features", "test_announcer", "test_item_weights", "test_characters",
	"test_drift_boost", "test_drift_steering", "test_speed_classes", "test_pixelation_and_units", "test_lap_logic", "test_settings_file", "test_save_and_unlocks", "test_tagline", "test_menu_screens",
	"test_custom_kart", "test_intro", "test_new_items", "test_split_screen", "test_demo_and_attract",
	"test_time_trial", "test_battle", "test_grand_prix", "test_shortcut_lanes", "test_challenges",
	"test_terrain", "test_sound_bank", "test_hit_grace", "test_button_prompts", "test_projectile_trails", "test_screens_fit",
	"test_drift_corners", "test_kart_tangles", "test_wall_squeeze"]


## With no arguments this runs everything. tools/run_tests.sh runs the parts below side
## by side: "-- unit 0 3" is every third test, "-- ai 1" the 100cc races, "-- ai 3" 200cc.
func _initialize() -> void:
	GameInput.setup()
	var args := OS.get_cmdline_user_args()
	var tag := "_".join(args)
	# Never read or write the player's real settings file or memory card, and give every
	# part its own copy so they can run at the same time.
	Settings.path = "user://test_settings%s.cfg" % tag
	Settings._loaded = true
	SaveData.path = "user://test_memcard%s.cfg" % tag
	SaveData.reset()
	await process_frame
	var part := args[0] if args.size() > 0 else "all"
	if part in ["all", "unit"]:
		for i in TESTS.size():
			if part == "unit" and i % int(args[2]) != int(args[1]):
				continue
			if await call(TESTS[i]) != true:
				failed += 1
				push_error("FAIL %s: did not finish" % TESTS[i])
	# The fastest class has to stay drivable for the AI too.
	for cc in ([1, 3] if part == "all" else ([int(args[1])] if part == "ai" else [])):
		for ti in GameData.TRACKS.size():
			if await test_ai_race(ti, cc) != true:
				failed += 1
				push_error("FAIL ai race %d (class %d) did not finish" % [ti, cc])
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func test_terrain() -> bool:
	for ti in GameData.TRACKS.size():
		var tr := Track.new()
		root.add_child(tr)
		tr.build(GameData.TRACKS[ti], ti % 2 == 1)
		var over := 0
		var worst := 0.0
		for i in 160:
			var o := tr.length * i / 160.0
			for lat: float in [-Track.EDGE, 0.0, Track.EDGE]:
				var p := tr.point_at(o) + tr.right_at(o) * lat
				if tr.ground_y(p) > p.y - 0.15:
					over += 1
					worst = maxf(worst, tr.ground_y(p) - p.y)
		check(over == 0, "%s: the land never pokes through the road (%d spots, %.2f m)" % [tr.data["name"], over, worst])
		tr.free()
	return true


func test_sound_bank() -> bool:
	var names: Array = []
	for f in ResourceLoader.list_directory("res://audio/sfx"):
		names.append(f.get_basename())
	for want: String in ["land", "nitro", "pass", "boost", "bump", "select", "confirm", "firework"]:
		check(names.any(func(n: String) -> bool: return n.begins_with(want)), "sound exists: %s" % want)
	check(ResourceLoader.list_directory("res://audio/music").size() == 9, "nine tunes are packed")
	return true


func test_hit_grace() -> bool:
	var k := Kart.new()
	k.setup(GameData.RACERS[0], false)
	root.add_child(k)
	check(k.spin_out(), "a hit spins a kart out")
	check(not k.spin_out(), "a spinning kart cannot be hit again")
	k.spin_time = 0.0
	check(not k.spin_out(), "nor can one that has only just recovered")
	k.grace_time = 0.0
	check(k.spin_out(), "after that it can")
	k.free()
	return true


## Every sprite an effect asks for has to be a real one: an unknown name draws nothing.
func test_projectile_trails() -> bool:
	for path in ["rocket", "kart", "race", "trap", "podium", "track_features", "track_hazard"]:
		var src := FileAccess.get_file_as_string("res://scripts/%s.gd" % path)
		var bad := src.contains("\"flame\"") or src.contains("\"smoke\"")
		check(not bad, "%s only uses sprites that exist" % path)
	for kind in ["puff", "fire", "spark"]:
		check(Fx.texture(kind).get_image().get_used_rect().size.x > 4, "the %s sprite is not blank" % kind)
	return true


## No menu card may run off the 854x480 screen, and the nameplate hides behind wide ones.
func test_screens_fit() -> bool:
	var menu := Menu.new()
	root.add_child(menu)
	await process_frame
	for mode: String in ["race", "gp", "tt", "battle", "2p"]:
		menu._push(menu._setup_screen(mode))
		await process_frame
		await process_frame
		var card := (menu._stack.back() as Control).get_child(0) as Control
		var r := card.get_global_rect()
		check(r.position.y >= 0.0 and r.end.y <= 480.0 and r.end.x <= 854.0, "%s setup card fits the screen (bottom at %d)" % [mode, r.end.y])
		check(menu._plate.visible, "%s setup keeps the nameplate" % mode)
		menu._pop()
		await process_frame
	menu.queue_free()
	await process_frame
	return true


class Parked extends RefCounted:
	var skill := 1.0

	func update(_delta: float, _race: Race) -> void:
		pass


func _lone_race(ti: int, cc: int, keep: int) -> Race:
	var race := Race.new()
	root.add_child(race)
	race.setup(ti, 0, {"laps": 9, "seed": 5, "skip_countdown": true, "skip_intro": true, "no_hud": true, "cc": cc})
	# Everyone past the first few sits out, far away.
	var idle := Parked.new()
	var n := 1
	for i in race.karts.size():
		var k := race.karts[i]
		if k == race.player:
			continue
		if n < keep:
			n += 1
			continue
		race.drivers[k] = idle
		k.set_physics_process(false)
		k.position = Vector3(5000 + i * 50, 300, 5000)
	return race


func _place(race: Race, k: Kart, o: float, lat: float, turn: float, speed: float) -> void:
	var t := race.track.tangent_at(o)
	k.teleport(race.track.point_at(o) + race.track.right_at(o) * lat + Vector3.UP * 0.3, atan2(-t.x, -t.z) + turn)
	k.frozen = false
	k.track_offset = race.track.wrap_off(o)
	k.lateral = lat
	k.speed = speed
	k.spin_time = 0.0
	k.stall_time = 0.0


## Someone on a keyboard can drift round the corners without ending up in the wall.
func test_drift_corners() -> bool:
	for run: Array in [[1, false, 0.1], [1, true, 0.2], [3, false, 0.15]]:
		var drifts := 0
		var crashes := 0
		for ti: int in [0, 1, 3, 5]:
			var race := _lone_race(ti, run[0], 1)
			_place(race, race.player, 8.0, 0.0, 0.0, 0.0)
			var d := KeyDriver.new(race.player, race.track, run[1])
			race.drivers[race.player] = d
			await _frames(60 * 18)
			drifts += d.drifts
			crashes += d.crashes
			race.free()
		check(drifts >= 12 and crashes <= drifts * float(run[2]), "%s keyboard drifts at %s stay out of the wall (%d of %d hit one)" % ["clumsy" if run[1] else "normal", Settings.CLASSES[run[0]], crashes, drifts])
	return true


## Karts thrown together at odd angles, often by a wall, always get going again and never
## end up inside one another.
func test_kart_tangles() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var worst := 0.0
	var merged := 0
	var outside := 0
	for ti: int in [0, 3]:
		var race := _lone_race(ti, 1, 4)
		var p := race.player
		race.drivers[p] = KeyDriver.new(p, race.track)
		var ks: Array[Kart] = [p]
		for k in race.karts:
			if k != p and k.is_physics_processing():
				ks.append(k)
		for trial in 10:
			var o := rng.randf() * race.track.length
			var side := signf(rng.randf() - 0.5)
			for i in ks.size():
				var lat := side * rng.randf_range(8.0, 13.2) if trial % 2 == 0 else rng.randf_range(-6.0, 6.0)
				_place(race, ks[i], o + rng.randf_range(-3.0, 3.0) - i * 2.5, lat, rng.randf_range(-1.3, 1.3), rng.randf_range(10.0, 30.0))
			var stuck := 0.0
			var prev := p.global_position
			for f in 200:
				await physics_frame
				var moved := Vector2(p.global_position.x - prev.x, p.global_position.z - prev.z).length() * 60.0
				prev = p.global_position
				if f < 45:
					continue
				if moved < 4.0 and p.spin_time <= 0.0:
					stuck += 1.0 / 60.0
				for k in ks:
					var rel := k.global_position - p.global_position
					if k != p and absf(rel.y) < 1.0 and Vector2(rel.x, rel.z).length() < 1.4:
						merged += 1
				if absf(p.lateral) > Track.EDGE + 0.1 and not p.on_shortcut:
					outside += 1
			worst = maxf(worst, stuck)
		race.free()
	check(worst < 1.0, "nobody stays stuck after a tangle (worst %.2f s)" % worst)
	check(merged <= 6, "karts never sit inside each other (%d frames)" % merged)
	check(outside == 0, "nobody is pushed through a wall (%d frames)" % outside)
	return true


## A rival leaning on you against the wall cannot push you into it or stop you.
func test_wall_squeeze() -> bool:
	var race := _lone_race(0, 1, 2)
	var a := race.player
	var b: Kart = null
	for k in race.karts:
		if k != a and k.is_physics_processing():
			b = k
	race.drivers[a] = KeyDriver.new(a, race.track)
	race.drivers[b] = KeyDriver.new(b, race.track)
	_place(race, a, 40.0, 13.2, 0.0, 26.0)
	_place(race, b, 40.0, 10.5, -0.5, 28.0)
	var out := 0.0
	var slowest := 99.0
	for f in 90:
		await physics_frame
		out = maxf(out, absf(a.lateral) - Track.EDGE)
		slowest = minf(slowest, a.speed)
	check(out <= 0.05, "squeezed against the wall you stay on your side of it (%.2f m)" % out)
	check(slowest > 10.0, "and keep moving (slowest %.0f m/s)" % slowest)
	race.free()
	return true


func test_button_prompts() -> bool:
	var pad := InputEventJoypadButton.new()
	GameInput.note_device(pad)
	check(GameInput.prompt("item") == "B" and GameInput.prompt("Esc") == "B", "prompts show gamepad buttons after a gamepad press")
	GameInput.note_device(InputEventKey.new())
	check(GameInput.prompt("item") == "E" and GameInput.prompt("Esc") == "Esc", "and keys after a key press")
	return true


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
	Settings.units = 0
	Settings.pixelation = 50
	Settings.speed_class = 1


## True when a parent clips this control, like the tagline ticker's long text strip.
func _clipped(c: Control) -> bool:
	var p := c.get_parent()
	while p is Control:
		if (p as Control).clip_contents:
			return true
		p = p.get_parent()
	return false


## The title tagline never wraps and never gets cut off: short lines type out and hold,
## long ones roll left until their last character is inside the strip, then move on.
func test_tagline() -> bool:
	var tl := Tagline.new(346.0)
	root.add_child(tl)
	await _frames(2)
	var longest := 0
	var longest_w := 0.0
	var count := Tagline.TIPS.size() + Tagline.JOKES.size() + GameData.RACERS.size()
	for i in count:
		tl.show_line(i)
		if tl._text_w > longest_w:
			longest_w = tl._text_w
			longest = i
	check(longest_w > tl._view_w() * 1.5, "tagline: some lines are much longer than the strip (%.0f vs %.0f px)" % [longest_w, tl._view_w()])
	check(tl._clip.clip_contents and tl._text.autowrap_mode == TextServer.AUTOWRAP_OFF, "tagline: one line, clipped, never wraps")
	check(tl.size.y <= 26.0, "tagline: strip stays one line tall (%.0f px)" % tl.size.y)
	# Play the longest line through and watch it roll to its end.
	tl.set_process(false)
	tl.show_line(longest)
	var text := tl.current_text()
	var phases := {}
	var end_in_view := false
	var sim := 0.0
	while tl.current_text() == text and sim < 60.0:
		tl._process(1.0 / 60.0)
		sim += 1.0 / 60.0
		phases[tl._phase] = true
		if tl._phase == Tagline.END:
			end_in_view = tl._text.position.x + tl._text_w <= tl._view_w() + 1.0
	check(phases.has(Tagline.READING) and phases.has(Tagline.ROLLING) and phases.has(Tagline.END), "tagline: long line pauses, rolls and holds its end")
	check(end_in_view, "tagline: the last character of a long line reaches the strip")
	check(tl.current_text() != text and sim < 40.0, "tagline: long line moves on afterwards (%.1f s)" % sim)
	# A short line never rolls.
	tl.show_line(Tagline.TIPS.size())   # "Brakes sold separately."
	phases.clear()
	text = tl.current_text()
	sim = 0.0
	while tl.current_text() == text and sim < 30.0:
		tl._process(1.0 / 60.0)
		sim += 1.0 / 60.0
		phases[tl._phase] = true
	check(phases.has(Tagline.HOLDING) and not phases.has(Tagline.ROLLING), "tagline: short line types out and holds without rolling")
	tl.queue_free()
	await _frames(1)
	return true


## Every menu screen opens with something focused (gamepad players are never stuck),
## stays inside the 854x480 canvas, and Back returns focus to where it was.
func test_menu_screens() -> bool:
	var menu := Menu.new()
	root.add_child(menu)
	await _frames(3)
	var screen := Rect2(Vector2(-1, -1), Vector2(856, 482))
	var opens := {"title": Callable(), "modes": menu._open_modes, "customize": menu._open_customize,
		"howto": menu._open_howto, "settings": menu._open_settings, "records": menu._open_records,
		"challenges": menu._open_challenges}
	for m: Array in Menu.MODES:
		var key: String = m[0]
		opens["setup " + key] = func() -> void: menu._push(menu._setup_screen(key))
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
			if c.is_visible_in_tree() and c.size.x > 0.0 and not _clipped(c) and not screen.encloses(c.get_global_rect()):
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


## Drifting steers like a classic kart racer: steering out of the drift widens the arc,
## steering into it tightens it, the kart keeps its speed, and a drift can start after
## the hop as long as drift is held and you steer.
func test_drift_steering() -> bool:
	var w := _flat_test_world()
	var world: Node3D = w[0]
	var k: Kart = w[1]
	k.in_throttle = 1.0
	await _frames(150)
	var top := k.speed
	# Hop with no steering, then steer half a second later: the drift still starts.
	k.in_drift = true
	k.in_steer = 0.0
	await _frames(30)
	check(not k.drifting, "a hop without steering is not a drift yet")
	k.in_steer = 1.0
	await _frames(3)
	check(k.drifting and k.drift_dir == 1, "steering while still holding drift starts it after the hop")
	# Compare turn rates: into the drift, neutral, and out of it.
	var rates := {}
	for s: float in [1.0, 0.0, -1.0]:
		k.in_steer = s
		await _frames(10)
		var y0 := k.yaw
		await _frames(30)
		rates[s] = absf(angle_difference(y0, k.yaw)) / 0.5
	print("  drift turn rates  in %.2f  neutral %.2f  out %.2f rad/s" % [rates[1.0], rates[0.0], rates[-1.0]])
	check(rates[1.0] > rates[0.0] and rates[0.0] > rates[-1.0], "steering into the drift tightens it, out of it widens it")
	check(rates[-1.0] < k.turn_rate * 0.35, "steering out gives a wide, nearly straight arc")
	check(k.drifting, "the drift holds through all of that")
	check(k.speed > top * 0.95, "drifting keeps nearly full speed (%.1f of %.1f)" % [k.speed, top])
	k.in_drift = false
	k.in_steer = 0.0
	await _frames(2)
	check(k.boost_time > 0.0, "a long drift releases into a boost")
	world.free()
	return true


## Engine classes: each one is faster, a class change never compounds, Time Trial is
## always 150cc, and rockets keep up with the karts.
func test_speed_classes() -> bool:
	var k := Kart.new()
	k.setup(GameData.RACERS[0].duplicate(), false)
	var base_speed := k.max_speed
	var last := 0.0
	var faster := true
	for i in Settings.CLASSES.size():
		k.set_speed_class(Settings.CLASS_SPEED[i])
		faster = faster and k.max_speed > last
		last = k.max_speed
	check(faster, "every class is faster than the one before")
	k.set_speed_class(Settings.CLASS_SPEED[3])
	k.set_speed_class(Settings.CLASS_SPEED[3])
	check(is_equal_approx(k.max_speed, base_speed * Settings.CLASS_SPEED[3]), "applying a class twice does not stack")
	k.set_speed_class(1.0)
	check(is_equal_approx(k.max_speed, base_speed), "50cc is the original pace")
	k.free()
	var race := Race.new()
	root.add_child(race)
	race.setup(0, 0, {"mode": "tt", "cc": 0, "no_hud": true, "seed": 1})
	await process_frame
	check(race.speed_class == Settings.TT_CLASS, "Time Trial always runs %s" % Settings.CLASSES[Settings.TT_CLASS])
	race.free()
	race = Race.new()
	root.add_child(race)
	race.setup(0, 0, {"cc": 3, "no_hud": true, "seed": 1})
	await process_frame
	check(is_equal_approx(race.player.class_mult, Settings.CLASS_SPEED[3]), "the race applies the chosen class to every kart")
	var r := Rocket.new()
	race.add_child(r)
	r.launch(race, race.player, race.karts[0])
	check(r.speed > 58.0 * 1.6, "rockets fly faster in faster classes")
	race.free()
	await process_frame
	return true


## The pixelation slider maps 50% to the standard look and 0% to no filter; speed
## readouts follow the chosen units; both survive a save and load.
func test_pixelation_and_units() -> bool:
	var mid: Array = Settings.pixel_look(50)
	check(mid[0] == Vector2(512, 288) and is_equal_approx(mid[1], 40.0) and is_equal_approx(mid[2], 0.8), "pixelation 50% is the standard 512x288 look")
	var lo: Array = Settings.pixel_look(0)
	var hi: Array = Settings.pixel_look(100)
	check(lo[0] == Vector2(854, 480) and is_equal_approx(lo[2], 0.0), "pixelation 0% leaves the image alone")
	check(hi[0].y < mid[0].y and hi[1] < mid[1], "pixelation 100% is chunkier than 50%")
	Settings.units = 0
	check(Settings.speed_readout(100.0 / 3.6) == 100 and Settings.speed_unit() == "KM/H", "metric shows km/h")
	Settings.units = 1
	check(Settings.speed_readout(100.0 / 3.6) == 62 and Settings.speed_unit() == "MPH", "imperial shows mph")
	Settings.pixelation = 70
	Settings.speed_class = 3
	Settings.save()
	Settings.units = 0
	Settings.pixelation = 50
	Settings.speed_class = 1
	Settings.load_file()
	check(Settings.units == 1 and Settings.pixelation == 70 and Settings.speed_class == 3, "units, pixelation and class survive a save and load")
	# Saves from before the slider map Off / Soft / Crunchy onto it.
	var cfg := ConfigFile.new()
	cfg.set_value("display", "retro_look", 1)
	cfg.save(Settings.path)
	Settings.load_file()
	check(Settings.pixelation == 20, "an old Soft retro look becomes 20% pixelation")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	_reset_settings()
	return true

## Every race track has a shortcut that leaves the road through a gap in the wall,
## clearly runs outside it, is shorter than the road, and that AI karts can drive lap
## after lap without getting stuck or losing their lap count.
func test_shortcut_lanes() -> bool:
	for ti in GameData.TRACKS.size():
		var name: String = GameData.TRACKS[ti]["name"]
		var tr := Track.new()
		tr.build(GameData.TRACKS[ti])
		check(tr.shortcuts.size() == 1, "%s has a shortcut" % name)
		var s: Dictionary = tr.shortcuts[0]
		var c: Curve3D = s["curve"]
		check(float(s["length"]) < float(s["o1"]) - float(s["o0"]), "%s: the %s is shorter than the road" % [name, s["name"]])
		var far := 0.0
		for i in 21:
			far = maxf(far, tr.dist_to_track(c.sample_baked(c.get_baked_length() * i / 20.0)))
		check(far > Track.EDGE + Track.SC_HALF + 2.0, "%s: the lane really leaves the road (%.0f m out)" % [name, far])
		var gaps := 0
		var n := int(ceil(tr.length / Track.STEP))
		for i in n:
			var o := tr.length * i / n
			if tr._wall_cut(tr.point_at(o) + tr.right_at(o) * float(s["side"]) * Track.EDGE):
				gaps += 1
		check(gaps >= 6, "%s: the wall opens at the fork and the merge (%d posts)" % [name, gaps])
		check(not tr.shortcut_at(c.sample_baked(c.get_baked_length() * 0.5)).is_empty(), "%s: the lane middle counts as the shortcut" % name)
		tr.free()
	# Three laps with two karts forced through and the rest on the road: nobody gets
	# stuck and every shortcut lap is counted.
	for ti in [0, 5]:
		var race := Race.new()
		root.add_child(race)
		race.setup(ti, 0, {"laps": 3, "autopilot": true, "no_hud": true, "seed": 7, "cc": 2})
		var forced: Array[Kart] = [race.karts[0], race.karts[4]]
		for k in race.karts:
			(race.drivers[k] as AIDriver).force_shortcut = 1 if k in forced else 0
		var frames := 0
		while race.state != "results" and frames < 60 * 150:
			await physics_frame
			frames += 1
		var resp := 0
		var cut_laps := 0
		for k in race.karts:
			resp += k.respawns
		for k in forced:
			cut_laps += k.shortcut_laps
		var name: String = GameData.TRACKS[ti]["name"]
		print("  %s, 3 laps with two karts cutting: %d/8 finished, %d of 6 shortcut laps, %d respawns" % [name, race.finish_order.size(), cut_laps, resp])
		check(race.finish_order.size() == 8, "%s: every kart finishes cutting through the shortcut" % name)
		check(cut_laps == 6, "%s: every shortcut lap is counted" % name)
		check(resp <= 1, "%s: nobody gets stuck in the lane" % name)
		race.free()
		await process_frame
	# Flat out with nitro into the Funhouse lane: nobody is thrown over its low rails.
	var fast := Race.new()
	root.add_child(fast)
	fast.setup(5, 0, {"laps": 9, "autopilot": true, "no_hud": true, "seed": 7, "cc": 3, "skip_countdown": true, "skip_intro": true})
	for k in fast.karts:
		(fast.drivers[k] as AIDriver).force_shortcut = 1
	await _frames(60 * 40)
	var thrown := 0
	var cuts := 0
	for k in fast.karts:
		thrown += k.respawns
		cuts += k.shortcut_laps
	check(cuts >= 10 and thrown <= 2, "200cc nitro into a shortcut keeps you in it (%d cuts, %d resets)" % [cuts, thrown])
	fast.free()
	return true


## Challenge rules, stars on the memory card and what stars unlock.
func test_challenges() -> bool:
	check(Challenges.count() == 18 and Challenges.LIST.size() == GameData.TRACKS.size(), "three challenges on every track")
	SaveData.reset()
	var race := Race.new()
	root.add_child(race)
	race.setup(0, 0, {"laps": 3, "no_hud": true, "seed": 1, "cc": 2})
	await process_frame
	var k := race.player
	check(not Challenges.met(["drift", 3.0, ""], k, 1, race), "no drift, no drift star")
	k.best_drift = 3.2
	check(Challenges.met(["drift", 3.0, ""], k, 6, race), "a 3 second drift counts in any place")
	check(Challenges.met(["win", 2, ""], k, 1, race) and not Challenges.met(["win", 3, ""], k, 1, race), "win at a class counts only at that class or faster")
	k.items_used = 1
	check(not Challenges.met(["no_items", 0, ""], k, 1, race), "using an item spoils the no-items win")
	k.shortcut_laps = 2
	check(not Challenges.met(["shortcut", 0, ""], k, 2, race), "missing the shortcut on one lap fails it")
	k.shortcut_laps = 3
	check(Challenges.met(["shortcut", 0, ""], k, 3, race) and not Challenges.met(["shortcut", 0, ""], k, 4, race), "shortcut every lap needs a top 3")
	k.times_hit = 1
	check(not Challenges.met(["clean", 0, ""], k, 1, race), "a spin-out spoils the clean race")
	race.laps = 2
	check(not Challenges.met(["drift", 3.0, ""], k, 1, race), "races under 3 laps do not count")
	race.laps = 3
	k.lap_times = [21.0, 18.9]
	check(not Challenges.met(["tt_lap", 19.0, ""], k, 1, race), "lap goals only count in Time Trial")
	race.mode = "tt"
	check(Challenges.met(["tt_lap", 19.0, ""], k, 1, race), "a Time Trial lap under the target counts")
	race.mode = "race"
	race.speed_class = 1
	var res := Challenges.evaluate(race, k, 1)
	check((res[0] as Array).size() == 2 and SaveData.stars.size() == 2, "a race can earn several stars at once")
	check((res[1] as Array).is_empty() and not SaveData.is_unlocked("paint_ruby"), "two stars unlock nothing yet")
	check((Challenges.evaluate(race, k, 1)[0] as Array).is_empty(), "a star is only earned once")
	SaveData.stars.append("1_0")
	race.track_index = 1
	k.tricks = 3
	res = Challenges.evaluate(race, k, 1)
	check("paint_ruby" in res[1], "the third star unlocks Ruby Flake paint")
	check(Challenges.stars_on(0) == 2 and Challenges.stars_on(1) == 1 + int(SaveData.has_star("1_1")) + int(SaveData.has_star("1_2")), "stars are counted per track")
	for t in 6:
		for i in 3:
			if not SaveData.has_star(Challenges.key(t, i)):
				SaveData.stars.append(Challenges.key(t, i))
	SaveData.stars.erase("5_2")
	race.track_index = 5
	race.speed_class = 2
	k.items_used = 0
	res = Challenges.evaluate(race, k, 1)
	check(SaveData.is_unlocked("racer_gus") and "paint_star" in res[1], "all 18 stars unlock Superstar paint, and Gus along the way")
	SaveData.save()
	SaveData.reset()
	SaveData.load_file()
	check(SaveData.stars.size() == 18, "stars survive a save and load")
	var gus := -1
	for i in GameData.RACERS.size():
		if GameData.RACERS[i]["name"] == "Gus":
			gus = i
	check(gus >= GameData.GRID_RACERS and GameData.RACERS[gus]["locked"] == "racer_gus", "Gus is a hidden racer")
	race.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveData.path))
	SaveData.reset()
	await process_frame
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


func test_ai_race(ti: int, cc := 1) -> bool:
	var race := Race.new()
	root.add_child(race)
	race.setup(ti, 1, {"laps": 1, "autopilot": true, "no_hud": true, "seed": 7, "cc": cc})
	var frames := 0
	while race.state != "results" and frames < 60 * 150:
		await physics_frame
		frames += 1
	var name: String = "%s %s" % [GameData.TRACKS[ti]["name"], Settings.CLASSES[cc]] if cc != 1 else String(GameData.TRACKS[ti]["name"])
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
	check(best > 12.0 and best < 75.0, "%s: winning lap time is sane" % name)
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


# ---------------------------------------------------------------- expansion

func test_track_features() -> bool:
	# Every track has its own set pieces, and they differ from track to track.
	var seen := {}
	for i in GameData.TRACKS.size():
		var td: Dictionary = GameData.TRACKS[i]
		var kinds: Array = []
		for f: Array in td.get("features", []):
			kinds.append(String(f[0]) + ("/" + String(f[3]) if f[0] == "tunnel" else ""))
		check(kinds.size() >= 3, "%s has at least 3 set pieces" % td["name"])
		var key := ",".join(PackedStringArray(kinds))
		check(not seen.has(key), "%s set pieces are not a copy of another track's" % td["name"])
		seen[key] = true
	var frost := Track.new()
	root.add_child(frost)
	frost.build(GameData.TRACKS[2])
	var ice: Array = frost.patches[0]
	check(frost.surface_at(float(ice[0]) + 5.0, 0.0) == "ice" and frost.surface_at(float(ice[0]) - 30.0, 0.0) == "", "ice patches only cover their stretch")
	frost.free()
	var mirrored := Track.new()
	root.add_child(mirrored)
	mirrored.build(GameData.TRACKS[2], true)
	var half: Array = mirrored.patches[1]
	check(float(half[2]) >= 0.0 and float(half[3]) > float(half[2]), "a half-road patch moves to the other side in mirror mode")
	mirrored.free()
	var candy := Track.new()
	root.add_child(candy)
	candy.build(GameData.TRACKS[3])
	check(candy.bumpers.size() > 5, "Candy Canyon has gumdrop bumpers, on the road and in Gumdrop Alley")
	check(candy.surface_at(float(candy.patches[0][0]) + 4.0, 3.0) == "caramel", "Candy Canyon has a caramel patch")
	candy.free()
	var neon := Track.new()
	root.add_child(neon)
	neon.build(GameData.TRACKS[4])
	check(neon.rings.size() == 3 and neon.spinners.size() >= 1, "Neon Overdrive has boost arches and a moving blimp")
	neon.free()
	# Surfaces change how a kart drives.
	var race := Race.new()
	root.add_child(race)
	race.setup(2, 0, {"laps": 1, "autopilot": true, "seed": 1, "skip_countdown": true, "skip_intro": true})
	var k: Kart = race.player
	k.track_offset = float(race.track.patches[0][0]) + 5.0
	k.lateral = 0.0
	race._update_surface(k)
	check(String(k.get_meta("surface", "")) == "ice", "karts notice when they are on ice")
	race.free()
	var race2 := Race.new()
	root.add_child(race2)
	race2.setup(3, 0, {"laps": 1, "autopilot": true, "seed": 1, "skip_countdown": true, "skip_intro": true})
	var k2: Kart = race2.player
	var b: Array = race2.track.bumpers[0]
	k2.global_position = (b[0] as Vector3) + Vector3(0.5, 0.0, 0.0)
	k2.speed = 20.0
	race2._bumpers_and_rings(k2)
	var flat := k2.global_position - (b[0] as Vector3)
	flat.y = 0.0
	check(flat.length() > float(b[1]), "gumdrops push karts out of them")
	k2.track_offset = float(race2.track.patches[0][0]) + 4.0
	k2.lateral = 3.0
	race2._update_surface(k2)
	check(k2.surface_mult < 0.8, "caramel slows karts down")
	race2.free()
	return true


func test_announcer() -> bool:
	for voice in ["male", "female"]:
		var missing := 0
		for line: String in Voice.LINES:
			if not ResourceLoader.exists(Voice.path_for(voice, line)) or load(Voice.path_for(voice, line)) == null:
				missing += 1
		check(missing == 0, "every announcer line loads for the %s voice" % voice)
	var keep := Settings.announcer
	Settings.announcer = 2
	check(Voice.voice_name() == "", "announcer can be switched off")
	Settings.announcer = 1
	check(Voice.voice_name() == "female", "female announcer can be picked")
	Settings.announcer = 0
	Voice.say("ready")
	await process_frame
	await process_frame
	var v := root.get_node_or_null("Voice") as Voice
	check(v != null, "the announcer adds itself when first used")
	var i := AudioServer.get_bus_index(Voice.BUS)
	var kinds := []
	if i >= 0:
		for e in AudioServer.get_bus_effect_count(i):
			kinds.append(AudioServer.get_bus_effect(i, e).get_class())
	check("AudioEffectPitchShift" in kinds and "AudioEffectDelay" in kinds and "AudioEffectReverb" in kinds, "announcer bus is pitched down with echo and hall reverb")
	# Settings remember the choice.
	var old_path := Settings.path
	Settings.path = "user://test_settings_voice.cfg"
	Settings.announcer = 1
	Settings.save()
	Settings.announcer = 0
	Settings.load_file()
	check(Settings.announcer == 1, "announcer choice is saved")
	Settings.path = old_path
	# A Grand Prix race opens with "Round N" before the countdown.
	Settings.announcer = 0
	if v:
		v._queue.clear()
	var race := Race.new()
	root.add_child(race)
	race.setup(0, 0, {"mode": "gp", "gp_race": 2, "gp_races": 3, "laps": 1, "autopilot": true, "seed": 1, "skip_intro": true})
	race._begin_countdown()
	if v:
		check(v._queue.slice(0, 2) == ["round", "2"] or (v._queue.size() >= 1 and v._queue[0] == "2"), "Grand Prix races start with Round N")
	check(race.timer > 4.0, "the countdown waits for Round N to finish")
	race.free()
	Settings.announcer = keep
	return true


func test_mirror_and_hazards() -> bool:
	var tr := Track.new()
	root.add_child(tr)
	tr.build(GameData.TRACKS[0], true)
	var p: Vector3 = GameData.TRACKS[0]["points"][2]
	check(tr.curve.get_point_position(2).is_equal_approx(Vector3(-p.x, p.y, p.z)), "mirror mode flips the layout")
	var ok := true
	for pad in tr.pads:
		ok = ok and float(pad[1]) <= float(pad[2])
	check(ok and tr.ramp[1] <= tr.ramp[2], "mirrored pads and ramp keep their extents in order")
	tr.free()
	# Candy Canyon's belts push sideways; Frostbite's snowballs and Neon's train hit.
	var candy := Track.new()
	root.add_child(candy)
	candy.build(GameData.TRACKS[3])
	var belt: Array = candy.conveyors[0]
	check(absf(candy.conveyor_push(float(belt[0]) + 5.0, 0.0)) > 1.0 and candy.conveyor_push(float(belt[0]) - 20.0, 0.0) == 0.0, "conveyor belts push only on the belt")
	candy.free()
	for spec: Array in [[2, "snowball", 1.3, 4.0], [4, "train", 2.2 + 1.5, 1.0]]:
		var t2 := Track.new()
		root.add_child(t2)
		t2.build(GameData.TRACKS[spec[0]])
		var hz: TrackHazard = null
		for h in t2.hazard_nodes:
			if h.kind == spec[1]:
				hz = h
		check(hz != null, "%s has a %s" % [GameData.TRACKS[spec[0]]["name"], spec[1]])
		if hz:
			var k := Kart.new()
			k.setup(GameData.RACERS[0], false)
			root.add_child(k)
			k.set_physics_process(false)
			hz.t = spec[2]
			hz._update(0.0)
			k.global_position = hz.global_position + Vector3(0, -1.5 if spec[1] == "snowball" else 0.3, 0)
			check(hz.hits(k), "%s hits a kart in its path" % spec[1])
			hz.t = spec[3] if spec[1] == "snowball" else 0.5
			hz._update(0.0)
			check(not hz.hits(k), "%s is harmless when away" % spec[1])
			k.free()
		t2.free()
	return true


func test_save_and_unlocks() -> bool:
	SaveData.reset()
	check(not SaveData.is_unlocked("racer_krank"), "King Krank starts locked")
	var fresh := SaveData.record_cup(0, 2)
	check(fresh == ["racer_krank"], "silver in the Rocket Cup unlocks King Krank")
	fresh = SaveData.record_cup(1, 1)
	check("racer_pixel" in fresh and "cup_allstar" in fresh and "mirror" in fresh and "paint_gold" in fresh, "both cups unlock the rest: %s" % [fresh])
	check(SaveData.record_cup(0, 3).is_empty() and int(SaveData.trophies[0]) == 2, "a worse finish keeps the better trophy")
	var g := PackedFloat32Array([1, 2, 3, 0.5])
	check(SaveData.record_time("0", 100.0, 33.0, 2, g), "first time is a record")
	check(not SaveData.record_time("0", 101.0, 31.0, 2, PackedFloat32Array()), "a slower run is not")
	check(float(SaveData.best["0"]["lap"]) == 31.0, "but its faster lap still counts")
	SaveData.save()
	SaveData.reset()
	SaveData.load_file()
	check(SaveData.is_unlocked("mirror") and int(SaveData.trophies[1]) == 1 and (SaveData.ghosts["0"] as PackedFloat32Array).size() == 4, "the memory card survives a save and load")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveData.path))
	SaveData.reset()
	return true


## Five items in one place: each one reaches who it should.
func test_new_items() -> bool:
	var race := Race.new()
	root.add_child(race)
	race.setup(0, 0, {"laps": 1, "no_hud": true, "seed": 4, "skip_countdown": true})
	await _frames(2)
	race.state = "test"
	var p := race.player
	var order := race.karts.duplicate()
	order.erase(p)
	order.append(p)
	for i in order.size():
		order[i].place = i + 1
	for kind in ["shrink", "ink"]:
		p.item = kind
		race.use_item(p)
	var all_hit := true
	for k in race.karts:
		if k != p:
			all_hit = all_hit and k.shrink_time > 0.0 and k.ink_time > 0.0
	check(all_hit and p.shrink_time == 0.0, "Shrink Zap and Ink Splat reach everyone ahead, not you")
	p.item = "comet"
	race.use_item(p)
	var comet: Rocket = race.hazards.back()
	check(comet.comet and comet.target == order[0], "the Homing Comet goes after the leader")
	check(not comet.can_hit(order[1]) and comet.can_hit(order[0]), "the comet passes everyone else")
	p.item = "decoy"
	race.use_item(p)
	check(race.hazards.back() is Trap and race.hazards.back().decoy, "the Decoy Box drops behind you")
	var bw := Items.battle_weights()
	check(not bw.has("comet") and not bw.has("rush"), "battle hands out fighting items only")
	race.free()
	return true


func test_split_screen() -> bool:
	var race := Race.new()
	root.add_child(race)
	race.setup(2, 0, {"laps": 1, "seed": 3, "players": 2, "racer2": 3, "skip_countdown": true})
	await _frames(3)
	check(race.humans.size() == 2 and race.cameras.size() == 2, "two players get two cameras")
	check(race.cameras[1].get_viewport() is SubViewport and race.cameras[1].current, "each camera draws its own half")
	check(race.split_huds.size() == 2 and race.hud.split, "each half has its own HUD")
	Input.action_press("p2_accelerate")
	await _frames(20)
	check(race.humans[1].in_throttle > 0.9 and race.humans[0].in_throttle < 0.1, "player 2's controls drive only player 2")
	Input.action_release("p2_accelerate")
	check(race.humans[1].speed > 3.0, "player 2's kart moves")
	race.free()
	return true


func test_demo_and_attract() -> bool:
	var menu := Menu.new()
	root.add_child(menu)
	await _frames(2)
	var asked := [false]
	menu.demo_requested.connect(func() -> void: asked[0] = true)
	menu._attract_t = Menu.ATTRACT_AFTER - 0.01
	await _frames(3)
	check(asked[0], "the title screen starts the demo when left alone")
	menu.free()
	var race := Race.new()
	root.add_child(race)
	race.setup(1, 2, {"mode": "demo", "laps": 1, "seed": 6})
	await _frames(30)
	check(race.state == "racing" and race.hud == null, "the demo races straight away without a HUD")
	var left := [""]
	race.exit_requested.connect(func(a: String) -> void: left[0] = a)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.pressed = true
	race._unhandled_input(ev)
	check(left[0] == "menu", "any button leaves the demo")
	race.free()
	return true


func test_time_trial() -> bool:
	SaveData.reset()
	var race := Race.new()
	root.add_child(race)
	race.setup(0, 1, {"mode": "tt", "laps": 1, "autopilot": true, "no_hud": true, "seed": 2})
	check(race.karts.size() == 1 and race.item_boxes.is_empty(), "time trial: just you, no item boxes")
	check(race.player.item == "soda" and race.tt_sodas == Race.TT_SODAS, "time trial: three Turbo Sodas")
	var frames := 0
	while race.state != "results" and frames < 60 * 120:
		await physics_frame
		frames += 1
	var key := SaveData.track_key(0, false)
	check(race.tt_new_record and SaveData.best.has(key), "time trial: the first run sets a record")
	var g: PackedFloat32Array = SaveData.ghosts.get(key, PackedFloat32Array())
	var expect := int(race.player.finish_time * SaveData.GHOST_HZ)
	print("  ghost samples %d for %.1f s" % [g.size() / 4, race.player.finish_time])
	check(absi(g.size() / 4 - expect) <= 3, "time trial: the ghost is recorded at %d Hz" % SaveData.GHOST_HZ)
	race.free()
	race = Race.new()
	root.add_child(race)
	race.setup(0, 1, {"mode": "tt", "laps": 1, "autopilot": true, "no_hud": true, "seed": 2})
	check(race._ghost != null, "time trial: the next run races your ghost")
	# Intro pause and countdown take about four seconds; then give it five more.
	await _frames(540)
	var gp := race._ghost.global_position
	check(gp.distance_to(Vector3(g[0], g[1], g[2])) > 5.0, "time trial: the ghost drives its recorded line")
	race.free()
	SaveData.reset()
	return true


func test_battle() -> bool:
	var race := Race.new()
	root.add_child(race)
	race.setup(0, 0, {"mode": "battle", "autopilot": true, "no_hud": true, "seed": 8, "skip_countdown": true})
	check(race.td["name"] == GameData.ARENA["name"], "battle uses the arena")
	race.battle_left = 40.0
	var frames := 0
	while race.state != "results" and frames < 60 * 50:
		await physics_frame
		frames += 1
	var hits := 0
	for k in race.karts:
		hits += k.score
	print("  battle: %d hits in 40 s" % hits)
	check(race.state == "results", "battle ends when the clock runs out")
	check(hits >= 1, "karts score hits in battle")
	var sorted := true
	var order := race.result_order
	for i in order.size() - 1:
		var a: Kart = race.karts.filter(func(k: Kart) -> bool: return race.kart_ri[k] == order[i])[0]
		var b: Kart = race.karts.filter(func(k: Kart) -> bool: return race.kart_ri[k] == order[i + 1])[0]
		sorted = sorted and a.score >= b.score
	check(sorted, "battle results rank by hits")
	race.free()
	return true


func test_grand_prix() -> bool:
	SaveData.reset()
	var race := Race.new()
	root.add_child(race)
	# The last race of a cup, with points carried in from earlier races.
	race.setup(0, 0, {"mode": "gp", "laps": 1, "autopilot": true, "no_hud": true, "seed": 7,
		"gp_points": {5: 30}, "gp_final": true, "cup_name": "Rocket Cup", "gp_race": 3, "gp_races": 3})
	var frames := 0
	while race.state != "results" and frames < 60 * 150:
		await physics_frame
		frames += 1
	var total := 0
	for ri in race.points_gained:
		total += race.points_gained[ri]
	check(total == 39, "every place scores 10-8-6-5-4-3-2-1 (%d)" % total)
	check(race.podium and race.kart_ri[race.podium.order[0]] == 5, "the final podium ranks the cup, not the race")
	race.free()
	# Main ranks the cup and records the trophy and unlocks.
	var main: Node = load("res://scripts/main.gd").new()
	root.add_child(main)
	await _frames(2)
	main.session = {"mode": "gp", "cup": 0}
	main.gp_points = {Settings.racer: 30, 1: 20, 2: 12}
	main._finish_cup()
	check(int(SaveData.trophies.get(0, 0)) == 1, "winning the cup records a gold trophy")
	check(SaveData.is_unlocked("racer_krank") and SaveData.is_unlocked("paint_gold"), "gold in the Rocket Cup unlocks King Krank and Gold Leaf")
	main.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveData.path))
	SaveData.reset()
	return true
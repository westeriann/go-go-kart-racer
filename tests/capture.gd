# Renders screenshots into shots/. Pick parts so several can run side by side:
# godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://tests/capture.gd -- cast menus
# Parts: cast, menus, setup, modes, podium, and track0 to track5. No part runs them all.
extends SceneTree

## Real seconds before giving up, so a broken script can never hang the run.
const LIMIT := 100.0
const PARTS := ["cast", "menus", "setup", "modes", "podium", "track0", "track1", "track2", "track3", "track4", "track5"]


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > LIMIT * 1000.0:
		printerr("capture timed out")
		return true
	return false


func _initialize() -> void:
	GameInput.setup()
	Settings._loaded = true
	Settings.path = "user://shot_settings.cfg"
	SaveData.path = "user://shot_memcard_%d.cfg" % OS.get_process_id()
	SaveData.reset()
	Settings.apply()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	await process_frame
	var parts: Array = Array(OS.get_cmdline_user_args())
	if parts.is_empty():
		parts = PARTS
	for p: String in parts:
		if p.begins_with("track"):
			await _track(int(p.trim_prefix("track")))
		elif p in PARTS:
			await call("_" + p)
		else:
			printerr("unknown part ", p)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveData.path))
	quit(0)


# ---------------------------------------------------------------- parts

## Every racer in their kart: the front row, then the back row, each in a different mood.
func _cast() -> void:
	var stage := Node3D.new()
	stage.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.35, 0.55, 0.95)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.72, 0.85)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	stage.add_child(sun)
	sun.look_at_from_position(Vector3(4, 8, -8), Vector3.ZERO, Vector3.UP)
	var moods := ["idle", "happy", "angry", "excited", "dizzy", "sad", "cheer"]
	var karts: Array[Kart] = []
	for i in GameData.RACERS.size():
		var k := Kart.new()
		var d: Dictionary = GameData.RACERS[i].duplicate()
		d["number"] = i + 1
		k.setup(d, false)
		stage.add_child(k)
		k.set_physics_process(false)
		k.position = Vector3((i % 4 - 1.5) * 3.4, 0, (i / 4) * 4.4)
		k.rig.emote(moods[i % moods.size()], 99.0)
		karts.append(k)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.current = true
	# [name, camera position, look at, fov]
	var views := [["cast_front", Vector3(0, 7.0, -14.0), Vector3(0, 0.6, 3.4), 42.0],
		["cast_back", Vector3(0, 6.0, 22.0), Vector3(0, 0.6, 4.0), 42.0],
		["cast_close", Vector3(-3.4, 2.8, -6.4), Vector3(-3.4, 1.0, 0), 38.0],
		["cast_side", Vector3(-12.0, 2.6, -4.0), Vector3(-3.0, 0.7, 1.0), 34.0]]
	for v: Array in views:
		cam.fov = v[3]
		cam.look_at_from_position(v[1], v[2], Vector3.UP)
		for f in 30:
			for k in karts:
				k.rig.animate(1.0 / 60.0)
			await process_frame
		_shot(v[0])
	stage.free()


func _menus() -> void:
	var menu := Menu.new()
	root.add_child(menu)
	await _wait(140)
	_shot("menu_title")
	for screen: Array in [["modes", menu._open_modes], ["challenges", menu._open_challenges],
			["records", menu._open_records], ["howto", menu._open_howto], ["settings", menu._open_settings],
			["customize", menu._open_customize]]:
		screen[1].call()
		await _wait(40)
		_shot("menu_%s" % screen[0])
		menu._pop()
		await _wait(5)
	menu.free()


func _setup() -> void:
	var menu := Menu.new()
	root.add_child(menu)
	await _wait(10)
	for m: String in ["race", "gp", "tt", "battle", "2p"]:
		menu._push(menu._setup_screen(m))
		await _wait(40)
		_shot("setup_%s" % m)
		menu._pop()
		await _wait(5)
	menu.free()


## Split screen, battle, ink, weather and the memory card.
func _modes() -> void:
	await _race("mode_split", 2, {"players": 2, "racer2": 4}, 300)
	await _race("mode_battle", 0, {"mode": "battle"}, 400)
	await _race("mode_rain", 0, {"weather": "rain", "time": "dusk"}, 260)
	await _race("mode_mirror", 1, {"weather": "snow", "time": "day", "mirror": true}, 260)
	var race := _new_race(3, {})
	await _wait(200)
	race.player.ink_time = 3.0
	race.player.item = "comet"
	await _wait(20)
	_shot("mode_ink")
	race.free()
	var mc := MemCard.new("save")
	mc.notes.append("Gold trophy, Rocket Cup")
	root.add_child(mc)
	await _wait(110)
	_shot("memcard")
	mc.free()


func _podium() -> void:
	var race := _new_race(0, {})
	await _wait(120)
	race.player.finished = true
	race.player.finish_time = race.race_time
	race.finish_order.append(race.player)
	race._show_results()
	for stamp: Array in [[60, "swoop"], [115, "third"], [175, "winner"], [170, "results"]]:
		await _wait(stamp[0])
		_shot("podium_%s" % stamp[1])
	race.free()


## One track: the intro, then racing at three spots, a drift with sparks, and pause on track 0.
func _track(ti: int) -> void:
	var race := Race.new()
	root.add_child(race)
	race.setup(ti, ti, {"laps": 3, "autopilot": true, "seed": 3})
	await _wait(80)
	_shot("track%d_intro_fly" % ti)
	await _wait(150)
	_shot("track%d_intro_rival" % ti)
	race.free()
	race = _new_race(ti, {})
	for i in 3:
		await _wait(330)
		_shot("track%d_race_%d" % [ti, i + 1])
	# Catch the player mid-drift with charged sparks.
	for i in 900:
		await process_frame
		if race.player.drifting and race.player.drift_charge > Kart.DRIFT_TIERS[1]:
			break
	_shot("track%d_drift" % ti)
	if ti == 0:
		race._set_paused(true)
		await _wait(30)
		_shot("pause")
		race._set_paused(false)
	race.free()


# ---------------------------------------------------------------- helpers

func _new_race(ti: int, extra: Dictionary) -> Race:
	var opts := {"laps": 3, "autopilot": true, "seed": 3, "skip_countdown": true}
	opts.merge(extra, true)
	var race := Race.new()
	root.add_child(race)
	race.setup(ti, ti, opts)
	return race


func _race(shot: String, ti: int, extra: Dictionary, frames: int) -> void:
	var race := _new_race(ti, extra)
	await _wait(frames)
	_shot(shot)
	race.free()
	await process_frame


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(shot: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("res://shots/%s.png" % shot)
	print("saved ", shot)

# Renders screenshots of the cast, every menu screen, the intro, both tracks mid-race,
# the pause menu and the podium into shots/. Fixed fps keeps the timings exact:
# godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://tests/capture.gd
extends SceneTree


func _initialize() -> void:
	GameInput.setup()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://shots"))
	await process_frame
	await _lineup()
	var menu := Menu.new()
	root.add_child(menu)
	await _wait(50)
	_shot("menu_title")
	for screen: Array in [["race", menu._open_race], ["howto", menu._open_howto], ["settings", menu._open_settings]]:
		screen[1].call()
		await _wait(40)
		_shot("menu_%s" % screen[0])
		menu._pop()
		await _wait(5)
	# Show a custom paint job without saving it.
	Settings.paint = 6
	Settings.trim = 3
	Settings.number = 42
	menu._refresh_preview()
	menu._open_customize()
	await _wait(40)
	_shot("menu_customize")
	menu.free()
	for ti in GameData.TRACKS.size():
		var race := Race.new()
		root.add_child(race)
		race.setup(ti, ti, {"laps": 3, "autopilot": true, "seed": 3})
		await _wait(90)
		_shot("intro%d_a_fly" % ti)
		await _wait(150)
		_shot("intro%d_b_rival" % ti)
		await _wait(int((race.intro.shots.back()[1] + 0.8) * 60.0) - 240)
		_shot("intro%d_c_you" % ti)
		while race.intro != null:
			await process_frame
		await _wait(100)
		_shot("track%d_countdown" % ti)
		await _wait(60 * 9)
		_shot("track%d_race_a" % ti)
		race.player.react("taunt")
		race.player.say("ULTRA DRIFT!", Kart.TIER_COLORS[2])
		race.hud.show_center("FINAL LAP!", Color(1, 0.4, 0.3))
		await _wait(14)
		_shot("track%d_race_b" % ti)
		race._set_paused(true)
		await _wait(30)
		_shot("track%d_pause" % ti)
		race._set_paused(false)
		# Victory ceremony. On the night track, pretend the player won.
		if ti == 1:
			race.player.finished = true
			race.player.finish_time = race.race_time
			race.finish_order.append(race.player)
		race._show_results()
		# Frames to wait before each shot (60 per second): 1.0 s, 2.9 s, 5.8 s, 8.7 s.
		for stamp: Array in [[60, "a_swoop"], [115, "b_third"], [175, "c_winner"], [170, "d_results"]]:
			await _wait(stamp[0])
			_shot("podium%d_%s" % [ti, stamp[1]])
		race.free()
	quit(0)


## All eight racers facing the camera, each showing a different mood.
func _lineup() -> void:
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
	var moods := ["idle", "happy", "angry", "excited", "dizzy", "sad", "cheer", "happy"]
	var karts: Array[Kart] = []
	for i in GameData.RACERS.size():
		var k := Kart.new()
		k.setup(GameData.RACERS[i], false)
		stage.add_child(k)
		k.set_physics_process(false)
		var row := i / 4
		k.position = Vector3((i % 4 - 1.5) * 3.4, 0, row * 4.2)
		k.rotation.y = 0.0  # karts face -Z, toward the camera
		k.rig.emote(moods[i], 99.0)
		karts.append(k)
	var cam := Camera3D.new()
	cam.fov = 40
	stage.add_child(cam)
	cam.look_at_from_position(Vector3(0, 5.5, -13.5), Vector3(0, 0.8, 2.0), Vector3.UP)
	cam.current = true
	for f in 50:
		for k in karts:
			k.rig.animate(1.0 / 60.0)
		await process_frame
	_shot("lineup")
	var close := Camera3D.new()
	close.fov = 30
	stage.add_child(close)
	close.look_at_from_position(Vector3(-3.0, 2.6, -6.5), Vector3(-3.4, 1.4, 0), Vector3.UP)
	close.current = true
	await _wait(3)
	_shot("closeup")
	stage.free()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://shots/%s.png" % name)
	print("saved ", name)

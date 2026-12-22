class_name Podium
extends Node3D
## Victory ceremony: a stage with a cheering crowd, sweeping searchlights, a drum roll,
## the top three dropping onto the steps one by one, then confetti and fireworks.

signal finished

const STEP_X := [0.0, 3.6, -3.6]        # 1st centre, 2nd on screen-left, 3rd on screen-right
const STEP_H := [2.4, 1.6, 1.0]
const STEP_COLORS := [Color(1.0, 0.8, 0.15), Color(0.78, 0.82, 0.9), Color(0.85, 0.5, 0.25)]
const PLACE_TEXT := ["1ST!", "2ND!", "3RD!"]
## When each place is revealed (seconds from the start), 3rd first.
const REVEAL_AT := [5.4, 3.5, 2.3]
const DONE_AT := 6.8

var race: Race
var hud: Hud
var order: Array = []               # Karts, 1st place first
var player_place := 0
var t := 0.0
var done := false
var camera: Camera3D
var stage_karts: Array[Kart] = []   # same order as `order`, top three only
var loser: Kart                     # the player's kart when off the podium
var _revealed := [false, false, false]
var _loser_shown := false
var _roll2 := false
var _skipping := false
var _crowd: Array[Node3D] = []
var _beams: Array[Node3D] = []
var _confetti: CPUParticles3D
var _next_firework := 0.0
var _bubbles := {}
var _cam_from := Transform3D()
var _rng := RandomNumberGenerator.new()


func setup(r: Race, ordered: Array) -> void:
	race = r
	hud = r.hud
	order = ordered
	player_place = ordered.find(r.player) + 1
	_rng.seed = 77
	_build_stage(r.td)
	for i in mini(3, ordered.size()):
		var k := _stage_kart(ordered[i])
		k.position = Vector3(STEP_X[i], STEP_H[i] + 14.0, 0.0)
		k.rotation.y = -STEP_X[i] * 0.06
		k.visible = false
		stage_karts.append(k)
	if player_place > 3:
		loser = _stage_kart(r.player)
		loser.position = Vector3(2.3, 0.0, -5.4)
		loser.rotation.y = 0.35
		loser.visible = false
	camera = Camera3D.new()
	camera.fov = 48.0
	add_child(camera)
	camera.current = true
	_place_camera(0.0)
	Sfx.set_value("engine_on", false)
	Sfx.set_value("music_style", 3)
	Sfx.set_value("music_rate", 1.0)
	Sfx.set_value("boost_level", 0.0)
	Sfx.set_value("skid_level", 0.0)
	Sfx.play("drumroll", 22)
	Sfx.play("cheer")
	if hud:
		hud.enter_podium()
		hud.wacky("AND THE WINNERS ARE...", Color(1, 0.9, 0.3), 34, Vector2(427, 70), 2.0, WackyText.Style.WAVE, true)


func _stage_kart(src: Kart) -> Kart:
	var k := Kart.new()
	k.setup(src.racer, false)
	add_child(k)
	# A prop on the stage: no driving, we animate the driver ourselves.
	k.set_physics_process(false)
	k.frozen = true
	return k


## Jump straight to the end of the ceremony.
func skip() -> void:
	_skipping = true
	while t < DONE_AT:
		t += 0.1
		_timeline()
	for i in stage_karts.size():
		stage_karts[i].position.y = STEP_H[i]


func _process(delta: float) -> void:
	t += delta
	_timeline()
	_place_camera(delta)
	_animate(delta)


func _timeline() -> void:
	for i in stage_karts.size():
		if not _revealed[i] and t >= REVEAL_AT[i]:
			_revealed[i] = true
			_reveal(i)
	if t >= 4.6 and not _roll2:
		_roll2 = true
		if not _skipping:
			Sfx.play("drumroll", 8)
	if loser and not _loser_shown and t >= DONE_AT - 0.3:
		_loser_shown = true
		loser.visible = true
		loser.rig.emote("sad", 999.0)
		_say(loser, "lose")
	if not done and t >= DONE_AT:
		done = true
		_after_reveals()
		finished.emit()


func _reveal(i: int) -> void:
	var k := stage_karts[i]
	k.visible = true
	var tw := create_tween()
	tw.tween_property(k, "position:y", STEP_H[i], 0.75).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	if not _skipping:
		Sfx.play("boing")
	var winner := i == 0
	if winner:
		Sfx.play("fanfare")
		Sfx.play("airhorn")
		Sfx.play("crash")
		Sfx.play("cheer")
		k.rig.emote("cheer", 999.0)
		_say(k, "win")
		_confetti.emitting = true
		_next_firework = t + 0.2
	else:
		k.rig.emote("happy", 999.0)
		if _skipping:
			return
		Sfx.play("callout_big", i * 7)
		_say(k, "happy")
	if hud:
		var name: String = k.racer["name"]
		var who := " YOU!" if order[i] == race.player else ""
		hud.wacky(PLACE_TEXT[i], STEP_COLORS[i], 96 if winner else 72,
			Vector2(280, 150 if winner else 180), 1.5, WackyText.Style.SLAM, winner)
		hud.wacky(name.to_upper() + who, Color.WHITE, 30, Vector2(280, 236 if winner else 250), 1.6,
			WackyText.Style.SCATTER if winner else WackyText.Style.DROP, false)


func _after_reveals() -> void:
	if hud == null:
		return
	if player_place == 1:
		hud.wacky("CHAMPION!", Color(1, 0.85, 0.2), 64, Vector2(280, 410), -1.0, WackyText.Style.DROP, true)
	elif player_place <= 3:
		hud.wacky("PODIUM FINISH!", Color(0.5, 1.0, 0.6), 46, Vector2(280, 410), -1.0, WackyText.Style.WAVE, true)
	else:
		hud.wacky("SO CLOSE...", Color(0.6, 0.75, 1.0), 40, Vector2(150, 445), -1.0, WackyText.Style.DROP, false)


func _say(k: Kart, kind: String) -> void:
	var lines: Array = k.racer["lines"][kind]
	k.show_bubble(lines.pick_random())
	_bubbles[k] = t + 2.6
	Sfx.chatter(float(k.racer.get("pitch", 1.0)), "sad" if kind == "lose" else "excited", 0.1)


# ---------------------------------------------------------------- animation

func _place_camera(_delta: float) -> void:
	# Swoop in from a high orbit, then a gentle handheld sway; punch in on the winner.
	var settle := clampf(t / 2.2, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - settle, 3.0)
	var ang := lerpf(-1.6, 0.0, e) + sin(t * 0.35) * 0.06 * e
	var dist := lerpf(26.0, 14.5, e)
	var height := lerpf(15.0, 4.6, e)
	if _revealed[0]:
		var punch := clampf((t - REVEAL_AT[0]) / 0.25, 0.0, 1.0) * clampf(1.0 - (t - REVEAL_AT[0] - 0.4) / 1.2, 0.0, 1.0)
		dist -= punch * 2.0
	var target := Vector3(-2.4, 2.6, 0.0)
	var pos := Vector3(-2.4 + sin(ang) * dist, height, -cos(ang) * dist)
	# Local to the stage (look_at_from_position would take world coordinates).
	camera.transform = Transform3D(Basis.looking_at(target - pos, Vector3.UP), pos)


func _animate(delta: float) -> void:
	for i in stage_karts.size():
		var k := stage_karts[i]
		if not k.visible:
			continue
		k.rig.steer = sin(t * 2.0 + i) * 0.3
		k.rig.animate(delta)
		# The winner can't sit still.
		if i == 0 and _revealed[0] and t > REVEAL_AT[0] + 0.8:
			k.visual.position.y = absf(sin(t * 5.0)) * 0.45
			k.visual.rotation.z = sin(t * 5.0) * 0.08
	if loser and loser.visible:
		loser.rig.animate(delta)
	for k: Kart in _bubbles.keys():
		if t > _bubbles[k]:
			k.bubble.visible = false
			_bubbles.erase(k)
	for j in _crowd.size():
		var c := _crowd[j]
		var excite := 2.2 if _revealed[0] else 1.0
		c.position.y = c.get_meta("y0") + absf(sin(t * (4.0 + j % 5) * excite * 0.6 + j)) * 0.25 * excite
		var arms: Node3D = c.get_meta("arms")
		arms.visible = _revealed[0] or sin(t * 3.0 + j) > 0.6
	for j in _beams.size():
		_beams[j].rotation = Vector3(sin(t * 0.9 + j * 1.3) * 0.35, 0, sin(t * 0.6 + j * 2.1) * 0.5)
	if _revealed[0] and t >= _next_firework:
		_next_firework = t + _rng.randf_range(0.45, 1.1)
		_firework()


func _firework() -> void:
	var at := Vector3(_rng.randf_range(-12, 8), _rng.randf_range(8.5, 12.5), _rng.randf_range(6, 11))
	var c := Color.from_hsv(_rng.randf(), 0.7, 1.0)
	var shell := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.18
	sm.height = 0.36
	sm.radial_segments = 6
	sm.rings = 3
	shell.mesh = sm
	shell.material_override = Retro.glow(c, 3.0)
	shell.position = Vector3(at.x, 2.0, at.z)
	add_child(shell)
	var tw := create_tween()
	tw.tween_property(shell, "position", at, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		shell.queue_free()
		_burst(at, c))
	Sfx.play("firework")


func _burst(at: Vector3, c: Color) -> void:
	var p := CPUParticles3D.new()
	p.amount = 70
	p.lifetime = 1.4
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 6.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -4, 0)
	p.damping_min = 3.0
	p.damping_max = 5.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35)
	var m := Retro.particle(Color.WHITE, 3.0)
	q.material = m
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, c.lightened(0.5))
	g.set_color(1, Color(c, 0.0))
	p.color_ramp = g
	p.position = at
	add_child(p)
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


# ---------------------------------------------------------------- stage

func _build_stage(td: Dictionary) -> void:
	# Floor: a big round checkered plaza.
	var floor_mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 34.0
	cyl.bottom_radius = 34.0
	cyl.height = 0.6
	cyl.radial_segments = 24
	floor_mi.mesh = cyl
	floor_mi.material_override = Retro.mat(Color.WHITE, Retro.checker(Color(0.95, 0.95, 1.0), Color(0.15, 0.15, 0.4)), Vector3(10, 10, 1))
	floor_mi.position.y = -0.3
	add_child(floor_mi)
	# A red carpet up to the podium.
	_box(self, Vector3(4.0, 0.06, 18.0), Vector3(0, 0.03, -10.0), Retro.mat(Color(0.75, 0.1, 0.15)))
	# The steps, each with a giant number.
	for i in 3:
		var h: float = STEP_H[i]
		var col: Color = STEP_COLORS[i]
		_box(self, Vector3(3.5, h, 3.6), Vector3(STEP_X[i], h * 0.5, 0), Retro.mat(col, null, Vector3.ONE, true))
		_box(self, Vector3(3.7, 0.18, 3.8), Vector3(STEP_X[i], h, 0), Retro.mat(col.lightened(0.3)))
		var num := Label3D.new()
		num.text = str(i + 1)
		num.font = Retro.font()
		num.font_size = 160
		num.outline_size = 28
		num.outline_modulate = col.darkened(0.6)
		num.pixel_size = 0.006
		num.position = Vector3(STEP_X[i], h * 0.5, -1.82)
		num.rotation.y = PI
		num.shaded = false
		add_child(num)
	# Backdrop: a curved wall of panels in the track's colours, with a banner.
	var accent: Color = td.get("sky_top", Color(0.3, 0.4, 0.9))
	const SEGS := 15
	var da := 2.5 / (SEGS - 1)
	for j in SEGS:
		var a := -1.25 + j * da
		var p := Vector3(sin(a) * 18.0, 6.0, cos(a) * 18.0 - 4.0)
		var col := Color(0.12, 0.12, 0.35) if j % 2 == 0 else accent.darkened(0.2)
		var panel := _box(self, Vector3(18.0 * da + 0.12, 12.0, 0.6), p, Retro.mat(col))
		panel.rotation.y = a
		# Bleachers in front of the wall, low at the front, filled with fans.
		for row in 3:
			var rad := 13.4 + row * 1.4
			var top := 0.8 + row * 1.5
			var bp := Vector3(sin(a) * rad, top * 0.5, cos(a) * rad - 4.0)
			var bench := _box(self, Vector3(rad * da + 0.08, top, 1.4), bp, Retro.mat(Color(0.35, 0.36, 0.45) if row % 2 == 0 else Color(0.42, 0.43, 0.52)))
			bench.rotation.y = a
			for s in 2:
				var off := (s - 0.5) * rad * da * 0.5
				_fan(Vector3(bp.x + cos(a) * off, top, bp.z - sin(a) * off), a)
	var banner := Label3D.new()
	banner.text = "%s\nCHAMPIONS" % String(race.opts.get("cup_name", td["name"]) if race else td["name"]).to_upper()
	banner.font = Retro.font()
	banner.font_size = 120
	banner.outline_size = 30
	banner.modulate = Color(1, 0.88, 0.25)
	banner.outline_modulate = Color(0.1, 0.05, 0.3)
	banner.pixel_size = 0.0085
	banner.position = Vector3(-1.0, 9.6, 12.0)
	banner.rotation.y = PI
	banner.shaded = false
	add_child(banner)
	# Searchlights sweeping the sky behind the wall.
	for j in 4:
		var pivot := Node3D.new()
		pivot.position = Vector3(-12.0 + j * 8.0, 0.0, 17.0)
		add_child(pivot)
		var beam := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.6
		cm.bottom_radius = 0.3
		cm.height = 40.0
		cm.radial_segments = 8
		cm.cap_top = false
		cm.cap_bottom = false
		beam.mesh = cm
		# Spotlight beams add light, so they stay a plain additive material.
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.albedo_color = Color(1, 0.95, 0.7, 0.16)
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		beam.material_override = bm
		beam.position.y = 20.0
		pivot.add_child(beam)
		_beams.append(pivot)
	# Lights so the ceremony reads on the night track too.
	var key := OmniLight3D.new()
	key.position = Vector3(-3, 9, -9)
	key.omni_range = 40.0
	key.light_energy = 1.6
	key.light_color = Color(1, 0.95, 0.85)
	add_child(key)
	var spot := SpotLight3D.new()
	spot.position = Vector3(0, 13, -3)
	spot.spot_range = 20.0
	spot.spot_angle = 20.0
	spot.light_energy = 4.0
	spot.light_color = Color(1, 0.9, 0.6)
	add_child(spot)
	spot.transform.basis = Basis.looking_at(Vector3(0, 2.4, 0) - spot.position, Vector3.FORWARD)
	# Confetti, released when the winner lands.
	_confetti = CPUParticles3D.new()
	_confetti.amount = 320
	_confetti.lifetime = 5.0
	_confetti.emitting = false
	_confetti.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_confetti.emission_box_extents = Vector3(13, 0.5, 6)
	_confetti.position = Vector3(-2, 15, 0)
	_confetti.direction = Vector3.DOWN
	_confetti.spread = 25.0
	_confetti.initial_velocity_min = 1.0
	_confetti.initial_velocity_max = 3.0
	_confetti.gravity = Vector3(0, -2.4, 0)
	_confetti.angular_velocity_min = -540.0
	_confetti.angular_velocity_max = 540.0
	_confetti.angle_max = 360.0
	var q := QuadMesh.new()
	q.size = Vector2(0.24, 0.13)
	var qm := Retro.particle(Color.WHITE, 1.0, false)
	q.material = qm
	_confetti.mesh = q
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	g.colors = PackedColorArray([Color(1, 0.2, 0.3), Color(1, 0.8, 0.1), Color(0.2, 0.9, 0.4),
		Color(0.2, 0.6, 1.0), Color(0.8, 0.3, 1.0), Color(1, 1, 1)])
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	_confetti.color_initial_ramp = g
	add_child(_confetti)


## A low-poly fan: a coloured body, a head and arms that go up when they cheer.
func _fan(p: Vector3, a: float) -> void:
	var fan := Node3D.new()
	fan.position = p
	fan.rotation.y = a
	add_child(fan)
	var shirt := Color.from_hsv(_rng.randf(), 0.65, 0.9)
	var skin: Color = [Color(1, 0.82, 0.68), Color(0.85, 0.62, 0.45), Color(0.55, 0.38, 0.25), Color(0.95, 0.75, 0.6)].pick_random()
	_box(fan, Vector3(0.75, 0.8, 0.45), Vector3(0, 0.4, 0), Retro.mat(shirt))
	_box(fan, Vector3(0.48, 0.48, 0.46), Vector3(0, 1.08, 0), Retro.mat(skin))
	if _rng.randf() < 0.4:
		_box(fan, Vector3(0.54, 0.16, 0.52), Vector3(0, 1.38, 0), Retro.mat(Color.from_hsv(_rng.randf(), 0.8, 0.8)))
	var arms := Node3D.new()
	fan.add_child(arms)
	for sx: float in [-1.0, 1.0]:
		var arm := _box(arms, Vector3(0.18, 0.7, 0.18), Vector3(sx * 0.5, 1.05, 0), Retro.mat(shirt.darkened(0.15)))
		arm.rotation.z = sx * -0.35
	fan.set_meta("y0", p.y)
	fan.set_meta("arms", arms)
	_crowd.append(fan)


func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

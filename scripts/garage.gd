class_name Garage
extends Node3D
## The front end's stage: a cartoon workshop at sunset with the big door open. Tyres,
## a tool chest, a petrol pump, bunting and a turntable for your kart.

var turntable: Node3D
var _fan: Node3D


func _mi(mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.rotation = rot
	(parent if parent else self).add_child(mi)
	return mi


func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


func _cyl(top: float, bottom: float, h: float, seg := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _ready() -> void:
	var look := {"theme": "garage", "night": false, "weather": "clear", "sky_top": Color(0.16, 0.24, 0.66), "sky_horizon": Color(1.0, 0.58, 0.32),
		"ground_bottom": Color(0.5, 0.3, 0.3), "sun_color": Color(1.0, 0.82, 0.55), "sun_rot": Vector3(-9, 197, 0), "fog": Color(1.0, 0.7, 0.5)}
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = PaintedSky.make(look)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.64, 0.86)
	env.ambient_light_energy = 0.72
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, 28, 0)
	key.light_color = Color(1.0, 0.94, 0.84)
	key.light_energy = 0.95
	add_child(key)
	# Floor: painted concrete with a bay marked out, then the yard outside.
	_mi(_box(Vector3(30, 0.2, 16)), Retro.mat(Color.WHITE, Retro.noise_tex(Color(0.46, 0.47, 0.56), 0.09, 64, 8), Vector3(9, 6, 1)), Vector3(0, -0.42, 2.0))
	_mi(_box(Vector3(120, 0.2, 60)), Retro.mat(Color.WHITE, Retro.noise_tex(Color(0.45, 0.66, 0.3), 0.1, 64, 9), Vector3(30, 20, 1)), Vector3(0, -0.6, -36.0))
	_mi(_box(Vector3(120, 0.22, 7)), Retro.mat(Color.WHITE, Retro.asphalt(Color(0.42, 0.41, 0.46)), Vector3(1, 1, 1)), Vector3(0, -0.52, -15.0))
	# Back wall in two halves with the door between them.
	var brick := Retro.mat(Color.WHITE, Retro.brick_tex(Color(0.78, 0.36, 0.26), Color(0.93, 0.8, 0.68)), Vector3(5, 5, 1))
	var plaster := Retro.mat(Color.WHITE, Retro.noise_tex(Color(0.28, 0.4, 0.78), 0.05, 64, 12), Vector3(3, 2, 1))
	var trim := Retro.mat(Color(1.0, 0.82, 0.16), null, Vector3.ONE, true)
	for part: Array in [[-7.4, 10.0], [9.2, 5.6]]:
		_mi(_box(Vector3(part[1], 7.0, 0.5)), brick, Vector3(part[0], 3.1, -5.0))
		_mi(_box(Vector3(part[1], 2.0, 0.56)), plaster, Vector3(part[0], 0.65, -5.0))
		_mi(_box(Vector3(part[1], 0.18, 0.62)), trim, Vector3(part[0], 1.72, -5.0))
	_mi(_box(Vector3(30, 2.4, 0.5)), brick, Vector3(0, 6.8, -5.0))
	_mi(_box(Vector3(9.2, 0.7, 0.8)), Retro.mat(Color.WHITE, Retro.hazard(), Vector3(6, 1, 1)), Vector3(2.0, 5.5, -4.9))
	for x: float in [-2.45, 6.45]:
		_mi(_box(Vector3(0.5, 6.0, 0.8)), Retro.mat(Color(0.92, 0.92, 0.96), null, Vector3.ONE, true), Vector3(x, 2.6, -4.9))
	# Hills and palms down the road.
	var crag := Retro.mat(Color.WHITE, Retro.rock_tex(Color(0.86, 0.86, 0.86), 17), Vector3(0.7, 1, 1))
	crag.vertex_color_use_as_albedo = true
	for i in 6:
		var m := _mi(Foliage.crag(60 + i, Color(0.62, 0.42, 0.46), Color(0.5, 0.62, 0.36), 0.7), crag, Vector3(-22.0 + i * 11.0, 2.0, -52.0 - (i % 2) * 7.0))
		m.scale = Vector3(11, 11 + (i * 5) % 7, 11)
	var bark := Retro.mat(Color.WHITE, Retro.bark_tex(Color(0.58, 0.4, 0.24)), Vector3(1, 1, 1))
	var leaf := Retro.cutout(Retro.mat(Color.WHITE, Retro.palm_leaf_tex(Color(0.2, 0.6, 0.24))))
	for p: Vector3 in [Vector3(-1.0, -0.5, -21.0), Vector3(6.6, -0.5, -20.0), Vector3(4.2, -0.5, -28.0)]:
		_mi(Foliage.trunk(7.6, 0.38, 0.2, 1.3), bark, p)
		_mi(Foliage.palm_crown(Vector3(1.3, 7.5, 0)), leaf, p)
	# Tyre stacks, one with a cone on top.
	var rubber := Retro.mat(Color(0.17, 0.17, 0.2))
	var white := Retro.mat(Color(0.92, 0.92, 0.95))
	for s: Array in [[6.0, -2.9, 4], [7.15, -2.4, 3], [6.5, -1.55, 2]]:
		for j in int(s[2]):
			var t := TorusMesh.new()
			t.inner_radius = 0.27
			t.outer_radius = 0.62
			t.rings = 12
			t.ring_segments = 6
			_mi(t, rubber if j % 3 != 1 else white, Vector3(s[0], -0.14 + j * 0.35, s[1]))
	_mi(_cyl(0.04, 0.3, 0.8, 8), Retro.mat(Color.WHITE, Retro.stripes(Color(1.0, 0.42, 0.1), Color(1, 1, 1)), Vector3(1, 2, 1)), Vector3(6.5, 0.95, -1.55))
	# Tool chest with drawers, and a petrol pump.
	var red := Retro.mat(Color(0.86, 0.13, 0.12), null, Vector3.ONE, true)
	var steel := Retro.mat(Color(0.8, 0.83, 0.9), null, Vector3.ONE, true)
	_mi(_box(Vector3(1.9, 1.9, 1.0)), red, Vector3(-2.9, 0.62, -3.9))
	for j in 4:
		_mi(_box(Vector3(1.7, 0.05, 0.06)), Retro.mat(Color(0.35, 0.05, 0.06)), Vector3(-2.9, 0.1 + j * 0.42, -3.38))
		_mi(_box(Vector3(0.7, 0.08, 0.1)), steel, Vector3(-2.9, 0.3 + j * 0.42, -3.36))
	var pump := Vector3(8.4, 0, -3.4)
	_mi(_box(Vector3(1.1, 2.7, 0.9)), red, pump + Vector3(0, 1.0, 0))
	_mi(_box(Vector3(0.8, 0.7, 0.95)), white, pump + Vector3(0, 1.65, 0.02))
	_mi(_cyl(0.5, 0.5, 0.3, 14), Retro.glow(Color(1.0, 0.86, 0.35), 1.3), pump + Vector3(0, 2.85, 0), Vector3(PI / 2, 0, 0))
	# Bunting across the door.
	var flags := [Color(1.0, 0.25, 0.2), Color(1.0, 0.85, 0.2), Color(0.3, 0.6, 1.0), Color(1, 1, 1)]
	for i in 15:
		var u := i / 14.0
		var tri := PrismMesh.new()
		tri.size = Vector3(0.52, 0.6, 0.03)
		_mi(tri, Retro.mat(flags[i % 4]), Vector3(-2.2 + u * 8.6, 4.75 - sin(u * PI) * 0.7, -4.4), Vector3(PI, 0, 0))
	# The turntable: chequered top on a chrome-edged drum with lights round it.
	turntable = Node3D.new()
	turntable.position = Vector3(2.1, 0, 0)
	add_child(turntable)
	_mi(_cyl(2.95, 2.95, 0.12, 24), Retro.mat(Color.WHITE, Retro.checker(Color(0.13, 0.14, 0.2), Color(0.93, 0.93, 0.96), 4, 16), Vector3(4, 4, 1), true), Vector3(0, -0.06, 0), Vector3.ZERO, turntable)
	_mi(_cyl(3.12, 3.2, 0.24, 24), Retro.mat(Color(1.0, 0.76, 0.12), null, Vector3.ONE, true), Vector3(0, -0.2, 0), Vector3.ZERO, turntable)
	for i in 12:
		var a := TAU * i / 12.0
		_mi(_box(Vector3(0.18, 0.1, 0.18)), Retro.glow(Color(1.0, 0.9, 0.55) if i % 2 == 0 else Color(0.4, 0.8, 1.0), 1.5), Vector3(cos(a) * 3.14, -0.16, sin(a) * 3.14), Vector3(0, -a, 0), turntable)
	# A lazy ceiling fan, just in shot.
	_fan = Node3D.new()
	_fan.position = Vector3(4.6, 5.3, -2.6)
	add_child(_fan)
	for i in 4:
		_mi(_box(Vector3(1.9, 0.05, 0.3)), Retro.mat(Color.WHITE, Retro.plank_tex(Color(0.6, 0.4, 0.24))), Vector3(cos(i * PI / 2), 0, -sin(i * PI / 2)) * 1.0, Vector3(0, i * PI / 2, 0), _fan)


func _process(delta: float) -> void:
	_fan.rotation.y += delta * 2.2

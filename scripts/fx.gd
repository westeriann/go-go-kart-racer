class_name Fx
extends RefCounted
## Sprite effects: tiny hand-made textures on camera-facing particles, 2002-style.

static var _tex := {}
static var _mats := {}


## A particle material with a 16x16 sprite. Glowing ones add light, the rest blend.
static func sprite(kind: String, glowing: bool) -> StandardMaterial3D:
	var key := "%s%d" % [kind, int(glowing)]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_texture = texture(kind)
		if glowing:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mats[key] = m
	return _mats[key]


static func texture(kind: String) -> Texture2D:
	if _tex.has(kind):
		return _tex[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var v := Vector2(x - 7.5, y - 7.5)
			var d := v.length() / 7.5
			var a := 0.0
			match kind:
				"puff":
					# A lumpy cloud with a hard-ish edge.
					var edge := 0.78 + 0.16 * sin(v.angle() * 5.0 + 1.0)
					a = clampf((edge - d) * 4.0, 0.0, 1.0) * (0.75 + rng.randf() * 0.25)
				"fire":
					a = clampf(1.15 - d * 1.2, 0.0, 1.0)
				"spark":
					# Four-pointed star.
					var cross := 1.0 - minf(1.0, absf(v.x * v.y) * 0.35 + d * 0.75)
					a = clampf(cross * 1.8, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	_tex[kind] = ImageTexture.create_from_image(img)
	return _tex[kind]


static func emitter(parent: Node3D, at: Vector3, kind: String, glowing: bool, amount: int, life: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.emitting = false
	p.local_coords = false
	p.position = at
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = sprite(kind, glowing)
	p.mesh = q
	parent.add_child(p)
	return p


static func curve(points: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 4.0
	for p: Vector2 in points:
		c.add_point(p)
	return c


static func ramp(stops: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(s: Array) -> float: return s[0]))
	g.colors = PackedColorArray(stops.map(func(s: Array) -> Color: return s[1]))
	return g


## Exhaust flame: white-hot at the pipe, orange, then a red tail that shrinks away.
static func flame(parent: Node3D, at: Vector3) -> CPUParticles3D:
	var p := emitter(parent, at, "fire", true, 16, 0.2, 0.42)
	# In the kart's own space, or the flame would be left behind at speed.
	p.local_coords = true
	p.direction = Vector3(0, 0.06, 1)
	p.spread = 7.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 4.5
	p.initial_velocity_max = 7.0
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.3
	p.scale_amount_curve = curve([Vector2(0, 0.7), Vector2(0.25, 1.1), Vector2(1, 0.15)])
	p.color_ramp = ramp([[0.0, Color(1, 1, 0.85)], [0.3, Color(1.0, 0.7, 0.2)], [0.7, Color(1.0, 0.25, 0.06, 0.8)], [1.0, Color(0.6, 0.05, 0.0, 0.0)]])
	return p


static func sparks(parent: Node3D, at: Vector3) -> CPUParticles3D:
	var p := emitter(parent, at, "spark", true, 18, 0.32, 0.34)
	p.direction = Vector3(0, 0.9, 1)
	p.spread = 38.0
	p.gravity = Vector3(0, -14, 0)
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 5.5
	p.angle_max = 90.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	p.scale_amount_curve = curve([Vector2(0, 1.0), Vector2(1, 0.2)])
	return p


static func smoke(parent: Node3D, at: Vector3) -> CPUParticles3D:
	var p := emitter(parent, at, "puff", false, 14, 0.55, 0.62)
	p.direction = Vector3(0, 0.7, 1)
	p.spread = 24.0
	p.gravity = Vector3(0, 1.2, 0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.2
	p.angle_max = 360.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	p.scale_amount_curve = curve([Vector2(0, 0.45), Vector2(1, 1.9)])
	p.color_ramp = ramp([[0.0, Color(1, 1, 1, 0.8)], [0.5, Color(1, 1, 1, 0.5)], [1.0, Color(1, 1, 1, 0.0)]])
	return p


## One-shot burst (crashes, landings, item hits). Frees itself.
static func burst(parent: Node, at: Vector3, kind: String, c: Color, amount := 18, speed := 7.0, size := 0.6, life := 0.6) -> void:
	var holder := Node3D.new()
	holder.position = at
	parent.add_child(holder)
	var p := emitter(holder, Vector3.ZERO, kind, kind != "puff", amount, life, size)
	p.one_shot = true
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 80.0
	p.gravity = Vector3(0, 1.0 if kind == "puff" else -14.0, 0)
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.angle_max = 360.0
	p.scale_amount_curve = curve([Vector2(0, 0.6), Vector2(0.3, 1.4), Vector2(1, 0.6 if kind != "puff" else 2.0)])
	p.color = c
	p.color_ramp = ramp([[0.0, Color.WHITE], [0.5, Color(1, 1, 1, 0.8)], [1.0, Color(1, 1, 1, 0.0)]])
	p.emitting = true
	holder.get_tree().create_timer(life + 0.3, false).timeout.connect(holder.queue_free)

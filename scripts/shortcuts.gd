class_name Shortcuts
extends RefCounted
## Builds each track's shortcut lane: a narrow themed path that leaves the road through
## a gap in the wall, cuts across the inside of a bend and rejoins further on. The floor
## and rails collide; gate posts mark the way in, and each style dresses the lane:
##   palms   Sunset Shores   sand path between rope fences, palms and tiki torches
##   mine    Moonlit Gorge   dirt track through timber mine frames with lanterns
##   lake    Frostbite Pass  a frozen lake between snowbanks, ice crystals around it
##   gumdrop Candy Canyon    a wafer path with gumdrops to weave between
##   data    Neon Overdrive  a service lane with glowing rails and hologram hoops
##   crypt   Spooky Funhouse a graveyard path with gravestones and flickering lanterns

const STEP := 2.0


static func build(tr: Track) -> void:
	for s: Dictionary in tr.shortcuts:
		_lane(tr, s)


## Samples along the lane: [point, right vector, distance along].
static func frames(c: Curve3D, step := STEP) -> Array:
	var out: Array = []
	var L := c.get_baked_length()
	var n := maxi(2, int(L / step))
	for i in n + 1:
		var d := L * i / n
		var p := c.sample_baked(d, true)
		var t := c.sample_baked(minf(d + 1.0, L), true) - c.sample_baked(maxf(d - 1.0, 0.0), true)
		t.y = 0.0
		t = t.normalized()
		out.append([p, t.cross(Vector3.UP).normalized(), d])
	return out


static func _lane(tr: Track, s: Dictionary) -> void:
	var style := String(s["style"])
	var c: Curve3D = s["curve"]
	var fr := frames(c)
	var look := _look(style)
	# Floor: drawn once the lane has left the road, collision along the whole lane.
	var floor_st := SurfaceTool.new()
	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left: Array = []
	var right: Array = []
	var col_l: Array = []
	var col_r: Array = []
	for f: Array in fr:
		var p: Vector3 = f[0]
		var r: Vector3 = f[1]
		left.append(p - r * Track.SC_HALF + Vector3.UP * 0.04)
		right.append(p + r * Track.SC_HALF + Vector3.UP * 0.04)
		col_l.append(p - r * (Track.SC_HALF + 0.6))
		col_r.append(p + r * (Track.SC_HALF + 0.6))
	var show: Array = []
	for i in fr.size() - 1:
		var a: Vector3 = fr[i][0]
		var b: Vector3 = fr[i + 1][0]
		show.append(tr.dist_to_track(a) > Track.ROAD_HALF + 1.6 and tr.dist_to_track(b) > Track.ROAD_HALF + 1.6)
	tr._strip_kept(floor_st, left, right, float(look["floor_u"]), show)
	floor_st.generate_normals()
	var fm := MeshInstance3D.new()
	fm.mesh = floor_st.commit()
	fm.material_override = look["floor"]
	tr.add_child(fm)
	var faces: Array = []
	var all: Array = []
	for i in fr.size() - 1:
		all.append(true)
	var dummy := SurfaceTool.new()
	dummy.begin(Mesh.PRIMITIVE_TRIANGLES)
	tr._strip_kept(dummy, col_l, col_r, 1.0, all, faces)
	tr._static_faces(PackedVector3Array(faces))
	_rails(tr, fr, look)
	_dress(tr, s, fr, style)


## Low rails on both sides where the lane is outside the main walls, with a skirt down
## to the ground and a tall invisible collision wall so nobody hops out.
static func _rails(tr: Track, fr: Array, look: Dictionary) -> void:
	var rail := SurfaceTool.new()
	rail.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap := SurfaceTool.new()
	cap.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col: Array = []
	var posts: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		var top_in: Array = []
		var bot_in: Array = []
		var top_out: Array = []
		var bot_out: Array = []
		var c_top: Array = []
		var c_bot: Array = []
		for f: Array in fr:
			var p: Vector3 = f[0]
			var r: Vector3 = f[1] * side
			var inner := p + r * (Track.SC_HALF + 0.15)
			var outer := p + r * (Track.SC_HALF + 0.55)
			top_in.append(inner + Vector3.UP * Track.SC_RAIL)
			bot_in.append(inner - Vector3.UP * 0.05)
			top_out.append(outer + Vector3.UP * Track.SC_RAIL)
			bot_out.append(Vector3(outer.x, -0.45, outer.z))
			c_top.append(inner + Vector3.UP * 4.0)
			c_bot.append(inner - Vector3.UP * 0.5)
		var keep: Array = []
		var was := false
		for i in fr.size() - 1:
			var k := tr.dist_to_track(bot_in[i]) > Track.EDGE - 1.0 and tr.dist_to_track(bot_in[i + 1]) > Track.EDGE - 1.0
			keep.append(k)
			# Gate posts where each rail starts and ends.
			if k != was:
				var at: Vector3 = bot_in[i] if k else bot_in[i]
				posts.append(Transform3D(Basis(), at))
			was = k
		if was:
			posts.append(Transform3D(Basis(), bot_in[bot_in.size() - 1]))
		tr._strip_kept(rail, top_in, bot_in, 2.0, keep)
		tr._strip_kept(rail, top_out, bot_out, 2.0, keep)
		tr._strip_kept(cap, top_in, top_out, 4.0, keep)
		var dummy := SurfaceTool.new()
		dummy.begin(Mesh.PRIMITIVE_TRIANGLES)
		tr._strip_kept(dummy, c_top, c_bot, 1.0, keep, col)
	var mesh := ArrayMesh.new()
	for pair in [[rail, look["rail"]], [cap, look["cap"]]]:
		var st: SurfaceTool = pair[0]
		st.generate_normals()
		st.set_material(pair[1])
		st.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	tr.add_child(mi)
	tr._static_faces(PackedVector3Array(col))
	var post_m: PsxMat = look["post"]
	var post_parts := [tr._mesh_part(tr._box_mesh(Vector3(0.9, 3.2, 0.9)), post_m, Transform3D(Basis(), Vector3(0, 1.6, 0)))]
	post_parts.append(tr._mesh_part(tr._ball(0.55, 1.1, 6, 3), look["post_top"], Transform3D(Basis(), Vector3(0, 3.5, 0))))
	tr._multimesh(post_parts, posts)


static func _look(style: String) -> Dictionary:
	var floor_m: PsxMat
	var rail: PsxMat
	var cap: PsxMat
	var post: PsxMat
	var post_top: PsxMat
	var floor_u := 6.0
	match style:
		"palms":
			floor_m = Retro.mat(Color.WHITE, Retro.noise_tex(Color(0.93, 0.8, 0.52), 0.08, 32, 41), Vector3(2, 2, 1))
			rail = Retro.mat(Color.WHITE, Retro.plank_tex(Color(0.62, 0.42, 0.24)), Vector3(1, 1, 1))
			cap = Retro.mat(Color(0.5, 0.33, 0.18))
			post = Retro.mat(Color.WHITE, Retro.bark_tex(Color(0.5, 0.36, 0.22)), Vector3(1, 2, 1))
			post_top = Retro.glow(Color(1.0, 0.55, 0.15), 3.0)
		"mine":
			floor_m = Retro.mat(Color.WHITE, Retro.dirt_tex(Color(0.42, 0.33, 0.27)), Vector3(2, 2, 1))
			rail = Retro.mat(Color.WHITE, Retro.rock_tex(Color(0.3, 0.27, 0.32), 71), Vector3(2, 1, 1))
			cap = Retro.mat(Color(0.25, 0.22, 0.27))
			post = Retro.mat(Color.WHITE, Retro.plank_tex(Color(0.45, 0.3, 0.18)), Vector3(1, 2, 1))
			post_top = Retro.glow(Color(1.0, 0.7, 0.3), 3.0)
		"lake":
			floor_m = Retro.mat(Color.WHITE, Retro.ice_tex(), Vector3(3, 3, 1), true)
			rail = Retro.mat(Color.WHITE, Retro.noise_tex(Color(0.92, 0.95, 1.0), 0.05, 32, 43))
			cap = Retro.mat(Color(0.97, 0.98, 1.0))
			post = Retro.mat(Color(0.55, 0.8, 0.95), null, Vector3.ONE, true)
			post_top = Retro.glow(Color(0.6, 0.9, 1.0), 2.5)
			floor_u = 10.0
		"gumdrop":
			floor_m = Retro.mat(Color.WHITE, Retro.wafer_tex(), Vector3(2, 2, 1))
			rail = Retro.mat(Color.WHITE, Retro.stripes(Color(1.0, 0.35, 0.55), Color(0.98, 0.95, 0.95)))
			cap = Retro.mat(Color(1.0, 0.85, 0.9))
			post = Retro.mat(Color.WHITE, Retro.stripes(Color(1.0, 0.3, 0.4), Color(1, 1, 1), 8), Vector3(1, 3, 1))
			post_top = Retro.mat(Color(0.5, 0.95, 0.45), null, Vector3.ONE, true)
		"data":
			floor_m = Retro.mat(Color.WHITE, Retro.neon_grid_tex(Color(1.0, 0.3, 0.85)), Vector3(2, 2, 1))
			rail = Retro.mat(Color(0.1, 0.08, 0.18), null, Vector3.ONE, true)
			cap = Retro.glow(Color(1.0, 0.3, 0.85), 2.5)
			post = Retro.mat(Color(0.12, 0.1, 0.2), null, Vector3.ONE, true)
			post_top = Retro.glow(Color(0.2, 1.0, 1.0), 3.0)
		"crypt":
			floor_m = Retro.mat(Color.WHITE, Retro.cobble_tex(Color(0.42, 0.46, 0.4)), Vector3(2, 2, 1))
			rail = Retro.mat(Color.WHITE, Retro.brick_tex(Color(0.35, 0.36, 0.38), Color(0.2, 0.2, 0.22)), Vector3(2, 1, 1))
			cap = Retro.mat(Color(0.3, 0.31, 0.33))
			post = Retro.mat(Color.WHITE, Retro.brick_tex(Color(0.3, 0.31, 0.34), Color(0.18, 0.18, 0.2)), Vector3(1, 2, 1))
			post_top = Retro.glow(Color(0.55, 1.0, 0.45), 2.5)
		_:
			floor_m = Retro.mat(Color.WHITE, Retro.dirt_tex(Color(0.5, 0.4, 0.3)), Vector3(2, 2, 1))
			rail = Retro.mat(Color(0.6, 0.6, 0.62))
			cap = Retro.mat(Color(0.7, 0.7, 0.72))
			post = Retro.mat(Color(0.5, 0.5, 0.55))
			post_top = Retro.glow(Color(1.0, 0.8, 0.3), 2.0)
	return {"floor": Retro.two_sided(floor_m), "rail": Retro.two_sided(rail), "cap": Retro.two_sided(cap),
		"post": post, "post_top": post_top, "floor_u": floor_u}


# ---------------------------------------------------------------- dressing

## Points just outside the rails on both sides, every `every` metres, skipping the
## parts that still run along the road.
static func _beside(tr: Track, fr: Array, every: float, out: float) -> Array[Transform3D]:
	var xf: Array[Transform3D] = []
	var next := 0.0
	var flip := 1.0
	for f: Array in fr:
		if float(f[2]) < next:
			continue
		var p: Vector3 = f[0]
		var r: Vector3 = f[1]
		var q := p + r * flip * (Track.SC_HALF + out)
		flip = -flip
		if tr.dist_to_track(q) < Track.EDGE + 2.0:
			continue
		next = float(f[2]) + every
		xf.append(Transform3D(Basis(Vector3.UP, randf_range(0.0, TAU)), Vector3(q.x, p.y, q.z)))
	return xf


## Frames over the middle of the lane (outside the road), every `every` metres.
static func _over(tr: Track, fr: Array, every: float) -> Array:
	var out: Array = []
	var next := 0.0
	for f: Array in fr:
		if float(f[2]) < next or tr.dist_to_track(f[0]) < Track.EDGE + 1.0:
			continue
		next = float(f[2]) + every
		out.append(f)
	return out


static func _dress(tr: Track, s: Dictionary, fr: Array, style: String) -> void:
	seed(hash(String(s["name"])))
	match style:
		"palms": _dress_palms(tr, fr)
		"mine": _dress_mine(tr, fr)
		"lake": _dress_lake(tr, fr)
		"gumdrop": _dress_gumdrop(tr, fr)
		"data": _dress_data(tr, fr)
		"crypt": _dress_crypt(tr, fr)


static func _dress_palms(tr: Track, fr: Array) -> void:
	var trunk := Retro.mat(Color.WHITE, Retro.bark_tex(Color(0.55, 0.4, 0.25)), Vector3(1, 3, 1))
	var leaf := Retro.two_sided(Retro.mat(Color.WHITE, Retro.leaf_tex(Color(0.2, 0.62, 0.22)), Vector3(2, 2, 1)))
	var parts := [tr._mesh_part(tr._cyl(0.25, 0.4, 7.0, 5), trunk, Transform3D(Basis(Vector3.FORWARD, 0.12), Vector3(0.4, 3.5, 0)))]
	for i in 5:
		var b := Basis(Vector3.UP, i * TAU / 5.0) * Basis(Vector3.RIGHT, 0.5)
		parts.append(tr._mesh_part(tr._box_mesh(Vector3(0.9, 0.08, 4.0)), leaf, Transform3D(b, Vector3(0.8, 7.0, 0) + b.z * -1.8)))
	tr._multimesh(parts, _beside(tr, fr, 11.0, 3.0))
	# Tiki torches.
	var pole := Retro.mat(Color(0.4, 0.26, 0.14))
	var flame := Retro.glow(Color(1.0, 0.5, 0.1), 3.5)
	tr._multimesh([
		tr._mesh_part(tr._cyl(0.1, 0.12, 2.4, 5), pole, Transform3D(Basis(), Vector3(0, 1.2, 0))),
		tr._mesh_part(tr._cyl(0.0, 0.3, 0.7, 5), flame, Transform3D(Basis(), Vector3(0, 2.7, 0))),
	], _beside(tr, fr, 7.0, 1.1))


static func _dress_mine(tr: Track, fr: Array) -> void:
	var timber := Retro.mat(Color.WHITE, Retro.plank_tex(Color(0.45, 0.3, 0.18)), Vector3(1, 2, 1))
	var lamp := Retro.glow(Color(1.0, 0.7, 0.3), 3.0)
	var w := Track.SC_HALF + 0.6
	var xf: Array[Transform3D] = []
	var lamps: Array[Transform3D] = []
	for f: Array in _over(tr, fr, 8.0):
		var p: Vector3 = f[0]
		var r: Vector3 = f[1]
		var b := Basis(r, Vector3.UP, r.cross(Vector3.UP))
		xf.append(Transform3D(b, p))
		lamps.append(Transform3D(b, p + Vector3.UP * 4.2 + r * (w - 0.8)))
	tr._multimesh([
		tr._mesh_part(tr._box_mesh(Vector3(0.5, 5.0, 0.5)), timber, Transform3D(Basis(), Vector3(-w, 2.5, 0))),
		tr._mesh_part(tr._box_mesh(Vector3(0.5, 5.0, 0.5)), timber, Transform3D(Basis(), Vector3(w, 2.5, 0))),
		tr._mesh_part(tr._box_mesh(Vector3(w * 2.0 + 1.0, 0.6, 0.6)), timber, Transform3D(Basis(), Vector3(0, 5.1, 0))),
	], xf)
	tr._multimesh([tr._mesh_part(tr._ball(0.3, 0.5, 6, 3), lamp, Transform3D())], lamps)
	# Mine-cart rails along the floor.
	var iron := Retro.mat(Color(0.35, 0.33, 0.36), null, Vector3.ONE, true)
	for lat: float in [-0.8, 0.8]:
		var a: Array = []
		var b2: Array = []
		var keep: Array = []
		for i in fr.size():
			var p: Vector3 = fr[i][0]
			var r: Vector3 = fr[i][1]
			a.append(p + r * (lat - 0.1) + Vector3.UP * 0.09)
			b2.append(p + r * (lat + 0.1) + Vector3.UP * 0.09)
			if i < fr.size() - 1:
				keep.append(tr.dist_to_track(p) > Track.EDGE)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tr._strip_kept(st, a, b2, 4.0, keep)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = Retro.two_sided(iron)
		tr.add_child(mi)


static func _dress_lake(tr: Track, fr: Array) -> void:
	var crystal := Retro.mat(Color(0.6, 0.85, 1.0), null, Vector3.ONE, true)
	crystal.emission_enabled = true
	crystal.emission = Color(0.15, 0.3, 0.45)
	tr._multimesh([tr._mesh_part(tr._cyl(0.0, 0.8, 3.2, 4), crystal, Transform3D(Basis(Vector3.FORWARD, 0.2), Vector3(0, 1.4, 0)))],
		_beside(tr, fr, 6.0, 2.0))
	var snow := Retro.mat(Color(0.95, 0.97, 1.0))
	tr._multimesh([tr._mesh_part(tr._ball(1.6, 1.4, 7, 3), snow, Transform3D(Basis(), Vector3(0, 0.1, 0)))], _beside(tr, fr, 5.0, 1.6))
	# A frozen-in fishing hut halfway across.
	var mid: Array = fr[fr.size() / 2]
	var p: Vector3 = mid[0]
	var r: Vector3 = mid[1]
	var at := p + r * (Track.SC_HALF + 6.0)
	if tr.dist_to_track(at) > Track.EDGE + 4.0:
		var hut := Retro.mat(Color.WHITE, Retro.plank_tex(Color(0.7, 0.25, 0.2)), Vector3(2, 1, 1))
		var b := Basis(r, Vector3.UP, r.cross(Vector3.UP))
		TrackFeatures._mi(tr, tr._box_mesh(Vector3(3.0, 2.6, 3.0)), hut, Transform3D(b, at + Vector3.UP * 1.3))
		var roof := Retro.mat(Color(0.95, 0.97, 1.0))
		TrackFeatures._mi(tr, tr._cyl(0.0, 2.6, 1.4, 4), roof, Transform3D(b * Basis(Vector3.UP, PI / 4.0), at + Vector3.UP * 3.3))


static func _dress_gumdrop(tr: Track, fr: Array) -> void:
	# Gumdrops in the lane bounce you off, so you weave between them.
	var cols := [Color(1.0, 0.25, 0.35), Color(0.35, 0.9, 0.35), Color(1.0, 0.8, 0.2), Color(0.55, 0.4, 1.0)]
	var spots := _over(tr, fr, 14.0)
	for i in spots.size():
		if i == 0 or i == spots.size() - 1:
			continue
		var p: Vector3 = spots[i][0]
		var r: Vector3 = spots[i][1]
		# Near the rails, alternating sides: a clean line through the middle stays open.
		var at := p + r * (2.6 if i % 2 == 0 else -2.6)
		tr.bumpers.append([at, 0.9])
		var m := Retro.mat(cols[i % cols.size()], Retro.noise_tex(Color(1, 1, 1), 0.08, 16, 90 + i), Vector3.ONE, true)
		TrackFeatures._mi(tr, tr._ball(0.95, 1.6, 8, 4), m, Transform3D(Basis(), at + Vector3.UP * 0.4))
	# Lollipops outside.
	var stick := Retro.mat(Color(0.97, 0.95, 0.92))
	var candy := Retro.two_sided(Retro.mat(Color.WHITE, Retro.swirl_tex(Color(1.0, 0.4, 0.6), Color(1.0, 0.95, 0.95))))
	tr._multimesh([
		tr._mesh_part(tr._cyl(0.12, 0.12, 4.0, 5), stick, Transform3D(Basis(), Vector3(0, 2.0, 0))),
		tr._mesh_part(tr._cyl(1.4, 1.4, 0.35, 10), candy, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 4.6, 0))),
	], _beside(tr, fr, 9.0, 2.2))


static func _dress_data(tr: Track, fr: Array) -> void:
	var cols := [Color(0.2, 1.0, 1.0), Color(1.0, 0.3, 0.85)]
	var i := 0
	for f: Array in _over(tr, fr, 14.0):
		var p: Vector3 = f[0]
		var r: Vector3 = f[1]
		var tm := TorusMesh.new()
		tm.inner_radius = Track.SC_HALF + 0.6
		tm.outer_radius = Track.SC_HALF + 1.0
		tm.rings = 16
		tm.ring_segments = 4
		var b := Basis(r, Vector3.UP, r.cross(Vector3.UP))
		TrackFeatures._mi(tr, tm, Retro.glow(cols[i % 2], 2.5), Transform3D(b * Basis(Vector3.RIGHT, PI / 2), p + Vector3.UP * 0.3))
		i += 1
	# Server racks blinking beside the lane.
	var rack := Retro.mat(Color.WHITE, Retro.windows_tex(Color(0.08, 0.08, 0.14), Color(0.3, 1.0, 0.6), 21), Vector3(1, 3, 1))
	tr._multimesh([tr._mesh_part(tr._box_mesh(Vector3(1.6, 4.0, 1.6)), rack, Transform3D(Basis(), Vector3(0, 2.0, 0)))],
		_beside(tr, fr, 8.0, 2.0))


static func _dress_crypt(tr: Track, fr: Array) -> void:
	var stone := Retro.mat(Color.WHITE, Retro.rock_tex(Color(0.5, 0.52, 0.55), 77), Vector3(1, 1, 1))
	tr._multimesh([
		tr._mesh_part(tr._box_mesh(Vector3(1.0, 1.4, 0.3)), stone, Transform3D(Basis(Vector3.FORWARD, 0.08), Vector3(0, 0.6, 0))),
		tr._mesh_part(tr._cyl(0.5, 0.5, 0.3, 8), stone, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 1.3, 0))),
	], _beside(tr, fr, 4.0, 1.8))
	var bark := Retro.mat(Color.WHITE, Retro.bark_tex(Color(0.22, 0.18, 0.16)), Vector3(1, 3, 1))
	tr._multimesh([
		tr._mesh_part(tr._cyl(0.15, 0.4, 6.0, 5), bark, Transform3D(Basis(Vector3.FORWARD, 0.15), Vector3(0.3, 3.0, 0))),
		tr._mesh_part(tr._cyl(0.05, 0.14, 3.0, 4), bark, Transform3D(Basis(Vector3.FORWARD, 0.9), Vector3(1.4, 5.0, 0))),
		tr._mesh_part(tr._cyl(0.05, 0.14, 2.4, 4), bark, Transform3D(Basis(Vector3.FORWARD, -0.8), Vector3(-0.7, 4.4, 0))),
	], _beside(tr, fr, 13.0, 4.5))
	# Lanterns on the rail that flicker.
	for f: Array in _over(tr, fr, 12.0):
		var p: Vector3 = f[0]
		var r: Vector3 = f[1]
		var l := OmniLight3D.new()
		l.light_color = Color(0.55, 1.0, 0.45)
		l.light_energy = 1.4
		l.omni_range = 8.0
		l.position = p + r * (Track.SC_HALF + 0.35) + Vector3.UP * 1.6
		tr.add_child(l)
		tr.flickers.append(l)
		TrackFeatures._mi(tr, tr._ball(0.25, 0.4, 6, 3), Retro.glow(Color(0.55, 1.0, 0.45), 3.0), Transform3D(Basis(), l.position))

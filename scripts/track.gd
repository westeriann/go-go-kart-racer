class_name Track
extends Node3D
## Builds a whole race track from a loop of control points: one spline drives the road
## mesh, collision, walls, the AI racing line, lap progress, items and scenery.

const ROAD_HALF := 7.0
const CURB := 1.2
const SHOULDER := 6.0
const EDGE := ROAD_HALF + CURB + SHOULDER
const WALL_H := 1.1
const STEP := 2.0

var data: Dictionary
var curve := Curve3D.new()
var length := 0.0
var item_offsets: Array[float] = []
var pads: Array = []          # [offset, lat_min, lat_max, length]
var ramp: Array = []          # [offset, lat_min, lat_max, length, height]
var minimap_points := PackedVector2Array()
var pad_materials: Array[StandardMaterial3D] = []
var water_mat: StandardMaterial3D
var _rng := RandomNumberGenerator.new()


func build(d: Dictionary) -> void:
	data = d
	_rng.seed = hash(d["name"])
	_make_curve(d["points"])
	for f in d["items"]:
		item_offsets.append(float(f) * length)
	for p in d["pads"]:
		pads.append([float(p[0]) * length, float(p[1]), float(p[2]), 9.0])
	var r: Array = d["ramp"]
	ramp = [float(r[0]), float(r[1]), float(r[2]), 9.0, 2.0]
	_build_surface()
	_build_walls()
	_build_ground()
	_build_start()
	_build_pads()
	_build_ramp()
	_build_decor()
	for i in int(length / 8.0):
		var p := point_at(i * 8.0)
		minimap_points.append(Vector2(p.x, p.z))
	minimap_points.append(minimap_points[0])


func _process(delta: float) -> void:
	for m in pad_materials:
		m.uv1_offset.y -= delta * 1.6
	if water_mat:
		water_mat.uv1_offset += Vector3(delta * 0.01, delta * 0.004, 0)


# ---------------------------------------------------------------- queries

func _make_curve(points: Array) -> void:
	curve.bake_interval = 0.5
	var n := points.size()
	for i in n + 1:
		var p: Vector3 = points[i % n]
		var prev: Vector3 = points[(i - 1 + n) % n]
		var nxt: Vector3 = points[(i + 1) % n]
		var t := (nxt - prev) * 0.5
		curve.add_point(p, -t / 3.0, t / 3.0)
	length = curve.get_baked_length()


func wrap_off(o: float) -> float:
	return fposmod(o, length)


## Shortest signed distance along the loop.
func wrap_delta(d: float) -> float:
	return fposmod(d + length * 0.5, length) - length * 0.5


func point_at(o: float) -> Vector3:
	return curve.sample_baked(wrap_off(o), true)


func tangent_at(o: float) -> Vector3:
	return (point_at(o + 1.0) - point_at(o - 1.0)).normalized()


func right_at(o: float) -> Vector3:
	var t := tangent_at(o)
	var r := t.cross(Vector3.UP)
	r.y = 0.0
	return r.normalized()


func basis_at(o: float) -> Basis:
	var t := tangent_at(o)
	t.y = 0.0
	t = t.normalized()
	var r := t.cross(Vector3.UP).normalized()
	return Basis(r, Vector3.UP, -t)


func yaw_at(o: float) -> float:
	var t := tangent_at(o)
	return atan2(-t.x, -t.z)


func offset_of(pos: Vector3) -> float:
	return curve.get_closest_offset(pos)


func lateral_of(pos: Vector3, o: float) -> float:
	return (pos - point_at(o)).dot(right_at(o))


func dist_to_track(pos: Vector3) -> float:
	var q := curve.get_closest_point(Vector3(pos.x, pos.y, pos.z))
	return Vector2(pos.x - q.x, pos.z - q.z).length()


# ---------------------------------------------------------------- geometry

func _build_surface() -> void:
	var lats := [-EDGE, -(ROAD_HALF + CURB), -ROAD_HALF, ROAD_HALF, ROAD_HALF + CURB, EDGE]
	var grass := Retro.mat(Color.WHITE, Retro.noise_tex(data["grass"], 0.06, 32, 3))
	var curb_m := Retro.mat(Color.WHITE, Retro.stripes(data["wall_a"], Color(0.95, 0.95, 0.95)))
	var road := Retro.mat(Color.WHITE, Retro.asphalt(data["road"]))
	var mats := [grass, curb_m, road, curb_m, grass]
	var vscale := [1.0 / 6.0, 1.0 / 2.4, 1.0 / 14.0, 1.0 / 2.4, 1.0 / 6.0]
	var n := int(ceil(length / STEP))
	var rows: Array = []
	for i in n + 1:
		var o := length * i / n
		var p := point_at(o)
		var r := right_at(o)
		var row := PackedVector3Array()
		for lat in lats:
			row.append(p + r * float(lat))
		rows.append(row)
	var faces := PackedVector3Array()
	var mesh := ArrayMesh.new()
	var seg := length / n
	for s in 5:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in n:
			var ra: PackedVector3Array = rows[i]
			var rb: PackedVector3Array = rows[i + 1]
			var a := ra[s]
			var b := ra[s + 1]
			var c := rb[s]
			var d := rb[s + 1]
			var v0: float = i * seg * vscale[s]
			var v1: float = (i + 1) * seg * vscale[s]
			_v(st, a, Vector2(0, v0))
			_v(st, c, Vector2(0, v1))
			_v(st, b, Vector2(1, v0))
			_v(st, b, Vector2(1, v0))
			_v(st, c, Vector2(0, v1))
			_v(st, d, Vector2(1, v1))
			faces.append_array(PackedVector3Array([a, c, b, b, c, d]))
		st.generate_normals()
		st.set_material(mats[s])
		st.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)
	_static_faces(faces)


func _v(st: SurfaceTool, p: Vector3, uv: Vector2) -> void:
	st.set_uv(uv)
	st.add_vertex(p)


func _static_faces(faces: PackedVector3Array) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


## A strip of quads between two polylines (double-sided material assumed).
func _strip(st: SurfaceTool, a: Array, b: Array, u_len: float, faces = null) -> void:
	var dist := 0.0
	for i in a.size() - 1:
		var step := (a[i + 1] as Vector3).distance_to(a[i])
		var u0 := dist / u_len
		var u1 := (dist + step) / u_len
		dist += step
		var p0: Vector3 = a[i]
		var p1: Vector3 = a[i + 1]
		var q0: Vector3 = b[i]
		var q1: Vector3 = b[i + 1]
		_v(st, p0, Vector2(u0, 0))
		_v(st, p1, Vector2(u1, 0))
		_v(st, q0, Vector2(u0, 1))
		_v(st, q0, Vector2(u0, 1))
		_v(st, p1, Vector2(u1, 0))
		_v(st, q1, Vector2(u1, 1))
		if faces is Array:
			faces.append_array([p0, p1, q0, q0, p1, q1])


func _build_walls() -> void:
	var wall_m := Retro.two_sided(Retro.mat(Color.WHITE, Retro.wall_tex(data["wall_a"], data["wall_b"])))
	var cap_m := Retro.two_sided(Retro.mat(Color(0.85, 0.85, 0.88)))
	var skirt_m := Retro.two_sided(Retro.mat(Color.WHITE, Retro.noise_tex(Color(data["ground"]).darkened(0.35), 0.08, 16, 9), Vector3(1, 1, 1)))
	var n := int(ceil(length / STEP))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap := SurfaceTool.new()
	cap.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skirt := SurfaceTool.new()
	skirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col: Array = []
	for side: float in [-1.0, 1.0]:
		var top_in: Array = []
		var bot_in: Array = []
		var top_out: Array = []
		var bot_out: Array = []
		var ground_out: Array = []
		var col_top: Array = []
		var col_bot: Array = []
		for i in n + 1:
			var o := length * i / n
			var p := point_at(o)
			var r := right_at(o) * side
			var inner := p + r * EDGE
			var outer := p + r * (EDGE + 0.5)
			top_in.append(inner + Vector3.UP * WALL_H)
			bot_in.append(inner - Vector3.UP * 0.05)
			top_out.append(outer + Vector3.UP * WALL_H)
			bot_out.append(Vector3(outer.x, -0.35, outer.z))
			ground_out.append(outer + Vector3.UP * WALL_H)
			col_top.append(inner + Vector3.UP * 4.0)
			col_bot.append(inner - Vector3.UP * 0.5)
		_strip(st, top_in, bot_in, 2.0)
		_strip(cap, top_in, top_out, 4.0)
		_strip(skirt, top_out, bot_out, 4.0)
		var dummy := SurfaceTool.new()
		dummy.begin(Mesh.PRIMITIVE_TRIANGLES)
		_strip(dummy, col_top, col_bot, 1.0, col)
	var mesh := ArrayMesh.new()
	for pair in [[st, wall_m], [cap, cap_m], [skirt, skirt_m]]:
		var s: SurfaceTool = pair[0]
		s.generate_normals()
		s.set_material(pair[1])
		s.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)
	_static_faces(PackedVector3Array(col))


func _build_ground() -> void:
	var center := Vector3.ZERO
	var pts: Array = data["points"]
	for p in pts:
		center += p
	center /= pts.size()
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2400, 2400)
	pm.subdivide_width = 24
	pm.subdivide_depth = 24
	g.mesh = pm
	g.material_override = Retro.mat(Color.WHITE, Retro.noise_tex(data["ground"], 0.05, 32, 5), Vector3(300, 300, 1))
	g.position = Vector3(center.x, -0.4, center.z)
	add_child(g)
	if data["theme"] == "beach":
		var w := MeshInstance3D.new()
		var wm := PlaneMesh.new()
		wm.size = Vector2(2400, 2400)
		w.mesh = wm
		water_mat = Retro.mat(Color.WHITE, Retro.noise_tex(Color(0.1, 0.55, 0.85), 0.06, 32, 11), Vector3(220, 220, 1), true)
		water_mat.emission_enabled = true
		water_mat.emission = Color(0.05, 0.2, 0.35)
		w.material_override = water_mat
		w.position = Vector3(-1350, -0.3, 0)
		add_child(w)


func _quad_on_track(o: float, len_m: float, lat0: float, lat1: float, lift: float, m: Material, v_len: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := maxi(1, int(len_m / 1.0))
	var a: Array = []
	var b: Array = []
	for i in steps + 1:
		var oo := o + len_m * i / steps
		var p := point_at(oo) + Vector3.UP * lift
		var r := right_at(oo)
		a.append(p + r * lat0)
		b.append(p + r * lat1)
	# u along the track here, so rotate: use the strip with u = along, v = across
	_strip(st, a, b, v_len)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	add_child(mi)


func _build_start() -> void:
	var chk := Retro.two_sided(Retro.unshaded(Color.WHITE, Retro.checker(Color(0.05, 0.05, 0.05), Color.WHITE, 2, 8), Vector3(1, 7, 1)))
	_quad_on_track(-1.0, 2.0, -ROAD_HALF, ROAD_HALF, 0.03, chk, 2.0)
	var b := basis_at(0.0)
	var p := point_at(0.0)
	var pillar_m := Retro.mat(Color(0.9, 0.9, 0.95), null, Vector3.ONE, true)
	for side: float in [-1.0, 1.0]:
		var pil := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.2, 8.0, 1.2)
		pil.mesh = bm
		pil.material_override = pillar_m
		pil.transform = Transform3D(b, p + b.x * side * (EDGE + 1.0) + Vector3.UP * 4.0)
		add_child(pil)
	var banner := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(EDGE * 2.0 + 3.2, 1.8, 0.5)
	banner.mesh = bb
	banner.material_override = Retro.mat(data["wall_a"], null, Vector3.ONE, true)
	banner.transform = Transform3D(b, p + Vector3.UP * 7.4)
	add_child(banner)
	for face: float in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = "POCKET ROCKET RALLY"
		l.font = Retro.font()
		l.font_size = 120
		l.pixel_size = 0.01
		l.outline_size = 24
		l.outline_modulate = Color(0.05, 0.05, 0.2)
		l.modulate = Color(1, 0.95, 0.3)
		var lb := b if face > 0 else b * Basis(Vector3.UP, PI)
		l.transform = Transform3D(lb, p + Vector3.UP * 7.4 + b.z * 0.27 * face)
		add_child(l)


func _build_pads() -> void:
	for pad in pads:
		var m := Retro.two_sided(Retro.unshaded(Color.WHITE, Retro.chevron(Color(1.0, 0.45, 0.05), Color(1.0, 0.95, 0.3)), Vector3(1, 1, 1)))
		m.emission_enabled = true
		m.emission = Color(1.0, 0.6, 0.1)
		m.emission_energy_multiplier = 0.8
		pad_materials.append(m)
		# u runs along the pad: one chevron per 3 m.
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var o: float = pad[0]
		var len_m: float = pad[3]
		var steps := int(len_m)
		var width: float = pad[2] - pad[1]
		for i in steps:
			var o0 := o + len_m * i / steps
			var o1 := o + len_m * (i + 1) / steps
			var p0 := point_at(o0) + Vector3.UP * 0.04
			var p1 := point_at(o1) + Vector3.UP * 0.04
			var r0 := right_at(o0)
			var r1 := right_at(o1)
			var a0 := p0 + r0 * float(pad[1])
			var b0 := p0 + r0 * float(pad[2])
			var a1 := p1 + r1 * float(pad[1])
			var b1 := p1 + r1 * float(pad[2])
			var v0 := (len_m * i / steps) / 3.0
			var v1 := (len_m * (i + 1) / steps) / 3.0
			var uw := width / 3.0
			_v(st, a0, Vector2(0, v0))
			_v(st, a1, Vector2(0, v1))
			_v(st, b0, Vector2(uw, v0))
			_v(st, b0, Vector2(uw, v0))
			_v(st, a1, Vector2(0, v1))
			_v(st, b1, Vector2(uw, v1))
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		add_child(mi)


func _build_ramp() -> void:
	var o: float = ramp[0]
	var l0: float = ramp[1]
	var l1: float = ramp[2]
	var len_m: float = ramp[3]
	var h: float = ramp[4]
	var p0 := point_at(o)
	var p1 := point_at(o + len_m)
	var r0 := right_at(o)
	var r1 := right_at(o + len_m)
	var bl := p0 + r0 * l0 - Vector3.UP * 0.05
	var br := p0 + r0 * l1 - Vector3.UP * 0.05
	var fl := p1 + r1 * l0 + Vector3.UP * h
	var fr := p1 + r1 * l1 + Vector3.UP * h
	var flb := p1 + r1 * l0 - Vector3.UP * 0.05
	var frb := p1 + r1 * l1 - Vector3.UP * 0.05
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := [
		[bl, fl, br, Vector2(0, 0), Vector2(0, 3), Vector2(2, 0)],
		[br, fl, fr, Vector2(2, 0), Vector2(0, 3), Vector2(2, 3)],
		[fl, flb, fr, Vector2(0, 0), Vector2(0, 0.6), Vector2(2, 0)],
		[fr, flb, frb, Vector2(2, 0), Vector2(0, 0.6), Vector2(2, 0.6)],
		[bl, flb, fl, Vector2(0, 0), Vector2(3, 0), Vector2(3, 0.6)],
		[br, fr, frb, Vector2(0, 0), Vector2(3, 0.6), Vector2(3, 0)],
	]
	for t in tris:
		_v(st, t[0], t[3])
		_v(st, t[1], t[4])
		_v(st, t[2], t[5])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Retro.two_sided(Retro.mat(Color.WHITE, Retro.hazard()))
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([bl, br, fl, fr, flb, frb])
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


# ---------------------------------------------------------------- scenery

func _mesh_part(mesh: Mesh, m: Material, local: Transform3D) -> Array:
	return [mesh, m, local]


func _scatter(parts: Array, count: int, near: float, far: float, smin: float, smax: float) -> void:
	var xforms: Array[Transform3D] = []
	var tries := 0
	while xforms.size() < count and tries < count * 25:
		tries += 1
		var o := _rng.randf() * length
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var lat := side * (EDGE + near + _rng.randf() * (far - near))
		var p := point_at(o) + right_at(o) * lat
		p.y = -0.4
		if dist_to_track(p) < EDGE + near * 0.7:
			continue
		if data["theme"] == "beach" and p.x < -140.0:
			continue
		var s := _rng.randf_range(smin, smax)
		xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), p))
	_multimesh(parts, xforms)


func _multimesh(parts: Array, xforms: Array[Transform3D]) -> void:
	for part in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]
		mm.instance_count = xforms.size()
		var local: Transform3D = part[2]
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i] * local)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = part[1]
		add_child(mmi)


func _cyl(top: float, bottom: float, h: float, seg := 6) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


func _ball(r: float, hgt: float, seg := 7, rings := 3) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = hgt
	s.radial_segments = seg
	s.rings = rings
	return s


func _build_decor() -> void:
	var night: bool = data["night"]
	var lamp_head := Retro.glow(Color(1.0, 0.85, 0.5) if not night else Color(0.6, 0.85, 1.0), 3.0 if night else 1.2)
	var pole_m := Retro.mat(Color(0.3, 0.3, 0.35))
	# Lamp posts just outside both walls.
	var lamps: Array[Transform3D] = []
	var o := 0.0
	while o < length:
		for side: float in [-1.0, 1.0]:
			var p := point_at(o) + right_at(o) * side * (EDGE + 1.4)
			lamps.append(Transform3D(Basis(), Vector3(p.x, p.y - 0.4, p.z)))
		o += 36.0 if night else 70.0
	_multimesh([
		_mesh_part(_cyl(0.12, 0.16, 6.0), pole_m, Transform3D(Basis(), Vector3(0, 3.0, 0))),
		_mesh_part(_ball(0.45, 0.9, 6, 3), lamp_head, Transform3D(Basis(), Vector3(0, 6.2, 0))),
	], lamps)
	if night:
		var trunk := Retro.mat(Color(0.25, 0.18, 0.15))
		var pine := Retro.mat(Color(0.12, 0.32, 0.3))
		_scatter([
			_mesh_part(_cyl(0.25, 0.35, 2.0), trunk, Transform3D(Basis(), Vector3(0, 1.0, 0))),
			_mesh_part(_cyl(0.0, 2.4, 6.0), pine, Transform3D(Basis(), Vector3(0, 4.6, 0))),
			_mesh_part(_cyl(0.0, 1.8, 4.0), pine, Transform3D(Basis(), Vector3(0, 7.0, 0))),
		], 260, 4.0, 90.0, 0.7, 1.4)
		var crystal_a := Retro.glow(Color(0.3, 0.95, 1.0), 2.5)
		var crystal_b := Retro.glow(Color(1.0, 0.35, 0.9), 2.5)
		_scatter([_mesh_part(_cyl(0.0, 0.9, 3.5, 4), crystal_a, Transform3D(Basis(Vector3.FORWARD, 0.25), Vector3(0, 1.4, 0)))], 50, 3.0, 40.0, 0.6, 1.6)
		_scatter([_mesh_part(_cyl(0.0, 0.7, 2.6, 4), crystal_b, Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(0, 1.0, 0)))], 50, 3.0, 40.0, 0.6, 1.6)
		_ring_of_cliffs(Color(0.2, 0.16, 0.3), 260.0, 50, 40.0, 110.0)
	else:
		var trunk := Retro.mat(Color(0.55, 0.38, 0.22))
		var leaf := Retro.mat(Color(0.25, 0.65, 0.25))
		_scatter([
			_mesh_part(_cyl(0.22, 0.38, 7.0), trunk, Transform3D(Basis(Vector3.FORWARD, 0.12), Vector3(0.3, 3.5, 0))),
			_mesh_part(_ball(2.6, 1.6, 7, 3), leaf, Transform3D(Basis(), Vector3(0.75, 7.2, 0))),
		], 160, 4.0, 80.0, 0.8, 1.3)
		var umb_a := Retro.two_sided(Retro.mat(Color(1.0, 0.3, 0.35)))
		var umb_b := Retro.two_sided(Retro.mat(Color(0.2, 0.6, 1.0)))
		var pole := Retro.mat(Color(0.95, 0.95, 0.95))
		for um in [umb_a, umb_b]:
			_scatter([
				_mesh_part(_cyl(0.05, 0.05, 2.4), pole, Transform3D(Basis(), Vector3(0, 1.2, 0))),
				_mesh_part(_cyl(0.0, 1.6, 0.7, 8), um, Transform3D(Basis(), Vector3(0, 2.5, 0))),
			], 30, 3.0, 50.0, 0.9, 1.2)
		var rock := Retro.mat(Color(0.6, 0.55, 0.5))
		_scatter([_mesh_part(_ball(1.5, 1.8, 5, 3), rock, Transform3D(Basis(), Vector3(0, 0.3, 0)))], 70, 3.0, 70.0, 0.6, 2.2)
		_ring_of_cliffs(Color(0.45, 0.55, 0.35), 320.0, 36, 30.0, 70.0)
	_build_billboards()
	_build_grandstand()


func _ring_of_cliffs(c: Color, radius: float, count: int, hmin: float, hmax: float) -> void:
	var center := Vector3.ZERO
	var pts: Array = data["points"]
	for p in pts:
		center += p
	center /= pts.size()
	var m := Retro.mat(c)
	var xf: Array[Transform3D] = []
	for i in count:
		var a := TAU * i / count + _rng.randf() * 0.1
		var p := center + Vector3(cos(a), 0, sin(a)) * (radius + _rng.randf() * 80.0)
		if data["theme"] == "beach" and p.x < -150.0:
			continue
		var h := _rng.randf_range(hmin, hmax)
		var w := _rng.randf_range(35.0, 70.0)
		xf.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(w, h, w)), Vector3(p.x, -0.4 + h * 0.5, p.z)))
	_multimesh([_mesh_part(_cyl(0.25, 1.0, 1.0, 6), m, Transform3D())], xf)


func _build_billboards() -> void:
	var brands := ["TURBO SODA", "GUMBALL CO.", "ZOOM JUICE", "MEGA BYTES", "SKYLINE FM"]
	var colors := [Color(1, 0.4, 0.1), Color(1, 0.35, 0.75), Color(0.2, 0.8, 0.3), Color(0.25, 0.5, 1.0), Color(0.95, 0.8, 0.1)]
	var post := Retro.mat(Color(0.35, 0.35, 0.4))
	for i in 5:
		var o := length * (0.12 + i * 0.19)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var b := basis_at(o)
		var p := point_at(o) + b.x * side * (EDGE + 6.0)
		# +Z of the board faces the track so the front label reads from the road.
		var face_b := Basis.looking_at(b.x * side, Vector3.UP)
		var board := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(12.0, 4.0, 0.4)
		board.mesh = bm
		board.material_override = Retro.mat(colors[i], null, Vector3.ONE, true)
		board.transform = Transform3D(face_b, Vector3(p.x, p.y + 5.0, p.z))
		add_child(board)
		for px: float in [-4.0, 4.0]:
			var pm := MeshInstance3D.new()
			pm.mesh = _cyl(0.2, 0.2, 5.0)
			pm.material_override = post
			pm.position = Vector3(p.x, p.y + 2.1, p.z) + face_b.x * px
			add_child(pm)
		for face: float in [1.0, -1.0]:
			var l := Label3D.new()
			l.text = brands[i]
			l.font = Retro.font()
			l.font_size = 140
			l.pixel_size = 0.01
			l.outline_size = 28
			l.modulate = Color.WHITE
			l.outline_modulate = Color(0.05, 0.05, 0.15)
			var lb := face_b if face > 0 else face_b * Basis(Vector3.UP, PI)
			l.transform = Transform3D(lb, Vector3(p.x, p.y + 5.0, p.z) + face_b.z * 0.22 * face)
			add_child(l)


func _build_grandstand() -> void:
	# Segments follow the curve, on the outside of the first bend, so the stand
	# never cuts into the road.
	var bend := tangent_at(0.0).signed_angle_to(tangent_at(50.0), Vector3.UP)
	var side := 1.0 if bend > 0.0 else -1.0
	var stand_m := Retro.mat(Color(0.75, 0.75, 0.8))
	var roof_m := Retro.mat(data["wall_a"], null, Vector3.ONE, true)
	var seg_len := 4.0
	var segs := 9
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var cm := BoxMesh.new()
	cm.size = Vector3(0.5, 0.9, 0.5)
	mm.mesh = cm
	mm.instance_count = segs * 4 * 3
	var idx := 0
	for s in segs:
		var o := -6.0 + s * seg_len + seg_len * 0.5
		var b := basis_at(o)
		var out := b.x * side
		var base := point_at(o) + out * (EDGE + 3.5)
		for k in 4:
			var step := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(2.0, 1.0 + k * 1.0, seg_len + 0.3)
			step.mesh = bm
			step.material_override = stand_m
			step.transform = Transform3D(b, base + out * (k * 2.0) + Vector3.UP * (0.1 + k * 0.5))
			add_child(step)
			for j in 3:
				var pos := base + out * (k * 2.0) + Vector3.UP * (1.05 + k * 1.0) + b.z * (-1.3 + j * 1.3 + _rng.randf() * 0.2)
				mm.set_instance_transform(idx, Transform3D(b, pos))
				mm.set_instance_color(idx, Color.from_hsv(_rng.randf(), 0.7, 0.95))
				idx += 1
		var roof := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(10.0, 0.4, seg_len + 0.3)
		roof.mesh = rm
		roof.material_override = roof_m
		roof.transform = Transform3D(b, base + out * 3.0 + Vector3.UP * 8.0)
		add_child(roof)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var crowd_m := Retro.mat(Color.WHITE)
	crowd_m.vertex_color_use_as_albedo = true
	mmi.material_override = crowd_m
	add_child(mmi)
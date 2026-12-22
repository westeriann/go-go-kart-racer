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
## Shortcut lanes are narrower than the road and have low rails.
const SC_HALF := 3.4
const SC_RAIL := 0.9

var data: Dictionary
var curve := Curve3D.new()
var length := 0.0
var item_offsets: Array[float] = []
var pads: Array = []          # [offset, lat_min, lat_max, length]
var ramp: Array = []          # [offset, lat_min, lat_max, length, height]
var minimap_points := PackedVector2Array()
var pad_materials: Array[PsxMat] = []
var water_mat: PsxMat
var terrain := Terrain.new()
var mirror := false
## Conveyor belts: [offset, length, sideways push in m/s].
var conveyors: Array = []
var conveyor_materials: Array[PsxMat] = []
var hazard_nodes: Array[TrackHazard] = []
var _spinners: Array[Node3D] = []
## Set pieces (see TrackFeatures). Patches: [offset, length, lat_min, lat_max, kind].
var patches: Array = []
## Gumdrop bumpers: [centre, radius].
var bumpers: Array = []
## Boost arches: [offset, lateral].
var rings: Array = []
## Materials whose texture slides: [material, uv speed].
var scrollers: Array = []
## Things that turn: [node, axis, rad/s].
var spinners: Array = []
## Lamps that flicker (haunted tunnel).
var flickers: Array[Node3D] = []
## Stretches kept clear of scattered scenery (water, gorge): [offset, length].
var clear_zones: Array = []
## Shortcut lanes: {"curve", "o0", "o1", "side", "style", "name", "kind", "drag", "length"}.
var shortcuts: Array[Dictionary] = []
var _mx := 1.0
var _rng := RandomNumberGenerator.new()


## Mirror mode flips the whole layout left to right.
func build(d: Dictionary, mirrored := false) -> void:
	data = d
	mirror = mirrored
	_mx = -1.0 if mirrored else 1.0
	_rng.seed = hash(d["name"])
	var pts: Array = []
	for p: Vector3 in d["points"]:
		pts.append(Vector3(p.x * _mx, p.y, p.z))
	_make_curve(pts)
	for f in d["items"]:
		item_offsets.append(float(f) * length)
	for p in d["pads"]:
		var l0 := float(p[1]) * _mx
		var l1 := float(p[2]) * _mx
		pads.append([float(p[0]) * length, minf(l0, l1), maxf(l0, l1), 9.0])
	var r: Array = d["ramp"]
	var r0 := float(r[1]) * _mx
	var r1 := float(r[2]) * _mx
	ramp = [float(r[0]), minf(r0, r1), maxf(r0, r1), 9.0, 2.0]
	_plan_shortcuts()
	terrain.setup(self)
	_build_surface()
	_build_walls()
	Shortcuts.build(self)
	_build_ground()
	_build_start()
	_build_pads()
	_build_ramp()
	_build_hazards()
	TrackFeatures.build(self)
	_build_decor()
	for i in int(length / 8.0):
		var p := point_at(i * 8.0)
		minimap_points.append(Vector2(p.x, p.z))
	minimap_points.append(minimap_points[0])


func _process(delta: float) -> void:
	for m in pad_materials:
		m.uv1_offset.y -= delta * 1.6
	for i in conveyor_materials.size():
		conveyor_materials[i].uv1_offset.y -= delta * absf(float(conveyors[i][2])) * 0.3
	if water_mat:
		water_mat.uv1_offset += Vector3(delta * 0.01, delta * 0.004, 0)
	for s in _spinners:
		s.rotate_object_local(Vector3.FORWARD, delta * 0.25)
	for s: Array in scrollers:
		(s[0] as PsxMat).uv1_offset += (s[1] as Vector3) * delta
	for s: Array in spinners:
		(s[0] as Node3D).rotate(s[1], float(s[2]) * delta)
	for l in flickers:
		if _rng.randf() < 0.04:
			l.visible = not l.visible or _rng.randf() < 0.5


## +1 normally, -1 in mirror mode (for lateral positions written in track data).
func mirror_sign() -> float:
	return _mx


## The special surface under a spot: ice, sand, mud, caramel, or an empty string.
func surface_at(o: float, lat: float) -> String:
	for p: Array in patches:
		var d := wrap_delta(o - float(p[0]))
		if d >= 0.0 and d <= float(p[1]) and lat >= float(p[2]) - 0.5 and lat <= float(p[3]) + 0.5:
			return String(p[4])
	return ""


## Track data "shortcut": [from, to, style, name, surface]. The lane cuts across the
## inside of the bend between the two fractions. Lanes are narrow and full of hazards,
## so they are only a little quicker unless you carry a boost through them.
func _plan_shortcuts() -> void:
	var sc: Array = data.get("shortcut", [])
	if sc.is_empty():
		return
	var o0 := float(sc[0]) * length
	var o1 := float(sc[1]) * length
	var c := shortcut_curve(o0, o1)
	var plen := c.get_baked_length()
	shortcuts.append({"curve": c, "o0": o0, "o1": o1, "side": float(c.get_meta("side")), "style": String(sc[2]),
		"name": String(sc[3]), "kind": String(sc[4]), "length": plen,
		"drag": 1.0})


## The shortcut lane under a position, or an empty dictionary.
func shortcut_at(pos: Vector3, margin := 0.3) -> Dictionary:
	for s: Dictionary in shortcuts:
		var q := (s["curve"] as Curve3D).get_closest_point(pos)
		if Vector2(pos.x - q.x, pos.z - q.z).length() <= SC_HALF + margin:
			return s
	return {}


## True when scenery at `pos` would stand in (or within `extra` metres of) a shortcut lane.
func near_shortcut(pos: Vector3, extra: float) -> bool:
	return not shortcut_at(pos, extra).is_empty()


func in_clear_zone(o: float) -> bool:
	for z: Array in clear_zones:
		var d := wrap_delta(o - float(z[0]))
		if d >= 0.0 and d <= float(z[1]):
			return true
	return false


func _build_hazards() -> void:
	var i := 0
	for h: Array in data.get("hazards", []):
		if h[0] == "conveyor":
			var o := float(h[1]) * length
			var len_m := float(h[2])
			var push := float(h[3]) * _mx
			conveyors.append([o, len_m, push])
			var m := Retro.two_sided(Retro.unshaded(Color.WHITE, Retro.chevron(Color(0.95, 0.35, 0.6), Color(1.0, 0.95, 0.98)), Vector3(1, 4, 1)))
			conveyor_materials.append(m)
			var a := -ROAD_HALF if push > 0.0 else ROAD_HALF
			_quad_on_track(o, len_m, a, -a, 0.035, m, 3.5)
			# Yellow-black edges so the belt reads from a distance.
			var edge := Retro.two_sided(Retro.unshaded(Color.WHITE, Retro.hazard(), Vector3(1, 1, 1)))
			_quad_on_track(o - 1.0, 1.0, -ROAD_HALF, ROAD_HALF, 0.04, edge, 1.0)
			_quad_on_track(o + len_m, 1.0, -ROAD_HALF, ROAD_HALF, 0.04, edge, 1.0)
		else:
			var hz := TrackHazard.new()
			add_child(hz)
			hz.setup(self, h[0], float(h[1]), i * 1.7)
			hazard_nodes.append(hz)
		i += 1


## Sideways push from a conveyor belt at this spot (m/s along right_at), or 0.
func conveyor_push(o: float, lat: float) -> float:
	if absf(lat) > ROAD_HALF:
		return 0.0
	for c: Array in conveyors:
		var d := wrap_delta(o - float(c[0]))
		if d >= 0.0 and d <= float(c[1]):
			return float(c[2])
	return 0.0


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


## A shortcut path from inside the road at o0 to inside the road at o1, bowing across
## the inside of the bend. The ends run along the road so the fork reads as a lane.
func shortcut_curve(o0: float, o1: float) -> Curve3D:
	var mid := (o0 + o1) * 0.5
	var chord_mid := (point_at(o0) + point_at(o1)) * 0.5
	var side := 1.0 if lateral_of(chord_mid, mid) >= 0.0 else -1.0
	var lat := side * (ROAD_HALF - 2.5)
	var a := point_at(o0) + right_at(o0) * lat
	var b := point_at(o1) + right_at(o1) * lat
	var h := a.distance_to(b) * 0.26
	var c := Curve3D.new()
	c.bake_interval = 1.0
	c.add_point(a, Vector3.ZERO, tangent_at(o0) * h)
	c.add_point(b, -tangent_at(o1) * h, Vector3.ZERO)
	c.set_meta("side", side)
	return c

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
	var grass := Retro.mat(Color.WHITE, Retro.noise_tex(data["grass"], 0.11, 32, 3))
	var curb_m := Retro.mat(Color.WHITE, Retro.stripes(data["wall_a"], Color(0.95, 0.95, 0.95)))
	var road: PsxMat
	match String(data["theme"]):
		"night": road = Retro.mat(Color.WHITE, Retro.dirt_tex(Color(0.42, 0.34, 0.4)), Vector3(2, 2, 1))
		"snow": road = Retro.mat(Color.WHITE, Retro.snow_road_tex())
		"candy": road = Retro.mat(Color.WHITE, Retro.icing_tex(Color(0.96, 0.62, 0.76)), Vector3(2, 2, 1))
		"neon": road = Retro.mat(Color.WHITE, Retro.neon_grid_tex(Color(0.2, 0.9, 1.0)), Vector3(3, 3, 1))
		"haunted": road = Retro.mat(Color.WHITE, Retro.cobble_tex(Color(0.5, 0.48, 0.52)), Vector3(4, 4, 1))
		_: road = Retro.mat(Color.WHITE, Retro.asphalt(data["road"]))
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


## Like _strip, but leaves out segments whose `keep` entry is false (wall gaps).
func _strip_kept(st: SurfaceTool, a: Array, b: Array, u_len: float, keep: Array, faces = null) -> void:
	var dist := 0.0
	for i in a.size() - 1:
		var step := (a[i + 1] as Vector3).distance_to(a[i])
		var u0 := dist / u_len
		var u1 := (dist + step) / u_len
		dist += step
		if not keep[i]:
			continue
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
			bot_out.append(Vector3(outer.x, minf(p.y - 3.0, -1.6), outer.z))
			ground_out.append(outer + Vector3.UP * WALL_H)
			col_top.append(inner + Vector3.UP * 4.0)
			col_bot.append(inner - Vector3.UP * 0.5)
		# Gaps where a shortcut lane leaves or rejoins the road.
		var keep: Array = []
		for i in n:
			keep.append(not (_wall_cut(bot_in[i]) or _wall_cut(bot_in[i + 1])))
		_strip_kept(st, top_in, bot_in, 2.0, keep)
		_strip_kept(cap, top_in, top_out, 4.0, keep)
		_strip_kept(skirt, top_out, bot_out, 4.0, keep)
		var dummy := SurfaceTool.new()
		dummy.begin(Mesh.PRIMITIVE_TRIANGLES)
		_strip_kept(dummy, col_top, col_bot, 1.0, keep, col)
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


func _wall_cut(p: Vector3) -> bool:
	for s: Dictionary in shortcuts:
		var q := (s["curve"] as Curve3D).get_closest_point(p)
		if Vector2(p.x - q.x, p.z - q.z).length() <= SC_HALF + 0.4:
			return true
	return false


func _build_ground() -> void:
	terrain.build()


## Height of the land at a spot beside the track.
func ground_y(p: Vector3) -> float:
	return terrain.height(p.x, p.z)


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
		l.text = "GO GO KART RACER!"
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


## `shade` metres of blob shadow under each one, pushed away from the sun.
func _scatter(parts: Array, count: int, near: float, far: float, smin: float, smax: float, shade := 0.0) -> void:
	var xforms: Array[Transform3D] = []
	var tries := 0
	while xforms.size() < count and tries < count * 25:
		tries += 1
		var o := _rng.randf() * length
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var lat := side * (EDGE + near + _rng.randf() * (far - near))
		var p := point_at(o) + right_at(o) * lat
		p.y = -0.4
		if dist_to_track(p) < EDGE + near * 0.7 or in_clear_zone(o) or near_shortcut(p, 4.0 + 3.0 * smax):
			continue
		var gy := ground_y(p)
		if gy < Terrain.SEA + 0.3:
			continue
		p.y = gy - 0.1
		var s := _rng.randf_range(smin, smax)
		xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), p))
	_multimesh(parts, xforms)
	if shade > 0.0:
		_shadows(xforms, shade)


## Soft shadows baked onto the land, stretched away from the sun.
func _shadows(xforms: Array[Transform3D], radius: float) -> void:
	var sun := Basis.from_euler(Vector3(data["sun_rot"]) * (PI / 180.0)).z
	var away := Vector3(-sun.x, 0, -sun.z)
	var long := clampf(away.length() / maxf(sun.y, 0.25), 0.2, 1.8)
	away = away.normalized() if away.length() > 0.01 else Vector3.RIGHT
	var out: Array[Transform3D] = []
	for x in xforms:
		var r := radius * x.basis.get_scale().x
		var at := x.origin + away * r * long * 0.7
		var h := ground_y(at)
		var ax := Vector3(1, (ground_y(at + Vector3.RIGHT * 2.0) - h) * 0.5, 0)
		var az := Vector3(0, (ground_y(at + Vector3.BACK * 2.0) - h) * 0.5, 1)
		var n := az.cross(ax).normalized()
		var fwd := (away - n * away.dot(n)).normalized()
		out.append(Transform3D(Basis(fwd * r * (1.0 + long), n, fwd.cross(n) * r), Vector3(at.x, h + 0.12, at.z)))
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	_multimesh([_mesh_part(pm, Retro.transparent(Retro.unshaded(Color(0.6, 0.4, 1.0), Retro.blob())), Transform3D())], out)


## Tufts along the verge and out over the land: the closest thing to the road, so they
## are what makes speed visible.
func _tufts(c: Color, tip: Color, count: int, size := 1.0) -> void:
	var m := Retro.cutout(Retro.mat(Color.WHITE, Retro.tuft_tex(c, tip)))
	var xf: Array[Transform3D] = []
	for i in count:
		var o := _rng.randf() * length
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var verge := i % 3 != 0
		var lat := side * (_rng.randf_range(EDGE - 2.6, EDGE - 0.5) if verge else EDGE + _rng.randf_range(1.5, 26.0))
		var p := point_at(o) + right_at(o) * lat
		if in_clear_zone(o) or near_shortcut(p, 1.2) or _in_tunnel(o):
			continue
		if not verge:
			if dist_to_track(p) < EDGE + 1.0:
				continue
			p.y = ground_y(p) - 0.05
			if p.y < Terrain.SEA + 0.6:
				continue
		var s := _rng.randf_range(0.7, 1.35) * size
		xf.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), p))
	_multimesh([_mesh_part(Foliage.cross(1.3, 0.95), m, Transform3D())], xf)


func _in_tunnel(o: float) -> bool:
	for f: Array in data.get("features", []):
		if f[0] == "tunnel":
			var d := wrap_delta(o - float(f[1]) * length)
			if d > -3.0 and d < float(f[2]) + 3.0:
				return true
	return false


## Leafy shade lying across the road at a few spots.
func _dapples(count: int) -> void:
	var m := Retro.two_sided(Retro.transparent(Retro.unshaded(Color.WHITE, Retro.dapple_tex())))
	for i in count:
		var o := length * (i + 0.35 + _rng.randf() * 0.3) / count
		if in_clear_zone(o) or _in_tunnel(o) or o < 25.0:
			continue
		var lat := _rng.randf_range(-6.0, 3.0)
		_quad_on_track(o, 11.0, lat - 6.0, lat + 6.0, 0.028, m, 11.0)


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
	match String(data["theme"]):
		"night": _decor_night()
		"snow": _decor_snow()
		"candy": _decor_candy()
		"neon": _decor_neon()
		"haunted": _decor_haunted()
		"arena": _decor_arena()
		_: _decor_beach()
	if data["theme"] != "arena":
		_build_billboards()
	_build_grandstand()


## Lamp posts just outside both walls.
func _lamps(c: Color, energy: float, spacing: float) -> void:
	var lamp_head := Retro.glow(c, energy)
	var pole_m := Retro.mat(Color(0.3, 0.3, 0.35), null, Vector3.ONE, true)
	var lamps: Array[Transform3D] = []
	var o := 0.0
	while o < length:
		for side: float in [-1.0, 1.0]:
			var p := point_at(o) + right_at(o) * side * (EDGE + 1.4)
			if not near_shortcut(p, 2.0):
				lamps.append(Transform3D(Basis(), Vector3(p.x, p.y - 0.4, p.z)))
		o += spacing
	_multimesh([
		_mesh_part(_cyl(0.12, 0.16, 6.0), pole_m, Transform3D(Basis(), Vector3(0, 3.0, 0))),
		_mesh_part(_ball(0.45, 0.9, 6, 3), lamp_head, Transform3D(Basis(), Vector3(0, 6.2, 0))),
	], lamps)


func _pines(count: int, needles: Color, snowy: bool) -> void:
	var trunk := Retro.mat(Color.WHITE, Retro.bark_tex(Color(0.3, 0.2, 0.15)), Vector3(2, 2, 1))
	var pine := Retro.cutout(Retro.mat(Color.WHITE, Retro.fir_tex(needles, 0.55 if snowy else 0.0)))
	_scatter([
		_mesh_part(_cyl(0.25, 0.35, 2.0), trunk, Transform3D(Basis(), Vector3(0, 0.8, 0))),
		_mesh_part(Foliage.fir(), pine, Transform3D()),
	], count, 4.0, 90.0, 0.7, 1.5, 2.6)


func _decor_beach() -> void:
	_lamps(Color(1.0, 0.85, 0.5), 1.2, 70.0)
	var trunk := Retro.mat(Color.WHITE, Retro.bark_tex(Color(0.58, 0.4, 0.24)), Vector3(1, 3, 1))
	var leaf := Retro.cutout(Retro.mat(Color.WHITE, Retro.palm_leaf_tex(Color(0.2, 0.6, 0.24))))
	var nut := Retro.mat(Color(0.4, 0.25, 0.14))
	_scatter([
		_mesh_part(Foliage.trunk(7.6, 0.38, 0.2, 1.3), trunk, Transform3D()),
		_mesh_part(Foliage.palm_crown(Vector3(1.3, 7.5, 0)), leaf, Transform3D()),
		_mesh_part(_ball(0.24, 0.48, 5, 3), nut, Transform3D(Basis(), Vector3(1.55, 7.2, 0.2))),
		_mesh_part(_ball(0.24, 0.48, 5, 3), nut, Transform3D(Basis(), Vector3(1.1, 7.15, -0.25))),
	], 190, 3.0, 70.0, 0.85, 1.4, 2.6)
	_tufts(Color(0.42, 0.6, 0.2), Color(0.86, 0.86, 0.42), 520)
	_dapples(9)
	var umb_a := Retro.two_sided(Retro.mat(Color.WHITE, Retro.swirl_tex(Color(1.0, 0.3, 0.35), Color(1, 1, 1)), Vector3(4, 1, 1)))
	var umb_b := Retro.two_sided(Retro.mat(Color.WHITE, Retro.swirl_tex(Color(0.2, 0.6, 1.0), Color(1, 1, 1)), Vector3(4, 1, 1)))
	var pole := Retro.mat(Color(0.95, 0.95, 0.95))
	for um in [umb_a, umb_b]:
		_scatter([
			_mesh_part(_cyl(0.05, 0.05, 2.4), pole, Transform3D(Basis(), Vector3(0, 1.2, 0))),
			_mesh_part(_cyl(0.0, 1.6, 0.7, 8), um, Transform3D(Basis(), Vector3(0, 2.5, 0))),
		], 30, 3.0, 50.0, 1.1, 1.5, 1.4)
	var rock := Retro.mat(Color.WHITE, Retro.rock_tex(Color(0.62, 0.56, 0.5)), Vector3(2, 2, 1))
	_scatter([_mesh_part(_ball(1.5, 1.8, 5, 3), rock, Transform3D(Basis(), Vector3(0, 0.3, 0)))], 70, 3.0, 70.0, 0.6, 2.2, 1.6)
	_ring_of_cliffs(Color(0.62, 0.5, 0.4), 330.0, 30, 40.0, 95.0, Color(0.42, 0.62, 0.3), 0.7)


func _decor_night() -> void:
	_lamps(Color(0.6, 0.85, 1.0), 3.0, 36.0)
	_pines(260, Color(0.12, 0.32, 0.3), false)
	var crystal_a := Retro.glow(Color(0.3, 0.95, 1.0), 2.5)
	var crystal_b := Retro.glow(Color(1.0, 0.35, 0.9), 2.5)
	_scatter([_mesh_part(_cyl(0.0, 0.9, 3.5, 4), crystal_a, Transform3D(Basis(Vector3.FORWARD, 0.25), Vector3(0, 1.4, 0)))], 50, 3.0, 40.0, 0.6, 1.6)
	_scatter([_mesh_part(_cyl(0.0, 0.7, 2.6, 4), crystal_b, Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(0, 1.0, 0)))], 50, 3.0, 40.0, 0.6, 1.6)
	_tufts(Color(0.1, 0.36, 0.36), Color(0.35, 0.85, 0.8), 480)
	_dapples(6)
	_ring_of_cliffs(Color(0.34, 0.26, 0.46), 270.0, 46, 45.0, 125.0, Color(0.52, 0.48, 0.74), 0.72)


func _decor_snow() -> void:
	_pines(240, Color(0.1, 0.3, 0.22), true)
	var rock := Retro.mat(Color.WHITE, Retro.rock_tex(Color(0.5, 0.52, 0.58)), Vector3(2, 2, 1))
	var cap := Retro.mat(Color(0.95, 0.97, 1.0))
	_scatter([
		_mesh_part(_ball(1.6, 1.8, 5, 3), rock, Transform3D(Basis(), Vector3(0, 0.3, 0))),
		_mesh_part(_ball(1.3, 0.8, 5, 2), cap, Transform3D(Basis(), Vector3(0, 1.05, 0))),
	], 60, 3.0, 60.0, 0.7, 2.0)
	# Snowmen with coal buttons and carrot noses, watching the race.
	var snow := Retro.mat(Color(0.96, 0.97, 1.0))
	var coal := Retro.mat(Color(0.1, 0.1, 0.12))
	var carrot := Retro.mat(Color(1.0, 0.5, 0.1))
	_scatter([
		_mesh_part(_ball(0.9, 1.8, 7, 4), snow, Transform3D(Basis(), Vector3(0, 0.6, 0))),
		_mesh_part(_ball(0.65, 1.3, 7, 4), snow, Transform3D(Basis(), Vector3(0, 1.85, 0))),
		_mesh_part(_ball(0.45, 0.9, 6, 3), snow, Transform3D(Basis(), Vector3(0, 2.8, 0))),
		_mesh_part(_cyl(0.0, 0.08, 0.45, 4), carrot, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 2.8, -0.6))),
		_mesh_part(_cyl(0.32, 0.32, 0.5, 6), coal, Transform3D(Basis(), Vector3(0, 3.35, 0))),
	], 14, 2.0, 14.0, 0.9, 1.1, 1.2)
	# Log cabins with snowy roofs.
	var wood := Retro.mat(Color.WHITE, Retro.bark_tex(Color(0.5, 0.32, 0.18)), Vector3(4, 1, 1))
	_scatter([
		_mesh_part(_box_mesh(Vector3(7, 4, 6)), wood, Transform3D(Basis(), Vector3(0, 2.0, 0))),
		_mesh_part(_cyl(0.0, 4.8, 7.4, 3), cap, Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, PI), Vector3(0, 5.2, 0)).scaled_local(Vector3(1.0, 1.0, 0.55))),
	], 6, 18.0, 60.0, 0.9, 1.1)
	_ring_of_cliffs(Color(0.5, 0.56, 0.7), 300.0, 42, 70.0, 170.0, Color(0.93, 0.96, 1.0), 0.45)
	_tufts(Color(0.42, 0.36, 0.3), Color(0.8, 0.78, 0.72), 200, 0.8)


func _decor_candy() -> void:
	var stick := Retro.mat(Color(0.98, 0.98, 0.95))
	var swirls := [[Color(1.0, 0.3, 0.55), Color(1, 1, 1)], [Color(0.4, 0.8, 1.0), Color(1, 1, 0.7)], [Color(0.6, 1.0, 0.4), Color(1.0, 0.6, 0.9)]]
	for sw: Array in swirls:
		var disc := Retro.mat(Color.WHITE, Retro.swirl_tex(sw[0], sw[1]), Vector3(3, 3, 1), true)
		_scatter([
			_mesh_part(_cyl(0.12, 0.12, 5.0), stick, Transform3D(Basis(), Vector3(0, 2.5, 0))),
			_mesh_part(_cyl(2.2, 2.2, 0.45, 10), disc, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 6.2, 0))),
		], 26, 4.0, 60.0, 0.8, 1.5, 1.6)
	for col: Color in [Color(1.0, 0.25, 0.3), Color(0.3, 0.85, 0.35), Color(1.0, 0.85, 0.2), Color(0.55, 0.35, 1.0)]:
		var gum := Retro.mat(col, null, Vector3.ONE, true)
		_scatter([_mesh_part(_ball(1.4, 1.6, 7, 3), gum, Transform3D(Basis(), Vector3(0, 0.3, 0)))], 30, 2.0, 50.0, 0.6, 1.6, 1.6)
	var cane := Retro.mat(Color.WHITE, Retro.swirl_tex(Color(0.95, 0.1, 0.15), Color(1, 1, 1)), Vector3(2, 6, 1), true)
	_scatter([_mesh_part(_cyl(0.3, 0.3, 9.0, 6), cane, Transform3D(Basis(), Vector3(0, 4.5, 0)))], 40, 2.0, 30.0, 0.8, 1.3)
	# The factory: pink brick halls with chimneys.
	var brick := Retro.mat(Color.WHITE, Retro.brick_tex(Color(0.95, 0.55, 0.7), Color(1.0, 0.9, 0.95)), Vector3(4, 2, 1))
	var chimney := Retro.mat(Color.WHITE, Retro.swirl_tex(Color(0.5, 0.3, 0.2), Color(0.95, 0.85, 0.7)), Vector3(1, 4, 1))
	_scatter([
		_mesh_part(_box_mesh(Vector3(24, 12, 16)), brick, Transform3D(Basis(), Vector3(0, 6.0, 0))),
		_mesh_part(_cyl(1.2, 1.6, 10.0, 6), chimney, Transform3D(Basis(), Vector3(6, 17.0, 3))),
		_mesh_part(_cyl(1.0, 1.4, 8.0, 6), chimney, Transform3D(Basis(), Vector3(-7, 16.0, -4))),
	], 7, 30.0, 90.0, 0.9, 1.2)
	_tufts(Color(0.2, 0.7, 0.5), Color(0.75, 1.0, 0.85), 420)
	_ring_of_cliffs(Color(0.52, 0.31, 0.21), 300.0, 38, 40.0, 95.0, Color(1.0, 0.86, 0.92), 0.55)


func _decor_neon() -> void:
	_lamps(Color(1.0, 0.35, 0.85), 3.0, 32.0)
	# City blocks: dark towers with lit windows, then neon bars hung on them.
	var lit := [Color(1.0, 0.85, 0.45), Color(0.45, 0.9, 1.0), Color(1.0, 0.45, 0.8)]
	for i in 3:
		var m := Retro.unshaded(Color.WHITE, Retro.windows_tex(Color(0.07, 0.07, 0.12), lit[i], 10 + i), Vector3(2, 6, 1))
		_scatter_boxes(m, 40, 8.0, 70.0, Vector2(10, 22), Vector2(18, 70))
	for col: Color in [Color(1.0, 0.15, 0.6), Color(0.1, 0.9, 1.0), Color(0.6, 1.0, 0.2)]:
		var neon := Retro.glow(col, 2.6)
		_scatter([_mesh_part(_box_mesh(Vector3(6.0, 0.5, 0.5)), neon, Transform3D(Basis(), Vector3(0, 9.0, 0)))], 24, 3.0, 12.0, 0.8, 1.6)
	var skyline := Retro.unshaded(Color.WHITE, Retro.windows_tex(Color(0.05, 0.04, 0.1), Color(0.9, 0.5, 1.0), 20), Vector3(4, 12, 1))
	_ring_of_towers(skyline, 340.0, 48, 60.0, 160.0)


func _decor_haunted() -> void:
	_lamps(Color(1.0, 0.55, 0.15), 2.2, 40.0)
	var bark := Retro.mat(Color.WHITE, Retro.bark_tex(Color(0.2, 0.16, 0.16)), Vector3(1, 3, 1))
	_scatter([
		_mesh_part(_cyl(0.2, 0.45, 7.0, 5), bark, Transform3D(Basis(), Vector3(0, 3.5, 0))),
		_mesh_part(_cyl(0.03, 0.18, 3.2, 4), bark, Transform3D(Basis(Vector3.FORWARD, 0.9), Vector3(1.0, 5.5, 0))),
		_mesh_part(_cyl(0.03, 0.15, 2.6, 4), bark, Transform3D(Basis(Vector3.FORWARD, -0.8), Vector3(-0.9, 4.8, 0.2))),
		_mesh_part(_cyl(0.03, 0.12, 2.2, 4), bark, Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(0, 6.4, 0.8))),
	], 150, 4.0, 80.0, 0.8, 1.4, 1.8)
	var stone := Retro.mat(Color.WHITE, Retro.rock_tex(Color(0.5, 0.5, 0.55), 12), Vector3(1, 1, 1))
	_scatter([
		_mesh_part(_box_mesh(Vector3(1.2, 1.6, 0.35)), stone, Transform3D(Basis(), Vector3(0, 0.6, 0))),
		_mesh_part(_cyl(0.6, 0.6, 0.35, 6), stone, Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 1.4, 0))),
	], 90, 2.0, 30.0, 0.8, 1.2)
	var pumpkin := Retro.mat(Color(1.0, 0.48, 0.08), null, Vector3.ONE, true)
	var face := Retro.glow(Color(1.0, 0.85, 0.2), 2.5)
	_scatter([
		_mesh_part(_ball(0.7, 1.0, 8, 3), pumpkin, Transform3D(Basis(), Vector3(0, 0.1, 0))),
		_mesh_part(_box_mesh(Vector3(0.5, 0.18, 0.1)), face, Transform3D(Basis(), Vector3(0, 0.15, -0.66))),
		_mesh_part(_cyl(0.06, 0.08, 0.3, 4), Retro.mat(Color(0.3, 0.5, 0.15)), Transform3D(Basis(), Vector3(0, 0.65, 0))),
	], 50, 1.5, 14.0, 0.9, 1.6)
	_ferris_wheel()
	_tufts(Color(0.24, 0.26, 0.12), Color(0.66, 0.6, 0.28), 480)
	_dapples(8)
	_ring_of_cliffs(Color(0.32, 0.22, 0.38), 280.0, 40, 45.0, 110.0, Color(0.6, 0.34, 0.34), 0.75)


## A big slowly turning wheel with glowing cars, off to one side of the start.
func _ferris_wheel() -> void:
	var o := length * 0.5
	var p := point_at(o) + right_at(o) * (EDGE + 45.0) * _mx
	var root := Node3D.new()
	root.position = Vector3(p.x, p.y + 26.0, p.z)
	root.basis = basis_at(o)
	add_child(root)
	var frame_m := Retro.mat(Color(0.35, 0.3, 0.4), null, Vector3.ONE, true)
	for sx: float in [-1.0, 1.0]:
		var leg := MeshInstance3D.new()
		leg.mesh = _box_mesh(Vector3(0.8, 30.0, 0.8))
		leg.material_override = frame_m
		leg.position = Vector3(sx * 8.0, -12.0, 0.0)
		leg.rotation.z = sx * 0.28
		root.add_child(leg)
	var wheel := Node3D.new()
	root.add_child(wheel)
	_spinners.append(wheel)
	var car_cols := [Color(1.0, 0.5, 0.1), Color(0.6, 0.2, 1.0), Color(0.2, 1.0, 0.5)]
	for i in 16:
		var a := TAU * i / 16.0
		var spoke := MeshInstance3D.new()
		spoke.mesh = _box_mesh(Vector3(0.3, 20.0, 0.3))
		spoke.material_override = frame_m
		spoke.rotation.z = a
		spoke.position = Vector3(-sin(a), cos(a), 0.0) * 10.0
		wheel.add_child(spoke)
		var car := MeshInstance3D.new()
		car.mesh = _box_mesh(Vector3(1.8, 1.8, 1.8))
		car.material_override = Retro.glow(car_cols[i % 3], 1.6)
		car.position = Vector3(cos(a), sin(a), 0.0) * 20.0
		wheel.add_child(car)


func _decor_arena() -> void:
	# Stadium: a tall wall ring with the crowd on top and floodlight towers.
	var center := Vector3.ZERO
	for p: Vector3 in curve.get_baked_points():
		center += p
	center /= curve.get_baked_points().size()
	var wall := Retro.mat(Color.WHITE, Retro.brick_tex(Color(0.25, 0.28, 0.45), Color(0.15, 0.16, 0.25)), Vector3(8, 2, 1))
	var xf: Array[Transform3D] = []
	var crowd: Array[Transform3D] = []
	var cols: Array[Color] = []
	var segs := 40
	for i in segs:
		var a := TAU * i / segs
		var pos := center + Vector3(cos(a) * 92.0, 6.0, sin(a) * 78.0)
		xf.append(Transform3D(Basis(Vector3.UP, -a + PI / 2), pos))
		for row in 3:
			for j in 5:
				var aa := a + (j - 2) * TAU / segs / 5.0
				crowd.append(Transform3D(Basis(Vector3.UP, -aa + PI / 2), center + Vector3(cos(aa) * (94.0 + row * 2.0), 12.5 + row * 1.2, sin(aa) * (80.0 + row * 2.0))))
				cols.append(Color.from_hsv(_rng.randf(), 0.7, 0.95))
	_multimesh([_mesh_part(_box_mesh(Vector3(15.0, 12.0, 2.0)), wall, Transform3D())], xf)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _box_mesh(Vector3(0.6, 1.0, 0.6))
	mm.instance_count = crowd.size()
	for i in crowd.size():
		mm.set_instance_transform(i, crowd[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var crowd_m := Retro.mat(Color.WHITE)
	crowd_m.vertex_color_use_as_albedo = true
	mmi.material_override = crowd_m
	add_child(mmi)
	var towers: Array[Transform3D] = []
	for a: float in [0.6, 2.5, 3.8, 5.6]:
		towers.append(Transform3D(Basis(), center + Vector3(cos(a) * 86.0, 0.0, sin(a) * 72.0)))
	_multimesh([
		_mesh_part(_box_mesh(Vector3(1.0, 30.0, 1.0)), Retro.mat(Color(0.6, 0.6, 0.65)), Transform3D(Basis(), Vector3(0, 15.0, 0))),
		_mesh_part(_box_mesh(Vector3(6.0, 3.0, 1.0)), Retro.glow(Color(1.0, 0.97, 0.85), 2.0), Transform3D(Basis(), Vector3(0, 31.0, 0))),
	], towers)
	var tyre := Retro.mat(Color(0.12, 0.12, 0.13))
	_scatter([_mesh_part(_cyl(0.7, 0.7, 1.5, 8), tyre, Transform3D(Basis(), Vector3(0, 0.35, 0)))], 30, 1.0, 10.0, 0.9, 1.1)


func _box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


## Boxes of random width and height beside the track (city blocks).
func _scatter_boxes(m: Material, count: int, near: float, far: float, w: Vector2, h: Vector2) -> void:
	var xforms: Array[Transform3D] = []
	var tries := 0
	while xforms.size() < count and tries < count * 25:
		tries += 1
		var o := _rng.randf() * length
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var ww := _rng.randf_range(w.x, w.y)
		var lat := side * (EDGE + near + ww * 0.5 + _rng.randf() * (far - near))
		var p := point_at(o) + right_at(o) * lat
		if dist_to_track(p) < EDGE + near + ww * 0.5 or in_clear_zone(o) or near_shortcut(p, ww):
			continue
		var hh := _rng.randf_range(h.x, h.y)
		xforms.append(Transform3D(basis_at(o).scaled(Vector3(ww, hh, ww)), Vector3(p.x, -0.4 + hh * 0.5, p.z)))
	_multimesh([_mesh_part(_box_mesh(Vector3.ONE), m, Transform3D())], xforms)


func _ring_of_towers(m: Material, radius: float, count: int, hmin: float, hmax: float) -> void:
	var center := Vector3.ZERO
	var pts: Array = data["points"]
	for p in pts:
		center += p
	center /= pts.size()
	center.x *= _mx
	var xf: Array[Transform3D] = []
	for i in count:
		var a := TAU * i / count + _rng.randf() * 0.08
		var p := center + Vector3(cos(a), 0, sin(a)) * (radius + _rng.randf() * 60.0)
		var h := _rng.randf_range(hmin, hmax)
		var w := _rng.randf_range(20.0, 40.0)
		xf.append(Transform3D(Basis(Vector3.UP, -a).scaled(Vector3(w, h, w)), Vector3(p.x, -0.4 + h * 0.5, p.z)))
	_multimesh([_mesh_part(_box_mesh(Vector3.ONE), m, Transform3D())], xf)


## Jagged mountains round the horizon, with a painted cap (snow, icing, grass).
func _ring_of_cliffs(c: Color, radius: float, count: int, hmin: float, hmax: float, cap := Color.WHITE, cap_from := 2.0) -> void:
	var center := Vector3.ZERO
	var pts: Array = data["points"]
	for p in pts:
		center += p
	center /= pts.size()
	center.x *= _mx
	var m := Retro.mat(Color.WHITE, Retro.rock_tex(Color(0.86, 0.86, 0.86), 17), Vector3(0.7, 1.0, 1))
	m.vertex_color_use_as_albedo = true
	var xf: Array = [[] as Array[Transform3D], [] as Array[Transform3D], [] as Array[Transform3D]]
	for i in count:
		var a := TAU * i / count + _rng.randf() * 0.1
		var p := center + Vector3(cos(a), 0, sin(a)) * (radius + _rng.randf() * 80.0)
		var gy := ground_y(p)
		if gy < Terrain.SEA + 0.5:
			continue
		var h := _rng.randf_range(hmin, hmax)
		var w := _rng.randf_range(38.0, 74.0)
		(xf[i % 3] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(w, h, w)), Vector3(p.x, gy - 6.0 + h * 0.5, p.z)))
	for v in 3:
		_multimesh([_mesh_part(Foliage.crag(40 + v, c, cap, cap_from), m, Transform3D())], xf[v])

func _build_billboards() -> void:
	var brands := ["TURBO SODA", "GUMBALL CO.", "ZOOM JUICE", "MEGA BYTES", "SKYLINE FM"]
	var colors := [Color(1, 0.4, 0.1), Color(1, 0.35, 0.75), Color(0.2, 0.8, 0.3), Color(0.25, 0.5, 1.0), Color(0.95, 0.8, 0.1)]
	var post := Retro.mat(Color(0.35, 0.35, 0.4))
	for i in 5:
		var o := length * (0.12 + i * 0.19)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var b := basis_at(o)
		var p := point_at(o) + b.x * side * (EDGE + 6.0)
		if near_shortcut(p, 8.0):
			continue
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
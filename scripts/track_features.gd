class_name TrackFeatures
extends RefCounted
## Set pieces that give each track its own identity, read from the track's "features"
## list: tunnels, bridges, a boardwalk, a chocolate river, surface patches (ice, sand,
## caramel), gumdrop bumpers, boost rings and one big landmark per track.
## Gameplay data (patches, bumpers, rings) is stored on the Track for Race to read.

const TUNNEL_H := 8.0


static func build(tr: Track) -> void:
	for f: Array in tr.data.get("features", []):
		match String(f[0]):
			"tunnel": _tunnel(tr, float(f[1]) * tr.length, float(f[2]), String(f[3]))
			"bridge": _rope_bridge(tr, float(f[1]) * tr.length, float(f[2]))
			"boardwalk": _boardwalk(tr, float(f[1]) * tr.length, float(f[2]))
			"river": _choc_river(tr, float(f[1]) * tr.length, float(f[2]))
			"patch": _patch(tr, float(f[1]) * tr.length, float(f[2]), String(f[3]), float(f[4]), float(f[5]))
			"bumpers": _bumpers(tr, float(f[1]) * tr.length)
			"rings": _rings(tr, float(f[1]) * tr.length)
			"lighthouse": _lighthouse(tr)
			"shipwreck": _shipwreck(tr)
			"moon": _moon(tr, Color(1.0, 0.95, 0.75))
			"moon_green": _moon(tr, Color(0.78, 1.0, 0.7))
			"castle": _ice_castle(tr)
			"cake": _cake(tr)
			"blimp": _blimp(tr)


# ---------------------------------------------------------------- helpers

static func _mi(tr: Node3D, mesh: Mesh, m: Material, xf: Transform3D, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.transform = xf
	(parent if parent else tr).add_child(mi)
	return mi


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


## Polylines along the track between two offsets at a given lateral and height.
static func _line(tr: Track, o0: float, len_m: float, lat: float, up: float, step := 2.0) -> Array:
	var pts: Array = []
	var n := maxi(1, int(len_m / step))
	for i in n + 1:
		var o := o0 + len_m * i / n
		pts.append(tr.point_at(o) + tr.right_at(o) * lat + Vector3.UP * up)
	return pts


static func _strip_mesh(tr: Track, a: Array, b: Array, u_len: float, m: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	tr._strip(st, a, b, u_len)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	tr.add_child(mi)
	return mi


## A spot `clear` metres from the road, searched around the track; side +1 is right.
static func _clear_spot(tr: Track, frac: float, side: float, clear: float) -> Vector3:
	for k in 24:
		var o := fposmod(frac + k * 0.04, 1.0) * tr.length
		for s: float in [side, -side]:
			var p := tr.point_at(o) + tr.right_at(o) * s * (Track.EDGE + clear)
			if tr.dist_to_track(p) > Track.EDGE + clear * 0.8 and not tr.near_shortcut(p, clear * 0.5):
				return Vector3(p.x, -0.4, p.z)
	var o2 := frac * tr.length
	var q := tr.point_at(o2) + tr.right_at(o2) * side * (Track.EDGE + clear * 2.0)
	return Vector3(q.x, -0.4, q.z)


# ---------------------------------------------------------------- tunnels

static func _tunnel(tr: Track, o: float, len_m: float, style: String) -> void:
	var wall_m: PsxMat
	var roof_m: PsxMat
	match style:
		"ice":
			wall_m = Retro.mat(Color.WHITE, Retro.ice_tex(), Vector3(4, 1, 1), true)
			roof_m = wall_m
		"mushroom":
			wall_m = Retro.mat(Color.WHITE, Retro.rock_tex(Color(0.3, 0.26, 0.36), 44), Vector3(4, 2, 1))
			roof_m = wall_m
		"neon":
			wall_m = Retro.unshaded(Color.WHITE, Retro.windows_tex(Color(0.08, 0.07, 0.12), Color(0.9, 0.3, 0.8), 50), Vector3(8, 1, 1))
			roof_m = Retro.mat(Color(0.12, 0.11, 0.16))
		_:
			wall_m = Retro.mat(Color.WHITE, Retro.brick_tex(Color(0.42, 0.3, 0.32), Color(0.2, 0.15, 0.18)), Vector3(6, 2, 1))
			roof_m = Retro.mat(Color.WHITE, Retro.plank_tex(Color(0.35, 0.25, 0.22)), Vector3(4, 4, 1))
	wall_m = Retro.two_sided(wall_m)
	roof_m = Retro.two_sided(roof_m)
	var w := Track.EDGE + 0.4
	for side: float in [-1.0, 1.0]:
		_strip_mesh(tr, _line(tr, o, len_m, side * w, TUNNEL_H), _line(tr, o, len_m, side * w, Track.WALL_H), 6.0, wall_m)
	_strip_mesh(tr, _line(tr, o, len_m, -w - 1.0, TUNNEL_H), _line(tr, o, len_m, w + 1.0, TUNNEL_H), 8.0, roof_m)
	# Portals at both ends.
	for end_o: float in [o, o + len_m]:
		var b := tr.basis_at(end_o)
		var p := tr.point_at(end_o)
		var frame_m: PsxMat = Retro.mat(Color(0.85, 0.95, 1.0), null, Vector3.ONE, true) if style == "ice" else wall_m
		for side: float in [-1.0, 1.0]:
			_mi(tr, _box(Vector3(2.4, TUNNEL_H + 2.0, 2.4)), frame_m, Transform3D(b, p + b.x * side * (w + 1.2) + Vector3.UP * (TUNNEL_H + 2.0) * 0.5))
		_mi(tr, _box(Vector3(w * 2.0 + 4.8, 2.4, 2.4)), frame_m, Transform3D(b, p + Vector3.UP * (TUNNEL_H + 1.0)))
		match style:
			"ice":
				# Icicles hang off the lintel.
				var ice := Retro.transparent(Retro.glow(Color(0.75, 0.9, 1.0, 0.8), 0.6))
				for i in 9:
					var x := -w + i * (w * 2.0 / 8.0)
					var ih := 1.6 + float(i % 3) * 0.7
					_mi(tr, tr._cyl(0.45, 0.0, ih, 5), ice, Transform3D(b, p + b.x * x + Vector3.UP * (TUNNEL_H - ih * 0.5)))
			"mushroom":
				for side: float in [-1.0, 1.0]:
					var stem := Retro.mat(Color(0.95, 0.9, 0.8))
					var cap := Retro.glow(Color(0.3, 0.9, 1.0) if side > 0 else Color(1.0, 0.4, 0.8), 1.4)
					var at := p + b.x * side * (w + 5.0)
					_mi(tr, tr._cyl(0.9, 1.2, 9.0, 6), stem, Transform3D(b, at + Vector3.UP * 4.5))
					_mi(tr, tr._ball(4.2, 3.2, 8, 3), cap, Transform3D(b, at + Vector3.UP * 9.4))
			"neon":
				var sign := Label3D.new()
				sign.text = "TUNNEL 9"
				sign.font = Retro.font()
				sign.font_size = 96
				sign.pixel_size = 0.02
				sign.modulate = Color(0.4, 1.0, 1.0)
				sign.outline_size = 0
				sign.shaded = false
				sign.transform = Transform3D(b if end_o == o else b * Basis(Vector3.UP, PI), p + Vector3.UP * (TUNNEL_H + 1.0) + b.z * (1.25 if end_o == o else -1.25))
				tr.add_child(sign)
			_:
				# Haunted house front: a peaked roof and glowing windows.
				var roof := Retro.mat(Color(0.22, 0.12, 0.2))
				var gable := PrismMesh.new()
				gable.size = Vector3(w * 2.0 + 7.0, 5.0, 3.0)
				_mi(tr, gable, roof, Transform3D(b, p + Vector3.UP * (TUNNEL_H + 4.7)))
				var win := Retro.glow(Color(1.0, 0.75, 0.2), 1.6)
				for x: float in [-6.0, 6.0]:
					_mi(tr, _box(Vector3(1.6, 2.0, 0.3)), win, Transform3D(b, p + b.x * x + Vector3.UP * (TUNNEL_H + 3.2) + b.z * 1.25))
	# Inside: lights every 10 m in the tunnel's own style.
	var lamp: PsxMat
	match style:
		"ice": lamp = Retro.glow(Color(0.6, 0.9, 1.0), 2.0)
		"mushroom": lamp = Retro.glow(Color(0.4, 1.0, 0.7), 2.0)
		"neon": lamp = Retro.glow(Color(1.0, 0.2, 0.7), 3.0)
		_: lamp = Retro.glow(Color(1.0, 0.6, 0.15), 2.0)
	var oo := o + 5.0
	var k := 0
	while oo < o + len_m - 3.0:
		var b2 := tr.basis_at(oo)
		var p2 := tr.point_at(oo)
		if style == "neon":
			# Glowing frames you drive through.
			var col := lamp if k % 2 == 0 else Retro.glow(Color(0.2, 0.9, 1.0), 3.0)
			_mi(tr, _box(Vector3(w * 2.0, 0.4, 0.4)), col, Transform3D(b2, p2 + Vector3.UP * (TUNNEL_H - 0.3)))
			for side: float in [-1.0, 1.0]:
				_mi(tr, _box(Vector3(0.4, TUNNEL_H - Track.WALL_H, 0.4)), col, Transform3D(b2, p2 + b2.x * side * (w - 0.3) + Vector3.UP * (TUNNEL_H + Track.WALL_H) * 0.5))
		elif style == "mushroom":
			for side: float in [-1.0, 1.0]:
				var at := p2 + b2.x * side * (w - 0.6) + Vector3.UP * (2.0 + float(k % 3))
				_mi(tr, tr._ball(0.7, 0.5, 6, 2), lamp if k % 2 == 0 else Retro.glow(Color(1.0, 0.5, 0.9), 2.0), Transform3D(b2, at))
		else:
			var l := _mi(tr, _box(Vector3(1.4, 0.3, 1.4)), lamp, Transform3D(b2, p2 + Vector3.UP * (TUNNEL_H - 0.2)))
			if style == "haunted":
				tr.flickers.append(l)
		oo += 10.0 if style != "neon" else 8.0
		k += 1


# ---------------------------------------------------------------- bridges and water

## Moonlit Gorge: a plank bridge with rope rails over a glowing chasm.
static func _rope_bridge(tr: Track, o: float, len_m: float) -> void:
	var planks := Retro.two_sided(Retro.mat(Color.WHITE, Retro.plank_tex(Color(0.55, 0.38, 0.24)), Vector3(3, 1, 1)))
	tr._quad_on_track(o, len_m, -Track.EDGE, Track.EDGE, 0.05, planks, 2.0)
	var post_m := Retro.mat(Color.WHITE, Retro.bark_tex(Color(0.4, 0.28, 0.18)))
	var rope_m := Retro.two_sided(Retro.mat(Color(0.75, 0.62, 0.4)))
	var posts: Array[Transform3D] = []
	var oo := o
	while oo <= o + len_m:
		for side: float in [-1.0, 1.0]:
			var p := tr.point_at(oo) + tr.right_at(oo) * side * (Track.EDGE + 0.25)
			posts.append(Transform3D(Basis(), p + Vector3.UP * 1.3))
		oo += 5.0
	tr._multimesh([tr._mesh_part(tr._cyl(0.22, 0.26, 2.6, 5), post_m, Transform3D())], posts)
	for side: float in [-1.0, 1.0]:
		for h: float in [1.6, 2.4]:
			_strip_mesh(tr, _line(tr, o, len_m, side * (Track.EDGE + 0.25), h + 0.06), _line(tr, o, len_m, side * (Track.EDGE + 0.25), h - 0.06), 4.0, rope_m)
		# The gorge: a dark drop with a faint glow from below.
		var chasm := Retro.two_sided(Retro.unshaded(Color.WHITE, Retro.noise_tex(Color(0.12, 0.06, 0.22), 0.05, 32, 66), Vector3(6, 2, 1)))
		var near := side * (Track.EDGE + 0.6)
		var far := side * (Track.EDGE + 70.0)
		var a := _line(tr, o - 10.0, len_m + 20.0, near, -0.38)
		var b := _line(tr, o - 10.0, len_m + 20.0, far, -0.38)
		for i in a.size():
			a[i].y = -0.38
			b[i].y = -0.38
		_strip_mesh(tr, a, b, 20.0, chasm)
		var mist := Retro.transparent(Retro.glow(Color(0.5, 0.3, 1.0, 0.35), 0.8))
		for lat: float in [6.0, 16.0, 30.0]:
			var lo := _line(tr, o - 6.0, len_m + 12.0, side * (Track.EDGE + lat), -0.35)
			var hi := _line(tr, o - 6.0, len_m + 12.0, side * (Track.EDGE + lat), 1.4 + lat * 0.05)
			_strip_mesh(tr, hi, lo, 10.0, mist)
	tr.clear_zones.append([o - 10.0, len_m + 20.0])


## Sunset Shores: a wooden pier section with water lapping on both sides.
static func _boardwalk(tr: Track, o: float, len_m: float) -> void:
	var planks := Retro.two_sided(Retro.mat(Color.WHITE, Retro.plank_tex(Color(0.72, 0.55, 0.36)), Vector3(4, 1, 1)))
	tr._quad_on_track(o, len_m, -Track.EDGE, Track.EDGE, 0.05, planks, 2.0)
	var water := Retro.mat(Color.WHITE, Retro.noise_tex(Color(0.1, 0.55, 0.85), 0.06, 32, 11), Vector3(6, 6, 1), true)
	water.emission_enabled = true
	water.emission = Color(0.05, 0.2, 0.35)
	tr.scrollers.append([water, Vector3(0.02, 0.05, 0)])
	for side: float in [-1.0, 1.0]:
		var a := _line(tr, o - 12.0, len_m + 24.0, side * (Track.EDGE + 0.5), -0.36)
		var b := _line(tr, o - 12.0, len_m + 24.0, side * (Track.EDGE + 60.0), -0.36)
		for i in a.size():
			a[i].y = -0.36
			b[i].y = -0.36
		_strip_mesh(tr, a, b, 12.0, Retro.two_sided(water))
	var pile_m := Retro.mat(Color.WHITE, Retro.bark_tex(Color(0.42, 0.3, 0.2)))
	var piles: Array[Transform3D] = []
	var oo := o
	while oo <= o + len_m:
		for side: float in [-1.0, 1.0]:
			var p := tr.point_at(oo) + tr.right_at(oo) * side * (Track.EDGE + 0.3)
			piles.append(Transform3D(Basis(), Vector3(p.x, p.y + 0.6, p.z)))
		oo += 6.0
	tr._multimesh([tr._mesh_part(tr._cyl(0.35, 0.4, 2.8, 6), pile_m, Transform3D()),
		tr._mesh_part(tr._ball(0.4, 0.3, 6, 2), Retro.mat(Color(0.95, 0.95, 0.95)), Transform3D(Basis(), Vector3(0, 1.45, 0)))], piles)
	tr.clear_zones.append([o - 12.0, len_m + 24.0])


## Candy Canyon: a chocolate river runs under a wafer bridge with candy-cane rails.
static func _choc_river(tr: Track, o: float, width: float) -> void:
	var p := tr.point_at(o)
	var r := tr.right_at(o)
	var t := tr.tangent_at(o)
	var goo := Retro.mat(Color.WHITE, Retro.goo_tex(Color(0.36, 0.2, 0.1)), Vector3(10, 2, 1), true)
	tr.scrollers.append([goo, Vector3(0.0, 0.12, 0)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a: Array = []
	var b: Array = []
	for i in 41:
		var x := -200.0 + i * 10.0
		var q := Vector3(p.x, -0.37, p.z) + r * x
		a.append(q - t * width * 0.5)
		b.append(q + t * width * 0.5)
	tr._strip(st, a, b, 20.0)
	st.generate_normals()
	_mi(tr, st.commit(), Retro.two_sided(goo), Transform3D())
	var deck := Retro.two_sided(Retro.mat(Color.WHITE, Retro.wafer_tex(), Vector3(4, 4, 1)))
	tr._quad_on_track(o - width * 0.5 - 2.0, width + 4.0, -Track.EDGE, Track.EDGE, 0.05, deck, 14.0)
	var cane := Retro.mat(Color.WHITE, Retro.swirl_tex(Color(0.95, 0.1, 0.15), Color(1, 1, 1)), Vector3(1, 4, 1), true)
	var posts: Array[Transform3D] = []
	var oo := o - width * 0.5 - 2.0
	while oo <= o + width * 0.5 + 2.0:
		for side: float in [-1.0, 1.0]:
			var pp := tr.point_at(oo) + tr.right_at(oo) * side * (Track.EDGE + 0.25)
			posts.append(Transform3D(Basis(), pp + Vector3.UP * 1.6))
		oo += 3.0
	tr._multimesh([tr._mesh_part(tr._cyl(0.22, 0.22, 3.2, 6), cane, Transform3D()),
		tr._mesh_part(tr._ball(0.35, 0.7, 6, 3), Retro.mat(Color(1.0, 0.3, 0.5), null, Vector3.ONE, true), Transform3D(Basis(), Vector3(0, 1.75, 0)))], posts)
	for side: float in [-1.0, 1.0]:
		_strip_mesh(tr, _line(tr, o - width * 0.5 - 2.0, width + 4.0, side * (Track.EDGE + 0.25), 2.9), _line(tr, o - width * 0.5 - 2.0, width + 4.0, side * (Track.EDGE + 0.25), 2.6), 3.0, Retro.two_sided(cane))
	tr.clear_zones.append([o - width, width * 2.0])


# ---------------------------------------------------------------- gameplay pieces

## A patch of road with its own grip: "ice" slides; "sand", "mud" and "caramel" drag.
static func _patch(tr: Track, o: float, len_m: float, kind: String, lat0: float, lat1: float) -> void:
	var a := lat0 * tr.mirror_sign()
	var b := lat1 * tr.mirror_sign()
	var lo := minf(a, b)
	var hi := maxf(a, b)
	tr.patches.append([o, len_m, lo, hi, kind])
	var m: PsxMat
	match kind:
		"ice":
			m = Retro.transparent(Retro.mat(Color(1, 1, 1, 0.85), Retro.ice_tex(), Vector3(2, 2, 1), true))
		"sand":
			m = Retro.mat(Color.WHITE, Retro.noise_tex(Color(0.92, 0.82, 0.58), 0.07, 32, 71), Vector3(2, 2, 1))
		"mud":
			m = Retro.mat(Color.WHITE, Retro.goo_tex(Color(0.3, 0.22, 0.14)), Vector3(2, 2, 1), true)
		_:
			m = Retro.mat(Color.WHITE, Retro.goo_tex(Color(0.85, 0.55, 0.2)), Vector3(2, 2, 1), true)
			tr.scrollers.append([m, Vector3(0.0, 0.03, 0)])
	tr._quad_on_track(o, len_m, lo, hi, 0.045, Retro.two_sided(m), 6.0)


## Candy Canyon: gumdrops on the road that bounce you off.
static func _bumpers(tr: Track, o: float) -> void:
	var cols := [Color(1.0, 0.25, 0.35), Color(0.35, 0.9, 0.35), Color(1.0, 0.8, 0.2), Color(0.55, 0.4, 1.0), Color(1.0, 0.5, 0.1)]
	var spots := [[0.0, -4.0], [7.0, 2.5], [14.0, -1.0], [21.0, 4.5], [28.0, -4.5]]
	for i in spots.size():
		var oo: float = o + spots[i][0]
		var lat: float = spots[i][1] * tr.mirror_sign()
		var p := tr.point_at(oo) + tr.right_at(oo) * lat
		tr.bumpers.append([p, 1.7])
		var m := Retro.mat(cols[i % cols.size()], Retro.noise_tex(Color(1, 1, 1), 0.08, 16, 80 + i), Vector3.ONE, true)
		_mi(tr, tr._ball(1.7, 2.6, 8, 4), m, Transform3D(Basis(), p + Vector3.UP * 0.6))


## Neon Overdrive: glowing hoops on a straight; drive through one for a boost.
static func _rings(tr: Track, o: float) -> void:
	var spots := [[0.0, 0.0], [26.0, -3.6], [52.0, 3.6]]
	for i in spots.size():
		var oo: float = o + spots[i][0]
		var lat: float = spots[i][1] * tr.mirror_sign()
		tr.rings.append([oo, lat])
		var tm := TorusMesh.new()
		tm.inner_radius = 3.0
		tm.outer_radius = 3.5
		tm.rings = 16
		tm.ring_segments = 6
		var b := tr.basis_at(oo)
		var p := tr.point_at(oo) + b.x * lat + Vector3.UP * 0.2
		var col := Color(0.2, 1.0, 1.0) if i % 2 == 0 else Color(1.0, 0.3, 0.85)
		_mi(tr, tm, Retro.glow(col, 3.0), Transform3D(b * Basis(Vector3.RIGHT, PI / 2), p))
		var arrow := Retro.two_sided(Retro.unshaded(Color.WHITE, Retro.chevron(col.darkened(0.5), col), Vector3(1, 1, 1)))
		tr.pad_materials.append(arrow)
		tr._quad_on_track(oo - 4.0, 4.0, lat - 2.2, lat + 2.2, 0.05, arrow, 2.0)


# ---------------------------------------------------------------- landmarks

## Sunset Shores: a striped lighthouse out on the point, its beam sweeping round.
static func _lighthouse(tr: Track) -> void:
	var at := _sea_spot(tr, 70.0)
	var root := Node3D.new()
	root.position = at
	tr.add_child(root)
	var stripes := Retro.mat(Color.WHITE, Retro.stripes(Color(0.9, 0.15, 0.15), Color(0.97, 0.97, 0.95)), Vector3(1, 3, 1), true)
	_mi(tr, tr._cyl(3.0, 4.5, 30.0, 10), stripes, Transform3D(Basis(Vector3.RIGHT, 0.0), Vector3(0, 15.0, 0)), root)
	_mi(tr, tr._cyl(6.0, 6.0, 1.0, 10), Retro.mat(Color(0.25, 0.25, 0.3)), Transform3D(Basis(), Vector3(0, 30.5, 0)), root)
	_mi(tr, tr._cyl(2.6, 2.6, 4.0, 10), Retro.glow(Color(1.0, 0.95, 0.6), 2.5), Transform3D(Basis(), Vector3(0, 33.0, 0)), root)
	_mi(tr, tr._cyl(0.0, 3.4, 3.0, 10), Retro.mat(Color(0.85, 0.15, 0.15)), Transform3D(Basis(), Vector3(0, 36.5, 0)), root)
	_mi(tr, tr._cyl(9.0, 11.0, 3.0, 8), Retro.mat(Color.WHITE, Retro.rock_tex(Color(0.55, 0.5, 0.45), 90), Vector3(3, 1, 1)), Transform3D(Basis(), Vector3(0, 0.6, 0)), root)
	var beam_pivot := Node3D.new()
	beam_pivot.position = Vector3(0, 33.0, 0)
	root.add_child(beam_pivot)
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(1.0, 0.95, 0.7, 0.18)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beam := tr._cyl(4.0, 0.5, 70.0, 8)
	_mi(tr, beam, bm, Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(35.0, 0, 0)), beam_pivot)
	tr.spinners.append([beam_pivot, Vector3.UP, 0.8])


## Sunset Shores: a beached pirate-looking wreck in the shallows.
static func _shipwreck(tr: Track) -> void:
	var at := _sea_spot(tr, 130.0) + Vector3(0, 0, 40.0)
	var root := Node3D.new()
	root.position = at
	root.rotation = Vector3(0.0, 0.7, 0.28)
	tr.add_child(root)
	var hull := Retro.mat(Color.WHITE, Retro.plank_tex(Color(0.4, 0.27, 0.17)), Vector3(4, 1, 1))
	_mi(tr, _box(Vector3(30.0, 7.0, 10.0)), hull, Transform3D(Basis(), Vector3(0, 2.0, 0)), root)
	_mi(tr, tr._cyl(0.0, 5.0, 10.0, 4), hull, Transform3D(Basis(Vector3.FORWARD, -PI / 2), Vector3(19.5, 2.0, 0)).scaled_local(Vector3(1.0, 1.0, 1.0)), root)
	_mi(tr, tr._cyl(0.45, 0.6, 24.0, 6), Retro.mat(Color.WHITE, Retro.bark_tex(Color(0.35, 0.24, 0.15))), Transform3D(Basis(Vector3.FORWARD, 0.3), Vector3(-2.0, 15.0, 0)), root)
	var sail := Retro.two_sided(Retro.mat(Color(0.92, 0.88, 0.78)))
	_mi(tr, _box(Vector3(9.0, 8.0, 0.1)), sail, Transform3D(Basis(Vector3.FORWARD, 0.3) * Basis(Vector3.UP, 1.4), Vector3(-4.5, 16.0, 0)), root)


## A spot out at sea for Sunset Shores (or simply off the track on other themes).
static func _sea_spot(tr: Track, out: float) -> Vector3:
	var best := Vector3.ZERO
	var best_x := INF
	var o := 0.0
	while o < tr.length:
		var p := tr.point_at(o)
		if p.x * tr.mirror_sign() < best_x:
			best_x = p.x * tr.mirror_sign()
			best = p
		o += 10.0
	return Vector3(best.x - (Track.EDGE + out) * tr.mirror_sign(), -0.4, best.z)


## Moonlit Gorge: a huge low moon. It ignores fog so it reads at any distance.
static func _moon(tr: Track, c: Color) -> void:
	var center := Vector3.ZERO
	for p: Vector3 in tr.curve.get_baked_points():
		center += p
	center /= tr.curve.get_baked_points().size()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = Retro.noise_tex(c, 0.08, 32, 61)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.disable_fog = true
	var s := tr._ball(70.0, 140.0, 16, 8)
	_mi(tr, s, m, Transform3D(Basis(), center + Vector3(-250.0 * tr.mirror_sign(), 210.0, -620.0)))


## Frostbite Pass: an ice palace on the mountainside.
static func _ice_castle(tr: Track) -> void:
	var at := _clear_spot(tr, 0.15, 1.0, 85.0)
	var root := Node3D.new()
	root.position = at
	root.rotation.y = 0.4
	tr.add_child(root)
	var ice := Retro.mat(Color.WHITE, Retro.brick_tex(Color(0.7, 0.86, 1.0), Color(0.93, 0.97, 1.0)), Vector3(3, 3, 1), true)
	var roof := Retro.mat(Color(0.35, 0.55, 0.95), null, Vector3.ONE, true)
	_mi(tr, _box(Vector3(40.0, 14.0, 22.0)), ice, Transform3D(Basis(), Vector3(0, 7.0, 0)), root)
	for c: Vector3 in [Vector3(-20, 0, -11), Vector3(20, 0, -11), Vector3(-20, 0, 11), Vector3(20, 0, 11), Vector3(0, 0, 0)]:
		var h := 34.0 if c == Vector3.ZERO else 22.0
		var r := 6.0 if c == Vector3.ZERO else 4.0
		_mi(tr, tr._cyl(r, r, h, 8), ice, Transform3D(Basis(), c + Vector3.UP * h * 0.5), root)
		_mi(tr, tr._cyl(0.0, r + 1.2, r * 2.0, 8), roof, Transform3D(Basis(), c + Vector3.UP * (h + r)), root)
	_mi(tr, _box(Vector3(6.0, 9.0, 0.5)), Retro.glow(Color(0.6, 0.85, 1.0), 1.5), Transform3D(Basis(), Vector3(0, 4.5, 11.1)), root)


## Candy Canyon: a three-tier cake with lit candles.
static func _cake(tr: Track) -> void:
	var at := _clear_spot(tr, 0.4, -1.0, 75.0)
	var root := Node3D.new()
	root.position = at
	tr.add_child(root)
	var tiers := [[34.0, 12.0, Color(1.0, 0.7, 0.8)], [24.0, 10.0, Color(0.98, 0.95, 0.9)], [14.0, 9.0, Color(0.6, 0.35, 0.22)]]
	var y := 0.0
	for t: Array in tiers:
		var m := Retro.mat(t[2], Retro.noise_tex(Color(1, 1, 1), 0.05, 16, 33), Vector3(4, 1, 1), true)
		_mi(tr, tr._cyl(t[0], t[0], t[1], 16), m, Transform3D(Basis(), Vector3(0, y + float(t[1]) * 0.5, 0)), root)
		_mi(tr, tr._cyl(float(t[0]) + 0.8, float(t[0]) + 0.8, 1.6, 16), Retro.mat(Color(1, 1, 1)), Transform3D(Basis(), Vector3(0, y + float(t[1]), 0)), root)
		y += t[1]
	for i in 6:
		var a := TAU * i / 6.0
		var p := Vector3(cos(a), 0, sin(a)) * 8.0 + Vector3.UP * y
		_mi(tr, tr._cyl(0.7, 0.7, 6.0, 6), Retro.mat(Color.WHITE, Retro.swirl_tex(Color(0.3, 0.6, 1.0), Color(1, 1, 1)), Vector3(1, 3, 1)), Transform3D(Basis(), p + Vector3.UP * 3.0), root)
		_mi(tr, tr._ball(0.8, 1.6, 6, 3), Retro.glow(Color(1.0, 0.7, 0.2), 3.0), Transform3D(Basis(), p + Vector3.UP * 6.8), root)
	_mi(tr, tr._ball(4.0, 8.0, 10, 5), Retro.mat(Color(0.9, 0.05, 0.12), null, Vector3.ONE, true), Transform3D(Basis(), Vector3(0, y + 3.5, 0)), root)


## Neon Overdrive: an advertising blimp circling over the city.
static func _blimp(tr: Track) -> void:
	var center := Vector3.ZERO
	for p: Vector3 in tr.curve.get_baked_points():
		center += p
	center /= tr.curve.get_baked_points().size()
	var pivot := Node3D.new()
	pivot.position = center + Vector3.UP * 70.0
	tr.add_child(pivot)
	tr.spinners.append([pivot, Vector3.UP, -0.06])
	var body := Node3D.new()
	body.position = Vector3(120.0, 0, 0)
	pivot.add_child(body)
	_mi(tr, tr._ball(9.0, 18.0, 12, 6), Retro.mat(Color(0.75, 0.76, 0.8), null, Vector3.ONE, true), Transform3D(Basis().scaled(Vector3(1.0, 1.0, 3.0)), Vector3.ZERO), body)
	for s: float in [-1.0, 1.0]:
		_mi(tr, _box(Vector3(0.6, 9.0, 6.0)), Retro.mat(Color(0.9, 0.2, 0.5)), Transform3D(Basis(Vector3.FORWARD, s * 0.6), Vector3(s * 3.0, 4.0, 24.0)), body)
	_mi(tr, _box(Vector3(5.0, 3.0, 9.0)), Retro.mat(Color(0.2, 0.2, 0.25)), Transform3D(Basis(), Vector3(0, -9.5, 0)), body)
	for s: float in [-1.0, 1.0]:
		_mi(tr, _box(Vector3(0.4, 7.0, 26.0)), Retro.glow(Color(0.2, 1.0, 1.0) if s > 0 else Color(1.0, 0.3, 0.8), 2.5), Transform3D(Basis(), Vector3(s * 9.2, 0, 0)), body)
		var sign := Label3D.new()
		sign.text = "GO GO!"
		sign.font = Retro.font()
		sign.font_size = 200
		sign.pixel_size = 0.03
		sign.shaded = false
		sign.modulate = Color(1.0, 0.95, 0.4)
		sign.outline_size = 0
		sign.transform = Transform3D(Basis(Vector3.UP, s * PI / 2), Vector3(s * 9.5, 0, 0))
		body.add_child(sign)

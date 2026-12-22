class_name Terrain
extends RefCounted
## The land around a track: one grid of vertices, dense near the road and coarser out to
## the horizon. It hugs the road, rolls up into hills further away, drops into the gorge
## and, at Sunset Shores, runs down a beach into the sea. Shade is painted into the
## vertex colours, the way console games of 2001-2004 lit their levels.

const CELL := 7.0
const SEA := -1.1

## Hill height per theme, and how wide the hills are.
const HILLS := {"beach": [7.0, 60.0], "night": [26.0, 90.0], "snow": [34.0, 100.0], "candy": [13.0, 55.0],
	"neon": [0.0, 60.0], "haunted": [11.0, 60.0], "arena": [0.0, 60.0]}

var tr: Track
var theme := ""
var _flat := Curve3D.new()   # the track seen from above, coarse, for quick distance checks
var _noise := FastNoiseLite.new()
var _hill := 0.0
## Dips under bridges: [from, length, depth, reach, soft ends].
var _dips: Array = []
var _river := {}


func setup(track: Track) -> void:
	tr = track
	theme = String(tr.data["theme"])
	var spec: Array = HILLS.get(theme, [0.0, 60.0])
	_hill = spec[0]
	_noise.seed = hash(tr.data["name"])
	_noise.frequency = 1.0 / float(spec[1])
	_noise.fractal_octaves = 3
	_flat.bake_interval = 6.0
	var n := int(tr.length / 6.0)
	for i in n + 1:
		var p := tr.point_at(tr.length * i / n)
		_flat.add_point(Vector3(p.x, 0, p.z))
	for f: Array in tr.data.get("features", []):
		match String(f[0]):
			"bridge": _dips.append([float(f[1]) * tr.length, float(f[2]), -17.0, 60.0, 9.0])
			"boardwalk": _dips.append([float(f[1]) * tr.length, float(f[2]), -3.6, 52.0, 14.0])
			"river":
				var o := float(f[1]) * tr.length
				_river = {"p": tr.point_at(o), "t": tr.tangent_at(o), "w": float(f[2])}


func _info(x: float, z: float) -> Array:
	var q := Vector3(x, 0, z)
	var off := _flat.get_closest_offset(q)
	var c := _flat.sample_baked(off)
	return [Vector2(x - c.x, z - c.z).length(), off / _flat.get_baked_length() * tr.length]


## Metres inland from the waterline at Sunset Shores (negative is sea).
func _inland(x: float, z: float) -> float:
	var ux := x * tr.mirror_sign()
	var bay := smoothstep(-10.0, 50.0, z) * (1.0 - smoothstep(110.0, 175.0, z))
	var shore := -38.0 - 34.0 * bay + sin(z * 0.045) * 5.0 - smoothstep(170.0, 420.0, z) * 60.0
	return minf(ux - shore, z + 252.0 + sin(ux * 0.05) * 7.0)


func height(x: float, z: float) -> float:
	var inf := _info(x, z)
	return _height(x, z, inf[0], inf[1])


func _height(x: float, z: float, d: float, o: float) -> float:
	var road := tr.point_at(o).y
	var near := road * 0.96 - 0.5
	var far := -0.5
	if _hill > 0.0:
		var n := _noise.get_noise_2d(x, z) * 0.5 + 0.5
		far = _hill * n * n * 1.5 + smoothstep(120.0, 420.0, d) * _hill * 0.8 * n
	if theme == "beach":
		far = lerpf(-7.0, far, smoothstep(-26.0, 30.0, _inland(x, z)))
	var t := smoothstep(Track.EDGE + 3.0, Track.EDGE + (16.0 if theme == "beach" else 62.0), d)
	var h := lerpf(near, far, t)
	for s: Dictionary in tr.shortcuts:
		var q := (s["curve"] as Curve3D).get_closest_point(Vector3(x, road, z))
		var sd := Vector2(x - q.x, z - q.z).length()
		h = lerpf(q.y - 0.5, h, smoothstep(Track.SC_HALF + 4.0, Track.SC_HALF + 20.0, sd))
	# Whatever the lanes and hills ask for, stay under the road and its verges.
	if d < Track.EDGE + 5.0:
		h = minf(h, minf(near, minf(tr.point_at(o - 5.0).y, tr.point_at(o + 5.0).y) - 0.35))
	for dip: Array in _dips:
		var into := tr.wrap_delta(o - float(dip[0]) - float(dip[1]) * 0.5)
		var along := 1.0 - smoothstep(float(dip[1]) * 0.5 - 2.0, float(dip[1]) * 0.5 + float(dip[4]), absf(into))
		h = lerpf(h, minf(h, float(dip[2])), along * (1.0 - smoothstep(float(dip[3]) * 0.6, float(dip[3]), d)))
	if not _river.is_empty():
		var v := Vector3(x, 0, z) - (_river["p"] as Vector3)
		v.y = 0.0
		var along := absf(v.dot(_river["t"]))
		if v.length() < 210.0:
			h = lerpf(minf(h, -1.6), h, smoothstep(float(_river["w"]) * 0.5 + 2.0, float(_river["w"]) * 0.5 + 12.0, along))
	return h


## Painted shade: patches of tone, wet sand, a dark line where the land meets the track.
func _shade(x: float, z: float, d: float, h: float, slope: float) -> Color:
	var n := _noise.get_noise_2d(x * 2.7 + 300.0, z * 2.7)
	var v := 1.0 + n * 0.22 - slope * 0.35
	v *= lerpf(0.72, 1.0, smoothstep(Track.EDGE, Track.EDGE + 7.0, d))
	var c := Color(v, v, v)
	match theme:
		"beach":
			# Scrubby grass on the dunes, wet sand by the water.
			c = c.lerp(Color(0.5, 0.74, 0.42) * v, smoothstep(0.5, 3.5, h) * clampf(0.75 + n, 0.0, 1.0))
			c = c.lerp(Color(0.66, 0.6, 0.56), 1.0 - smoothstep(SEA - 0.4, SEA + 0.9, h))
		"snow":
			c = Color(v * 0.93, v * 0.97, v * 1.03).lerp(Color(0.62, 0.72, 0.95), clampf(slope * 1.3 - 0.1, 0.0, 0.7))
		"night":
			c = c.lerp(Color(1.25, 0.85, 1.3) * v, smoothstep(4.0, 18.0, h))
		"candy":
			c = c.lerp(Color(1.0, 0.8, 0.94) * v, smoothstep(1.0, 8.0, h))
		"haunted":
			c = c.lerp(Color(0.8, 1.1, 0.7) * v, clampf(n * 2.0, 0.0, 0.7))
	c.a = 1.0
	return c


func _axis(lo: float, hi: float) -> PackedFloat32Array:
	var mid: Array[float] = []
	var v := lo
	while v < hi:
		mid.append(v)
		v += CELL
	mid.append(v)
	var step := CELL
	while v < hi + 1100.0:
		step *= 1.5
		v += step
		mid.append(v)
	step = CELL
	v = lo
	while v > lo - 1100.0:
		step *= 1.5
		v -= step
		mid.push_front(v)
	return PackedFloat32Array(mid)


func build() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in _flat.get_baked_points():
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	var xs := _axis(lo.x - 90.0, hi.x + 90.0)
	var zs := _axis(lo.y - 90.0, hi.y + 90.0)
	var w := xs.size()
	var verts := PackedVector3Array()
	var ds := PackedFloat32Array()
	for z in zs:
		for x in xs:
			var inf := _info(x, z)
			verts.append(Vector3(x, _height(x, z, inf[0], inf[1]), z))
			ds.append(inf[0])
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	for j in zs.size():
		for i in w:
			var k := j * w + i
			var a := verts[j * w + maxi(i - 1, 0)]
			var b := verts[j * w + mini(i + 1, w - 1)]
			var c := verts[maxi(j - 1, 0) * w + i]
			var e := verts[mini(j + 1, zs.size() - 1) * w + i]
			var nrm := (e - c).cross(b - a).normalized()
			normals.append(nrm)
			var v := verts[k]
			colors.append(_shade(v.x, v.z, ds[k], v.y, 1.0 - nrm.y))
			uvs.append(Vector2(v.x, v.z) / 9.0)
	var ground := Retro.mat(Color.WHITE, Retro.noise_tex(tr.data["ground"], 0.07, 64, 5))
	ground.vertex_color_use_as_albedo = true
	_mesh(verts, normals, colors, uvs, w, ground)
	if theme == "beach":
		_build_sea(xs, zs, verts)


## The sea shares the land's grid, so its colour can follow the depth: foam at the
## waterline, turquoise shallows, then deep blue.
func _build_sea(xs: PackedFloat32Array, zs: PackedFloat32Array, land: PackedVector3Array) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	for v in land:
		var depth := SEA - v.y
		verts.append(Vector3(v.x, SEA, v.z))
		normals.append(Vector3.UP)
		uvs.append(Vector2(v.x, v.z) / 14.0)
		var c := Color(0.05, 0.36, 0.68).lerp(Color(0.16, 0.78, 0.82), 1.0 - smoothstep(0.8, 5.0, depth))
		colors.append(c.lerp(Color(0.95, 1.0, 1.0), 1.0 - smoothstep(-0.2, 1.1, depth)))
	var m := Retro.mat(Color.WHITE, Retro.water_tex(), Vector3.ONE, true)
	m.vertex_color_use_as_albedo = true
	tr.water_mat = m
	_mesh(verts, normals, colors, uvs, xs.size(), m)


func _mesh(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array, w: int, m: Material) -> void:
	var idx := PackedInt32Array()
	for j in verts.size() / w - 1:
		for i in w - 1:
			var k := j * w + i
			idx.append_array(PackedInt32Array([k, k + 1, k + w, k + 1, k + w + 1, k + w]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_COLOR] = colors
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	tr.add_child(mi)

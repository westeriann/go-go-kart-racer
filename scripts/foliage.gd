class_name Foliage
extends RefCounted
## Low-poly plants and rocks built from code: cut-out leaf planes like the trees in
## PS2 racers, and jagged crags instead of smooth cones.

static func _finish(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()


## A curved trunk: stacked rings that lean over. `lean` metres sideways at the top.
static func trunk(h: float, r0: float, r1: float, lean: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 6
	const RINGS := 5
	for j in RINGS:
		for i in SEG:
			var q: Array[Vector3] = []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var t := float(j + c.y) / RINGS
				var a := TAU * float(i + c.x) / SEG
				var r := lerpf(r0, r1, t)
				q.append(Vector3(lean * t * t + cos(a) * r, h * t, sin(a) * r))
			var u0 := float(i) / SEG
			var u1 := float(i + 1) / SEG
			for v: Array in [[0, u0, 0], [1, u1, 0], [2, u0, 1], [1, u1, 0], [3, u1, 1], [2, u0, 1]]:
				st.set_uv(Vector2(v[1], j + int(v[2])))
				st.add_vertex(q[v[0]])
	return _finish(st)


## Palm crown: drooping fronds, each a bent strip of cut-out leaf.
static func palm_crown(at: Vector3, fronds := 8, reach := 3.9) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in fronds:
		var a := TAU * f / fronds + (0.2 if f % 2 == 0 else -0.1)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x) * 0.95
		var rise := 1.0 if f % 2 == 0 else 0.45
		var pts: Array[Vector3] = []
		for k in 5:
			var t := k / 4.0
			pts.append(at + out * reach * t + Vector3.UP * (rise * sin(t * PI * 0.62) * 1.5 - t * t * 2.6))
		for k in 4:
			# A shallow V across the leaf, so it reads from every side.
			for s: float in [-1.0, 1.0]:
				var a0 := pts[k]
				var a1 := pts[k + 1]
				var b0 := a0 + side * s - Vector3.UP * 0.35
				var b1 := a1 + side * s - Vector3.UP * 0.35
				var u := 0.5 + s * 0.5
				for v: Array in [[a0, 0.5, k], [a1, 0.5, k + 1], [b0, u, k], [b0, u, k], [a1, 0.5, k + 1], [b1, u, k + 1]]:
					st.set_uv(Vector2(v[1], float(v[2]) / 4.0))
					st.add_vertex(v[0])
	return _finish(st)


## Two or three crossed planes for grass and bushes.
static func cross(w: float, h: float, planes := 2) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in planes:
		var a := PI * i / planes
		var d := Vector3(cos(a), 0, sin(a)) * w * 0.5
		var up := Vector3.UP * h
		for v: Array in [[-d, 0, 1], [-d + up, 0, 0], [d, 1, 1], [d, 1, 1], [-d + up, 0, 0], [d + up, 1, 0]]:
			st.set_uv(Vector2(v[1], v[2]))
			# Lit from above whichever way the plane faces.
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	return st.commit()


## A fir: jagged skirts of cut-out branches round a trunk.
static func fir(tiers := 4) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 7
	for t in tiers:
		var f := float(t) / tiers
		var y1 := 1.2 + f * 6.2
		var top := Vector3(0, y1 + 3.4 - f * 0.8, 0)
		var r := lerpf(2.7, 1.0, f)
		for i in SEG:
			var a0 := TAU * i / SEG + t * 0.4
			var a1 := TAU * (i + 1) / SEG + t * 0.4
			var p0 := Vector3(cos(a0) * r, y1, sin(a0) * r)
			var p1 := Vector3(cos(a1) * r, y1, sin(a1) * r)
			for v: Array in [[top, 0.5, 0.0], [p1, 1.0, 1.0], [p0, 0.0, 1.0]]:
				st.set_uv(Vector2(v[1], v[2]))
				st.add_vertex(v[0])
	return _finish(st)


## A jagged mountain, unit size (radius 1, height 1, base at y = -0.5). `cap` is painted
## on the top part: snow, icing or lit rock.
static func crag(seed_val: int, body := Color.WHITE, cap := Color.WHITE, cap_from := 2.0) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	const SEG := 9
	var levels := [[-0.5, 1.0], [-0.2, 0.78], [0.05, 0.58], [0.28, 0.34], [0.46, 0.1]]
	var grid: Array = []
	for l: Array in levels:
		var ring: Array[Vector3] = []
		for i in SEG:
			var a := TAU * i / SEG
			var r := float(l[1]) * rng.randf_range(0.72, 1.25)
			ring.append(Vector3(cos(a) * r, float(l[0]) + (rng.randf_range(-0.07, 0.07) if float(l[0]) > -0.5 else 0.0), sin(a) * r))
		grid.append(ring)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var tip := Vector3(rng.randf_range(-0.06, 0.06), 0.55, rng.randf_range(-0.06, 0.06))
	var put := func(p: Vector3, u: float) -> void:
		var h := p.y + 0.5
		st.set_color(cap if h > cap_from + (u * 0.5 - floorf(u * 0.5)) * 0.12 else body.lerp(Color.WHITE, h * 0.25) * lerpf(0.72, 1.0, h))
		st.set_uv(Vector2(u, h * 3.0))
		st.add_vertex(p)
	for j in levels.size() - 1:
		for i in SEG:
			var n := (i + 1) % SEG
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j][n]
			var c: Vector3 = grid[j + 1][i]
			var d: Vector3 = grid[j + 1][n]
			put.call(a, float(i)); put.call(b, float(i + 1)); put.call(c, float(i))
			put.call(b, float(i + 1)); put.call(d, float(i + 1)); put.call(c, float(i))
	for i in SEG:
		put.call(grid[-1][i], float(i))
		put.call(grid[-1][(i + 1) % SEG], float(i + 1))
		put.call(tip, i + 0.5)
	st.generate_normals()
	return st.commit()

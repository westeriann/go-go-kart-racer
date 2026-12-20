class_name TrackHazard
extends Node3D
## Things on the track that spin you out if you run into them:
## - snowball: a giant snowball rolls across the road every few seconds
## - ghost: a sheet ghost swoops back and forth over the road
## - train: a level crossing; lights flash, then a train thunders across
## Each one moves on its own clock; Race asks `hits(kart)` every physics frame.

const TRAIN_SPEED := 32.0
const TRAIN_CARS := 4
const CAR_LEN := 9.0

var kind := ""
var track: Track
var offset := 0.0
var t := 0.0
var period := 5.0
var _span := 0.0
var _body: Node3D
var _lights: Array[MeshInstance3D] = []
var _light_on: PsxMat
var _light_off: PsxMat
var _active := false
var _dir := 1.0
var _lat := 0.0


func setup(tr: Track, k: String, frac: float, start_t: float) -> void:
	track = tr
	kind = k
	offset = frac * tr.length
	t = start_t
	_span = Track.EDGE + 8.0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	match kind:
		"snowball":
			period = 5.0
			_body = Node3D.new()
			add_child(_body)
			var ball := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 2.0
			s.height = 4.0
			s.radial_segments = 8
			s.rings = 5
			ball.mesh = s
			ball.material_override = Retro.mat(Color.WHITE, Retro.rock_tex(Color(0.92, 0.95, 1.0), 8), Vector3(2, 2, 1))
			_body.add_child(ball)
			# Rocks and a stick frozen in it, so the roll reads.
			for i in 3:
				var bit := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.5, 0.5, 0.5)
				bit.mesh = bm
				bit.material_override = Retro.mat(Color(0.35, 0.32, 0.3))
				var a := TAU * i / 3.0
				bit.position = Vector3(cos(a), sin(a), 0.0) * 1.95
				_body.add_child(bit)
		"ghost":
			period = 7.0
			_body = Node3D.new()
			add_child(_body)
			var sheet := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.0
			c.bottom_radius = 1.3
			c.height = 2.6
			c.radial_segments = 7
			c.rings = 1
			sheet.mesh = c
			sheet.material_override = Retro.transparent(Retro.glow(Color(0.85, 0.95, 1.0, 0.75), 0.8))
			_body.add_child(sheet)
			var head := MeshInstance3D.new()
			var hs := SphereMesh.new()
			hs.radius = 0.85
			hs.height = 1.7
			hs.radial_segments = 7
			hs.rings = 4
			head.mesh = hs
			head.position.y = 1.0
			head.material_override = sheet.material_override
			_body.add_child(head)
			for sx: float in [-1.0, 1.0]:
				var eye := MeshInstance3D.new()
				var em := BoxMesh.new()
				em.size = Vector3(0.22, 0.34, 0.1)
				eye.mesh = em
				eye.material_override = Retro.unshaded(Color(0.05, 0.02, 0.1))
				eye.position = Vector3(sx * 0.3, 1.1, -0.8)
				_body.add_child(eye)
		"train":
			period = 11.0
			_build_crossing()
	_update(0.0)


func _build_crossing() -> void:
	var b := track.basis_at(offset)
	var p := track.point_at(offset)
	# Rails across the road and the posts with flashing lights on both sides.
	var rail_m := Retro.mat(Color(0.55, 0.55, 0.6), null, Vector3.ONE, true)
	for dz: float in [-0.75, 0.75]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(_span * 2.0 + 40.0, 0.12, 0.14)
		rail.mesh = rm
		rail.material_override = rail_m
		rail.transform = Transform3D(b, p + b.z * dz + Vector3.UP * 0.06)
		track.add_child(rail)
	_light_on = Retro.glow(Color(1.0, 0.15, 0.1), 3.0)
	_light_off = Retro.mat(Color(0.25, 0.05, 0.05))
	for side: float in [-1.0, 1.0]:
		var post_p := p + b.x * side * (Track.EDGE + 1.0) + b.z * (side * 3.5)
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.3, 4.0, 0.3)
		post.mesh = pm
		post.material_override = Retro.mat(Color(0.9, 0.9, 0.9))
		post.transform = Transform3D(b, post_p + Vector3.UP * 2.0)
		track.add_child(post)
		var sign_m := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(1.8, 0.35, 0.08)
		sign_m.mesh = sm
		sign_m.material_override = Retro.mat(Color.WHITE, Retro.hazard())
		sign_m.transform = Transform3D(b * Basis(Vector3.FORWARD, 0.6), post_p + Vector3.UP * 3.6)
		track.add_child(sign_m)
		for lx: float in [-0.35, 0.35]:
			var l := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.32, 0.32, 0.2)
			l.mesh = lm
			l.material_override = _light_off
			l.transform = Transform3D(b, post_p + Vector3.UP * 2.9 + b.x * lx)
			track.add_child(l)
			_lights.append(l)
	_body = Node3D.new()
	add_child(_body)
	var car_m := Retro.mat(Color.WHITE, Retro.windows_tex(Color(0.2, 0.22, 0.3), Color(1.0, 0.9, 0.5), 4), Vector3(3, 1, 1))
	var nose_m := Retro.mat(Color(0.95, 0.2, 0.45), null, Vector3.ONE, true)
	for i in TRAIN_CARS:
		var car := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(CAR_LEN - 0.6, 3.2, 3.0)
		car.mesh = cm
		car.material_override = nose_m if i == 0 else car_m
		car.position = Vector3(-i * CAR_LEN, 1.9, 0)
		_body.add_child(car)
		var stripe := MeshInstance3D.new()
		var stm := BoxMesh.new()
		stm.size = Vector3(CAR_LEN - 0.5, 0.25, 3.05)
		stripe.mesh = stm
		stripe.material_override = Retro.glow(Color(0.1, 0.9, 1.0), 1.5)
		stripe.position = Vector3(-i * CAR_LEN, 0.6, 0)
		_body.add_child(stripe)


func _process(delta: float) -> void:
	_update(delta)


func _update(delta: float) -> void:
	t += delta
	var b := track.basis_at(offset)
	var p := track.point_at(offset)
	var phase := fmod(t, period)
	match kind:
		"snowball":
			# Rolls across in 2.6 s, alternating sides, then rests out of sight.
			var cross := 2.6
			var n := int(t / period)
			_dir = 1.0 if n % 2 == 0 else -1.0
			_active = phase < cross
			var f := phase / cross if _active else 1.0
			_lat = lerpf(-_span, _span, f) * _dir
			visible = _active
			position = p + b.x * _lat + Vector3.UP * 2.0
			_body.basis = Basis(b.z, -_lat / 2.0)
		"ghost":
			_active = true
			_lat = sin(t * TAU / period) * (Track.ROAD_HALF + 1.5)
			var bob := 1.3 + sin(t * 3.1) * 0.35
			position = p + b.x * _lat + Vector3.UP * bob
			var face := b * Basis(Vector3.UP, PI * 0.5 * signf(cos(t * TAU / period)))
			_body.basis = face
		"train":
			var warn := 2.2
			var run := (_span * 2.0 + TRAIN_CARS * CAR_LEN) / TRAIN_SPEED
			var n := int(t / period)
			_dir = 1.0 if n % 2 == 0 else -1.0
			var flashing := phase < warn + run
			var on := flashing and int(t * 4.0) % 2 == 0
			for i in _lights.size():
				_lights[i].material_override = _light_on if (on == (i % 2 == 0)) else _light_off
			_active = phase >= warn and phase < warn + run
			visible = _active
			var head := lerpf(-_span, _span + TRAIN_CARS * CAR_LEN, (phase - warn) / run) if _active else -_span
			_lat = head * _dir
			position = p + b.x * _lat
			basis = b * Basis(Vector3.UP, 0.0 if _dir > 0.0 else PI)


## True while the hazard overlaps the kart.
func hits(k: Kart) -> bool:
	if not _active:
		return false
	var rel := k.global_position - global_position
	match kind:
		"snowball":
			rel.y = 0.0
			return rel.length() < 2.6
		"ghost":
			return rel.length() < 1.9
		"train":
			var local := global_transform.basis.inverse() * rel
			return local.x < CAR_LEN * 0.5 and local.x > -CAR_LEN * (TRAIN_CARS - 0.5) and absf(local.z) < 2.2
	return false


## Seconds until the next crossing starts (for the warning sound).
func warning_now() -> bool:
	return kind == "train" and fmod(t, period) < 0.05

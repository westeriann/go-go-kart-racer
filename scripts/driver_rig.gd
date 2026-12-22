class_name DriverRig
extends Node3D
## A chunky low-poly driver with a face that emotes. The kart feeds it steering, speed
## and events; animate() turns that into leaning, head turns, blinking, arm pumps,
## fist shakes, dizzy stars and cheering. Faces look toward -Z (the kart's front).

const PRIORITY := {"idle": 0, "excited": 1, "happy": 2, "angry": 2, "sad": 2, "cheer": 3, "dizzy": 4}

var data: Dictionary
var emotion := "idle"
var emotion_time := 0.0
var steer := 0.0
var speed_frac := 0.0
var boosting := false
var drifting := false
var airborne := false
var look_yaw := 0.0
var look_time := 0.0

var _t := 0.0
var _blink_t := 2.0
var _blinking := 0.0
var _head_yaw := 0.0
var _steer_s := 0.0
var _r := 0.42
var head: Node3D
var wheel: Node3D
var torso: Node3D
var arm_l: Node3D
var arm_r: Node3D
var eyes: Array[Node3D] = []
var pupils: Array[Node3D] = []
var brows: Array[Node3D] = []
var mouth: Node3D
var mouth_mid: MeshInstance3D
var mouth_corners: Array[MeshInstance3D] = []
var stars: Node3D
var _spinner: Node3D
var _ears: Array[Node3D] = []
var _tail: Node3D
var _antenna_ball: Node3D


func _init(d: Dictionary) -> void:
	data = d
	_t = randf() * 10.0
	_build()


# ---------------------------------------------------------------- public

func emote(e: String, dur := 1.4) -> void:
	if emotion != "idle" and emotion_time > 0.0 and PRIORITY.get(e, 0) < PRIORITY.get(emotion, 0):
		return
	emotion = e
	emotion_time = dur


## Turn the head toward a point given in the kart's local space.
func look_local(local: Vector3, dur := 0.8) -> void:
	look_yaw = clampf(atan2(-local.x, -local.z), -1.9, 1.9)
	look_time = dur


func mirror(src: DriverRig) -> void:
	emotion = src.emotion
	emotion_time = src.emotion_time
	steer = src.steer
	speed_frac = src.speed_frac
	boosting = src.boosting
	drifting = src.drifting
	airborne = src.airborne
	look_yaw = src.look_yaw
	look_time = src.look_time
	_blinking = src._blinking
	_blink_t = 10.0


# ---------------------------------------------------------------- build

func _m(c: Color) -> PsxMat:
	return Retro.mat(c)


func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


func _ball(parent: Node3D, r: float, pos: Vector3, m: Material, hemi := false, seg := 7) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * (1.0 if hemi else 2.0)
	s.is_hemisphere = hemi
	s.radial_segments = seg
	s.rings = 3 if hemi else 4
	mi.mesh = s
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


func _cone(parent: Node3D, top: float, bottom: float, h: float, pos: Vector3, m: Material, seg := 5) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	mi.mesh = c
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build() -> void:
	var skin := _m(data.get("skin", Color(1, 0.8, 0.65)))
	var outfit := _m(data.get("accent", Color.WHITE))
	var hair := _m(data.get("hair", Color(0.2, 0.15, 0.1)))
	var dark := _m(Color(0.08, 0.08, 0.1))
	var white := Retro.unshaded(Color(1, 1, 1))
	# Torso (a chunky block) and arms that hold the wheel.
	torso = Node3D.new()
	add_child(torso)
	_box(torso, Vector3(0.62, 0.58, 0.42), Vector3(0, 0.3, 0), outfit)
	# A steering wheel with a rim, a spoke and a column down into the dash.
	wheel = Node3D.new()
	wheel.position = Vector3(0, 0.36, -0.62)
	wheel.rotation = Vector3(deg_to_rad(62), 0, 0)
	add_child(wheel)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.15
	tm.outer_radius = 0.22
	tm.rings = 10
	tm.ring_segments = 5
	rim.mesh = tm
	rim.material_override = dark
	wheel.add_child(rim)
	_box(wheel, Vector3(0.34, 0.03, 0.06), Vector3.ZERO, _m(Color(0.75, 0.76, 0.8)))
	_cone(self, 0.04, 0.04, 0.4, Vector3(0, 0.27, -0.79), dark, 5).rotation = Vector3(deg_to_rad(62), 0, 0)
	for sx: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(sx * 0.38, 0.5, 0)
		torso.add_child(arm)
		_box(arm, Vector3(0.17, 0.17, 0.5), Vector3(0, 0, -0.25), outfit)
		_ball(arm, 0.11, Vector3(0, 0, -0.52), skin, false, 6)
		if sx < 0.0:
			arm_l = arm
		else:
			arm_r = arm
	# Head
	head = Node3D.new()
	head.position = Vector3(0, 0.82, 0)
	torso.add_child(head)
	match data.get("head", "round"):
		"big":
			_r = 0.5
			_ball(head, _r, Vector3.ZERO, skin, false, 8)
		"square":
			_r = 0.38
			_box(head, Vector3(0.8, 0.72, 0.76), Vector3.ZERO, skin)
		"dome":
			_r = 0.4
			_ball(head, _r, Vector3.ZERO, skin, false, 8)
		_:
			_r = 0.43
			_ball(head, _r, Vector3.ZERO, skin, false, 8)
	var fz := -_r - 0.005
	# Eyes: white blocks with black pupils, the main source of expression.
	for sx: float in [-1.0, 1.0]:
		var eye := _box(head, Vector3(0.17, 0.22, 0.05), Vector3(sx * 0.15, 0.05, fz), white)
		eyes.append(eye)
		var pupil := _box(eye, Vector3(0.085, 0.12, 0.03), Vector3(0, -0.01, -0.025), dark)
		pupils.append(pupil)
	if data.get("style", "") == "flattop":
		brows.append(_box(head, Vector3(0.52, 0.08, 0.05), Vector3(0, 0.21, fz - 0.01), hair))
	else:
		for sx: float in [-1.0, 1.0]:
			brows.append(_box(head, Vector3(0.18, 0.05, 0.05), Vector3(sx * 0.15, 0.22, fz - 0.01), dark))
	# Mouth: a middle piece plus two corners that curl up (smile) or down (frown).
	var lip := Retro.unshaded(Color(0.45, 0.06, 0.12))
	mouth = Node3D.new()
	mouth.position = Vector3(0, -0.17, fz)
	head.add_child(mouth)
	mouth_mid = _box(mouth, Vector3(0.14, 0.07, 0.05), Vector3.ZERO, lip)
	for sx: float in [-1.0, 1.0]:
		mouth_corners.append(_box(mouth, Vector3(0.08, 0.06, 0.05), Vector3(sx * 0.1, 0, 0), lip))
	_build_style(hair, dark, skin)
	# Dizzy stars
	stars = Node3D.new()
	stars.position = Vector3(0, _r + 0.25, 0)
	stars.visible = false
	head.add_child(stars)
	var star_m := Retro.glow(Color(1, 0.9, 0.2), 2.0)
	for i in 3:
		var s := _box(stars, Vector3(0.12, 0.12, 0.12), Vector3(cos(TAU * i / 3.0) * 0.45, 0, sin(TAU * i / 3.0) * 0.45), star_m)
		s.rotation = Vector3(0.6, 0.6, 0)


func _build_style(hair: Material, dark: Material, skin: Material) -> void:
	var r := _r
	match data.get("style", ""):
		"spikes":
			_ball(head, r + 0.02, Vector3(0, 0.06, 0.04), hair, true, 8)
			for i in 5:
				var a := -1.0 + i * 0.5
				var c := _cone(head, 0.0, 0.17, 0.55, Vector3(sin(a) * 0.26, r * 0.85, 0.05), hair, 4)
				c.rotation = Vector3(0.55, 0, -a * 0.8)
			_box(head, Vector3(r * 2.08, 0.07, 0.12), Vector3(0, 0.33, -r * 0.55), dark)
			for sx: float in [-1.0, 1.0]:
				var lens := _cone(head, 0.09, 0.09, 0.06, Vector3(sx * 0.15, 0.36, -r + 0.02), Retro.glow(Color(0.5, 0.9, 1.0), 0.6), 6)
				lens.rotation = Vector3(PI / 2, 0, 0)
		"propeller":
			var cap_m := Retro.mat(data["accent"])
			_ball(head, r + 0.02, Vector3(0, 0.05, 0), cap_m, true, 8)
			_box(head, Vector3(0.5, 0.05, 0.3), Vector3(0, 0.1, -r - 0.05), cap_m)
			_cone(head, 0.03, 0.03, 0.2, Vector3(0, r + 0.12, 0), dark, 4)
			_spinner = Node3D.new()
			_spinner.position = Vector3(0, r + 0.22, 0)
			head.add_child(_spinner)
			_box(_spinner, Vector3(0.8, 0.03, 0.12), Vector3.ZERO, Retro.mat(Color(1, 0.25, 0.25)))
			_box(_spinner, Vector3(0.12, 0.03, 0.8), Vector3.ZERO, Retro.mat(Color(0.25, 0.5, 1.0)))
		"flattop":
			_box(head, Vector3(0.84, 0.3, 0.8), Vector3(0, 0.48, 0.02), hair)
			_box(head, Vector3(0.82, 0.25, 0.3), Vector3(0, -0.3, -0.3), skin)
		"ponytail":
			_ball(head, r + 0.03, Vector3(0, 0.04, 0.02), hair, true, 8)
			_tail = Node3D.new()
			_tail.position = Vector3(0, 0.3, r * 0.8)
			head.add_child(_tail)
			var tail_ball := _ball(_tail, 0.17, Vector3(0, -0.05, 0.25), hair, false, 6)
			tail_ball.scale = Vector3(1, 1.8, 1)
			var bow := Retro.mat(Color(1, 0.95, 0.2))
			_box(_tail, Vector3(0.36, 0.14, 0.08), Vector3(0, 0, 0.05), bow)
			_box(head, Vector3(0.6, 0.09, 0.12), Vector3(0, 0.42, -r * 0.6), dark)
		"beanie":
			var hat := Retro.mat(Color(0.85, 0.15, 0.15))
			_ball(head, r + 0.04, Vector3(0, 0.08, 0), hat, true, 8)
			_box(head, Vector3(r * 2.1, 0.12, r * 2.1), Vector3(0, 0.1, 0), Retro.mat(Color(0.95, 0.95, 0.9)))
			_ball(head, 0.12, Vector3(0, r + 0.12, 0), Retro.mat(Color(0.95, 0.95, 0.9)), false, 6)
			_box(head, Vector3(0.6, 0.28, 0.16), Vector3(0, -0.3, -r + 0.06), hair)
			_box(head, Vector3(0.36, 0.07, 0.06), Vector3(0, -0.08, -r - 0.02), hair)
		"bunny":
			var band := Retro.mat(Color(1, 0.4, 0.7))
			_box(head, Vector3(r * 2.05, 0.08, 0.12), Vector3(0, r * 0.7, 0), band)
			for sx: float in [-1.0, 1.0]:
				var ear := Node3D.new()
				ear.position = Vector3(sx * 0.17, r * 0.8, 0)
				head.add_child(ear)
				_box(ear, Vector3(0.14, 0.6, 0.07), Vector3(0, 0.3, 0), band)
				_box(ear, Vector3(0.07, 0.45, 0.02), Vector3(0, 0.3, -0.04), Retro.mat(Color(1, 0.9, 0.95)))
				ear.rotation.z = -sx * 0.25
				_ears.append(ear)
			_ball(head, r + 0.02, Vector3(0, 0.03, 0.03), Retro.mat(data["hair"]), true, 8)
		"afro":
			_ball(head, r + 0.17, Vector3(0, 0.26, 0.24), hair, false, 7)
			var phones := Retro.mat(Color(0.9, 0.2, 0.2))
			for sx: float in [-1.0, 1.0]:
				var cup := _cone(head, 0.15, 0.15, 0.12, Vector3(sx * (r + 0.04), 0, 0), phones, 8)
				cup.rotation = Vector3(0, 0, PI / 2)
			_box(head, Vector3(r * 2.2, 0.08, 0.1), Vector3(0, r + 0.2, -0.05), phones)
		"antenna":
			var glass := Retro.transparent(Retro.mat(Color(0.7, 0.9, 1.0, 0.25), null, Vector3.ONE, true))
			_ball(head, r + 0.17, Vector3(0, 0.02, 0), glass, false, 10)
			_cone(head, 0.025, 0.025, 0.4, Vector3(0, r + 0.35, 0), Retro.mat(Color(0.7, 0.7, 0.75)), 4)
			_antenna_ball = _ball(head, 0.09, Vector3(0, r + 0.58, 0), Retro.glow(data["hair"], 3.0), false, 6)
		"crown":
			# A chunky gold crown with five points and a red gem, over a big moustache.
			var gold := Retro.mat(Color(1.0, 0.78, 0.15), null, Vector3.ONE, true)
			_cone(head, r * 0.92, r * 0.95, 0.22, Vector3(0, r * 0.8, 0), gold, 8)
			for i in 5:
				var a := TAU * i / 5.0
				_cone(head, 0.0, 0.09, 0.24, Vector3(sin(a) * r * 0.82, r * 0.8 + 0.22, cos(a) * r * 0.82), gold, 4)
			_box(head, Vector3(0.12, 0.12, 0.06), Vector3(0, r * 0.82, -r * 0.93), Retro.glow(Color(1.0, 0.15, 0.2), 1.5))
			for sx: float in [-1.0, 1.0]:
				var tash := _box(head, Vector3(0.26, 0.09, 0.08), Vector3(sx * 0.13, -0.09, -r - 0.03), hair)
				tash.rotation.z = sx * 0.3
		"visor":
			# A boxy robot helmet: a glowing visor strip and an aerial that blinks.
			var shell := Retro.mat(data["hair"], null, Vector3.ONE, true)
			_box(head, Vector3(r * 2.2, 0.22, r * 2.2), Vector3(0, r * 0.82, 0), shell)
			_box(head, Vector3(0.12, 0.12, 0.12), Vector3(-r - 0.04, 0.0, 0.0), shell)
			_box(head, Vector3(0.12, 0.12, 0.12), Vector3(r + 0.04, 0.0, 0.0), shell)
			_box(head, Vector3(r * 2.0, 0.05, 0.04), Vector3(0, 0.22, -r - 0.03), Retro.glow(Color(0.3, 1.0, 0.5), 1.4))
			_cone(head, 0.02, 0.02, 0.35, Vector3(r * 0.5, r + 0.3, 0), Retro.mat(Color(0.6, 0.6, 0.65)), 4)
			_antenna_ball = _ball(head, 0.07, Vector3(r * 0.5, r + 0.5, 0), Retro.glow(Color(1.0, 0.3, 0.2), 3.0), false, 5)
		"cap":
			# A grease-stained mechanic's cap worn backwards, with goggles pushed up.
			var cap := Retro.mat(Color(0.2, 0.35, 0.7))
			_ball(head, r + 0.04, Vector3(0, 0.1, 0.02), cap, true, 8)
			var bill := _box(head, Vector3(0.42, 0.05, 0.3), Vector3(0, r * 0.55, r + 0.08), cap)
			bill.rotation.x = -0.25
			_box(head, Vector3(0.1, 0.1, 0.04), Vector3(0.18, r * 0.75, r * 0.6), Retro.mat(Color(0.12, 0.1, 0.08)))
			var strap := Retro.mat(Color(0.15, 0.12, 0.1))
			_box(head, Vector3(r * 2.12, 0.07, r * 2.12), Vector3(0, r * 0.38, 0), strap)
			var lens := Retro.glow(Color(1.0, 0.75, 0.3), 0.8)
			for sx: float in [-1.0, 1.0]:
				var g := _cone(head, 0.1, 0.1, 0.08, Vector3(sx * 0.14, r * 0.42, -r - 0.02), lens, 8)
				g.rotation = Vector3(PI / 2, 0, 0)
			_box(head, Vector3(0.5, 0.2, 0.14), Vector3(0, -0.22, -r + 0.05), hair)


# ---------------------------------------------------------------- animate

func animate(delta: float) -> void:
	_t += delta
	if emotion_time > 0.0:
		emotion_time -= delta
		if emotion_time <= 0.0:
			emotion = "idle"
	_steer_s = lerpf(_steer_s, steer, 1.0 - exp(-10.0 * delta))
	var e := emotion
	var bounce := 0.0
	if e in ["happy", "cheer", "excited"]:
		bounce = absf(sin(_t * 14.0)) * 0.07
	var bob := sin(_t * (6.0 + speed_frac * 10.0)) * 0.018 * (0.4 + speed_frac)
	# Lean into turns, more when drifting.
	var lean := -_steer_s * (0.18 + (0.16 if drifting else 0.0))
	if e == "dizzy":
		lean = sin(_t * 9.0) * 0.25
	wheel.rotation.z = -_steer_s * 0.9 if e != "dizzy" else sin(_t * 9.0)
	torso.rotation = Vector3(-0.08 * speed_frac, 0, lean)
	torso.position = Vector3(0, bob + bounce, 0)
	# Head: looks into the turn, glances at rivals, tips back when boosting.
	var target_yaw := -_steer_s * 0.4
	if look_time > 0.0:
		look_time -= delta
		target_yaw = look_yaw
	elif e == "dizzy":
		target_yaw = sin(_t * 8.0) * 0.6
	_head_yaw = lerp_angle(_head_yaw, target_yaw, 1.0 - exp(-9.0 * delta))
	var pitch := 0.0
	if boosting or e == "excited":
		pitch = 0.25
	elif e == "sad":
		pitch = -0.35
	elif e == "cheer":
		pitch = 0.3
	var roll := lean * 0.5 + (sin(_t * 9.0) * 0.3 if e == "dizzy" else 0.0)
	if e == "angry":
		roll += sin(_t * 30.0) * 0.06
	head.rotation = Vector3(pitch, _head_yaw, roll)
	# Arms: hold the wheel and steer, or pump, shake, flail and cheer.
	var l := Vector3(-0.35 + _steer_s * 0.35, 0, 0)
	var r := Vector3(-0.35 - _steer_s * 0.35, 0, 0)
	match e:
		"happy":
			r = Vector3(2.0 + sin(_t * 16.0) * 0.4, 0, 0.2)
		"cheer":
			l = Vector3(2.4, 0, -0.3 + sin(_t * 10.0) * 0.35)
			r = Vector3(2.4, 0, 0.3 - sin(_t * 10.0) * 0.35)
		"angry":
			r = Vector3(1.6 + sin(_t * 32.0) * 0.18, 0, 0.3)
		"dizzy":
			l = Vector3(sin(_t * 11.0) * 0.9, 0, -0.5)
			r = Vector3(-sin(_t * 11.0) * 0.9, 0, 0.5)
		"sad":
			l = Vector3(-0.75, 0, 0)
			r = Vector3(-0.75, 0, 0)
	arm_l.rotation = arm_l.rotation.lerp(l, 1.0 - exp(-14.0 * delta))
	arm_r.rotation = arm_r.rotation.lerp(r, 1.0 - exp(-14.0 * delta))
	_animate_face(delta, e)
	# Accessories react to speed.
	if _spinner:
		_spinner.rotation.y += delta * (4.0 + speed_frac * 40.0)
	for i in _ears.size():
		var sx := -1.0 if i == 0 else 1.0
		_ears[i].rotation = Vector3(0.15 + speed_frac * 0.9 + sin(_t * 7.0 + i) * 0.08, 0, -sx * 0.25)
	if _tail:
		_tail.rotation = Vector3(0.2 + speed_frac * 0.7, 0, sin(_t * 5.0) * 0.25 + _steer_s * 0.4)
	if _antenna_ball:
		_antenna_ball.position.y = _r + 0.58 + sin(_t * 6.0) * 0.04
	stars.visible = e == "dizzy"
	if stars.visible:
		stars.rotation.y += delta * 6.0


func _animate_face(delta: float, e: String) -> void:
	# Blink every few seconds.
	_blink_t -= delta
	if _blink_t <= 0.0:
		_blinking = 0.12
		_blink_t = randf_range(1.6, 4.5)
	_blinking = maxf(0.0, _blinking - delta)
	var eye_h := 1.0
	if _blinking > 0.0:
		eye_h = 0.12
	elif e in ["happy", "cheer"]:
		eye_h = 0.45
	elif e == "angry":
		eye_h = 0.7
	elif e == "excited":
		eye_h = 1.25
	for eye in eyes:
		eye.scale = Vector3(1, eye_h, 1)
	# Pupils track steering or a glance; spin when dizzy.
	var px := clampf(-_steer_s * 0.03 - (look_yaw * 0.02 if look_time > 0.0 else 0.0), -0.04, 0.04)
	for i in pupils.size():
		if e == "dizzy":
			var a := _t * 12.0 + i * PI
			pupils[i].position = Vector3(cos(a) * 0.04, sin(a) * 0.05, -0.025)
		else:
			pupils[i].position = Vector3(px, -0.01, -0.025)
	# Brows tell most of the mood.
	for i in brows.size():
		var side := (-1.0 if i == 0 else 1.0) if brows.size() == 2 else 0.0
		var rz := 0.0
		var y := 0.22
		match e:
			"angry":
				rz = side * 0.45
				y = 0.18
			"sad":
				rz = -side * 0.35
				y = 0.24
			"happy", "cheer", "excited":
				y = 0.27
			"dizzy":
				rz = sin(_t * 10.0 + i) * 0.4
		brows[i].rotation.z = lerpf(brows[i].rotation.z, rz, 1.0 - exp(-15.0 * delta))
		brows[i].position.y = lerpf(brows[i].position.y, y, 1.0 - exp(-15.0 * delta))
	# Mouth: [mid width, mid height, corner lift, corner tilt].
	var w := 1.0
	var h := 1.0
	var lift := 0.0
	var tilt := 0.0
	var wobble := 0.0
	match e:
		"happy":
			w = 1.3
			lift = 0.04
			tilt = 0.6
		"cheer":
			w = 1.2
			h = 2.6
			lift = 0.05
			tilt = 0.5
		"excited":
			w = 0.6
			h = 2.4
		"angry":
			w = 1.4
			h = 0.6
			lift = -0.015
			tilt = -0.25
		"sad":
			w = 0.8
			lift = -0.04
			tilt = -0.6
		"dizzy":
			wobble = sin(_t * 14.0) * 0.4
			lift = sin(_t * 9.0) * 0.03
	if airborne and e == "idle":
		w = 0.6
		h = 2.0
	var k := 1.0 - exp(-18.0 * delta)
	mouth_mid.scale = mouth_mid.scale.lerp(Vector3(w, h, 1), k)
	var spread := 0.07 * w + 0.03
	for i in mouth_corners.size():
		var sx := -1.0 if i == 0 else 1.0
		var mc := mouth_corners[i]
		mc.position = mc.position.lerp(Vector3(sx * spread, lift, 0), k)
		mc.rotation.z = lerpf(mc.rotation.z, sx * tilt, k)
		mc.scale = mc.scale.lerp(Vector3(1, maxf(1.0, h * 0.7), 1), k)
	mouth.rotation.z = wobble
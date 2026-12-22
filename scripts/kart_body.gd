class_name KartBody
extends RefCounted
## Builds each racer's own kart: a few chunky low-poly shapes and one tiny painted texture,
## the way an early-2000s console racer did it. Shapes that share a material are merged into
## one mesh. Front is -Z; the driver sits around z = 0.3.

## Wheels as [x, z, radius, width]; front ones have a negative z.
var wheels: Array = []
## Where boost flames come out.
var exhausts: Array[Vector3] = []
## Number plates: [position, tilt back from upright in radians, height]. The front one
## faces ahead, the rear one faces the chase camera.
var front_plate := [Vector3(0, 0.55, -1.3), 1.2, 0.36]
var rear_plate := [Vector3(0, 0.72, 1.3), 0.0, 0.4]
## Wheel hub style: "star", "disc", "spoke" or "ring".
var hub := "star"

var paint: Color
var trim: Color
var _p: Material
var _t: Material
var _dark: Material
var _steel: Material
var _livery: Material
var _faces := {}


static func create(racer: Dictionary, paint_c: Color, trim_c: Color, parent: Node3D) -> KartBody:
	var b := KartBody.new()
	b.paint = paint_c
	b.trim = trim_c
	b._p = Retro.mat(paint_c, null, Vector3.ONE, true)
	b._t = Retro.mat(trim_c, null, Vector3.ONE, true)
	b._dark = Retro.mat(Color(0.13, 0.13, 0.16))
	b._steel = Retro.mat(Color(0.68, 0.7, 0.76), null, Vector3.ONE, true)
	var maker := "_" + String(racer.get("name", "")).to_lower()
	if not b.has_method(maker):
		maker = "_dash"
	b.call(maker)
	b._commit(parent)
	return b


# ---------------------------------------------------------------- the karts

## A low speedster: needle nose, tail fins and racing stripes.
func _dash() -> void:
	_livery = _paint("stripes")
	_hull([[-1.95, 0.16, 0.08, 0.2, 0.3], [-1.15, 0.42, 0.28, 0.18, 0.5], [-0.45, 0.6, 0.46, 0.18, 0.7], [0.75, 0.66, 0.5, 0.18, 0.62], [1.3, 0.48, 0.34, 0.26, 0.56]])
	_box(_t, Vector3(1.7, 0.07, 0.34), Vector3(0, 0.2, -1.66))
	for s: float in [-1.0, 1.0]:
		_box(_p, Vector3(0.06, 0.22, 0.4), Vector3(s * 0.85, 0.27, -1.66))
		_hull([[-0.5, 0.17, 0.1, 0.2, 0.46], [0.5, 0.2, 0.14, 0.2, 0.5]], _p, s * 0.72)
		_fin(_t, s * 0.52, 0.75, 1.55, 0.55, 1.12)
		_lamp(Vector3(s * 0.26, 0.42, -1.36), 0.09)
		_pipe(Vector3(s * 0.24, 0.38, 1.36), 0.1)
	_box(_t, Vector3(1.5, 0.07, 0.36), Vector3(0, 1.12, 1.4))
	front_plate = [Vector3(0, 0.585, -0.93), 1.25, 0.34]
	rear_plate = [Vector3(0, 0.76, 1.32), -0.2, 0.36]
	wheels = [[-0.82, -0.98, 0.32, 0.3], [0.82, -0.98, 0.32, 0.3], [-0.88, 0.92, 0.43, 0.42], [0.88, 0.92, 0.43, 0.42]]


## A wind-up toy car: round, big-eyed, with a key turning in its back.
func _pip() -> void:
	_livery = _paint("dots")
	hub = "disc"
	_hull([[-1.45, 0.34, 0.2, 0.26, 0.52], [-1.15, 0.6, 0.42, 0.2, 0.78], [-0.5, 0.72, 0.5, 0.18, 0.86], [0.7, 0.74, 0.54, 0.18, 0.68], [1.2, 0.56, 0.36, 0.26, 0.62]])
	_box(_t, Vector3(1.3, 0.18, 0.2), Vector3(0, 0.3, -1.48))
	for s: float in [-1.0, 1.0]:
		_ball(_t, 0.2, Vector3(s * 0.36, 0.76, -1.2), 7)
		_ball(Retro.glow(Color(1, 0.97, 0.8), 0.8), 0.15, Vector3(s * 0.36, 0.77, -1.3), 7)
		_fender(_p, s * 0.84, -0.9, 0.42, 0.3)
		_fender(_p, s * 0.84, 0.82, 0.42, 0.3)
		_pipe(Vector3(s * 0.3, 0.36, 1.26), 0.08)
	# The key.
	_cyl(_steel, 0.05, 0.05, 0.3, Vector3(0, 0.98, 1.2), Vector3(PI / 2, 0, 0), 6)
	for s: float in [-1.0, 1.0]:
		_cyl(_steel, 0.17, 0.17, 0.07, Vector3(s * 0.17, 0.98, 1.38), Vector3(PI / 2, 0, 0), 8)
	front_plate = [Vector3(0, 0.55, -1.42), 0.55, 0.3]
	rear_plate = [Vector3(0, 0.6, 1.27), 0.15, 0.34]
	wheels = [[-0.84, -0.9, 0.36, 0.3], [0.84, -0.9, 0.36, 0.3], [-0.84, 0.82, 0.36, 0.3], [0.84, 0.82, 0.36, 0.3]]


## A monster truck: bull bar, bed rails, smoke stacks and tyres too big for it.
func _bolt() -> void:
	_livery = _paint("hazard")
	hub = "disc"
	_box(_dark, Vector3(0.9, 0.16, 2.5), Vector3(0, 0.42, -0.1))
	_hull([[-1.5, 0.62, 0.56, 0.42, 0.86], [-0.45, 0.66, 0.6, 0.42, 0.94], [-0.4, 0.66, 0.62, 0.42, 0.78], [1.15, 0.66, 0.62, 0.42, 0.78]])
	_box(_dark, Vector3(1.0, 0.24, 0.06), Vector3(0, 0.62, -1.52))
	for i in 4:
		_box(_steel, Vector3(0.07, 0.24, 0.05), Vector3(-0.33 + i * 0.22, 0.62, -1.56))
	for y: float in [0.42, 0.72]:
		_box(_steel, Vector3(1.5, 0.1, 0.1), Vector3(0, y, -1.76))
	for s: float in [-1.0, 1.0]:
		_box(_steel, Vector3(0.1, 0.5, 0.1), Vector3(s * 0.5, 0.56, -1.74))
		_lamp(Vector3(s * 0.5, 0.94, -1.28), 0.11)
		_box(_p, Vector3(0.1, 0.24, 0.9), Vector3(s * 0.62, 0.88, 0.72))
		_cyl(_steel, 0.08, 0.08, 0.85, Vector3(s * 0.52, 1.1, 1.02), Vector3.ZERO, 6)
		_cyl(_dark, 0.1, 0.1, 0.12, Vector3(s * 0.52, 1.5, 1.02), Vector3.ZERO, 6)
		exhausts.append(Vector3(s * 0.3, 0.5, 1.32))
	_box(_t, Vector3(1.3, 0.16, 0.12), Vector3(0, 0.46, 1.24))
	front_plate = [Vector3(0, 0.9, -1.0), 1.5, 0.4]
	rear_plate = [Vector3(0, 0.72, 1.2), 0.0, 0.42]
	wheels = [[-0.94, -0.95, 0.48, 0.42], [0.94, -0.95, 0.48, 0.42], [-0.96, 0.86, 0.54, 0.48], [0.96, 0.86, 0.54, 0.48]]


## A curvy show-off roadster with long fenders and a heart-red tail.
func _zuzu() -> void:
	_livery = _paint("swoosh")
	_hull([[-1.7, 0.4, 0.22, 0.2, 0.36], [-1.1, 0.56, 0.4, 0.18, 0.56], [-0.4, 0.6, 0.44, 0.18, 0.7], [0.7, 0.64, 0.5, 0.18, 0.66], [1.4, 0.5, 0.3, 0.3, 0.68]])
	for s: float in [-1.0, 1.0]:
		_hull([[-1.7, 0.1, 0.05, 0.24, 0.4], [-0.95, 0.24, 0.16, 0.42, 0.76], [-0.3, 0.16, 0.08, 0.2, 0.42], [0.3, 0.16, 0.08, 0.2, 0.42], [0.85, 0.27, 0.18, 0.46, 0.9], [1.5, 0.12, 0.05, 0.36, 0.66]], _p, s * 0.72)
		_ball(Retro.glow(Color(1, 0.95, 0.75), 1.0), 0.11, Vector3(s * 0.72, 0.52, -1.5), 6)
		_box(Retro.glow(Color(1, 0.2, 0.3), 1.2), Vector3(0.24, 0.1, 0.05), Vector3(s * 0.62, 0.58, 1.47))
		_box(_dark, Vector3(0.06, 0.3, 0.12), Vector3(s * 0.4, 0.82, 1.3))
		_pipe(Vector3(s * 0.2, 0.34, 1.42), 0.08)
	_box(_t, Vector3(1.64, 0.07, 0.3), Vector3(0, 0.99, 1.34))
	front_plate = [Vector3(0, 0.58, -1.06), 1.28, 0.32]
	rear_plate = [Vector3(0, 0.56, 1.46), 0.1, 0.32]
	wheels = [[-0.78, -0.95, 0.34, 0.3], [0.78, -0.95, 0.34, 0.3], [-0.8, 0.85, 0.4, 0.36], [0.8, 0.85, 0.4, 0.36]]


## A 1930s hot rod: long bonnet, chrome engine, tall skinny back wheels.
func _rusty() -> void:
	_livery = _paint("flames")
	hub = "spoke"
	_hull([[-1.5, 0.26, 0.2, 0.3, 0.78], [-0.45, 0.42, 0.34, 0.26, 0.86], [-0.4, 0.5, 0.42, 0.24, 0.72], [0.7, 0.56, 0.46, 0.24, 0.7], [1.2, 0.4, 0.24, 0.34, 0.62]])
	_box(_steel, Vector3(0.46, 0.56, 0.1), Vector3(0, 0.56, -1.55))
	for i in 3:
		_box(_dark, Vector3(0.07, 0.42, 0.04), Vector3(-0.13 + i * 0.13, 0.56, -1.6))
	_box(_dark, Vector3(1.5, 0.08, 0.08), Vector3(0, 0.32, -1.25))
	_box(_steel, Vector3(0.26, 0.2, 0.42), Vector3(0, 0.94, -0.95))
	_cyl(_t, 0.14, 0.18, 0.12, Vector3(0, 1.08, -0.95), Vector3.ZERO, 8)
	for s: float in [-1.0, 1.0]:
		for i in 3:
			_cyl(_steel, 0.05, 0.05, 0.36, Vector3(s * 0.44, 0.7, -1.16 + i * 0.24), Vector3(0, 0, s * 1.0), 5)
		_cyl(_steel, 0.075, 0.075, 1.5, Vector3(s * 0.62, 0.42, 0.0), Vector3(PI / 2, 0, 0), 6)
		_lamp(Vector3(s * 0.42, 0.72, -1.42), 0.13)
		_fender(_dark, s * 0.86, 0.85, 0.58, 0.3)
		exhausts.append(Vector3(s * 0.62, 0.42, 0.95))
	_cyl(_dark, 0.36, 0.36, 0.2, Vector3(0, 0.66, 1.3), Vector3(PI / 2 - 0.15, 0, 0), 10)
	front_plate = [Vector3(0, 0.855, -0.62), 1.5, 0.26]
	rear_plate = [Vector3(0, 0.68, 1.42), 0.15, 0.36]
	wheels = [[-0.78, -1.25, 0.34, 0.18], [0.78, -1.25, 0.34, 0.18], [-0.86, 0.85, 0.52, 0.26], [0.86, 0.85, 0.52, 0.26]]


## A bunny on wheels: ears, cheeks, paws and a cotton tail.
func _mimi() -> void:
	_livery = _paint("hearts")
	hub = "disc"
	var white := Retro.mat(Color(1.0, 0.97, 0.97))
	_hull([[-1.5, 0.3, 0.16, 0.28, 0.56], [-1.15, 0.56, 0.36, 0.2, 0.74], [-0.45, 0.66, 0.46, 0.18, 0.78], [0.7, 0.7, 0.5, 0.18, 0.68], [1.2, 0.5, 0.3, 0.28, 0.62]])
	_ball(_t, 0.1, Vector3(0, 0.56, -1.52), 6)
	for s: float in [-1.0, 1.0]:
		_ball(white, 0.17, Vector3(s * 0.15, 0.44, -1.44), 7)
		_ball(_dark, 0.09, Vector3(s * 0.32, 0.72, -1.2), 6)
		# Ears laid back along the bonnet.
		_box(_p, Vector3(0.2, 0.08, 0.62), Vector3(s * 0.4, 0.88, -0.78), Vector3(-0.35, s * 0.25, 0))
		_box(white, Vector3(0.1, 0.09, 0.46), Vector3(s * 0.4, 0.89, -0.78), Vector3(-0.35, s * 0.25, 0))
		_fender(_p, s * 0.82, -0.9, 0.42, 0.32)
		_fender(_p, s * 0.82, 0.82, 0.44, 0.34)
		_pipe(Vector3(s * 0.36, 0.34, 1.26), 0.08)
	_ball(white, 0.27, Vector3(0, 0.96, 1.2), 7)
	front_plate = [Vector3(0, 0.79, -0.98), 1.4, 0.28]
	rear_plate = [Vector3(0, 0.56, 1.26), 0.1, 0.34]
	wheels = [[-0.82, -0.9, 0.35, 0.3], [0.82, -0.9, 0.35, 0.3], [-0.82, 0.82, 0.37, 0.32], [0.82, 0.82, 0.37, 0.32]]


## A rolling boombox: speaker stacks at the back and an equaliser on the bonnet.
func _tango() -> void:
	_livery = _paint("bars")
	hub = "ring"
	_hull([[-1.75, 0.6, 0.5, 0.18, 0.4], [-1.1, 0.68, 0.58, 0.16, 0.56], [-0.4, 0.68, 0.56, 0.16, 0.7], [0.75, 0.7, 0.6, 0.16, 0.62], [1.25, 0.66, 0.56, 0.2, 0.56]])
	_box(_steel, Vector3(1.4, 0.12, 0.12), Vector3(0, 0.26, -1.78))
	for s: float in [-1.0, 1.0]:
		_box(_dark, Vector3(0.52, 0.72, 0.46), Vector3(s * 0.52, 0.92, 1.06))
		_box(_t, Vector3(0.56, 0.06, 0.5), Vector3(s * 0.52, 1.3, 1.06))
		_cyl(_steel, 0.2, 0.2, 0.05, Vector3(s * 0.52, 0.8, 1.3), Vector3(PI / 2, 0, 0), 10)
		_cyl(_p, 0.13, 0.05, 0.06, Vector3(s * 0.52, 0.8, 1.32), Vector3(PI / 2, 0, 0), 10)
		_cyl(_steel, 0.1, 0.1, 0.05, Vector3(s * 0.52, 1.12, 1.3), Vector3(PI / 2, 0, 0), 8)
		_lamp(Vector3(s * 0.46, 0.38, -1.74), 0.1)
		_pipe(Vector3(s * 0.3, 0.3, 1.3), 0.09)
	front_plate = [Vector3(0, 0.6, -0.95), 1.4, 0.32]
	rear_plate = [Vector3(0, 0.56, 1.3), 0.0, 0.32]
	wheels = [[-0.8, -1.02, 0.34, 0.32], [0.8, -1.02, 0.34, 0.32], [-0.82, 0.8, 0.38, 0.34], [0.82, 0.8, 0.38, 0.34]]


## A flying saucer that had to settle for wheels.
func _nova() -> void:
	_livery = _paint("rings")
	hub = "ring"
	var glow := Retro.glow(trim.lightened(0.25), 1.2)
	_cyl(_p, 0.72, 1.12, 0.26, Vector3(0, 0.56, -0.1), Vector3.ZERO, 12, Vector3(1, 1, 1.25))
	_cyl(_t, 1.14, 0.8, 0.2, Vector3(0, 0.33, -0.1), Vector3.ZERO, 12, Vector3(1, 1, 1.25))
	_hull([[-1.75, 0.18, 0.08, 0.42, 0.52], [-1.0, 0.42, 0.28, 0.4, 0.72], [-0.4, 0.5, 0.36, 0.4, 0.8], [0.7, 0.5, 0.4, 0.4, 0.74], [1.3, 0.3, 0.16, 0.42, 0.7]])
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		_ball(glow, 0.085, Vector3(sin(a) * 1.04, 0.5, -0.1 + cos(a) * 1.3), 5)
	for s: float in [-1.0, 1.0]:
		_fin(_t, s * 0.62, 0.7, 1.5, 0.62, 1.2, s * 0.22)
		_cyl(_steel, 0.13, 0.17, 0.3, Vector3(s * 0.34, 0.5, 1.3), Vector3(PI / 2, 0, 0), 8)
		exhausts.append(Vector3(s * 0.34, 0.5, 1.5))
	front_plate = [Vector3(0, 0.77, -0.8), 1.4, 0.28]
	rear_plate = [Vector3(0, 0.74, 1.34), 0.2, 0.32]
	wheels = [[-0.72, -0.98, 0.29, 0.28], [0.72, -0.98, 0.29, 0.28], [-0.76, 0.84, 0.31, 0.3], [0.76, 0.84, 0.31, 0.3]]


## A royal carriage: throne back, gold trim, far too many exhaust pipes.
func _krank() -> void:
	_livery = _paint("diamonds")
	hub = "spoke"
	_hull([[-1.6, 0.34, 0.26, 0.24, 0.66], [-1.0, 0.58, 0.46, 0.2, 0.74], [-0.4, 0.64, 0.52, 0.2, 0.8], [0.8, 0.68, 0.56, 0.2, 0.72], [1.2, 0.6, 0.5, 0.24, 0.68]])
	_box(_t, Vector3(1.36, 0.1, 0.16), Vector3(0, 0.3, -1.64))
	_box(_p, Vector3(0.94, 0.95, 0.14), Vector3(0, 1.12, 0.92))
	_box(_t, Vector3(1.04, 0.1, 0.18), Vector3(0, 1.62, 0.92))
	for i in 3:
		_cyl(_t, 0.0, 0.11, 0.24, Vector3(-0.38 + i * 0.38, 1.78, 0.92), Vector3.ZERO, 4)
	_cyl(_t, 0.0, 0.12, 0.3, Vector3(0, 0.62, -1.72), Vector3(-PI / 2, 0, 0), 6)
	for s: float in [-1.0, 1.0]:
		_box(_t, Vector3(0.08, 0.95, 0.18), Vector3(s * 0.5, 1.12, 0.92))
		_lamp(Vector3(s * 0.4, 0.66, -1.5), 0.12)
		_fender(_t, s * 0.84, 0.86, 0.52, 0.3)
		for i in 3:
			_cyl(_t, 0.07, 0.07, 0.36, Vector3(s * (0.2 + i * 0.17), 0.36 + i * 0.1, 1.32), Vector3(PI / 2, 0, 0), 6)
		exhausts.append(Vector3(s * 0.38, 0.46, 1.54))
	front_plate = [Vector3(0, 0.78, -0.95), 1.45, 0.32]
	rear_plate = [Vector3(0, 1.12, 1.0), 0.0, 0.42]
	wheels = [[-0.8, -0.98, 0.38, 0.26], [0.8, -0.98, 0.38, 0.26], [-0.84, 0.86, 0.47, 0.3], [0.84, 0.86, 0.47, 0.3]]


## A game console on wheels: stepped blocks, ports for a face, glowing vents.
func _pixel() -> void:
	_livery = _paint("circuit")
	hub = "disc"
	var glow := Retro.glow(trim, 1.1)
	_box(_livery, Vector3(1.36, 0.3, 2.7), Vector3(0, 0.34, -0.12))
	_box(_p, Vector3(1.12, 0.22, 1.0), Vector3(0, 0.58, -0.92))
	_box(_p, Vector3(0.84, 0.14, 0.6), Vector3(0, 0.75, -0.78))
	_box(_p, Vector3(1.2, 0.4, 0.5), Vector3(0, 0.66, 0.94))
	_box(_dark, Vector3(0.9, 0.16, 0.06), Vector3(0, 0.36, -1.48))
	for s: float in [-1.0, 1.0]:
		_box(glow, Vector3(0.18, 0.1, 0.04), Vector3(s * 0.27, 0.36, -1.51))
		_box(glow, Vector3(0.04, 0.06, 1.9), Vector3(s * 0.7, 0.4, -0.1))
		_box(_t, Vector3(0.14, 0.5, 0.3), Vector3(s * 0.62, 1.0, 1.02))
		_box(_dark, Vector3(0.24, 0.2, 0.2), Vector3(s * 0.32, 0.36, 1.26))
		exhausts.append(Vector3(s * 0.32, 0.36, 1.4))
	_box(_t, Vector3(1.6, 0.1, 0.36), Vector3(0, 1.26, 1.04))
	front_plate = [Vector3(0, 0.6, -1.44), 0.0, 0.2]
	rear_plate = [Vector3(0, 0.7, 1.21), 0.0, 0.36]
	wheels = [[-0.82, -0.94, 0.36, 0.32], [0.82, -0.94, 0.36, 0.32], [-0.84, 0.84, 0.4, 0.36], [0.84, 0.84, 0.4, 0.36]]


## A tow truck: patched panels, a crane with a hook and a beacon.
func _gus() -> void:
	_livery = _paint("patches")
	hub = "disc"
	_hull([[-1.55, 0.54, 0.46, 0.26, 0.66], [-1.0, 0.62, 0.52, 0.24, 0.8], [-0.4, 0.64, 0.54, 0.24, 0.82], [-0.35, 0.68, 0.64, 0.24, 0.62], [1.25, 0.68, 0.64, 0.24, 0.62]])
	_box(_steel, Vector3(1.4, 0.16, 0.14), Vector3(0, 0.32, -1.62))
	_box(_dark, Vector3(0.7, 0.2, 0.05), Vector3(0, 0.52, -1.56))
	for s: float in [-1.0, 1.0]:
		_lamp(Vector3(s * 0.46, 0.56, -1.55), 0.11)
		_fender(_p, s * 0.82, -0.95, 0.44, 0.3)
		_box(_t, Vector3(0.1, 0.16, 1.4), Vector3(s * 0.64, 0.7, 0.6))
		_box(_t, Vector3(0.08, 0.95, 0.08), Vector3(s * 0.26, 1.08, 0.94), Vector3(0.35, 0, -s * 0.24))
		_pipe(Vector3(s * 0.44, 0.32, 1.3), 0.09)
	_cyl(_steel, 0.1, 0.1, 0.2, Vector3(0, 1.52, 1.12), Vector3(0, 0, PI / 2), 8)
	_box(_dark, Vector3(0.03, 0.36, 0.03), Vector3(0, 1.28, 1.24))
	_box(_steel, Vector3(0.12, 0.08, 0.06), Vector3(0, 1.08, 1.24))
	_box(Retro.glow(Color(1.0, 0.6, 0.1), 1.4), Vector3(0.18, 0.14, 0.18), Vector3(-0.5, 0.88, 0.86))
	front_plate = [Vector3(0, 0.83, -0.72), 1.5, 0.34]
	rear_plate = [Vector3(0, 0.56, 1.3), 0.0, 0.34]
	wheels = [[-0.84, -0.95, 0.38, 0.32], [0.84, -0.95, 0.38, 0.32], [-0.88, 0.8, 0.45, 0.38], [0.88, 0.8, 0.45, 0.38]]


# ---------------------------------------------------------------- shapes

func _add(m: Material, a: Vector3, b: Vector3, c: Vector3, ref: Vector3, ua := Vector2(0.5, 0.5), ub := Vector2(0.5, 0.5), uc := Vector2(0.5, 0.5)) -> void:
	# Flat-shaded triangle facing away from ref (a point inside the shape).
	var n := (c - a).cross(b - a)
	if n.length_squared() < 1e-10:
		return
	n = n.normalized()
	if n.dot((a + b + c) / 3.0 - ref) < 0.0:
		var t := b
		b = c
		c = t
		var tu := ub
		ub = uc
		uc = tu
		n = -n
	if not _faces.has(m):
		_faces[m] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]
	var f: Array = _faces[m]
	f[0].append_array(PackedVector3Array([a, b, c]))
	f[1].append_array(PackedVector3Array([n, n, n]))
	f[2].append_array(PackedVector2Array([ua, ub, uc]))


func _quad(m: Material, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ref: Vector3, uv: Array = []) -> void:
	if uv.is_empty():
		uv = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	_add(m, a, b, c, ref, uv[0], uv[1], uv[2])
	_add(m, a, c, d, ref, uv[0], uv[2], uv[3])


## Joins cross-sections [z, half width, half width of the top, bottom, top] front to back.
## Without a material it wears the livery: the left half of the texture is the view from
## above, the right half the view from the side.
func _hull(sections: Array, m: Material = null, x := 0.0) -> void:
	var skin := m == null
	if skin:
		m = _livery
	var z0: float = sections[0][0]
	var z1: float = sections[-1][0]
	var wide := 0.0
	for s: Array in sections:
		wide = maxf(wide, s[2])
	var rings: Array = []
	for s: Array in sections:
		var mid: float = lerpf(s[3], s[4], 0.55)
		rings.append([Vector3(x - s[1], s[3], s[0]), Vector3(x - s[1], mid, s[0]), Vector3(x - s[2], s[4], s[0]),
			Vector3(x + s[2], s[4], s[0]), Vector3(x + s[1], mid, s[0]), Vector3(x + s[1], s[3], s[0])])
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var ref := Vector3(x, (a[0].y + a[2].y + b[0].y + b[2].y) * 0.25, (a[0].z + b[0].z) * 0.5)
		var va := clampf((a[0].z - z0) / (z1 - z0), 0.01, 0.99)
		var vb := clampf((b[0].z - z0) / (z1 - z0), 0.01, 0.99)
		for k in 5:
			var uv: Array = []
			if skin:
				if k == 2:
					uv = [Vector2(_top_u(a[2].x - x, wide), va), Vector2(_top_u(a[3].x - x, wide), va), Vector2(_top_u(b[3].x - x, wide), vb), Vector2(_top_u(b[2].x - x, wide), vb)]
				else:
					var lo := 0.52 if k in [0, 4] else 0.74
					var hi := 0.74 if k in [0, 4] else 0.98
					uv = [Vector2(lo, va), Vector2(hi, va), Vector2(hi, vb), Vector2(lo, vb)] if k < 2 else [Vector2(hi, va), Vector2(lo, va), Vector2(lo, vb), Vector2(hi, vb)]
			_quad(m, a[k], a[k + 1], b[k + 1], b[k], ref, uv)
		_quad(m, a[0], a[5], b[5], b[0], ref, _flat_uv() if skin else [])
	# End caps.
	for e: Array in [[rings[0], 0.2], [rings[-1], -0.2]]:
		var r: Array = e[0]
		var ref := Vector3(x, (r[0].y + r[2].y) * 0.5, r[0].z + e[1])
		for k in range(1, 5):
			_add(_p if skin else m, r[0], r[k], r[k + 1], ref)


static func _top_u(x: float, wide: float) -> float:
	return clampf(0.25 + x / wide * 0.24, 0.01, 0.49)


static func _flat_uv() -> Array:
	return [Vector2(0.53, 0.5), Vector2(0.54, 0.5), Vector2(0.54, 0.52), Vector2(0.53, 0.52)]


func _box(m: Material, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var b := Basis.from_euler(rot)
	var h := size * 0.5
	for ax in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = s
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = 1.0
			var v := Vector3.ZERO
			v[(ax + 2) % 3] = 1.0
			_quad(m, pos + b * ((n - u - v) * h), pos + b * ((n + u - v) * h), pos + b * ((n + u + v) * h), pos + b * ((n - u + v) * h), pos)


func _cyl(m: Material, top: float, bottom: float, height: float, pos: Vector3, rot := Vector3.ZERO, seg := 8, stretch := Vector3.ONE) -> void:
	var b := Basis.from_euler(rot) * Basis.from_scale(stretch)
	var up := Vector3.UP * height * 0.5
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(sin(a0), 0, cos(a0))
		var d1 := Vector3(sin(a1), 0, cos(a1))
		_quad(m, pos + b * (d0 * bottom - up), pos + b * (d1 * bottom - up), pos + b * (d1 * top + up), pos + b * (d0 * top + up), pos)
		_add(m, pos + b * up, pos + b * (d0 * top + up), pos + b * (d1 * top + up), pos)
		_add(m, pos - b * up, pos + b * (d0 * bottom - up), pos + b * (d1 * bottom - up), pos)


func _ball(m: Material, r: float, pos: Vector3, seg := 7) -> void:
	var rings := 4
	for j in rings:
		var p0 := PI * j / rings
		var p1 := PI * (j + 1) / rings
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var v := func(p: float, a: float) -> Vector3: return pos + Vector3(sin(p) * sin(a), cos(p), sin(p) * cos(a)) * r
			_quad(m, v.call(p0, a0), v.call(p0, a1), v.call(p1, a1), v.call(p1, a0), pos)


## A mudguard: an arch of flat panels over a wheel.
func _fender(m: Material, x: float, z: float, r: float, w: float) -> void:
	for i in 4:
		var a0 := lerpf(-1.25, 1.25, i / 4.0)
		var a1 := lerpf(-1.25, 1.25, (i + 1) / 4.0)
		var y := r - 0.06
		var o0 := Vector3(0, cos(a0), sin(a0))
		var o1 := Vector3(0, cos(a1), sin(a1))
		var c := Vector3(x, y, z)
		var hw := Vector3(w * 0.55, 0, 0)
		var ref := c + (o0 + o1) * 0.5 * (r + 0.02)
		_quad(m, c + o0 * (r + 0.05) - hw, c + o0 * (r + 0.05) + hw, c + o1 * (r + 0.05) + hw, c + o1 * (r + 0.05) - hw, ref)
		_quad(m, c + o0 * r - hw, c + o0 * r + hw, c + o1 * r + hw, c + o1 * r - hw, ref)
		for s: float in [-1.0, 1.0]:
			_quad(m, c + o0 * r + hw * s, c + o0 * (r + 0.05) + hw * s, c + o1 * (r + 0.05) + hw * s, c + o1 * r + hw * s, ref)


## A swept tail fin from (z0, y0) up to (z1, y1).
func _fin(m: Material, x: float, z0: float, z1: float, y0: float, y1: float, lean := 0.0) -> void:
	var t := 0.05
	var a := Vector3(x, y0, z0)
	var b := Vector3(x + lean, y1, z1)
	var c := Vector3(x + lean * 0.9, y1 - 0.04, z1 + 0.14)
	var d := Vector3(x, y0 - 0.1, z1)
	var ref := (a + b + c + d) * 0.25
	var o := Vector3(t, 0, 0)
	_quad(m, a - o, b - o, c - o, d - o, ref)
	_quad(m, a + o, b + o, c + o, d + o, ref)
	for e: Array in [[a, b], [b, c], [c, d]]:
		_quad(m, e[0] - o, e[0] + o, e[1] + o, e[1] - o, ref)


func _lamp(pos: Vector3, r: float) -> void:
	_cyl(_steel, r * 1.2, r * 1.2, 0.12, pos, Vector3(PI / 2, 0, 0), 8)
	_cyl(Retro.glow(Color(1, 0.95, 0.72), 1.0), r, r, 0.05, pos + Vector3(0, 0, -0.07), Vector3(PI / 2, 0, 0), 8)


func _pipe(pos: Vector3, r: float) -> void:
	_cyl(_steel, r, r * 0.8, 0.3, pos, Vector3(PI / 2, 0, 0), 7)
	_cyl(_dark, r * 0.7, r * 0.7, 0.02, pos + Vector3(0, 0, 0.15), Vector3(PI / 2, 0, 0), 7)
	exhausts.append(pos + Vector3(0, 0, 0.18))


func _commit(parent: Node3D) -> void:
	var mesh := ArrayMesh.new()
	for m: Material in _faces:
		var f: Array = _faces[m]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = f[0]
		arr[Mesh.ARRAY_NORMAL] = f[1]
		arr[Mesh.ARRAY_TEX_UV] = f[2]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	_faces.clear()
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	parent.add_child(mi)


# ---------------------------------------------------------------- wheels

## One wheel, axle along X: a grooved tyre and a painted hub on both sides.
func wheel_mesh(r: float, w: float) -> ArrayMesh:
	_faces.clear()
	var tread := Retro.mat(Color.WHITE, _tread_tex(), Vector3(1, 1, 1))
	var side := Retro.mat(Color.WHITE, _hub_tex())
	var seg := 10
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(0, cos(a0), sin(a0))
		var d1 := Vector3(0, cos(a1), sin(a1))
		var h := Vector3(w * 0.5, 0, 0)
		_quad(tread, d0 * r - h, d0 * r + h, d1 * r + h, d1 * r - h, Vector3.ZERO, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		for s: float in [-1.0, 1.0]:
			_add(side, h * s, d0 * r + h * s, d1 * r + h * s, Vector3.ZERO, Vector2(0.5, 0.5), Vector2(0.5 + d0.z * 0.49, 0.5 - d0.y * 0.49), Vector2(0.5 + d1.z * 0.49, 0.5 - d1.y * 0.49))
	var holder := Node3D.new()
	_commit(holder)
	var mesh: ArrayMesh = (holder.get_child(0) as MeshInstance3D).mesh
	holder.free()
	return mesh


static var _tex_cache := {}


static func _tread_tex() -> Texture2D:
	if not _tex_cache.has("tread"):
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 16:
				var groove := (y + (x if x < 8 else 15 - x)) % 8 < 2 or x == 7 or x == 8
				img.set_pixel(x, y, Color(0.09, 0.09, 0.11) if groove else Color(0.2, 0.2, 0.23))
		_tex_cache["tread"] = Retro._tex(img)
	return _tex_cache["tread"]


func _hub_tex() -> Texture2D:
	var key := "%s_%s" % [hub, trim.to_html()]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var metal := Color(0.82, 0.84, 0.9)
	for y in 32:
		for x in 32:
			var v := Vector2(x - 15.5, y - 15.5)
			var d := v.length()
			var a := fposmod(v.angle(), TAU)
			var c := Color(0.12, 0.12, 0.14)
			if d > 13.5:
				c = Color(0.2, 0.2, 0.23)
			elif d < 9.8:
				match hub:
					"star":
						c = metal if fposmod(a * 5.0 / TAU, 1.0) < 0.5 else Color(0.22, 0.22, 0.26)
					"disc":
						c = trim if d > 4.5 else metal
					"spoke":
						c = metal if fposmod(a * 8.0 / TAU, 1.0) < 0.3 else Color(0.1, 0.1, 0.12)
					"ring":
						c = trim.lightened(0.2) if d > 7.0 else (Color(0.16, 0.16, 0.2) if d > 4.5 else metal)
				if d > 8.6:
					c = metal
				elif d < 2.6:
					c = trim
				# Lit from above, painted in.
				c = c.lightened(0.12) if v.y < -3.0 else (c.darkened(0.14) if v.y > 4.0 else c)
			img.set_pixel(x, y, c)
	_tex_cache[key] = Retro._tex(img)
	return _tex_cache[key]


# ---------------------------------------------------------------- liveries

## Paints a 64x64 texture: view from above on the left (nose at the top), side view on the
## right (floor on its left edge). Shading is painted in, as it was on real hardware.
func _paint(style: String) -> Material:
	var key := "%s_%s_%s" % [style, paint.to_html(), trim.to_html()]
	if not _tex_cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(style)
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var top := x < 32
				# How far from the centre line (top) or up the side, both 0 to 1.
				var u := absf(x - 15.5) / 15.5 if top else (x - 32) / 31.0
				var c := _livery_pixel(style, top, u, x if top else x - 32, y)
				if top:
					c = c.lightened(0.1) if u < 0.12 else c.darkened(0.12 * u)
				else:
					c = c.darkened(0.32 * (1.0 - u)) if u < 0.8 else c.lightened(0.16)
				# Panel seams.
				if y in [21, 44] or (not top and x == 45):
					c = c.darkened(0.22)
				img.set_pixel(x, y, Retro._vary(c, rng, 0.018))
		_tex_cache[key] = Retro._tex(img)
	return Retro.mat(Color.WHITE, _tex_cache[key], Vector3.ONE, true)


func _livery_pixel(style: String, top: bool, u: float, x: int, y: int) -> Color:
	var on := false
	match style:
		"stripes":
			on = (u > 0.14 and u < 0.42) if top else (u > 0.34 and u < 0.52)
		"dots":
			var p := Vector2(posmod(x + (5 if (y / 10) % 2 else 0), 10) - 4.5, y % 10 - 4.5)
			on = p.length() < 2.9
		"hazard":
			on = (y > 50 or y < 9) and (x + y) % 10 < 5 if top else u < 0.42 and (x * 2 + y) % 12 < 6
		"swoosh":
			var w := 0.5 + 0.35 * sin(y * 0.11 - 0.6)
			on = absf(u - w) < 0.13
		"flames":
			var lick := 0.5 + 0.5 * sin(x * (0.8 if top else 1.1))
			var reach := 14.0 + 20.0 * lick
			if y < reach:
				return Color(1.0, 0.86, 0.2) if y < reach - 9.0 else Color(1.0, 0.5, 0.1)
		"hearts":
			var q := Vector2(x % 16 - 7.5, y % 16 - 7.0) / 5.0
			q.y = -q.y
			var k := q.x * q.x + q.y * q.y - 1.0
			on = k * k * k - q.x * q.x * q.y * q.y * q.y < 0.0
		"bars":
			var bar := x / 4
			var level: int = [10, 22, 15, 30, 26, 12, 24, 17][bar % 8]
			if x % 4 != 3 and y % 3 != 2:
				on = (y < level) if top else (y > 64 - level and u < 0.75)
		"rings":
			on = int(Vector2(x - 15.5, (y - 34) * 0.7).length()) % 9 < 3 if top else u > 0.36 and u < 0.5
		"diamonds":
			on = (absi(x % 16 - 8) + absi(y % 16 - 8)) < 6
		"circuit":
			on = (x in [5, 26] and y > 6) or (y % 16 == 9 and x > 5 and x < 26) or (x == 15 and y % 16 > 9)
		"patches":
			var cell := (x / 11) * 7 + (y / 13) * 3
			if cell % 5 == 1:
				return paint.lightened(0.22)
			if cell % 5 == 3:
				return paint.lerp(Color(0.5, 0.28, 0.14), 0.55)
			on = u > 0.86 and top
	return trim if on else paint

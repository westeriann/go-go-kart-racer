class_name Trap
extends Node3D
## Gumball Trap: a giant sticky gumball left on the road.

var owner_kart: Kart
var offset := 0.0
var lateral := 0.0
var radius := 1.6
var age := 0.0
var life := 30.0
var _ball: MeshInstance3D


func drop(r: Race, k: Kart) -> void:
	owner_kart = k
	var p := k.global_position - k.forward() * 2.8
	offset = r.track.offset_of(p)
	lateral = r.track.lateral_of(p, offset)
	p.y = r.track.point_at(offset).y
	position = p
	_ball = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.7
	s.height = 1.4
	s.radial_segments = 10
	s.rings = 5
	_ball.mesh = s
	_ball.material_override = Retro.mat(Color(1.0, 0.35, 0.8), null, Vector3.ONE, true)
	_ball.position = Vector3(0, 0.7, 0)
	add_child(_ball)
	var dot := MeshInstance3D.new()
	var d := SphereMesh.new()
	d.radius = 0.18
	d.height = 0.36
	d.radial_segments = 6
	d.rings = 3
	dot.mesh = d
	dot.material_override = Retro.glow(Color(1, 1, 1), 1.5)
	dot.position = Vector3(0.3, 1.15, -0.3)
	add_child(dot)
	scale = Vector3.ONE * 0.2
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func update(delta: float) -> bool:
	age += delta
	life -= delta
	if _ball:
		_ball.rotation.y += delta * 0.8
	return life > 0.0


func can_hit(k: Kart) -> bool:
	return k != owner_kart or age > 0.8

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


## Decoy Box: looks like an item box from a distance, but the "?" is upside down.
var decoy := false


func drop(r: Race, k: Kart, is_decoy := false) -> void:
	owner_kart = k
	decoy = is_decoy
	var p := k.global_position - k.forward() * 2.8
	offset = r.track.offset_of(p)
	lateral = r.track.lateral_of(p, offset)
	p.y = r.track.point_at(offset).y
	position = p
	if decoy:
		_build_decoy()
		return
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


func _build_decoy() -> void:
	_ball = MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(1.3, 1.3, 1.3)
	_ball.mesh = b
	_ball.material_override = Retro.glow(Color(1.0, 0.7, 0.25), 0.9)
	_ball.position = Vector3(0, 1.1, 0)
	_ball.rotation = Vector3(0.4, 0, 0.4)
	add_child(_ball)
	var mark := Label3D.new()
	mark.text = "¿"
	mark.font_size = 96
	mark.pixel_size = 0.01
	mark.outline_size = 16
	mark.modulate = Color(1, 1, 1)
	mark.outline_modulate = Color(0.3, 0.1, 0.0)
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = false
	mark.position = Vector3(0, 1.1, 0)
	mark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	add_child(mark)
	scale = Vector3.ONE * 0.2
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
class_name ItemBox
extends Node3D
## Spinning "?" box. Hidden for a few seconds after pickup.

var active := true
var _respawn := 0.0
var _t := 0.0
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_t = randf() * 10.0
	_mesh = MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(1.3, 1.3, 1.3)
	_mesh.mesh = b
	_mat = Retro.transparent(Retro.glow(Color(1, 1, 1, 0.65), 1.0))
	_mesh.material_override = _mat
	add_child(_mesh)
	var l := Label3D.new()
	l.text = "?"
	l.font = Retro.font()
	l.font_size = 96
	l.pixel_size = 0.012
	l.outline_size = 18
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	l.outline_modulate = Color(0.1, 0.05, 0.3)
	add_child(l)


func _process(delta: float) -> void:
	_t += delta
	_mesh.rotation = Vector3(_t * 0.7, _t * 1.3, 0)
	_mesh.position.y = sin(_t * 2.5) * 0.15
	_mat.albedo_color = Color.from_hsv(fmod(_t * 0.25, 1.0), 0.6, 1.0, 0.6)
	_mat.emission = _mat.albedo_color
	if not active:
		_respawn -= delta
		if _respawn <= 0.0:
			active = true
			visible = true
			scale = Vector3.ONE * 0.1
			create_tween().tween_property(self, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func take() -> void:
	active = false
	visible = false
	_respawn = 2.5

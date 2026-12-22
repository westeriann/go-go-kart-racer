class_name SkidMarks
extends MultiMeshInstance3D
## Rubber left on the road by sliding tyres: a ring buffer of flat quads, oldest reused first.

const MAX := 700
const WIDTH := 0.3

var _next := 0
var _last := {}


func _init() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	multimesh = mm
	var m := Retro.transparent(Retro.unshaded(Color(0.04, 0.04, 0.05, 0.42)))
	m.render_priority = -2
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Lay a strip from this wheel's last contact point to `at`. `on` false lifts the wheel.
func track(wheel: Object, on: bool, at: Vector3, normal: Vector3) -> void:
	if not on:
		_last.erase(wheel)
		return
	at += normal * 0.045
	if not _last.has(wheel):
		_last[wheel] = at
		return
	var from: Vector3 = _last[wheel]
	var d := at - from
	var l := d.length()
	if l < 0.6:
		return
	_last[wheel] = at
	if l > 5.0:
		return
	var z := d / l
	var x := normal.cross(z).normalized()
	multimesh.set_instance_transform(_next, Transform3D(Basis(x * WIDTH, z.cross(x), z * (l + 0.06)), (at + from) * 0.5))
	_next = (_next + 1) % MAX
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, _next)
	if _next == 0:
		multimesh.visible_instance_count = MAX

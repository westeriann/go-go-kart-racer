class_name Rocket
extends Node3D
## Bottle Rocket: flies along the track toward the racer ahead, then homes in.

var race: Race
var owner_kart: Kart
var target: Kart
var offset := 0.0
var lateral := 0.0
var speed := 58.0
var radius := 1.9
var age := 0.0
var life := 6.0


func launch(r: Race, k: Kart, t: Kart) -> void:
	race = r
	owner_kart = k
	target = t
	offset = k.track_offset + 3.0
	lateral = k.lateral
	var body := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.22
	c.bottom_radius = 0.28
	c.height = 1.2
	c.radial_segments = 6
	c.rings = 1
	body.mesh = c
	body.material_override = Retro.mat(Color(0.2, 0.75, 0.3), null, Vector3.ONE, true)
	body.rotation = Vector3(-PI / 2, 0, 0)
	add_child(body)
	var nose := MeshInstance3D.new()
	var n := CylinderMesh.new()
	n.top_radius = 0.0
	n.bottom_radius = 0.22
	n.height = 0.45
	n.radial_segments = 6
	nose.mesh = n
	nose.material_override = Retro.mat(Color(1, 0.2, 0.2))
	nose.rotation = Vector3(-PI / 2, 0, 0)
	nose.position = Vector3(0, 0, -0.8)
	add_child(nose)
	var trail := CPUParticles3D.new()
	trail.amount = 24
	trail.lifetime = 0.35
	trail.local_coords = false
	trail.direction = Vector3(0, 0, 1)
	trail.spread = 15
	trail.initial_velocity_min = 2.0
	trail.initial_velocity_max = 4.0
	trail.gravity = Vector3.ZERO
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35)
	var m := Retro.glow(Color(1, 0.7, 0.2), 3.0)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	trail.mesh = q
	trail.position = Vector3(0, 0, 0.7)
	add_child(trail)
	var p := _track_pos()
	position = p
	look_at_from_position(p, p + race.track.tangent_at(offset), Vector3.UP)


func _track_pos() -> Vector3:
	var tr := race.track
	return tr.point_at(offset) + tr.right_at(offset) * lateral + Vector3.UP * 0.8


func update(delta: float) -> bool:
	age += delta
	life -= delta
	if life <= 0.0:
		return false
	var tr := race.track
	if target != null and not target.finished:
		var gap := tr.wrap_delta(target.track_offset - offset)
		if gap < 16.0 and gap > -4.0:
			var aim := target.global_position + Vector3.UP * 0.6
			var to := aim - global_position
			if to.length() > 0.1:
				var step := to.normalized() * speed * delta
				var np := global_position + step
				look_at_from_position(global_position, np, Vector3.UP)
				global_position = np
			offset = tr.offset_of(global_position)
			return true
		lateral = move_toward(lateral, target.lateral, 8.0 * delta)
	offset += speed * delta
	var p := _track_pos()
	if p.distance_to(global_position) > 0.05:
		look_at_from_position(global_position, p, Vector3.UP)
	global_position = p
	return true


func can_hit(k: Kart) -> bool:
	return k != owner_kart or age > 1.2

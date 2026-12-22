class_name ChaseCamera
extends Camera3D
## Lagging chase cam: swings out in drifts, widens FOV with speed, shakes on hits.

var target: Kart
var trauma := 0.0
## Resting field of view; split-screen views use a narrower one.
var fov_base := 70.0
var _yaw := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	fov = 72.0
	# A near plane this far out keeps depth precise across the whole track, so road markings
	# and edges a few centimetres above the road don't flicker into it in the distance.
	near = 0.35
	far = 900.0


func snap_to_target() -> void:
	if target == null:
		return
	_yaw = target.yaw
	var back := Vector3(sin(_yaw), 0, cos(_yaw))
	position = target.position + back * 6.9 + Vector3.UP * 2.9
	look_at_from_position(position, target.position + Vector3.UP - back * 6.0, Vector3.UP)
	reset_physics_interpolation()


func add_trauma(v: float) -> void:
	trauma = clampf(trauma + v, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if target == null:
		return
	var desired_yaw := target.yaw + (target.drift_dir * -0.22 if target.drifting else 0.0)
	_yaw = lerp_angle(_yaw, desired_yaw, 1.0 - exp(-5.5 * delta))
	var sf := clampf(absf(target.speed) / target.max_speed, 0.0, 1.4)
	var back := Vector3(sin(_yaw), 0, cos(_yaw))
	var tp := target.global_position
	# High and back enough that the driver (and Tango's afro) never hides the road ahead.
	# Lead the lag, or the kart shrinks into the distance in the fast classes.
	var lead := Vector3(target.velocity.x, 0, target.velocity.z) * 0.05
	var desired := tp + lead + back * (6.7 + sf * 1.0) + Vector3.UP * (2.85 + sf * 0.2)
	var p := global_position
	p.x = lerpf(p.x, desired.x, 1.0 - exp(-12.0 * delta))
	p.z = lerpf(p.z, desired.z, 1.0 - exp(-12.0 * delta))
	p.y = lerpf(p.y, desired.y, 1.0 - exp(-6.0 * delta))
	global_position = p
	var look := tp + Vector3.UP * 1.0 - back * 6.0
	if look.distance_to(p) > 0.1:
		look_at(look, Vector3.UP)
	var boosting := 1.0 if target.boost_time > 0.0 else 0.0
	fov = lerpf(fov, fov_base + sf * 8.0 + boosting * 10.0, 1.0 - exp(-4.0 * delta))
	if target.wall_hit > 0.6:
		add_trauma(0.08)
	trauma = maxf(0.0, trauma - delta * 1.5)
	var s := trauma * trauma if Settings.shake else 0.0
	h_offset = _rng.randf_range(-1, 1) * s * 0.35
	v_offset = _rng.randf_range(-1, 1) * s * 0.35

class_name Weather
extends Node3D
## Weather and time of day. `adjust()` rewrites a track's colours before the world is
## built; the node itself follows a camera and drops rain or snow around it, and can
## roll fog in partway through a race.

const WEATHERS := ["Track default", "Clear", "Rain", "Fog", "Snow"]
const WEATHER_KEYS := ["default", "clear", "rain", "fog", "snow"]
const TIMES := ["Track default", "Day", "Dusk", "Night"]
const TIME_KEYS := ["default", "day", "dusk", "night"]

var kind := "clear"
var env: Environment
var follow: Array[Node3D] = []
var base_fog := 0.0042
var fog_target := 0.0042
var _emitters: Array[CPUParticles3D] = []
var _t := 0.0


## A copy of `td` with the chosen weather and time applied.
static func adjust(td: Dictionary, weather: String, time: String) -> Dictionary:
	var d := td.duplicate()
	if weather == "default" or weather == "":
		weather = String(td.get("weather", "clear"))
	d["weather"] = weather
	match time:
		"day":
			d["sky_top"] = Color(0.24, 0.5, 0.95)
			d["sky_horizon"] = Color(0.75, 0.88, 1.0)
			d["fog"] = Color(0.78, 0.86, 1.0)
			d["sun_color"] = Color(1.0, 0.96, 0.88)
			d["sun_energy"] = 1.15
			d["sun_rot"] = Vector3(-55, 140, 0)
			d["ambient"] = Color(0.72, 0.74, 0.82)
			d["ambient_energy"] = 0.85
			d["night"] = false
		"dusk":
			d["sky_top"] = Color(0.2, 0.12, 0.4)
			d["sky_horizon"] = Color(1.0, 0.5, 0.25)
			d["fog"] = Color(0.85, 0.48, 0.4)
			d["sun_color"] = Color(1.0, 0.62, 0.4)
			d["sun_energy"] = 0.9
			d["sun_rot"] = Vector3(-12, 230, 0)
			d["ambient"] = Color(0.62, 0.48, 0.6)
			d["ambient_energy"] = 0.8
			d["night"] = true
		"night":
			d["sky_top"] = Color(0.02, 0.03, 0.1)
			d["sky_horizon"] = Color(0.12, 0.14, 0.3)
			d["ground_bottom"] = Color(0.02, 0.02, 0.05)
			d["fog"] = Color(0.1, 0.12, 0.25)
			d["sun_color"] = Color(0.6, 0.7, 1.0)
			d["sun_energy"] = 0.45
			d["sun_rot"] = Vector3(-50, 30, 0)
			d["ambient"] = Color(0.38, 0.42, 0.68)
			d["ambient_energy"] = 0.8
			d["night"] = true
	match weather:
		"rain":
			d["sky_top"] = (d["sky_top"] as Color).lerp(Color(0.3, 0.33, 0.4), 0.6)
			d["sky_horizon"] = (d["sky_horizon"] as Color).lerp(Color(0.5, 0.53, 0.6), 0.6)
			d["fog"] = (d["fog"] as Color).lerp(Color(0.45, 0.48, 0.55), 0.6)
			d["sun_energy"] = float(d["sun_energy"]) * 0.6
		"fog":
			d["fog"] = (d["fog"] as Color).lerp(Color(0.75, 0.76, 0.8), 0.5)
		"snow":
			d["sky_horizon"] = (d["sky_horizon"] as Color).lerp(Color(0.78, 0.85, 0.96), 0.35)
			d["fog"] = (d["fog"] as Color).lerp(Color(0.72, 0.8, 0.94), 0.4)
	return d


func setup(w: String, environment: Environment) -> void:
	kind = w
	env = environment
	base_fog = env.fog_density
	fog_target = base_fog
	match kind:
		"rain":
			env.fog_density = base_fog * 1.5
			fog_target = env.fog_density
		"fog":
			# Starts light and rolls in heavy partway through the race.
			fog_target = base_fog * 1.2
			env.fog_density = fog_target
		"snow":
			env.fog_density = base_fog * 1.3
			fog_target = env.fog_density


## Adds a rain or snow emitter that rides along with `target` (a camera).
func attach(target: Node3D) -> void:
	follow.append(target)
	if kind != "rain" and kind != "snow":
		return
	var p := CPUParticles3D.new()
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(22, 1, 22)
	var q := QuadMesh.new()
	if kind == "rain":
		p.amount = 500
		p.lifetime = 0.7
		p.direction = Vector3(0.1, -1, 0)
		p.spread = 2.0
		p.initial_velocity_min = 38.0
		p.initial_velocity_max = 44.0
		p.gravity = Vector3.ZERO
		q.size = Vector2(0.05, 0.9)
		var m := Retro.particle(Color(0.75, 0.82, 1.0, 0.55), 1.0, false)
		m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		q.material = m
	else:
		p.amount = 400
		p.lifetime = 3.5
		p.direction = Vector3(0.2, -1, 0.1)
		p.spread = 25.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 5.0
		p.gravity = Vector3(0, -1.0, 0)
		q.size = Vector2(0.18, 0.18)
		q.material = Retro.particle(Color(1, 1, 1, 0.9), 1.0, false)
	p.mesh = q
	add_child(p)
	_emitters.append(p)


## Called once the race has started; fog weather thickens over the first minute.
func race_progress(frac: float) -> void:
	if kind == "fog":
		fog_target = base_fog * lerpf(1.2, 4.5, clampf((frac - 0.15) * 1.6, 0.0, 1.0))


func _process(delta: float) -> void:
	_t += delta
	for i in _emitters.size():
		if i < follow.size() and is_instance_valid(follow[i]):
			var f := follow[i]
			var ahead := -f.global_transform.basis.z * 10.0
			_emitters[i].global_position = f.global_position + ahead + Vector3.UP * (14.0 if kind == "rain" else 10.0)
	if env:
		env.fog_density = lerpf(env.fog_density, fog_target, 1.0 - exp(-0.6 * delta))

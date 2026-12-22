class_name PaintedSky
extends RefCounted
## Skies in the style of a 2001-2004 skybox painting: a gradient, chunky lit clouds, a
## sun with a halo, stars and two layers of far-off ridges fading into the haze.
## The same colours feed the shiny-paint reflections and the sky/ground light tint.

## Per theme: [cloud cover, cloud size, stars, ridge height, cloud tint towards white].
const LOOKS := {
	"beach": [0.5, 1.5, 0.0, 0.0, 0.55],
	"night": [0.34, 1.1, 1.0, 0.16, 0.12],
	"snow": [0.4, 1.2, 0.0, 0.2, 0.9],
	"candy": [0.56, 1.9, 0.0, 0.1, 0.75],
	"neon": [0.3, 0.9, 0.6, 0.0, 0.1],
	"haunted": [0.46, 0.8, 0.5, 0.13, 0.1],
	"arena": [0.48, 1.6, 0.0, 0.0, 0.85],
	"garage": [0.4, 1.2, 0.5, 0.1, 0.3],
}

static var _shader: Shader


static func make(d: Dictionary) -> Sky:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var look: Array = LOOKS.get(String(d.get("theme", "arena")), LOOKS["arena"])
	var night: bool = d.get("night", false)
	var wet: bool = String(d.get("weather", "")) in ["rain", "fog"]
	var top: Color = d["sky_top"]
	var hor: Color = d["sky_horizon"]
	var sun_c: Color = d["sun_color"]
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("top", top)
	m.set_shader_parameter("horizon", hor)
	m.set_shader_parameter("ground", d["ground_bottom"])
	m.set_shader_parameter("sun_color", sun_c)
	m.set_shader_parameter("sun_dir", Basis.from_euler(Vector3(d["sun_rot"]) * (PI / 180.0)).z)
	m.set_shader_parameter("sun_size", 0.0 if night or wet else 1.0)
	m.set_shader_parameter("cover", 0.8 if wet else float(look[0]))
	m.set_shader_parameter("cloud_size", look[1])
	m.set_shader_parameter("stars", 0.0 if wet else (maxf(0.7, float(look[2])) if night else 0.0))
	m.set_shader_parameter("ridge", look[3])
	m.set_shader_parameter("cloud_lit", hor.lerp(Color(0.94, 0.95, 0.98), float(look[4])) if not night else hor.lightened(0.12))
	m.set_shader_parameter("cloud_dark", top.lerp(hor, 0.42).darkened(0.1))
	var sky := Sky.new()
	sky.sky_material = m
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	# Light tints: tops of things catch the sky, undersides the ground.
	var up := Color.WHITE.lerp(hor.lerp(top, 0.4), 0.25) * 1.0
	var down := Color.WHITE.lerp(Color(d["ground_bottom"]).lerp(d["fog"], 0.4), 0.45) * 0.74
	RenderingServer.global_shader_parameter_set("sky_up", Color(up, 1.0))
	RenderingServer.global_shader_parameter_set("sky_down", Color(down, 1.0))
	RenderingServer.global_shader_parameter_set("refl_top", top.lightened(0.1))
	RenderingServer.global_shader_parameter_set("refl_horizon", hor.lerp(Color.WHITE, 0.35))
	RenderingServer.global_shader_parameter_set("refl_ground", Color(d["ground_bottom"]).darkened(0.35))
	return sky


const CODE := """shader_type sky;


uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 ground : source_color;
uniform vec3 sun_color : source_color;
uniform vec3 cloud_lit : source_color;
uniform vec3 cloud_dark : source_color;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float sun_size = 1.0;
uniform float cover = 0.5;
uniform float cloud_size = 1.0;
uniform float stars = 0.0;
uniform float ridge = 0.1;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return vn(p) * 0.52 + vn(p * 2.1 + 7.3) * 0.27 + vn(p * 4.3 + 3.1) * 0.14 + vn(p * 8.9) * 0.07;
}

// Ridge lines repeat around the circle, so there is no seam behind you.
float ridge_line(float a, float seed) {
	vec2 c = vec2(cos(a), sin(a));
	return vn(c * 3.0 + seed) * 0.6 + vn(c * 8.0 + seed * 2.0) * 0.28 + abs(vn(c * 19.0 + seed) - 0.5) * 0.24;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float y = d.y;
	vec3 c = mix(horizon, top, pow(clamp(y, 0.0, 1.0), 0.55));
	// Stars: one per cell, some bright.
	if (stars > 0.0 && y > 0.02) {
		vec2 sp = d.xz / (y + 0.55) * 46.0;
		float h = hash(floor(sp));
		float r = length(fract(sp) - 0.5 - (vec2(hash(floor(sp) + 3.0), hash(floor(sp) + 9.0)) - 0.5) * 0.6);
		c += step(0.9, h) * smoothstep(0.16, 0.05, r) * (h - 0.86) * 8.0 * stars * smoothstep(0.02, 0.3, y);
	}
	// Sun and halo.
	float s = max(dot(d, sun_dir), 0.0);
	c += sun_color * (pow(s, 6.0) * 0.14 + pow(s, 40.0) * 0.3) * sun_size;
	c = mix(c, vec3(1.0, 0.98, 0.9), smoothstep(0.9965, 0.9975, s) * sun_size);
	// Clouds on a flat ceiling, lit from the sun's side.
	if (y > 0.015) {
		vec2 p = d.xz / (y + 0.16) * 1.5 / cloud_size;
		float n = fbm(p + 11.0);
		float edge = 1.0 - cover;
		float a = smoothstep(edge, edge + 0.1, n);
		float lit = clamp(0.55 + (n - fbm(p + 11.0 + normalize(sun_dir.xz + 0.001) * 0.22)) * 4.2, 0.0, 1.0);
		vec3 cc = mix(cloud_dark, cloud_lit, lit);
		c = mix(c, mix(horizon, cc, smoothstep(0.015, 0.2, y)), a * smoothstep(0.015, 0.12, y) * 0.92);
	}
	// Far ridges in two flat layers.
	if (ridge > 0.0) {
		float az = atan(d.x, d.z);
		vec3 haze = mix(horizon, top, 0.3);
		if (y < ridge_line(az, 4.0) * ridge) { c = mix(horizon, haze * 0.86, 0.6); }
		if (y < ridge_line(az + 1.3, 9.0) * ridge * 0.62) { c = mix(horizon, haze * 0.7, 0.75); }
	}
	c = mix(c, mix(horizon, ground, 0.35), smoothstep(0.0, -0.03, y));
	COLOR = c;
}
"""

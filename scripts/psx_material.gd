class_name PsxMat
extends ShaderMaterial
## The PS1/PS2-era surface every model in the game uses:
## - per-vertex (Gouraud) light, so faces shade in big flat-ish gradients
## - nearest-filtered textures, so texels show as crisp squares up close; further away,
##   where a texel is smaller than a pixel, they fade to a smooth anisotropic sample, the
##   way PS2 games filtered distant ground (pure nearest there turns into big crawling
##   blocks at the low angles of a racing camera)
## - vertices snapped to a coarse screen grid: the famous PS1 wobble
## - partly affine texture mapping: textures swim a little on big polygons
## - tops of things are tinted by the sky and undersides by the ground (painted light)
## - shiny paint reflects a fake sky, the sphere-map trick of every 2001-2004 car model
## - cut-out textures for leaves and grass
## - untextured surfaces still get a faint speckle so nothing looks like clean plastic
## Strength is set globally through the psx_snap and psx_affine shader globals. Both are 0 in
## every preset: the wobble and swim made textures crawl while driving (see Settings).
## The properties mirror StandardMaterial3D's names so call sites read the same.

static var _shaders := {}
static var _grain: Texture2D

var albedo_color := Color.WHITE:
	set(v):
		albedo_color = v
		set_shader_parameter("albedo", v)
var albedo_texture: Texture2D:
	set(v):
		albedo_texture = v
		set_shader_parameter("tex", v if v else grain_texture())
		set_shader_parameter("grain", 0.0 if v else 1.0)
var uv1_scale := Vector3.ONE:
	set(v):
		uv1_scale = v
		set_shader_parameter("uv_scale", v)
var uv1_offset := Vector3.ZERO:
	set(v):
		uv1_offset = v
		set_shader_parameter("uv_offset", v)
var emission_enabled := false:
	set(v):
		emission_enabled = v
		_push_emission()
var emission := Color.BLACK:
	set(v):
		emission = v
		_push_emission()
var emission_energy_multiplier := 1.0:
	set(v):
		emission_energy_multiplier = v
		_push_emission()
var vertex_color_use_as_albedo := false:
	set(v):
		vertex_color_use_as_albedo = v
		set_shader_parameter("use_vcol", 1.0 if v else 0.0)
var shiny := false:
	set(v):
		shiny = v
		set_shader_parameter("shine", 1.0 if v else 0.0)
var lit := true:
	set(v):
		lit = v
		_rebuild()
var cull_mode := BaseMaterial3D.CULL_BACK:
	set(v):
		cull_mode = v
		_rebuild()
## Leaves and grass: texels are fully there or fully gone.
var cutout := false:
	set(v):
		cutout = v
		_rebuild()
var transparency := BaseMaterial3D.TRANSPARENCY_DISABLED:
	set(v):
		transparency = v
		_rebuild()


func _init(color := Color.WHITE, tex: Texture2D = null, uv := Vector3.ONE, is_lit := true, is_shiny := false) -> void:
	lit = is_lit
	albedo_color = color
	albedo_texture = tex
	uv1_scale = uv
	uv1_offset = Vector3.ZERO
	shiny = is_shiny
	vertex_color_use_as_albedo = false
	_push_emission()


func _push_emission() -> void:
	var e := emission * emission_energy_multiplier if emission_enabled else Color.BLACK
	set_shader_parameter("emission_color", Color(e.r, e.g, e.b, 1.0))


func _rebuild() -> void:
	var alpha := transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	var two := cull_mode == BaseMaterial3D.CULL_DISABLED
	var key := "%d%d%d%d" % [int(lit), int(two), int(alpha), int(cutout)]
	if not _shaders.has(key):
		var s := Shader.new()
		s.code = shader_code(lit, two, alpha, cutout)
		_shaders[key] = s
	shader = _shaders[key]


## A 16x16 grey speckle that stands in for a texture on untextured surfaces.
static func grain_texture() -> Texture2D:
	if _grain == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 99
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		for y in 16:
			for x in 16:
				var v := 1.0 - rng.randf() * 0.12
				img.set_pixel(x, y, Color(v, v, v))
		img.generate_mipmaps()
		_grain = ImageTexture.create_from_image(img)
	return _grain


static func shader_code(is_lit: bool, two_sided: bool, alpha: bool, cut := false) -> String:
	var modes := PackedStringArray()
	modes.append("vertex_lighting" if is_lit else "unshaded")
	modes.append("cull_disabled" if two_sided else "cull_back")
	if is_lit:
		modes.append("specular_schlick_ggx")
	var out := "c.rgb *= mix(sky_down.rgb, sky_up.rgb, hemi);\n\tif (shine > 0.0) { c.rgb = shine_on(c.rgb, NORMAL, VIEW, INV_VIEW_MATRIX); }\n\tALBEDO = c.rgb;\n\tEMISSION = emission_color.rgb;\n\tROUGHNESS = mix(1.0, 0.35, shine);\n\tSPECULAR = mix(0.04, 0.6, shine);"
	if not is_lit:
		out = "ALBEDO = c.rgb + emission_color.rgb;"
	if cut:
		out += "\n\tif (c.a < 0.5) { discard; }"
	if alpha:
		out += "\n\tALPHA = c.a;"
	return """shader_type spatial;
render_mode %s;

global uniform float psx_snap;
global uniform float psx_affine;
global uniform vec4 sky_up : source_color;
global uniform vec4 sky_down : source_color;
global uniform vec4 refl_top : source_color;
global uniform vec4 refl_horizon : source_color;
global uniform vec4 refl_ground : source_color;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform float grain = 0.0;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_offset = vec3(0.0);
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float use_vcol = 0.0;
uniform float shine = 0.0;
varying vec3 affine_uv;
varying float hemi;

// A painted horizon wrapped round the bodywork: dark ground, a bright band, then sky.
vec3 shine_on(vec3 base, vec3 n, vec3 v, mat4 inv_view) {
	vec3 r = mat3(inv_view) * reflect(-v, n);
	vec3 e = mix(refl_ground.rgb, refl_horizon.rgb, smoothstep(-0.12, 0.02, r.y));
	e = mix(e, refl_top.rgb, smoothstep(0.1, 0.55, r.y));
	float f = 0.16 + 0.5 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	return mix(base, e, f) + smoothstep(0.03, 0.0, abs(r.y - 0.07)) * refl_horizon.rgb * 0.16;
}

void vertex() {
	UV = UV * uv_scale.xy + uv_offset.xy;
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	// Snap to a 512x288 screen grid (scaled by psx_snap): vertices jump a pixel at a time.
	if (psx_snap > 0.0 && clip.w > 0.05) {
		vec2 grid = vec2(256.0, 144.0) / psx_snap;
		clip.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	}
	POSITION = clip;
	hemi = normalize(MODEL_NORMAL_MATRIX * NORMAL).y * 0.5 + 0.5;
	// UV * w with w, divided per pixel, gives screen-linear (affine) UVs.
	affine_uv = vec3(UV * clip.w, clip.w);
}

void fragment() {
	vec2 uv = mix(UV, affine_uv.xy / affine_uv.z, psx_affine);
	uv *= mix(1.0, 5.0, grain);
	// Crisp texels while a texel covers more than a pixel; smooth once it covers less.
	// One linear, anisotropic sampler: up close the UV snaps to texel centres, which reads
	// exactly like nearest filtering. (GLES3 keeps one filter per texture, so a second
	// nearest sampler on the same texture would just inherit this one's filter.)
	vec2 ts = vec2(textureSize(tex, 0));
	vec2 gx = dFdx(uv);
	vec2 gy = dFdy(uv);
	vec2 dx = gx * ts;
	vec2 dy = gy * ts;
	float lod = 0.5 * log2(max(max(dot(dx, dx), dot(dy, dy)), 1e-8));
	vec2 snapped = (floor(uv * ts) + 0.5) / ts;
	vec4 crisp = textureGrad(tex, snapped, gx, gy);
	vec4 smooth_c = textureGrad(tex, uv, gx, gy);
	vec4 c = albedo * mix(crisp, smooth_c, smoothstep(-0.5, 0.5, lod));
	c *= mix(vec4(1.0), COLOR, use_vcol);
	%s
}
""" % [", ".join(modes), out]

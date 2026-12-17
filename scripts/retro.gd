class_name Retro
extends RefCounted
## Early-2000s look helpers: per-vertex lit materials, tiny generated textures, chunky fonts.

static var _font: Font


static func font() -> Font:
	if _font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Arial Black", "Impact", "Verdana", "Sans-Serif"])
		f.font_weight = 900
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_font = f
	return _font


static func label(text: String, size: int, color: Color, outline := 8, outline_color := Color(0.05, 0.05, 0.2)) -> Label:
	var l := Label.new()
	l.text = text
	var s := LabelSettings.new()
	s.font = font()
	s.font_size = size
	s.font_color = color
	s.outline_size = outline
	s.outline_color = outline_color
	s.shadow_size = 1
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_offset = Vector2(3, 3)
	l.label_settings = s
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Per-vertex lit material: the PS2-era Gouraud look.
static func mat(color: Color, tex: Texture2D = null, uv := Vector3.ONE, shiny := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if tex != null:
		m.albedo_texture = tex
		m.uv1_scale = uv
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.roughness = 0.3 if shiny else 1.0
	m.metallic_specular = 0.7 if shiny else 0.05
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


static func unshaded(color: Color, tex: Texture2D = null, uv := Vector3.ONE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	if tex != null:
		m.albedo_texture = tex
		m.uv1_scale = uv
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


static func glow(color: Color, energy := 2.0) -> StandardMaterial3D:
	var m := unshaded(color)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func two_sided(m: StandardMaterial3D) -> StandardMaterial3D:
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func transparent(m: StandardMaterial3D) -> StandardMaterial3D:
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _vary(c: Color, rng: RandomNumberGenerator, amt: float) -> Color:
	var d := rng.randf_range(-amt, amt)
	return Color(clampf(c.r + d, 0, 1), clampf(c.g + d, 0, 1), clampf(c.b + d, 0, 1), c.a)


static func noise_tex(base: Color, amt: float, size := 32, seed_val := 1) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, _vary(base, rng, amt))
	return _tex(img)


## 64x64 asphalt: noise, white edge lines, dashed centre line. u = across, v = along.
static func asphalt(base: Color) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var c := _vary(base, rng, 0.045)
			if x <= 2 or x >= 61:
				c = Color(0.92, 0.92, 0.9)
			elif (x == 31 or x == 32) and y < 32:
				c = Color(1.0, 0.85, 0.2)
			img.set_pixel(x, y, c)
	return _tex(img)


static func stripes(a: Color, b: Color, size := 16) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, a if y < size / 2 else b)
	return _tex(img)


static func wall_tex(a: Color, b: Color) -> ImageTexture:
	var img := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 32:
			var c := a if x < 16 else b
			if y <= 1 or y >= 14:
				c = Color(0.12, 0.12, 0.14)
			img.set_pixel(x, y, c)
	return _tex(img)


static func checker(a: Color, b: Color, cells := 4, size := 16) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var cs := size / cells
	for y in size:
		for x in size:
			img.set_pixel(x, y, a if ((x / cs) + (y / cs)) % 2 == 0 else b)
	return _tex(img)


## Chevrons pointing along +v (the direction of travel).
static func chevron(a: Color, b: Color) -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var k: int = (32 + y - absi(x - 16)) % 16
			img.set_pixel(x, y, b if k < 6 else a)
	return _tex(img)


static func hazard() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			img.set_pixel(x, y, Color(1.0, 0.8, 0.05) if ((x + y) / 8) % 2 == 0 else Color(0.1, 0.1, 0.1))
	return _tex(img)


static func blob() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			img.set_pixel(x, y, Color(0, 0, 0, clampf(1.0 - d, 0.0, 1.0) * 0.6))
	return _tex(img)

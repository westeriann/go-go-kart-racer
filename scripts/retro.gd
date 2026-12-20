class_name Retro
extends RefCounted
## Early-2000s look helpers: PS1/PS2-style materials, tiny generated textures, chunky fonts.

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


## Per-vertex lit material: the PS1/PS2-era Gouraud look (see PsxMat).
static func mat(color: Color, tex: Texture2D = null, uv := Vector3.ONE, shiny := false) -> PsxMat:
	return PsxMat.new(color, tex, uv, true, shiny)


static func unshaded(color: Color, tex: Texture2D = null, uv := Vector3.ONE) -> PsxMat:
	return PsxMat.new(color, tex, uv, false)


static func glow(color: Color, energy := 2.0) -> PsxMat:
	var m := unshaded(color)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func two_sided(m: PsxMat) -> PsxMat:
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func transparent(m: PsxMat) -> PsxMat:
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Camera-facing particle quads (sparks, flames, confetti) tinted by vertex colour.
static func particle(color: Color, energy := 3.0, glowing := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glowing:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy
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


## Blotchy stone with dark cracks.
static func rock_tex(base: Color, seed_val := 3) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var cells: Array[float] = []
	for i in 16:
		cells.append(rng.randf_range(-0.12, 0.12))
	for y in 32:
		for x in 32:
			var c := base.lightened(0.0)
			var d: float = cells[(y / 8) * 4 + (x / 8)] + rng.randf_range(-0.05, 0.05)
			c = Color(clampf(c.r + d, 0, 1), clampf(c.g + d, 0, 1), clampf(c.b + d, 0, 1))
			img.set_pixel(x, y, c)
	for i in 5:
		var p := Vector2i(rng.randi_range(0, 31), rng.randi_range(0, 31))
		for s in 10:
			img.set_pixel(posmod(p.x, 32), posmod(p.y, 32), base.darkened(0.45))
			p += Vector2i(rng.randi_range(-1, 1), 1)
	return _tex(img)


## Tree bark: vertical streaks.
static func bark_tex(base: Color) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var img := Image.create(16, 32, false, Image.FORMAT_RGBA8)
	var cols: Array[float] = []
	for x in 16:
		cols.append(rng.randf_range(-0.15, 0.1))
	for y in 32:
		for x in 16:
			var d: float = cols[x] + rng.randf_range(-0.03, 0.03)
			img.set_pixel(x, y, Color(clampf(base.r + d, 0, 1), clampf(base.g + d, 0, 1), clampf(base.b + d, 0, 1)))
	return _tex(img)


## Leaves or pine needles: light and dark clumps.
static func leaf_tex(base: Color) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var r := rng.randf()
			var c := base
			if r < 0.25:
				c = base.darkened(0.3)
			elif r > 0.85:
				c = base.lightened(0.25)
			img.set_pixel(x, y, c)
	return _tex(img)


## Bricks with mortar lines.
static func brick_tex(brick: Color, mortar: Color) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		var row := y / 8
		var shift := 8 if row % 2 == 1 else 0
		for x in 32:
			var c := _vary(brick, rng, 0.05)
			if y % 8 == 0 or (x + shift) % 16 == 0:
				c = mortar
			img.set_pixel(x, y, c)
	return _tex(img)


## A building face: a grid of windows, some lit.
static func windows_tex(wall: Color, lit: Color, seed_val := 1) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(wall)
	for wy in 4:
		for wx in 4:
			var c := lit if rng.randf() < 0.55 else wall.darkened(0.5)
			for y in range(wy * 8 + 2, wy * 8 + 6):
				for x in range(wx * 8 + 2, wx * 8 + 6):
					img.set_pixel(x, y, c)
	return _tex(img)


## Diagonal candy stripes.
static func swirl_tex(a: Color, b: Color) -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			img.set_pixel(x, y, a if ((x + y) / 4) % 2 == 0 else b)
	return _tex(img)


## Wooden planks running across, with dark gaps and nail heads.
static func plank_tex(wood: Color) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		var tone := rng.randf_range(-0.08, 0.08)
		for x in 32:
			var c := _vary(wood, rng, 0.04)
			c = Color(clampf(c.r + tone, 0, 1), clampf(c.g + tone, 0, 1), clampf(c.b + tone, 0, 1))
			if y % 6 == 5:
				c = wood.darkened(0.6)
			elif (x == 3 or x == 28) and y % 6 == 2:
				c = Color(0.25, 0.25, 0.28)
			img.set_pixel(x, y, c)
	return _tex(img)


## Rounded cobbles with dark mortar.
static func cobble_tex(stone: Color) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(stone.darkened(0.55))
	for cy in 4:
		var shift := 4 if cy % 2 == 1 else 0
		for cx in 4:
			var center := Vector2(cx * 8 + 4 + shift, cy * 8 + 4)
			var tone := rng.randf_range(-0.1, 0.1)
			for y in range(cy * 8, cy * 8 + 8):
				for x in range(cx * 8 + shift - 4, cx * 8 + shift + 12):
					if Vector2(x, y).distance_to(center) < 3.4:
						var c := _vary(stone, rng, 0.04)
						img.set_pixel(posmod(x, 32), y, Color(clampf(c.r + tone, 0, 1), clampf(c.g + tone, 0, 1), clampf(c.b + tone, 0, 1)))
	return _tex(img)


## Packed snow with two darker tyre ruts.
static func snow_road_tex() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var c := _vary(Color(0.86, 0.89, 0.95), rng, 0.04)
			if x in [7, 8, 9, 22, 23, 24]:
				c = c.darkened(0.12 + rng.randf() * 0.05)
			img.set_pixel(x, y, c)
	return _tex(img)


## Wafer biscuit: a tan grid with raised squares.
static func wafer_tex() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var base := Color(0.9, 0.7, 0.42)
	for y in 16:
		for x in 16:
			var c := _vary(base, rng, 0.03)
			if x % 8 == 0 or y % 8 == 0:
				c = base.darkened(0.25)
			elif x % 8 == 1 or y % 8 == 1:
				c = base.lightened(0.12)
			img.set_pixel(x, y, c)
	return _tex(img)


## Dark street tiles with a glowing grid line.
static func neon_grid_tex(line: Color) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var c := _vary(Color(0.14, 0.13, 0.19), rng, 0.03)
			if x == 0 or y == 0:
				c = line
			elif x == 1 or y == 1:
				c = line.darkened(0.5)
			img.set_pixel(x, y, c)
	return _tex(img)


## Dirt track with ruts and pebbles.
static func dirt_tex(base: Color) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var c := _vary(base, rng, 0.06)
			if x in [8, 9, 23, 24]:
				c = c.darkened(0.18)
			if rng.randf() < 0.02:
				c = base.lightened(0.35)
			img.set_pixel(x, y, c)
	return _tex(img)


## Blue-white ice with a few cracks.
static func ice_tex() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			img.set_pixel(x, y, _vary(Color(0.62, 0.82, 0.98), rng, 0.03))
	for i in 4:
		var p := Vector2i(rng.randi_range(0, 31), rng.randi_range(0, 31))
		for s in 12:
			img.set_pixel(posmod(p.x, 32), posmod(p.y, 32), Color(0.95, 0.98, 1.0))
			p += Vector2i(1, rng.randi_range(-1, 1))
	return _tex(img)


## Melted chocolate or caramel: slow swirls.
static func goo_tex(base: Color) -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var w := sin((x + sin(y * 0.4) * 3.0) * 0.4)
			img.set_pixel(x, y, base.lightened(0.12) if w > 0.75 else (base.darkened(0.12) if w < -0.75 else base))
	return _tex(img)


static func blob() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			img.set_pixel(x, y, Color(0, 0, 0, clampf(1.0 - d, 0.0, 1.0) * 0.6))
	return _tex(img)

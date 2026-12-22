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


## Tileable smooth noise, -1 to 1: big soft patches with finer ones on top.
static func field(size: int, seed_val: int, cells := 4, octaves := 3) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(size * size)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var amp := 0.55
	for o in octaves:
		var n := mini(cells << o, size)
		var lat := PackedFloat32Array()
		for i in n * n:
			lat.append(rng.randf_range(-1.0, 1.0))
		for y in size:
			var fy := float(y) * n / size
			var y0 := int(fy)
			var ty := smoothstep(0.0, 1.0, fy - y0)
			var y1 := (y0 + 1) % n
			for x in size:
				var fx := float(x) * n / size
				var x0 := int(fx)
				var tx := smoothstep(0.0, 1.0, fx - x0)
				var x1 := (x0 + 1) % n
				out[y * size + x] += amp * lerpf(lerpf(lat[y0 * n + x0], lat[y0 * n + x1], tx), lerpf(lat[y1 * n + x0], lat[y1 * n + x1], tx), ty)
		amp *= 0.62
	return out


static func shade(c: Color, d: float) -> Color:
	return Color(clampf(c.r + d, 0, 1), clampf(c.g + d, 0, 1), clampf(c.b + d, 0, 1), c.a)


## Mottled ground: soft patches and a little grit, hand-painted rather than static.
static func noise_tex(base: Color, amt: float, size := 32, seed_val := 1) -> ImageTexture:
	size = maxi(size, 32) if size >= 32 else size
	if size == 32:
		size = 64
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var f := field(size, seed_val)
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, shade(base, f[y * size + x] * amt * 1.7 + rng.randf_range(-amt, amt) * 0.35))
	return _tex(img)


## 128x128 asphalt: rubbered-in wheel tracks, repairs, cracks, worn edge lines and a
## dashed centre line. u = across, v = along.
static func asphalt(base: Color) -> ImageTexture:
	const N := 128
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var f := field(N, 7, 4, 4)
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var d := f[y * N + x] * 0.05 + rng.randf_range(-0.022, 0.022)
			for lane: float in [22.0, 42.0, 86.0, 106.0]:
				d -= 0.055 * clampf(1.0 - absf(x - lane) / 7.0, 0.0, 1.0)
			var c := shade(base, d)
			if x > 70 and x < 100 and y > 74 and y < 104:
				c = shade(base, d - 0.05)
			var worn := f[y * N + (x * 3) % N] > 0.52
			if ((x >= 2 and x <= 5) or (x >= 122 and x <= 125)) and not worn:
				c = Color(0.93, 0.92, 0.88)
			elif x >= 62 and x <= 65 and y < 64 and not worn:
				c = Color(1.0, 0.82, 0.18)
			img.set_pixel(x, y, c)
	for i in 5:
		var p := Vector2i(rng.randi_range(0, N - 1), rng.randi_range(0, N - 1))
		var dir := rng.randi_range(-1, 1)
		for s in 26:
			img.set_pixel(posmod(p.x, N), posmod(p.y, N), base.darkened(0.42))
			p += Vector2i(dir if rng.randf() < 0.6 else rng.randi_range(-1, 1), 1)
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


## Cartoon rock: tilted bands of light and shade with a few dark cracks.
static func rock_tex(base: Color, seed_val := 3) -> ImageTexture:
	const N := 64
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var f := field(N, seed_val, 4, 3)
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var band := sin((y + f[y * N + x] * 9.0) * TAU / 16.0)
			img.set_pixel(x, y, shade(base, (0.055 if band > 0.35 else (-0.075 if band < -0.55 else 0.0)) + f[y * N + x] * 0.07))
	for i in 6:
		var p := Vector2i(rng.randi_range(0, N - 1), rng.randi_range(0, N - 1))
		for s in 14:
			img.set_pixel(posmod(p.x, N), posmod(p.y, N), base.darkened(0.45))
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


## Packed snow with soft tyre ruts and a few glints.
static func snow_road_tex() -> ImageTexture:
	const N := 64
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var f := field(N, 17, 4, 3)
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var v := f[y * N + x]
			var c := shade(Color(0.8, 0.86, 0.95), v * 0.05)
			for lane: float in [15.0, 47.0]:
				var k := clampf(1.0 - absf(x - lane - v * 2.0) / 5.0, 0.0, 1.0)
				c = c.lerp(Color(0.55, 0.64, 0.8), k * 0.65)
			if rng.randf() < 0.012:
				c = Color(1, 1, 1)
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
	const N := 64
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	var f := field(N, 29, 4, 3)
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var v := f[y * N + x]
			var c := shade(base, v * 0.08 + rng.randf_range(-0.015, 0.015))
			for lane: float in [17.0, 47.0]:
				c = c.darkened(0.24 * clampf(1.0 - absf(x - lane - v * 2.0) / 5.0, 0.0, 1.0))
			img.set_pixel(x, y, c)
	for i in 26:
		var p := Vector2i(rng.randi_range(0, N - 2), rng.randi_range(0, N - 2))
		img.set_pixelv(p, base.lightened(0.3))
		img.set_pixelv(p + Vector2i(1, 0), base.lightened(0.2))
		img.set_pixelv(p + Vector2i(0, 1), base.darkened(0.35))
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


## Rippled sea: light wave crests over blue-white, tinted by the depth.
static func water_tex() -> ImageTexture:
	const N := 64
	var f := field(N, 77, 4, 3)
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var w := sin((y + f[y * N + x] * 10.0) * TAU / 16.0)
			img.set_pixel(x, y, Color(1, 1, 1) if w > 0.86 else shade(Color(0.84, 0.88, 0.92), w * 0.05))
	return _tex(img)


## Cut-out palm leaf, half of it per side: a rib with fingers.
static func palm_leaf_tex(c: Color) -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		var reach := 15.0 * sin((y + 4.0) / 36.0 * PI)
		for x in 32:
			var d := absf(x - 15.5)
			var on := d < reach and (d < 2.5 or (y + int(d * 0.7)) % 5 < 3)
			var col := c.lightened(0.3) if d < 1.0 else shade(c, 0.06 if (y + int(d * 0.7)) % 5 == 0 else -0.04 - d * 0.004)
			img.set_pixel(x, y, Color(col, 1.0) if on else Color(c, 0.0))
	return _tex(img)


## Cut-out branch for firs: ragged along the bottom, optionally dusted with snow.
static func fir_tex(c: Color, snow := 0.0) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 35
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for x in 32:
		var fringe := 24 + (x % 6) + rng.randi_range(-1, 1)
		for y in 32:
			var col := shade(c, rng.randf_range(-0.05, 0.05) + (0.07 if x % 6 < 2 else -0.03))
			if y > fringe - 5:
				col = c.darkened(0.25)
			if snow > 0.0 and y < fringe - 7 and (x * 5 + y * 3) % 13 < int(13.0 * snow):
				col = Color(0.94, 0.97, 1.0)
			img.set_pixel(x, y, Color(col, 1.0 if y < fringe else 0.0))
	return _tex(img)


## Cut-out tuft of grass blades, or twigs and sprigs in other colours.
static func tuft_tex(c: Color, tip: Color) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 37
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(c, 0.0))
	for b in 11:
		var x0 := rng.randf_range(7.0, 25.0)
		var lean := (x0 - 16.0) * rng.randf_range(0.4, 0.9)
		var h := rng.randf_range(14.0, 29.0)
		for s in int(h):
			var t := s / h
			var x := x0 + lean * t * t
			var w := 1.6 * (1.0 - t) + 0.5
			for px in range(int(x - w), int(x + w) + 1):
				if px >= 0 and px < 32:
					img.set_pixel(px, 31 - s, Color(c.darkened(0.25).lerp(tip, t), 1.0))
	return _tex(img)


## Leafy shade falling across the road.
static func dapple_tex() -> ImageTexture:
	const N := 64
	var f := field(N, 91, 6, 2)
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var e := 1.0 - Vector2(x - 31.5, y - 31.5).length() / 31.5
			var on := f[y * N + x] + e * 1.3 - 0.45
			img.set_pixel(x, y, Color(0.08, 0.04, 0.16, 0.34 if on > 0.1 and e > 0.0 else 0.0))
	return _tex(img)


## Candy road: pink icing with sprinkles.
static func icing_tex(c: Color) -> ImageTexture:
	const N := 128
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var f := field(N, 47, 4, 3)
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			img.set_pixel(x, y, shade(c, f[y * N + x] * 0.06))
	var cols := [Color(1.0, 0.95, 0.5), Color(0.5, 0.85, 1.0), Color(1, 1, 1), Color(0.65, 1.0, 0.6), Color(0.9, 0.25, 0.45)]
	for i in 90:
		var p := Vector2(rng.randf() * N, rng.randf() * N)
		var d := Vector2.from_angle(rng.randf() * TAU)
		for s in 5:
			var q := Vector2i(p + d * s)
			img.set_pixel(posmod(q.x, N), posmod(q.y + 1, N), c.darkened(0.22))
			img.set_pixel(posmod(q.x, N), posmod(q.y, N), cols[i % 5])
	return _tex(img)


static func cutout(m: PsxMat) -> PsxMat:
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.cutout = true
	return m

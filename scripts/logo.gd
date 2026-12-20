class_name Logo
extends Control
## "Go Go Kart Racer!" wordmark in the style of an early-2000s anime title logo:
## bouncing, tilted letters with a thick white outer outline and navy inner outline,
## two-tone fills with a gloss stripe, the "!" on a starburst, speed lines behind,
## and a katakana subtitle strip. Drawn in layers: speed lines, starburst, the drop
## shadow and one merged white silhouette (every letter's traced outline) at the back,
## then each letter's navy inner outline and shaded fill from left to right. Letters may
## overlap a touch, but white shows all the way round each one and no letter's white can
## cover another letter. A small shader shades the fills (darker lower half, gloss stripe).

const RED_TOP := Color("ff4a32")
const RED_BOT := Color("c8141e")
const YEL_TOP := Color("ffe94a")
const YEL_BOT := Color("ff9f1a")
const NAVY := Color("0a1240")
const SUBTITLE := "ゴーゴー・カートレーサー"
const OUTER := 0.17        # white outline, per side, as a share of the letter size
const INNER := 0.055       # navy inner outline
const GAP := 0.095         # extra room between letters so outlines overlap only a little

var max_w := 360.0
var glyphs: Array = []     # {ch, size, c (centre), rot, w, top, bot}
var burst := Vector2.ZERO
var burst_r := 0.0
var strip := Rect2()

var _jp_font: Font


func _init(width := 360.0) -> void:
	max_w = width
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Yu Gothic UI", "Meiryo", "MS Gothic", "Noto Sans CJK JP", "Hiragino Sans", "Sans-Serif"])
	sf.font_weight = 800
	_jp_font = sf
	_layout(1.2)
	var natural := custom_minimum_size.x
	if natural > max_w:
		_layout(1.2 * max_w / natural)
	var back := Layer.new(self, 0)
	add_child(back)
	var mat := _fill_material()
	for i in glyphs.size():
		add_child(Layer.new(self, 2, i))
		var fill := Layer.new(self, 1, i)
		fill.material = mat
		add_child(fill)
	var front := Layer.new(self, 3)
	add_child(front)


## Shades each letter in its own space. Each glyph is drawn after draw_set_transform to its
## centre, so VERTEX is glyph-local; the draw colour carries the glyph's size (red channel)
## and palette (green: 0 red letters, 1 yellow letters).
static func _fill_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = '''
shader_type canvas_item;
uniform vec3 red_top : source_color;
uniform vec3 red_bot : source_color;
uniform vec3 yel_top : source_color;
uniform vec3 yel_bot : source_color;
varying vec2 lp;
varying vec4 vc;
void vertex() {
	lp = VERTEX;
	vc = COLOR;
}
void fragment() {
	float h = vc.r * 128.0;
	bool yel = vc.g > 0.5;
	vec3 col = lp.y > h * 0.02 ? (yel ? yel_bot : red_bot) : (yel ? yel_top : red_top);
	float g0 = -h * 0.2;
	if (lp.y > g0 && lp.y < g0 + max(2.0, h * 0.06)) {
		col = mix(col, vec3(1.0), 0.85);
	}
	COLOR = vec4(col, texture(TEXTURE, UV).a * vc.a);
}
'''
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("red_top", RED_TOP)
	m.set_shader_parameter("red_bot", RED_BOT)
	m.set_shader_parameter("yel_top", YEL_TOP)
	m.set_shader_parameter("yel_bot", YEL_BOT)
	return m


func _font() -> Font:
	return UI.font(600)


func _adv(ch: String, size: float) -> float:
	return _font().get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, int(size)).x


func _layout(k: float) -> void:
	glyphs.clear()
	var s1 := 46.0 * k
	var s2 := 46.0 * k
	var s3 := 78.0 * k
	var pad := 10.0 * k
	# Row 1: "GO GO", indented, red, every letter bounced and tilted.
	var x := 44.0 * k
	var y1 := 34.0 * k
	var i := 0
	for ch in "GO GO":
		var w := s1 * 0.34 if ch == " " else _adv(ch, s1) + s1 * GAP
		if ch != " ":
			glyphs.append({"ch": ch, "size": s1, "c": Vector2(x + w * 0.5, y1 + (-4.0 if i % 2 == 0 else 3.0) * k),
				"rot": -0.13 if i % 2 == 0 else 0.07, "w": w, "top": RED_TOP, "bot": RED_BOT})
			i += 1
		x += w
	var row1_end := x
	# Row 2: "KART RACER" in yellow on a slight upward slope, then the big "!".
	x = pad
	var y2 := 88.0 * k
	i = 0
	for ch in "KART RACER":
		var w := s2 * 0.3 if ch == " " else _adv(ch, s2) + s2 * GAP
		if ch != " ":
			glyphs.append({"ch": ch, "size": s2, "c": Vector2(x + w * 0.5, y2 - i * 1.6 * k + (2.0 if i % 2 == 0 else -2.0) * k),
				"rot": -0.05 + (0.04 if i % 3 == 0 else -0.02), "w": w, "top": YEL_TOP, "bot": YEL_BOT})
			i += 1
		x += w
	var bang_w := _adv("!", s3)
	# The "!" leans right, so its foot swings toward the R: give it a clear gap.
	var bang_c := Vector2(x + bang_w * 0.5 + s3 * 0.12, y2 - 22.0 * k)
	glyphs.append({"ch": "!", "size": s3, "c": bang_c, "rot": 0.2, "w": bang_w, "top": YEL_TOP, "bot": YEL_BOT})
	burst = bang_c + Vector2(2, 2) * k
	burst_r = 40.0 * k
	var right := maxf(bang_c.x + burst_r, row1_end)
	# Katakana subtitle strip under the name.
	var jw := _jp_font.get_string_size(SUBTITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k)).x
	strip = Rect2(Vector2(right - jw - 52.0 * k, y2 + 30.0 * k), Vector2(jw + 30.0 * k, 22.0 * k))
	custom_minimum_size = Vector2(right + 6.0 * k, strip.end.y + 8.0 * k)
	size = custom_minimum_size


func _glyph_origin(g: Dictionary) -> Vector2:
	# Local draw position so the capitals sit centred on the glyph's centre point.
	# The advance includes the extra GAP on the right, so centre on the letter itself.
	var gap: float = 0.0 if g["ch"] == "!" else g["size"] * GAP
	return Vector2(-(g["w"] - gap) * 0.5, g["size"] * 0.36)


func _each(ci: CanvasItem, fn: Callable) -> void:
	for g: Dictionary in glyphs:
		ci.draw_set_transform(g["c"], g["rot"])
		fn.call(g)
	ci.draw_set_transform(Vector2.ZERO, 0.0)


## Layer 0: speed lines, starburst, drop shadow and both outlines.
func draw_back(ci: CanvasItem) -> void:
	var k: float = glyphs[0]["size"] / 46.0
	# Speed lines streaking in from the left behind "GO GO".
	var lines := [[6, 14, 3, UI.TEXT], [0, 24, 5, UI.ACCENT], [12, 33, 3, UI.TEXT], [4, 42, 4, UI.ACCENT], [16, 50, 2, UI.TEXT]]
	for l: Array in lines:
		var a := Vector2(l[0], l[1]) * k
		var b := Vector2(44.0 + 8.0, l[1]) * k
		ci.draw_line(a + Vector2(2, 2), b + Vector2(2, 2), Color(NAVY, 0.7), l[2] * k + 2.0)
		ci.draw_line(a, b, l[3], l[2] * k)
	# Starburst behind the "!".
	var pts := PackedVector2Array()
	var n := 14
	for j in n * 2:
		var r := burst_r if j % 2 == 0 else burst_r * 0.62
		var ang := TAU * j / (n * 2) - 0.2
		pts.append(burst + Vector2(cos(ang), sin(ang)) * r)
	var big := PackedVector2Array()
	for p in pts:
		big.append(burst + (p - burst) * 1.12)
	ci.draw_colored_polygon(big, NAVY)
	ci.draw_colored_polygon(pts, RED_TOP)
	# Subtitle plate.
	var s := strip.size.y * 0.35
	var plate := PackedVector2Array([strip.position + Vector2(s, 0), Vector2(strip.end.x, strip.position.y),
		strip.end - Vector2(s, 0), Vector2(strip.position.x, strip.end.y)])
	var shadow := PackedVector2Array()
	for p in plate:
		shadow.append(p + Vector2(3, 3) * k)
	ci.draw_colored_polygon(shadow, NAVY)
	ci.draw_colored_polygon(plate, RED_BOT)
	var loop := plate.duplicate()
	loop.append(plate[0])
	ci.draw_polyline(loop, UI.TEXT, 2.0)
	var fs := int(13 * k)
	ci.draw_string(_jp_font, Vector2(strip.position.x + s + 6.0 * k, strip.position.y + strip.size.y * 0.5 + _jp_font.get_ascent(fs) * 0.42),
		SUBTITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.TEXT)
	# The navy drop shadow, then the merged white silhouette, behind all the letters.
	var f := _font()
	_each(ci, func(g: Dictionary) -> void:
		var o := _glyph_origin(g) + Vector2(3, 4) * k
		_trace(ci, f, g, o, OUTER, NAVY)
		ci.draw_string(f, o, g["ch"], HORIZONTAL_ALIGNMENT_LEFT, -1, int(g["size"]), NAVY))
	_each(ci, func(g: Dictionary) -> void:
		var o := _glyph_origin(g)
		_trace(ci, f, g, o, OUTER, UI.TEXT)
		ci.draw_string(f, o, g["ch"], HORIZONTAL_ALIGNMENT_LEFT, -1, int(g["size"]), UI.TEXT))


## A traced outline around the glyph, `share` of the letter size thick on each side.
## (A font outline size of N draws about N/4 pixels per side.)
static func _trace(ci: CanvasItem, f: Font, g: Dictionary, at: Vector2, share: float, col: Color) -> void:
	var sz := int(g["size"])
	var osz := maxi(2, int(roundf(sz * share * 4.0)))
	ci.draw_string_outline(f, at, g["ch"], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, osz, col)


func _at(ci: CanvasItem, i: int) -> Dictionary:
	var g: Dictionary = glyphs[i]
	ci.draw_set_transform(g["c"], g["rot"])
	return g


## Layer 2 (one per letter): the navy inner outline, over the white silhouette.
func draw_outline(ci: CanvasItem, i: int) -> void:
	var g := _at(ci, i)
	_trace(ci, _font(), g, _glyph_origin(g), INNER, NAVY)


## Layer 1 (one per letter): the fill; the fill shader turns the coded colour into the shading.
func draw_fill(ci: CanvasItem, i: int) -> void:
	var g := _at(ci, i)
	var code := Color(float(g["size"]) / 128.0, 1.0 if g["top"] == YEL_TOP else 0.0, 0.0, 1.0)
	ci.draw_string(_font(), _glyph_origin(g), g["ch"], HORIZONTAL_ALIGNMENT_LEFT, -1, int(g["size"]), code)


## Layer 3: small sparkles on the corners, the anime-logo finishing touch.
func draw_front(ci: CanvasItem) -> void:
	var k: float = glyphs[0]["size"] / 46.0
	for sp: Array in [[glyphs[0]["c"] + Vector2(-16, -22) * k, 9.0 * k], [burst + Vector2(28, -30) * k, 7.0 * k]]:
		var c: Vector2 = sp[0]
		var r: float = sp[1]
		var star := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.22, -r * 0.22), c + Vector2(r, 0),
			c + Vector2(r * 0.22, r * 0.22), c + Vector2(0, r), c + Vector2(-r * 0.22, r * 0.22), c + Vector2(-r, 0),
			c + Vector2(-r * 0.22, -r * 0.22)])
		var big := PackedVector2Array()
		for p in star:
			big.append(c + (p - c) * 1.35)
		ci.draw_colored_polygon(big, NAVY)
		ci.draw_colored_polygon(star, UI.TEXT)


class Layer extends Control:
	var logo: Logo
	var kind := 0
	var idx := 0

	func _init(l: Logo, k: int, i := 0) -> void:
		logo = l
		kind = k
		idx = i
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = l.size

	func _draw() -> void:
		match kind:
			0: logo.draw_back(self)
			1: logo.draw_fill(self, idx)
			2: logo.draw_outline(self, idx)
			3: logo.draw_front(self)

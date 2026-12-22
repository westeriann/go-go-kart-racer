class_name Dial
extends Control
## The speedometer: a chrome-rimmed gauge with a needle and a digital readout. The
## outer arc is the nitro tank, the inner one the drift charge in its spark colour.

const A0 := deg_to_rad(140.0)
const SWEEP := deg_to_rad(260.0)

var speed := 0.0        # 0 to 1 round the dial
var figure := "0"
var unit := "KM/H"
var nitro := 0.0
var nitro_on := false
var drift := 0.0
var drift_color := Color.WHITE
var _needle := 0.0
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	_needle = lerpf(_needle, speed, 1.0 - exp(-12.0 * delta))
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := size.x * 0.5
	var item := get_canvas_item()
	Metal.disc(item, c, r, [[0.0, Color(0.13, 0.2, 0.52, 0.94)], [0.5, Color(0.04, 0.07, 0.26, 0.94)], [1.0, Color(0.02, 0.03, 0.14, 0.94)]], 4.0)
	# Nitro tank: twelve cells that light up, and flicker while burning.
	for i in 12:
		var on := nitro * 12.0 > i + 0.05
		var a := A0 + SWEEP * (i + 0.1) / 12.0
		var col := Color(0.1, 0.16, 0.4)
		if on:
			col = Color(0.3, 0.82, 1.0)
			if nitro_on:
				col = Color.WHITE if int(_t * 24.0 + i) % 2 == 0 else Color(0.5, 0.9, 1.0)
			elif nitro >= 0.999:
				col = col.lerp(Color.WHITE, 0.5 + 0.5 * sin(_t * 8.0 - i * 0.5))
		draw_arc(c, r - 12.5, a, a + SWEEP * 0.8 / 12.0, 5, col, 6.0)
	# Ticks, red at the top end.
	for i in 11:
		var d := Vector2.from_angle(A0 + SWEEP * i / 10.0)
		draw_line(c + d * (r - 26.0), c + d * (r - (20.0 if i % 2 == 0 else 22.0)), Color("ff4a34") if i >= 8 else Color("dfe7ff"), 2.5 if i % 2 == 0 else 1.5)
	if drift > 0.0:
		draw_arc(c, r - 30.0, A0, A0 + SWEEP * drift, 32, Metal.INK, 7.0)
		draw_arc(c, r - 30.0, A0, A0 + SWEEP * drift, 32, drift_color, 4.5)
	# Needle and hub.
	var ang := A0 + SWEEP * clampf(_needle, 0.0, 1.06)
	var nd := Vector2.from_angle(ang)
	var side := nd.orthogonal()
	draw_colored_polygon(PackedVector2Array([c - nd * 9.0 + side * 4.5, c + nd * (r - 21.0), c - nd * 9.0 - side * 4.5]), Metal.INK)
	draw_colored_polygon(PackedVector2Array([c - nd * 7.0 + side * 2.8, c + nd * (r - 25.0), c - nd * 7.0 - side * 2.8]), Color("ff5a2a"))
	draw_circle(c, 7.5, Metal.INK)
	draw_circle(c, 5.5, Color("c6d0ea"))
	draw_circle(c - Vector2(1.5, 1.5), 2.2, Color.WHITE)
	# Digital readout in the gap at the bottom.
	_text(figure, c + Vector2(0, r * 0.56), 25, Color.WHITE)
	_text(unit, c + Vector2(0, r * 0.8), 10, Color("ffd21f"))


func _text(s: String, at: Vector2, px: int, col: Color) -> void:
	var f := UI.font(600)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at + Vector2(-w * 0.5, px * 0.36)
	draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(5, px / 3), Metal.INK)
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

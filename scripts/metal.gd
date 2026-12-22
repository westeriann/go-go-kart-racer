class_name Metal
extends StyleBox
## The material the front end is made of: chrome rims, enamel fills with a hard gloss
## line, and bolts. All drawn with vertex-coloured polygons, like the menu art of
## 2001-2004 console racers. Works as a StyleBox for panels and as static helpers for
## widgets that draw themselves.

const CHROME := [[0.0, Color("ffffff")], [0.42, Color("aab8d8")], [0.5, Color("4d5a86")], [0.62, Color("8b9ac4")], [1.0, Color("e8efff")]]
const BLUE := [[0.0, Color("3f6bff")], [0.12, Color("2748cf")], [0.6, Color("172a8c")], [1.0, Color("0d1758")]]
const GLASS := [[0.0, Color(0.16, 0.24, 0.62, 0.86)], [0.5, Color(0.06, 0.1, 0.34, 0.84)], [1.0, Color(0.03, 0.05, 0.2, 0.88)]]
const YELLOW := [[0.0, Color("fffbd0")], [0.46, Color("ffd83a")], [0.5, Color("ffb400")], [1.0, Color("ff8a00")]]
const RED := [[0.0, Color("ff9a7a")], [0.46, Color("f5402a")], [0.5, Color("d41c12")], [1.0, Color("a80c0c")]]
const NAVY := [[0.0, Color("3a55b8")], [0.46, Color("22378f")], [0.5, Color("182a78")], [1.0, Color("101c58")]]
const DEAD := [[0.0, Color("3a4164")], [1.0, Color("20253f")]]
const INK := Color("050818")

var radius := 16.0
var slant := 0.0
var fill: Array = BLUE
var bolts := true
var rim := 3.0


## A rounded rectangle as points; `lean` shears it sideways like an italic.
static func shape(r: Rect2, rad: float, lean := 0.0) -> PackedVector2Array:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	var pts := PackedVector2Array()
	var corners := [r.position + Vector2(rad, rad), Vector2(r.end.x - rad, r.position.y + rad), r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad)]
	for c in 4:
		for i in 6:
			var a := PI + c * PI * 0.5 + i / 5.0 * PI * 0.5
			var p: Vector2 = corners[c] + Vector2(cos(a), sin(a)) * rad
			p.x -= (p.y - r.get_center().y) * lean
			pts.append(p)
	return pts


## Fill a convex shape with a top-to-bottom gradient of any number of stops.
static func paint(item: RID, pts: PackedVector2Array, stops: Array, alpha := 1.0) -> void:
	var lo := INF
	var hi := -INF
	var x0 := INF
	var x1 := -INF
	for p in pts:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
		x0 = minf(x0, p.x)
		x1 = maxf(x1, p.x)
	for i in stops.size() - 1:
		var ya := lerpf(lo, hi, stops[i][0])
		var yb := lerpf(lo, hi, stops[i + 1][0])
		var band := PackedVector2Array([Vector2(x0 - 1, ya), Vector2(x1 + 1, ya), Vector2(x1 + 1, yb), Vector2(x0 - 1, yb)])
		for piece in Geometry2D.intersect_polygons(pts, band):
			var cols := PackedColorArray()
			for p in piece:
				var c: Color = (stops[i][1] as Color).lerp(stops[i + 1][1], clampf((p.y - ya) / maxf(yb - ya, 0.01), 0.0, 1.0))
				c.a *= alpha
				cols.append(c)
			RenderingServer.canvas_item_add_polygon(item, piece, cols)


static func flat(item: RID, pts: PackedVector2Array, c: Color) -> void:
	RenderingServer.canvas_item_add_polygon(item, pts, PackedColorArray([c]))


## Shadow, ink outline, chrome rim, then the enamel.
static func badge(item: RID, r: Rect2, rad: float, stops: Array, rim_w := 2.0, lean := 0.0, shadow := 4.0) -> void:
	if shadow > 0.0:
		flat(item, shape(Rect2(r.position + Vector2(shadow, shadow), r.size), rad, lean), Color(0, 0, 0, 0.42))
	flat(item, shape(r, rad, lean), INK)
	var a := r.grow(-2.0)
	if rim_w > 0.0:
		paint(item, shape(a, rad - 2.0, lean), CHROME)
		a = a.grow(-rim_w)
		flat(item, shape(a, rad - 2.0 - rim_w, lean), INK)
		a = a.grow(-1.0)
	paint(item, shape(a, maxf(rad - 3.0 - rim_w, 2.0), lean), stops)


static func bolt(item: RID, p: Vector2, r := 3.5) -> void:
	RenderingServer.canvas_item_add_circle(item, p + Vector2(0.7, 1.0), r + 1.0, Color(0, 0, 0, 0.6))
	RenderingServer.canvas_item_add_circle(item, p, r, Color("b9c4e2"))
	RenderingServer.canvas_item_add_circle(item, p - Vector2(0.7, 0.8), r * 0.55, Color.WHITE)
	RenderingServer.canvas_item_add_line(item, p + Vector2(-r * 0.6, r * 0.5), p + Vector2(r * 0.6, -r * 0.5), Color("3b4570"), 1.2)


## A round chrome bezel with a coloured face.
static func disc(item: RID, c: Vector2, r: float, stops: Array, rim_w := 4.0) -> void:
	var circle := func(rad: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 36:
			pts.append(c + Vector2.from_angle(TAU * i / 36.0) * rad)
		return pts
	RenderingServer.canvas_item_add_circle(item, c + Vector2(4, 4), r, Color(0, 0, 0, 0.42))
	flat(item, circle.call(r), INK)
	paint(item, circle.call(r - 2.0), CHROME)
	flat(item, circle.call(r - 2.0 - rim_w), INK)
	paint(item, circle.call(r - 3.5 - rim_w), stops)


## A little racing tyre: the menu cursor and the item slot's frame.
static func tyre(item: RID, c: Vector2, r: float, spin: float, hub := true) -> void:
	RenderingServer.canvas_item_add_circle(item, c, r + 1.5, INK)
	RenderingServer.canvas_item_add_circle(item, c, r, Color("2b2d3a"))
	for i in 12:
		var d := Vector2.from_angle(spin + TAU * i / 12.0)
		RenderingServer.canvas_item_add_line(item, c + d * r * 0.82, c + d * r, Color("6a6f86"), maxf(1.5, r * 0.14))
	if hub:
		RenderingServer.canvas_item_add_circle(item, c, r * 0.6, Color("ffd21f"))
		for i in 5:
			var d := Vector2.from_angle(spin + TAU * i / 5.0)
			RenderingServer.canvas_item_add_line(item, c, c + d * r * 0.55, INK, maxf(1.5, r * 0.16))
		RenderingServer.canvas_item_add_circle(item, c, r * 0.18, Color.WHITE)


func _draw(item: RID, r: Rect2) -> void:
	badge(item, r, radius, fill, rim, slant, 5.0)
	if bolts and r.size.x > 120.0 and r.size.y > 90.0:
		var inset := 15.0
		for p: Vector2 in [r.position + Vector2(inset, inset), Vector2(r.end.x - inset, r.position.y + inset), r.end - Vector2(inset, inset), Vector2(r.position.x + inset, r.end.y - inset)]:
			bolt(item, p)

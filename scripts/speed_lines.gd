class_name SpeedLines
extends Control
## White streaks rushing out from the edges of the screen while you boost.

var strength := 0.0
var _rng := RandomNumberGenerator.new()


func _process(_delta: float) -> void:
	visible = strength > 0.02
	if visible:
		queue_redraw()


func _draw() -> void:
	var c := size * Vector2(0.5, 0.44)
	var reach := size.length() * 0.5
	for i in int(26 * strength):
		var a := _rng.randf() * TAU
		var d := Vector2(cos(a), sin(a))
		var from := reach * _rng.randf_range(0.72, 0.95)
		var to := from + reach * _rng.randf_range(0.15, 0.4)
		var w := _rng.randf_range(1.0, 3.2)
		var n := d.orthogonal() * w
		draw_colored_polygon(PackedVector2Array([c + d * from, c + d * to + n, c + d * to - n]), Color(1, 1, 1, 0.3 * strength))

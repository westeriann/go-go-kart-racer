class_name DemoBanner
extends CanvasLayer
## Attract mode overlay: a "DEMO" tag that blinks like an arcade cabinet's and a
## prompt to press a button.

var _tag: Control
var _t := 0.0


func _ready() -> void:
	layer = 6
	_tag = UI.plate(8, 0.22, 0.95, UI.ACCENT)
	_tag.position = Vector2(16, 16)
	add_child(_tag)
	var l := UI.text("DEMO", 26, UI.ON_ACCENT, 600, false)
	_tag.add_child(l)
	var prompt := UI.plate(8)
	prompt.position = Vector2(427 - 130, 480 - 16 - 40)
	prompt.custom_minimum_size.x = 260
	add_child(prompt)
	var p := UI.text("PRESS ANY BUTTON", 16, UI.TEXT, 600)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_child(p)
	var logo := UI.text("GO GO KART RACER!", 18, UI.ACCENT, 600)
	logo.position = Vector2(854 - 16 - 220, 22)
	add_child(logo)


func _process(delta: float) -> void:
	_t += delta
	# On for 0.6 s, off for 0.3 s: an honest blink, not a fade.
	_tag.visible = fmod(_t, 0.9) < 0.6

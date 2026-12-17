class_name Tagline
extends HBoxContainer
## Title-screen tagline reader, like the rotating tips on an old loading screen: picks a
## random line (a driving tip, a racer's catchphrase or a joke), types it out, holds it,
## then fades to the next. Never shows the same line twice in a row.

const TIPS := [
	"Hold drift through a whole corner. Pink sparks mean the biggest boost.",
	"Start holding accelerate as the 2 turns to 1 for a turbo start. Any earlier and you stall.",
	"Tap drift in mid-air to spin. Land straight or eat dirt.",
	"Tuck in behind a rival to slipstream and fill your nitro.",
	"Near misses fill nitro. Living dangerously pays.",
	"A Bubble Shield soaks up one hit. Save it for the last lap.",
	"Gumball Traps drop behind you. Rivals hate that.",
	"Bottle Rockets fly straight. Aim with your whole kart.",
	"Further back means better items. It's called hope.",
	"Grass slows you down. Water slows you down a lot more.",
	"Heavy racers win the shoving matches. Light ones win the corners.",
	"Long jumps give a landing boost. Ramps are friends.",
]
const JOKES := [
	"Brakes sold separately.",
	"Turn left. Now also turn left. You're a racer now.",
	"No karts were harmed. Most of them.",
	"Now with 100% more drifting.",
	"Warning: contents may be pocket-sized.",
	"Objects in mirror are about to pass you.",
	"Rocket Rush is not a legal driving technique. Use it anyway.",
	"Our lawyers asked us to remind you that gumballs are not food.",
	"The crowd cheers for everyone. The podium does not.",
	"Fun fact: the palm trees are not to scale. Nothing is.",
]
const TYPE_CPS := 42.0
const HOLD := 4.5

var _lines: Array = []    # [tag, tag colour, text]
var _last := -1
var _tag: PanelContainer
var _tag_label: Label
var _text: Label
var _t := 0.0
var _phase := 0           # 0 typing, 1 holding, 2 fading


func _init(width := 360.0) -> void:
	add_theme_constant_override("separation", 10)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(width, 34)
	for t: String in TIPS:
		_lines.append(["TIP", UI.ACCENT, t])
	for j: String in JOKES:
		_lines.append(["FYI", UI.RED, j])
	for r: Dictionary in GameData.RACERS:
		_lines.append([String(r["name"]).to_upper(), r["color"], "“%s”" % r["quote"]])
	_tag = PanelContainer.new()
	_tag.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag_label = UI.text("", 11, UI.OUTLINE, 600, false)
	_tag_label.label_settings.outline_size = 0
	_tag.add_child(_tag_label)
	add_child(_tag)
	_text = UI.text("", 13, UI.TEXT, 500)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.custom_minimum_size.x = 120
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	add_child(_text)
	_next()


func _next() -> void:
	var i := randi() % _lines.size()
	if i == _last:
		i = (i + 1 + randi() % (_lines.size() - 1)) % _lines.size()
	_last = i
	var l: Array = _lines[i]
	_tag_label.text = l[0]
	var sb := UI.box(l[1], 3, UI.OUTLINE, 2)
	sb.skew = Vector2(0.3, 0)
	sb.content_margin_left = 8
	sb.content_margin_right = 9
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	_tag.add_theme_stylebox_override("panel", sb)
	# Dark text on light tags, white on dark ones.
	_tag_label.label_settings.font_color = UI.OUTLINE if (l[1] as Color).get_luminance() > 0.45 else UI.TEXT
	_text.text = l[2]
	_text.visible_characters = 0
	modulate.a = 1.0
	_t = 0.0
	_phase = 0


func _process(delta: float) -> void:
	_t += delta
	match _phase:
		0:
			var n := int(_t * TYPE_CPS)
			_text.visible_characters = n
			if n >= _text.text.length():
				_text.visible_characters = -1
				_phase = 1
				_t = 0.0
		1:
			if _t >= HOLD + _text.text.length() * 0.02:
				_phase = 2
				_t = 0.0
		2:
			modulate.a = 1.0 - _t / 0.25
			if _t >= 0.25:
				_next()

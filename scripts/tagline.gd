class_name Tagline
extends HBoxContainer
## Title-screen tagline reader, like the rotating tips on an old loading screen: picks a
## random line (a driving tip, a racer's catchphrase or a joke) and shows it on a one-line
## ticker strip. A line that fits types itself out and holds. A longer line types out what
## fits, pauses so you can read the start, then rolls left until its end comes into view,
## holds there, and fades to the next. The edges fade out wherever text is hidden, so any
## length of line works without wrapping or being cut off. Never shows the same line twice
## in a row.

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
	"Ice patches on Frostbite Pass steal your grip. Steer early, steer gently, and pray a little.",
	"Gumdrop bumpers on Candy Canyon bounce you sideways. Hit them on purpose and you might even get away with it.",
	"Fly through the neon rings on Neon Overdrive for a free boost. Miss them and the blimp will judge you.",
	"A Homing Comet chases whoever is in first place. If that's you, keep a Bubble Shield in your pocket.",
	"Win a Grand Prix cup to unlock new racers, paints and mirror tracks. The memory card remembers everything.",
	"In Time Trial your best lap races you as a ghost. It never gets tired and it never forgives.",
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
	"Please do not remove the memory card while the game is saving. Or while it is thinking about saving. Just leave it alone.",
	"The haunted house on Spooky Funhouse is fully licensed and insured. The ghosts are not.",
	"Every kart comes with a free steering wheel. Some assembly required, no refunds after the first lap.",
	"Studies show 9 out of 10 racers prefer winning. The tenth was Rusty, who was taking a nap.",
]
const TYPE_CPS := 42.0     # typewriter speed
const ROLL_PX := 74.0      # ticker speed for long lines, pixels a second
const READ_PAUSE := 1.4    # look at the start of a long line before it rolls
const END_HOLD := 2.2      # hold the end of a long line
const HOLD := 4.5          # hold a short line (plus a little per character)
const EDGE := 14.0         # width of the soft fade where text runs past the strip
const FADE := 0.25
const PAD := 8.0           # gap between the slanted tag and the first letter

const _EDGE_SHADER := """
shader_type canvas_item;
uniform float scroll = 0.0;
uniform float view_w = 300.0;
uniform float text_w = 0.0;
uniform float edge = 14.0;
uniform float pad = 8.0;
varying float lx;
void vertex() { lx = VERTEX.x; }
void fragment() {
	float x = lx + pad - scroll;
	float left = min(scroll / edge, 1.0);
	float right = clamp((text_w + pad - scroll - view_w) / edge, 0.0, 1.0);
	float a = mix(1.0, smoothstep(0.0, edge, x), left) * mix(1.0, smoothstep(view_w, view_w - edge, x), right);
	COLOR.a *= a;
}
"""

enum { TYPING, HOLDING, READING, ROLLING, END, FADING }

var _lines: Array = []    # [tag, tag colour, text]
var _last := -1
var _tag: PanelContainer
var _tag_label: Label
var _clip: Control        # the one-line ticker window
var _text: Label
var _mat: ShaderMaterial
var _t := 0.0
var _phase := TYPING
var _scroll := 0.0        # how far the line has rolled left, in pixels
var _text_w := 0.0
var _fit_chars := 0       # characters typed before a long line starts to roll


func _init(width := 360.0) -> void:
	add_theme_constant_override("separation", 4)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(width, 22)
	for t: String in TIPS:
		_lines.append(["TIP", UI.ACCENT, t])
	for j: String in JOKES:
		_lines.append(["FYI", UI.RED, j])
	for r: Dictionary in GameData.RACERS:
		_lines.append([String(r["name"]).to_upper(), r["color"], "“%s”" % r["quote"]])
	_tag = PanelContainer.new()
	_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag_label = UI.text("", 11, UI.OUTLINE, 600, false)
	_tag_label.label_settings.outline_size = 0
	_tag.add_child(_tag_label)
	add_child(_tag)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clip.custom_minimum_size = Vector2(120, 22)
	add_child(_clip)
	_text = UI.text("", 13, UI.TEXT, 500)
	_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	_text.clip_text = false
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = _EDGE_SHADER
	_mat.shader = sh
	_mat.set_shader_parameter("edge", EDGE)
	_mat.set_shader_parameter("pad", PAD)
	_text.material = _mat
	_clip.add_child(_text)
	_next()


## The line on screen right now (tests use this).
func current_text() -> String:
	return _text.text


func is_long() -> bool:
	return _text_w + PAD > _view_w()


func _view_w() -> float:
	return maxf(_clip.size.x, _clip.custom_minimum_size.x)


func _roll_end() -> float:
	return _text_w + PAD - _view_w()


func _next() -> void:
	var i := randi() % _lines.size()
	if i == _last:
		i = (i + 1 + randi() % (_lines.size() - 1)) % _lines.size()
	show_line(i)


## Put line i on the ticker and start typing it.
func show_line(i: int) -> void:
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
	_text.size = _text.get_minimum_size()
	_text_w = _text.size.x
	_scroll = 0.0
	_place()
	modulate.a = 1.0
	_t = 0.0
	_phase = TYPING


func _place() -> void:
	_text.position = Vector2(PAD - roundf(_scroll), roundf((_clip.size.y - _text.size.y) * 0.5))
	_mat.set_shader_parameter("scroll", roundf(_scroll))
	_mat.set_shader_parameter("view_w", _view_w())
	_mat.set_shader_parameter("text_w", _text_w)


func _process(delta: float) -> void:
	_t += delta
	match _phase:
		TYPING:
			# Type out roughly what fits on the strip; the rest arrives by rolling.
			# (Worked out here because the strip only has its real width after layout.)
			var total := _text.text.length()
			_fit_chars = total if not is_long() else int(total * (_view_w() - PAD - EDGE) / _text_w)
			var n := int(_t * TYPE_CPS)
			_text.visible_characters = n
			if n >= _fit_chars:
				_text.visible_characters = -1
				_phase = READING if is_long() else HOLDING
				_t = 0.0
		HOLDING:
			if _t >= HOLD + _text.text.length() * 0.02:
				_phase = FADING
				_t = 0.0
		READING:
			if _t >= READ_PAUSE:
				_phase = ROLLING
				_t = 0.0
		ROLLING:
			_scroll = minf(_scroll + ROLL_PX * delta, _roll_end())
			if _scroll >= _roll_end():
				_phase = END
				_t = 0.0
		END:
			if _t >= END_HOLD:
				_phase = FADING
				_t = 0.0
		FADING:
			modulate.a = 1.0 - _t / FADE
			if _t >= FADE:
				_next()
	_place()

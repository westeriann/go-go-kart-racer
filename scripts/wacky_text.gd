class_name WackyText
extends Control
## A cartoony callout: every letter pops in on its own, wobbles, bobs and changes colour,
## then the whole word blows apart. Each instance frees itself when done.

enum Style { DROP, SPIN, SLAM, WAVE, SCATTER }

var letters: Array[Label] = []
var homes: Array[Vector2] = []
var pivots: Array[Vector2] = []
var fly: Array[Vector2] = []
var twist: Array[float] = []
var size_jit: Array[float] = []
var base_color := Color.WHITE
var rainbow := false
var style := Style.SPIN
var life := 1.1
var drift := Vector2.ZERO
var blips := true
var t := 0.0
var _shown := 0
var _hue := 0.0
var _rng := RandomNumberGenerator.new()


## life < 0 keeps the word on screen until free() or explode() is called.
func setup(text: String, c: Color, font_size: int, center: Vector2, life_s := 1.1,
		style_i := -1, rainbow_b := false) -> WackyText:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.randomize()
	base_color = c
	rainbow = rainbow_b
	life = life_s
	style = style_i if style_i >= 0 else _rng.randi_range(0, Style.size() - 1)
	_hue = c.h
	position = center
	rotation = _rng.randf_range(-0.12, 0.12)
	var font := Retro.font()
	var outline := maxi(6, font_size / 5)
	var widths: Array[float] = []
	var total := 0.0
	for i in text.length():
		var w := font.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		widths.append(w)
		total += w
	var x := -total * 0.5
	for i in text.length():
		var jit := _rng.randf_range(0.88, 1.22)
		var l := Retro.label(text[i], int(font_size * jit), c, outline)
		l.label_settings.shadow_offset = Vector2(4, 4)
		var lw := font.get_string_size(text[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size * jit)).x
		var h := font_size * jit * 1.4
		var piv := Vector2(lw * 0.5, h * 0.5)
		l.pivot_offset = piv
		# Letters sit on a slightly crooked baseline.
		var home := Vector2(x + widths[i] * 0.5, _rng.randf_range(-0.08, 0.08) * font_size) - piv
		l.position = home
		l.visible = false
		add_child(l)
		letters.append(l)
		homes.append(home)
		pivots.append(piv)
		size_jit.append(jit)
		twist.append(_rng.randf_range(-0.22, 0.22))
		var away := Vector2(x + widths[i] * 0.5, 0).normalized()
		if away == Vector2.ZERO:
			away = Vector2.UP
		fly.append((away + Vector2(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-1.4, 0.2))).normalized() * _rng.randf_range(260.0, 520.0))
		x += widths[i]
	return self


## Blow the word apart now.
func explode() -> void:
	life = maxf(0.0, t)


func _process(delta: float) -> void:
	t += delta
	position += drift * delta
	var n := letters.size()
	var stagger := clampf(0.28 / maxf(1.0, n), 0.025, 0.06)
	var ending := life >= 0.0 and t > life
	var e := clampf((t - life) / 0.45, 0.0, 1.0) if ending else 0.0
	for i in n:
		var l := letters[i]
		var ti := t - i * stagger
		if ti < 0.0:
			continue
		if not l.visible:
			l.visible = true
			if blips and l.text != " " and i % 2 == 0:
				Sfx.play("letter", _shown)
			_shown += 1
		var p := clampf(ti / 0.42, 0.0, 1.0)
		var el := _elastic(p)
		var off := Vector2.ZERO
		var sc := Vector2.ONE
		var rot := twist[i] + sin(t * 11.0 + i * 1.7) * 0.16
		var alpha := 1.0
		match style:
			Style.DROP:
				off.y = -(1.0 - _bounce(p)) * 190.0
				# Squash on each landing.
				var sq := 1.0 + 0.35 * maxf(0.0, 1.0 - p * 2.5) * absf(sin(p * 18.0))
				sc = Vector2(sq, 1.0 / sq)
			Style.SPIN:
				sc = Vector2.ONE * el
				rot += (1.0 - p) * TAU * 1.5
			Style.SLAM:
				sc = Vector2.ONE * lerpf(4.5, 1.0, minf(1.0, el))
				alpha = minf(1.0, p * 3.0)
				rot += (1.0 - p) * (0.9 if i % 2 == 0 else -0.9)
			Style.WAVE:
				off.y = -sin(p * PI) * 70.0
				sc = Vector2.ONE * el
			Style.SCATTER:
				off = fly[i] * 0.7 * (1.0 - el)
				rot += (1.0 - p) * 4.0
		# Constant silliness: bob, wobble and a heartbeat pulse.
		off.y += sin(t * 9.0 + i * 0.9) * 4.0
		var pulse := 1.0 + 0.07 * maxf(0.0, sin(t * 7.0 - i * 0.6))
		sc *= pulse
		if ending:
			off += fly[i] * e + Vector2(0, 600.0 * e * e)
			rot += twist[i] * 25.0 * e
			sc *= 1.0 + e * 0.9
			alpha *= 1.0 - e
		l.position = homes[i] + off
		l.scale = sc
		l.rotation = rot
		l.modulate.a = alpha
		var col := base_color
		if rainbow:
			col = Color.from_hsv(fmod(_hue + i * 0.09 + t * 0.9, 1.0), 0.75, 1.0)
		elif i % 2 == 1:
			col = base_color.lightened(0.35)
		# Flash white as each letter lands.
		col = col.lerp(Color.WHITE, maxf(0.0, 1.0 - ti * 6.0))
		l.label_settings.font_color = col
	if ending and e >= 1.0:
		queue_free()


static func _elastic(p: float) -> float:
	if p <= 0.0:
		return 0.0
	if p >= 1.0:
		return 1.0
	return pow(2.0, -10.0 * p) * sin((p * 10.0 - 0.75) * TAU / 3.0) + 1.0


static func _bounce(p: float) -> float:
	var n1 := 7.5625
	var d1 := 2.75
	if p < 1.0 / d1:
		return n1 * p * p
	elif p < 2.0 / d1:
		p -= 1.5 / d1
		return n1 * p * p + 0.75
	elif p < 2.5 / d1:
		p -= 2.25 / d1
		return n1 * p * p + 0.9375
	p -= 2.625 / d1
	return n1 * p * p + 0.984375

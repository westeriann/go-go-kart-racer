class_name UI
extends RefCounted
## Front-end kit in the style of a 2001-2004 console racer: slanted plates with hard
## outlines and drop shadows, chunky italic display type with thick outlines, Tahoma for
## the small print, a bouncing cursor on the selection and segmented level bars.
## Colour roles: deep blue panels, white type, yellow = the cursor (whatever is selected),
## red = the screen's main action. The checkered tab on the selection is the signature.

# Panels
const DEEP := Color("060a24")
const BG := Color("0c1650")
const CARD := Color("142270")
const RAISED := Color("21389e")
const RIM := Color("6f8cff")
const OUTLINE := Color("050818")
const HAIRLINE := Color(0.44, 0.55, 1.0, 0.45)
# Type
const TEXT := Color("ffffff")
const TEXT_2 := Color("c3d0ff")
const MUTED := Color("8c9be0")
# Yellow marks the selection; red marks the main action.
const ACCENT := Color("ffd21f")
const ON_ACCENT := Color("0c1650")
const RED := Color("e8321e")
const POSITIVE := Color("5ee07a")
const NEGATIVE := Color("ff5a4a")
# Motion: panels swoosh in with a small overshoot, like the era's front ends.
const TRANS := Tween.TRANS_BACK
const FAST := 0.12
const ENTER := 0.28

static var _fonts := {}
static var mute_focus := false


## weight >= 600 is the display face (Arial Black, slanted like a racing livery);
## below that, Tahoma, the small-print face of every early-2000s PC front end.
static func font(weight := 400) -> Font:
	var key := 600 if weight >= 600 else weight
	if _fonts.has(key):
		return _fonts[key]
	var fv := FontVariation.new()
	if key >= 600:
		fv.base_font = Retro.font()
		fv.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.18, 1), Vector2.ZERO)
	else:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Tahoma", "Verdana", "Arial", "Sans-Serif"])
		sf.font_weight = 700 if key >= 500 else 400
		sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		sf.hinting = TextServer.HINTING_NORMAL
		fv.base_font = sf
	_fonts[key] = fv
	return fv


static func is_display(weight: int) -> bool:
	return weight >= 600


static func text(s: String, size := 15, color := TEXT, weight := 400, shadow := true) -> Label:
	var l := Label.new()
	l.text = s
	var ls := LabelSettings.new()
	ls.font = font(weight)
	ls.font_size = size
	ls.font_color = color
	if is_display(weight):
		ls.outline_size = maxi(4, int(size / 5.0))
		ls.outline_color = OUTLINE
	if shadow:
		ls.shadow_color = Color(0, 0, 0, 0.75)
		ls.shadow_size = 1
		ls.shadow_offset = Vector2(2, 2) if is_display(weight) else Vector2(1, 1)
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A chamfered box: cut corners, a bright rim and a hard drop shadow.
static func box(bg: Color, radius := 10, border := RIM, border_w := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 1
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.anti_aliasing = false
	return sb


static func _shadow(sb: StyleBoxFlat) -> StyleBoxFlat:
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(5, 5)
	return sb


## A tall panel for menus, pause and results.
static func card(padding := 20, radius := 12, alpha := 0.94) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := _shadow(box(Color(CARD, alpha), radius))
	sb.set_content_margin_all(padding)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A short slanted plate for HUD readouts and name cards.
static func plate(padding := 12, slant := 0.22, alpha := 0.9, bg := CARD) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := _shadow(box(Color(bg, alpha), 4))
	sb.skew = Vector2(slant, 0)
	sb.set_content_margin_all(padding)
	sb.content_margin_left = padding + 10
	sb.content_margin_right = padding + 10
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func vbox(gap := 4) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


static func hbox(gap := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


static func spacer(h := 8) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## A button glyph: white key with a hard outline, like the prompts in old console menus.
static func keycap(s: String) -> PanelContainer:
	var p := KeyCap.new()
	p.key = s
	var sb := box(TEXT, 5, OUTLINE, 2)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(2, 2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 0
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	var l := text(s, 12, OUTLINE, 500, false)
	p.label = l
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Arrow glyphs come from the display face, which draws them full size.
	if s in ["↑", "↓", "‹", "›", "←", "→"]:
		l.label_settings.font = font(600)
		l.label_settings.outline_size = 0
	p.add_child(l)
	p.custom_minimum_size = Vector2(22, 18)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A keycap whose label follows the device in use. Fixed ones (the How to play table) don't.
class KeyCap extends PanelContainer:
	var key := ""
	var label: Label
	var fixed := false

	func _process(_d: float) -> void:
		if fixed:
			return
		var want := GameInput.prompt(key)
		visible = want != ""
		if label.text != want and want != "":
			label.text = want
			label.label_settings.font = UI.font(600 if want in ["↑", "↓", "←", "→"] else 500)


## A row of [keycap] label pairs, for footers.
static func hints(pairs: Array) -> HBoxContainer:
	var row := hbox(16)
	for pr: Array in pairs:
		var h := hbox(6)
		for k: String in pr[0].split(" "):
			h.add_child(keycap(k))
		h.add_child(text(pr[1], 13, TEXT, 500))
		row.add_child(h)
	return row


## Focus without the select blip (screens grabbing focus on open).
static func focus(c: Variant) -> void:
	# Deferred calls can arrive after the screen was freed.
	if not is_instance_valid(c) or not (c is Control) or not c.is_inside_tree():
		return
	mute_focus = true
	c.grab_focus()
	mute_focus = false


## Panels swoosh in from the left with a little overshoot.
static func enter(c: Control, delay := 0.0) -> void:
	var x := c.position.x
	c.modulate.a = 0.0
	c.position.x = x - 48.0
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "modulate:a", 1.0, ENTER * 0.6).set_delay(delay)
	tw.tween_property(c, "position:x", x, ENTER).set_delay(delay).set_trans(TRANS).set_ease(Tween.EASE_OUT)
	Sfx.play("whoosh")


## The signature: a two-column checkered tab.
static func draw_checker(ci: CanvasItem, x: float, y0: float, y1: float, cell := 3.0) -> void:
	var rows := int((y1 - y0) / cell)
	for r in rows:
		for c in 2:
			var light := (r + c) % 2 == 0
			ci.draw_rect(Rect2(x + c * cell, y0 + r * cell, cell, cell), TEXT if light else OUTLINE)


## Vertically centred text. Display weights get the thick outline and hard shadow.
static func draw_text_v(ci: CanvasItem, s: String, x: float, h: float, size: int, col: Color,
		weight := 400, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outlined := true) -> void:
	var f := font(weight)
	var y := (h + f.get_ascent(size) - f.get_descent(size)) * 0.5
	var p := Vector2(x, y)
	if is_display(weight) and outlined:
		var o := maxi(4, int(size / 5.0))
		ci.draw_string_outline(f, p + Vector2(2, 2), s, align, width, size, o, Color(0, 0, 0, 0.75))
		ci.draw_string_outline(f, p, s, align, width, size, o, OUTLINE)
	ci.draw_string(f, p, s, align, width, size, col)


static func text_width(s: String, size: int, weight := 600) -> float:
	return font(weight).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## A slanted parallelogram with an outline, for plates drawn by hand.
static func draw_plate(ci: CanvasItem, r: Rect2, fill: Color, edge: Color, edge_w := 2.0, slant := 0.3) -> void:
	var s := r.size.y * slant
	var pts := PackedVector2Array([r.position + Vector2(s, 0), r.position + Vector2(r.size.x, 0),
		r.position + Vector2(r.size.x - s, r.size.y), r.position + Vector2(0, r.size.y)])
	var shadow := PackedVector2Array()
	for p in pts:
		shadow.append(p + Vector2(4, 4))
	ci.draw_colored_polygon(shadow, Color(0, 0, 0, 0.45))
	ci.draw_colored_polygon(pts, fill)
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, edge, edge_w)


static func draw_arrow(ci: CanvasItem, tip: Vector2, dir: float, s: float, col: Color, edge := OUTLINE) -> void:
	var pts := PackedVector2Array([tip, tip + Vector2(-dir * s, -s * 0.8), tip + Vector2(-dir * s, s * 0.8)])
	var big := PackedVector2Array([tip + Vector2(dir * 2.5, 0), tip + Vector2(-dir * (s + 2), -s * 0.8 - 3), tip + Vector2(-dir * (s + 2), s * 0.8 + 3)])
	ci.draw_colored_polygon(big, edge)
	ci.draw_colored_polygon(pts, col)


## A focusable menu row. Keyboard, gamepad and mouse all move the same selection.
## Plain rows emit `pressed`. Rows with `values` are options: left and right (or a click)
## step through them and emit `changed`. A primary row is the screen's one main action.
class Row extends Button:
	signal changed(index: int)
	var label := ""
	var detail := ""
	var values: Array = []
	var index := 0
	var primary := false
	var bar := false              # draw the value as a segmented level bar (volumes)
	var swatch := Color(0, 0, 0, 0)
	var wrap_values := true
	var _t := 0.0
	var _nudge := 0.0

	func _init(l := "", h := 36) -> void:
		label = l
		text = ""
		custom_minimum_size = Vector2(0, h)
		focus_mode = Control.FOCUS_ALL
		flat = true
		for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		set_process(false)
		mouse_entered.connect(func() -> void:
			if not disabled and is_visible_in_tree():
				grab_focus())
		focus_entered.connect(func() -> void:
			if not UI.mute_focus:
				Sfx.play("select")
			_t = 0.0
			set_process(true)
			queue_redraw())
		focus_exited.connect(func() -> void:
			set_process(false)
			queue_redraw())
		pressed.connect(_on_pressed)

	func _process(delta: float) -> void:
		_t += delta
		_nudge = maxf(0.0, _nudge - delta * 6.0)
		queue_redraw()

	func set_values(v: Array, i := 0) -> Row:
		values = v
		index = clampi(i, 0, v.size() - 1)
		queue_redraw()
		return self

	func value_text() -> String:
		return str(values[index]) if values.size() > 0 else detail

	func step(d: int) -> void:
		if values.is_empty():
			return
		var n := index + d
		if wrap_values:
			n = posmod(n, values.size())
		else:
			n = clampi(n, 0, values.size() - 1)
		if n == index:
			return
		index = n
		_nudge = signf(d)
		Sfx.play("select")
		queue_redraw()
		changed.emit(index)

	func _on_pressed() -> void:
		if values.size() > 0:
			step(1)
		else:
			Sfx.play("confirm")

	func _gui_input(event: InputEvent) -> void:
		if values.is_empty():
			return
		if event.is_action_pressed("ui_left"):
			step(-1)
			accept_event()
		elif event.is_action_pressed("ui_right"):
			step(1)
			accept_event()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			step(-1)
			accept_event()

	func _draw() -> void:
		var focused := has_focus()
		var h := size.y
		var r := Rect2(Vector2(0, 2), Vector2(size.x, h - 4))
		var fill := Color(UI.RAISED, 0.9)
		var edge := UI.OUTLINE
		var ink := UI.TEXT
		var val_ink := UI.ACCENT
		var outlined := true
		if primary:
			fill = UI.RED
		if focused:
			fill = UI.ACCENT
			ink = UI.ON_ACCENT
			val_ink = UI.ON_ACCENT
			outlined = false
		if disabled:
			fill = Color(UI.DEEP, 0.6)
			ink = UI.MUTED
		UI.draw_plate(self, r, fill, edge, 2.0, 0.28)
		if focused:
			# Inner white rim and the checkered tab.
			var s := r.size.y * 0.28
			UI.draw_checker(self, s * 0.5 + 8, r.position.y + 6, r.end.y - 6)
			# The cursor: a bouncing arrow pointing at the selection.
			var bob := absf(sin(_t * 7.0)) * 4.0
			UI.draw_arrow(self, Vector2(-6 - bob, h * 0.5), 1.0, 10.0, UI.TEXT)
		var size_px := 16 if primary else 14
		var lx := 30.0 if focused else 22.0
		if primary and not focused:
			lx = 22.0
		if swatch.a > 0.0:
			var sw := Rect2(lx, h * 0.5 - 6, 12, 12)
			draw_rect(sw.grow(2), UI.OUTLINE)
			draw_rect(sw, swatch)
			lx += 20.0
		var lab := label.to_upper()
		if primary:
			UI.draw_text_v(self, lab, 0, h, size_px, ink, 600, HORIZONTAL_ALIGNMENT_CENTER, size.x, outlined)
			return
		UI.draw_text_v(self, lab, lx, h, size_px, ink, 600, HORIZONTAL_ALIGNMENT_LEFT, -1, outlined)
		var v := value_text().to_upper()
		if v == "":
			return
		var right := size.x - 18.0 - h * 0.14
		var vw := UI.text_width(v, 14)
		var has_arrows := values.size() > 1
		if has_arrows:
			var off := _nudge * 3.0
			UI.draw_arrow(self, Vector2(right + 2 + maxf(off, 0.0), h * 0.5), 1.0, 7.0, val_ink, UI.OUTLINE if not focused else UI.ACCENT)
			right -= 14.0
		UI.draw_text_v(self, v, right - vw, h, 14, val_ink, 600, HORIZONTAL_ALIGNMENT_LEFT, -1, outlined)
		if has_arrows:
			var off := _nudge * 3.0
			UI.draw_arrow(self, Vector2(right - vw - 17 + minf(off, 0.0), h * 0.5), -1.0, 7.0, val_ink, UI.OUTLINE if not focused else UI.ACCENT)
		if bar and has_arrows:
			# Segmented level bar, one block per step.
			var segs := values.size() - 1
			var bx := size.x * 0.36
			var bw := right - vw - 34.0 - bx
			var gap := 2.0
			var sw := (bw - gap * (segs - 1)) / segs
			for i in segs:
				var on := i < index
				var br := Rect2(bx + i * (sw + gap), h * 0.5 - 6, sw, 12)
				draw_rect(br.grow(1), UI.OUTLINE)
				var c := (UI.ON_ACCENT if focused else UI.ACCENT) if on else Color(UI.DEEP, 0.7)
				draw_rect(br, c)


## Screen title: a yellow slanted tab with the title in the display face, then a caption.
static func header(title: String, caption := "") -> VBoxContainer:
	var v := vbox(8)
	var tab := PanelContainer.new()
	var sb := box(ACCENT, 3, OUTLINE, 2)
	sb.skew = Vector2(0.3, 0)
	sb.content_margin_left = 18
	sb.content_margin_right = 22
	sb.content_margin_top = 2
	sb.content_margin_bottom = 4
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(4, 4)
	tab.add_theme_stylebox_override("panel", sb)
	tab.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := text(title.to_upper(), 22, ON_ACCENT, 600, false)
	t.label_settings.outline_size = 0
	tab.add_child(t)
	v.add_child(tab)
	if caption != "":
		v.add_child(text(caption, 13, TEXT_2, 500))
	return v


static func section(s: String) -> Label:
	return text(s.to_upper(), 13, ACCENT, 600)


## A comic speech balloon that types its line out. Tail points down (at a face) or left
## (at a portrait).
class Balloon extends Control:
	const PAD := 12.0
	var line := ""
	var font_size := 18
	var max_w := 420.0
	var tail_left := false
	var tail_x := 0.4
	var _shown := 0.0
	var _box := Vector2.ZERO
	var _blip := 0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func say(s: String, cps := 45.0) -> void:
		line = s
		_shown = 0.0
		set_meta("cps", cps)
		var f := UI.font(600)
		var w := minf(UI.text_width(s, font_size) + PAD * 2.0 + 4.0, max_w)
		var ts := f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w - PAD * 2.0, font_size)
		_box = Vector2(w, ts.y + PAD * 2.0 - 2.0)
		size = _box
		visible = true
		pivot_offset = Vector2(14.0, _box.y * 0.5) if tail_left else Vector2(_box.x * tail_x, _box.y + 20.0)
		scale = Vector2.ONE * 0.4
		modulate.a = 1.0
		create_tween().tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		queue_redraw()

	func hide_now() -> void:
		visible = false

	func _process(delta: float) -> void:
		if not visible or _shown >= line.length():
			return
		_shown = minf(_shown + delta * float(get_meta("cps", 45.0)), line.length())
		queue_redraw()

	func _draw() -> void:
		if line == "":
			return
		var r := Rect2(Vector2.ZERO, _box)
		var tail: PackedVector2Array
		var inner: PackedVector2Array
		if tail_left:
			var cy := _box.y * 0.5
			tail = PackedVector2Array([Vector2(3, cy - 12), Vector2(-20, cy + 10), Vector2(3, cy + 6)])
			inner = PackedVector2Array([Vector2(5, cy - 8), Vector2(-14, cy + 7), Vector2(5, cy + 3)])
		else:
			var tx := _box.x * tail_x
			tail = PackedVector2Array([Vector2(tx - 13, _box.y - 3), Vector2(tx + 4, _box.y + 22), Vector2(tx + 13, _box.y - 3)])
			inner = PackedVector2Array([Vector2(tx - 8, _box.y - 5), Vector2(tx + 3, _box.y + 14), Vector2(tx + 8, _box.y - 5)])
		var shadow := tail.duplicate()
		for i in shadow.size():
			shadow[i] += Vector2(4, 4)
		draw_colored_polygon(shadow, Color(0, 0, 0, 0.45))
		var sh := UI.box(Color(0, 0, 0, 0.45), 16, Color(0, 0, 0, 0), 0)
		sh.corner_detail = 6
		draw_style_box(sh, Rect2(r.position + Vector2(4, 4), r.size))
		# Outline the tail, then the white body over it, then the tail's white inside.
		var fat := PackedVector2Array()
		var c := Vector2.ZERO
		for p in tail:
			c += p / 3.0
		for p in tail:
			fat.append(c + (p - c) * 1.3)
		draw_colored_polygon(fat, UI.OUTLINE)
		var body := UI.box(UI.TEXT, 16, UI.OUTLINE, 3)
		body.corner_detail = 6
		body.anti_aliasing = true
		draw_style_box(body, r)
		draw_colored_polygon(inner, UI.TEXT)
		var f := UI.font(600)
		var shown := line.substr(0, int(_shown))
		draw_multiline_string(f, Vector2(PAD, PAD + f.get_ascent(font_size) - 2.0), shown,
			HORIZONTAL_ALIGNMENT_LEFT, _box.x - PAD * 2.0, font_size, -1, UI.ON_ACCENT)

class_name UI
extends RefCounted
## Paddock UI kit. Quiet chrome so the racers and callouts carry the colour: one ink-tinted
## neutral ramp, one pit-board yellow accent, a DIN-style timing face, and a checkered tab
## that marks whatever is selected (the signature detail, used nowhere else).

# Ink ramp (dark)
const DEEP := Color("07080d")
const BG := Color("0b0d14")
const CARD := Color("11141c")
const RAISED := Color("1a1e28")
const HAIRLINE := Color(0.933, 0.941, 0.961, 0.08)
const TEXT := Color("eef0f5")
const TEXT_2 := Color("a3a9b8")
const MUTED := Color("7a8296")
# The one accent: pit-board yellow. Dark text on it.
const ACCENT := Color("ffc93c")
const ON_ACCENT := Color("11141c")
const POSITIVE := Color("4cc38a")
const NEGATIVE := Color("e5484d")
# One easing curve for all UI motion (ease-out quint ~ cubic-bezier(0.22, 1, 0.36, 1)).
const TRANS := Tween.TRANS_QUINT
const FAST := 0.15
const ENTER := 0.35

static var _fonts := {}
static var mute_focus := false


## The interface face: Bahnschrift (Windows' DIN), falling back to other condensed sans.
## Tabular figures on, so lap times and speeds do not jitter.
static func font(weight := 400) -> Font:
	if _fonts.has(weight):
		return _fonts[weight]
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Bahnschrift", "DIN Alternate", "Roboto Condensed", "Arial Narrow", "Segoe UI", "Sans-Serif"])
	sf.font_weight = weight
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var fv := FontVariation.new()
	fv.base_font = sf
	var ts := TextServerManager.get_primary_interface()
	fv.opentype_features = {ts.name_to_tag("tnum"): 1}
	fv.variation_opentype = {ts.name_to_tag("wght"): weight}
	_fonts[weight] = fv
	return fv


static func text(s: String, size := 15, color := TEXT, weight := 400) -> Label:
	var l := Label.new()
	l.text = s
	var ls := LabelSettings.new()
	ls.font = font(weight)
	ls.font_size = size
	ls.font_color = color
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func box(bg: Color, radius := 12, border := HAIRLINE, border_w := 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.anti_aliasing = true
	return sb


## A card: the raised panel everything sits on. Slightly translucent over the 3D scene.
static func card(padding := 20, radius := 16, alpha := 0.94) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := box(Color(CARD, alpha), radius)
	sb.set_content_margin_all(padding)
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


## A keycap for shortcuts: small raised key with a hairline.
static func keycap(s: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := box(RAISED, 4)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(text(s, 12, TEXT_2, 500))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A row of [keycap] label pairs, for footers.
static func hints(pairs: Array) -> HBoxContainer:
	var row := hbox(16)
	for pr: Array in pairs:
		var h := hbox(6)
		for k: String in pr[0].split(" "):
			h.add_child(keycap(k))
		h.add_child(text(pr[1], 13, MUTED))
		row.add_child(h)
	return row


## Focus without the select blip (screens grabbing focus on open).
static func focus(c: Control) -> void:
	if c == null or not c.is_inside_tree():
		return
	mute_focus = true
	c.grab_focus()
	mute_focus = false


## The one entrance: fade and rise 8 px.
static func enter(c: Control, delay := 0.0) -> void:
	var y := c.position.y
	c.modulate.a = 0.0
	c.position.y = y + 8.0
	var tw := c.create_tween().set_parallel().set_trans(TRANS).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, ENTER).set_delay(delay)
	tw.tween_property(c, "position:y", y, ENTER).set_delay(delay)


## The signature: a two-column checkered tab.
static func draw_checker(ci: CanvasItem, x: float, y0: float, y1: float, cell := 3.0) -> void:
	var rows := int((y1 - y0) / cell)
	for r in rows:
		for c in 2:
			var light := (r + c) % 2 == 0
			ci.draw_rect(Rect2(x + c * cell, y0 + r * cell, cell, cell), TEXT if light else DEEP)


static func draw_text_v(ci: CanvasItem, s: String, x: float, h: float, size: int, col: Color,
		weight := 400, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := font(weight)
	var y := (h + f.get_ascent(size) - f.get_descent(size)) * 0.5
	ci.draw_string(f, Vector2(x, y), s, align, width, size, col)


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
	var bar := false              # draw the value as a level bar (volumes)
	var swatch := Color(0, 0, 0, 0)
	var wrap_values := true

	func _init(l := "", h := 36) -> void:
		label = l
		text = ""
		custom_minimum_size = Vector2(0, h)
		focus_mode = Control.FOCUS_ALL
		flat = true
		for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		mouse_entered.connect(func() -> void:
			if not disabled and is_visible_in_tree():
				grab_focus())
		focus_entered.connect(func() -> void:
			if not UI.mute_focus:
				Sfx.play("select")
			queue_redraw())
		focus_exited.connect(queue_redraw)
		pressed.connect(_on_pressed)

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
		var r := Rect2(Vector2.ZERO, size)
		if primary:
			draw_style_box(UI.box(UI.ACCENT if not button_pressed else UI.ACCENT.darkened(0.1), 8, UI.ACCENT, 0), r)
			if focused:
				var ring := UI.box(Color(0, 0, 0, 0), 10, UI.TEXT, 2)
				ring.draw_center = false
				ring.set_expand_margin_all(3)
				draw_style_box(ring, r)
			UI.draw_text_v(self, label, 0, size.y, 16, UI.ON_ACCENT, 600, HORIZONTAL_ALIGNMENT_CENTER, size.x)
			return
		if focused:
			var sb := UI.box(UI.RAISED, 8)
			draw_style_box(sb, r)
			UI.draw_checker(self, 8, 8, size.y - 8)
		var col := UI.MUTED if disabled else (UI.TEXT if focused else UI.TEXT_2)
		var x := 24.0
		if swatch.a > 0.0:
			draw_rect(Rect2(x, size.y * 0.5 - 5, 10, 10), swatch)
			x += 18.0
		UI.draw_text_v(self, label, x, size.y, 15, col, 500 if focused else 400)
		var v := value_text()
		if v == "":
			return
		var right := size.x - 16.0
		if values.size() > 1:
			UI.draw_text_v(self, "›", right - 8, size.y, 16, UI.TEXT_2 if focused else UI.MUTED, 400)
			right -= 18.0
		var vw := 110.0
		UI.draw_text_v(self, v, right - vw, size.y, 15, UI.TEXT, 500, HORIZONTAL_ALIGNMENT_RIGHT, vw)
		if values.size() > 1:
			var tw := UI.font(500).get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			UI.draw_text_v(self, "‹", right - tw - 18, size.y, 16, UI.TEXT_2 if focused else UI.MUTED, 400)
		if bar and values.size() > 1:
			var frac := float(index) / float(values.size() - 1)
			var bx := size.x * 0.42
			var bw := right - tw_safe(v) - 36.0 - bx
			var by := size.y * 0.5 - 2.0
			draw_rect(Rect2(bx, by, bw, 4), UI.HAIRLINE * Color(1, 1, 1, 2.5))
			draw_rect(Rect2(bx, by, bw * frac, 4), UI.ACCENT if focused else UI.TEXT_2)

	func tw_safe(v: String) -> float:
		return UI.font(500).get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x


## A small title + muted caption pair used at the top of every screen.
static func header(title: String, caption := "") -> VBoxContainer:
	var v := vbox(4)
	v.add_child(text(title, 26, TEXT, 500))
	if caption != "":
		v.add_child(text(caption, 14, TEXT_2))
	return v


static func section(s: String) -> Label:
	return text(s, 13, MUTED, 500)

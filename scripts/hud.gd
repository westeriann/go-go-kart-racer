class_name Hud
extends CanvasLayer
## Race HUD on the fixed 854x480 canvas, in the style of a 2001-2004 console racer:
## a chrome speedometer, your item inside a racing tyre, your position in huge painted
## numerals, a comic speech balloon for your racer and the wacky callouts on top.

signal action(name: String)

## Callouts that get the full treatment: rainbow letters and the big sound.
const BIG_CALLOUTS := ["TURBO START!", "ULTRA DRIFT!", "TRICK! +NITRO", "HIT!", "WIPEOUT!", "BIG AIR!"]
## Things that happen all the time: at most one every few seconds.
const MINOR_CALLOUTS := ["NEAR MISS!", "SLIPSTREAM!", "BIG AIR!", "SLIPPERY!", "STICKY!"]
const M := 16.0   # screen margin

var race: Race
var root: Control
var popup_layer: Control
var lap_label: Label
var time_label: Label
var place_label: Label
var place_suffix: Label
var place_of: Label
var dial: Dial
var item_slot: TyreSlot
var item_icon: ItemIcon
var item_name: Label
var item_hint: HBoxContainer
var minimap: Minimap
var results: Control
var pause_layer: Control
var portrait_rig: DriverRig
var speech_balloon: UI.Balloon
var _intro_balloon: UI.Balloon
var _widgets: Array[Control] = []
var _intro_layer: Control
var _intro_card: Control
var _last_place := 0
var _roulette_t := 0.0
var _roulette_i := 0
var _last_popup := ""
var _last_popup_t := 0
var _speech_t := 0.0
var _center_word: WackyText
var _popup_words: Array[WackyText] = []
var lap_title: Label
var time_title: Label
var ink: InkBlots
var split := false
var speed_lines: SpeedLines
var _minor_free_at := 0


# ---------------------------------------------------------------- widgets

## Flat item icons drawn in code, in each item's colour.
class ItemIcon extends Control:
	var item := ""

	func show_item(k: String) -> void:
		item = k
		queue_redraw()

	func _draw() -> void:
		if item == "" or not Items.INFO.has(item):
			return
		var c: Color = Items.INFO[item][1]
		var m := size * 0.5
		match item:
			"soda":
				draw_rect(Rect2(m + Vector2(-10, -14), Vector2(20, 28)), c)
				draw_rect(Rect2(m + Vector2(-10, -4), Vector2(20, 8)), UI.TEXT)
				draw_rect(Rect2(m + Vector2(-8, -17), Vector2(16, 3)), UI.TEXT_2)
			"rocket", "rush":
				var body := PackedVector2Array([m + Vector2(-6, 10), m + Vector2(-6, -8), m + Vector2(0, -17),
					m + Vector2(6, -8), m + Vector2(6, 10)])
				draw_colored_polygon(body, c)
				draw_colored_polygon(PackedVector2Array([m + Vector2(-6, 2), m + Vector2(-12, 12), m + Vector2(-6, 10)]), c.darkened(0.3))
				draw_colored_polygon(PackedVector2Array([m + Vector2(6, 2), m + Vector2(12, 12), m + Vector2(6, 10)]), c.darkened(0.3))
				draw_circle(m + Vector2(0, -4), 3.0, UI.TEXT)
				if item == "rush":
					draw_colored_polygon(PackedVector2Array([m + Vector2(-5, 11), m + Vector2(0, 20), m + Vector2(5, 11)]), Color(1, 0.5, 0.15))
			"trap":
				draw_circle(m, 13.0, c)
				draw_circle(m + Vector2(-4, -5), 3.5, Color(1, 1, 1, 0.7))
			"shield":
				draw_circle(m, 14.0, Color(c, 0.25))
				draw_arc(m, 14.0, 0.0, TAU, 32, c, 2.5, true)
				draw_arc(m, 9.0, -2.4, -1.2, 12, Color(1, 1, 1, 0.7), 2.0, true)
			"comet":
				draw_colored_polygon(PackedVector2Array([m + Vector2(-16, 10), m + Vector2(2, -6), m + Vector2(6, 2)]), Color(c, 0.5))
				draw_circle(m + Vector2(4, -4), 10.0, c)
				for i in 3:
					var a := TAU * i / 3.0 - PI / 2
					draw_colored_polygon(PackedVector2Array([m + Vector2(4, -4) + Vector2(cos(a - 0.4), sin(a - 0.4)) * 9.0,
						m + Vector2(4, -4) + Vector2(cos(a), sin(a)) * 16.0, m + Vector2(4, -4) + Vector2(cos(a + 0.4), sin(a + 0.4)) * 9.0]), UI.TEXT)
				draw_circle(m + Vector2(1, -7), 3.0, Color(1, 1, 1, 0.8))
			"decoy":
				draw_rect(Rect2(m + Vector2(-13, -13), Vector2(26, 26)), c)
				draw_rect(Rect2(m + Vector2(-13, -13), Vector2(26, 26)), UI.OUTLINE, false, 2.0)
				draw_string(ThemeDB.fallback_font, m + Vector2(-6, 7), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UI.OUTLINE)
			"shrink":
				draw_circle(m + Vector2(-6, 4), 9.0, c)
				draw_circle(m + Vector2(9, 8), 4.5, c.lightened(0.3))
				draw_colored_polygon(PackedVector2Array([m + Vector2(2, -16), m + Vector2(-3, -4), m + Vector2(3, -5), m + Vector2(-2, 6), m + Vector2(9, -8), m + Vector2(3, -7)]), Color(1, 0.95, 0.4))
			"ink":
				draw_circle(m, 11.0, Color(0.12, 0.1, 0.18))
				for i in 6:
					var a := TAU * i / 6.0 + 0.3
					draw_circle(m + Vector2(cos(a), sin(a)) * 13.0, 3.5 + (i % 2) * 1.5, Color(0.12, 0.1, 0.18))
				draw_circle(m + Vector2(-4, -4), 3.0, Color(1, 1, 1, 0.35))


## The item slot: a racing tyre. It spins while the item is being drawn and glows
## when there is something to use.
class TyreSlot extends Control:
	var spinning := false
	var full := false
	var _spin := 0.0
	var _pop := 0.0
	var _was_full := false

	func _process(delta: float) -> void:
		if spinning:
			_spin += delta * 16.0
		if full and not _was_full:
			_pop = 1.0
		_was_full = full
		_pop = move_toward(_pop, 0.0, delta * 4.0)
		queue_redraw()

	func _draw() -> void:
		var item := get_canvas_item()
		var c := size * 0.5
		var r := size.x * 0.5 - 2.0 + _pop * 5.0
		RenderingServer.canvas_item_add_circle(item, c + Vector2(4, 4), r, Color(0, 0, 0, 0.42))
		Metal.tyre(item, c, r, _spin, false)
		Metal.disc(item, c, r * 0.76, Metal.YELLOW if full else Metal.GLASS, 3.0)
		if full:
			RenderingServer.canvas_item_add_circle(item, c, r * 0.76 - 8.0, Color(0.05, 0.09, 0.32))


class Porthole extends Control:
	var tint := Color.WHITE

	func _draw() -> void:
		Metal.disc(get_canvas_item(), size * 0.5, size.x * 0.5, [[0.0, tint.lightened(0.45)], [1.0, tint.darkened(0.45)]], 3.0)


class Minimap extends Control:
	var race: Race
	var pts := PackedVector2Array()
	## Shortcut lanes, drawn dashed.
	var lanes: Array[PackedVector2Array] = []
	var _scale := 1.0
	var _offset := Vector2.ZERO
	var _min := Vector2.ZERO

	func setup(r: Race) -> void:
		race = r
		var src := r.track.minimap_points
		var mn := Vector2(INF, INF)
		var mx := Vector2(-INF, -INF)
		for p in src:
			mn = mn.min(p)
			mx = mx.max(p)
		var span := mx - mn
		_scale = minf((size.x - 16.0) / span.x, (size.y - 16.0) / span.y)
		_min = mn
		_offset = (size - span * _scale) * 0.5
		for p in src:
			pts.append(_map2(p))
		for s: Dictionary in r.track.shortcuts:
			var line := PackedVector2Array()
			for f: Array in Shortcuts.frames(s["curve"], 6.0):
				var q: Vector3 = f[0]
				line.append(_map2(Vector2(q.x, q.z)))
			lanes.append(line)

	func _map2(p: Vector2) -> Vector2:
		return (p - _min) * _scale + _offset

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		draw_polyline(pts, Color(UI.DEEP, 0.6), 7.0, true)
		draw_polyline(pts, Color(UI.TEXT_2, 0.9), 2.5, true)
		for line in lanes:
			for i in range(0, line.size() - 1, 2):
				draw_line(line[i], line[i + 1], Color(UI.ACCENT, 0.85), 2.0, true)
		for k in race.karts:
			if k == race.player:
				continue
			var p := _map2(Vector2(k.global_position.x, k.global_position.z))
			draw_circle(p, 4.5, UI.DEEP)
			draw_circle(p, 3.5, k.color)
		var pp := _map2(Vector2(race.player.global_position.x, race.player.global_position.z))
		draw_circle(pp, 7.0, UI.DEEP)
		draw_circle(pp, 5.5, UI.ACCENT)


# ---------------------------------------------------------------- build

func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	speed_lines = SpeedLines.new()
	speed_lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	speed_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(speed_lines)
	_build_lap_card()
	_build_place_card()
	_build_item_slot()
	_build_speed_card()
	_build_portrait()
	minimap = Minimap.new()
	minimap.size = Vector2(150, 150)
	minimap.position = Vector2(854 - M - 150, 480 - M - 150)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(minimap)
	minimap.setup(race)
	_widgets.append(minimap)
	ink = InkBlots.new()
	ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ink)
	popup_layer = Control.new()
	popup_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(popup_layer)
	if race and race.mode == "battle":
		lap_title.text = "HITS"
		time_title.text = "LEFT"


func _hud_card() -> PanelContainer:
	var c := UI.plate(8)
	root.add_child(c)
	_widgets.append(c)
	return c


func _build_lap_card() -> void:
	var c := _hud_card()
	c.position = Vector2(M, M)
	var h := UI.hbox(20)
	c.add_child(h)
	var a := UI.vbox(0)
	lap_title = UI.text("LAP", 12, UI.ACCENT, 600)
	a.add_child(lap_title)
	lap_label = UI.text("1/3", 26, UI.TEXT, 600)
	a.add_child(lap_label)
	h.add_child(a)
	var b := UI.vbox(0)
	time_title = UI.text("TIME", 12, UI.ACCENT, 600)
	b.add_child(time_title)
	time_label = UI.text("0:00.00", 22, UI.TEXT, 600)
	time_label.custom_minimum_size.x = 118
	b.add_child(time_label)
	h.add_child(b)


func _build_place_card() -> void:
	# No plate: the numeral is big enough to stand on its own.
	var h := UI.hbox(2)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(h)
	_widgets.append(h)
	h.resized.connect(func() -> void: h.position = Vector2(854 - M - h.size.x, 2))
	place_label = UI.text("1", 78, UI.ACCENT, 600)
	h.add_child(place_label)
	var v := UI.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	place_suffix = UI.text("ST", 30, UI.ACCENT, 600)
	place_of = UI.text("of 8", 14, UI.TEXT, 600)
	v.add_child(place_suffix)
	v.add_child(place_of)
	h.add_child(v)


func _build_item_slot() -> void:
	item_slot = TyreSlot.new()
	item_slot.size = Vector2(84, 84)
	item_slot.position = Vector2(427 - 42, 8)
	item_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(item_slot)
	_widgets.append(item_slot)
	item_icon = ItemIcon.new()
	item_icon.size = Vector2(84, 84)
	item_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_slot.add_child(item_icon)
	item_hint = UI.hbox(6)
	item_hint.position = Vector2(427 - 80, 94)
	item_hint.custom_minimum_size.x = 160
	item_hint.alignment = BoxContainer.ALIGNMENT_CENTER
	item_name = UI.text("", 14, UI.TEXT, 600)
	item_hint.add_child(item_name)
	item_hint.add_child(UI.keycap("item"))
	item_hint.visible = false
	root.add_child(item_hint)
	_widgets.append(item_hint)


func _build_speed_card() -> void:
	dial = Dial.new()
	dial.size = Vector2(132, 132)
	dial.position = Vector2(M - 4, 480 - 8 - 132)
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dial)
	_widgets.append(dial)
	var nl := UI.hbox(6)
	nl.position = Vector2(M + 132, 480 - 34)
	nl.add_child(UI.text("NITRO", 14, UI.ACCENT, 600))
	nl.add_child(UI.keycap("nitro"))
	root.add_child(nl)
	_widgets.append(nl)


## Your racer's face, rendered live in a tiny 3D stage of its own.
func _build_portrait() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(128, 128)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var stage := Node3D.new()
	stage.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vp.add_child(stage)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.72, 0.85)
	env.ambient_light_energy = 0.8
	var we := WorldEnvironment.new()
	we.environment = env
	stage.add_child(we)
	portrait_rig = DriverRig.new(race.player.racer)
	stage.add_child(portrait_rig)
	var cam := Camera3D.new()
	cam.fov = 34.0
	stage.add_child(cam)
	cam.look_at_from_position(Vector3(0.35, 1.25, -2.3), Vector3(0, 1.05, 0), Vector3.UP)
	cam.current = true
	var sun := DirectionalLight3D.new()
	stage.add_child(sun)
	sun.look_at_from_position(Vector3(1.5, 2.5, -2.5), Vector3(0, 1, 0), Vector3.UP)
	# A round porthole with a rim in your kart's colour.
	var frame := Porthole.new()
	frame.tint = race.player.color
	frame.size = Vector2(80, 80)
	frame.position = Vector2(M + 20, 480 - 8 - 132 - 78)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	_widgets.append(frame)
	var tr := TextureRect.new()
	tr.texture = vp.get_texture()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.size = Vector2(68, 68)
	tr.position = Vector2(6, 6)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var round_mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment() {\n\tCOLOR = texture(TEXTURE, UV);\n\tCOLOR.a *= step(distance(UV, vec2(0.5)), 0.485);\n}"
	round_mat.shader = sh
	tr.material = round_mat
	frame.add_child(tr)
	# Speech: what your racer just said, in a comic balloon pointing at the portrait.
	speech_balloon = UI.Balloon.new()
	speech_balloon.tail_left = true
	speech_balloon.font_size = 14
	speech_balloon.max_w = 300.0
	speech_balloon.position = Vector2(frame.position.x + 80 + 20, frame.position.y + 14)
	root.add_child(speech_balloon)


# ---------------------------------------------------------------- per frame

static func ordinal_suffix(n: int) -> String:
	if n % 100 in [11, 12, 13]:
		return "th"
	match n % 10:
		1: return "st"
		2: return "nd"
		3: return "rd"
	return "th"


static func ordinal(n: int) -> String:
	return "%d%s" % [n, ordinal_suffix(n)]


static func fmt_time(t: float) -> String:
	var m := int(t / 60.0)
	var s := fmod(t, 60.0)
	return "%d:%05.2f" % [m, s]


func _process(delta: float) -> void:
	if race == null or race.player == null:
		return
	var p := race.player
	if portrait_rig and p.rig:
		portrait_rig.mirror(p.rig)
		# Glances stay small here, or the frame shows the back of the head.
		portrait_rig.look_yaw = clampf(portrait_rig.look_yaw, -0.4, 0.4)
		portrait_rig.steer *= 0.5
		portrait_rig.animate(delta)
	if _speech_t > 0.0:
		_speech_t -= delta
		if _speech_t <= 0.0:
			speech_balloon.hide_now()
	if race.mode == "battle":
		lap_label.text = str(p.score)
		time_label.text = fmt_time(race.battle_left)
	else:
		lap_label.text = "%d/%d" % [clampi(p.raw_lap, 1, race.laps), race.laps]
		time_label.text = fmt_time(race.race_time)
	if not split:
		ink.strength = clampf(p.ink_time / 1.2, 0.0, 1.0)
		speed_lines.strength = move_toward(speed_lines.strength, 1.0 if p.boost_time > 0.0 and race.state == "racing" else 0.0, delta * 5.0)
	if p.place != _last_place:
		_last_place = p.place
		place_label.text = str(p.place)
		place_suffix.text = ordinal_suffix(p.place).to_upper()
		# A changed number gets a short pop; nothing loops.
		place_label.pivot_offset = place_label.size * 0.5
		place_label.scale = Vector2.ONE * 1.18
		create_tween().tween_property(place_label, "scale", Vector2.ONE, 0.2).set_trans(UI.TRANS).set_ease(Tween.EASE_OUT)
	place_of.text = "of %d" % race.karts.size()
	dial.speed = absf(p.speed) / (p.max_speed * 1.4)
	dial.figure = str(Settings.speed_readout(p.speed))
	dial.unit = Settings.speed_unit()
	dial.nitro = p.nitro / 100.0
	dial.nitro_on = p.nitro_active
	dial.drift = 0.0
	if p.drifting:
		var tier := -1
		for i in Kart.DRIFT_TIERS.size():
			if p.drift_charge >= Kart.DRIFT_TIERS[i]:
				tier = i
		dial.drift = clampf(p.drift_charge / Kart.DRIFT_TIERS[2], 0.0, 1.0)
		dial.drift_color = Kart.TIER_COLORS[tier] if tier >= 0 else UI.TEXT_2
	item_slot.spinning = p.item_roll > 0.0
	item_slot.full = p.item != "" and p.item_roll <= 0.0
	if p.item_roll > 0.0:
		item_hint.visible = false
	elif p.item != "":
		if item_icon.item != p.item:
			item_icon.show_item(p.item)
		item_name.text = String(Items.INFO[p.item][0])
		item_hint.visible = true
	else:
		if item_icon.item != "":
			item_icon.show_item("")
		item_hint.visible = false


func roulette_tick(delta: float) -> void:
	_roulette_t += delta
	if _roulette_t > 0.07:
		_roulette_t = 0.0
		_roulette_i = (_roulette_i + 1) % Items.INFO.size()
		item_icon.show_item(Items.INFO.keys()[_roulette_i])
		Sfx.play("roulette")


func speech(text: String, _c: Color) -> void:
	speech_balloon.say(text, 60.0)
	_speech_t = 2.2


# ---------------------------------------------------------------- callouts (the loud part)

## A wacky word anywhere on the HUD. life < 0 keeps it until it is exploded.
func wacky(text: String, c: Color, font_size: int, center: Vector2, life := 1.1,
		style := -1, rainbow := false) -> WackyText:
	var w := WackyText.new()
	popup_layer.add_child(w)
	return w.setup(text, c, font_size, center, life, style, rainbow)


func show_center(text: String, c: Color) -> void:
	if is_instance_valid(_center_word):
		_center_word.queue_free()
	var style := WackyText.Style.SLAM
	var rainbow := false
	var size := 84
	match text:
		"GO!":
			style = WackyText.Style.DROP
			rainbow = true
			size = 104
		"FINISH!":
			style = WackyText.Style.SCATTER
			rainbow = true
		"FINAL LAP!":
			style = WackyText.Style.WAVE
			size = 70
		_:
			if text.begins_with("LAP"):
				style = WackyText.Style.SPIN
	_center_word = wacky(text, c, size, Vector2(427, 172), 0.85, style, rainbow)
	_center_word.blips = text.length() > 2


func popup(text: String, c: Color) -> void:
	# Several karts can trigger the same callout on one frame: show it once.
	var now := Time.get_ticks_msec()
	if text == _last_popup and now - _last_popup_t < 700:
		return
	var big := text in BIG_CALLOUTS
	# Everyday callouts wait their turn; the ones you earned always show.
	if text in MINOR_CALLOUTS and now < _minor_free_at:
		return
	_minor_free_at = now + 2600
	_last_popup = text
	_last_popup_t = now
	# One word at a time: the last one blows apart to make room.
	for old in _popup_words:
		if is_instance_valid(old):
			old.explode()
	_popup_words.clear()
	# In the sky above the horizon, so the kart and the road ahead stay clear. While a
	# big centre word is up, the callout tucks in below it.
	var y := 156.0
	if is_instance_valid(_center_word):
		y = 236.0
	var w := wacky(text, c, 42 if big else 28, Vector2(427 + randf_range(-20, 20), y), 1.05 if big else 0.85, -1, big)
	w.drift = Vector2(0, -10)
	_popup_words.append(w)
	var variant := absi(text.hash()) % 20
	Sfx.play("callout_big" if big else "callout", variant)


# ---------------------------------------------------------------- intro cutscene cards

## Split-screen: the shared HUD keeps only pause and results; SplitHud does the rest.
func set_split(on: bool) -> void:
	split = on
	_hide_widgets(on)


func _hide_widgets(hide: bool) -> void:
	for w in _widgets:
		w.visible = not hide and not split
	if hide:
		speech_balloon.hide_now()


func begin_intro() -> void:
	_hide_widgets(true)
	_intro_layer = Control.new()
	_intro_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_intro_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_intro_layer)
	var skip := UI.hints([["Enter", "Skip"]])
	skip.position = Vector2(854 - 24 - 84, 480 - 24 - 20)
	_intro_layer.add_child(skip)
	_intro_balloon = UI.Balloon.new()
	_intro_balloon.font_size = 22
	_intro_balloon.max_w = 560.0
	_intro_balloon.tail_x = 0.5
	_intro_layer.add_child(_intro_balloon)


func end_intro() -> void:
	if _intro_layer:
		_intro_layer.queue_free()
		_intro_layer = null
		_intro_balloon = null
	_hide_widgets(false)


func _swap_intro_card(c: Control) -> void:
	if _intro_card and is_instance_valid(_intro_card):
		_intro_card.queue_free()
	_intro_card = c
	_intro_layer.add_child(c)
	UI.enter(c)


func intro_title(title: String, caption: String) -> void:
	if _intro_layer == null:
		return
	var c := UI.plate(14)
	c.position = Vector2(24, 480 - 24 - 92)
	var v := UI.vbox(2)
	c.add_child(v)
	v.add_child(UI.text(title.to_upper(), 34, UI.ACCENT, 600))
	v.add_child(UI.text(caption, 14, UI.TEXT, 500))
	_swap_intro_card(c)


## Lower third for one racer: colour stripe, name and number, their line, who they are.
func intro_card(name: String, quote: String, caption: String, color: Color, number: int) -> void:
	if _intro_layer == null:
		return
	# TV-style lower third: racer-colour flash, name, number and who they are.
	var c := UI.plate(10)
	c.position = Vector2(24, 480 - 24 - 72)
	var h := UI.hbox(12)
	c.add_child(h)
	var stripe := ColorRect.new()
	stripe.color = color
	stripe.custom_minimum_size = Vector2(10, 0)
	h.add_child(stripe)
	var v := UI.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := UI.hbox(10)
	top.add_child(UI.text(name.to_upper(), 26, UI.TEXT, 600))
	if number > 0:
		var n := UI.text("#%02d" % number, 18, UI.ACCENT, 600)
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(n)
	v.add_child(top)
	v.add_child(UI.text(caption, 13, UI.TEXT_2, 500))
	h.add_child(v)
	_swap_intro_card(c)
	# Their catchphrase, typed out in a big balloon above their head.
	if _intro_balloon:
		_intro_balloon.say(quote, 38.0)
		var b := _intro_balloon.size
		_intro_balloon.position = Vector2(427.0 - b.x * 0.5, maxf(16.0, 104.0 - b.y))


# ---------------------------------------------------------------- pause

func set_paused(p: bool) -> void:
	if p:
		pause_layer = Control.new()
		pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(pause_layer)
		var dim := ColorRect.new()
		dim.color = Color(UI.DEEP, 0.6)
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pause_layer.add_child(dim)
		_show_pause_card()
	elif pause_layer:
		pause_layer.queue_free()
		pause_layer = null


func _show_pause_card(focus_settings := false) -> void:
	var card := UI.card(20)
	card.custom_minimum_size.x = 300
	card.position = Vector2(427 - 150 - 20, 112)
	pause_layer.add_child(card)
	var v := UI.vbox(4)
	card.add_child(v)
	var td: Dictionary = race.td
	v.add_child(UI.header("Paused", "%s  ·  lap %d of %d" % [td["name"], clampi(race.player.raw_lap, 1, race.laps), race.laps]))
	v.add_child(UI.spacer(12))
	var resume := UI.Row.new("Resume", 40)
	resume.primary = true
	resume.pressed.connect(func() -> void: action.emit("resume"))
	v.add_child(resume)
	v.add_child(UI.spacer(4))
	var restart := UI.Row.new("Restart race", 36)
	restart.pressed.connect(func() -> void: action.emit("restart"))
	v.add_child(restart)
	var settings := UI.Row.new("Settings", 36)
	settings.pressed.connect(func() -> void:
		card.queue_free()
		var panel := SettingsPanel.new()
		panel.position = Vector2(427 - 308, 40)
		pause_layer.add_child(panel)
		panel.closed.connect(func() -> void:
			panel.queue_free()
			_show_pause_card(true)))
	v.add_child(settings)
	var quit := UI.Row.new("Quit to menu", 36)
	quit.pressed.connect(func() -> void: action.emit("menu"))
	v.add_child(quit)
	UI.enter(card)
	UI.focus.call_deferred(settings if focus_settings else resume)


# ---------------------------------------------------------------- podium and results

## Hide the racing HUD for the podium ceremony; callouts stay.
func enter_podium() -> void:
	for ch in root.get_children():
		if ch != popup_layer:
			ch.visible = false
	for w in _popup_words:
		if is_instance_valid(w):
			w.queue_free()
	_popup_words.clear()


## Results board for the right side of the podium shot: gaps to the winner, your row raised.
## Battles list hits; cup races list points and the running total.
func show_results(rows: Array) -> void:
	const W := 300.0
	var card := UI.card(20)
	card.custom_minimum_size.x = W
	card.position = Vector2(854 - M - W, M)
	root.add_child(card)
	results = card
	var v := UI.vbox(0)
	card.add_child(v)
	var td: Dictionary = race.td
	var gp := race.mode == "gp"
	var final: bool = gp and bool(race.opts.get("gp_final", false))
	var title := "Results"
	var sub := "%s  ·  %d %s" % [td["name"], race.laps, "lap" if race.laps == 1 else "laps"]
	if race.mode == "battle":
		sub = "%s  ·  2 minutes" % td["name"]
	elif gp:
		title = "Final standings" if final else "Standings"
		sub = "%s  ·  race %d of %d" % [race.opts.get("cup_name", ""), int(race.opts.get("gp_race", 1)), int(race.opts.get("gp_races", 1))]
	v.add_child(UI.header(title, sub))
	v.add_child(UI.spacer(12))
	var lead: float = rows[0]["time"] if rows.size() > 0 else 0.0
	for i in rows.size():
		var r: Dictionary = rows[i]
		var row := PanelContainer.new()
		var you: bool = r["player"]
		var sb: StyleBox = StyleBoxEmpty.new()
		if you:
			var cap := Metal.new()
			cap.radius = 99.0
			cap.fill = Metal.YELLOW
			cap.rim = 0.0
			cap.bolts = false
			sb = cap
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		row.add_theme_stylebox_override("panel", sb)
		row.custom_minimum_size.y = 28
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var h := UI.hbox(10)
		row.add_child(h)
		var ink_c := UI.ON_ACCENT if you else UI.TEXT
		var pl := UI.text(str(i + 1 if gp else r["place"]), 15, UI.ACCENT if not you else ink_c, 600, not you)
		pl.label_settings.outline_size = 0 if you else pl.label_settings.outline_size
		pl.custom_minimum_size.x = 18
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(pl)
		var dot := Panel.new()
		dot.add_theme_stylebox_override("panel", UI.box(r["color"], 4, Color(0, 0, 0, 0), 0))
		dot.custom_minimum_size = Vector2(8, 8)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(dot)
		var nm := UI.text(r["short"], 14, ink_c, 500, not you)
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(nm)
		if you:
			var tag := UI.text("YOU" if race.humans.size() < 2 else "P%d" % (race.humans.find(_kart_for(r)) + 1), 11, ink_c, 500, false)
			tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(tag)
		var fill := Control.new()
		fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(fill)
		var figure := ""
		if r.has("score"):
			figure = "%d %s" % [r["score"], "hit" if int(r["score"]) == 1 else "hits"]
		elif r.has("points"):
			var gained := UI.text("+%d" % r["points"], 12, ink_c if you else UI.TEXT_2, 500, false)
			gained.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(gained)
			figure = "%d pts" % r["total"]
		else:
			var t: float = r["time"]
			figure = fmt_time(t) if r["place"] == 1 else "+%.2f" % (t - lead)
		var tm := UI.text(figure, 14, ink_c, 500, not you)
		tm.custom_minimum_size.x = 56 if r.has("points") else 0
		tm.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(tm)
		v.add_child(row)
	v.add_child(UI.spacer(16))
	var first: UI.Row
	if gp:
		first = UI.Row.new("See trophy" if final else "Next race", 40)
		first.primary = true
		first.pressed.connect(func() -> void: action.emit("continue"))
		v.add_child(first)
		v.add_child(UI.spacer(4))
		var quit := UI.Row.new("Quit cup", 36)
		quit.pressed.connect(func() -> void: action.emit("menu"))
		v.add_child(quit)
	else:
		first = UI.Row.new("Race again" if race.mode != "battle" else "Battle again", 40)
		first.primary = true
		first.pressed.connect(func() -> void: action.emit("restart"))
		v.add_child(first)
		v.add_child(UI.spacer(4))
		var pair := UI.hbox(4)
		v.add_child(pair)
		if race.mode == "race":
			var nxt := UI.Row.new("Next track", 36)
			nxt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nxt.pressed.connect(func() -> void: action.emit("next"))
			pair.add_child(nxt)
		var menu := UI.Row.new("Main menu", 36)
		menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		menu.pressed.connect(func() -> void: action.emit("menu"))
		pair.add_child(menu)
	UI.enter(card)
	UI.focus.call_deferred(first)


func _kart_for(r: Dictionary) -> Kart:
	for k in race.karts:
		if int(race.kart_ri[k]) == int(r["ri"]):
			return k
	return null


## Time trial board: each lap, the total and how it compares with the record.
func show_tt_results(lap_times: Array, total: float, old_best: float, record: bool) -> void:
	_hide_widgets(true)
	const W := 300.0
	var card := UI.card(20)
	card.custom_minimum_size.x = W
	card.position = Vector2(427 - W * 0.5 - 20, 60)
	root.add_child(card)
	results = card
	var v := UI.vbox(0)
	card.add_child(v)
	var td: Dictionary = race.td
	v.add_child(UI.header("Time trial", "%s%s" % [td["name"], "  ·  mirror" if race.mirror else ""]))
	v.add_child(UI.spacer(12))
	var best_lap := INF
	for t: float in lap_times:
		best_lap = minf(best_lap, t)
	for i in lap_times.size():
		var h := UI.hbox(10)
		h.add_child(UI.text("Lap %d" % (i + 1), 14, UI.TEXT_2, 500, false))
		var fill := Control.new()
		fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(fill)
		var t: float = lap_times[i]
		h.add_child(UI.text(fmt_time(t), 14, UI.ACCENT if t == best_lap else UI.TEXT, 500, false))
		v.add_child(h)
	v.add_child(UI.spacer(8))
	var tot := UI.hbox(10)
	tot.add_child(UI.text("TOTAL", 16, UI.ACCENT, 600))
	var f2 := Control.new()
	f2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tot.add_child(f2)
	tot.add_child(UI.text(fmt_time(total), 22, UI.TEXT, 600))
	v.add_child(tot)
	var note := "First run on this track" if old_best == INF else ("%.2f faster than your record" % (old_best - total) if record else "+%.2f behind your record" % (total - old_best))
	v.add_child(UI.text(note, 12, UI.TEXT_2, 500, false))
	v.add_child(UI.spacer(16))
	var again := UI.Row.new("Race the ghost", 40)
	again.primary = true
	again.pressed.connect(func() -> void: action.emit("restart"))
	v.add_child(again)
	v.add_child(UI.spacer(4))
	var menu := UI.Row.new("Main menu", 36)
	menu.pressed.connect(func() -> void: action.emit("menu"))
	v.add_child(menu)
	UI.enter(card)
	UI.focus.call_deferred(again)
	if record:
		wacky("NEW RECORD!", Color(1, 0.85, 0.2), 46, Vector2(427, 40), 2.6, WackyText.Style.SLAM, true)


## Ink Splat: dark blots that cover part of the screen and drip away.
class InkBlots extends Control:
	var strength := 0.0:
		set(v):
			if absf(v - strength) > 0.01 or (v == 0.0 and strength != 0.0):
				strength = v
				queue_redraw()
	const SPOTS := [[0.3, 0.42, 92.0], [0.62, 0.35, 70.0], [0.5, 0.62, 110.0], [0.2, 0.7, 60.0], [0.8, 0.6, 80.0]]

	func _draw() -> void:
		if strength <= 0.0:
			return
		# Splats: a lumpy outline with spikes, drips that run as it fades, and loose drops.
		var c := Color(0.07, 0.05, 0.13, 0.94)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var run := 1.0 - strength
		for s: Array in SPOTS:
			var p := Vector2(size.x * float(s[0]), size.y * float(s[1]) + run * 34.0)
			var r: float = float(s[2]) * sqrt(strength) * minf(1.0, size.y / 480.0)
			var edge := PackedVector2Array()
			for i in 30:
				var a := TAU * i / 30.0
				var spike := rng.randf_range(1.15, 1.5) if i % 4 == 0 else rng.randf_range(0.78, 0.92)
				edge.append(p + Vector2(cos(a), sin(a)) * r * spike)
			draw_colored_polygon(edge, c)
			for i in 4:
				var x := r * rng.randf_range(-0.6, 0.6)
				var l := r * (rng.randf_range(0.5, 1.0) + run * 1.6)
				var w := r * rng.randf_range(0.05, 0.1)
				draw_colored_polygon(PackedVector2Array([p + Vector2(x - w * 1.6, r * 0.5), p + Vector2(x + w * 1.6, r * 0.5), p + Vector2(x + w, r * 0.5 + l), p + Vector2(x - w, r * 0.5 + l)]), c)
				draw_circle(p + Vector2(x, r * 0.5 + l), w * 1.5, c)
			for i in 6:
				var a := rng.randf() * TAU
				draw_circle(p + Vector2(cos(a), sin(a)) * r * rng.randf_range(1.5, 2.1), r * rng.randf_range(0.04, 0.12), c)
			# A wet highlight.
			draw_arc(p, r * 0.6, 3.5, 4.4, 8, Color(1, 1, 1, 0.22 * strength), r * 0.07)

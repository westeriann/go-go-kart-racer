class_name Hud
extends CanvasLayer
## Chunky outlined HUD laid out on the fixed 854x480 canvas.

var race: Race
var root: Control
var lap_label: Label
var time_label: Label
var place_label: Label
var place_of: Label
var speed_label: Label
var nitro_fill: ColorRect
var nitro_text: Label
var item_frame: Panel
var item_name: Label
var item_icon: ColorRect
var center_label: Label
var popup_layer: Control
var minimap: Minimap
var results: Control
var pause_panel: Control
var drift_bar: ColorRect
var _last_place := 0
var _roulette_t := 0.0
var _roulette_i := 0
var _popup_y := 0
var _last_popup := ""
var _last_popup_t := 0
var portrait_rig: DriverRig
var speech_panel: Panel
var speech_label: Label
var _speech_t := 0.0
var _center_word: WackyText
var _popup_words: Array[WackyText] = []

## Callouts that get the full treatment: rainbow letters and the big sound.
const BIG_CALLOUTS := ["TURBO START!", "ULTRA DRIFT!", "TRICK! +NITRO", "HIT!", "WIPEOUT!", "BIG AIR!"]

class Minimap extends Control:
	var race: Race
	var pts := PackedVector2Array()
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

	func _map2(p: Vector2) -> Vector2:
		return (p - _min) * _scale + _offset

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		draw_polyline(pts, Color(0, 0, 0, 0.55), 8.0, true)
		draw_polyline(pts, Color(1, 1, 1, 0.85), 4.0, true)
		for k in race.karts:
			if k == race.player:
				continue
			draw_circle(_map2(Vector2(k.global_position.x, k.global_position.z)), 4.0, k.color)
		var pp := _map2(Vector2(race.player.global_position.x, race.player.global_position.z))
		draw_circle(pp, 6.5, Color(0.05, 0.05, 0.2))
		draw_circle(pp, 5.0, race.player.color)


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.size = Vector2(854, 480)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	lap_label = _place(Retro.label("LAP 1/3", 30, Color.WHITE), Vector2(18, 8))
	time_label = _place(Retro.label("0:00.00", 18, Color(1, 0.95, 0.6), 6), Vector2(20, 48))

	place_label = Retro.label("1st", 64, Color(1, 0.85, 0.15), 12)
	place_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	place_label.size = Vector2(200, 80)
	place_label.position = Vector2(854 - 214, -2)
	place_label.pivot_offset = Vector2(150, 45)
	root.add_child(place_label)
	place_of = Retro.label("/ 8", 18, Color.WHITE, 6)
	place_of.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	place_of.size = Vector2(200, 30)
	place_of.position = Vector2(854 - 214, 74)
	root.add_child(place_of)

	# Item slot, top-centre.
	item_frame = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.25, 0.75)
	sb.border_color = Color(1, 1, 1)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(14)
	item_frame.add_theme_stylebox_override("panel", sb)
	item_frame.size = Vector2(72, 72)
	item_frame.position = Vector2(427 - 36, 8)
	root.add_child(item_frame)
	item_icon = ColorRect.new()
	item_icon.size = Vector2(40, 40)
	item_icon.position = Vector2(16, 16)
	item_icon.visible = false
	item_frame.add_child(item_icon)
	item_name = Retro.label("", 13, Color.WHITE, 5)
	item_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_name.size = Vector2(200, 20)
	item_name.position = Vector2(427 - 100, 82)
	root.add_child(item_name)

	# Speed + nitro, bottom-left.
	speed_label = _place(Retro.label("0 KM/H", 28, Color.WHITE), Vector2(18, 480 - 52))
	var nb := ColorRect.new()
	nb.color = Color(0.05, 0.05, 0.2, 0.8)
	nb.size = Vector2(184, 18)
	nb.position = Vector2(18, 480 - 78)
	root.add_child(nb)
	nitro_fill = ColorRect.new()
	nitro_fill.color = Color(0.3, 0.8, 1.0)
	nitro_fill.size = Vector2(0, 12)
	nitro_fill.position = Vector2(21, 480 - 75)
	root.add_child(nitro_fill)
	nitro_text = _place(Retro.label("NITRO [Q]", 13, Color(0.7, 0.95, 1.0), 5), Vector2(20, 480 - 100))
	drift_bar = ColorRect.new()
	drift_bar.size = Vector2(0, 6)
	drift_bar.position = Vector2(18, 480 - 84)
	root.add_child(drift_bar)

	minimap = Minimap.new()
	minimap.size = Vector2(150, 150)
	minimap.position = Vector2(854 - 162, 480 - 162)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(minimap)
	minimap.setup(race)

	center_label = Retro.label("", 72, Color.WHITE, 14)
	center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_label.size = Vector2(854, 100)
	center_label.position = Vector2(0, 150)
	center_label.pivot_offset = Vector2(427, 50)
	root.add_child(center_label)

	popup_layer = Control.new()
	popup_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(popup_layer)
	_build_portrait()


## A tiny 3D stage in its own world, rendering the player's face into the HUD.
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
	var frame := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(race.player.color.darkened(0.35), 0.85)
	sb.border_color = Color.WHITE
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(48)
	frame.add_theme_stylebox_override("panel", sb)
	frame.size = Vector2(96, 96)
	frame.position = Vector2(16, 276)
	frame.clip_contents = true
	root.add_child(frame)
	var tr := TextureRect.new()
	tr.texture = vp.get_texture()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.size = Vector2(96, 96)
	frame.add_child(tr)
	speech_panel = Panel.new()
	var sp := StyleBoxFlat.new()
	sp.bg_color = Color(1, 1, 1, 0.95)
	sp.set_corner_radius_all(12)
	sp.border_color = race.player.color
	sp.set_border_width_all(3)
	speech_panel.add_theme_stylebox_override("panel", sp)
	speech_panel.position = Vector2(118, 296)
	speech_panel.size = Vector2(190, 40)
	speech_panel.visible = false
	root.add_child(speech_panel)
	speech_label = Retro.label("", 15, Color(0.1, 0.1, 0.2), 0)
	speech_label.label_settings.shadow_color = Color(0, 0, 0, 0)
	speech_label.position = Vector2(10, 9)
	speech_panel.add_child(speech_label)


func speech(text: String, _c: Color) -> void:
	speech_label.text = text
	speech_panel.size.x = speech_label.get_minimum_size().x + 22.0
	speech_panel.visible = true
	speech_panel.scale = Vector2.ONE * 0.4
	speech_panel.pivot_offset = Vector2(0, 20)
	create_tween().tween_property(speech_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_speech_t = 2.0


func _place(l: Label, pos: Vector2) -> Label:
	l.position = pos
	root.add_child(l)
	return l


static func ordinal(n: int) -> String:
	match n:
		1: return "1st"
		2: return "2nd"
		3: return "3rd"
	return "%dth" % n


static func fmt_time(t: float) -> String:
	var m := int(t / 60.0)
	var s := fmod(t, 60.0)
	return "%d:%05.2f" % [m, s]


func _process(_delta: float) -> void:
	if race == null or race.player == null:
		return
	var p := race.player
	if portrait_rig and p.rig:
		portrait_rig.mirror(p.rig)
		portrait_rig.animate(_delta)
	if _speech_t > 0.0:
		_speech_t -= _delta
		if _speech_t <= 0.0:
			speech_panel.visible = false
	lap_label.text = "LAP %d/%d" % [clampi(p.raw_lap, 1, race.laps), race.laps]
	time_label.text = fmt_time(race.race_time)
	if p.place != _last_place:
		_last_place = p.place
		place_label.text = ordinal(p.place)
		var c := Color.WHITE
		match p.place:
			1: c = Color(1, 0.85, 0.15)
			2: c = Color(0.85, 0.88, 0.95)
			3: c = Color(0.95, 0.6, 0.3)
		place_label.label_settings.font_color = c
		place_label.scale = Vector2.ONE * 1.35
		create_tween().tween_property(place_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	place_of.text = "/ %d" % race.karts.size()
	speed_label.text = "%d KM/H" % int(absf(p.speed) * 3.6)
	nitro_fill.size.x = 178.0 * p.nitro / 100.0
	nitro_fill.color = Color(0.3, 0.8, 1.0) if not p.nitro_active else Color(1, 1, 1)
	# Drift charge bar takes the spark colour.
	if p.drifting:
		var tier := -1
		for i in Kart.DRIFT_TIERS.size():
			if p.drift_charge >= Kart.DRIFT_TIERS[i]:
				tier = i
		drift_bar.size.x = 184.0 * clampf(p.drift_charge / Kart.DRIFT_TIERS[2], 0.0, 1.0)
		drift_bar.color = Kart.TIER_COLORS[tier] if tier >= 0 else Color(0.8, 0.8, 0.8)
	else:
		drift_bar.size.x = 0.0
	# Item slot
	if p.item_roll > 0.0:
		item_icon.visible = true
	elif p.item != "":
		var info: Array = Items.INFO[p.item]
		item_icon.visible = true
		item_icon.color = info[1]
		item_name.text = info[0] + "  [E]"
	else:
		item_icon.visible = false
		item_name.text = ""


func roulette_tick(delta: float) -> void:
	_roulette_t += delta
	if _roulette_t > 0.07:
		_roulette_t = 0.0
		_roulette_i = (_roulette_i + 1) % Items.INFO.size()
		var key: String = Items.INFO.keys()[_roulette_i]
		item_icon.color = Items.INFO[key][1]
		item_name.text = Items.INFO[key][0]
		Sfx.play("roulette")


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
	_center_word = wacky(text, c, size, Vector2(427, 205), 0.85, style, rainbow)
	_center_word.blips = text.length() > 2


func popup(text: String, c: Color) -> void:
	# Several karts can trigger the same callout on one frame: show it once.
	var now := Time.get_ticks_msec()
	if text == _last_popup and now - _last_popup_t < 700:
		return
	_last_popup = text
	_last_popup_t = now
	var big := text in BIG_CALLOUTS
	# Older callouts get shoved upward out of the way.
	var alive: Array[WackyText] = []
	for old in _popup_words:
		if is_instance_valid(old):
			old.position.y -= 38.0
			alive.append(old)
	_popup_words = alive
	var w := wacky(text, c, 36 if big else 28, Vector2(427 + randf_range(-30, 30), 312), 1.05 if big else 0.85, -1, big)
	w.drift = Vector2(0, -22)
	_popup_words.append(w)
	var variant := absi(text.hash()) % 20
	Sfx.play("callout_big" if big else "callout", variant)


func _panel(size: Vector2) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.22, 0.88)
	sb.border_color = Color(1, 0.85, 0.2)
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(18)
	p.add_theme_stylebox_override("panel", sb)
	p.size = size
	p.position = (Vector2(854, 480) - size) * 0.5
	return p


func set_paused(p: bool) -> void:
	if p:
		pause_panel = _panel(Vector2(360, 170))
		root.add_child(pause_panel)
		var t := Retro.label("PAUSED", 48, Color(1, 0.85, 0.2), 10)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.size = Vector2(360, 60)
		t.position = Vector2(0, 18)
		pause_panel.add_child(t)
		var h := Retro.label("[ESC] Resume     [M] Menu", 16, Color.WHITE, 6)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.size = Vector2(360, 30)
		h.position = Vector2(0, 110)
		pause_panel.add_child(h)
	elif pause_panel:
		pause_panel.queue_free()
		pause_panel = null


## Hide the racing HUD for the podium ceremony; callouts stay.
func enter_podium() -> void:
	for ch in root.get_children():
		if ch != popup_layer:
			ch.visible = false
	for w in _popup_words:
		if is_instance_valid(w):
			w.queue_free()
	_popup_words.clear()


## Compact results board that slides in on the right during the podium ceremony.
func show_results(rows: Array) -> void:
	const W := 292.0
	results = _panel(Vector2(W, 388))
	results.position = Vector2(854 - W - 14, 46)
	root.add_child(results)
	var t := Retro.label("RESULTS", 30, Color(1, 0.85, 0.2), 9)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.size = Vector2(W, 40)
	t.position = Vector2(0, 8)
	results.add_child(t)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var col: Color = Color(1, 1, 0.4) if r["player"] else Color.WHITE
		var y := 54 + i * 34
		var pl := Retro.label(ordinal(r["place"]), 18, col, 6)
		pl.position = Vector2(16, y)
		results.add_child(pl)
		var sw := ColorRect.new()
		sw.color = r["color"]
		sw.size = Vector2(14, 14)
		sw.position = Vector2(66, y + 7)
		results.add_child(sw)
		var nm := Retro.label(r["short"] + (" (YOU)" if r["player"] else ""), 16, col, 6)
		nm.position = Vector2(88, y + 2)
		results.add_child(nm)
		var tm := Retro.label(fmt_time(r["time"]), 16, col, 6)
		tm.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tm.size = Vector2(90, 26)
		tm.position = Vector2(W - 106, y + 2)
		results.add_child(tm)
	var h := Retro.label("[ENTER] Again  [N] Next  [M] Menu", 13, Color(0.8, 0.95, 1.0), 5)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.size = Vector2(W, 22)
	h.position = Vector2(0, 388 - 30)
	results.add_child(h)
	results.visible = true
	var end_x := results.position.x
	results.position.x = 880.0
	results.rotation = 0.25
	var tw := create_tween().set_parallel()
	tw.tween_property(results, "position:x", end_x, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(results, "rotation", 0.0, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

class_name Menu
extends Node3D
## Title menu in the style of a 2001-2004 console racer front end: your kart on a
## turntable, a slanted blue band with a checkered edge, and a stack of screens on it
## (title, race setup, customizer, how to play, settings). Back (Esc / B) pops the stack.

signal start_requested(racer: int, track: int)

const STATS := [["Speed", "speed", 0.8, 1.25], ["Acceleration", "accel", 0.8, 1.25],
	["Handling", "handling", 0.8, 1.25], ["Weight", "weight", 0.7, 1.5]]

var _pivot: Node3D
var _preview: Kart
var _ui: CanvasLayer
var _stack: Array[Control] = []
var _t := 0.0
var _idle_t := 3.0
var _face_yaw := 0.0
var _plate_name: Label
var _plate_blurb: Label
# Race-setup widgets refreshed when the racer or track changes
var _quote: Label
var _stat_fills: Array[ColorRect] = []
var _track_view: TrackView
var _track_caption: Label


func _ready() -> void:
	Settings.ensure_loaded()
	# The turntable turns in _process, so physics interpolation stays out of it.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_stage()
	_ui = CanvasLayer.new()
	add_child(_ui)
	var band := Band.new()
	band.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(band)
	_build_plate()
	_push(_title_screen())
	Sfx.set_value("music_style", 0)
	Sfx.set_value("engine_on", false)


# ---------------------------------------------------------------- stage

func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	# A calm dusk so text on the left reads; the kart carries the colour.
	sm.sky_top_color = Color(0.03, 0.04, 0.08)
	sm.sky_horizon_color = Color(0.16, 0.15, 0.22)
	sm.ground_horizon_color = Color(0.16, 0.15, 0.22)
	sm.ground_bottom_color = Color(0.02, 0.02, 0.04)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.75)
	env.ambient_light_energy = 0.55
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 40, 0)
	key.light_color = Color(1.0, 0.92, 0.8)
	key.light_energy = 1.25
	add_child(key)
	var rim := OmniLight3D.new()
	rim.position = Vector3(3.5, 3.0, -3.0)
	rim.light_color = Color(0.5, 0.6, 1.0)
	rim.light_energy = 1.4
	rim.omni_range = 9.0
	add_child(rim)
	_pivot = Node3D.new()
	_pivot.position = Vector3(2.1, 0, 0)
	add_child(_pivot)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 3.0
	dm.bottom_radius = 3.2
	dm.height = 0.3
	dm.radial_segments = 16
	disc.mesh = dm
	disc.material_override = Retro.mat(Color.WHITE, Retro.checker(Color(0.1, 0.1, 0.12), Color(0.9, 0.9, 0.9), 4, 16), Vector3(4, 4, 1), true)
	disc.position = Vector3(0, -0.15, 0)
	_pivot.add_child(disc)
	var cam := Camera3D.new()
	cam.fov = 46
	add_child(cam)
	var cam_pos := Vector3(0.2, 2.2, 6.6)
	cam.look_at_from_position(cam_pos, Vector3(0.7, 0.9, 0), Vector3.UP)
	cam.current = true
	# Yaw that points the kart (and its driver's face, which look down -Z) at the camera.
	var d := cam_pos - _pivot.position
	_face_yaw = atan2(-d.x, -d.z)
	_refresh_preview()


func _refresh_preview() -> void:
	if _preview:
		_preview.queue_free()
	_preview = Kart.new()
	_preview.setup(Settings.player_racer(Settings.racer), false)
	_pivot.add_child(_preview)
	# After add_child: becoming ready would switch physics processing back on.
	_preview.set_physics_process(false)
	_preview.rig.emote("happy", 1.6)
	if _plate_name:
		var r: Dictionary = GameData.RACERS[Settings.racer]
		_plate_name.text = "%s  #%02d" % [String(r["full"]).to_upper(), Settings.number]
		_plate_blurb.text = r["blurb"]


## Name plate under the turntable: who is on it.
func _build_plate() -> void:
	var card := UI.plate(8)
	card.position = Vector2(540, 480 - 24 - 58)
	_ui.add_child(card)
	var v := UI.vbox(0)
	card.add_child(v)
	_plate_name = UI.text("", 17, UI.TEXT, 600)
	_plate_blurb = UI.text("", 13, UI.TEXT_2, 500)
	v.add_child(_plate_name)
	v.add_child(_plate_blurb)
	_refresh_preview()


func _process(delta: float) -> void:
	_t += delta
	_pivot.rotation.y = _face_yaw + sin(_t * 0.5) * 0.5
	if _preview:
		_preview.rig.steer = sin(_t * 0.5) * 0.4
		_preview.rig.animate(delta)
		_idle_t -= delta
		if _idle_t <= 0.0:
			_idle_t = randf_range(3.5, 6.0)
			_preview.rig.emote(["happy", "excited", "angry", "cheer"].pick_random(), 1.2)


# ---------------------------------------------------------------- screen stack

func _screen() -> Control:
	var s := Control.new()
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


func _push(s: Control) -> void:
	if _stack.size() > 0:
		var top := _stack.back() as Control
		top.set_meta("last_focus", get_viewport().gui_get_focus_owner())
		top.visible = false
	_stack.append(s)
	_ui.add_child(s)
	for c in s.get_children():
		if c is Control:
			UI.enter(c)
	_focus_first(s)


func _pop() -> void:
	if _stack.size() <= 1:
		return
	var s: Control = _stack.pop_back()
	s.queue_free()
	var top := _stack.back() as Control
	top.visible = true
	var last = top.get_meta("last_focus", null)
	if last is Control and is_instance_valid(last):
		UI.focus(last)
	else:
		_focus_first(top)


func _focus_first(s: Control) -> void:
	for n in s.find_children("*", "Control", true, false):
		var c := n as Control
		if c.focus_mode == Control.FOCUS_ALL:
			UI.focus.call_deferred(c)
			return


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _stack.size() > 1:
		get_viewport().set_input_as_handled()
		Sfx.play("select")
		_pop()


# ---------------------------------------------------------------- screens

func _title_screen() -> Control:
	var s := _screen()
	var col := UI.vbox(0)
	col.position = Vector2(40, 32)
	col.custom_minimum_size.x = 300
	s.add_child(col)
	# Logo lockup: stacked italic wordmark, the last word big and yellow.
	var top := UI.text("POCKET ROCKET", 36, UI.TEXT, 600)
	top.label_settings.outline_size = 8
	col.add_child(top)
	var big := UI.text("RALLY", 64, UI.ACCENT, 600)
	big.label_settings.outline_size = 12
	big.label_settings.shadow_offset = Vector2(4, 4)
	col.add_child(big)
	col.add_child(UI.spacer(2))
	var cap := UI.text("Eight racers. Two tracks.\nDrift boosts and bottle rockets.", 13, UI.TEXT_2, 500)
	col.add_child(cap)
	col.add_child(UI.spacer(20))
	var items := [["Race", _open_race], ["Customize kart", _open_customize],
		["How to play", _open_howto], ["Settings", _open_settings], ["Quit", _quit]]
	for it: Array in items:
		var r := UI.Row.new(it[0], 36)
		r.custom_minimum_size.x = 272
		r.pressed.connect(it[1])
		col.add_child(r)
		col.add_child(UI.spacer(4))
	var foot := UI.hints([["↑ ↓", "Select"], ["Enter", "Confirm"]])
	foot.position = Vector2(40, 480 - 24 - 20)
	s.add_child(foot)
	return s


func _open_race() -> void:
	_push(_race_screen())


func _open_customize() -> void:
	_push(_customize_screen())


func _open_howto() -> void:
	_push(_howto_screen())


func _open_settings() -> void:
	var s := _screen()
	var panel := SettingsPanel.new()
	panel.position = Vector2(24, 24)
	panel.closed.connect(_pop)
	s.add_child(panel)
	_push(s)


func _quit() -> void:
	get_tree().quit()


func _racer_row(h := 36) -> UI.Row:
	var names: Array = []
	for r: Dictionary in GameData.RACERS:
		names.append(r["full"])
	var row := UI.Row.new("Racer", h)
	row.set_values(names, Settings.racer)
	row.swatch = GameData.RACERS[Settings.racer]["color"]
	row.changed.connect(func(i: int) -> void:
		Settings.racer = i
		row.swatch = GameData.RACERS[i]["color"]
		Settings.save()
		_refresh_preview()
		_refresh_racer_info()
		Sfx.chatter(float(GameData.RACERS[i]["pitch"]), "happy", 0.12))
	return row


func _race_screen() -> Control:
	var s := _screen()
	var card := UI.card(20)
	card.position = Vector2(24, 24)
	card.custom_minimum_size.x = 344
	s.add_child(card)
	var v := UI.vbox(0)
	card.add_child(v)
	v.add_child(UI.header("Race", "Choose a racer and a track"))
	v.add_child(UI.spacer(16))
	v.add_child(_racer_row())
	v.add_child(UI.spacer(2))
	var tnames: Array = []
	for t: Dictionary in GameData.TRACKS:
		tnames.append(t["name"])
	var track_row := UI.Row.new("Track", 36).set_values(tnames, Settings.track)
	track_row.changed.connect(func(i: int) -> void:
		Settings.track = i
		Settings.save()
		_refresh_racer_info())
	v.add_child(track_row)
	v.add_child(UI.spacer(2))
	var laps_row := UI.Row.new("Laps", 36).set_values(["1", "2", "3", "4", "5"], Settings.laps - 1)
	laps_row.changed.connect(func(i: int) -> void:
		Settings.laps = i + 1
		Settings.save())
	v.add_child(laps_row)
	v.add_child(UI.spacer(16))
	_quote = UI.text("", 13, UI.TEXT, 500)
	_quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quote.custom_minimum_size = Vector2(300, 0)
	v.add_child(_quote)
	v.add_child(UI.spacer(12))
	var info := UI.hbox(20)
	v.add_child(info)
	var stats := UI.vbox(6)
	stats.custom_minimum_size.x = 164
	info.add_child(stats)
	_stat_fills.clear()
	for st: Array in STATS:
		var row := UI.vbox(3)
		row.add_child(UI.text(String(st[0]).to_upper(), 11, UI.TEXT_2, 600))
		var track := ColorRect.new()
		track.color = Color(UI.OUTLINE, 0.9)
		track.custom_minimum_size = Vector2(164, 8)
		var fill := ColorRect.new()
		fill.color = UI.ACCENT
		fill.position = Vector2(1, 1)
		fill.size = Vector2(0, 6)
		track.add_child(fill)
		row.add_child(track)
		stats.add_child(row)
		_stat_fills.append(fill)
	var tv := UI.vbox(4)
	info.add_child(tv)
	_track_view = TrackView.new()
	_track_view.custom_minimum_size = Vector2(116, 76)
	tv.add_child(_track_view)
	_track_caption = UI.text("", 12, UI.TEXT_2, 500)
	tv.add_child(_track_caption)
	v.add_child(UI.spacer(20))
	var go := UI.Row.new("Start race", 40)
	go.primary = true
	go.pressed.connect(func() -> void:
		Settings.save()
		start_requested.emit(Settings.racer, Settings.track))
	v.add_child(go)
	var foot := UI.hints([["← →", "Change"], ["Esc", "Back"]])
	foot.position = Vector2(560, 24)
	s.add_child(foot)
	_refresh_racer_info()
	return s


func _refresh_racer_info() -> void:
	if _quote == null or not is_instance_valid(_quote):
		return
	var r: Dictionary = GameData.RACERS[Settings.racer]
	_quote.text = "“%s”" % r["quote"]
	for i in STATS.size():
		var st: Array = STATS[i]
		var norm := clampf((float(r[st[1]]) - st[2]) / (st[3] - st[2]), 0.06, 1.0)
		_stat_fills[i].size.x = 162.0 * norm
	var td: Dictionary = GameData.TRACKS[Settings.track]
	_track_view.points = td["points"]
	_track_view.queue_redraw()
	_track_caption.text = "Beach, daytime" if td["theme"] == "beach" else "Canyon, night"


func _customize_screen() -> Control:
	var s := _screen()
	var card := UI.card(20)
	card.position = Vector2(24, 24)
	card.custom_minimum_size.x = 344
	s.add_child(card)
	var v := UI.vbox(0)
	card.add_child(v)
	v.add_child(UI.header("Customize kart", "Your paint and number in every race"))
	v.add_child(UI.spacer(16))
	v.add_child(_racer_row())
	v.add_child(UI.spacer(2))
	var paint_names: Array = []
	for p: Array in Settings.PAINTS:
		paint_names.append(p[0])
	var paint := UI.Row.new("Paint", 36).set_values(paint_names, Settings.paint)
	var trim_names: Array = []
	for p: Array in Settings.TRIMS:
		trim_names.append(p[0])
	var trim := UI.Row.new("Trim", 36).set_values(trim_names, Settings.trim)
	var nums: Array = []
	for n in range(1, 100):
		nums.append("%02d" % n)
	var number := UI.Row.new("Number", 36).set_values(nums, Settings.number - 1)
	var sync := func() -> void:
		paint.swatch = Settings.PAINTS[Settings.paint][1] if Settings.paint > 0 else GameData.RACERS[Settings.racer]["color"]
		trim.swatch = Settings.TRIMS[Settings.trim][1] if Settings.trim > 0 else GameData.RACERS[Settings.racer]["accent"]
		paint.queue_redraw()
		trim.queue_redraw()
	paint.changed.connect(func(i: int) -> void:
		Settings.paint = i
		_after_custom(sync))
	trim.changed.connect(func(i: int) -> void:
		Settings.trim = i
		_after_custom(sync))
	number.changed.connect(func(i: int) -> void:
		Settings.number = i + 1
		_after_custom(sync))
	sync.call()
	for r in [paint, trim, number]:
		v.add_child(r)
		v.add_child(UI.spacer(2))
	v.add_child(UI.spacer(14))
	v.add_child(UI.text("Factory paint keeps each racer’s own colours", 13, UI.TEXT_2, 500))
	v.add_child(UI.spacer(20))
	var done := UI.Row.new("Done", 40)
	done.primary = true
	done.pressed.connect(_pop)
	v.add_child(done)
	var foot := UI.hints([["← →", "Change"], ["Esc", "Back"]])
	foot.position = Vector2(560, 24)
	s.add_child(foot)
	return s


func _after_custom(sync: Callable) -> void:
	Settings.save()
	sync.call()
	_refresh_preview()


func _howto_screen() -> Control:
	var s := _screen()
	var card := UI.card(20)
	card.position = Vector2(24, 24)
	card.custom_minimum_size.x = 540
	s.add_child(card)
	var v := UI.vbox(0)
	card.add_child(v)
	v.add_child(UI.header("How to play"))
	v.add_child(UI.spacer(10))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 2)
	v.add_child(grid)
	for h in ["ACTION", "KEYBOARD", "GAMEPAD"]:
		grid.add_child(UI.text(h, 12, UI.ACCENT, 600))
	var rows := [
		["Accelerate", "W ↑", "A RT"], ["Brake and reverse", "S ↓", "X LT"],
		["Steer", "A D", "Stick"], ["Hop and drift", "Space", "RB"],
		["Use item", "E", "B LB"], ["Nitro", "Q", "Y"], ["Pause", "Esc", "Start"]]
	for r: Array in rows:
		var l := UI.text(r[0], 14, UI.TEXT, 500)
		l.custom_minimum_size.x = 160
		grid.add_child(l)
		for k in [1, 2]:
			var keys := UI.hbox(4)
			for cap: String in String(r[k]).split(" "):
				keys.add_child(UI.keycap(cap))
			grid.add_child(keys)
	v.add_child(UI.spacer(12))
	v.add_child(UI.section("Tips"))
	v.add_child(UI.spacer(6))
	var tips := [
		"Hold drift through a corner. Sparks go blue, orange, then pink; let go for a bigger boost each time",
		"Nitro fills from drifts, near misses, slipstreams, bumps and landed tricks",
		"Off a ramp, tap drift in the air to spin. Land it straight or you wipe out",
		"Hold accelerate just before the start for a turbo start"]
	for tip: String in tips:
		var t := UI.text("» " + tip, 13, UI.TEXT_2, 500)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 492
		v.add_child(t)
		v.add_child(UI.spacer(2))
	v.add_child(UI.spacer(8))
	var back := UI.Row.new("Back", 36)
	back.primary = true
	back.custom_minimum_size.x = 120
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_pop)
	v.add_child(back)
	return s


## The front-end backdrop: a slanted dark-blue band down the left with a yellow edge and
## a checkered strip, the way menus of the era framed their options.
class Band extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var top := 430.0
		var bot := 320.0
		var h := size.y
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(top, 0), Vector2(bot, h), Vector2(0, h)]), Color(UI.BG, 0.82))
		# Checkered strip along the edge, then a yellow pinstripe.
		var cell := 8.0
		var rows := int(h / cell) + 1
		for r in rows:
			var y := r * cell
			var x := lerpf(top, bot, y / h)
			for c in 2:
				var col := UI.TEXT if (r + c) % 2 == 0 else UI.OUTLINE
				draw_colored_polygon(PackedVector2Array([Vector2(x + c * cell, y), Vector2(x + (c + 1) * cell, y),
					Vector2(x + (c + 1) * cell - cell * (top - bot) / h, y + cell), Vector2(x + c * cell - cell * (top - bot) / h, y + cell)]), col)
		draw_line(Vector2(top + 22, 0), Vector2(bot + 22, h), UI.ACCENT, 4.0)


## Small outline of a track, drawn from its control points (Catmull-Rom).
class TrackView extends Control:
	var points: Array = []

	func _draw() -> void:
		if points.size() < 3:
			return
		var flat: Array[Vector2] = []
		for p: Vector3 in points:
			flat.append(Vector2(p.x, p.z))
		var smooth := PackedVector2Array()
		var n := flat.size()
		for i in n:
			var p0 := flat[(i - 1 + n) % n]
			var p1 := flat[i]
			var p2 := flat[(i + 1) % n]
			var p3 := flat[(i + 2) % n]
			for s in 8:
				var t := s / 8.0
				var t2 := t * t
				var t3 := t2 * t
				smooth.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
		var mn := Vector2(INF, INF)
		var mx := Vector2(-INF, -INF)
		for p in smooth:
			mn = mn.min(p)
			mx = mx.max(p)
		var span := mx - mn
		var sc := minf((size.x - 8.0) / span.x, (size.y - 8.0) / span.y)
		var off := (size - span * sc) * 0.5
		var pts := PackedVector2Array()
		for p in smooth:
			pts.append((p - mn) * sc + off)
		pts.append(pts[0])
		draw_polyline(pts, UI.OUTLINE, 6.0, true)
		draw_polyline(pts, UI.TEXT, 2.5, true)
		draw_circle(pts[0], 5.0, UI.OUTLINE)
		draw_circle(pts[0], 3.5, UI.ACCENT)

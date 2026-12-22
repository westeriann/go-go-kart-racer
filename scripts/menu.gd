class_name Menu
extends Node3D
## Title menu in the style of a 2001-2004 console racer front end: your kart on a
## turntable in the garage, a strip of track down the left, and a stack of screens on it
## (title, race setup, customizer, how to play, settings). Back (Esc / B) pops the stack.

signal start_requested(cfg: Dictionary)
signal demo_requested

## Seconds of no input on the title screen before the demo race starts.
const ATTRACT_AFTER := 25.0

const STATS := [["Speed", "speed", 0.8, 1.25], ["Acceleration", "accel", 0.8, 1.25],
	["Handling", "handling", 0.8, 1.25], ["Weight", "weight", 0.7, 1.5]]

var _pivot: Node3D
var _preview: Kart
var _ui: CanvasLayer
var _stack: Array[Control] = []
var _t := 0.0
var _idle_t := 3.0
var _face_yaw := 0.0
var _plate: Control
var _plate_name: Label
var _plate_blurb: Label
# Race-setup widgets refreshed when the racer or track changes
var _quote: Label
var _stat_fills: Array[ColorRect] = []
var _track_view: TrackView
var _track_caption: Label
var _attract_t := 0.0


func _ready() -> void:
	Settings.ensure_loaded()
	# The turntable turns in _process, so physics interpolation stays out of it.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_stage()
	var psx := PsxScreen.new()
	psx.layer = 1
	add_child(psx)
	_ui = CanvasLayer.new()
	_ui.layer = 2
	add_child(_ui)
	var band := Band.new()
	band.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(band)
	_build_plate()
	_push(_title_screen())
	Sfx.set_value("music_style", 0)
	Sfx.set_value("music_rate", 1.0)
	Sfx.set_value("boost_level", 0.0)
	Sfx.set_value("skid_level", 0.0)
	Sfx.set_value("engine_on", false)


# ---------------------------------------------------------------- stage

func _build_stage() -> void:
	var garage := Garage.new()
	add_child(garage)
	_pivot = garage.turntable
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
	_plate = card
	card.resized.connect(func() -> void: card.position = Vector2(620 - card.size.x * 0.5, 480 - 18 - card.size.y))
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
	# Attract mode: left alone on the title screen, the game plays itself.
	if _stack.size() == 1 and get_tree().get_nodes_in_group("memcard").is_empty():
		_attract_t += delta
		if _attract_t > ATTRACT_AFTER:
			_attract_t = 0.0
			demo_requested.emit()
	else:
		_attract_t = 0.0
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
	_show_plate()
	for c in s.get_children():
		if c is Control:
			UI.enter(c)
	_focus_first(s)


## The nameplate would poke out from behind the wide screens.
func _show_plate() -> void:
	_plate.visible = not (_stack.back() as Control).has_meta("wide")


func _pop() -> void:
	if _stack.size() <= 1:
		return
	var s: Control = _stack.pop_back()
	s.queue_free()
	var top := _stack.back() as Control
	top.visible = true
	_show_plate()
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


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		_attract_t = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _stack.size() > 1:
		get_viewport().set_input_as_handled()
		Sfx.play("select")
		_pop()


# ---------------------------------------------------------------- screens

func _title_screen() -> Control:
	var s := _screen()
	var col := UI.vbox(0)
	col.position = Vector2(28, 20)
	col.custom_minimum_size.x = 300
	s.add_child(col)
	var logo := Logo.new(372.0)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(logo)
	col.add_child(UI.spacer(2))
	var tag_row := UI.hbox(0)
	tag_row.add_child(UI.spacer(0))
	tag_row.get_child(0).custom_minimum_size.x = 14
	tag_row.add_child(Tagline.new(296.0))
	col.add_child(tag_row)
	col.add_child(UI.spacer(6))
	var items := [["Race", _open_modes], ["Challenges", _open_challenges], ["Customize kart", _open_customize], ["Records", _open_records],
		["How to play", _open_howto], ["Settings", _open_settings], ["Quit", _quit]]
	for it: Array in items:
		var r := UI.Row.new(it[0], 28)
		r.custom_minimum_size.x = 272
		r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		r.pressed.connect(it[1])
		col.add_child(r)
		col.add_child(UI.spacer(2))
	var foot := UI.hints([["↑ ↓", "Select"], ["Enter", "Confirm"]])
	foot.position = Vector2(40, 480 - 24 - 20)
	s.add_child(foot)
	s.set_meta("title", true)
	return s


func _open_modes() -> void:
	_push(_modes_screen())


func _open_challenges() -> void:
	_push(_challenges_screen())


func _open_customize() -> void:
	_push(_customize_screen())


func _open_records() -> void:
	_push(_records_screen())


func _open_howto() -> void:
	_push(_howto_screen())


func _open_settings() -> void:
	var s := _screen()
	var panel := SettingsPanel.new()
	panel.position = Vector2(24, 24)
	panel.closed.connect(_pop)
	s.add_child(panel)
	s.set_meta("wide", true)
	_push(s)


func _quit() -> void:
	get_tree().quit()


## The modes, as the attract screens of the time listed them.
const MODES := [
	["gp", "Grand Prix", "Three races, points for every place, a trophy at the end"],
	["race", "Quick race", "One race on any track, any weather"],
	["tt", "Time trial", "Just you, three Turbo Sodas and your best ghost"],
	["battle", "Battle", "Two minutes in the Battle Bowl; most hits wins"],
	["2p", "2 players", "Split screen. P1 on WASD or pad 1, P2 on the arrows or pad 2"],
]


func _modes_screen() -> Control:
	var s := _screen()
	var card := UI.card(20)
	card.position = Vector2(24, 24)
	card.custom_minimum_size.x = 344
	s.add_child(card)
	var v := UI.vbox(0)
	card.add_child(v)
	v.add_child(UI.header("Race", "Choose a mode"))
	v.add_child(UI.spacer(16))
	var blurb := UI.text("", 13, UI.TEXT_2, 500)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size = Vector2(300, 40)
	for m: Array in MODES:
		var r := UI.Row.new(m[1], 36)
		var key: String = m[0]
		r.pressed.connect(func() -> void: _push(_setup_screen(key)))
		r.focus_entered.connect(func() -> void: blurb.text = m[2])
		v.add_child(r)
		v.add_child(UI.spacer(2))
	v.add_child(UI.spacer(12))
	v.add_child(blurb)
	var foot := UI.hints([["↑ ↓", "Select"], ["Esc", "Back"]])
	foot.position = Vector2(560, 24)
	s.add_child(foot)
	return s


## Choices kept between visits to the setup screens.
static var last := {"cup": 0, "weather": 0, "time": 0, "mirror": false, "racer2": 1}


## Racers the player can pick: everyone not still locked.
func _open_racers() -> Array[int]:
	var out: Array[int] = []
	for i in GameData.RACERS.size():
		if SaveData.is_unlocked(String(GameData.RACERS[i].get("locked", ""))):
			out.append(i)
	return out


func _racer_row(h := 36, label := "Racer", p2 := false) -> UI.Row:
	var ids := _open_racers()
	var names: Array = []
	for i in ids:
		names.append(GameData.RACERS[i]["full"])
	var current: int = int(last["racer2"]) if p2 else Settings.racer
	if not current in ids:
		current = ids[0]
	var row := UI.Row.new(label, h)
	row.set_values(names, ids.find(current))
	row.swatch = GameData.RACERS[current]["color"]
	row.changed.connect(func(i: int) -> void:
		var ri: int = ids[i]
		row.swatch = GameData.RACERS[ri]["color"]
		if p2:
			last["racer2"] = ri
		else:
			Settings.racer = ri
			Settings.save()
			_refresh_preview()
			_refresh_racer_info()
		Sfx.chatter(float(GameData.RACERS[ri]["pitch"]), "happy", 0.12))
	return row


func _setup_screen(mode: String) -> Control:
	SaveData.ensure_loaded()
	if not Settings.racer in _open_racers():
		Settings.racer = 0
	var s := _screen()
	var card := UI.card(20)
	card.position = Vector2(24, 24)
	card.custom_minimum_size.x = 344
	s.add_child(card)
	var v := UI.vbox(0)
	card.add_child(v)
	# Two players need one more row than the card has room for at full height.
	var rh := 27 if mode == "2p" else 30
	var title := ""
	for m: Array in MODES:
		if m[0] == mode:
			title = m[1]
	var cfg := {"mode": "race" if mode == "2p" else mode, "players": 2 if mode == "2p" else 1}
	v.add_child(UI.header(title, "Choose a racer and a track" if mode != "gp" else "Choose a racer and a cup"))
	v.add_child(UI.spacer(10))
	v.add_child(_racer_row(rh, "P1 racer" if mode == "2p" else "Racer"))
	if mode == "2p":
		v.add_child(_racer_row(rh, "P2 racer", true))
	if mode == "gp":
		var cups: Array[int] = []
		var cnames: Array = []
		for i in GameData.CUPS.size():
			if SaveData.is_unlocked(String(GameData.CUPS[i]["locked"])):
				cups.append(i)
				var tr := int(SaveData.trophies.get(i, 0))
				cnames.append("%s%s" % [GameData.CUPS[i]["name"], "  (%s)" % SaveData.trophy_name(tr) if tr > 0 else ""])
		if not int(last["cup"]) in cups:
			last["cup"] = 0
		var cup_row := UI.Row.new("Cup", rh).set_values(cnames, cups.find(int(last["cup"])))
		cup_row.changed.connect(func(i: int) -> void:
			last["cup"] = cups[i]
			_show_track(int(GameData.CUPS[cups[i]]["tracks"][0]), "%d races" % GameData.CUPS[cups[i]]["tracks"].size()))
		v.add_child(cup_row)
	elif mode != "battle":
		var tnames: Array = []
		for t: Dictionary in GameData.TRACKS:
			tnames.append(t["name"])
		var track_row := UI.Row.new("Track", rh).set_values(tnames, Settings.track)
		track_row.changed.connect(func(i: int) -> void:
			Settings.track = i
			Settings.save()
			_refresh_racer_info(mode))
		v.add_child(track_row)
	if mode != "tt":
		var cc_row := UI.Row.new("Class", rh).set_values(Settings.CLASSES, Settings.speed_class)
		cc_row.changed.connect(func(i: int) -> void:
			Settings.speed_class = i
			Settings.save())
		v.add_child(cc_row)
	if mode == "race" or mode == "2p":
		var laps_row := UI.Row.new("Laps", rh).set_values(["1", "2", "3", "4", "5"], Settings.laps - 1)
		laps_row.changed.connect(func(i: int) -> void:
			Settings.laps = i + 1
			Settings.save())
		v.add_child(laps_row)
	if mode in ["race", "2p", "battle"]:
		var w_row := UI.Row.new("Weather", rh).set_values(Weather.WEATHERS, int(last["weather"]))
		w_row.changed.connect(func(i: int) -> void: last["weather"] = i)
		v.add_child(w_row)
		var t_row := UI.Row.new("Time", rh).set_values(Weather.TIMES, int(last["time"]))
		t_row.changed.connect(func(i: int) -> void: last["time"] = i)
		v.add_child(t_row)
	if mode != "battle" and SaveData.is_unlocked("mirror"):
		var m_row := UI.Row.new("Mirror", rh).set_values(["Off", "On"], 1 if last["mirror"] else 0)
		m_row.changed.connect(func(i: int) -> void: last["mirror"] = i == 1)
		v.add_child(m_row)
	v.add_child(UI.spacer(10))
	_quote = UI.text("", 13, UI.TEXT, 500)
	_quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_quote.custom_minimum_size = Vector2(300, 0)
	# Modes with many rows leave no room for the catchphrase.
	_quote.visible = mode in ["gp", "tt", "battle"]
	v.add_child(_quote)
	if _quote.visible:
		v.add_child(UI.spacer(8))
	var info := UI.hbox(16)
	v.add_child(info)
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 12)
	stats.add_theme_constant_override("v_separation", 6)
	stats.custom_minimum_size.x = 176
	info.add_child(stats)
	_stat_fills.clear()
	for st: Array in STATS:
		var row := UI.vbox(2)
		row.add_child(UI.text(String(st[0]).to_upper(), 10, UI.TEXT_2, 600))
		var track := ColorRect.new()
		track.color = Color(UI.OUTLINE, 0.9)
		track.custom_minimum_size = Vector2(82, 8)
		var fill := ColorRect.new()
		fill.color = UI.ACCENT
		fill.position = Vector2(1, 1)
		fill.size = Vector2(0, 6)
		track.add_child(fill)
		row.add_child(track)
		stats.add_child(row)
		_stat_fills.append(fill)
	_track_view = TrackView.new()
	_track_view.custom_minimum_size = Vector2(104, 56)
	info.add_child(_track_view)
	v.add_child(UI.spacer(4))
	_track_caption = UI.text("", 12, UI.TEXT_2, 500)
	v.add_child(_track_caption)
	v.add_child(UI.spacer(12))
	var go := UI.Row.new("Start", 40)
	go.primary = true
	go.pressed.connect(func() -> void:
		Settings.save()
		cfg["track"] = Settings.track
		cfg["mirror"] = bool(last["mirror"]) and mode != "battle"
		cfg["weather"] = Weather.WEATHER_KEYS[int(last["weather"])] if mode in ["race", "2p", "battle"] else "default"
		cfg["time"] = Weather.TIME_KEYS[int(last["time"])] if mode in ["race", "2p", "battle"] else "default"
		cfg["cup"] = int(last["cup"])
		cfg["racer2"] = int(last["racer2"]) if mode == "2p" else -1
		start_requested.emit(cfg))
	v.add_child(go)
	var foot := UI.hints([["← →", "Change"], ["Esc", "Back"]])
	foot.position = Vector2(560, 24)
	s.add_child(foot)
	_refresh_racer_info(mode)
	return s


func _show_track(t: int, caption: String) -> void:
	if _track_view == null or not is_instance_valid(_track_view):
		return
	var pts: Array = GameData.ARENA["points"] if t < 0 else GameData.TRACKS[t]["points"]
	_track_view.points = pts
	_track_view.queue_redraw()
	_track_caption.text = caption


func _refresh_racer_info(mode := "race") -> void:
	if _quote == null or not is_instance_valid(_quote):
		return
	var r: Dictionary = GameData.RACERS[Settings.racer]
	_quote.text = "“%s”" % r["quote"]
	for i in STATS.size():
		var st: Array = STATS[i]
		var norm := clampf((float(r[st[1]]) - st[2]) / (st[3] - st[2]), 0.06, 1.0)
		_stat_fills[i].size.x = (_stat_fills[i].get_parent() as Control).custom_minimum_size.x * norm - 2.0
	if mode == "battle":
		_show_track(-1, String(GameData.ARENA["caption"]))
	elif mode == "gp":
		var cup: Dictionary = GameData.CUPS[int(last["cup"])]
		_show_track(int(cup["tracks"][0]), "%d races" % cup["tracks"].size())
	else:
		var td: Dictionary = GameData.TRACKS[Settings.track]
		var cap := String(td["caption"])
		if mode == "tt":
			var rec: Dictionary = SaveData.best.get(SaveData.track_key(Settings.track, bool(last["mirror"])), {})
			cap = "Record %s" % Hud.fmt_time(float(rec["time"])) if rec.size() > 0 else "No record yet"
		if mode in ["race", "tt"]:
			cap += "  ·  %d/3 stars" % Challenges.stars_on(Settings.track)
		_show_track(Settings.track, cap)


## Three challenges per track with their stars, and what the next stars unlock.
func _challenges_screen() -> Control:
	SaveData.ensure_loaded()
	var s := _screen()
	s.set_meta("wide", true)
	var card := UI.card(18)
	card.position = Vector2(24, 18)
	card.custom_minimum_size.x = 806
	s.add_child(card)
	var v := UI.vbox(0)
	card.add_child(v)
	var got := SaveData.stars.size()
	v.add_child(UI.header("Challenges", "%d of %d stars  ·  earned in races and cups of %d or more laps" % [got, Challenges.count(), Challenges.MIN_LAPS]))
	v.add_child(UI.spacer(8))
	var cols := UI.hbox(22)
	v.add_child(cols)
	var halves: Array[VBoxContainer] = [UI.vbox(2), UI.vbox(2)]
	for h in halves:
		h.custom_minimum_size.x = 372
		cols.add_child(h)
	for t in Challenges.LIST.size():
		var col := halves[0] if t < 3 else halves[1]
		if t % 3 != 0:
			col.add_child(UI.spacer(6))
		var head := UI.hbox(8)
		head.add_child(UI.text(String(GameData.TRACKS[t]["name"]).to_upper(), 12, UI.ACCENT, 600))
		head.add_child(UI.text("%d/3" % Challenges.stars_on(t), 12, UI.TEXT_2, 500, false))
		col.add_child(head)
		var list := Challenges.for_track(t)
		for i in list.size():
			var done := SaveData.has_star(Challenges.key(t, i))
			var row := UI.hbox(8)
			var star := StarIcon.new()
			star.lit = done
			row.add_child(star)
			var lbl := UI.text(Challenges.text(list[i]), 12, UI.TEXT if done else UI.TEXT_2, 500, false)
			lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(lbl)
			col.add_child(row)
	v.add_child(UI.spacer(10))
	var foot := UI.hbox(16)
	v.add_child(foot)
	var back := UI.Row.new("Back", 34)
	back.custom_minimum_size.x = 200
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_pop)
	foot.add_child(back)
	var next := ""
	for su: Array in Challenges.STAR_UNLOCKS:
		if got < int(su[0]):
			next = "Next: %s at %d stars" % [SaveData.unlock_name(String(su[1])), int(su[0])]
			break
	var nl := UI.text(next if next != "" else "Every star earned. Superstar!", 13, UI.TEXT_2, 500)
	nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(nl)
	return s


## Memory card contents: trophies and best times on the left, unlocks on the right.
func _records_screen() -> Control:
	SaveData.ensure_loaded()
	var s := _screen()
	s.set_meta("wide", true)
	var card := UI.card(20)
	card.position = Vector2(24, 24)
	card.custom_minimum_size.x = 760
	s.add_child(card)
	var v := UI.vbox(0)
	card.add_child(v)
	v.add_child(UI.header("Records", "%d races  ·  %d wins" % [SaveData.races, SaveData.wins]))
	v.add_child(UI.spacer(12))
	var cols := UI.hbox(28)
	v.add_child(cols)
	var left := UI.vbox(3)
	left.custom_minimum_size.x = 250
	cols.add_child(left)
	var right := UI.vbox(3)
	right.custom_minimum_size.x = 430
	cols.add_child(right)
	left.add_child(UI.text("TROPHIES", 11, UI.ACCENT, 600))
	for i in GameData.CUPS.size():
		var h := UI.hbox(10)
		var tr := int(SaveData.trophies.get(i, 0))
		var dot := ColorRect.new()
		dot.color = SaveData.trophy_color(tr)
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		var nm := UI.text(GameData.CUPS[i]["name"], 13, UI.TEXT, 500, false)
		nm.custom_minimum_size.x = 140
		h.add_child(nm)
		h.add_child(UI.text(SaveData.trophy_name(tr) if tr > 0 else "—", 13, UI.TEXT_2, 500, false))
		left.add_child(h)
	left.add_child(UI.spacer(8))
	left.add_child(UI.text("BEST TIMES", 11, UI.ACCENT, 600))
	for t in GameData.TRACKS.size():
		var rec: Dictionary = SaveData.best.get(SaveData.track_key(t, false), {})
		var h := UI.hbox(10)
		var nm := UI.text(GameData.TRACKS[t]["name"], 13, UI.TEXT, 500, false)
		nm.custom_minimum_size.x = 160
		h.add_child(nm)
		h.add_child(UI.text(Hud.fmt_time(float(rec["time"])) if rec.size() > 0 else "—", 13, UI.TEXT_2, 500, false))
		left.add_child(h)
	right.add_child(UI.text("UNLOCKS", 11, UI.ACCENT, 600))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	right.add_child(grid)
	for u: Array in SaveData.UNLOCKS:
		var got := SaveData.is_unlocked(u[0])
		var cell := UI.vbox(1)
		cell.custom_minimum_size.x = 208
		cell.add_child(UI.text(u[1], 13, UI.TEXT if got else UI.TEXT_2, 500, false))
		var how := UI.text("Unlocked" if got else u[2], 11, UI.ACCENT if got else UI.TEXT_2, 500, false)
		how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		how.custom_minimum_size.x = 208
		cell.add_child(how)
		grid.add_child(cell)
	v.add_child(UI.spacer(14))
	var back := UI.Row.new("Back", 36)
	back.custom_minimum_size.x = 200
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_pop)
	v.add_child(back)
	return s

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
	var paint_ids: Array[int] = []
	var paint_names: Array = []
	for i in Settings.PAINTS.size():
		var p: Array = Settings.PAINTS[i]
		if p.size() < 3 or SaveData.is_unlocked(p[2]):
			paint_ids.append(i)
			paint_names.append(p[0])
	if not Settings.paint in paint_ids:
		Settings.paint = 0
	var paint := UI.Row.new("Paint", 36).set_values(paint_names, paint_ids.find(Settings.paint))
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
		Settings.paint = paint_ids[i]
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
	s.set_meta("wide", true)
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
				var kc := UI.keycap(cap)
				kc.fixed = true
				keys.add_child(kc)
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


## The front-end backdrop: the left of the picture turns into a sweeping strip of track,
## with a red and white kerb along its edge and a slow drift of flag chequers.
class Band extends Control:
	var _t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	## The kerb's x at a height: one lazy S.
	func _edge(y: float) -> float:
		return 398.0 - 26.0 * sin(y / size.y * PI * 1.15 + 0.25) - y * 0.1

	func _draw() -> void:
		var h := size.y
		const STEPS := 40
		var line := PackedVector2Array()
		for i in STEPS + 1:
			var y := h * i / STEPS
			line.append(Vector2(_edge(y), y))
		var body := line.duplicate()
		body.append(Vector2(-4, h))
		body.append(Vector2(-4, 0))
		var cols := PackedColorArray()
		for p in body:
			cols.append(Color(0.07, 0.13, 0.46, 0.93).lerp(Color(0.02, 0.04, 0.2, 0.95), p.y / h))
		draw_polygon(body, cols)
		# Drifting chequers, just visible.
		const CELL := 44.0
		var off := fmod(_t * 9.0, CELL * 2.0)
		for gx in range(-2, 11):
			for gy in range(-3, 13):
				if (gx + gy) % 2 == 0:
					continue
				var p := Vector2(gx * CELL + off - gy * 8.0, gy * CELL + off * 0.5)
				var quad := PackedVector2Array([p, p + Vector2(CELL, 0), p + Vector2(CELL - 8.0, CELL), p + Vector2(-8.0, CELL)])
				if p.x + CELL > _edge(clampf(p.y, 0.0, h)) - 6.0 or p.x + CELL > _edge(clampf(p.y + CELL, 0.0, h)) - 6.0:
					continue
				draw_colored_polygon(quad, Color(0.5, 0.65, 1.0, 0.05))
		# The kerb.
		for i in STEPS:
			var a := line[i]
			var b := line[i + 1]
			draw_colored_polygon(PackedVector2Array([a + Vector2(18, 0), b + Vector2(18, 0), b + Vector2(24, 0), a + Vector2(24, 0)]), Color(0, 0, 0, 0.35))
			draw_colored_polygon(PackedVector2Array([a - Vector2(2, 0), a + Vector2(18, 0), b + Vector2(18, 0), b - Vector2(2, 0)]), UI.OUTLINE)
			draw_colored_polygon(PackedVector2Array([a, a + Vector2(15, 0), b + Vector2(15, 0), b]), Color("e8321e") if (i / 2) % 2 == 0 else Color("f6f6fa"))
			draw_colored_polygon(PackedVector2Array([a + Vector2(2, 0), a + Vector2(5, 0), b + Vector2(5, 0), b + Vector2(2, 0)]), Color(1, 1, 1, 0.35))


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


## A five-point star: gold when earned, an outline when not.
class StarIcon extends Control:
	var lit := false

	func _ready() -> void:
		custom_minimum_size = Vector2(16, 16)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var c := size * 0.5
		var pts := PackedVector2Array()
		for i in 10:
			var r := 7.5 if i % 2 == 0 else 3.2
			var a := -PI / 2.0 + i * PI / 5.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		if lit:
			draw_colored_polygon(pts, UI.ACCENT)
		else:
			draw_colored_polygon(pts, Color(UI.OUTLINE, 0.6))
		pts.append(pts[0])
		draw_polyline(pts, UI.OUTLINE if lit else UI.MUTED, 1.5, true)

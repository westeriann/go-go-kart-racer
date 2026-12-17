class_name Menu
extends Node3D
## Title screen with a turntable racer preview, racer select and track select.

signal start_requested(racer: int, track: int)

const PLAYABLE := 4

var sel_racer := 0
var sel_track := 0
var row := 0
var _pivot: Node3D
var _preview: Kart
var _name: Label
var _blurb: Label
var _quote: Label
var _face_yaw := 0.0
var _idle_t := 3.0
var _track: Label
var _bars := {}
var _row_marks: Array[Label] = []
var _title: Label
var _t := 0.0


func _ready() -> void:
	# The turntable spins in _process, so physics interpolation must stay out of it.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.15, 0.3, 0.85)
	sm.sky_horizon_color = Color(1.0, 0.6, 0.85)
	sm.ground_horizon_color = Color(1.0, 0.6, 0.85)
	sm.ground_bottom_color = Color(0.2, 0.1, 0.3)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.65, 0.85)
	env.ambient_light_energy = 0.7
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.1
	add_child(sun)
	_pivot = Node3D.new()
	_pivot.position = Vector3(-1.6, 0, 0)
	add_child(_pivot)
	var disc := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 3.2
	dm.bottom_radius = 3.4
	dm.height = 0.3
	dm.radial_segments = 16
	disc.mesh = dm
	disc.material_override = Retro.mat(Color.WHITE, Retro.checker(Color(0.1, 0.1, 0.12), Color(0.95, 0.95, 0.95), 4, 16), Vector3(4, 4, 1), true)
	disc.position = Vector3(0, -0.15, 0)
	_pivot.add_child(disc)
	var cam := Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 2.4, 6.0), Vector3(-1.6, 1.0, 0), Vector3.UP)
	# Yaw that points the kart (and its driver's face) at the camera.
	_face_yaw = atan2(1.6, 6.0) + PI
	cam.current = true
	_build_ui()
	_refresh()
	Sfx.set_value("music_style", 0)
	Sfx.set_value("engine_on", false)


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	_title = Retro.label("POCKET ROCKET RALLY", 50, Color(1, 0.85, 0.15), 14, Color(0.6, 0.05, 0.25))
	_title.position = Vector2(24, 14)
	_title.pivot_offset = Vector2(300, 30)
	ui.add_child(_title)
	var sub := Retro.label("~ an early-2000s kart racer ~", 16, Color(0.85, 0.95, 1.0), 6)
	sub.position = Vector2(34, 76)
	ui.add_child(sub)
	var card := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.22, 0.82)
	sb.border_color = Color(1, 1, 1)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(16)
	card.add_theme_stylebox_override("panel", sb)
	card.size = Vector2(330, 260)
	card.position = Vector2(500, 112)
	ui.add_child(card)
	for r in 2:
		var mark := Retro.label(">", 26, Color(1, 0.85, 0.15), 6)
		mark.position = Vector2(10, 12 + r * 196)
		card.add_child(mark)
		_row_marks.append(mark)
	var rl := Retro.label("RACER", 13, Color(0.7, 0.85, 1.0), 4)
	rl.position = Vector2(34, 6)
	card.add_child(rl)
	_name = Retro.label("", 28, Color.WHITE, 8)
	_name.position = Vector2(34, 20)
	card.add_child(_name)
	_blurb = Retro.label("", 14, Color(1, 0.9, 0.6), 5)
	_blurb.position = Vector2(34, 56)
	card.add_child(_blurb)
	_quote = Retro.label("", 12, Color(0.85, 0.9, 1.0), 4)
	_quote.position = Vector2(34, 76)
	card.add_child(_quote)
	var stats := ["speed", "accel", "handling", "weight"]
	for i in stats.size():
		var l := Retro.label(stats[i].to_upper(), 13, Color.WHITE, 4)
		l.position = Vector2(34, 100 + i * 22)
		card.add_child(l)
		var bg := ColorRect.new()
		bg.color = Color(0.1, 0.1, 0.25)
		bg.size = Vector2(170, 12)
		bg.position = Vector2(130, 105 + i * 22)
		card.add_child(bg)
		var fill := ColorRect.new()
		fill.position = bg.position
		fill.size = Vector2(0, 12)
		card.add_child(fill)
		_bars[stats[i]] = fill
	var tl := Retro.label("TRACK", 13, Color(0.7, 0.85, 1.0), 4)
	tl.position = Vector2(34, 200)
	card.add_child(tl)
	_track = Retro.label("", 24, Color.WHITE, 8)
	_track.position = Vector2(34, 216)
	card.add_child(_track)
	var go := Retro.label("PRESS ENTER / (A) TO RACE", 20, Color(1, 1, 1), 8)
	go.position = Vector2(500, 412)
	ui.add_child(go)
	var help := Retro.label("W/UP drive  S brake  A/D steer  SPACE hop-drift  E item  Q nitro  ESC pause", 12, Color(0.85, 0.9, 1.0), 4)
	help.position = Vector2(20, 452)
	ui.add_child(help)


func _refresh() -> void:
	var r: Dictionary = GameData.RACERS[sel_racer]
	_name.text = "< %s >" % r["full"]
	_name.label_settings.font_color = r["color"]
	_blurb.text = r["blurb"]
	_quote.text = "\"%s\"" % r["quote"]
	for k in _bars:
		var v := float(r[k])
		var norm := clampf((v - 0.7) / 0.8, 0.05, 1.0) if k == "weight" else clampf((v - 0.8) / 0.45, 0.05, 1.0)
		var bar: ColorRect = _bars[k]
		bar.size.x = 170.0 * norm
		bar.color = Color(1, 0.55, 0.15).lerp(Color(0.3, 1, 0.4), norm)
	_track.text = "< %s >" % GameData.TRACKS[sel_track]["name"]
	for i in _row_marks.size():
		_row_marks[i].visible = i == row
	if _preview:
		_preview.queue_free()
	_preview = Kart.new()
	_preview.setup(r, false)
	_pivot.add_child(_preview)
	# After add_child: becoming ready would switch physics processing back on.
	_preview.set_physics_process(false)
	_preview.rig.emote("happy", 1.6)


func _process(delta: float) -> void:
	_t += delta
	_pivot.rotation.y = _face_yaw + sin(_t * 0.7) * 0.55
	if _preview:
		_preview.rig.steer = sin(_t * 0.7) * 0.4
		_preview.rig.animate(delta)
		_idle_t -= delta
		if _idle_t <= 0.0:
			_idle_t = randf_range(3.0, 5.0)
			_preview.rig.emote(["happy", "excited", "angry", "cheer"].pick_random(), 1.2)
	_title.rotation = sin(_t * 2.0) * 0.025
	_title.scale = Vector2.ONE * (1.0 + sin(_t * 4.0) * 0.02)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		row = 1 - row
		Sfx.play("select")
		_refresh()
		if row == 0:
			Sfx.chatter(float(GameData.RACERS[sel_racer]["pitch"]), "happy", 0.12)
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		var d := -1 if event.is_action_pressed("ui_left") else 1
		if row == 0:
			sel_racer = posmod(sel_racer + d, PLAYABLE)
		else:
			sel_track = posmod(sel_track + d, GameData.TRACKS.size())
		Sfx.play("select")
		_refresh()
		if row == 0:
			Sfx.chatter(float(GameData.RACERS[sel_racer]["pitch"]), "happy", 0.12)
	elif event.is_action_pressed("ui_accept"):
		Sfx.play("confirm")
		start_requested.emit(sel_racer, sel_track)

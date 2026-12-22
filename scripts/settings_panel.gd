class_name SettingsPanel
extends PanelContainer
## Settings card used by the title menu and the pause menu. Every change applies and
## saves at once, so there is no confirm step to forget.

signal closed

const PCTS := ["0%", "10%", "20%", "30%", "40%", "50%", "60%", "70%", "80%", "90%", "100%"]
const ONOFF := ["Off", "On"]

var rows: Array[UI.Row] = []
var done: UI.Row


func _init() -> void:
	var sb := UI.box(Color(UI.CARD, 0.97), 16)
	sb.set_content_margin_all(24)
	add_theme_stylebox_override("panel", sb)
	custom_minimum_size = Vector2(568, 0)
	Settings.ensure_loaded()
	var v := UI.vbox(0)
	add_child(v)
	v.add_child(UI.header("Settings", "Changes save as you make them"))
	v.add_child(UI.spacer(16))
	var cols := UI.hbox(24)
	v.add_child(cols)
	var left := UI.vbox(2)
	left.custom_minimum_size.x = 248
	var right := UI.vbox(2)
	right.custom_minimum_size.x = 248
	cols.add_child(left)
	cols.add_child(right)

	_section(left, "Sound", true)
	_volume(left, "Master", Settings.master, func(i: int) -> void: Settings.master = i * 10)
	_volume(left, "Music", Settings.music, func(i: int) -> void: Settings.music = i * 10)
	_volume(left, "Effects", Settings.effects, func(i: int) -> void: Settings.effects = i * 10)
	_section(left, "Display")
	_option(left, "Fullscreen", ONOFF, int(Settings.fullscreen), func(i: int) -> void: Settings.fullscreen = i == 1)
	_option(left, "Classic 480p", ONOFF, int(Settings.classic_480p), func(i: int) -> void: Settings.classic_480p = i == 1)
	_volume(left, "Pixelation", Settings.pixelation, func(i: int) -> void: Settings.pixelation = i * 10)

	_section(right, "Race", true)
	_option(right, "Laps", ["1", "2", "3", "4", "5"], Settings.laps - 1, func(i: int) -> void: Settings.laps = i + 1)
	_option(right, "Rivals", Settings.DIFFICULTIES, Settings.difficulty, func(i: int) -> void: Settings.difficulty = i)
	_option(right, "Driver chatter", ONOFF, int(Settings.chatter), func(i: int) -> void: Settings.chatter = i == 1)
	_option(right, "Announcer", Settings.ANNOUNCERS, Settings.announcer, func(i: int) -> void:
		Settings.announcer = i
		Voice.say("ready", true))
	_option(right, "Camera shake", ONOFF, int(Settings.shake), func(i: int) -> void: Settings.shake = i == 1)
	_option(right, "Vibration", ONOFF, int(Settings.rumble), func(i: int) -> void: Settings.rumble = i == 1)
	_option(right, "Units", ["Metric", "Imperial"], Settings.units, func(i: int) -> void: Settings.units = i)

	v.add_child(UI.spacer(20))
	var foot := UI.hbox(16)
	v.add_child(foot)
	foot.add_child(UI.hints([["← →", "Change"], ["Esc", "Back"]]))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap)
	done = UI.Row.new("Done", 36)
	done.primary = true
	done.custom_minimum_size.x = 120
	done.pressed.connect(close)
	foot.add_child(done)
	rows.append(done)


func _ready() -> void:
	# One vertical chain through both columns, so a gamepad reaches every row
	# (left and right change values, so they cannot move between columns).
	for i in rows.size():
		rows[i].focus_neighbor_bottom = rows[i].get_path_to(rows[(i + 1) % rows.size()])
		rows[i].focus_neighbor_top = rows[i].get_path_to(rows[(i - 1 + rows.size()) % rows.size()])
	UI.focus.call_deferred(rows[0])


func close() -> void:
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		Sfx.play("select")
		close()


func _section(parent: Control, title: String, first := false) -> void:
	if not first:
		parent.add_child(UI.spacer(16))
	var l := UI.section(title)
	parent.add_child(l)
	parent.add_child(UI.spacer(4))


func _option(parent: Control, label: String, values: Array, index: int, apply: Callable) -> UI.Row:
	var r := UI.Row.new(label, 32)
	r.set_values(values, index)
	r.changed.connect(func(i: int) -> void:
		apply.call(i)
		Settings.apply()
		Settings.save())
	parent.add_child(r)
	rows.append(r)
	return r


func _volume(parent: Control, label: String, value: int, apply: Callable) -> void:
	var r := _option(parent, label, PCTS, value / 10, apply)
	r.bar = true
	r.wrap_values = false

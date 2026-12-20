class_name MemCard
extends CanvasLayer
## The memory card screen, as consoles of the era showed it: a little card icon,
## a stern warning not to pull it out, a row of blocks filling up, then "complete".
## Mode "save" writes SaveData; "load" just plays the check at boot.

signal done

const DURATION := 1.5

var mode := "save"
var _t := 0.0
var _blocks: Array[ColorRect] = []
var _status: Label
var _finished := false
## Lines shown after saving, such as new unlocks.
var notes: Array[String] = []
var _v: VBoxContainer


func _init(m := "save") -> void:
	mode = m


func _ready() -> void:
	add_to_group("memcard")
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(UI.DEEP, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var card := UI.card(20)
	card.custom_minimum_size = Vector2(440, 0)
	card.position = Vector2(427 - 240, 150)
	add_child(card)
	var h := UI.hbox(20)
	card.add_child(h)
	var icon := CardIcon.new()
	icon.custom_minimum_size = Vector2(56, 72)
	h.add_child(icon)
	var v := UI.vbox(4)
	_v = v
	h.add_child(v)
	var title := "Saving data" if mode == "save" else "Checking memory card"
	v.add_child(UI.text(title.to_upper(), 20, UI.ACCENT, 600))
	var warn := "Do not remove the memory card in slot 1 or turn off the power." if mode == "save" else "Memory card in slot 1"
	var w := UI.text(warn, 13, UI.TEXT, 500)
	w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	w.custom_minimum_size.x = 340
	v.add_child(w)
	v.add_child(UI.spacer(8))
	var row := UI.hbox(4)
	v.add_child(row)
	for i in 12:
		var b := ColorRect.new()
		b.custom_minimum_size = Vector2(22, 10)
		b.color = Color(UI.OUTLINE, 0.9)
		row.add_child(b)
		_blocks.append(b)
	v.add_child(UI.spacer(4))
	_status = UI.text("", 12, UI.TEXT_2, 500)
	v.add_child(_status)
	UI.enter(card)


func _process(delta: float) -> void:
	if _finished:
		return
	_t += delta
	var lit := int(clampf(_t / DURATION, 0.0, 1.0) * _blocks.size())
	for i in _blocks.size():
		var on := i < lit
		if on and _blocks[i].color != UI.ACCENT:
			_blocks[i].color = UI.ACCENT
			if i % 3 == 0:
				Sfx.play("roulette")
	if _t >= DURATION:
		_finished = true
		if mode == "save":
			SaveData.save()
			_status.text = "Save complete."
		else:
			SaveData.ensure_loaded()
			_status.text = "Loaded %d of %d unlocks." % [SaveData.unlocked.size(), SaveData.UNLOCKS.size()]
		Sfx.play("item_get")
		var wait := 0.6
		if notes.size() > 0:
			_v.add_child(UI.spacer(8))
			for n in notes:
				var l := UI.text("NEW!  " + n, 15, UI.ACCENT, 600)
				_v.add_child(l)
			Sfx.play("fanfare")
			wait = 1.2 + 1.0 * notes.size()
		get_tree().create_timer(wait, true).timeout.connect(func() -> void:
			done.emit()
			queue_free())


## A memory card drawn in code: grey body, notched corner, label and contacts.
class CardIcon extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var body := PackedVector2Array([Vector2(0, 0), Vector2(w - 12, 0), Vector2(w, 12), Vector2(w, h), Vector2(0, h)])
		var shadow := PackedVector2Array()
		for p in body:
			shadow.append(p + Vector2(4, 4))
		draw_colored_polygon(shadow, Color(0, 0, 0, 0.5))
		draw_colored_polygon(body, Color(0.32, 0.33, 0.38))
		draw_polyline(body + PackedVector2Array([body[0]]), UI.OUTLINE, 2.0)
		draw_rect(Rect2(6, 10, w - 18, 26), Color(0.85, 0.86, 0.9))
		draw_rect(Rect2(10, 14, w - 26, 6), UI.RED)
		draw_rect(Rect2(10, 24, w - 34, 4), UI.BG)
		for i in 6:
			draw_rect(Rect2(6 + i * 7, h - 14, 4, 10), Color(0.95, 0.78, 0.25))

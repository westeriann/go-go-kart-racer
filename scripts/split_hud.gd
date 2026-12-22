class_name SplitHud
extends Control
## The compact HUD for one half of the split screen: place, lap, item, nitro and
## callouts, all scaled to a 854x240 strip.

var race: Race
var kart: Kart
var index := 0
var _place: Label
var _suffix: Label
var _lap: Label
var _tag: Label
var _item: Hud.ItemIcon
var _slot: Hud.TyreSlot
var _nitro: ColorRect
var _ink: Hud.InkBlots
var _words: Control
var _center_word: WackyText
var _last_flash := ""
var _flash_word: WackyText
var _last_flash_t := 0


func setup(r: Race, k: Kart, i: int) -> void:
	race = r
	kart = k
	index = i
	size = Vector2(854, 240)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ink = Hud.InkBlots.new()
	_ink.size = size
	_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ink)
	# Player tag and lap on the left.
	var left := UI.plate(6)
	left.position = Vector2(10, 10)
	add_child(left)
	var lv := UI.hbox(10)
	left.add_child(lv)
	_tag = UI.text("P%d" % (i + 1), 18, k.color.lightened(0.3), 600)
	lv.add_child(_tag)
	_lap = UI.text("LAP 1/3", 16, UI.TEXT, 600)
	lv.add_child(_lap)
	# Place on the right.
	var rh := UI.hbox(2)
	add_child(rh)
	rh.resized.connect(func() -> void: rh.position = Vector2(854 - 12 - rh.size.x, 0))
	_place = UI.text("1", 50, UI.ACCENT, 600)
	rh.add_child(_place)
	_suffix = UI.text("ST", 21, UI.ACCENT, 600)
	_suffix.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rh.add_child(_suffix)
	# Item and nitro along the bottom.
	_slot = Hud.TyreSlot.new()
	_slot.size = Vector2(64, 64)
	_slot.position = Vector2(8, 240 - 8 - 64)
	add_child(_slot)
	_item = Hud.ItemIcon.new()
	_item.size = Vector2(64, 64)
	_slot.add_child(_item)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(UI.OUTLINE, 0.85)
	bar_bg.position = Vector2(80, 240 - 22)
	bar_bg.size = Vector2(124, 10)
	add_child(bar_bg)
	_nitro = ColorRect.new()
	_nitro.color = Color(0.35, 0.8, 1.0)
	_nitro.position = bar_bg.position + Vector2(2, 2)
	_nitro.size = Vector2(0, 6)
	add_child(_nitro)
	_words = Control.new()
	_words.size = size
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_words)


func _process(_delta: float) -> void:
	if race == null or kart == null:
		return
	if race.mode == "battle":
		_lap.text = "%d HITS  ·  %s" % [kart.score, Hud.fmt_time(race.battle_left)]
	else:
		_lap.text = "LAP %d/%d" % [clampi(kart.raw_lap, 1, race.laps), race.laps]
	_place.text = str(kart.place)
	_suffix.text = Hud.ordinal_suffix(kart.place).to_upper()
	var shown := "" if kart.item_roll > 0.0 else kart.item
	if kart.item_roll > 0.0:
		shown = Items.INFO.keys()[int(Time.get_ticks_msec() / 70) % Items.INFO.size()]
	if _item.item != shown:
		_item.show_item(shown)
	_slot.spinning = kart.item_roll > 0.0
	_slot.full = shown != "" and not _slot.spinning
	_nitro.size.x = 120.0 * kart.nitro / 100.0
	_ink.strength = clampf(kart.ink_time / 1.2, 0.0, 1.0)


## Big centred word for this player (lap, final lap, finish, countdown).
func center(text: String, c: Color) -> void:
	if is_instance_valid(_center_word):
		_center_word.queue_free()
	_center_word = WackyText.new()
	_words.add_child(_center_word)
	_center_word.setup(text, c, 40, Vector2(427, 84), 1.0, WackyText.Style.SLAM, text.length() > 4)


## Smaller callouts from the kart (drift boosts, hits).
func flash(text: String, c: Color) -> void:
	var now := Time.get_ticks_msec()
	if text == _last_flash and now - _last_flash_t < 700:
		return
	_last_flash = text
	_last_flash_t = now
	# One callout at a time: the last one makes way.
	if is_instance_valid(_flash_word):
		_flash_word.queue_free()
	var w := WackyText.new()
	_flash_word = w
	w.blips = false
	_words.add_child(w)
	w.setup(text, c, 22, Vector2(427, 74), 0.9, -1, false)

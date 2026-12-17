extends Node
## Switches between the title menu and races.

var current: Node
var sel_racer := 0
var sel_track := 0


func _ready() -> void:
	GameInput.setup()
	_show_menu()


func _clear() -> void:
	get_tree().paused = false
	if current:
		remove_child(current)
		current.queue_free()
		current = null


func _show_menu() -> void:
	_clear()
	var m := Menu.new()
	m.sel_racer = sel_racer
	m.sel_track = sel_track
	m.start_requested.connect(func(r: int, t: int) -> void:
		sel_racer = r
		sel_track = t
		_start_race.call_deferred())
	add_child(m)
	current = m


func _start_race() -> void:
	_clear()
	var race := Race.new()
	add_child(race)
	race.setup(sel_track, sel_racer)
	race.exit_requested.connect(func(action: String) -> void: _on_exit.call_deferred(action))
	current = race


func _on_exit(action: String) -> void:
	match action:
		"retry":
			_start_race()
		"next":
			sel_track = (sel_track + 1) % GameData.TRACKS.size()
			_start_race()
		_:
			_show_menu()

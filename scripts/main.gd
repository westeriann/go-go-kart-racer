extends Node
## Switches between the title menu and races. Choices live in Settings.

var current: Node


func _ready() -> void:
	GameInput.setup()
	Settings.ensure_loaded()
	Settings.apply()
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
	m.start_requested.connect(func(r: int, t: int) -> void:
		Settings.racer = r
		Settings.track = t
		_start_race.call_deferred())
	add_child(m)
	current = m


func _start_race() -> void:
	_clear()
	var race := Race.new()
	add_child(race)
	race.setup(Settings.track, Settings.racer, {"laps": Settings.laps})
	race.exit_requested.connect(func(action: String) -> void: _on_exit.call_deferred(action))
	current = race


func _on_exit(action: String) -> void:
	match action:
		"retry":
			_start_race()
		"next":
			Settings.track = (Settings.track + 1) % GameData.TRACKS.size()
			Settings.save()
			_start_race()
		_:
			_show_menu()

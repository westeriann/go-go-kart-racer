extends Node
## Switches between the title menu and races, and runs a session: one race, a cup of
## several races with points, a time trial, a battle or the attract-mode demo.

var current: Node
## What the player picked in the menu; see Menu.start_requested.
var session := {}
## Grand Prix points so far, by racer index.
var gp_points := {}
var _booted := false


func _ready() -> void:
	GameInput.setup()
	Settings.ensure_loaded()
	SaveData.ensure_loaded()
	Settings.apply()
	_show_menu()


func _input(event: InputEvent) -> void:
	GameInput.note_device(event)


func _clear() -> void:
	get_tree().paused = false
	if current:
		remove_child(current)
		current.queue_free()
		current = null


func _show_menu() -> void:
	_clear()
	var m := Menu.new()
	m.start_requested.connect(func(cfg: Dictionary) -> void:
		session = cfg
		gp_points = {}
		session["gp_race"] = 0
		_start_race.call_deferred())
	m.demo_requested.connect(func() -> void: _start_demo.call_deferred())
	add_child(m)
	current = m
	if not _booted:
		# The boot-time memory card check, as consoles did it.
		_booted = true
		add_child(MemCard.new("load"))


func _track_for_session() -> int:
	if session.get("mode", "race") == "gp":
		var cup: Dictionary = GameData.CUPS[int(session["cup"])]
		return int(cup["tracks"][int(session["gp_race"])])
	return int(session.get("track", Settings.track))


func _start_race() -> void:
	_clear()
	var race := Race.new()
	add_child(race)
	var mode: String = session.get("mode", "race")
	var opts := {
		"mode": mode,
		"laps": Settings.laps,
		"mirror": bool(session.get("mirror", false)),
		"weather": String(session.get("weather", "default")),
		"time": String(session.get("time", "default")),
		"players": int(session.get("players", 1)),
		"racer2": int(session.get("racer2", -1)),
		"cc": Settings.speed_class,
	}
	if mode == "tt":
		opts["laps"] = 3
	if mode == "gp":
		var cup: Dictionary = GameData.CUPS[int(session["cup"])]
		var n: int = cup["tracks"].size()
		opts["cup_name"] = cup["name"]
		opts["gp_points"] = gp_points.duplicate()
		opts["gp_race"] = int(session["gp_race"]) + 1
		opts["gp_races"] = n
		opts["gp_final"] = int(session["gp_race"]) == n - 1
	race.setup(_track_for_session(), Settings.racer, opts)
	race.exit_requested.connect(func(action: String) -> void: _on_exit.call_deferred(action))
	current = race


func _start_demo() -> void:
	_clear()
	var race := Race.new()
	add_child(race)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	race.setup(rng.randi() % GameData.TRACKS.size(), rng.randi() % GameData.GRID_RACERS, {"mode": "demo", "laps": 3, "cc": 1,
		"time": Weather.TIME_KEYS[rng.randi() % Weather.TIME_KEYS.size()]})
	race.exit_requested.connect(func(_a: String) -> void: _show_menu.call_deferred())
	current = race


func _on_exit(action: String) -> void:
	var race := current as Race
	match action:
		"retry":
			if session.get("mode", "race") == "gp":
				# Restarting a cup race throws away its points, not the cup.
				pass
			_start_race()
		"next":
			var n := GameData.TRACKS.size()
			session["track"] = (int(session.get("track", Settings.track)) + 1) % n
			Settings.track = int(session["track"])
			Settings.save()
			_start_race()
		"continue":
			if race:
				for ri in race.points_gained:
					gp_points[ri] = int(gp_points.get(ri, 0)) + int(race.points_gained[ri])
			var cup: Dictionary = GameData.CUPS[int(session["cup"])]
			if int(session["gp_race"]) + 1 < cup["tracks"].size():
				session["gp_race"] = int(session["gp_race"]) + 1
				_start_race()
			else:
				_finish_cup()
		_:
			_show_menu()


## Ranks the cup, records the trophy and shows the memory card save with any unlocks.
func _finish_cup() -> void:
	var standings: Array = gp_points.keys()
	standings.sort_custom(func(a: int, b: int) -> bool:
		if gp_points[a] != gp_points[b]:
			return gp_points[a] > gp_points[b]
		return a < b)
	var place := standings.find(Settings.racer) + 1
	var fresh := SaveData.record_cup(int(session["cup"]), place)
	_show_menu()
	var mc := MemCard.new("save")
	for key in fresh:
		mc.notes.append("%s unlocked" % SaveData.unlock_name(key))
	if place >= 1 and place <= 3:
		mc.notes.push_front("%s trophy, %s" % [SaveData.trophy_name(place), GameData.CUPS[int(session["cup"])]["name"]])
	add_child(mc)

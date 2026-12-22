class_name Challenges
extends RefCounted
## Three goals per race track. Each one finished earns a star on the memory card, and
## stars unlock extras. They count in single-player races and cups of 3 laps or more
## (mirror included), and Time Trial for lap-time goals.
##
## Kinds: shortcut (every lap through the shortcut, top 3), drift (one drift this many
## seconds), win (1st at this class or faster), no_items (1st without using an item,
## at this class or faster), clean (top 3 without spinning out), tricks / bumps / rings
## (this many in one race), tt_lap (a Time Trial lap under this many seconds).

const MIN_LAPS := 3

const LIST := [
	[["shortcut", 0, "Take the Palm Grove cut every lap and finish top 3"],
		["drift", 3.0, "Hold one drift for 3 seconds"],
		["win", 2, "Win at 150cc or faster"]],
	[["tricks", 3, "Land 3 ramp tricks in one race"],
		["shortcut", 0, "Take the Old Mine every lap and finish top 3"],
		["no_items", 0, "Win without using an item"]],
	[["clean", 0, "Finish top 3 without spinning out"],
		["shortcut", 0, "Cross the Frozen Lake every lap and finish top 3"],
		["tt_lap", 19.0, ""]],
	[["bumps", 5, "Bounce off 5 gumdrops in one race"],
		["shortcut", 0, "Run Gumdrop Alley every lap and finish top 3"],
		["win", 3, "Win at 200cc"]],
	[["rings", 8, "Fly through 8 boost hoops in one race"],
		["shortcut", 0, "Take the Service Lane every lap and finish top 3"],
		["tt_lap", 17.5, ""]],
	[["drift", 4.0, "Hold one drift for 4 seconds"],
		["shortcut", 0, "Take the Graveyard Path every lap and finish top 3"],
		["no_items", 2, "Win at 150cc or faster without using an item"]],
]

## Stars needed for each extra.
const STAR_UNLOCKS := [[3, "paint_ruby"], [9, "racer_gus"], [18, "paint_star"]]


static func count() -> int:
	var n := 0
	for t in LIST:
		n += (t as Array).size()
	return n


static func for_track(track: int) -> Array:
	return LIST[track] if track >= 0 and track < LIST.size() else []


static func key(track: int, i: int) -> String:
	return "%d_%d" % [track, i]


static func text(c: Array) -> String:
	if String(c[0]) == "tt_lap":
		return "Time Trial: a lap under %s" % _time(float(c[1]))
	return String(c[2])


static func _time(t: float) -> String:
	return "%d:%04.1f" % [int(t) / 60, fmod(t, 60.0)]


static func stars_on(track: int) -> int:
	var n := 0
	for i in for_track(track).size():
		if SaveData.has_star(key(track, i)):
			n += 1
	return n


## Whether challenge `c` was met by kart `k` finishing `place` in `race`.
static func met(c: Array, k: Kart, place: int, race: Race) -> bool:
	var v := float(c[1])
	if String(c[0]) == "tt_lap":
		if race.mode != "tt":
			return false
		for t: float in k.lap_times:
			if t < v:
				return true
		return false
	if race.mode not in ["race", "gp"] or race.humans.size() != 1 or race.laps < MIN_LAPS:
		return false
	match String(c[0]):
		"shortcut": return k.shortcut_laps >= race.laps and place <= 3
		"drift": return k.best_drift >= v
		"win": return place == 1 and race.speed_class >= int(v)
		"no_items": return place == 1 and k.items_used == 0 and race.speed_class >= int(v)
		"clean": return place <= 3 and k.times_hit == 0
		"tricks": return k.tricks >= int(v)
		"bumps": return k.bumps >= int(v)
		"rings": return k.rings_hit >= int(v)
	return false


## Checks the player's race, stores new stars and returns [new challenge texts,
## new unlock keys].
static func evaluate(race: Race, k: Kart, place: int) -> Array:
	var done: Array = []
	var list := for_track(race.track_index)
	for i in list.size():
		var id := key(race.track_index, i)
		if not SaveData.has_star(id) and met(list[i], k, place, race):
			SaveData.stars.append(id)
			done.append(text(list[i]))
	var fresh: Array = []
	if not done.is_empty():
		var n := SaveData.stars.size()
		for su: Array in STAR_UNLOCKS:
			if n >= int(su[0]) and SaveData.unlock(String(su[1])):
				fresh.append(String(su[1]))
		SaveData.save()
	return [done, fresh]

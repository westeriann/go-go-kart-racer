class_name SaveData
extends RefCounted
## The "memory card": cup trophies, best times, time-trial ghosts and unlocks,
## kept in user://memcard.cfg. Static like Settings; tests point `path` elsewhere.

static var path := "user://memcard.cfg"
const GHOST_HZ := 20.0
## Unlockables: [key, name shown, how to get it].
const UNLOCKS := [
	["racer_krank", "King Krank", "Win a trophy in the Rocket Cup"],
	["racer_pixel", "Pixel Unit-7", "Win a trophy in the Comet Cup"],
	["cup_allstar", "All-Star Cup", "Win trophies in the Rocket and Comet Cups"],
	["mirror", "Mirror mode", "Win trophies in the Rocket and Comet Cups"],
	["paint_gold", "Gold Leaf paint", "Win gold in any cup"],
	["paint_prism", "Prism paint", "Win gold in the All-Star Cup"],
	["paint_ruby", "Ruby Flake paint", "Earn 3 challenge stars"],
	["racer_gus", "Gus Gearbox", "Earn 9 challenge stars"],
	["paint_star", "Superstar paint", "Earn all 18 challenge stars"],
]

static var trophies := {}     # cup index -> best finish (1 gold, 2 silver, 3 bronze)
static var best := {}         # track key -> {"time", "lap", "racer"}
static var ghosts := {}       # track key -> PackedFloat32Array of x, y, z, yaw at GHOST_HZ
static var unlocked: Array = []
static var stars: Array = []      # challenge keys, see Challenges.key()
static var races := 0
static var wins := 0
static var _loaded := false


static func ensure_loaded() -> void:
	if not _loaded:
		load_file()


static func reset() -> void:
	trophies = {}
	best = {}
	ghosts = {}
	unlocked = []
	stars = []
	races = 0
	wins = 0
	_loaded = true


static func load_file() -> void:
	reset()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	trophies = cfg.get_value("cups", "trophies", {})
	best = cfg.get_value("times", "best", {})
	ghosts = cfg.get_value("times", "ghosts", {})
	unlocked = cfg.get_value("unlocks", "keys", [])
	stars = cfg.get_value("challenges", "stars", [])
	races = cfg.get_value("stats", "races", 0)
	wins = cfg.get_value("stats", "wins", 0)


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("cups", "trophies", trophies)
	cfg.set_value("times", "best", best)
	cfg.set_value("times", "ghosts", ghosts)
	cfg.set_value("unlocks", "keys", unlocked)
	cfg.set_value("challenges", "stars", stars)
	cfg.set_value("stats", "races", races)
	cfg.set_value("stats", "wins", wins)
	cfg.save(path)


static func has_star(key: String) -> bool:
	return key in stars


static func is_unlocked(key: String) -> bool:
	return key == "" or key in unlocked


static func unlock_name(key: String) -> String:
	for u: Array in UNLOCKS:
		if u[0] == key:
			return u[1]
	return key


static func unlock_hint(key: String) -> String:
	for u: Array in UNLOCKS:
		if u[0] == key:
			return u[2]
	return ""


## Returns true if this is new.
static func unlock(key: String) -> bool:
	if is_unlocked(key):
		return false
	unlocked.append(key)
	return true


static func track_key(track: int, mirror: bool) -> String:
	return "%d%s" % [track, "m" if mirror else ""]


## Records a cup result and returns the keys it unlocked (in UNLOCKS order).
static func record_cup(cup: int, place: int) -> Array:
	if place < 1 or place > 3:
		return []
	if not trophies.has(cup) or int(trophies[cup]) > place:
		trophies[cup] = place
	var fresh: Array = []
	var want: Array = []
	if trophies.has(0):
		want.append("racer_krank")
	if trophies.has(1):
		want.append("racer_pixel")
	if trophies.has(0) and trophies.has(1):
		want.append_array(["cup_allstar", "mirror"])
	if place == 1:
		want.append("paint_gold")
	if cup == 2 and place == 1:
		want.append("paint_prism")
	for u: Array in UNLOCKS:
		if u[0] in want and unlock(u[0]):
			fresh.append(u[0])
	return fresh


## Stores a time if it beats the old one. The ghost is kept with the record.
static func record_time(key: String, total: float, lap: float, racer: int, ghost: PackedFloat32Array) -> bool:
	var old: Dictionary = best.get(key, {})
	var lap_best := minf(lap, float(old.get("lap", INF)))
	if old.is_empty() or total < float(old["time"]):
		best[key] = {"time": total, "lap": lap_best, "racer": racer}
		if ghost.size() > 0:
			ghosts[key] = ghost
		return true
	if lap_best < float(old.get("lap", INF)):
		old["lap"] = lap_best
		best[key] = old
	return false


static func trophy_name(place: int) -> String:
	return ["", "Gold", "Silver", "Bronze"][clampi(place, 0, 3)]


static func trophy_color(place: int) -> Color:
	match place:
		1: return Color(1.0, 0.8, 0.2)
		2: return Color(0.8, 0.84, 0.9)
		3: return Color(0.85, 0.5, 0.25)
	return Color(0.4, 0.45, 0.6)

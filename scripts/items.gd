class_name Items
extends RefCounted
## Item rules: names, colours and the position-weighted roulette.

const INFO := {
	"soda": ["TURBO SODA", Color(1.0, 0.45, 0.15)],
	"rocket": ["BOTTLE ROCKET", Color(1.0, 0.2, 0.25)],
	"trap": ["GUMBALL TRAP", Color(1.0, 0.4, 0.85)],
	"shield": ["BUBBLE SHIELD", Color(0.35, 0.85, 1.0)],
	"rush": ["ROCKET RUSH", Color(1.0, 0.85, 0.15)],
}


static func weights(place: int, total: int) -> Dictionary:
	var p := float(place - 1) / float(maxi(1, total - 1))
	return {
		"soda": 3.0,
		"rocket": 1.0 + 3.0 * p,
		"trap": 4.0 - 3.0 * p,
		"shield": 2.5 - 1.5 * p,
		"rush": maxf(0.0, 7.0 * p - 3.5),
	}


static func roll(place: int, total: int, rng: RandomNumberGenerator) -> String:
	var w := weights(place, total)
	var sum := 0.0
	for k in w:
		sum += w[k]
	var r := rng.randf() * sum
	for k in w:
		r -= w[k]
		if r <= 0.0:
			return k
	return "soda"

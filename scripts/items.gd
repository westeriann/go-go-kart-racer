class_name Items
extends RefCounted
## Item rules: names, colours and the position-weighted roulette.

const INFO := {
	"soda": ["TURBO SODA", Color(1.0, 0.45, 0.15)],
	"rocket": ["BOTTLE ROCKET", Color(1.0, 0.2, 0.25)],
	"trap": ["GUMBALL TRAP", Color(1.0, 0.4, 0.85)],
	"shield": ["BUBBLE SHIELD", Color(0.35, 0.85, 1.0)],
	"rush": ["ROCKET RUSH", Color(1.0, 0.85, 0.15)],
	"comet": ["HOMING COMET", Color(0.35, 0.55, 1.0)],
	"decoy": ["DECOY BOX", Color(0.95, 0.75, 0.2)],
	"shrink": ["SHRINK ZAP", Color(0.75, 0.4, 1.0)],
	"ink": ["INK SPLAT", Color(0.25, 0.25, 0.35)],
}


## Racers at the back get stronger items; the leader mostly gets defence.
static func weights(place: int, total: int) -> Dictionary:
	var p := float(place - 1) / float(maxi(1, total - 1))
	return {
		"soda": 3.0,
		"rocket": 1.0 + 3.0 * p,
		"trap": 3.0 - 2.4 * p,
		"decoy": 1.5 - 1.0 * p,
		"shield": 2.5 - 1.5 * p,
		"ink": 0.4 + 1.2 * p,
		"shrink": maxf(0.0, 2.6 * p - 1.0),
		"rush": maxf(0.0, 7.0 * p - 3.5),
		"comet": maxf(0.0, 4.0 * p - 2.6),
	}


## Battle: fighting items only.
static func battle_weights() -> Dictionary:
	return {"rocket": 4.0, "trap": 3.0, "decoy": 2.0, "shield": 2.0, "soda": 1.0, "ink": 1.0}


static func roll(place: int, total: int, rng: RandomNumberGenerator, battle := false) -> String:
	var w := battle_weights() if battle else weights(place, total)
	var sum := 0.0
	for k in w:
		sum += w[k]
	var r := rng.randf() * sum
	for k in w:
		r -= w[k]
		if r <= 0.0:
			return k
	return "soda"

## What a computer driver is like: scores out of 100, picked at random within what
## their level allows. Nobody gets 100, and the quickest are usually weaker elsewhere.
extends RefCounted

const KEYS := ["speed", "line", "steady", "aggression", "defending", "vision", "reactions", "composure", "starts"]
## The scores a level's drivers have, [lowest, highest]. Aggression isn't a skill:
## there are pushy and polite drivers at every level.
const RANGES := {
	"easy": {"skill": [15, 52], "aggression": [15, 75]},
	"medium": {"skill": [35, 74], "aggression": [20, 85]},
	"hard": {"skill": [56, 93], "aggression": [25, 92]},
}
## What's said about them: [score, above or below (points from their level's middle), words].
const GOOD := {"speed": "Fast", "line": "Neat", "steady": "Consistent", "aggression": "Aggressive",
	"defending": "Hard to pass", "vision": "Sees everything", "reactions": "Quick reactions", "composure": "Calm under pressure", "starts": "Great starts"}
const BAD := {"speed": "Not the quickest", "line": "Runs wide", "steady": "Makes mistakes", "aggression": "Polite",
	"defending": "Easy to pass", "vision": "Doesn't always see you", "reactions": "Slow reactions", "composure": "Cracks under pressure", "starts": "Slow starts"}

var level := "medium"
var ability := 0.5 # 0 to 1: their speed, from the slowest at this level to the quickest
var scores := {}


## ability: how quick they are for this level, 0 to 1.
static func make(level_key: String, quickness: float, rng: RandomNumberGenerator):
	var c := new()
	c.level = level_key if RANGES.has(level_key) else "medium"
	c.ability = clampf(quickness, 0.0, 1.0)
	var allowed: Dictionary = RANGES[c.level]
	for key: String in KEYS:
		var r: Array = allowed.aggression if key == "aggression" else allowed.skill
		# (the average of two throws: most are middling, a few stand out)
		var part := (rng.randf() + rng.randf()) * 0.5
		if key == "speed":
			part = c.ability
		elif key in ["line", "steady", "composure"]: # (speed is paid for)
			part = clampf(part - (c.ability - 0.5) * 0.35, 0.0, 1.0)
		c.scores[key] = roundi(lerpf(r[0], r[1], part))
	return c


## A score from 0 to 1.
func of(key: String) -> float:
	return float(scores[key]) / 100.0


## A few words about them: the two things that stand out most.
func words() -> String:
	var allowed: Dictionary = RANGES[level]
	var found: Array = []
	for key: String in KEYS:
		var r: Array = allowed.aggression if key == "aggression" else allowed.skill
		var out: float = (float(scores[key]) - (r[0] + r[1]) * 0.5) / (float(r[1]) - r[0])
		found.append([absf(out) + (0.05 if key == "speed" else 0.0), out > 0.0, key])
	found.sort_custom(func(a, b) -> bool: return a[0] > b[0])
	var first: String = (GOOD if found[0][1] else BAD)[found[0][2]]
	var second: String = (GOOD if found[1][1] else BAD)[found[1][2]]
	if found[1][0] < 0.12:
		return first
	return "%s%s %s" % [first, "," if found[0][1] == found[1][1] else ", but", second[0].to_lower() + second.substr(1)]

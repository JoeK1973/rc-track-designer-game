## Where every car in a race is, for the computer drivers: how far round, how far to
## the side of the racing line and how fast, now and over the last half second (a
## driver sees things their reaction time late).
extends RefCounted

const KEEP := 12
const TICK := 0.05 # s between updates

var lanes # RacingLanes
var start_index := 0
var now: Array = [] # [{id, i (line point), s (m), y (m to the side, + as steer), v (m/s), laps (so far, with the way round)}]
var past: Array = [] # now, before: the latest first
var _at := {} # id -> line point


func _init(racing_lanes, start_at: int) -> void:
	lanes = racing_lanes
	start_index = start_at


## cars: [{id, car (CarPhysics.State), laps, started (it's been over the line)}]
func update(cars: Array) -> void:
	var line = lanes.line
	var seen: Array = []
	for c in cars:
		var p := Vector2(c.car.x, c.car.y)
		var i: int = line.nearest(p, _at.get(c.id, -1))
		if line.points[i].distance_squared_to(p) > 2.5: # (put back somewhere else)
			i = line.nearest(p)
		_at[c.id] = i
		var side: Vector2 = lanes.side[i]
		var part: float = float((i - start_index + lanes.n) % lanes.n) / lanes.n
		if not c.started and part > 0.5:
			part -= 1.0
		var way := Vector2(side.y, -side.x)
		seen.append({"id": c.id, "i": i, "s": lanes.along[i] + (p - line.points[i]).dot(way), "y": (p - line.points[i]).dot(side),
			"v": c.car.vx * way.x + c.car.vy * way.y, "laps": c.laps + part})
	# How quickly each is gaining or losing speed, evened out a little.
	for k in seen.size():
		var c: Dictionary = seen[k]
		c["a"] = 0.0
		for was in now:
			if was.id == c.id:
				c.a = clampf(lerpf(was.a, (c.v - was.v) / TICK, 0.5), -12.0, 12.0)
	now = seen
	past.push_front(seen)
	if past.size() > KEEP:
		past.pop_back()


## The cars as they were so many updates ago.
func seen(ago: int) -> Array:
	return past[mini(ago, past.size() - 1)] if not past.is_empty() else []

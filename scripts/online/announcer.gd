## Race control's voice: decides what is said and beeped, and when. Fed the
## race's state every frame, it answers with what to play now; race_voice.gd
## plays it. The website's lib/online/announcer.ts is the same: change both
## together (tools/race_board_test.gd writes cases that the website checks too).
extends RefCounted

## Heats: the cars are called this far apart (s).
const RELEASE := 1.0

var _id := ""
var _left := INF
var _beeped := 99
var _called := 0
var _started := false
var _two := false
var _finished := {}
var _over := ""


## i: {id: the race's own id, name, kind: "heat" | "final" | "solo",
##  gap: the gap before it (s), left: seconds to its start or null,
##  since: seconds since its start signal or null, minutes,
##  order: car numbers in start order, standings: car numbers in race order,
##  finished: car numbers that have finished, over: null or {id, order}}
## Answers [{"say": text, "now": drop what's still being said, "next": drop only
##  what's waiting to be said (optional)} or {"beep": "tick" | "start"}].
func tick(i: Dictionary) -> Array:
	var out: Array = []
	if i.over != null and i.over.id == _id and _over != _id:
		_over = _id
		# (straight away: the finishing order says the rest)
		out.append({"say": "Race over" + (". The finishing order was %s" % _list(i.over.order) if not i.over.order.is_empty() else ""), "now": false, "next": true})
	if i.id != _id:
		_id = i.id
		_left = INF
		_beeped = 99
		_called = 0
		_started = false
		_two = false
		_finished = {}
	if i.left != null:
		var left: float = i.left
		for mark: float in [float(i.gap), 120.0, 60.0, 30.0]:
			if _left > mark and left <= mark and left > mark - 2.0:
				out.append({"say": "%s to the start of %s" % [duration(int(mark)), i.name], "now": false})
				break
		var n := ceili(left)
		if n <= 10 and n >= (3 if i.kind == "final" else 1) and n < _beeped:
			if _beeped > 10:
				out.append({"say": "", "now": true}) # quiet for the beeps
			out.append({"beep": "tick"})
			_beeped = n
		_left = left
	if i.since == null or i.since < 0.0:
		return out
	var since: float = i.since
	if i.kind == "final":
		if not _started and since < 2.0:
			out.append({"beep": "start"})
		_started = true
	else:
		while _called < i.order.size() and since >= _called * RELEASE:
			if since < (_called + 1) * RELEASE + 0.5: # (not the ones missed)
				out.append({"say": "Go" if i.kind == "solo" else str(i.order[_called]), "now": true})
			_called += 1
	if i.over != null:
		return out
	var two: float = i.minutes * 60.0 - 120.0
	if two > 0.0 and since >= two and not _two:
		_two = true
		if since < two + 5.0:
			out.append({"say": "2 minutes left" + (". The order is %s" % _list(i.standings) if i.kind != "solo" else ""), "now": false})
	_finishers(i.finished, out)
	return out


func _finishers(cars: Array, out: Array) -> void:
	for car in cars:
		if not _finished.has(car):
			_finished[car] = true
			out.append({"say": "Car %d finished" % car, "now": false})


static func _list(cars: Array) -> String:
	return ", ".join(cars.map(func(c) -> String: return str(c)))


## "2 minutes", "1 minute 30 seconds"
static func duration(seconds: int) -> String:
	var parts: PackedStringArray = []
	var m := seconds / 60
	if m > 0:
		parts.append("%d minute%s" % [m, "" if m == 1 else "s"])
	if seconds % 60 > 0:
		parts.append("%d seconds" % (seconds % 60))
	return " ".join(parts)

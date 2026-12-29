## What the race information board, the TV and the announcer have to say about
## a race event: race numbers, start orders, predicted results. The website
## has the same in lib/online/raceBoard.ts: change both together
## (tools/race_board_test.gd writes cases that the website checks too).
extends RefCounted

const RaceEvent = preload("res://scripts/online/race_event.gd")


## The number a race is known by: the heat, or for finals the order they run
## in (with five finals the E final is 1 and the A final 5).
static func race_number(ev: Dictionary, race: Dictionary) -> int:
	if race.kind != "final":
		return int(race.heat)
	var order: Array = [] # (an A final's legs share a number)
	for turn in RaceEvent.final_plan(ev):
		if not order.has(turn[0]):
			order.append(turn[0])
	return order.find_custom(func(i: int) -> bool: return ev.finals[i].cls == race.cls and ev.finals[i].letter == race.letter) + 1


## The round; for finals, the leg.
static func round_number(race: Dictionary) -> int:
	return int(race.leg) if race.kind == "final" else int(race.round)


## What the announcer calls a race.
static func spoken_name(race: Dictionary) -> String:
	var tag: String = race.get("tag", "")
	match race.kind:
		"seed":
			return "Seeding Heat %d" % race.heat + (", " + tag if tag != "" else "")
		"qual":
			return "Heat %d" % race.heat + (", " + tag if tag != "" else "")
	return (tag + " " if tag != "" else "") + "%s Final" % race.letter + (", leg %d" % race.leg if int(race.get("legs", 1)) > 1 else "")


## A driver's car number in a race: their place in its list.
static func car_number(race: Dictionary, id: String) -> int:
	return race.drivers.find(id) + 1


## Who starts in what order. Round 1 (and seeding): car 1, 2, 3 and so on.
## Later rounds: the fastest so far first. Finals: their grid, as listed.
static func start_order(ev: Dictionary, race: Dictionary) -> Array:
	if race.kind != "qual" or int(race.round) <= 1:
		return race.drivers.duplicate()
	return RaceEvent.qualifying_table(ev, race.cls).map(func(r) -> String: return r.id).filter(func(id) -> bool: return race.drivers.has(id))


## The result a car is heading for: {laps, time}, or null before its first
## lap. cross: its race time when it finished its last lap; total: the race's
## length in seconds.
static func predict(laps: int, cross: float, total: float):
	if laps <= 0 or cross <= 0.0:
		return null
	if cross >= total:
		return {"laps": laps, "time": cross}
	var average := cross / laps
	var more := ceili((total - cross) / average - 1e-9)
	return {"laps": laps + more, "time": cross + more * average}


## Where these results ({id: {laps, time}}) for race number index would put a
## driver: overall so far in qualifying ("split"), this round ("round by
## round"), or in the seeding run. 0: nowhere, as in finals.
static func place(ev: Dictionary, index: int, results: Dictionary, id: String) -> int:
	var race: Dictionary = ev.races[index]
	if race.kind == "final" or not results.has(id):
		return 0
	var split: bool = race.kind == "qual" and ev.config.ranking != "rounds"
	var best := {}
	for driver in results:
		best[driver] = {"id": driver, "laps": results[driver].laps, "time": results[driver].time}
	for i in ev.races.size():
		var r: Dictionary = ev.races[i]
		if i == index or r.kind != race.kind or r.cls != race.cls or r.results == null or (not split and r.round != race.round):
			continue
		for x in r.results:
			if int(x.laps) > 0 and (not best.has(x.id) or RaceEvent._better(x, best[x.id])):
				best[x.id] = x
	var rows := best.values()
	rows.sort_custom(RaceEvent._better)
	for i in rows.size():
		if rows[i].id == id:
			return i + 1
	return 0


## The TV's rows for cars in race order.
## cars: [{id, car, name, laps, cross, best}] (cross and best in seconds, or
## below 0 when there isn't one); total: the race's seconds, 0 if it's run
## over laps; ev and index: its place in a race event, or null.
static func rows(cars: Array, total: float, ev = null, index := -1) -> Array:
	var results := {}
	for c in cars:
		var p = predict(c.laps, c.cross, total) if total > 0.0 else null
		if p != null:
			results[c.id] = p
	var out: Array = []
	for c in cars:
		var p = results.get(c.id)
		var at := place(ev, index, results, c.id) if ev != null and index >= 0 else 0
		out.append({"car": c.car, "name": c.name,
			"predicted": "%d / %.2f" % [p.laps, p.time] if p != null else "",
			"place": "P%d" % at if at > 0 else "",
			"average": "%.2f" % (c.cross / c.laps) if c.laps > 0 and c.cross > 0.0 else "",
			"best": "%.2f" % c.best if c.best > 0.0 else ""})
	return out


## The rows before a race: its cars in start order.
static func line_up(ev: Dictionary, race: Dictionary) -> Array:
	return start_order(ev, race).map(func(id) -> Dictionary:
		return {"car": car_number(race, id), "name": RaceEvent.entry_name(ev, id), "predicted": "", "place": "", "average": "", "best": ""})

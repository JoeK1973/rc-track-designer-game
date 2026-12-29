## The rules of a race event (heats, qualifying, finals), on a plain
## dictionary the host sends to everyone in the room and saves to Firestore
## (raceEvents). The website has the same rules in lib/online/raceEvent.ts:
## change both together (tools/race_event_test.gd writes test cases that the
## website's test checks too).
##
## An event:
##   {config, entries: [{id, name, classes, ai}], stage, heats: [{cls, drivers: [ids]}],
##    races: [race], finals: [{cls, letter, drivers: [ids]}], current: index of the next race}
## A race:
##   {kind: "seed"|"qual"|"final", cls, tag, round, heat, letter, leg, minutes,
##    drivers: [ids], results: null | [{id, laps, time}]}
## A result is laps completed and the race time (s) of the crossing that
## finished them; a driver who didn't run has no result.
## Stages: setup -> (seeding) -> qualifying -> break -> finals -> done.
##
## A meeting has one or more car classes (config.classes), each with its own
## heats, table and finals; a driver can be in several. Every round runs all
## the classes' heats; the finals go lowest letter first, the A finals last.
## tag: the class's name, only when there's more than one.
##
## With config.fill, computer drivers (entries with an "ai" level, each in one
## class) fill every heat up to config.heatSize while the meeting is set up. They
## then race it like anyone else; the host's game drives them. A race that
## only has computer drivers isn't run (see paper_results).
##
## config.limits: the host's rules for a class's cars: {minFdr} or {tyres}.
##
## Events from before classes (saved ones, or an older host's) are brought up
## to date by upgrade(): their one class is "".
extends RefCounted

const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const MAX_HEAT := 8
const CLASS_NAMES := {"beginner": "Beginner", "club": "Club", "pro": "Pro 17.5T", "modified": "Modified", "frontie": "Frontie", "mtc": "MTC",
	"f1": "F1 Modern", "classic": "Formula Classic", "tc5": "1:5 Touring", "hatch5": "1:5 4WD Hatch", "tour5": "1:5 4WD Touring"}
## The classes whose gearing (FDR) can be limited, and between what.
const GEARED := ["beginner", "club", "pro", "modified", "frontie", "mtc"]
const FDR_LEAST := 3.5
const FDR_MOST := 9.0
## The ones that can be held to one kind of tyre.
const TYRED := ["classic"]
const LEVELS := ["easy", "medium", "hard"]
const COMPUTER_NAMES := ["Max", "Lena", "Ravi", "Sofia", "Tom", "Ella", "Kenji", "Nina", "Oscar", "Maya", "Hugo", "Ines",
	"Leo", "Zara", "Finn", "Clara", "Marco", "Aisha", "Noah", "Freya", "Diego", "Petra", "Sean", "Yuki",
	"Bruno", "Alma", "Karl", "Tess", "Omar", "Greta", "Luca", "Edie"]

const DEFAULT_CONFIG := {
	"rounds": 3, # qualifying rounds
	"heatMinutes": 5,
	"ranking": "split", # "split": best single result; "rounds": points per round
	"countBest": 2, # rounds that count (round by round)
	"seeding": false, # a seeding run in random heats sets the qualifying heats
	"seedMinutes": 2,
	"finalSize": 8,
	"finalMinutes": 5,
	"bumpUps": false,
	"bumpCount": 2,
	"aLegs": 1,
	"aCountBest": 1,
	"breakOn": false, # a timed comfort break before the finals
	"breakMinutes": 10,
	"gapSeconds": 120, # from the end of a race to the start of the next
	"heatSize": 8, # the most in a heat
	"fill": false, # computer drivers in the empty places
	"fillLevel": "medium", # how good a new one is
}


## entries: [{id, name, classes (missing: the first class)}].
static func new_event(entries: Array, config: Dictionary = {}) -> Dictionary:
	var ev := {"config": clean_config(config), "entries": [], "stage": "setup", "heats": [], "races": [], "finals": [], "current": 0}
	for e in entries:
		var into: Array = [ev.config.classes[0]]
		if e.get("classes") is Array:
			into = ev.config.classes.filter(func(c) -> bool: return e.classes.has(c))
		ev.entries.append({"id": str(e.id), "name": str(e.get("name", "Driver")), "classes": into})
	allocate(ev, _people(ev))
	return ev


## An event as it's kept or sent now, from one of any age.
static func upgrade(ev: Dictionary) -> Dictionary:
	var old: bool = not (ev.config.get("classes") is Array)
	if old:
		ev.config = ev.config.duplicate()
		ev.config.classes = [""]
		ev.config.limits = {}
		ev.config.heatSize = 6
		ev.config.fill = false
		ev.config.fillLevel = "medium"
		for e in ev.entries:
			e["classes"] = [""]
	ev.heats = ev.heats.map(func(h) -> Dictionary:
		return {"cls": "", "drivers": h} if h is Array else {"cls": str(h.get("cls", "")), "drivers": h.get("drivers", [])})
	for r in ev.races + ev.finals:
		if not r.has("cls"):
			r["cls"] = ""
	for r in ev.races:
		if not r.has("tag"):
			r["tag"] = ""
	return ev


## Config with every value in range (missing values take the defaults).
static func clean_config(c: Dictionary) -> Dictionary:
	var out := DEFAULT_CONFIG.duplicate()
	for k in out:
		if c.has(k) and typeof(c[k]) in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_STRING]:
			out[k] = c[k]
	out.rounds = clampi(int(out.rounds), 1, 10)
	out.heatMinutes = clampi(int(out.heatMinutes), 1, 30)
	out.ranking = "rounds" if out.ranking == "rounds" else "split"
	out.countBest = clampi(int(out.countBest), 1, out.rounds)
	out.seeding = out.seeding == true
	out.seedMinutes = clampi(int(out.seedMinutes), 1, 10)
	out.finalSize = clampi(int(out.finalSize), 2, MAX_HEAT)
	out.finalMinutes = clampi(int(out.finalMinutes), 1, 30)
	out.bumpUps = out.bumpUps == true
	out.bumpCount = clampi(int(out.bumpCount), 1, out.finalSize - 1)
	out.aLegs = clampi(int(out.aLegs), 1, 5)
	out.aCountBest = clampi(int(out.aCountBest), 1, out.aLegs)
	out.breakOn = out.breakOn == true
	out.breakMinutes = clampi(int(out.breakMinutes), 1, 60)
	out.gapSeconds = clampi(roundi(float(out.gapSeconds) / 30.0) * 30, 30, 600)
	out.heatSize = clampi(int(out.heatSize), 2, MAX_HEAT)
	out.fill = out.fill == true
	out.fillLevel = out.fillLevel if out.fillLevel in LEVELS else "medium"
	# (in the order the game lists them, whichever way they were ticked)
	var wanted: Array = c.classes if c.get("classes") is Array else []
	out["classes"] = ([""] if wanted == [""] else CLASS_NAMES.keys().filter(func(k) -> bool: return wanted.has(k)))
	if out.classes.is_empty():
		out.classes = ["club"]
	out["limits"] = {}
	for cls in out.classes:
		var given = c.limits.get(cls) if c.get("limits") is Dictionary else null
		if not (given is Dictionary):
			continue
		var fdr = given.get("minFdr")
		if cls in GEARED and (fdr is float or fdr is int) and float(fdr) > FDR_LEAST:
			var tenths := roundi(minf(float(fdr), FDR_MOST) * 10.0)
			out.limits[cls] = {"minFdr": tenths / 10 if tenths % 10 == 0 else tenths / 10.0}
		elif cls in TYRED and given.get("tyres") in ["foam", "rubber"]:
			out.limits[cls] = {"tyres": given.tyres}
	return out


## The host's rules for a class's cars ({} when there aren't any).
static func limits_for(ev: Dictionary, cls: String) -> Dictionary:
	var all = ev.config.get("limits")
	return all.get(cls, {}) if all is Dictionary else {}


## They're said the same way everywhere: "FDR 4.5 or higher".
static func limits_text(limits: Dictionary) -> String:
	if limits.has("minFdr"):
		return "FDR %.1f or higher" % float(limits.minFdr)
	if limits.has("tyres"):
		return "%s tyres only" % str(limits.tyres)
	return ""


static func class_name_of(cls: String) -> String:
	return CLASS_NAMES.get(cls, "")


static func entry(ev: Dictionary, id: String):
	for e in ev.entries:
		if e.id == id:
			return e
	return null


static func is_computer(ev: Dictionary, id: String) -> bool:
	var e = entry(ev, id)
	return e != null and e.has("ai")


## The ids of the people entered (not the computer's drivers).
static func _people(ev: Dictionary) -> Array:
	return ev.entries.filter(func(e) -> bool: return not e.has("ai")).map(func(e) -> String: return e.id)


## Everyone in a class (null: the first one).
static func _in_class(ev: Dictionary, cls = null) -> Array:
	var which = cls if cls != null else ev.config.classes[0]
	return ev.entries.filter(func(e) -> bool: return e.classes.has(which))


static func entry_name(ev: Dictionary, id: String) -> String:
	for e in ev.entries:
		if e.id == id:
			return e.name
	return "Driver"


## Heats for drivers in order fastest first: as even as possible, at most
## `size` each, the fastest drivers in the last heat.
static func heats_from_order(order: Array, size := MAX_HEAT) -> Array:
	var n := order.size()
	if n == 0:
		return []
	var count := ceili(n / float(size))
	var heats: Array = []
	var at := 0
	for h in count:
		var take := n / count + (1 if h < n % count else 0)
		heats.append(order.slice(at, at + take))
		at += take
	heats.reverse()
	return heats


## Sets the qualifying heats from an order: each class takes its own drivers from it.
static func allocate(ev: Dictionary, order: Array) -> void:
	ev.heats = []
	for cls in ev.config.classes:
		var ids := _in_class(ev, cls).map(func(e) -> String: return e.id)
		_add_heats(ev, cls, order.filter(func(id) -> bool: return ids.has(id)))
	_fill(ev)


static func _add_heats(ev: Dictionary, cls: String, order: Array) -> void:
	for drivers in heats_from_order(order, ev.config.heatSize):
		ev.heats.append({"cls": cls, "drivers": drivers})


static func allocate_random(ev: Dictionary, rng: RandomNumberGenerator) -> void:
	var ids: Array = _people(ev) if ev.stage == "setup" else ev.entries.map(func(e) -> String: return e.id)
	_shuffle(ids, rng)
	allocate(ev, ids)


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


## While setting up: computer drivers in the empty places of every heat with
## somebody in it (or none, if they're not wanted). One that's there already
## stays, or moves to another heat of its class, so its level is kept.
static func _fill(ev: Dictionary) -> void:
	if ev.stage != "setup":
		return
	var size: int = ev.config.heatSize
	var placed := {}
	for h in ev.heats:
		var people: Array = h.drivers.filter(func(id) -> bool: return not is_computer(ev, id))
		var bots: Array = h.drivers.filter(func(id) -> bool: return is_computer(ev, id))
		var room: int = maxi(0, size - people.size()) if ev.config.fill and not people.is_empty() else 0
		h.drivers = people + bots.slice(0, room)
		for id in h.drivers:
			placed[id] = true
	ev.heats = ev.heats.filter(func(h) -> bool: return not h.drivers.is_empty())
	var spare: Array = ev.entries.filter(func(e) -> bool: return e.has("ai") and not placed.has(e.id))
	ev.entries = ev.entries.filter(func(e) -> bool: return not e.has("ai") or placed.has(e.id))
	if not ev.config.fill:
		return
	for h in ev.heats:
		while h.drivers.size() < size:
			var own: Array = spare.filter(func(e) -> bool: return e.classes == [h.cls])
			var bot: Dictionary
			if not own.is_empty():
				bot = own[0]
				spare.erase(bot)
			else:
				bot = _new_computer(ev, h.cls, spare)
			ev.entries.append(bot)
			h.drivers.append(bot.id)


static func _new_computer(ev: Dictionary, cls: String, spare: Array) -> Dictionary:
	var n := 1
	while (ev.entries + spare).any(func(e) -> bool: return e.id == "ai%d" % n):
		n += 1
	var again := (n - 1) / COMPUTER_NAMES.size()
	return {"id": "ai%d" % n, "name": COMPUTER_NAMES[(n - 1) % COMPUTER_NAMES.size()] + (" %d" % (again + 1) if again > 0 else "") + " (AI)",
		"classes": [cls], "ai": ev.config.fillLevel}


## New settings, while setting up. The heats stay as they are unless the
## classes or the size of a heat change.
static func set_config(ev: Dictionary, config: Dictionary) -> void:
	if ev.stage != "setup":
		return
	var was: Dictionary = ev.config
	ev.config = clean_config(config)
	if ev.config.fillLevel != was.fillLevel:
		set_all_levels(ev, ev.config.fillLevel)
	if ev.config.classes == was.classes and ev.config.heatSize == was.heatSize:
		_fill(ev)
		return
	for e in ev.entries:
		if e.has("ai"):
			continue
		var had: bool = not e.classes.is_empty()
		e.classes = ev.config.classes.filter(func(c) -> bool: return e.classes.has(c))
		if had and e.classes.is_empty():
			e.classes = [ev.config.classes[0]]
	allocate(ev, _people(ev))


## Someone new in the room while it's being set up: into the first class.
static func add_person(ev: Dictionary, id: String, called: String) -> void:
	if ev.stage == "setup" and entry(ev, id) == null:
		ev.entries.append({"id": id, "name": called, "classes": []})
		enter(ev, id, ev.config.classes[0], true)


## A driver goes in for a class, or comes out of it (while setting up).
static func enter(ev: Dictionary, id: String, cls: String, on: bool) -> bool:
	var who = entry(ev, id)
	if ev.stage != "setup" or who == null or who.has("ai") or not ev.config.classes.has(cls) or who.classes.has(cls) == on:
		return false
	who.classes = ev.config.classes.filter(func(c) -> bool: return on if c == cls else who.classes.has(c))
	var own: Array = ev.heats.filter(func(h) -> bool: return h.cls == cls)
	if not on:
		for h in own:
			h.drivers.erase(id)
		_fill(ev)
		return true
	var best = null
	var fewest: int = ev.config.heatSize
	for h in own:
		var n: int = h.drivers.filter(func(d) -> bool: return not is_computer(ev, d)).size()
		if n < fewest:
			fewest = n
			best = h
	if best != null:
		best.drivers.insert(fewest, id) # (after the people, before the computer's)
	else:
		# All full: one more heat, evened out.
		var order: Array = []
		for i in range(own.size() - 1, -1, -1):
			order.append_array(own[i].drivers.filter(func(d) -> bool: return not is_computer(ev, d)))
		order.append(id)
		var all: Array = ev.heats
		ev.heats = []
		for c in ev.config.classes:
			if c == cls:
				_add_heats(ev, cls, order)
			else:
				ev.heats.append_array(all.filter(func(h) -> bool: return h.cls == c))
	_fill(ev)
	return true


## How good a computer driver is (any time but while it's racing: the host sees to that).
static func set_level(ev: Dictionary, id: String, level: String) -> bool:
	var who = entry(ev, id)
	if who == null or not who.has("ai") or not level in LEVELS:
		return false
	who.ai = level
	return true


## The level of all of them, and of any that come later.
static func set_all_levels(ev: Dictionary, level: String) -> void:
	if level in LEVELS:
		ev.config.fillLevel = level
		for e in ev.entries:
			if e.has("ai"):
				e.ai = level


## Moves a driver to another heat of the same class (setup, or before the first
## qualifying result after seeding). heat == heats.size() makes a new heat. from:
## the heat they're in (below 0: the first they're found in). False if it can't
## be done. A computer driver gives up its place to someone.
static func move_driver(ev: Dictionary, id: String, heat: int, from := -1) -> bool:
	if from < 0:
		from = ev.heats.find_custom(func(h) -> bool: return h.drivers.has(id))
	if not can_edit_heats(ev) or heat < 0 or heat > ev.heats.size() or from < 0 or from >= ev.heats.size() or from == heat:
		return false
	var old: Dictionary = ev.heats[from]
	if not old.drivers.has(id) or is_computer(ev, id):
		return false
	if heat < ev.heats.size():
		var to: Dictionary = ev.heats[heat]
		if to.cls != old.cls:
			return false
		var bots: Array = to.drivers.filter(func(d) -> bool: return is_computer(ev, d))
		if to.drivers.size() >= ev.config.heatSize:
			if bots.is_empty():
				return false
			to.drivers.erase(bots[-1])
			old.drivers.append(bots[-1])
		to.drivers.append(id)
	else:
		var after := from
		while after + 1 < ev.heats.size() and ev.heats[after + 1].cls == old.cls:
			after += 1
		ev.heats.insert(after + 1, {"cls": old.cls, "drivers": [id]})
	old.drivers.erase(id)
	ev.heats = ev.heats.filter(func(h) -> bool: return not h.drivers.is_empty())
	_fill(ev)
	_rebuild_qualifying(ev)
	return true


static func can_edit_heats(ev: Dictionary) -> bool:
	if ev.stage == "setup":
		return true
	return ev.stage == "qualifying" and not ev.races.any(func(r) -> bool: return r.kind == "qual" and r.results != null)


## Drops a driver who left: out of the heats and any race not yet run.
static func remove_driver(ev: Dictionary, id: String) -> void:
	ev.entries = ev.entries.filter(func(e) -> bool: return e.id != id)
	for h in ev.heats:
		h.drivers.erase(id)
	ev.heats = ev.heats.filter(func(h) -> bool: return not h.drivers.is_empty())
	_fill(ev)
	for i in range(ev.current, ev.races.size()):
		ev.races[i].drivers.erase(id)
	for f in ev.finals:
		if ev.stage != "finals" or not _final_started(ev, f):
			f.drivers.erase(id)


static func _final_started(ev: Dictionary, f: Dictionary) -> bool:
	return ev.races.any(func(r) -> bool: return r.kind == "final" and r.cls == f.cls and r.letter == f.letter and r.results != null)


## Starts the event: the seeding run or the first qualifying round.
static func start(ev: Dictionary, rng: RandomNumberGenerator) -> void:
	if ev.stage != "setup" or ev.heats.is_empty():
		return
	ev.races = []
	ev.current = 0
	if ev.config.seeding:
		var h := 1
		for cls in ev.config.classes:
			# Dealt out, people first, so there's somebody in every heat.
			var people: Array = _in_class(ev, cls).filter(func(e) -> bool: return not e.has("ai")).map(func(e) -> String: return e.id)
			var bots: Array = _in_class(ev, cls).filter(func(e) -> bool: return e.has("ai")).map(func(e) -> String: return e.id)
			_shuffle(people, rng)
			_shuffle(bots, rng)
			var heats: Array = range(ceili((people.size() + bots.size()) / float(ev.config.heatSize))).map(func(_i) -> Array: return [])
			var at := 0
			for id in people + bots:
				heats[at % heats.size()].append(id)
				at += 1
			for heat in heats:
				ev.races.append(_race(ev, "seed", cls, 1, h, "", 1, ev.config.seedMinutes, heat))
				h += 1
		ev.stage = "seeding"
	else:
		ev.stage = "qualifying"
		_rebuild_qualifying(ev)


static func _race(ev: Dictionary, kind: String, cls: String, round: int, heat: int, letter: String, leg: int, minutes: int, drivers: Array) -> Dictionary:
	return {"kind": kind, "cls": cls, "tag": class_name_of(cls) if ev.config.classes.size() > 1 else "", "round": round, "heat": heat,
		"letter": letter, "leg": leg, "minutes": minutes, "drivers": drivers.duplicate(), "results": null}


## The qualifying races from the heats: every round, heat by heat.
static func _rebuild_qualifying(ev: Dictionary) -> void:
	if ev.stage != "qualifying":
		return
	ev.races = ev.races.filter(func(r) -> bool: return r.kind != "qual")
	for round in range(1, ev.config.rounds + 1):
		var h := 1
		for heat in ev.heats:
			ev.races.append(_race(ev, "qual", heat.cls, round, h, "", 1, ev.config.heatMinutes, heat.drivers))
			h += 1


static func next_race(ev: Dictionary):
	return ev.races[ev.current] if ev.current < ev.races.size() else null


static func race_title(race: Dictionary) -> String:
	var tag: String = race.get("tag", "")
	match race.kind:
		"seed":
			return "Seeding · Heat %d" % race.heat + (" · " + tag if tag != "" else "")
		"qual":
			return "Qualifying round %d · Heat %d" % [race.round, race.heat] + (" · " + tag if tag != "" else "")
	var title: String = (tag + " " if tag != "" else "") + "%s Final" % race.letter
	return title + (" · Leg %d" % race.leg if race.get("legs", 1) > 1 else "")


## Records the results of the current race and moves the event on.
static func record(ev: Dictionary, results: Array) -> void:
	var race = next_race(ev)
	if race == null:
		return
	race.results = []
	for r in results:
		if race.drivers.has(str(r.id)):
			race.results.append({"id": str(r.id), "laps": int(r.laps), "time": float(r.time)})
	race.results.sort_custom(_better)
	ev.current += 1
	if ev.current < ev.races.size():
		return
	match ev.stage:
		"seeding":
			ev.heats = []
			for cls in ev.config.classes:
				_add_heats(ev, cls, seeding_order(ev, cls))
			ev.stage = "qualifying"
			_rebuild_qualifying(ev)
		"qualifying":
			_make_finals(ev)
			ev.stage = "break"
		"finals":
			_next_final(ev, race)


## a before b: more laps, then the earlier time (exact ties: by driver id,
## so the game and the website always agree).
static func _better(a: Dictionary, b: Dictionary) -> bool:
	if int(a.laps) != int(b.laps):
		return int(a.laps) > int(b.laps)
	if float(a.time) != float(b.time):
		return float(a.time) < float(b.time)
	return str(a.get("id", "")) < str(b.get("id", ""))


## A result for comparing: none counts as no laps.
static func _or_none(r) -> Dictionary:
	return r if r is Dictionary else {"laps": 0, "time": INF}


static func _result_in(race: Dictionary, id: String):
	if race.results == null:
		return null
	for r in race.results:
		if r.id == id:
			return r
	return null


## Finishing position (1 = won) in a race, or 0 if the driver had no result.
static func _position(race: Dictionary, id: String) -> int:
	if race.results == null:
		return 0
	for i in race.results.size():
		if race.results[i].id == id:
			return i + 1
	return 0


static func seeding_order(ev: Dictionary, cls = null) -> Array:
	var which: String = cls if cls != null else ev.config.classes[0]
	var rows: Array = _in_class(ev, which).map(func(e) -> Dictionary:
		var best = null
		for race in ev.races:
			if race.kind == "seed" and race.cls == which:
				var r = _result_in(race, e.id)
				if r != null:
					best = r
		var row: Dictionary = _or_none(best).duplicate()
		row["id"] = e.id
		return row)
	rows.sort_custom(_better)
	return rows.map(func(r) -> String: return r.id)


## A class's qualifying table, best first (null: the first class's):
## [{id, name, results: [result or null per round], best, points (round by round), counted}]
static func qualifying_table(ev: Dictionary, cls = null) -> Array:
	var cfg: Dictionary = ev.config
	var which: String = cls if cls != null else cfg.classes[0]
	var rounds: int = cfg.rounds
	var entered := _in_class(ev, which)
	var n: int = entered.size()
	var rows: Array = []
	for e in entered:
		var row := {"id": e.id, "name": e.name, "results": [], "positions": [], "best": null, "points": 0, "counted": []}
		for round in range(1, rounds + 1):
			row.results.append(null)
			row.positions.append(0)
		rows.append(row)
	for round in range(1, rounds + 1):
		# Everyone who ran this round, across its heats, ranked together.
		var all: Array = []
		for race in ev.races:
			if race.kind == "qual" and race.cls == which and race.round == round and race.results != null:
				all.append_array(race.results)
		all.sort_custom(_better)
		for i in all.size():
			for row in rows:
				if row.id == all[i].id:
					row.results[round - 1] = all[i]
					row.positions[round - 1] = i + 1
	for row in rows:
		for r in row.results:
			if r != null and (row.best == null or _better(r, row.best)):
				row.best = r
		var pts: Array = row.positions.map(func(p: int) -> int: return p if p > 0 else n + 1)
		var order: Array = range(rounds)
		order.sort_custom(func(a, b) -> bool: return pts[a] < pts[b] or (pts[a] == pts[b] and a < b))
		row.counted = order.slice(0, cfg.countBest)
		row.points = 0
		for i in row.counted:
			row.points += pts[i]
	if cfg.ranking == "rounds":
		rows.sort_custom(func(a, b) -> bool:
			if a.points != b.points:
				return a.points < b.points
			var x := _or_none(a.best)
			var y := _or_none(b.best)
			if _better(x, y) != _better(y, x):
				return _better(x, y)
			return a.id < b.id)
	else:
		rows.sort_custom(func(a, b) -> bool: return _compare_split(a, b))
	return rows


## Split: best result, then the next best, and so on.
static func _compare_split(a: Dictionary, b: Dictionary) -> bool:
	var ra: Array = a.results.filter(func(r) -> bool: return r != null)
	var rb: Array = b.results.filter(func(r) -> bool: return r != null)
	ra.sort_custom(_better)
	rb.sort_custom(_better)
	for i in maxi(ra.size(), rb.size()):
		var x := _or_none(ra[i] if i < ra.size() else null)
		var y := _or_none(rb[i] if i < rb.size() else null)
		if _better(x, y):
			return true
		if _better(y, x):
			return false
	return a.id < b.id


## Finals from each class's qualifying order: A first. With bump-ups, every
## final but the lowest keeps places for drivers bumped up from the one below.
static func _make_finals(ev: Dictionary) -> void:
	ev.finals = []
	for cls in ev.config.classes:
		var order: Array = qualifying_table(ev, cls).map(func(r) -> String: return r.id)
		if order.is_empty():
			continue
		for f in final_split(order, ev.config):
			ev.finals.append({"cls": cls, "letter": f.letter, "drivers": f.drivers})


static func final_split(order: Array, cfg: Dictionary) -> Array:
	var n := order.size()
	var size: int = cfg.finalSize
	var direct: int = size - (cfg.bumpCount if cfg.bumpUps else 0)
	var count := 1 if n <= size else 1 + ceili((n - size) / float(direct))
	count = mini(count, LETTERS.length())
	var finals: Array = []
	var at := 0
	for i in count:
		var take := direct if i < count - 1 else n - at
		finals.append({"letter": LETTERS[i], "drivers": order.slice(at, at + take)})
		at += take
	return finals


## The comfort break is over: the lowest final goes first.
static func start_finals(ev: Dictionary) -> void:
	if ev.stage != "break" or ev.finals.is_empty():
		return
	ev.stage = "finals"
	_add_final(ev)


## The order the finals run in: [[its place in ev.finals, leg]]. Lowest letter
## first, the classes in turn; then the A finals, a leg of each at a time.
static func final_plan(ev: Dictionary) -> Array:
	var plan: Array = []
	for letter in range(LETTERS.length() - 1, 0, -1):
		for i in ev.finals.size():
			if ev.finals[i].letter == LETTERS[letter]:
				plan.append([i, 1])
	for leg in range(1, int(ev.config.aLegs) + 1):
		for i in ev.finals.size():
			if ev.finals[i].letter == "A":
				plan.append([i, leg])
	return plan


## The next final of the plan, or the end of the event.
static func _add_final(ev: Dictionary) -> void:
	var plan := final_plan(ev)
	var run: int = ev.races.filter(func(r) -> bool: return r.kind == "final").size()
	if run >= plan.size():
		ev.stage = "done"
		return
	var f: Dictionary = ev.finals[plan[run][0]]
	var race := _race(ev, "final", f.cls, 0, 0, f.letter, plan[run][1], ev.config.finalMinutes, f.drivers)
	race["legs"] = ev.config.aLegs if f.letter == "A" else 1
	ev.races.append(race)


static func _next_final(ev: Dictionary, done: Dictionary) -> void:
	var index := LETTERS.find(done.letter)
	if index > 0 and ev.config.bumpUps:
		for f in ev.finals:
			if f.cls == done.cls and f.letter == LETTERS[index - 1]:
				for r in done.results.slice(0, ev.config.bumpCount):
					f.drivers.append(r.id)
	_add_final(ev)


## Is it a race with nobody but computer drivers in it?
static func only_computers(ev: Dictionary, race: Dictionary) -> bool:
	return not race.drivers.is_empty() and race.drivers.all(func(id) -> bool: return is_computer(ev, id))


## Results for a race with nobody but computer drivers in it, which isn't run:
## each does as well as in its best run so far.
static func paper_results(ev: Dictionary, race: Dictionary) -> Array:
	return race.drivers.map(func(id: String) -> Dictionary:
		var best = null
		for r in ev.races:
			if r.cls == race.cls and r.results != null:
				var x = _result_in(r, id)
				if x != null and int(x.laps) > 0 and (best == null or float(x.time) / int(x.laps) < float(best.time) / int(best.laps)):
					best = x
		if best == null:
			return {"id": id, "laps": 0, "time": 0.0}
		var lap: float = float(best.time) / int(best.laps)
		var laps := ceili(race.minutes * 60.0 / lap - 1e-9)
		return {"id": id, "laps": laps, "time": snappedf(laps * lap, 0.001)})


## A final's table, best first: [{id, name, results: [per leg], points, counted, best}].
## One leg: the race result. More: position points per leg, the best
## aCountBest legs count, ties broken by the best single leg.
static func final_table(ev: Dictionary, letter: String, cls = null) -> Array:
	var which: String = cls if cls != null else ev.config.classes[0]
	var legs: Array = ev.races.filter(func(r) -> bool: return r.kind == "final" and r.cls == which and r.letter == letter)
	var drivers: Array = []
	for f in ev.finals:
		if f.cls == which and f.letter == letter:
			drivers = f.drivers
	var rows: Array = []
	var n := drivers.size()
	var count: int = ev.config.aCountBest if letter == "A" else 1
	for id in drivers:
		var row := {"id": id, "name": entry_name(ev, id), "results": [], "positions": [], "points": 0, "counted": [], "best": null}
		for race in legs:
			var r = _result_in(race, id)
			row.results.append(r)
			var p := _position(race, id)
			row.positions.append(p)
			if r != null and (row.best == null or _better(r, row.best)):
				row.best = r
		var run: Array = range(legs.size()).filter(func(i) -> bool: return legs[i].results != null)
		var pts := {}
		for i in run:
			pts[i] = row.positions[i] if row.positions[i] > 0 else n + 1
		run.sort_custom(func(a, b) -> bool: return pts[a] < pts[b] or (pts[a] == pts[b] and a < b))
		row.counted = run.slice(0, count)
		for i in row.counted:
			row.points += pts[i]
		row["bestPosition"] = row.positions.filter(func(p: int) -> bool: return p > 0).min() if row.positions.any(func(p: int) -> bool: return p > 0) else n + 1
		rows.append(row)
	rows.sort_custom(func(a, b) -> bool:
		if a.points != b.points:
			return a.points < b.points
		if a.bestPosition != b.bestPosition:
			return a.bestPosition < b.bestPosition
		var x := _or_none(a.best)
		var y := _or_none(b.best)
		if _better(x, y) != _better(y, x):
			return _better(x, y)
		return a.id < b.id)
	return rows


## A class's overall positions (null: the first class's): the A final, then the B final (less anyone
## bumped up), and so on. [{id, name, position, letter}]
static func overall(ev: Dictionary, cls = null) -> Array:
	var which: String = cls if cls != null else ev.config.classes[0]
	var out: Array = []
	var placed := {}
	for f in ev.finals:
		for row in final_table(ev, f.letter, which) if f.cls == which else []:
			if placed.has(row.id):
				continue
			placed[row.id] = true
			out.append({"id": row.id, "name": row.name, "position": out.size() + 1, "letter": f.letter})
	return out


## "18 laps in 5:03.45"
static func format_result(r) -> String:
	if not (r is Dictionary):
		return "—"
	var t := float(r.time)
	var m := int(t / 60.0)
	return "%d lap%s in %d:%05.2f" % [int(r.laps), "" if int(r.laps) == 1 else "s", m, t - m * 60.0]

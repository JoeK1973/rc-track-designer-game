## Checks the race event rules (scripts/online/race_event.gd), then writes the
## same cases with their answers for the website's port to check against.
##   godot --path . --headless -s res://tools/race_event_test.gd -- [cases.json]
extends SceneTree

const RaceEvent = preload("res://scripts/online/race_event.gd")

var failures := 0
var cases: Array = []


func _init() -> void:
	_run()
	quit(1 if failures > 0 else 0)


func check(what: String, ok: bool, detail = "") -> void:
	print(("ok    " if ok else "FAIL  ") + what + ("" if ok else "   " + str(detail)))
	if not ok:
		failures += 1


func _entries(n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append({"id": "d%d" % (i + 1), "name": "Driver %d" % (i + 1)})
	return out


## Plays an event to the end. `result` gives each driver's result in a race.
func _play(ev: Dictionary, result: Callable, rng_seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var log: Array = []
	RaceEvent.start(ev, rng)
	var guard := 0
	while ev.stage != "done" and guard < 200:
		guard += 1
		if ev.stage == "break":
			RaceEvent.start_finals(ev)
			continue
		var race: Dictionary = RaceEvent.next_race(ev)
		var results: Array = race.drivers.map(func(id: String) -> Dictionary: return result.call(id, race))
		log.append({"drivers": race.drivers.duplicate(), "results": results})
		RaceEvent.record(ev, results)
	return log


func _ids(rows: Array) -> Array:
	return rows.map(func(r) -> String: return r.id)


## Driver dN is faster the higher N is, with a twist per race.
func _skill(id: String, race: Dictionary) -> Dictionary:
	var n := int(id.substr(1))
	var twist := (n * 7 + int(race.round) * 3 + int(race.leg) * 5) % 4
	return {"id": id, "laps": 10 + n / 3, "time": 300.0 + 10.0 - n + twist * 0.7}


func _run() -> void:
	# Heats: as even as possible, fastest last, 8 at most.
	check("8 drivers make one heat, 9 make two", RaceEvent.heats_from_order(range(8)).size() == 1 and RaceEvent.heats_from_order(range(9)).size() == 2)
	var h := RaceEvent.heats_from_order(["a", "b", "c", "d", "e", "f", "g"], 6)
	check("7 drivers make heats of 3 and 4, fastest last", h == [["e", "f", "g"], ["a", "b", "c", "d"]], h)
	h = RaceEvent.heats_from_order(range(13).map(func(i) -> String: return str(i)), 6)
	check("13 drivers make 3 heats", h.map(func(x) -> int: return x.size()) == [4, 4, 5], h)
	# Finals split.
	var f := RaceEvent.final_split(range(1, 15).map(func(i) -> String: return "q%d" % i),
		RaceEvent.clean_config({"bumpUps": true, "bumpCount": 2, "finalSize": 6}))
	check("14 drivers, bump 2: A 4, B 4, C 6", f.map(func(x) -> int: return x.drivers.size()) == [4, 4, 6]
		and f[0].letter == "A" and f[2].letter == "C", f)
	f = RaceEvent.final_split(range(1, 9).map(func(i) -> String: return "q%d" % i), RaceEvent.clean_config({"finalSize": 6}))
	check("8 drivers, no bumps: A 6, B 2", f.map(func(x) -> int: return x.drivers.size()) == [6, 2], f)
	check("format", RaceEvent.format_result({"laps": 18, "time": 303.45}) == "18 laps in 5:03.45", RaceEvent.format_result({"laps": 18, "time": 303.45}))

	# Event 1: 8 drivers, split, bump-ups, A final 3 legs best 2.
	var cfg := {"heatSize": 6, "finalSize": 6, "rounds": 3, "ranking": "split", "bumpUps": true, "bumpCount": 2, "aLegs": 3, "aCountBest": 2}
	var ev := RaceEvent.new_event(_entries(8), cfg)
	check("8 drivers: 2 heats of 4", ev.heats.map(func(x) -> int: return x.drivers.size()) == [4, 4], ev.heats)
	var log := _play(ev, _skill, 1)
	check("6 qualifying races", ev.races.filter(func(r) -> bool: return r.kind == "qual").size() == 6)
	var q := RaceEvent.qualifying_table(ev)
	check("split: fastest first", _ids(q).slice(0, 3) == ["d8", "d7", "d6"], _ids(q))
	check("finals: A 4 + 2 bumped, B 4", ev.finals[0].drivers.size() == 6 and ev.finals[1].drivers.size() == 4, ev.finals)
	var b_final: Array = ev.races.filter(func(r) -> bool: return r.kind == "final" and r.letter == "B")
	check("B final runs first, once", ev.races.find(b_final[0]) < ev.races.find(ev.races.filter(func(r) -> bool: return r.letter == "A")[0]) and b_final.size() == 1)
	check("top 2 of B bumped into A", ev.finals[0].drivers.slice(4) == _ids(b_final[0].results).slice(0, 2), [ev.finals[0].drivers, b_final[0].results])
	check("A final has 3 legs", ev.races.filter(func(r) -> bool: return r.letter == "A").size() == 3)
	var a := RaceEvent.final_table(ev, "A")
	check("A final: best 2 legs count", a.all(func(r) -> bool: return r.counted.size() == 2))
	var all := RaceEvent.overall(ev)
	check("overall has everyone once", all.size() == 8 and _ids(all).duplicate() != [] and _unique(_ids(all)), _ids(all))
	check("bumped drivers placed in A", all.slice(0, 6).all(func(r) -> bool: return r.letter == "A"))
	cases.append({"name": "split, bump-ups, A legs", "entries": _entries(8), "config": cfg, "seed_order": null, "log": log,
		"expect": _expect(ev)})

	# Event 2: round by round, best 2 of 3; a driver who misses a round.
	cfg = {"rounds": 3, "ranking": "rounds", "countBest": 2}
	ev = RaceEvent.new_event(_entries(5), cfg)
	var miss := func(id: String, race: Dictionary) -> Dictionary:
		var r := _skill(id, race)
		if id == "d5" and race.kind == "qual" and race.round == 1:
			r.laps = 0
			r.time = 0.0
		return r
	log = _play(ev, miss, 2)
	q = RaceEvent.qualifying_table(ev)
	var d5: Dictionary = q.filter(func(r) -> bool: return r.id == "d5")[0]
	check("round by round: d5's bad round dropped", d5.points == 2 and q[0].id == "d5", q.map(func(r) -> String: return "%s:%d" % [r.id, r.points]))
	check("one final for 5", ev.finals.size() == 1 and ev.stage == "done")
	cases.append({"name": "round by round", "entries": _entries(5), "config": cfg, "log": log, "expect": _expect(ev)})

	# Event 3: seeding run sets the qualifying heats.
	cfg = {"rounds": 2, "seeding": true, "heatSize": 6}
	ev = RaceEvent.new_event(_entries(9), cfg)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	RaceEvent.start(ev, rng)
	check("seeding races first", ev.stage == "seeding" and ev.races.all(func(r) -> bool: return r.kind == "seed"))
	while ev.stage == "seeding":
		var race: Dictionary = RaceEvent.next_race(ev)
		RaceEvent.record(ev, race.drivers.map(func(id: String) -> Dictionary: return _skill(id, race)))
	check("qualifying heats from seeding: fastest last", ev.heats[-1].drivers.has("d9") and ev.heats[0].drivers.has("d1"), ev.heats)
	check("heats can still change before qualifying", RaceEvent.can_edit_heats(ev) and RaceEvent.move_driver(ev, "d1", 1))
	check("moving rebuilds qualifying", ev.races.filter(func(r) -> bool: return r.kind == "qual" and r.drivers.has("d1")).all(func(r) -> bool: return r.heat == 2))
	# Driver leaves mid-event.
	RaceEvent.remove_driver(ev, "d2")
	check("a driver who leaves is out of later races", not ev.races.slice(ev.current).any(func(r) -> bool: return r.drivers.has("d2")))

	_classes()
	_computers()
	_old_events()
	_steps()

	if not OS.get_cmdline_user_args().is_empty():
		var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(cases, "\t"))
		print("cases written")
	print("%d failure%s" % [failures, "" if failures == 1 else "s"])


## Two classes, some drivers in both.
func _classes() -> void:
	var cfg := {"classes": ["frontie", "club"], "rounds": 2, "heatSize": 4, "finalSize": 3, "bumpUps": true, "bumpCount": 1, "aLegs": 2,
		"limits": {"frontie": {"minFdr": 4.52}, "club": {"minFdr": 3.0}, "f1": {"tyres": "foam"}, "classic": {"tyres": "rubber"}}}
	var entries := _entries(7)
	for i in entries.size():
		entries[i]["classes"] = ["club", "frontie"] if i < 3 else (["club"] if i < 6 else ["frontie"])
	var ev := RaceEvent.new_event(entries, cfg)
	check("classes in the game's order", ev.config.classes == ["club", "frontie"], ev.config.classes)
	check("limits: only the classes in it, to a tenth, none at the least", ev.config.limits == {"frontie": {"minFdr": 4.5}}, ev.config.limits)
	check("only the Classic's tyres can be fixed", RaceEvent.clean_config({"classes": ["f1", "classic"], "limits": {"f1": {"tyres": "foam"}, "classic": {"tyres": "rubber"}}}).limits == {"classic": {"tyres": "rubber"}})
	check("what a limit says", RaceEvent.limits_text({"minFdr": 5}) == "FDR 5.0 or higher" and RaceEvent.limits_text({"tyres": "rubber"}) == "rubber tyres only")
	check("each class has its own heats", ev.heats.map(func(x) -> Array: return [x.cls, x.drivers.size()]) == [["club", 3], ["club", 3], ["frontie", 4]], ev.heats)
	check("can't move into another class's heat", not RaceEvent.move_driver(ev, "d1", 2, ev.heats.find_custom(func(x) -> bool: return x.cls == "club" and x.drivers.has("d1"))))
	check("a new heat goes after its class's", RaceEvent.move_driver(ev, "d1", 3, ev.heats.find_custom(func(x) -> bool: return x.cls == "club" and x.drivers.has("d1")))
		and ev.heats.map(func(x) -> String: return x.cls) == ["club", "club", "club", "frontie"], ev.heats)
	RaceEvent.allocate(ev, RaceEvent._people(ev))
	check("coming out of a class", RaceEvent.enter(ev, "d3", "frontie", false) and ev.heats[-1].drivers == ["d1", "d2", "d7"], ev.heats)
	check("and in again", RaceEvent.enter(ev, "d3", "frontie", true) and ev.heats[-1].drivers.has("d3"))
	check("not twice", not RaceEvent.enter(ev, "d3", "frontie", true) and not RaceEvent.enter(ev, "d3", "mtc", true))
	RaceEvent.enter(ev, "d4", "frontie", true)
	check("a full class gets another heat, evened out", ev.heats.map(func(x) -> Array: return [x.cls, x.drivers.size()]) == [["club", 3], ["club", 3], ["frontie", 2], ["frontie", 3]], ev.heats)
	RaceEvent.enter(ev, "d4", "frontie", false)
	RaceEvent.allocate(ev, RaceEvent._people(ev))
	var log := _play(ev, _skill, 4)
	check("done", ev.stage == "done")
	var titles: Array = ev.races.map(func(r) -> String: return RaceEvent.race_title(r))
	check("every race has its own title", _unique(titles), titles)
	check("heats numbered through both", titles.slice(0, 3) == ["Qualifying round 1 · Heat 1 · Club", "Qualifying round 1 · Heat 2 · Club", "Qualifying round 1 · Heat 3 · Frontie"], titles)
	check("lowest finals first, then the A legs in turn", titles.slice(6) == ["Club C Final", "Club B Final", "Frontie B Final",
		"Club A Final · Leg 1", "Frontie A Final · Leg 1", "Club A Final · Leg 2", "Frontie A Final · Leg 2"], titles.slice(6))
	check("tables are a class's own", RaceEvent.qualifying_table(ev, "club").size() == 6 and _ids(RaceEvent.qualifying_table(ev, "frontie")).has("d7") and not _ids(RaceEvent.qualifying_table(ev, "club")).has("d7"))
	check("overall for each class", RaceEvent.overall(ev, "club").size() == 6 and RaceEvent.overall(ev, "frontie").size() == 4)
	check("bumped up within the class", ev.finals.filter(func(f) -> bool: return f.letter == "A").map(func(f) -> int: return f.drivers.size()) == [3, 3], ev.finals)
	cases.append({"name": "two classes", "entries": entries, "config": cfg, "log": log, "expect": _expect(ev), "expect2": {"cls": "frontie",
		"qualifying": _ids(RaceEvent.qualifying_table(ev, "frontie")), "overall": _ids(RaceEvent.overall(ev, "frontie"))}})
	# Seeding with classes.
	ev = RaceEvent.new_event(entries, {"classes": ["club", "frontie"], "seeding": true, "heatSize": 4})
	_play(ev, _skill, 5)
	check("seeding sets each class's heats", ev.stage == "done" and ev.heats.all(func(x) -> bool: return x.drivers.size() <= 4) and ev.heats[1].drivers.has("d6") and ev.heats[2].drivers.has("d7"), ev.heats)


## Computer drivers in the empty places.
func _computers() -> void:
	var bots := func(ev: Dictionary) -> Array: return ev.entries.filter(func(e) -> bool: return e.has("ai"))
	var ev := RaceEvent.new_event(_entries(3), {"classes": ["club"], "fill": true})
	check("3 people and 5 of the computer's", ev.heats.size() == 1 and ev.heats[0].drivers.size() == 8 and bots.call(ev).size() == 5, ev.heats)
	check("they're medium at first, and say what they are", bots.call(ev).all(func(e) -> bool: return e.ai == "medium" and e.name.ends_with("(AI)")))
	check("one made hard", RaceEvent.set_level(ev, "ai2", "hard") and not RaceEvent.set_level(ev, "d1", "hard") and not RaceEvent.set_level(ev, "ai2", "daft"))
	RaceEvent.add_person(ev, "d4", "Driver 4")
	check("someone who joins takes a computer driver's place", ev.heats[0].drivers.size() == 8 and ev.heats[0].drivers.slice(0, 4) == ["d1", "d2", "d3", "d4"] and bots.call(ev).size() == 4, ev.heats)
	check("the hard one's still hard", RaceEvent.entry(ev, "ai2").ai == "hard")
	RaceEvent.remove_driver(ev, "d4")
	check("and back when they leave", ev.heats[0].drivers.size() == 8 and bots.call(ev).size() == 5)
	for i in range(4, 10):
		RaceEvent.add_person(ev, "d%d" % i, "Driver %d" % i)
	check("9 people: two full heats", ev.heats.map(func(x) -> int: return x.drivers.size()) == [8, 8] and bots.call(ev).size() == 7, ev.heats)
	var from: int = ev.heats.find_custom(func(x) -> bool: return x.drivers.has("d1"))
	check("moving takes a computer driver's place", RaceEvent.move_driver(ev, "d1", 1 - from) and ev.heats.all(func(x) -> bool: return x.drivers.size() == 8) and ev.heats[1 - from].drivers.has("d1"), ev.heats)
	check("they can't be moved", not RaceEvent.move_driver(ev, "ai1", 2))
	var cfg: Dictionary = ev.config.duplicate(true)
	cfg.fillLevel = "easy"
	RaceEvent.set_config(ev, cfg)
	check("all of them made easy", bots.call(ev).all(func(e) -> bool: return e.ai == "easy"))
	cfg.heatSize = 5
	RaceEvent.set_config(ev, cfg)
	check("a smaller heat", ev.heats.map(func(x) -> int: return x.drivers.size()) == [5, 5] and bots.call(ev).size() == 1, ev.heats)
	cfg.classes = ["club", "mtc"]
	RaceEvent.set_config(ev, cfg)
	RaceEvent.enter(ev, "d1", "mtc", true)
	check("a second class has its own", ev.heats.size() == 3 and ev.heats[2].cls == "mtc" and ev.heats[2].drivers.size() == 5 and bots.call(ev).all(func(e) -> bool: return e.classes.size() == 1), ev.heats)
	cfg.fill = false
	RaceEvent.set_config(ev, cfg)
	check("switched off: none left", bots.call(ev).is_empty() and ev.heats[2].drivers == ["d1"], ev.heats)
	# A whole meeting with them in it, a final of nobody else, and one that isn't run.
	ev = RaceEvent.new_event(_entries(2), {"fill": true, "rounds": 1, "finalSize": 4})
	var rng := RandomNumberGenerator.new()
	RaceEvent.start(ev, rng)
	var race: Dictionary = RaceEvent.next_race(ev)
	RaceEvent.record(ev, race.drivers.map(func(id: String) -> Dictionary: return {"id": id, "laps": 20 if id.begins_with("d") else 10 + int(id.substr(2)), "time": 301.0}))
	RaceEvent.start_finals(ev)
	race = RaceEvent.next_race(ev)
	check("the B final has only computer drivers", race.letter == "B" and race.drivers.all(func(id) -> bool: return RaceEvent.is_computer(ev, id)), race)
	var paper := RaceEvent.paper_results(ev, race)
	RaceEvent.record(ev, paper)
	check("worked out on paper: the best first", ev.races[-2].results[0].id == "ai4" and ev.races[-2].results[0].laps == 14, ev.races[-2].results)
	# Sent as JSON and back.
	var wire = JSON.parse_string(JSON.stringify(ev))
	load("res://scripts/online/online_race.gd")._numbers(wire)
	check("the same after a trip as JSON", JSON.stringify(RaceEvent.upgrade(wire)) == JSON.stringify(ev))


## Setting one up, a step at a time: the website does the same steps and has to
## end each with the same drivers in the same heats.
func _steps() -> void:
	var entries := _entries(3)
	var ev := RaceEvent.new_event(entries, {"classes": ["club"], "fill": true})
	var steps: Array = [["", null]]
	for i in range(4, 11):
		steps.append(["add", ["d%d" % i, "Driver %d" % i]])
	steps.append_array([["level", ["ai2", "hard"]], ["config", {"heatSize": 6}], ["move", ["d2", 0, -1]], ["move", ["d9", 1, -1]], ["move", ["d9", 9, 0]],
		["config", {"classes": ["frontie", "club"], "limits": {"frontie": {"minFdr": 4.5}}}], ["enter", ["d1", "frontie", true]], ["enter", ["d5", "frontie", true]],
		["level", ["ai9", "easy"]], ["enter", ["d1", "club", false]], ["levels", "hard"], ["remove", "d5"], ["config", {"fillLevel": "easy", "heatSize": 3}],
		["enter", ["d2", "frontie", true]], ["enter", ["d3", "frontie", true]], ["enter", ["d4", "frontie", true]], ["config", {"classes": ["frontie"]}], ["config", {"fill": false}]])
	var out: Array = []
	for s in steps:
		var a = s[1]
		match s[0]:
			"add":
				RaceEvent.add_person(ev, a[0], a[1])
			"level":
				RaceEvent.set_level(ev, a[0], a[1])
			"levels":
				RaceEvent.set_all_levels(ev, a)
			"config":
				var cfg: Dictionary = ev.config.duplicate(true)
				cfg.merge(a, true)
				RaceEvent.set_config(ev, cfg)
			"move":
				RaceEvent.move_driver(ev, a[0], a[1], a[2])
			"enter":
				RaceEvent.enter(ev, a[0], a[1], a[2])
			"remove":
				RaceEvent.remove_driver(ev, a)
		out.append({"op": s[0], "with": a, "entries": ev.entries.duplicate(true), "heats": ev.heats.duplicate(true), "config": ev.config.duplicate(true)})
	check("nobody's in a heat twice", out.all(func(o) -> bool: return o.heats.all(func(h) -> bool: return _unique(h.drivers))))
	check("no heat's too full", out.all(func(o) -> bool: return o.heats.all(func(h) -> bool: return h.drivers.size() <= o.config.heatSize)))
	cases.append({"name": "setting up", "start": entries, "steps": out})


## An event saved, or sent, before there were classes.
func _old_events() -> void:
	var old := {"config": {"rounds": 1, "heatMinutes": 5, "ranking": "split", "countBest": 1, "finalSize": 6, "bumpUps": false, "aLegs": 1, "aCountBest": 1},
		"entries": [{"id": "a", "name": "A"}, {"id": "b", "name": "B"}], "stage": "done", "current": 2, "heats": [["a", "b"]],
		"races": [{"kind": "qual", "round": 1, "heat": 1, "letter": "", "leg": 1, "minutes": 5, "drivers": ["a", "b"], "results": [{"id": "b", "laps": 9, "time": 301.0}, {"id": "a", "laps": 8, "time": 301.0}]},
			{"kind": "final", "round": 0, "heat": 0, "letter": "A", "leg": 1, "legs": 1, "minutes": 5, "drivers": ["b", "a"], "results": [{"id": "a", "laps": 9, "time": 300.5}, {"id": "b", "laps": 9, "time": 301.0}]}],
		"finals": [{"letter": "A", "drivers": ["b", "a"]}]}
	var ev := RaceEvent.upgrade(old.duplicate(true))
	check("an old event still shows", _ids(RaceEvent.qualifying_table(ev)) == ["b", "a"] and _ids(RaceEvent.overall(ev)) == ["a", "b"] and RaceEvent.race_title(ev.races[1]) == "A Final")
	check("brought up to date once", JSON.stringify(RaceEvent.upgrade(ev.duplicate(true))) == JSON.stringify(ev))
	cases.append({"name": "from before classes", "old": old, "upgraded": ev})


func _unique(a: Array) -> bool:
	var seen := {}
	for x in a:
		if seen.has(x):
			return false
		seen[x] = true
	return true


func _expect(ev: Dictionary) -> Dictionary:
	return {"qualifying": _ids(RaceEvent.qualifying_table(ev)),
		"finals": ev.finals.map(func(f) -> Dictionary: return {"cls": f.cls, "letter": f.letter, "drivers": f.drivers}),
		"order": ev.races.map(func(r) -> String: return RaceEvent.race_title(r)),
		"overall": _ids(RaceEvent.overall(ev))}

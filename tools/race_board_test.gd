## Checks what the race boards and the announcer say (race_board.gd,
## announcer.gd, hall_boards.gd), then writes the same cases with their
## answers for the website's ports (tools/raceBoardCheck.mjs).
##   godot --path . --headless -s res://tools/race_board_test.gd -- [cases.json]
extends SceneTree

const RaceEvent = preload("res://scripts/online/race_event.gd")
const RaceBoard = preload("res://scripts/online/race_board.gd")
const Announcer = preload("res://scripts/online/announcer.gd")
const HallBoards = preload("res://scripts/hall_boards.gd")

## The gap to the next race waits this long after one ends (s).
const PAUSE := 5.0

var failures := 0


func _init() -> void:
	_run()
	quit(1 if failures > 0 else 0)


func check(what: String, ok: bool, detail = "") -> void:
	print(("ok    " if ok else "FAIL  ") + what + ("" if ok else "   " + str(detail)))
	if not ok:
		failures += 1


func _event(cfg: Dictionary) -> Dictionary:
	var entries: Array = range(1, 9).map(func(i: int) -> Dictionary: return {"id": "d%d" % i, "name": "Driver %d" % i})
	var ev := RaceEvent.new_event(entries, cfg)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	RaceEvent.start(ev, rng)
	return ev


func _results(race: Dictionary) -> Array:
	return race.drivers.map(func(id: String) -> Dictionary:
		var n := int(id.substr(1))
		return {"id": id, "laps": 10 + (n * 5) % 4, "time": 300.0 + (n * 7) % 5 + race.round * 0.25})


func _run() -> void:
	var out := {"rows": [], "orders": [], "announcer": [], "places": [], "boards": []}
	check("a heat's gap is 2 minutes by default", RaceEvent.clean_config({}).gapSeconds == 120)
	check("the gap is kept in half minutes", RaceEvent.clean_config({"gapSeconds": 100}).gapSeconds == 90 and RaceEvent.clean_config({"gapSeconds": 9999}).gapSeconds == 600)
	var p = RaceBoard.predict(10, 185.0, 300.0)
	check("predicts 17 laps", p.laps == 17 and is_equal_approx(p.time, 314.5), p)
	check("no prediction before a lap", RaceBoard.predict(0, -1.0, 300.0) == null)
	check("a finished car's is its result", RaceBoard.predict(16, 301.5, 300.0) == {"laps": 16, "time": 301.5})

	for ranking in ["split", "rounds"]:
		var ev := _event({"rounds": 2, "ranking": ranking, "finalSize": 3, "aLegs": 2})
		var guard := 0
		while ev.stage != "done" and guard < 50:
			guard += 1
			if ev.stage == "break":
				RaceEvent.start_finals(ev)
				continue
			var race: Dictionary = RaceEvent.next_race(ev)
			var order := RaceBoard.start_order(ev, race)
			if race.kind == "qual" and race.round == 1:
				check("%s round 1 starts 1, 2, 3 (%s)" % [RaceEvent.race_title(race), ranking], order == race.drivers)
			elif race.kind == "qual":
				var best := RaceEvent.qualifying_table(ev).map(func(r) -> String: return r.id).filter(func(id) -> bool: return race.drivers.has(id))
				check("%s starts fastest first (%s)" % [RaceEvent.race_title(race), ranking], order == best and order != race.drivers, order)
			var cars: Array = []
			for id in race.drivers:
				var n := int(id.substr(1))
				cars.append({"id": id, "car": RaceBoard.car_number(race, id), "name": RaceEvent.entry_name(ev, id),
					"laps": n % 5, "cross": 17.31 * (n % 5) + n * 0.37 if n % 5 > 0 else -1.0, "best": 17.0 + n * 0.11 if n % 5 > 0 else -1.0})
			out.orders.append({"event": ev.duplicate(true), "index": ev.current, "cars": cars, "total": race.minutes * 60.0,
				"order": order, "number": RaceBoard.race_number(ev, race), "round": RaceBoard.round_number(race), "name": RaceBoard.spoken_name(race),
				"rows": RaceBoard.rows(cars, race.minutes * 60.0, ev, ev.current), "lineUp": RaceBoard.line_up(ev, race)})
			RaceEvent.record(ev, _results(race))
		var finals: Array = out.orders.filter(func(o) -> bool: return o.event.stage == "finals" and o.event.config.ranking == ranking)
		check("finals are numbered as they run (%s)" % ranking, finals.map(func(o) -> int: return o.number) == [1, 2, 3, 3], finals.map(func(o) -> int: return o.number))

	# A heat from its gap to the next one, then a final, 20 times a second.
	var heat := {"id": "e:0", "name": "Heat 1", "kind": "heat", "gap": 120.0, "minutes": 5, "order": [3, 1, 2]}
	var said := _play(heat, 120.0, 120.0, [[301.0, 3], [304.0, 2], [318.5, 1]], 319.0, {"id": "e:1", "name": "Heat 2"}, out.announcer)
	check("heat: the countdown", said.slice(0, 4) == ["0.0 2 minutes to the start of Heat 1", "60.0 1 minute to the start of Heat 1", "90.0 30 seconds to the start of Heat 1", "110.0 "], said)
	check("heat: ten beeps", said.slice(4, 14) == range(110, 120).map(func(t: int) -> String: return "%.1f tick" % t), said.slice(4, 14))
	check("heat: the cars are called in start order", said.slice(14, 17) == ["120.0 3", "121.0 1", "122.0 2"], said.slice(14, 17))
	check("heat: 2 minutes left", said[17] == "300.0 2 minutes left. The order is 3, 1, 2", said[17])
	check("heat: the finish", said.slice(18) == ["421.0 Car 3 finished", "424.0 Car 2 finished", "438.5 Car 1 finished",
		"439.0 Race over. The finishing order was 3, 1, 2", "444.0 2 minutes to the start of Heat 2"], said.slice(18))
	var final_ := {"id": "e:8", "name": "B Final", "kind": "final", "gap": 90.0, "minutes": 2, "order": [1, 2, 3]}
	said = _play(final_, 90.0, 91.5, [[121.0, 2]], 122.0, {"id": "e:9", "name": "A Final"}, out.announcer)
	check("final: the countdown", said.slice(0, 3) == ["0.0 1 minute 30 seconds to the start of B Final", "30.0 1 minute to the start of B Final", "60.0 30 seconds to the start of B Final"], said)
	check("final: beeps 10 to 3, then the start", said.slice(3, 13) == ["80.0 "] + range(80, 88).map(func(t: int) -> String: return "%.1f tick" % t) + ["91.5 start"], said.slice(3, 13))
	check("final: no 2 minute call in a 2 minute race", not said.any(func(s: String) -> bool: return s.contains("minutes left")))

	# Where the boards hang.
	var hall := {"minX": -3.35, "maxX": 15.35, "minZ": -3.35, "maxZ": 12.05}
	for rostrum in ["top", "right", "bottom", "left"]:
		for boards in [null, {"info": {"on": true, "side": "top", "at": 0.0}, "tv": {"on": true, "side": "top", "at": 0.05}}, {"info": {"on": false}, "tv": {"on": true, "side": "left", "at": 0.5}}]:
			for clear in [{}, {"top": [[-3.35, -1.0]], "left": [[3.0, 6.0], [9.0, 12.05]], "right": [[2.0, 12.05]]}]:
				var given = HallBoards.normalise(boards)
				var spots := HallBoards.place(given, rostrum, hall, clear)
				out.boards.append({"boards": boards, "rostrum": rostrum, "hall": hall, "clear": clear, "spots": spots})
	var usual: Dictionary = out.boards.filter(func(b) -> bool: return b.rostrum == "bottom")[0].spots
	check("usually on the drivers' right, side by side", usual.info.side == "right" and usual.tv.side == "right" and absf(usual.info.along - usual.tv.along) >= 1.4, usual)
	var both: Dictionary = out.boards[2].spots
	check("two boards in one place: moved apart", absf(both.info.along - both.tv.along) >= 1.4, both)
	check("off a door", out.boards[3].spots.info.along >= -1.0 + 0.55, out.boards[3].spots)
	check("one can be left out", out.boards[4].spots.keys() == ["tv"], out.boards[4].spots)

	# The timing board in a corner: against both walls, inside the hall and facing the rostrum.
	out["corners"] = []
	var room := Rect2(hall.minX, hall.minZ, hall.maxX - hall.minX, hall.maxZ - hall.minZ)
	for rostrum in ["top", "right", "bottom", "left"]:
		var aim: Vector2 = {"top": Vector2(6, -1), "bottom": Vector2(6, 9.7), "left": Vector2(-1, 4.35), "right": Vector2(13, 4.35)}[rostrum]
		for corner in [null, "top left", "top right", "bottom left", "bottom right", "middle"]:
			var given = HallBoards.normalise({"timing": {"on": true, "corner": corner}})
			var spot := HallBoards.corner_spot(given, rostrum, hall, aim)
			out.corners.append({"corner": corner, "rostrum": rostrum, "hall": hall, "aim": [aim.x, aim.y], "spot": spot})
			var along := Vector2.from_angle(spot.facing + PI / 2.0) * HallBoards.TIMING.x / 2.0
			var at := Vector2(spot.x, spot.y)
			check("the timing board is inside the hall (%s, %s)" % [rostrum, corner], room.has_point(at + along) and room.has_point(at - along), spot)
			check("and faces the rostrum (%s, %s)" % [rostrum, corner], absf(angle_difference(spot.facing, (aim - at).angle())) < 0.12, spot)
	check("usually the drivers' far right", out.corners[12].spot.corner == "top right", out.corners[12])
	check("none unless the track has one", HallBoards.corner_spot(null, "top", hall, Vector2.ZERO).is_empty() and HallBoards.corner_spot(HallBoards.normalise({}), "top", hall, Vector2.ZERO).is_empty())

	if not OS.get_cmdline_user_args().is_empty():
		var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(out, "", true, true))
		print("cases written")
	print("%d failure%s" % [failures, "" if failures == 1 else "s"])


## Runs a race's gap (from `gap` s before zero), the race from start_at (s
## after the gap began) and its results; what was played, as "time text".
func _play(race: Dictionary, gap: float, start_at: float, finishes: Array, over_at: float, next: Dictionary, cases: Array) -> Array:
	var a := Announcer.new()
	var log_: Array = []
	for k in int((start_at + over_at + PAUSE + 2.0) * 20.0) + 1:
		var t := k / 20.0
		var since := t - start_at
		var i := race.duplicate()
		i["left"] = gap - t if since < 0.0 else null
		i["since"] = since
		i["standings"] = race.order
		i["finished"] = finishes.filter(func(f) -> bool: return since >= f[0]).map(func(f) -> int: return f[1])
		i["over"] = null
		if since >= over_at:
			i["over"] = {"id": race.id, "order": race.order}
			i.merge(next, true)
			i["left"] = gap + PAUSE - (since - over_at)
			i["since"] = null
		for e in a.tick(i):
			log_.append("%.2f %s%s" % [t, e.get("say", e.get("beep")), " (now)" if e.get("now", false) else ""])
	cases.append({"race": race, "gap": gap, "startAt": start_at, "finishes": finishes, "overAt": over_at, "pause": PAUSE, "next": next, "log": log_})
	return log_.map(func(s: String) -> String: return s.trim_suffix(" (now)").replace(s.get_slice(" ", 0), "%.1f" % float(s.get_slice(" ", 0))))

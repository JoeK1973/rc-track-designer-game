## Races between the 1:5 cars with refuelling, in the real game with no picture: every computer
## driver has to stop in its own box, be filled, and get to the end without running dry.
##   godot --headless --xr-mode off --fixed-fps 60 --path . --script res://tools/pit_race_test.gd -- --desktop --no-update --track=cotswold
##     [--class=tc5] [--minutes=6] [--tank=2] [--layout=<name>] [--skill=medium] [--left=<s of fuel to start with>] [--log]
## (Runs the game itself: give config/name a test name first. --tank can be less than the menus offer.)
extends SceneTree

const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")

var failed := 0
var opt := {"track": "cotswold", "class": "tc5", "minutes": "6", "tank": "2", "layout": "", "skill": "medium", "left": "0"}
var talk := false


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--log":
			talk = true
		elif a.begins_with("--") and a.contains("="):
			opt[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var track: Dictionary = main.outdoor_tracks.filter(func(t): return str(t.outdoor).contains("/%s/" % opt.track) and not t.has("layout"))[0]
	if opt.layout != "":
		track = OutdoorLayout.built_in(track).filter(func(t): return str(t.layout.name) == opt.layout)[0]
	main._start_session({"track": track, "mode": "race", "race_minutes": int(opt.minutes), "speed_class": opt["class"], "fuel": int(opt.tank), "ai": 5, "skill": opt.skill, "minutes": 5})
	main.countdown = 0.5 # (the real start, without the wait)
	while main.session_state == "countdown":
		await process_frame
	_check(main.race_minutes == int(opt.minutes) and main.ai_cars.size() == 5 and main.ai_cars.all(func(d) -> bool: return d.pit != null), "a race over minutes, and five computer drivers with tanks")
	_check(main.pits.kits.visible_instance_count == 6, "six stands")
	if float(opt.left) > 0.0:
		for i in main.ai_cars.size():
			main.ai_cars[i].pit.fuel.left = float(opt.left) + i * 6.0
	# (yours is out of the way)
	main.test_input = [0.0, 1.0, 0.0]
	var was: Array = main.ai_cars.map(func(_d) -> String: return "")
	var began: Array = main.ai_cars.map(func(_d) -> float: return 0.0)
	var stops: Array = main.ai_cars.map(func(_d) -> Array: return [])
	var place: Array = main.ai_cars.map(func(_d) -> float: return INF)
	var dry := 0
	var laps_was: Array = main.ai_cars.map(func(_d) -> int: return 0)
	var started: Array = main.ai_cars.map(func(_d) -> Variant: return null)
	var slow := {}
	var together := 0
	var marshals := 0
	var last: Array = main.ai_cars.map(func(d) -> Vector2: return Vector2(d.car.x, d.car.y))
	while main.session_state != "done" and main.sim_time - main.go_time < int(opt.minutes) * 60.0 + 60.0:
		if main.fuel_lift <= 0.0:
			main.car = main._new_car(main.outdoor.meta.rostrum.pos[0], main.outdoor.meta.rostrum.pos[1], 0.0)
		main.previous_side = 0.0
		await process_frame
		together = maxi(together, main.ai_cars.filter(func(d) -> bool: return d.pit.lifted()).size())
		for i in main.ai_cars.size():
			var d = main.ai_cars[i]
			var state: String = d.pit.state
			var at := Vector2(d.car.x, d.car.y)
			if at.distance_to(last[i]) > 1.0:
				marshals += 1
				if talk:
					print("  %.0f s: car %d put back at %s from %s (%s, was %s)" % [main.sim_time - main.go_time, i + 2, at, last[i], state, was[i]])
			last[i] = at
			if talk and (laps_was[i] != d.laps or started[i] != d.lap_start):
				print("  %.1f s: car %d crossed: lap %d, %s, at %s, side %.1f, part %.2f, %s" % [main.sim_time - main.go_time, i + 2, d.laps, state, at, main._line_side(at.x, at.y), d.last_part, d.been_round])
			laps_was[i] = d.laps
			started[i] = d.lap_start
			if state == "stopped" and was[i] == "in":
				place[i] = at.distance_to(main.pits.place(i + 2).box)
			if state != was[i] and talk:
				print("  %.0f s: car %d %s -> %s, %d%%, lap %d" % [main.sim_time - main.go_time, i + 2, was[i], state, roundi(d.pit.fuel.part() * 100.0), d.laps])
			if state == "in" and was[i] != "in":
				began[i] = main.sim_time
			if was[i] == "out" and state == "":
				stops[i].append(main.sim_time - began[i])
				_check(place[i] < 0.5, "car %d stopped in its box (%.2f m out), %.1f s in the lane, left with %d%%" % [i + 2, place[i], stops[i][-1], roundi(d.pit.fuel.part() * 100.0)])
			if d.pit.fuel.out() and not d.finished:
				dry += 1
				if talk and was[i] != "dry":
					print("  %.0f s: car %d has run dry" % [main.sim_time - main.go_time, i + 2])
				state = "dry"
			if talk and state == "in" and main.sim_time - began[i] > 12.0 and not slow.has([i, began[i]]):
				slow[[i, began[i]]] = true
				print("  car %d is slow: at %s, %.1f m/s, box at %s, throttle %s, others %s" % [i + 2, at, d.car.forwardSpeed, main.pits.place(i + 2).box, d.ctl,
					main.ai_cars.map(func(o) -> String: return "%s %.1f,%.1f" % [o.pit.state, o.car.x, o.car.y])])
			was[i] = state
	_check(main.session_state == "done", "the race ended (%.0f s)" % (main.sim_time - main.go_time))
	_check(dry == 0, "nobody ran dry (%d frames)" % dry)
	for i in main.ai_cars.size():
		var d = main.ai_cars[i]
		var least := ceili(float(opt.minutes) / float(opt.tank) * 0.85) - 1 if float(opt.left) <= 0.0 else 1
		_check(d.pit.stops >= least and d.laps > 0 and d.best_lap > 10.0, "car %d: %d laps, best %.2f, %d stops, %d%% left" % [i + 2, d.laps, d.best_lap if d.best_lap != null else -1.0, d.pit.stops, roundi(d.pit.fuel.part() * 100.0)])
	print("  most being filled at once: %d, put back on the track: %d" % [together, marshals])
	print("FAILED %d" % failed if failed else "all passed")
	main._quit()
	await create_timer(1.0).timeout
	quit(1 if failed else 0)

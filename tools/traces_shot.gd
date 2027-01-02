## Drives a session with a computer driver in your car, watches it back with the traces
## open, and takes pictures; it checks the recording, the slow motion and the ghost on the
## way, and times the frames. (Runs the game itself, in a window: give config/name a test name.)
##   godot --xr-mode off --path . --script res://tools/traces_shot.gd -- --desktop --no-update --out=<folder> [--at=cotswold] [--class=club] [--seconds=70] [--race]
extends SceneTree

const Replay = preload("res://scripts/replay.gd")
const Ai = preload("res://scripts/ai_driver.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")

var main
var args := {"out": "user://", "seconds": "70", "class": "club"}
var failures := 0


func check(what: String, ok: bool, detail = "") -> void:
	if not ok:
		failures += 1
	print("%s%s%s" % ["ok    " if ok else "FAIL  ", what, "" if ok else "   %s" % [detail]])


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=")
		args[p[0]] = p[1] if p.size() > 1 else "yes"
	_run.call_deferred()


func _frames(n := 6) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await _frames(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [args.out, name], 0.9)


func _ready_traces() -> void:
	for i in 900:
		await process_frame
		if not main.traces._a.is_empty() and main.traces._job < 0:
			return
	check("the traces are worked out in time", false)


func _frame_ms(n := 240) -> Array:
	var all: Array = []
	var last := Time.get_ticks_usec()
	for i in n:
		await process_frame
		var now := Time.get_ticks_usec()
		all.append((now - last) / 1000.0)
		last = now
	all.sort()
	return [all[n / 2], all[n * 99 / 100]]


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(40)
	main.menu.welcome(2)
	main.help_shown = false
	var track: Dictionary = main.tracks[0]
	if args.has("at"):
		track = main.outdoor_tracks.filter(func(t) -> bool: return str(t.outdoor).contains("/%s/" % args.at))[0]
	var cls: String = args["class"]
	main._start_session({"track": track, "mode": "race" if args.has("race") else "open", "minutes": 5, "speed_class": cls, "ai": 5, "skill": "medium", "race_laps": 9}, false)
	await _frames(5)
	main.countdown = 0.0
	var top: float = CarPhysics.SPEED_CLASSES[cls].maxSpeed * main.derived.of(CarPhysics.feel_of(cls)).maxSpeedFactor * 0.95
	var line = main.ai_line
	if line == null or not line.ok:
		main._join_field_thread()
		line = Ai.RacingLine.new()
		line.build(main.field, main.built)
	main.autopilot_driver = Ai.AiDriver.new(line, Ai.SKILLS.hard, 0.6, top, CarSetup.CARS[CarPhysics.car_of(cls)])
	var until: float = main.sim_time + float(args.seconds)
	while main.sim_time < until:
		await process_frame
	print("laps: ", main.lap_times)
	main._watch_replay("pause")
	await _frames(10)
	var r: Dictionary = main.replay
	check("every car this computer drove has the finer recording", r.has("fine") and r.fine.cars.size() == r.cars.size())
	print("      %.1f MB in memory for %.0f s of %d cars" % [(r.fine.rows.size() + r.frames.size()) * 4 / 1e6, r.seconds, r.cars.size()])
	await _shot("1-replay")
	var before: Array = await _frame_ms()
	main._on_replay_request("traces", null)
	await _frames(3)
	await _ready_traces()
	var tr = main.traces
	var timed: Array = tr._laps.filter(func(l) -> bool: return l.timed)
	check("there are laps", timed.size() >= 2, tr._laps.size())
	if timed.size() < 2:
		quit(1)
		return
	print("corners: ", tr._corners.map(func(c) -> String: return "T%d %s %.0f-%.0f" % [c.n, "R" if c.right else "L", c.from, c.to]), " of ", tr._way.length)
	var slowest: Dictionary = timed.reduce(func(a, b): return a if a.time > b.time else b)
	main._on_replay_request("seek", slowest.from + slowest.time * 0.4)
	await _ready_traces()
	check("the gap at the end is the difference in times", absf(tr._a.t[-1] - tr._b.t[-1] - (slowest.time - tr._other.time)) < 0.006, [tr._a.t[-1] - tr._b.t[-1], slowest.time - tr._other.time])
	await _shot("2-traces")
	var playing: Array = await _frame_ms()
	print("frames (ms, middle and 99th of 100): replay %s, with traces %s" % [before, playing])
	check("the ghost's there", main.trace_ghost != null and main.trace_ghost.visible)
	# Slow motion: the picture moves every frame, by as much.
	main._on_replay_request("speed", 0.05)
	var moves: Array = []
	var last: Vector3 = main.replay_visuals[main._followed()].position
	var last_t: float = main.replay_t
	for i in 200:
		await process_frame
		var p: Vector3 = main.replay_visuals[main._followed()].position
		if main.replay_t > last_t:
			moves.append(p.distance_to(last) / (main.replay_t - last_t))
		last = p
		last_t = main.replay_t
	check("in slow motion it moves in every frame", moves.size() >= 198 and moves.min() > 0.0, moves.size())
	print("      speed from frame to frame: %.2f to %.2f m/s" % [moves.min(), moves.max()])
	await _shot("3-slow")
	main._on_replay_request("speed", 1.0)
	main._on_replay_request("play", null)
	var c: Dictionary = tr._corners[mini(2, tr._corners.size() - 1)]
	tr._plot.show_part(c.start, c.end)
	await _shot("4-corner")
	tr._scrub((c.from + c.apex) / 2.0)
	await _shot("4-corner-there")
	tr._plot.show_part(0, tr._plot.length)
	main.settings.traces = tr.ALL.duplicate()
	tr._bigger.button_pressed = true
	tr._show_lanes(false)
	await _shot("5-everything")
	tr._bigger.button_pressed = false
	main.settings.traces = tr.USUAL.duplicate()
	tr._show_lanes(false)
	# An older replay: the same one, with only what they had.
	var old := r.duplicate()
	for k in ["fine", "line", "setup", "version", "test"]:
		old.erase(k)
	main._start_replay(old, "pause")
	main._on_replay_request("traces", null)
	main._on_replay_request("seek", slowest.from + 3.0)
	await _frames(3)
	await _ready_traces()
	check("an older replay has its laps too", tr._laps.filter(func(l) -> bool: return l.timed).size() == timed.size())
	await _shot("6-older")
	main._stop_replay()
	await _frames()
	check("nothing's left behind", not main._tracing() and main.trace_ghost == null and not main.controls.visible)
	print("%d failure%s" % [failures, "" if failures == 1 else "s"])
	main._quit()

## Refuelling the 1:5 cars: the tank, the reminders, the pit lane and a real stop.
##   godot --headless --xr-mode off --fixed-fps 60 --path . --script res://tools/fuel_test.gd -- --desktop --no-update
## With --picture=<folder> (in a window, not --headless) it saves pictures of the box and the gauge.
## (Runs the game itself: give config/name a test name first.)
extends SceneTree

const Fuel = preload("res://scripts/fuel.gd")
const Pits = preload("res://scripts/pits.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const DT := 1.0 / 500.0

var failed := 0
var folder := ""


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _init() -> void:
	_run.call_deferred()


func _tank() -> void:
	var f := Fuel.new(30, [["percent:10", "voice"], ["minutes:1", "beep"], ["", "voice"]])
	var said: Array = []
	var time := 0.0
	while not f.out() and time < 4000.0:
		f.burn(Fuel.RACING, CarPhysics.TOP_REVS * (Fuel.RACING - Fuel.IDLE_USE) / (1.0 - Fuel.IDLE_USE) / Fuel.RACING, 0.05)
		time += 0.05
		var d := f.due()
		if not d.is_empty():
			said.append([d.text, d.how, roundi(time)])
	_check(absf(time - 1800.0) < 5.0, "at racing pace a 30 minute tank lasts %.1f minutes" % (time / 60.0))
	_check(said.size() == 2 and said[0][0] == "10 percent fuel left" and absi(said[0][2] - 1620) < 5 and said[1][0] == "1 minute of fuel left" and absi(said[1][2] - 1740) < 5,
		"each reminder once, when it should be: %s" % [said])
	_check(f.feed(1.0, DT) == 0.0, "empty, the throttle does nothing")
	time = 0.0
	while not f.full():
		f.fill(DT)
		time += DT
	_check(absf(time - Fuel.FILL) < 0.05, "filled in %.1f s" % time)
	f.left = 100.0
	f.use = 1.0
	_check(f.due().get("text", "") == "10 percent fuel left", "and the reminders are ready again")
	_check(Fuel.clean([["laps:2", "beep"], ["rubbish", "voice"], 7]) == [["laps:2", "beep"], ["minutes:1", "voice"], ["", "voice"]], "saved reminders are made safe")
	for when in Fuel.WHENS:
		if when != "" and not ResourceLoader.exists("res://assets/audio/calls/fuel_%s.ogg" % when.replace(":", "_")):
			_check(false, "no recording for " + when)


## Steers the player's car along points, to stop at the last (or go on past it).
func _drive(main, path: PackedVector2Array, speed: float, stop: bool, most := 60.0, each := Callable()) -> void:
	var i := 0
	var began: float = main.sim_time
	while main.sim_time - began < most:
		var at := Vector2(main.car.x, main.car.y)
		while i < path.size() - 1 and at.distance_to(path[i]) < 1.1:
			i += 1
		var to := path[-1] - at
		var ahead := to.dot(Vector2.from_angle(main.car.heading))
		if i == path.size() - 1 and (ahead < (0.05 if stop else 1.0)):
			break
		var v: float = main.car.forwardSpeed
		var want := minf(speed, sqrt(maxf(0.0, 2.0 * 1.5 * ahead)) + 0.15) if stop and i == path.size() - 1 else speed
		var off := angle_difference(main.car.heading, (path[i] - at).angle())
		pressed = [clampf((want - v) * 0.5, 0.0, 0.5), clampf((v - want - 0.3) * 0.4, 0.0, 0.5), clampf(off * 2.2, -1.0, 1.0)]
		main.test_input = pressed
		if each.is_valid():
			each.call()
		await process_frame
	main.test_input = [0.0, 1.0 if stop else 0.0, 0.0]


var pressed: Array = []


func _run() -> void:
	_tank()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--picture="):
			folder = a.get_slice("=", 1)
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var track: Dictionary = main.outdoor_tracks.filter(func(t): return str(t.outdoor).contains("/cotswold/"))[0]
	_check(Pits.has(track), "Cotswold has a box")
	main._start_session({"track": track, "mode": "open", "minutes": 5, "speed_class": "club", "fuel": 5}, false)
	_check(main.fuel == null, "an electric car has no tank")
	main._start_session({"track": track, "mode": "open", "minutes": 5, "speed_class": "tc5", "fuel": 0}, false)
	_check(main.fuel == null and not main.pit_box.visible, "nor a 1:5 car with refuelling off")
	main._start_session({"track": track, "mode": "open", "minutes": 5, "speed_class": "tc5", "fuel": 5}, false)
	_check(main.fuel != null and main.fuel.full() and main.pit_box.visible, "with it on, a full tank and the box painted")
	while main.gates.at.is_empty():
		await process_frame
	var pits = main.pits
	var clear := INF
	for i in 200:
		var k: float = i / 200.0 * (pits.lane.size() - 1)
		var p: Vector2 = pits.lane[int(k)].lerp(pits.lane[int(k) + 1], k - int(k))
		if main.outdoor.terrain._code(p.x, p.y) == 0:
			_check(false, "the pit lane's on the grass at %.1f, %.1f" % [p.x, p.y])
		for s in range(0, main.built.segments.size(), 5):
			var a := Vector2(main.built.segments[s], main.built.segments[s + 1])
			var b := Vector2(main.built.segments[s + 2], main.built.segments[s + 3])
			clear = minf(clear, Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p))
	_check(clear > 0.33, "a car fits down the pit lane (%.2f m each side of its middle)" % clear)
	# Round the lap along the racing line, but in through the pits: a stop, then on round.
	var pts: PackedVector2Array = main.gates.points
	var line := func(from: Vector2, to: Vector2) -> PackedVector2Array:
		var out := PackedVector2Array()
		var i: int = main.gates._nearest(from)
		var end: int = main.gates._nearest(to)
		while i != end:
			out.append(pts[i])
			i = (i + 1) % pts.size()
		return out
	var lane: PackedVector2Array = pits.lane
	var before_line := pts[main.gates.at[main.gates.at.size() / 2]]
	var into: PackedVector2Array = line.call(before_line, lane[0] + Vector2(1.6, -1.6))
	var start: Vector2 = pts[main.gates.start]
	main.car = main._new_car(pts[main.gates.start - 12].x, pts[main.gates.start - 12].y, (pts[main.gates.start] - pts[main.gates.start - 12]).angle())
	main.previous_side = main._line_side(main.car.x, main.car.y)
	await _drive(main, line.call(start + Vector2(1.0, 0.0), before_line), 7.0, false, 90.0)
	_check(main.lap_start != null and not main.gates.cut and main.laps == 0, "half a lap driven, nothing cut (%d of %d gates)" % [main.gates.done, main.gates.at.size()])
	main.fuel.left = 60.0
	main.fuel.use = 1.0
	await _drive(main, into, 5.0, false)
	var way: PackedVector2Array = PackedVector2Array(lane.slice(0, 7))
	way.append(pits.box)
	await _drive(main, way, 3.0, true)
	_check(main.laps == 1 and main.lap_counted == [true] and not main.gates.cut, "down the pit lane past the end of the line, the lap counts (%s laps, %s)" % [main.laps, main.lap_counted])
	var had: float = main.fuel.left
	for i in 40:
		await process_frame
	print("  stopped at %.2f, %.2f; the box is at %s" % [main.car.x, main.car.y, pits.box])
	_check(pits.in_box(Vector2(main.car.x, main.car.y), main.car.heading), "stopped in the box")
	for i in 120:
		await process_frame
	var some: float = main.fuel.left
	_check(some > had + 30.0 and not main.fuel.full(), "2 seconds put some in (%.0f s to %.0f s)" % [had, some])
	if folder != "":
		await _picture(main, "stop")
	while not main.fuel.full() and main.sim_time < 1000.0:
		await process_frame
	_check(main.fuel.full(), "and it fills right up")
	await _drive(main, PackedVector2Array(lane.slice(7)), 3.0, false)
	await _drive(main, line.call(lane[-1] + Vector2(-1.0, -1.5), before_line), 7.0, false, 90.0)
	_check(not main.gates.cut and main.gates.done >= main.gates.at.size() / 2 - 1, "back on the track, still not a cut (%d of %d gates)" % [main.gates.done, main.gates.at.size()])
	# Run dry out there.
	main.fuel.left = 0.05
	main.test_input = [0.5, 0.0, 0.0]
	var began: float = main.sim_time
	while main.sim_time - began < 60.0 and not pits.in_box(Vector2(main.car.x, main.car.y), main.car.heading):
		main.test_input = [0.5 if main.sim_time - began < 1.0 else 0.0, 0.3, 0.0]
		await process_frame
	var took: float = main.sim_time - began
	_check(took > main.FUEL_CARRY and took < 40.0, "run dry, it's in the box after %.0f s" % took)
	while main.fuel.part() < 0.3 and main.sim_time - began < 70.0:
		await process_frame
	_check(main.fuel.part() >= 0.3, "where it's filled")
	_check(main.laps == 1 and main.lap_valid, "the lap it was on is lost, the next one counts")
	if folder != "":
		await _pages(main, track)
	print("FAILED %d" % failed if failed else "all passed")
	main._quit()
	await create_timer(1.0).timeout
	quit(1 if failed else 0)


func _picture(main, name: String) -> void:
	for mode in ["chase", "rostrum"]:
		main.camera_mode = mode
		main.cam_initialised = false
		for i in 40:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s-%s.png" % [folder, name, mode])


## The empty box, and the two menu pages with something about fuel on them.
func _pages(main, track: Dictionary) -> void:
	main._reset_car()
	main.test_input = [0.0, 1.0, 0.0]
	main.help_shown = false
	var at: Vector2 = main.pits.box
	main.camera_mode = "rostrum"
	for i in 10:
		await process_frame
	var cam := Camera3D.new()
	main.world.add_child(cam)
	cam.position = Vector3(at.x + 0.6, main._ground_height(at.x, at.y) + 2.6, at.y + 2.2)
	cam.look_at(Vector3(at.x, main._ground_height(at.x, at.y), at.y))
	cam.make_current()
	for i in 3:
		await process_frame
		cam.make_current()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder + "/box.png")
	cam.queue_free()
	main.settings.single.merge({"source": "local", "speed_class": "tc5", "fuel": 10, "mode": "race"}, true)
	main._set_menu(true, "home")
	main.menu.go("single")
	for i in 20:
		await process_frame
	var page = main.menu.find_children("*", "", true, false).filter(func(n) -> bool: return n.get_script() != null and n.get_script().resource_path.ends_with("single_player_page.gd"))[0]
	var k: int = page._shown.find_custom(func(t) -> bool: return str(t.get("outdoor", "")) == str(track.outdoor))
	page._list.select(k)
	page._show_track()
	_check(page._fuel_row.visible, "the tank's on the Single player page")
	await _shot("single")
	main.menu.go("options")
	var options = main.menu.find_children("*", "", true, false).filter(func(n) -> bool: return n.get_script() != null and n.get_script().resource_path.ends_with("options_page.gd"))[0]
	options.show_tab(1)
	for i in 5:
		await process_frame
	options._pages[1].scroll_vertical = 9999
	await _shot("options")


func _shot(name: String) -> void:
	for i in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, name])

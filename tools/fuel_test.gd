## Refuelling the 1:5 cars: the tank, the reminders, the pit lane and a real stop.
##   godot --headless --xr-mode off --fixed-fps 60 --path . --script res://tools/fuel_test.gd -- --desktop --no-update
## --track=<folder> tries another track (Cotswold if not), and --layout=<name> one of its built-in layouts.
## --look=<folder>,<folder>... with --picture=<folder> only takes a picture of a stop at each of those.
## With --picture=<folder> (in a window, not --headless) it saves pictures of the box and the gauge.
## (Runs the game itself: give config/name a test name first.)
extends SceneTree

const Fuel = preload("res://scripts/fuel.gd")
const Pits = preload("res://scripts/pits.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const DT := 1.0 / 500.0

var failed := 0
var folder := ""
var where := "cotswold"
var layout := ""
var look := PackedStringArray()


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
	var hard := Fuel.new(5, [])
	time = 0.0
	while not hard.out() and time < 1000.0:
		hard.burn(1.0, CarPhysics.TOP_REVS, 0.05)
		time += 0.05
	_check(absf(time - 300.0) < 1.0, "driven flat out all the way, a 5 minute tank still lasts %.2f minutes" % (time / 60.0))
	var gentle := Fuel.new(5, [])
	time = 0.0
	while not gentle.out() and time < 2000.0:
		gentle.burn(0.1, CarPhysics.TOP_REVS * 0.4, 0.05)
		time += 0.05
	_check(time > 360.0, "and driven gently, longer: %.1f minutes" % (time / 60.0))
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
		if main.gates.cut and not cut_said:
			cut_said = true
			print("  cut at %.1f, %.1f (gate %d of %d)" % [main.car.x, main.car.y, main.gates.done, main.gates.at.size()])
		await process_frame
	main.test_input = [0.0, 1.0 if stop else 0.0, 0.0]


var pressed: Array = []
var cut_said := false


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--picture="):
			folder = a.get_slice("=", 1)
		elif a.begins_with("--track="):
			where = a.get_slice("=", 1)
		elif a.begins_with("--layout="):
			layout = a.get_slice("=", 1)
		elif a.begins_with("--look="):
			look = a.get_slice("=", 1).split(",")
	if where == "cotswold" and look.is_empty():
		_tank()
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	if not look.is_empty():
		for called in look:
			await _look(main, called)
		main._quit()
		await create_timer(1.0).timeout
		quit()
		return
	var track: Dictionary = main.outdoor_tracks.filter(func(t): return str(t.outdoor).contains("/%s/" % where) and not t.has("layout"))[0]
	if layout != "":
		track = OutdoorLayout.built_in(track).filter(func(t): return str(t.layout.name) == layout)[0]
	_check(Pits.has(track), where + " has boxes")
	if where == "cotswold":
		main._start_session({"track": track, "mode": "open", "minutes": 5, "speed_class": "club", "fuel": 5}, false)
		_check(main.fuel == null, "an electric car has no tank")
		main._start_session({"track": track, "mode": "open", "minutes": 5, "speed_class": "tc5", "fuel": 0}, false)
		_check(main.fuel == null and not main.pit_box.visible, "nor a 1:5 car with refuelling off")
	main._start_session({"track": track, "mode": "open", "minutes": 5, "speed_class": "tc5", "fuel": 5}, false)
	_check(main.fuel != null and main.fuel.full() and main.pit_box.visible, "with it on, a full tank and the boxes painted")
	_check(main.pits.paint.get_shader_parameter("mine") == float(main.pits.number), "your own box, number %d, is the one that flashes red" % main.pits.number)
	main._fresh_tank(5, 4, 6)
	_check(main.pits.paint.get_shader_parameter("mine") == 4.0, "and so it is with another number")
	main._fresh_tank(5, 4, 6, false)
	_check(main.pits.paint.get_shader_parameter("mine") == 0.0, "but nobody's when only watching")
	main._fresh_tank(5)
	while main.gates.at.is_empty():
		await process_frame
	var pits = main.pits
	var clear := INF
	var narrow := Vector2.ZERO
	for i in 400:
		var k: float = i / 400.0 * (pits.lane.size() - 1)
		var p: Vector2 = pits.lane[int(k)].lerp(pits.lane[int(k) + 1], k - int(k))
		if main.outdoor.terrain._code(p.x, p.y) in [0, 3]:
			_check(false, "the pit lane's on the grass at %.1f, %.1f" % [p.x, p.y])
		for s in range(0, main.built.segments.size(), 5):
			var a := Vector2(main.built.segments[s], main.built.segments[s + 1])
			var b := Vector2(main.built.segments[s + 2], main.built.segments[s + 3])
			var off := Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
			if off < clear:
				clear = off
				narrow = p
	_check(clear > 0.33, "a car fits down the pit lane (%.2f m each side of its middle, at %.1f, %.1f)" % [clear, narrow.x, narrow.y])
	# Every box is in the lane, well off the racing line, and clear of the next one.
	var pts: PackedVector2Array = main.gates.points
	var least := INF
	for b in pits.boxes:
		if not pits.on_lane(b[0]):
			_check(false, "a box is outside the lane")
		least = minf(least, b[0].distance_to(pts[main.gates._nearest(b[0])]))
	_check(least > 0.65 and pits.boxes.size() == 10, "10 boxes, %.2f m or more from the racing line" % least)
	# Round the lap along the racing line, but in through the pits: a stop, then on round.
	var line := func(from: Vector2, to: Vector2) -> PackedVector2Array:
		var out := PackedVector2Array()
		var i: int = main.gates._nearest(from)
		var end: int = main.gates._nearest(to)
		while i != end:
			out.append(pts[i])
			i = (i + 1) % pts.size()
		return out
	var half := pts[main.gates.at[main.gates.at.size() / 2]]
	var start: Vector2 = pts[main.gates.start]
	var from: int = (main.gates.start - 12 + pts.size()) % pts.size()
	main.car = main._new_car(pts[from].x, pts[from].y, (start - pts[from]).angle())
	main.previous_side = main._line_side(main.car.x, main.car.y)
	await _drive(main, line.call(pts[(main.gates.start + 3) % pts.size()], half), 5.0, false, 120.0)
	_check(main.lap_start != null and not main.gates.cut and main.laps == 0, "half a lap driven, nothing cut (%d of %d gates)" % [main.gates.done, main.gates.at.size()])
	main.fuel.left = 60.0
	main.fuel.use = 1.0
	# (leaving the line a little before the lane begins)
	var into: PackedVector2Array = line.call(half, pits.lane[0])
	while not into.is_empty() and into[-1].distance_to(pits.lane[0]) < 1.2:
		into.remove_at(into.size() - 1)
	await _drive(main, into, 4.0, false, 120.0)
	var there: float = 0.0
	while pits._down(there).distance_to(pits.boxes[pits.number - 1][2]) > 0.1:
		there += 0.05
	var way := PackedVector2Array()
	var far := 0.6
	while far < there - 0.7:
		way.append(pits._down(far))
		far += 0.5
	way.append(pits.box)
	await _drive(main, way, 2.6, true)
	var had: float = main.fuel.left
	for i in 65:
		await process_frame
	print("  stopped at %.2f, %.2f; the box is at %s" % [main.car.x, main.car.y, pits.box])
	_check(main.fuel_filling and not main.gates.cut, "stopped in box %d, and it's being lifted out" % pits.number)
	for i in 180:
		await process_frame
	var some: float = main.fuel.left
	_check(some > had + 15.0 and not main.fuel.full(), "some's going in (%.0f s to %.0f s)" % [had, some])
	_check(Vector2(main.car.x, main.car.y).distance_to(pits.stand) < 0.02 and pits.box.distance_to(pits.stand) > 0.7, "it's on the stand, %.2f m out of the lane" % pits.box.distance_to(pits.stand))
	if folder != "":
		await _picture(main, where + layout)
	if where == "cotswold": # (sent off early)
		main.test_input = [0.5, 0.0, 0.0]
		for i in 70:
			await process_frame
		_check(main.fuel_lift <= 0.0 and not main.fuel.full(), "on the throttle, it's put down early (%d%% full)" % roundi(main.fuel.part() * 100.0))
		main.test_input = [0.0, 1.0, 0.0]
		for i in 60:
			await process_frame
		_check(main.fuel_lift <= 0.0, "and not picked up again")
		main.fuel_done = false
	var limit: float = main.sim_time + 20.0
	while (main.fuel.part() < 0.99 or main.fuel_lift > 0.0) and main.sim_time < limit:
		main.test_input = [0.0, 1.0, 0.0]
		await process_frame
	_check(main.fuel.part() > 0.99 and pits.in_box(Vector2(main.car.x, main.car.y), main.car.heading), "filled right up, and back in the box")
	way = PackedVector2Array()
	far = there + 1.2
	while far < 200.0 and pits._down(far).distance_to(pits.lane[-1]) > 0.3:
		way.append(pits._down(far))
		far += 0.5
	way.append(pits.lane[-1])
	await _drive(main, way, 2.6, false)
	await _drive(main, line.call(pts[(main.gates._nearest(pits.lane[-1]) + 6) % pts.size()], half), 5.0, false, 120.0)
	_check(main.laps == 1 and main.lap_counted == [true], "the lap with the stop counts (%s laps, %s)" % [main.laps, main.lap_counted])
	_check(not main.gates.cut and main.gates.done >= main.gates.at.size() / 2 - 1, "back on the track, still not a cut (%d of %d gates)" % [main.gates.done, main.gates.at.size()])
	# Run dry out there.
	main.fuel.left = 0.05
	var began: float = main.sim_time
	while main.sim_time - began < 60.0 and main.fuel_lift <= 0.0:
		main.test_input = [0.5 if main.sim_time - began < 1.0 else 0.0, 0.3, 0.0]
		await process_frame
	var took: float = main.sim_time - began
	_check(took > main.FUEL_CARRY and took < 40.0, "run dry, it's with the mechanic after %.0f s" % took)
	while main.fuel_lift > 0.0 and main.sim_time - began < 70.0:
		await process_frame
	_check(main.fuel.part() > 0.99 and pits.in_box(Vector2(main.car.x, main.car.y), main.car.heading), "filled, and put down in the box")
	_check(main.laps == 1, "the lap it was on is lost%s" % (", the next one counts" if main.lap_valid else ""))
	if folder != "" and where == "cotswold":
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


## The car on the stand, with the whole row of boxes, from over the track.
func _look(main, called: String) -> void:
	var track: Dictionary = main.outdoor_tracks.filter(func(t): return str(t.outdoor).contains("/%s/" % called) and not t.has("layout"))[0]
	main._start_session({"track": track, "mode": "open", "minutes": 5, "speed_class": "tc5", "fuel": 5}, false)
	while main.gates.at.is_empty():
		await process_frame
	main.fuel.left = 60.0
	main._carry_to_pits()
	main.help_shown = false
	main.camera_mode = "rostrum"
	for i in 20:
		await process_frame
	var cam := Camera3D.new()
	main.world.add_child(cam)
	cam.fov = 60.0
	var pits = main.pits
	var ahead := Vector2.from_angle(pits.heading)
	var side: Vector2 = (pits.stand - pits.box).normalized()
	var from: Vector2 = pits.box - side * 3.2 + ahead * 2.6
	var to: Vector2 = pits.boxes[3][0] + side * 0.4
	cam.look_at_from_position(Vector3(from.x, main._ground_height(from.x, from.y) + 2.5, from.y), Vector3(to.x, main._ground_height(to.x, to.y), to.y))
	for i in 4:
		cam.make_current()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, called])
	cam.queue_free()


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
	page._pick(page._shown[k])
	page.go_tab(page.SESSION)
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

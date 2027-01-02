## Practice: where the marshal button puts the car and which way it faces, the ghost car, and the tracks a 1:5 car can't pick.
##   godot --headless --fixed-fps 60 --path . --script res://tools/practice_test.gd
## (Runs the game itself: give config/name a test name first.)
extends SceneTree

const Ghost = preload("res://scripts/ghost.gd")
const LaneLine = preload("res://scripts/lane_line.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")

var failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _init() -> void:
	_run.call_deferred()


func _open(main, track: Dictionary, cls := "club") -> void:
	main._start_session({"track": track, "mode": "open", "minutes": 5, "speed_class": cls, "ghost": true})
	main._join_field_thread()
	main._update_laps()


func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var outdoor: Array = main.outdoor_tracks.filter(func(t) -> bool: return str(t.outdoor).contains("/mendip/") and not t.has("layout"))
	_open(main, outdoor[0])
	_marshal(main)
	_indoors(main)
	await _ghost(main, outdoor[0])
	await _cards(main)
	_test_mode(main, outdoor[0])
	var t = main.tester
	for cls: String in ["lmgt3", "miniclub", "beginner", "modified", "pro", "frontie"]:
		t.show_class(cls)
		_check(CarPhysics.feel_of(t.speed_class()) == CarPhysics.feel_of(cls) and (t.car != "tc" or t.speed_class() == cls), "Test mode opens on %s" % cls)
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)


func _put(main, p: Vector2, heading := 0.0) -> void:
	main.car = main._new_car(p.x, p.y, heading)
	main.prev_x = p.x
	main.prev_y = p.y


func _marshal(main) -> void:
	var g = main.gates
	var f = main.field
	var pts: PackedVector2Array = g.points
	_check(g.ok and main.ai_line != null and main.ai_line.ok, "Mendip has its racing line and its gates (%d)" % g.at.size())
	# Anywhere on the track or just off it, however far round it's been: back in the part of the lap it's on, or at the gate
	# before that. (Near an edge, the nearest part of the line can be another lane's.)
	main.lap_start = main.sim_time
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var wrong := []
	var tried := 0
	for t in 4000:
		var p: Vector2 = pts[r.randi() % pts.size()] + Vector2.from_angle(r.randf() * TAU) * r.randf_range(0.0, 5.0)
		if f.at(p.x, p.y) < -1.2:
			continue
		var done := r.randi_range(1, g.at.size())
		g.done = done
		g.cut = false
		_put(main, p, r.randf() * TAU)
		main._marshal()
		tried += 1
		var at := Vector2(main.car.x, main.car.y)
		if at.distance_to(pts[g.at[done - 1]]) < 0.6:
			continue
		var by: int = f.line_by(pts, at)
		var from: float = g._along[g.at[done - 1]]
		var to: float = g._length if done >= g.at.size() else g._along[g.at[done]]
		var gone: float = fposmod(g._along[by] - from, g._length) if by >= 0 else INF
		if gone > to - from + 0.3 and gone < g._length - 1.1 or by < 0:
			wrong.append("%d of %d, from %s: to %s" % [done, g.at.size(), p, at])
	_check(wrong.is_empty() and tried > 2000, "the marshal always puts it back as far round as it's been (%d tried) %s" % [tried, wrong.slice(0, 5)])
	# Where it is, in the part of the lap it's in, whichever side it's on: pointing at track it can drive straight to.
	var short := []
	var back := []
	var shifted := []
	var least := INF
	for k in range(1, g.at.size()):
		for s in [-0.9, -0.5, 0.0, 0.5, 0.9]:
			var mid: Vector2 = (pts[g.at[k - 1]] + pts[g.at[k]]) / 2.0
			var p: Vector2 = mid.lerp((g.ends[k * 2 + (0 if s < 0.0 else 1)] + g.ends[(k - 1) * 2 + (0 if s < 0.0 else 1)]) / 2.0, absf(s))
			if f.at(p.x, p.y) < 0.15:
				continue
			g.done = k
			g.cut = false
			main.put_down = null
			_put(main, p, float(k))
			main._ask_marshal()
			var at := Vector2(main.car.x, main.car.y)
			var face := Vector2.from_angle(main.car.heading)
			var clear := 0.0
			while clear < 12.0 and f.at(at.x + face.x * clear, at.y + face.y * clear) > 0.05:
				clear += 0.05
			least = minf(least, clear)
			if clear < 1.5:
				short.append("gate %d, %.1f across: %.1f m" % [k, s, clear])
			var i: int = f.line_by(pts, at)
			if face.dot(g._way(i)) < 0.17:
				back.append("gate %d, %.1f across" % [k, s])
			var pose := Vector3(main.car.x, main.car.y, main.car.heading)
			for again in 3:
				main._ask_marshal()
			if pose.distance_to(Vector3(main.car.x, main.car.y, main.car.heading)) > 0.001:
				shifted.append(k)
	_check(short.is_empty(), "it's pointed where there's track ahead (at least %.1f m) %s" % [least, short.slice(0, 6)])
	_check(back.is_empty(), "and never back the way it came %s" % [back.slice(0, 6)])
	_check(shifted.is_empty(), "pressed again before it's driven, the marshal does nothing %s" % [shifted.slice(0, 6)])
	main.car.x += 0.3
	var was = main.car
	main._ask_marshal()
	_check(main.car != was, "once it's moved it can be marshalled again")


## Wherever it's picked up from indoors, pockets between the barriers too, there's a way for it to drive to the racing line.
func _indoors(main) -> void:
	_open(main, main.tracks[0])
	var f = main.field
	var pts: PackedVector2Array = main.ai_line.points
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var stuck := []
	var tried := 0
	var facing := 0
	for t in 3000:
		var p := Vector2(r.randf() * main.track_length, r.randf() * main.track_width)
		main.lap_start = null
		_put(main, p, r.randf() * TAU)
		main._marshal()
		tried += 1
		var at := Vector2(main.car.x, main.car.y)
		var i: int = f._nearest_on(pts, at, true, 0.1)
		if i < 0:
			stuck.append("%s to %s" % [p, at])
		elif Vector2.from_angle(main.car.heading).dot((pts[(i + 3) % pts.size()] - pts[(i - 3 + pts.size()) % pts.size()]).normalized()) > 0.15:
			facing += 1
	_check(stuck.is_empty() and facing == tried, "indoors it's never put in a pocket, and always faces the way the race goes (%d of %d) %s" % [facing, tried, stuck.slice(0, 5)])
	# A pocket by the lap whose only way out is narrower than the car.
	var pocket := LaneLine.new()
	var walls := PackedFloat64Array()
	for w: Array in [[0, 2, 2.9, 2], [3.05, 2, 6, 2], [2.3, 2, 2.3, 3], [3.7, 2, 3.7, 3], [2.3, 3, 3.7, 3]]:
		walls.append_array(w + [0.033])
	pocket.build(walls, PackedFloat64Array(), 6.0, 4.0)
	var lap := PackedVector2Array()
	for k in 200:
		lap.append(Vector2(3, 1) + Vector2(cos(TAU * k / 200.0) * 2.5, sin(TAU * k / 200.0) * 0.5))
	var out: Dictionary = pocket.marshal_to_line(3.0, 2.4, 0.0, lap)
	_check(out.y < 1.8, "and it's lifted out of a pocket it couldn't drive out of (put at %.1f, %.1f)" % [out.x, out.y])


func _ghost(main, outdoor: Dictionary) -> void:
	# A different track: the last one's ghost went with it.
	var there := []
	for track: Dictionary in [main.tracks[0], outdoor, main.tracks[0]]:
		_open(main, track)
		for i in 3:
			await process_frame
		there.append(main.ghost_on and is_instance_valid(main.ghost.visual) and main.ghost.visual.is_inside_tree())
	_check(not false in there, "the ghost's there after every change of track %s" % [there])
	var g := Ghost.new()
	DirAccess.remove_absolute(Ghost.DIR + "/practice_test.json")
	var lap := func(time: float, valid := true) -> bool:
		g.begin_lap()
		for i in 40:
			g.record(i * time / 39.0, time, i, 0.0, 0.0)
		return g.end_lap(time, valid)
	g.open("practice_test")
	_check(lap.call(20.0) and lap.call(18.0) and not lap.call(19.0) and not lap.call(15.0, false), "all time: only a faster lap that counts takes its place")
	g.open("practice_test", true)
	_check(g.has_ghost() and g.pose_at(1.0).x == 18.0, "this session's: the best there's been until there's a lap")
	_check(lap.call(25.0) and g.pose_at(1.0).x == 25.0 and not lap.call(26.0) and lap.call(22.0) and g.pose_at(1.0).x == 22.0, "then the fastest one called out, every time")
	g.open("practice_test")
	_check(g.best_time == 18.0 and g.pose_at(1.0).x == 18.0, "without losing the best ever")
	g.open("practice_test", true)
	lap.call(17.0)
	g.open("practice_test")
	_check(g.best_time == 17.0, "which one in a session can still beat")
	g.clear()


func _cards(main) -> void:
	var page = main.menu._single
	main._set_menu(true, "single")
	page.prefs.source = "local"
	page._pick(main.outdoor_tracks.filter(func(t) -> bool: return CarPhysics.suits_track("tc5", t))[0])
	page._set_pref("speed_class", "tc5")
	for i in 3:
		await process_frame
	page._make_cards(1000)
	var right := func() -> bool:
		for i in page._shown.size():
			if _card(page, i).disabled == CarPhysics.suits_track(page.speed_class(), page._shown[i]):
				return false
		return true
	var grey := range(page._shown.size()).filter(func(i: int) -> bool: return _card(page, i).disabled).size()
	_check(right.call() and grey > 3 and grey < page._shown.size(), "with a 1:5 car, the tracks it can't run on are greyed out (%d of %d)" % [grey, page._shown.size()])
	page._set_pref("speed_class", "club")
	_check(right.call(), "and none are with a 1:10 one")


func _card(page, i: int) -> BaseButton:
	return page._cards[i] if "_cards" in page else page._grid.get_child(i)


## Test mode's sliders are only on the car there, and its laps count for nothing.
func _test_mode(main, track: Dictionary) -> void:
	var moved: Dictionary = main.tester.values.tc
	main.tester.values.tc = {"mass": 1.6}
	main._tester_changed()
	_open(main, track)
	_check(not main._testing() and main._own_car() == main.derived and main.ghost_on, "in Single player the sliders do nothing")
	main._start_session({"track": track, "mode": "open", "minutes": 5, "speed_class": "club", "ghost": true, "leaderboard": true, "test": true})
	_check(main._testing() and main._own_car().of("tc").feel.mass == 1.6, "in Test mode they're on the car")
	_check(not main.ghost_on and main.record_track == "", "with no ghost, and no lap records")
	main._on_menu_action("setup", main.setups.club.merged({"punch": 2.0}, true))
	_check(main.setups.club.punch == 2.0, "the setup sheet can be changed there")
	main._on_menu_action("main_menu", null)
	main.menu._go_single()
	_check(not main.test_mode.on and main.setups.club.punch != 2.0, "and Single player's is as it was")
	main.menu._go_single(true)
	_check(main.test_mode.on and main.setups.club.punch == 2.0 and main.menu._single._tests.visible, "Test mode's is there next time")
	main._set_test_mode(false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.TestMode.PATH % "club"))
	main.tester.values.tc = moved
	main._tester_changed()

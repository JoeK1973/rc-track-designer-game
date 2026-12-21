## godot --headless --path . --script res://tools/marks_test.gd
## The tyre marks (scripts/tyre_marks.gd): rubber from sliding, none from
## driving straight, grass wearing more with every pass, nothing from a car
## in the air or put back; a replay makes the same marks as the session did,
## starts again when it goes back, and the session's come back after it.
extends SceneTree
const TyreMarks = preload("res://scripts/tyre_marks.gd")
const GroundKind = preload("res://scripts/ground_kind.gd")
const OutdoorTrack = preload("res://scripts/outdoor_track.gd")
var fails := 0

func check(what: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", what])


## How much is marked: the sum of every pixel's darkness (0..1).
func total(m) -> float:
	var sum := 0
	for t in m._tiles.values():
		for k in range(3, t.bytes.size(), 4):
			sum += t.bytes[k]
	return sum / 255.0


## A car's poses, 20 a second: from (x, z) moving at vel (m/s), turning at
## spin (rad/s), lift m above the ground.
func path(m, x: float, z: float, vel: Vector2, spin: float, seconds: float, lift := 0.0) -> Array:
	var out := []
	for k in int(seconds * TyreMarks.HZ) + 1:
		var t := float(k) / TyreMarks.HZ
		var px := x + vel.x * t
		var pz := z + vel.y * t
		out.append([Vector3(px, m._ground(px, pz) + lift, pz), Quaternion(Vector3.UP, -spin * t)])
	return out


## Drives a car (a Node3D) along poses as a session would.
func drive(m, car: Node3D, poses: Array) -> void:
	for p in poses:
		car.position = p[0]
		car.quaternion = p[1]
		m.update_live([car], 1.0 / TyreMarks.HZ)
	m.settle()


## The same poses as a replay with one car.
func as_replay(poses: Array) -> Dictionary:
	var frames := PackedFloat32Array()
	for p in poses:
		var v: Vector3 = p[0]
		var q: Quaternion = p[1]
		frames.append_array([v.x, v.y, v.z, q.x, q.y, q.z, q.w, 0.0, 0.0, 1.0])
	return {"cars": [{"id": "a"}], "frames": frames, "seconds": float(poses.size() - 1) / TyreMarks.HZ}


func wait_replay(m) -> void:
	while not m._replay_done:
		OS.delay_msec(5)


func fresh(kind, terrain):
	var m = TyreMarks.new()
	root.add_child(m)
	m.setup(kind, terrain)
	return m


func _init() -> void:
	var car := Node3D.new()
	root.add_child(car)

	# On carpet (indoors).
	var m = fresh(null, null)
	drive(m, car, path(m, 2.0, 2.0, Vector2(5.0, 0.0), 0.0, 1.0))
	check("carpet, straight: no marks", total(m) == 0.0)
	var slide := path(m, 2.0, 4.0, Vector2(3.0, 2.5), 0.0, 0.6) # sideways at 2.5 m/s
	drive(m, car, slide)
	var once := total(m)
	check("carpet, sliding: rubber (%.1f)" % once, once > 5.0)
	var spin := path(m, 6.0, 6.0, Vector2(0.3, 0.0), 9.0, 1.0)
	m._live_prev.clear()
	drive(m, car, spin)
	check("carpet, spinning on the spot: rubber", total(m) > once + 2.0)
	m._live_prev.clear()
	var before := total(m)
	drive(m, car, path(m, 2.0, 8.0, Vector2(3.0, 2.5), 0.0, 0.6, 0.1))
	check("in the air: nothing", total(m) == before)
	m._live_prev.clear()
	for k in 10:
		car.position = Vector3(10.0 + (k % 2) * 5.0, 0.0, 10.0)
		m.update_live([car], 1.0 / TyreMarks.HZ)
	m.settle()
	check("put back on the track: nothing", total(m) == before)

	# A replay of the slide makes the same marks.
	var live_only = fresh(null, null)
	drive(live_only, car, slide)
	var live_total := total(live_only)
	var r := as_replay(slide)
	live_only.begin_replay(r)
	live_only.settle()
	check("a replay starts clean", total(live_only) == 0.0)
	wait_replay(live_only)
	live_only.update_replay(r.seconds, 1.0)
	live_only.settle()
	var replay_total := total(live_only)
	check("the replay's marks match the session's (%.2f, %.2f)" % [replay_total, live_total], absf(replay_total - live_total) < 0.01 * live_total)
	live_only.update_replay(0.1, 1.0)
	live_only.settle()
	check("going back: fewer marks", total(live_only) < replay_total * 0.5)
	live_only.update_replay(r.seconds, 1.0)
	live_only.settle()
	check("and forward again: the same", absf(total(live_only) - replay_total) < 0.01)
	live_only.end_replay()
	live_only.settle()
	check("after the replay: the session's own again", absf(total(live_only) - live_total) < 0.01)

	# Outdoors: the grass wears more with every pass, the tarmac not at all.
	var t = OutdoorTrack.open("res://tracks/tibshelf/track.json")
	var field = t.lane_field()
	var kind := GroundKind.new("res://tracks/tibshelf", field)
	var o = fresh(kind, t.terrain)
	var grass = null
	for j in range(0, 700, 3):
		for i in range(0, 1000, 3):
			var x := i * 0.1
			var z := j * 0.1
			if grass == null and kind.at(x, z) == GroundKind.GRASS and kind.at(x + 3.0, z) == GroundKind.GRASS and field.at(x, z) < -0.6:
				grass = Vector2(x, z)
	check("found grass", grass != null)
	if grass != null:
		var pass_one := path(o, grass.x, grass.y, Vector2(5.0, 0.0), 0.0, 0.5)
		drive(o, car, pass_one)
		var one := total(o)
		check("grass: worn (%.1f)" % one, one > 1.0)
		for k in 4:
			o._live_prev.clear()
			drive(o, car, pass_one)
		check("grass: more worn after five passes (%.1f)" % total(o), total(o) > one * 3.0)

	# A long race's marks worked out quickly: six cars sliding about for
	# ten minutes.
	var frames := PackedFloat32Array()
	var n := 6
	var count := 10 * 60 * TyreMarks.HZ
	for k in count:
		for i in n:
			var a := k * 0.02 + i
			var x := 10.0 + 6.0 * cos(a)
			var z := 10.0 + 6.0 * sin(a)
			var q := Quaternion(Vector3.UP, -(a + PI / 2.0 + 0.4))
			frames.append_array([x, 0.0, z, q.x, q.y, q.z, q.w, 0.0, 0.0, 1.0])
	var long := {"cars": [{}, {}, {}, {}, {}, {}], "frames": frames}
	var t0 := Time.get_ticks_msec()
	m._work_out_replay(long)
	var took := Time.get_ticks_msec() - t0
	print("      ten minutes, six cars: %d marks worked out in %d ms" % [m._replay_marks.size() / TyreMarks.EV, took])
	check("worked out in under 5 s (on its own thread)", took < 5000)
	t0 = Time.get_ticks_msec()
	var race_tiles := {}
	TyreMarks._draw(race_tiles, m._replay_marks, TyreMarks.CELL, [])
	var drew := Time.get_ticks_msec() - t0
	print("      and all drawn in %d ms (on its own thread), on %d tiles" % [drew, race_tiles.size()])
	check("a whole race drawn in under 10 s", drew < 10000)
	# (Marks are made 20 times a second: all four wheels of six cars at once.)
	var frame: PackedFloat32Array = m._replay_marks.slice(0, 24 * TyreMarks.EV)
	TyreMarks._put_down(m._tiles, frame, 0, frame.size(), TyreMarks.CELL) # (the tiles made)
	t0 = Time.get_ticks_usec()
	TyreMarks._put_down(m._tiles, frame, 0, frame.size(), TyreMarks.CELL)
	var one := Time.get_ticks_usec() - t0
	print("      six cars all sliding, one sample's marks: %.3f ms" % (one / 1000.0))
	check("one sample's marks in under 1 ms", one < 1000)

	print("marks_test: %d fails" % fails)
	quit(1 if fails > 0 else 0)

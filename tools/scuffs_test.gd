## godot --headless --path . --script res://tools/scuffs_test.gd
## The barrier scuffs (scripts/barrier_scuffs.gd): a hit leaves one, driving
## past or braking hard beside a barrier doesn't, nor does being put back;
## hitting the same spot again darkens it; there are never more than the
## detail level allows; a replay makes the same ones and starts again when it
## goes back.
extends SceneTree
const BarrierScuffs = preload("res://scripts/barrier_scuffs.gd")
const TrackColliders = preload("res://scripts/track_colliders.gd")
var fails := 0

func check(what: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", what])


func flat(_x: float, _z: float) -> float:
	return 0.0


## A barrier along z = 0 from x = 0 to 20 (a hall beam's radius), the cars
## on the z > 0 side.
func fresh():
	var c := TrackColliders.new(PackedFloat64Array([0.0, 0.0, 20.0, 0.0, 0.032]), PackedFloat64Array())
	var s = BarrierScuffs.new()
	root.add_child(s)
	s.setup(c, flat)
	s.set_level("high", false)
	return s


## Positions 20 a second: from x0 at z0, moving at v (m/s); at time `at` the
## velocity becomes v2 (a hit, or braking).
func path(x0: float, z0: float, v: Vector2, seconds: float, at := INF, v2 := Vector2.ZERO) -> Array:
	var out := []
	var p := Vector3(x0, 0.0, z0)
	var t := 0.0
	var dt := 1.0 / BarrierScuffs.HZ
	for k in int(seconds * BarrierScuffs.HZ) + 1:
		out.append(p)
		var vel := v if t < at else v2
		p += Vector3(vel.x, 0.0, vel.y) * dt
		t += dt
	return out


func drive(s, car: Node3D, points: Array) -> void:
	s._live_prev.clear()
	for p in points:
		car.position = p
		s.update_live([car], 1.0 / BarrierScuffs.HZ)


func as_replay(points: Array) -> Dictionary:
	var frames := PackedFloat32Array()
	for p: Vector3 in points:
		frames.append_array([p.x, p.y, p.z, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0])
	return {"cars": [{"id": "a"}], "frames": frames, "seconds": float(points.size() - 1) / BarrierScuffs.HZ}


func _init() -> void:
	var car := Node3D.new()
	root.add_child(car)

	var s = fresh()
	drive(s, car, path(1.0, 0.2, Vector2(5.0, 0.0), 1.0))
	check("driving along beside it: none", s._scuffs.is_empty())
	drive(s, car, path(1.0, 0.2, Vector2(6.0, 0.0), 1.0, 0.3, Vector2(5.4, 0.0)))
	check("braking hard beside it: none", s._scuffs.is_empty())
	drive(s, car, [Vector3(5, 0, 0.2), Vector3(5, 0, 0.2), Vector3(9, 0, 0.2), Vector3(9, 0, 0.2)])
	check("put back beside it: none", s._scuffs.is_empty())

	# Into it at 3 m/s, bouncing off at 1.
	var hit := path(4.0, 0.6, Vector2(2.0, -3.0), 0.6, 0.15, Vector2(1.5, 1.0))
	drive(s, car, hit)
	check("a hit: one scuff (%d)" % s._scuffs.size(), s._scuffs.size() == 1)
	if s._scuffs.size() == 1:
		var sc: Array = s._scuffs[0]
		check("on the barrier's face, facing the car (%.2f, %.2f) n (%.1f, %.1f)" % [sc[0], sc[1], sc[2], sc[3]],
			absf(sc[1] - 0.032) < 0.01 and sc[3] > 0.9 and sc[0] > 4.0 and sc[0] < 5.0)
		var first: float = sc[5]
		drive(s, car, hit)
		check("the same spot again: still one, darker (%.2f -> %.2f)" % [first, s._scuffs[0][5]], s._scuffs.size() == 1 and s._scuffs[0][5] > first)
	drive(s, car, path(12.0, 0.6, Vector2(-2.0, -3.0), 0.6, 0.15, Vector2(-1.5, 1.0)))
	check("a hit elsewhere: two", s._scuffs.size() == 2)

	# Never more than the level allows; the oldest go.
	var many = fresh()
	many.set_level("low", false)
	for k in 60:
		drive(many, car, path(0.3 * k + 0.3, 0.6, Vector2(0.0, -3.0), 0.5, 0.15, Vector2(0.0, 1.0)))
	check("never more than allowed (%d of %d)" % [many._scuffs.size(), BarrierScuffs.LEVELS.low], many._scuffs.size() == BarrierScuffs.LEVELS.low)
	check("the newest kept", many._scuffs[-1][0] > 17.0)
	many.set_level("high", true) # the headset: medium's
	check("a level change keeps the newest it can (%d)" % many._scuffs.size(), many._scuffs.size() == BarrierScuffs.LEVELS.medium)

	# A replay makes the same ones.
	var r1 = fresh()
	var both := path(4.0, 0.6, Vector2(2.0, -3.0), 0.6, 0.15, Vector2(1.5, 1.0))
	both.append_array(path(both[-1].x + 6.0, 0.6, Vector2(2.0, -3.0), 0.6, 0.15, Vector2(1.5, 1.0)))
	drive(r1, car, both)
	var live: Array = r1._scuffs.map(func(sc): return Vector2(sc[0], sc[1]))
	var r := as_replay(both)
	r1.begin_replay(r)
	check("a replay starts clean", r1._scuffs.is_empty())
	while not r1._replay_done:
		OS.delay_msec(5)
	r1.update_replay(r.seconds)
	var replayed: Array = r1._scuffs.map(func(sc): return Vector2(sc[0], sc[1]))
	check("the replay's match the session's (%d, %d)" % [replayed.size(), live.size()], replayed.size() == live.size() and live.size() == 2
		and replayed[0].distance_to(live[0]) < 0.01 and replayed[1].distance_to(live[1]) < 0.01)
	r1.update_replay(0.5)
	check("going back: fewer (%d)" % r1._scuffs.size(), r1._scuffs.size() == 1)
	r1.update_replay(r.seconds)
	check("and forward again: the same", r1._scuffs.size() == 2)
	r1.end_replay()
	check("after the replay: the session's own", r1._scuffs.size() == 2)

	# Cost: six cars sampled at once, one hitting.
	var cars := []
	for i in 6:
		var c := Node3D.new()
		root.add_child(c)
		cars.append(c)
	var cost = fresh()
	var t0 := Time.get_ticks_usec()
	var worst := 0
	for k in 200:
		var t1 := Time.get_ticks_usec()
		for i in 6:
			(cars[i] as Node3D).position = Vector3(1.0 + i * 3.0 + k * 0.01, 0.0, 0.15 + 0.1 * sin(k * 0.5))
		cost.update_live(cars, 1.0 / BarrierScuffs.HZ)
		worst = maxi(worst, Time.get_ticks_usec() - t1)
	print("      six cars beside a barrier: %.3f ms a sample on average, %.3f at worst" % [(Time.get_ticks_usec() - t0) / 200000.0, worst / 1000.0])
	check("a sample in under 0.5 ms", worst < 500)

	print("scuffs_test: %d fails" % fails)
	quit(1 if fails > 0 else 0)

## What the traces are worked out from: the finer recording, laps cut out of it, laid along
## each other, and what each corner cost. (Its files go in user://: give config/name a test name.)
##   godot --headless --xr-mode off --path . --script res://tools/traces_test.gd
extends SceneTree

const Replay = preload("res://scripts/replay.gd")
const Telemetry = preload("res://scripts/telemetry.gd")
const BestLaps = preload("res://scripts/best_laps.gd")

const W := 12.0 # a rectangle with round corners, driven clockwise from the middle of its top side
const H := 7.0
const R := 1.5
const LINE := {"c": Vector2(W / 2, 0), "d": Vector2(1, 0)}

var failures := 0
var length := 2.0 * (W - 2 * R) + 2.0 * (H - 2 * R) + TAU * R


func check(what: String, ok: bool, detail = "") -> void:
	if not ok:
		failures += 1
	print("%s%s%s" % ["ok    " if ok else "FAIL  ", what, "" if ok else "   %s" % [detail]])


## [x, y, heading] so far round.
func _at(s: float) -> Array:
	s = fposmod(s, length)
	var p := Vector2(W / 2, 0)
	var h := 0.0
	var legs := [W / 2 - R, 0, H - 2 * R, 0, W - 2 * R, 0, H - 2 * R, 0, W / 2 - R]
	for i in legs.size():
		if i % 2 == 0:
			var go := minf(s, legs[i])
			p += Vector2.from_angle(h) * go
			s -= go
		else:
			var go := minf(s, PI / 2 * R)
			var c := p + Vector2.from_angle(h + PI / 2) * R
			p = c + (p - c).rotated(go / R)
			h += go / R
			s -= go
		if s <= 0.0:
			break
	return [p.x, p.y, h]


## 8 m/s, but slow (m/s) from 1 m before to 1 m after the second corner, on lap which.
func _speed(s: float, slow: float, which: int) -> float:
	var from := W / 2 - R + PI / 2 * R + H - 2 * R - 1.0
	var into := fposmod(s, length)
	return slow if floori(s / length) == which and into > from and into < from + PI / 2 * R + 2.0 else 8.0


func _drive(fine: bool, id := "a", slow := 4.0) -> Dictionary:
	var rec := Replay.new()
	var info := {"what": "Practice", "track": {"id": "traces-test", "name": "T", "pieces": []}, "speedClass": "club", "minutes": 0, "laps": 0,
		"cars": [{"id": "1", "car": 1, "name": "You", "livery": "blaze", "you": true}], "line": [LINE.c.x, LINE.c.y, 1.0, 0.0]}
	if fine:
		info.fine_cars = [0]
	rec.begin(info)
	rec.info.id = id
	rec.set_start(0.0)
	var s := -3.0
	var t := 0.0
	var crossed := -1.0
	var n := 0
	var best := INF
	while s < length * 4.0 + 2.0:
		var dt: float = [0.007, 0.0165, 0.012, 0.016][n % 4]
		n += 1
		# (small steps, as the physics takes)
		var before := s
		for k in 10:
			s += _speed(s, slow, 1) * dt / 10.0
		t += dt
		var p := _at(s)
		var q := Quaternion(Vector3.UP, -p[2])
		var v := _speed(s, slow, 1)
		var slowed := v < 5.0
		var row := PackedFloat32Array([p[0], 0, p[1], q.x, q.y, q.z, q.w, 0.0 if slowed else 1.0, 1.0 if slowed else 0.0, 0.2, 0.05, v, 0, 0, 0, 0.001, 0, 0, 0, 9000, 0.1, 0.05])
		rec.sample(t, PackedFloat32Array([p[0], 0, p[1], q.x, q.y, q.z, q.w, 0.05, s / 0.032, 1]), row if fine else PackedFloat32Array())
		if floori(s / length) > floori(before / length):
			var late := (s - floorf(s / length) * length) / 8.0
			if crossed >= 0.0:
				best = minf(best, t - late - crossed)
				rec.lap(t, 0, floori(s / length), t - late, t - late - crossed, best)
			crossed = t - late
	return rec.finish()


func _init() -> void:
	var r := _drive(true)
	check("the finer recording's there", r.has("fine") and absf(r.fine.rows.size() / float(Replay.FINE.size()) - r.seconds * 50.0) < 4.0, r.get("fine", {}).get("rows", []).size())
	check("and nothing's left of how it was asked for", not r.has("fine_cars"))
	# Slow motion: how evenly it goes at a twentieth of the speed, 60 times a second.
	var uneven := func(how: Callable) -> float:
		var turned: Array = []
		var last := 0.0
		for i in 400:
			var p: PackedFloat32Array = how.call(1.2 + i * 0.05 / 60.0)
			var h := 2.0 * atan2(-p[4], p[6])
			if i > 0:
				turned.append(angle_difference(last, h))
			last = h
		var worst := 0.0
		for i in range(1, turned.size()):
			worst = maxf(worst, absf(turned[i] - turned[i - 1]))
		return worst
	var old := _drive(false)
	var straight: float = uneven.call(func(t: float) -> PackedFloat32Array: return Replay.pose(old, 0, t))
	var smooth: float = uneven.call(func(t: float) -> PackedFloat32Array: return Replay.smooth_pose(r, 0, t))
	check("slow motion turns more evenly than it did", smooth < straight * 0.6, [smooth, straight])
	var laps := Telemetry.laps(r, 0, LINE)
	var timed := laps.filter(func(l) -> bool: return l.timed)
	check("four laps, and a bit at each end", timed.size() == 4 and laps.size() <= 6, laps.map(func(l) -> Array: return [l.from, l.to, l.timed]))
	var near := true
	for l in timed:
		near = near and absf(l.to - l.from - l.time) < 0.004
	check("cut at the line, to 4 ms", near, timed.map(func(l) -> Array: return [l.to - l.from, l.time]))
	var best = Telemetry.quickest(laps)
	var way := Telemetry.path(Telemetry.run(r, 0, best.from, best.to))
	check("the way round is as long as it is", absf(way.length - length) < 0.1, [way.length, length])
	var turns := Telemetry.corners(way)
	check("it has four right-hand corners", turns.size() == 4 and turns.all(func(c) -> bool: return c.right), turns)
	var wide := PackedVector2Array() # (a racing line 30 cm to one side)
	for i in 400:
		var a := _at(length * i / 399.0)
		wide.append(Vector2(a[0], a[1]) + Vector2.from_angle(a[2] + PI / 2) * 0.3)
	var by_line := Telemetry.corners(way, wide)
	check("the same ones by the track's racing line", by_line.size() == 4 and range(4).all(func(i) -> bool: return absf(by_line[i].apex - turns[i].apex) < 0.4), by_line)
	# A long one, to its very end.
	var far := {"x": PackedFloat32Array(), "y": PackedFloat32Array()}
	for i in 6000:
		far.x.append(i * 0.05)
		far.y.append(sin(i * 0.01))
	var long_way := Telemetry.path(far)
	var round_it := Telemetry.along(far, long_way)
	check("a long lap is followed to its end", round_it.size() == 6000 and absf(round_it[5998] - long_way.length) < 0.1, round_it.size())
	var slow := Telemetry.trace(Telemetry.run(r, 0, timed[1].from, timed[1].to), way)
	var quick := Telemetry.trace(Telemetry.run(r, 0, timed[0].from, timed[0].to), way)
	var again := Telemetry.trace(Telemetry.run(r, 0, timed[2].from, timed[2].to), way)
	var gap := Telemetry.gap(slow, quick)
	var lost: float = (PI / 2 * R + 2.0) * (1.0 / 4.0 - 1.0 / 8.0)
	check("the slow lap lost what it should", absf(gap[-1] - lost) < 0.005, [gap[-1], lost])
	var worst := 0.0
	for g in Telemetry.gap(again, quick):
		worst = maxf(worst, absf(g))
	check("two laps the same are level all the way, to 5 ms", worst < 0.005, worst)
	var said := Telemetry.report(slow, quick, turns)
	check("it was lost in the second corner", absf(said[1].lost - lost) < 0.03 and absf(said[0].lost) < 0.03 and absf(said[2].lost) < 0.03, said.map(func(c) -> float: return c.lost))
	check("and it says why", " ".join(said[1].why).contains("14 km/h slower") and " ".join(said[1].why).contains("braked, where"), said[1].why)
	check("places and times agree", absf(Telemetry.place_at(slow, Telemetry.value(slow, slow.t, 10.0)) - 10.0) < 0.01)
	# An older replay: no controls, but its speed and the time are there.
	var o := Telemetry.laps(old, 0, LINE).filter(func(l) -> bool: return l.timed)
	var ot := Telemetry.trace(Telemetry.run(old, 0, o[1].from, o[1].to), way)
	check("an older replay has its speed", absf(Telemetry.value(ot, ot.ch.speed, 1.0) - 8.0) < 0.2 and not ot.ch.has("throttle"))
	check("and the time it lost", absf(Telemetry.gap(ot, quick)[-1] - lost) < 0.02, Telemetry.gap(ot, quick)[-1])
	var none := Telemetry.laps(old, 0, null)
	check("without a start line too", none.filter(func(l) -> bool: return l.timed).size() == 4)
	# Kept laps.
	DirAccess.make_dir_recursive_absolute(BestLaps.DIR)
	for f in DirAccess.get_files_at(BestLaps.DIR):
		if f.begins_with("traces-test"):
			DirAccess.remove_absolute(BestLaps.DIR + "/" + f)
	for i in 7:
		BestLaps.add(_drive(true, "s%d" % i))
	BestLaps.settle()
	var kept := BestLaps.read(r.track, "club")
	check("the quickest few sessions' best laps are kept", kept.size() == BestLaps.MOST, kept.size())
	var k: Dictionary = kept[0]
	var kt := Telemetry.trace(Telemetry.run(k.replay, 0, k.from, k.to), way)
	worst = 0.0
	for g in Telemetry.gap(kt, quick):
		worst = maxf(worst, absf(g))
	check("and are the same laps", worst < 0.005, worst)
	var tested := _drive(true, "t")
	tested.test = true
	tested.track = {"id": "traces-test-2", "name": "T", "pieces": []}
	BestLaps.add(tested)
	BestLaps.settle()
	check("Test mode's aren't", BestLaps.read(tested.track, "club").is_empty())
	print("%d failure%s" % [failures, "" if failures == 1 else "s"])
	quit(1 if failures > 0 else 0)

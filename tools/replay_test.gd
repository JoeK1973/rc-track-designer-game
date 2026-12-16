## Plays back a session recorded by the website (its tools/replayCheck.mjs
## writes one) and records one of its own:
##   godot --headless --path . -s res://tools/replay_test.gd -- replay.json
extends SceneTree

const Replay = preload("res://scripts/replay.gd")
const ReplayStore = preload("res://scripts/replay_store.gd")

var failures := 0


func check(what: String, ok: bool, detail = "") -> void:
	if not ok:
		failures += 1
	print("%s%s%s" % ["ok    " if ok else "FAIL  ", what, "" if ok else "   %s" % [detail]])


func _info(cars: int, laps := 2) -> Dictionary:
	return {"what": "Race", "track": {"name": "T", "pieces": []}, "speedClass": "club", "minutes": 0, "laps": laps,
		"cars": range(cars).map(func(i) -> Dictionary: return {"id": str(i + 1), "car": i + 1, "name": "D%d" % (i + 1), "livery": "blaze", "you": i == 0})}


## Round a 4 m circle at 8 m/s, i behind.
func _pose(t: float, i: int) -> PackedFloat32Array:
	var a := maxf(0.0, t - 5.0) * 2.0 - i * 0.2
	var h := -a - PI / 2.0
	return PackedFloat32Array([5.0 + 4.0 * cos(a), 0, 5.0 + 4.0 * sin(a), 0, sin(h / 2.0), 0, cos(h / 2.0), 0.1 * i, a * 100.0, 1])


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.ends_with(".json"):
			_website(JSON.parse_string(FileAccess.get_file_as_string(arg)))
	var rec := Replay.new()
	rec.begin(_info(3))
	rec.set_start(105.0)
	var t := 100.0
	var n := 0
	var laps := [[108.2, 0, 1, 3.2, 3.2, 3.2], [108.4, 1, 1, 3.4, 3.4, 3.4], [111.1, 1, 2, 6.1, 2.7, 2.7], [111.5, 0, 2, 6.5, 3.3, 3.2]]
	while t < 112.0:
		var poses := PackedFloat32Array()
		for i in 3:
			poses.append_array(_pose(t - 100.0, i))
		rec.sample(t, poses)
		while not laps.is_empty() and laps[0][0] <= t:
			rec.lap.callv(laps.pop_front())
		t += [0.007, 0.016, 0.031, 0.08][n % 4]
		n += 1
	var r := rec.finish()
	check("how long it is", absf(r.seconds - 12.0) < 0.11, r.seconds)
	check("the start", absf(r.start - 5.0) < 1e-3, r.start)
	var worst := 0.0
	var at := 0.0
	while at < r.seconds:
		if absf(at - 5.0) > 0.15: # (they go from nothing to 8 m/s at once there)
			for i in 3:
				var got := Replay.pose(r, i, at)
				var want := _pose(at, i)
				worst = maxf(worst, Vector2(got[0] - want[0], got[2] - want[2]).length())
		at += 0.0137
	check("the cars are where they were, to 2 cm", worst < 0.02, worst)
	check("and as fast", absf(Replay.speed(r, 0, 8.0) - 8.0) < 0.1, Replay.speed(r, 0, 8.0))
	var order := func(x: float) -> String: return "".join(Replay.places(r, x).map(func(p) -> String: return str(p.index)))
	check("the order as it changed", order.call(9.0) == "012" and order.call(11.2) == "102" and order.call(12.0) == "102", order.call(11.2))
	# A long practice keeps its end.
	var long := Replay.new()
	long.begin(_info(1, 0), Replay.LONGEST)
	for k in 45 * 60 * 10 + 1:
		long.sample(k / 10.0, PackedFloat32Array([fmod(k / 10.0, 20.0), 0, k / 10.0, 0, 0, 0, 1, 0, 0, 1]))
	var l := long.finish()
	check("the last half hour of a long practice", l.seconds >= Replay.LONGEST and l.seconds < Replay.LONGEST + 180.0, l.seconds)
	check("with its clock right", absf(Replay.pose(l, 0, l.seconds)[2] - 2700.0) < 0.1 and absf(l.seconds - l.start - 2700.0) < 0.1, [l.start, l.seconds])
	var still := Replay.new()
	still.begin(_info(1))
	for k in 200:
		still.sample(k / 10.0, _pose(0.0, 0))
	var slow := Replay.new()
	slow.begin(_info(1))
	for k in 11:
		slow.sample(k / 2.0, _pose(5.0 + k / 2.0, 0))
	check("a slow computer's session is", not slow.finish().is_empty())
	check("a parked car isn't worth keeping", still.finish().is_empty())
	_files(r)
	print("%d failure%s" % [failures, "" if failures == 1 else "s"])
	quit(1 if failures > 0 else 0)


func _website(from: Dictionary) -> void:
	var r: Dictionary = from.replay
	r.frames = PackedFloat32Array(r.frames)
	var worst := 0.0
	var same := true
	for w in from.want:
		for i in w.poses.size():
			var got := Replay.pose(r, i, w.t)
			for k in got.size():
				worst = maxf(worst, absf(got[k] - w.poses[i][k]) / maxf(1.0, absf(w.poses[i][k])))
		worst = maxf(worst, absf(Replay.speed(r, 1, w.t) - w.speed) / 100.0)
		var places := Replay.places(r, w.t)
		for i in places.size():
			for key in places[i]:
				if absf(float(places[i][key]) - float(w.places[i][key])) > 1e-3:
					same = false
	check("the website's replay plays the same here", worst < 1e-4, worst)
	check("in the same order, with the same laps", same)


## Saving, keeping, pruning and deleting (in this run's own user folder: run it with another APPDATA).
func _files(r: Dictionary) -> void:
	if not ReplayStore.list().is_empty():
		print("(replays are saved here already: the files weren't tested)")
		return
	for i in ReplayStore.RECENT + 3:
		var one := r.duplicate()
		one.id = "test-%d" % i
		one.at = 1000 + i
		check("saved %d" % i, ReplayStore.save(one))
		if i == 0:
			ReplayStore.keep(one.id, true)
	var list := ReplayStore.list()
	check("the last few and the kept one are there", list.size() == ReplayStore.RECENT + 1 and list[0].id == "test-12" and list[-1].id == "test-0", list.size())
	check("the others' files went", ReplayStore.open("test-1").is_empty() and ReplayStore.open("test-2").is_empty())
	var back := ReplayStore.open("test-0")
	check("read back the same", not back.is_empty() and back.frames == r.frames and back.events == r.events and back.cars == r.cars)
	ReplayStore.settle_all()
	print("      %.0f KB for %.0f s of 3 cars" % [FileAccess.get_file_as_bytes("user://replays/test-0.replay").size() / 1024.0, r.seconds])
	for e in list:
		ReplayStore.delete(e.id)
	check("all deleted", ReplayStore.list().is_empty() and DirAccess.get_files_at("user://replays").size() == 1)

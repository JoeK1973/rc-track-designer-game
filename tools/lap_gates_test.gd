## Mini-sectors (lap_gates.gd): a lap counts only if it goes all the way round, and the
## marshal takes a car that cut back to where it left the track.
##   godot --headless --fixed-fps 60 --path . --script res://tools/lap_gates_test.gd
## With -- --race=<track folder> (or --race=indoors), --car-class= and --skill= it has
## computer drivers race there instead, and checks that none of their laps would be called
## cut. With -- --wide=<track folders, or all> it checks that a gate never stops short of the
## edge of the tarmac, so a fair lap can't be a cut. (Runs the game itself: give config/name a
## test name first.)
extends SceneTree

const LapGates = preload("res://scripts/lap_gates.gd")

var failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _init() -> void:
	_run.call_deferred()


## Drives along the racing line from one of its points to another, gate checks and all.
func _drive(main, from: int, to: int, off := 0.0) -> void:
	var pts: PackedVector2Array = main.gates.points
	var n := pts.size()
	var i := from
	while i != to:
		var k := (i + 1) % n
		var side := (pts[k] - pts[i]).normalized().orthogonal() * off
		_go(main, pts[k] + side)
		i = k


func _go(main, p: Vector2) -> void:
	var a := Vector2(main.car.x, main.car.y)
	var steps := maxi(1, ceili(a.distance_to(p) / 0.05))
	for s in steps:
		main.prev_x = main.car.x
		main.prev_y = main.car.y
		var q := a.lerp(p, float(s + 1) / steps)
		main.car.x = q.x
		main.car.y = q.y
		main.sim_time += 0.02
		main._update_laps()


func _put(main, p: Vector2) -> void:
	main.car.x = p.x
	main.car.y = p.y
	main.prev_x = p.x
	main.prev_y = p.y
	main.previous_side = main._line_side(p.x, p.y)


func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var named := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--race="):
			named = true
			for name in arg.get_slice("=", 1).split(","):
				await _race(main, name)
		elif arg.begins_with("--wide="):
			named = true
			_wide(main, arg.get_slice("=", 1).split(","))
	if not named:
		await _laps(main, main.tracks[0])
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)


## A car just inside the edge of its own lane goes through every gate, however far that is from
## the racing line; and where a gate stops for another lane, there's no barrier beyond it that
## this lane goes on to.
func _wide(main, names: PackedStringArray) -> void:
	for track: Dictionary in _named(main, names):
		var began := Time.get_ticks_msec()
		_open(main, track, "open")
		var opened := Time.get_ticks_msec() - began
		var g = main.gates
		began = Time.get_ticks_usec()
		g.build(main.ai_line, main.field, main.built, main.outdoor != null)
		var took := (Time.get_ticks_usec() - began) / 1000
		var f = main.field
		var walls := _barriers(main)
		var short := []
		var behind := []
		var kerb := []
		var widest := 0.0
		for k in g.at.size():
			var mid: Vector2 = g.points[g.at[k]]
			var near: PackedVector2Array = g._walls_near(mid)
			for s in 2:
				var end: Vector2 = g.ends[k * 2 + s]
				var d := (end - mid).normalized()
				var r := 0.0
				while r < 15.0 and f.at(mid.x + d.x * r, mid.y + d.y * r) > 0.0 and g._ours(f, g.at[k], mid + d * r, r, near) and g._wall_at(mid, d, near) > r:
					r += 0.05
				var out := mid.distance_to(end)
				widest = maxf(widest, r)
				if out < r - 0.1:
					short.append("gate %d %s: lane to %.1f m, gate to %.1f" % [k, "LR"[s], r, out])
				if f.at(end.x, end.y) > 0.0:
					for q: Array in walls:
						var hit = Geometry2D.segment_intersects_segment(end, end + d * 1.5, q[0], q[1])
						if hit != null and hit.distance_to(end) > 0.3:
							behind.append("gate %d %s at %.1f m: barrier %.1f beyond" % [k, "LR"[s], out, hit.distance_to(end)])
							break
					var more := 0.0
					while more < 1.0 and f.at(end.x + d.x * more, end.y + d.y * more) > 0.0:
						more += 0.05
					if more > 0.3 and more < 1.0 and g._wall_at(mid, d, near) > out + 0.1:
						kerb.append("%d %s at %.1f m: %.1f" % [k, "LR"[s], out, more])
		_check(g.ok and short.is_empty(), "%s: %d gates reach the edge of the lane (up to %.1f m; %d ms to work out, opened in %d) %s" % [track.name, g.at.size(), widest, took, opened, short.slice(0, 4)])
		if not kerb.is_empty():
			print("      %d stop at another lane with a kerb or grass just beyond: %s" % [kerb.size(), kerb.slice(0, 6)])
		if not behind.is_empty():
			print("      %d stop at another lane with a barrier beyond: %s" % [behind.size(), behind.slice(0, 6)])


## The tracks of those names: folders of outdoor ones, "all" of them, "indoors", or an indoor
## track's own .json file.
func _named(main, names: PackedStringArray) -> Array:
	var out := []
	for name in names:
		if name == "indoors":
			out.append_array(main.tracks)
		elif name.ends_with(".json"):
			out.append_array(main.TrackLoader.load_file(name))
		else:
			out.append_array(main.outdoor_tracks.filter(func(t) -> bool: return name == "all" or str(t.outdoor).get_base_dir().get_file() == name))
	return out


func _barriers(main) -> Array:
	var out := []
	var segs: PackedFloat64Array = main.built.segments
	for i in range(0, segs.size(), 5):
		out.append([Vector2(segs[i], segs[i + 1]), Vector2(segs[i + 2], segs[i + 3])])
	return out


func _open(main, track: Dictionary, mode: String, more := {}) -> void:
	main._start_session({"track": track, "mode": mode, "minutes": 5, "speed_class": more.get("cls", "club"), "ai": 5, "skill": more.get("skill", "medium"), "race_laps": 3})
	main._join_field_thread()
	main._take_gates()


func _laps(main, track: Dictionary) -> void:
	_open(main, track, "open")
	main.set_process(false)
	main.set_physics_process(false)
	var g = main.gates
	var pts: PackedVector2Array = g.points
	var n := pts.size()
	print("      %d gates round %.0f m" % [g.at.size(), g._length])
	_check(g.ok and g.at.size() > 10, "the track has its gates")
	var near: int = (g.start - 6 + n) % n
	# A whole lap.
	_put(main, pts[near])
	_drive(main, near, (g.start + 3) % n)
	_check(main.lap_start != null and main.laps == 0, "crossing the line starts a lap")
	_drive(main, (g.start + 3) % n, near)
	_check(g.round() and not g.cut, "all the way round is through every gate (%d of %d)" % [g.done, g.at.size()])
	_drive(main, near, (g.start + 3) % n)
	_check(main.laps == 1 and main.best_lap != null and g.done <= 1, "and it counts")
	# Just over the line and back again.
	var best: float = main.best_lap
	_drive(main, (g.start + 3) % n, g.at[1])
	_put(main, pts[near])
	_drive(main, near, (g.start + 3) % n)
	_check(main.laps == 1 and main.best_lap == best and main.lap_counted[-1] == false, "missing the rest of the lap out doesn't")
	# Out of one lane into a later one: cut, and the marshal takes it back.
	var third: int = g.at.size() / 3
	_drive(main, (g.start + 3) % n, (g.at[third] + 2) % n)
	var left_at: int = g.done
	_check(left_at == third + 1 and not g.cut, "a third of the way round, a third of the gates")
	var on := third + 5
	_put(main, pts[(g.at[on] - 3 + n) % n])
	_drive(main, (g.at[on] - 3 + n) % n, (g.at[on] + 3) % n)
	_check(g.cut and g.done == left_at and main._hud_state(1.0).valid == false, "coming back on further round is a cut, and says so")
	var laps_done: int = main.laps
	main._marshal()
	var there: Vector2 = pts[g.at[left_at - 1]]
	var dir: Vector2 = g.ways[left_at - 1]
	_check(Vector2(main.car.x, main.car.y).distance_to(there) < 0.4 and Vector2.from_angle(main.car.heading).dot(dir) > 0.9 and not g.cut,
		"the marshal puts it on the racing line where it left, facing the right way")
	main.previous_side = main._line_side(main.car.x, main.car.y)
	_drive(main, (g.at[left_at - 1] + 2) % n, (g.start + 3) % n)
	_check(main.laps == laps_done + 1, "and the lap counts once it's gone the whole way")
	# Without the marshal, driving back to where it left does as well.
	_drive(main, (g.start + 3) % n, (g.at[third] + 2) % n)
	_put(main, pts[(g.at[on] - 3 + n) % n])
	_drive(main, (g.at[on] - 3 + n) % n, (g.at[on] + 3) % n)
	_put(main, pts[(g.at[third] + 2) % n])
	_drive(main, (g.at[third] + 2) % n, (g.start + 3) % n)
	_check(main.laps == laps_done + 2, "so does going back for them")
	# Not cut, the marshal leaves it where it is.
	_drive(main, (g.start + 3) % n, (g.at[third] + 4) % n)
	var was := Vector2(main.car.x, main.car.y)
	main._marshal()
	_check(was.distance_to(Vector2(main.car.x, main.car.y)) < 1.2 and g.done == third + 1, "one that hasn't cut goes back where it stopped (%.2f m away)" % was.distance_to(Vector2(main.car.x, main.car.y)))
	# Put down just past a gate it hadn't got to: that's not one it's missed.
	var after: Vector2 = pts[g.at[g.done]] + g.ways[g.done] * 0.1
	main.gates.put_at(after)
	_check(g.done == third + 2, "the marshal putting it down just past the next gate counts as going through it")
	g.done -= 1
	# Over the barrier into another lane, and the marshal called before a gate's been crossed.
	_put(main, (pts[g.at[on]] + pts[g.at[on + 1]]) / 2.0)
	main._marshal()
	_check(Vector2(main.car.x, main.car.y).distance_to(pts[g.at[third]]) < 0.4, "over a barrier into another lane, it goes back too")
	# Put back just behind the line: the same lap.
	_drive(main, (g.at[third] + 2) % n, (g.start + 3) % n)
	var count: int = main.lap_times.size()
	for i in 200:
		main.sim_time += 0.02
	_put(main, pts[near])
	_drive(main, near, (g.start + 3) % n)
	_check(main.lap_times.size() == count and main.lap_start != null, "crossing the line again before the first gate isn't a lap")
	main._reset_car()
	_check(g.done == 0 and not g.cut, "resetting starts again")
	if main.outdoor == null:
		var ways_round := range(g.at.size()).filter(func(k: int) -> bool: return _way_round(g, main.colliders.segments, k))
		_check(ways_round.is_empty(), "however wide a car runs, the barriers leave no way round a gate %s" % [ways_round])


## Whether a car (its middle no nearer a barrier than 5 cm) can get from just before a gate to just
## after it without going through it, or all the way round the lap.
func _way_round(g, segs: PackedFloat64Array, k: int) -> bool:
	const CELL := 0.05
	var walls := []
	for i in range(0, segs.size(), 5):
		walls.append([Vector2(segs[i], segs[i + 1]), Vector2(segs[i + 2], segs[i + 3]), segs[i + 4] + 0.05])
	for q: int in [k, (k + g.at.size() / 2) % g.at.size()]:
		walls.append([g.ends[q * 2], g.ends[q * 2 + 1], CELL * 1.1])
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p: Vector2 in g.points:
		lo = lo.min(p)
		hi = hi.max(p)
	lo -= Vector2(2, 2)
	hi += Vector2(2, 2)
	var nx := int((hi.x - lo.x) / CELL) + 1
	var ny := int((hi.y - lo.y) / CELL) + 1
	var full := PackedByteArray()
	full.resize(nx * ny)
	for w: Array in walls:
		var box := Rect2(w[0], Vector2.ZERO).expand(w[1]).grow(w[2])
		for y in range(maxi(0, int((box.position.y - lo.y) / CELL)), mini(ny - 1, int((box.end.y - lo.y) / CELL) + 1) + 1):
			for x in range(maxi(0, int((box.position.x - lo.x) / CELL)), mini(nx - 1, int((box.end.x - lo.x) / CELL) + 1) + 1):
				var p := lo + Vector2(x, y) * CELL
				if Geometry2D.get_closest_point_to_segment(p, w[0], w[1]).distance_to(p) < w[2]:
					full[y * nx + x] = 1
	var cell := func(p: Vector2) -> int: return roundi((p.y - lo.y) / CELL) * nx + roundi((p.x - lo.x) / CELL)
	var mid: Vector2 = g.points[g.at[k]]
	var from: int = cell.call(mid - g.ways[k] * 0.2)
	var to: int = cell.call(mid + g.ways[k] * 0.2)
	var next := PackedInt32Array([from])
	while not next.is_empty():
		var c := next[-1]
		next.remove_at(next.size() - 1)
		if c == to:
			return true
		for d: int in [1, -1, nx, -nx]:
			var e := c + d
			if e >= 0 and e < nx * ny and full[e] == 0:
				full[e] = 1
				next.append(e)
	return false


func _race(main, name: String) -> void:
	var cls := "club"
	var skill := "medium"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--car-class="):
			cls = arg.get_slice("=", 1)
		elif arg.begins_with("--skill="):
			skill = arg.get_slice("=", 1)
	var all := _named(main, [name])
	for track: Dictionary in all:
		_open(main, track, "race", {"cls": cls, "skill": skill})
		var g = main.gates
		_check(g.ok, "%s: %d gates round %.0f m" % [track.name, g.at.size(), g._length])
		if not g.ok:
			continue
		main.countdown = 0.0
		var each := {}
		var cuts := 0
		var whole := 0
		var where := {}
		var marshalled := 0
		var began: float = main.sim_time
		while main.sim_time - began < 200.0 and not main.ai_cars.all(func(d) -> bool: return d.finished):
			# (a step at a time, as the game does its own car's: see _step_ai)
			await process_frame
			main.car.x = 0.3
			main.car.y = 0.3
			for d in main.ai_cars:
				var p := Vector2(d.car.x, d.car.y)
				if not each.has(d):
					var mine = LapGates.new()
					for v in ["ok", "points", "start", "at", "ends", "ways", "_along", "_length", "_outdoors"]:
						mine.set(v, g.get(v))
					each[d] = {"g": mine, "p": p, "laps": d.laps, "on": false}
				var e: Dictionary = each[d]
				if e.g.done < g.at.size(): # (where it goes past its next gate, however wide)
					var way: Vector2 = g.ways[e.g.done]
					var mid: Vector2 = g.points[g.at[e.g.done]]
					if (e.p - mid).dot(way) <= 0.0 and (p - mid).dot(way) > 0.0:
						e.get_or_add("by", {})[e.g.done] = p
				var jumped: bool = p.distance_to(e.p) > 0.6
				if d.lap_start != null and not e.on:
					e.on = true
					e.g.begin_at(p)
				elif jumped: # (a marshal: not a lap to judge)
					marshalled += 1
					e.g.begin_at(p)
				elif e.on and d.laps == e.laps and e.g.moved(e.p, p):
					cuts += 1
					var k: int = e.g.done
					var out: Vector2 = g.ends[k * 2 + 1] - g.ends[k * 2]
					var to_line: float = (g.points[g.at[k]] - g.ends[k * 2]).length()
					var was: Vector2 = e.get("by", {}).get(k, p)
					where["gate %d at %s: %.1f m left of the line to %.1f right, went by %.1f right" % [k, g.points[g.at[k]].snapped(Vector2.ONE * 0.1), to_line, out.length() - to_line, (was - g.points[g.at[k]]).dot(out.normalized())]] = true
					e.g.begin_at(p)
				if d.laps > e.laps:
					e.laps = d.laps
					whole += int(e.g.round())
					if not e.g.round():
						where["finished with %d of %d" % [e.g.done, g.at.size()]] = true
					e.g.begin_at(p)
				e.p = p
		var laps := 0
		for d in main.ai_cars:
			laps += d.laps
		_check(cuts == 0 and whole == laps and laps > 0, "%s: %d of %d laps go through every gate%s%s" % [track.name, whole, laps, "" if marshalled == 0 else " (%d marshalled)" % marshalled, "" if where.is_empty() else "  " + str(where.keys())])
		main.set_process(true)

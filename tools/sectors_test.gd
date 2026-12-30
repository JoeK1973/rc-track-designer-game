## Sector times (sectors.gd): the lap in three equal parts, their colours, the splits and the
## ideal lap, driven round tracks in the game itself.
##   godot --headless --fixed-fps 60 --path . --script res://tools/sectors_test.gd
## -- --shot=<file.png> saves a picture of the display too (not headless).
extends SceneTree

const Sectors = preload("res://scripts/sectors.gd")
const LapLog = preload("res://scripts/lap_log.gd")

var failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _init() -> void:
	_run.call_deferred()


func _near(a, b) -> bool:
	return a != null and absf(float(a) - float(b)) < 1e-6


func _run() -> void:
	_sums()
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	await _drives(main, main.tracks[0], true)
	for t: Dictionary in main.outdoor_tracks.slice(0, 2):
		await _drives(main, t, false)
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)


## A lap of these three times, starting at the clock.
func _lap(s, now: float, times: Array, counted := true, whole := true) -> Array:
	s.begin(now, whole)
	var gone := 0.0
	for k in 2:
		gone += times[k]
		s.reached(gone, now + gone)
	return s.finish(gone + times[2], now + gone + times[2], counted)


func _kinds(s, now := 0.0) -> Array:
	return s.state(now).rows.map(func(r): return r.kind if r != null else "")


func _sums() -> void:
	print("the sums")
	var s := Sectors.new()
	_check(s.ideal() == null and s.state(0.0).rows == [null, null, null], "nothing to show at first")
	_lap(s, 0.0, [3.0, 3.0, 3.0])
	_check(_kinds(s) == ["purple", "purple", "purple"] and _near(s.ideal(), 9.0) and s.split == null, "a first lap's sectors are all the fastest, with nothing to split against")
	_lap(s, 9.0, [2.9, 3.2, 3.0])
	_check(_kinds(s) == ["purple", "yellow", "yellow"], "faster is purple, slower or the same yellow")
	_check(_near(s.split.gap, 0.1) and s.split.sector == 3, "at the line the split is the whole lap against the best (%s)" % Sectors.gap_text(s.split.gap))
	_check(_near(s.ideal(), 8.9), "the ideal lap takes the best of both")
	_lap(s, 18.1, [2.95, 3.0, 2.99])
	_check(_kinds(s) == ["green", "yellow", "purple"], "quicker than the best lap's there but not your quickest is green")
	_check(_near(s.best_time, 8.94) and _near(s.ideal(), 2.9 + 3.0 + 2.99), "a new best lap")
	s.begin(100.0)
	s.reached(2.925, 102.925)
	_check(Sectors.gap_text(s.split.gap) == "−0.025" and s.split.kind == "green" and s.state(103.0).flash and not s.state(106.0).flash, "0.025 up on it says −0.025, for a moment")
	_check(s.state(103.0).rows[1] == null, "the last lap's sectors go as the first of this one ends")
	s.finish(9.0, 109.0, false)
	s = Sectors.new()
	_lap(s, 0.0, [3.0, 3.0, 3.0])
	_lap(s, 9.0, [1.0, 1.0, 1.0], false)
	_check(_near(s.ideal(), 9.0) and _near(s.best_time, 9.0), "a lap that doesn't count doesn't go towards it")
	var got := _lap(s, 20.0, [1.0, 2.8, 3.1], true, false)
	_check(got[0] == null and _near(got[1], 2.8) and _near(s.ideal(), 8.8) and _near(s.best_time, 9.0) and s.split == null, "from a grid past the line, sector 1 isn't timed but the others are")
	s.begin(40.0)
	s.join(1)
	s.reached(6.0, 46.0)
	s.finish(9.0, 49.0, true)
	_check(_near(s.best[1], 2.8) and _near(s.best[2], 3.0), "nor is one it joined part of the way through")
	s.forget()
	_check(s.ideal() == null and s.best_lap.is_empty() and s.split == null, "a new session starts again")
	_check([Sectors.gap_text(0.1104), Sectors.gap_text(-0.0001), Sectors.gap_text(null)] == ["+0.110", "±0.000", ""], "splits are to the thousandth")
	var log_ := LapLog.new()
	log_.begin("Open practice", "Test", "Club")
	log_.add(9.0, true, [3.0, 3.0, 3.0])
	log_.add(8.0, false, [2.0, 3.0, null])
	log_.add(9.1, true, [2.9, 3.1, 3.1])
	var csv := LapLog.csv(log_.sessions)
	_check(_near(LapLog.sectors(log_.sessions[0]).ideal, 8.9) and csv.contains("Ideal lap,8.900") and csv.contains("Counted,Sector 1 (s),Sector 2 (s),Sector 3 (s)")
		and csv.contains("2,8.000,no (cut),2.000,3.000,\r\n") and csv.contains("3,9.100,yes,2.900,3.100,3.100"), "the lap times page's files have them")
	log_.begin("Open practice", "Test", "Club")
	log_.add(9.0, true)
	_check(LapLog.sectors(log_.sessions[1]) == null and LapLog.csv([log_.sessions[1]]).contains("Lap,Time (s),Counted\r\n1,9.000,yes\r\n"), "and are as they were without any")


## Along the racing line from one of its points to another, at speeds (m/s) for each third of the lap.
func _go(main, from: int, to: int, speeds: Array) -> void:
	var g = main.gates
	var n: int = g.points.size()
	var i := from
	while i != to:
		var next := (i + 1) % n
		var a := Vector2(main.car.x, main.car.y)
		var b: Vector2 = g.points[next]
		var v: float = speeds[clampi(int(g._along[i] / g._length * 3.0), 0, 2)]
		var steps := maxi(1, ceili(a.distance_to(b) / 0.02))
		for k in steps:
			main.prev_x = main.car.x
			main.prev_y = main.car.y
			var p := a.lerp(b, float(k + 1) / steps)
			main.car.x = p.x
			main.car.y = p.y
			main.sim_time += a.distance_to(b) / steps / v
			main._update_laps()
		i = next


## Where the display puts them, and its smaller size.
func _places_it(main) -> void:
	root.mode = Window.MODE_WINDOWED # (headless, it's 64 px wide: nothing would have room)
	root.size = Vector2i(1600, 900)
	var was: Dictionary = {"at": main.settings.sectors_at, "size": main.settings.hud_size}
	var hud = main.race_hud
	var seen := {}
	for at in ["left", "right"]:
		for size in ["normal", "small"]:
			main.settings.sectors_at = at
			main.settings.hud_size = size
			main._lay_race_hud()
			var state: Dictionary = main._hud_state(1.0)
			state.places = [{"car": "1", "name": "You", "laps": 2, "finished": false, "you": true}]
			hud.show_state(state)
			seen[at + size] = {"k": hud.scale.x, "laps": Rect2(hud._laps_panel.position, hud._laps_panel.size),
				"sectors": Rect2(hud._sectors_panel.position, hud._sectors_panel.size), "places": Rect2(hud._places_panel.position, hud._places_panel.size), "wide": hud.size.x}
	_check(is_equal_approx(seen.leftsmall.k, seen.leftnormal.k * 0.85), "small is 15% smaller")
	_check(seen.leftnormal.sectors.position.y > seen.leftnormal.laps.end.y and seen.leftnormal.sectors.position.x == 14.0, "sectors under the lap times")
	for size in ["normal", "small"]:
		var r: Dictionary = seen["right" + size]
		_check(absf(r.sectors.end.x - (r.wide - 14.0)) < 0.01 and r.places.position.y > r.sectors.end.y and not r.sectors.intersects(r.laps), "or top right, above the positions (%s)" % size)
	main.settings.sectors_at = was.at
	main.settings.hud_size = was.size
	main._lay_race_hud()


func _drives(main, track: Dictionary, picture: bool) -> void:
	main._start_session({"track": track, "mode": "open", "minutes": 5, "speed_class": "club"})
	main._join_field_thread()
	main._take_gates()
	main.set_process(false)
	main.set_physics_process(false)
	var g = main.gates
	var s = main.sectors
	print(str(track.get("name", "")))
	if not g.ok:
		_check(not main._hud_state(1.0).has("sectors"), "no racing line, so no sectors")
		return
	var n: int = g.points.size()
	var L: float = g._length
	var marks: Array = Array(g.thirds).map(func(k: int) -> float: return g._along[g.at[k]])
	_check(marks.size() == 2 and absf(marks[0] - L / 3.0) < 0.3 and absf(marks[1] - L * 2.0 / 3.0) < 0.3, "three equal sectors: %.1f, %.1f and %.1f m" % [marks[0], marks[1] - marks[0], L - marks[1]])
	var before: int = (g.start - 6 + n) % n
	var after: int = (g.start + 3) % n
	var p: Vector2 = g.points[before]
	main.car.x = p.x
	main.car.y = p.y
	main.previous_side = main._line_side(p.x, p.y)
	_go(main, before, after, [6, 6, 6])
	_go(main, after, after - 1, [6, 6, 6])
	_go(main, after - 1, after, [6, 6, 6])
	_check(main.laps == 1 and _kinds(s) == ["purple", "purple", "purple"], "a lap, and its three sectors")
	var sum: float = s.best[0] + s.best[1] + s.best[2]
	_check(_near(sum, main.best_lap) and _near(main.lap_log.sessions[-1].laps[-1].sectors[1], s.best[1]), "they add up to it (%.3f + %.3f + %.3f = %.3f)" % [s.best[0], s.best[1], s.best[2], main.best_lap])
	_go(main, after, after - 1, [6.6, 5.4, 6])
	_go(main, after - 1, after, [6, 6, 6])
	_check(_kinds(s)[0] == "purple" and _kinds(s)[1] == "yellow" and s.ideal() < main.best_lap, "quicker, slower: ideal %.3f, best %.3f" % [s.ideal(), main.best_lap])
	_go(main, after, g.at[g.thirds[1]] + 2, [6.3, 6.3, 6])
	var state: Dictionary = main._hud_state(1.0).sectors
	_check(state.rows[0].kind == "green" and state.rows[1].kind == "purple" and state.split.sector == 2 and state.split.gap < 0.0 and state.flash, "up on the best after two sectors: %s" % Sectors.gap_text(state.split.gap))
	_places_it(main)
	for arg in OS.get_cmdline_user_args():
		if picture and arg.begins_with("--shot="):
			main._set_menu(false)
			main.race_hud.visible = true
			for k in 30:
				await process_frame
			main._update_hud()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(arg.get_slice("=", 1))
	# Cut the last sector: no time for it, and the lap doesn't count towards anything.
	var ideal: float = s.ideal()
	p = g.points[before]
	main.car.x = p.x
	main.car.y = p.y
	main.prev_x = p.x
	main.prev_y = p.y
	main.previous_side = main._line_side(p.x, p.y)
	_go(main, before, after, [6, 6, 6])
	_check(main.laps == 2 and main.lap_counted[-1] == false and s.ideal() == ideal and main.lap_log.sessions[-1].laps[-1].sectors[2] == null and s.shown[2] == null and s.split == null,
		"a cut lap's last sector isn't timed, and the others aren't kept")

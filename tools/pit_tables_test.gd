## Checks the pit tables and the room the rostrum leaves them (pit_tables.gd,
## track_geometry.gd, design_model.gd), the drivers' places on it and the lap
## files (lap_log.gd), then writes the cases with their answers for the
## website's tools/pitTablesCheck.mjs to agree with:
##   godot --headless --path . -s res://tools/pit_tables_test.gd -- cases.json
extends SceneTree

const DesignModel = preload("res://scripts/designer/design_model.gd")
const HallMargins = preload("res://scripts/hall_margins.gd")
const HallKind = preload("res://scripts/hall_kind.gd")
const CrashMats = preload("res://scripts/crash_mats.gd")
const PitTables = preload("res://scripts/pit_tables.gd")
const ViewPoints = preload("res://scripts/view_points.gd")
const TrackGeometry = preload("res://scripts/track_geometry.gd")
const LapLog = preload("res://scripts/lap_log.gd")
const Main = preload("res://scripts/main.gd")

var failures := 0


func check(what: String, ok: bool, got = null) -> void:
	if not ok:
		failures += 1
		print("FAIL  ", what, "   ", got)


func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cases: Array = []
	var moved := 0
	var shorter := 0
	var ignored := 0
	var matless := 0
	for n in 400:
		var m := DesignModel.new()
		m.track_length = rng.randi_range(4, 22)
		m.track_width = rng.randi_range(4, 14)
		m.rostrum = HallMargins.SIDES[rng.randi() % 4]
		if rng.randf() < 0.85:
			m.hall_margins = HallMargins.none()
			for side in HallMargins.SIDES:
				m.hall_margins[side] = {"gap": [0.0, 0.5, 1.0, 1.7, 2.5, 4.0][rng.randi() % 6], "pitTables": rng.randf() < 0.2}
		var arrow = {"x": rng.randi_range(5, 95), "y": rng.randi_range(5, 95), "rotation": rng.randi_range(0, 3) * 90 + rng.randi_range(-30, 30)} if rng.randf() < 0.8 else null
		m.direction_arrow = arrow
		m.hall = HallKind.KINDS[n % 5] if n % 5 < HallKind.KINDS.size() else ""
		var given = m.hall_margins
		m.hall_margins = m.real_margins() # with room for the crash mats
		var tables: Array = []
		for i in rng.randi_range(1, 4):
			tables.append({"x": snappedf(rng.randf_range(-5, m.track_length + 5), 0.05), "y": snappedf(rng.randf_range(-5, m.track_width + 5), 0.05), "turn": 90 if rng.randf() < 0.5 else 0})
		var before := TrackGeometry.rostrum_placement(m.rostrum, m.track_length, m.track_width, m.hall_margins, [], m.hall)
		var stand := TrackGeometry.rostrum_placement(m.rostrum, m.track_length, m.track_width, m.hall_margins, tables, m.hall)
		var placed := PitTables.placed(tables, m.hall_margins, m.rostrum, m.track_length, m.track_width)
		for t in placed:
			var h := PitTables.half(t)
			check("off the track", t.x + h.x < 1e-5 or t.x - h.x > m.track_length - 1e-5 or t.y + h.y < 1e-5 or t.y - h.y > m.track_width - 1e-5, t)
		# Either there's a clear landing at both ends, or there was no room and it stayed put.
		if placed.any(func(t) -> bool: return PitTables.under_rostrum(t, stand, TrackGeometry.STEPS_ROOM + PitTables.LANDING - 0.001)):
			ignored += 1
			check("stays put when there's no room", stand == before, [n, before, stand])
		elif stand.span < before.span - 0.001:
			shorter += 1
		elif stand != before:
			moved += 1
		m.pit_tables = tables.duplicate(true)
		var added := m.add_pit_table()
		var built := TrackGeometry.build_track([], m.track_length, m.track_width, arrow, given, m.rostrum, null, null, tables, m.hall)
		var mats := built.mats
		check("the mats' wall", built.mats_side == m.mats_side() and built.mats_side != m.rostrum, built.mats_side)
		if mats.is_empty():
			matless += 1
		else:
			for line in CrashMats.outline(mats, m.hall_margins, m.rostrum, m.track_length, m.track_width, 0.0):
				for p: Vector2 in line:
					check("mats off the track", p.x < 1e-4 or p.x > m.track_length - 1e-5 or p.y < 1e-5 or p.y > m.track_width - 1e-5, [n, p])
		# Marshal and spectator points: in the hall, and not on the rostrum if there's room.
		var points: Array = range(4).map(func(i) -> Dictionary:
			return {"x": snappedf(rng.randf_range(-5, m.track_length + 5), 0.05), "y": snappedf(rng.randf_range(-5, m.track_width + 5), 0.05), "kind": ViewPoints.KINDS[i % 2]})
		var hall := m.hall_bounds()
		var stood := points.map(func(p) -> Dictionary: return ViewPoints.fit(p, hall, stand, TrackGeometry.STEPS_RUN))
		for p in stood:
			check("point in the hall", p.x > hall.minX and p.x < hall.maxX and p.y > hall.minZ and p.y < hall.maxZ, [n, p])
			check("it stays there", ViewPoints.fit(p, hall, stand, TrackGeometry.STEPS_RUN) == p, [n, p])
		cases.append({"points": points, "stood": stood, "arrow": arrow, "given": given, "mats": null if mats.is_empty() else mats, "walls": built.segments.slice(-15),
			"length": m.track_length, "width": m.track_width, "rostrum": m.rostrum, "margins": m.hall_margins, "tables": tables,
			"placed": placed, "stand": stand, "hall": m.hall, "added": m.pit_tables[added] if added >= 0 else null})
	print("no room for crash mats: %d" % matless)
	print("rostrum moved %d, shortened %d, no room %d of %d" % [moved, shorter, ignored, cases.size()])
	var places: Array = []
	for c in [1, 2, 3, 5, 8, 12]:
		for limit: float in [0.2, 1.5, 2.6]:
			var at := range(c).map(func(i) -> float: return Main.stand_place(i, c, limit))
			check("on the rostrum", absf(at[0]) <= limit + 1e-6 and absf(at[-1]) <= limit + 1e-6, at)
			places.append({"count": c, "limit": limit, "at": at})
	var sessions := [{"what": "Open practice", "track": "Frome, \"A\"", "speed_class": "Club (3450kV)", "when": "2026-12-15 14:32",
			"laps": [{"time": 10.2841, "counted": true}, {"time": 9.5, "counted": false}], "result": []},
		{"what": "Race · 5 laps", "track": "Café", "speed_class": "Club (3450kV)", "when": "2026-12-15 14:40", "laps": [{"time": 11.0, "counted": true}],
			"result": [{"name": "=Ann", "laps": 5, "time": 55.4321, "best": 10.9, "you": true}, {"name": "Bob", "laps": 4, "time": 0.0, "best": 0.0, "you": false}]}]
	var files := [{"sessions": sessions, "csv": LapLog.csv(sessions), "name": LapLog.file_name(sessions)},
		{"sessions": [sessions[1]], "csv": LapLog.csv([sessions[1]]), "name": LapLog.file_name([sessions[1]])}]
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		FileAccess.open(args[0], FileAccess.WRITE).store_string(JSON.stringify({"halls": cases, "places": places, "files": files}, "", true, true))
	print("pit tables: %d failures" % failures)
	quit(1 if failures else 0)

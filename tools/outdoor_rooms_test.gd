## Online rooms on the outdoor tracks (scripts/online/outdoor_rooms.gd): what a
## room carries, who's let in, moving a room there, and then the game itself,
## twice, racing each other in one over real connections. The database is a stand-in.
##   godot --headless --xr-mode off --path . --script res://tools/outdoor_rooms_test.gd -- --desktop --no-update
## (--race=<track folder> for another track than Cotswold, --layout for a
## player's layout at Colchester (--odd-layout: one that lets cars cut over its
## banks). Runs the game itself: give config/name a test name first.)
extends SceneTree

const OutdoorRooms = preload("res://scripts/online/outdoor_rooms.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const FirebaseClient = preload("res://scripts/firebase_client.gd")
const RoomConnection = preload("res://scripts/online/room_connection.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const Ai = preload("res://scripts/ai_driver.gd")


## The database, in memory: what's written comes back as it would from there.
class FakeClient extends FirebaseClient:
	static var docs := {}

	func _init(id: String) -> void:
		uid = id
		username = "Driver " + id

	func _ready() -> void:
		pass

	func is_signed_in() -> bool:
		return true

	static func through(v):
		return TrackLoader._from_firestore(JSON.parse_string(JSON.stringify(to_firestore(v))))

	func firestore_get(path: String) -> Dictionary:
		await Engine.get_main_loop().process_frame
		return {"code": 200, "data": docs[path].duplicate(true)} if docs.has(path) else {"code": 404, "data": null}

	func firestore_write(path: String, fields: Dictionary, mask: Array = []) -> int:
		await Engine.get_main_loop().process_frame
		var d: Dictionary = docs.get(path, {}) if not mask.is_empty() else {}
		d.merge(through(fields), true)
		docs[path] = d
		return 200

	func firestore_commit(path: String, fields: Dictionary, mask = null, _server_time: Array = [], _must_exist = null) -> int:
		return await firestore_write(path, fields, mask if mask is Array else [])

	func firestore_delete(path: String) -> int:
		await Engine.get_main_loop().process_frame
		docs.erase(path)
		return 200

	func firestore_list(path: String) -> Dictionary:
		await Engine.get_main_loop().process_frame
		var out: Array = []
		for p: String in docs:
			if p.get_base_dir() == path:
				out.append({"id": p.get_file(), "data": docs[p].duplicate(true)})
		return {"code": 200, "docs": out}


var failures := 0


func _init() -> void:
	_run.call_deferred()


func check(what: String, ok: bool, detail = "") -> void:
	print(("ok    " if ok else "FAIL  ") + what + ("" if ok else "   " + str(detail)))
	if not ok:
		failures += 1


func until(f: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < end:
		if f.call():
			return true
		await process_frame
	return f.call()


func _run() -> void:
	var began := Time.get_ticks_msec()
	OutdoorRooms.prepare()
	var versions := OutdoorRooms.versions()
	print("      versions worked out in %d ms: %s" % [Time.get_ticks_msec() - began, versions])
	var tracks := TrackLoader.outdoor_tracks()
	check("every track has a version of its own", versions.size() == TrackLoader.BUILT_IN_OUTDOOR.size() + 1 and versions.has(OutdoorRooms.REVERSE) and versions.values().all(func(v) -> bool: return versions.values().count(v) == 1))

	# What a room carries.
	var made = OutdoorLayout.clean({"track": "cmcc", "name": "Friday night", "barriers": [{"pts": [10.0, 10.0, 12.5, 11.123, 14.0, 13.0]}, {"pts": [20.0, 20.0, 22.0, 20.0], "low": true}]})
	var cmcc: Dictionary = tracks.filter(func(t) -> bool: return OutdoorRooms.id_of(t) == "cmcc")[0]
	var mine := OutdoorLayout.entry(cmcc, made)
	for t: Dictionary in tracks + [mine]:
		var stored = FakeClient.through(OutdoorRooms.to_room(t))
		var read := OutdoorRooms.from_room(stored)
		var same: bool = read.error == "" and read.track.name == t.name and read.track.outdoor == t.outdoor \
			and (JSON.stringify(read.track.layout.barriers) == JSON.stringify(t.layout.barriers) if t.has("layout") else not read.track.has("layout"))
		check("%s comes back as it was" % t.name, same, read)
		if not same or t == mine:
			check("an older version can't open it (nor would it try)", TrackLoader.normalise(stored) == null)
	var room := OutdoorRooms.to_room(tracks[0])
	var changed := room.duplicate(true)
	changed.outdoor.version = "other"
	check("another version of it isn't opened", OutdoorRooms.from_room(changed).error.contains("latest version"))
	changed.outdoor.track = "../../data"
	check("nor a track we haven't got", OutdoorRooms.from_room(changed).error.contains("Update the game"))
	var odd := OutdoorRooms.to_room(mine)
	odd = odd.duplicate(true)
	odd.outdoor.layout.barriers.append({"pts": "no"})
	check("nor a layout with something missing", OutdoorRooms.from_room(odd).track == null)
	var turned := OutdoorLayout.entry(cmcc, OutdoorLayout.clean(made.merged({"reverse": true}, true)))
	var there := OutdoorRooms.to_room(turned)
	var came := OutdoorRooms.from_room(FakeClient.through(there))
	check("a layout in reverse comes back in reverse", came.error == "" and came.track.layout.reverse and came.track.name == turned.name and came.track.layout.barriers.size() == made.barriers.size(), came)
	var older := versions.duplicate()
	older.erase(OutdoorRooms.REVERSE)
	check("only for those who can race it", OutdoorRooms.cant_race(there, {"outdoor": versions}, "Olga") == "" and OutdoorRooms.cant_race(there, {"outdoor": older}, "Olga").contains("reverse") and OutdoorRooms.cant_race(OutdoorRooms.to_room(mine), {"outdoor": older}, "Olga") == "")
	odd.outdoor.layout.barriers = null
	check("or with nothing in it", OutdoorRooms.from_room(odd).track == null)
	check("an indoor room is as it always was", not OutdoorRooms.is_outdoor_room({"name": "Hall", "pieces": []}) and OutdoorRooms.cant_race({"name": "Hall", "pieces": []}, {}, "Olga") == "")

	await _play(tracks, mine)
	print("%d failure%s" % [failures, "" if failures == 1 else "s"])
	quit(1 if failures > 0 else 0)


func _game(id: String):
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	main.client = FakeClient.new(id)
	main.add_child(main.client)
	return main


func _play(tracks: Array, mine: Dictionary) -> void:
	var name := "cotswold"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--race="):
			name = a.get_slice("=", 1)
	if OS.get_cmdline_user_args().has("--layout"): # (the club's own, with a hose moved)
		var hoses: Array = JSON.parse_string(FileAccess.get_file_as_string("res://assets/layouts/cmcc.json")).barriers
		hoses[0].pts[1] += 0.2
		mine = OutdoorLayout.entry(mine, OutdoorLayout.clean({"track": "cmcc", "name": "Mine", "barriers": hoses}))
	var track: Dictionary = mine if OS.get_cmdline_user_args().has("--layout") or OS.get_cmdline_user_args().has("--odd-layout") else tracks.filter(func(t) -> bool: return OutdoorRooms.id_of(t) == name)[0]
	var h = await _game("h")
	var g = await _game("g")
	var hall: Dictionary = TrackLoader.load_file("res://tracks/sample.json")[0]

	# An indoor room, that someone on the website's in, and one of us.
	await h._host_room({"track": hall, "speed_class": "club"})
	var code: String = h.online.connection.code
	check("an indoor room carries what it always has", not FakeClient.docs["rooms/" + code].track.has("outdoor") and not FakeClient.docs["rooms/" + code].track.pieces.is_empty())
	await g._join_room(code)
	check("someone joins", await until(func() -> bool: return g.online != null and g.online.connected and h.online.players.size() == 2, 20.0))
	h.online._on_control("w", {"t": "hello", "name": "Wendy", "livery": "blaze", "ready": false, "tracks": true, "drives": h.online.DRIVES, "web": true})
	h.online._on_control("o", {"t": "hello", "name": "Olga", "livery": "blaze", "ready": false, "tracks": true, "drives": h.online.DRIVES})
	check("and the website and an older version", h.online.players.size() == 4)
	await h._change_room_track({"track": track, "speed_class": "club"})
	check("it can't move outdoors with them there", h.online.track.name == hall.name and h.online.message.contains("Wendy is on the website") and h.online.message.contains("Olga has an older version") and not h.online.message.contains("Driver g"), h.online.message)
	h.online.connection.link_closed.emit("w")
	h.online.connection.link_closed.emit("o")
	await h._change_room_track({"track": track, "speed_class": "club"})
	check("without them it does, and everyone follows", await until(func() -> bool: return g.online.track.name == track.name and h.online.players.g.at == 1, 20.0), g.online.message)
	check("the same ground for both", h.outdoor != null and g.outdoor != null and g.current_track.outdoor == track.outdoor and h.built.segments == g.built.segments and h.built.release_back == g.built.release_back)
	# Too late to join by the website or with an older version.
	for who in [["w", {"web": true}], ["o", {}], ["v", {"outdoor": {name: "old"}}]]:
		h.online._on_control(who[0], {"t": "hello", "name": "Late", "livery": "blaze", "ready": false, "tracks": true, "drives": h.online.DRIVES}.merged(who[1]))
	check("nobody's let in who can't race there", h.online.players.size() == 2 and h.online.message.contains("Late couldn't join"), h.online.players)

	# A 2-lap race, both driven along the racing line.
	h.online.set_laps(2)
	h.online.ask_to_start()
	g.online.set_ready(true)
	check("the race starts", await until(func() -> bool: return h.online.phase == "countdown" and g.online.phase == "countdown", 5.0))
	await until(func() -> bool: return h.race.active and g.race.active, 5.0)
	for m in [h, g]:
		var spot := Vector2(m.car.x, m.car.y)
		var off: float = absf(CarPhysics.view_origin(m.car).y - m._ground_height(spot.x, spot.y))
		check("on the ground on the grid (%.1f cm off)" % (off * 100.0), off < 0.03)
	check("in their own places", Vector2(h.car.x, h.car.y).distance_to(Vector2(g.car.x, g.car.y)) > 0.4) # (Stonehaven's painted boxes are 43 cm apart)
	var line = Ai.RacingLine.new()
	h._join_field_thread()
	line.build(h.field, h.built)
	check("there's a line to follow", line.ok)
	await until(func() -> bool: return h.online.phase == "racing" and g.online.phase == "racing", 10.0)
	var n: int = line.points.size()
	var length := 0.0
	for i in n:
		length += line.points[i].distance_to(line.points[(i + 1) % n])
	var at := {h: float(line.nearest(Vector2(h.car.x, h.car.y))), g: float(line.nearest(Vector2(g.car.x, g.car.y)))}
	var speed := {h: 12.0, g: 11.0}
	var worst := 0.0
	var where := ""
	var apart := 0.0
	var seen := 0
	var last := Time.get_ticks_usec()
	var stop := Time.get_ticks_msec() + 150000
	while Time.get_ticks_msec() < stop and not (h.online.phase == "results" and g.online.phase == "results"):
		await process_frame
		var dt := minf(0.05, (Time.get_ticks_usec() - last) / 1.0e6)
		last = Time.get_ticks_usec()
		for m in [h, g]:
			at[m] = fposmod(at[m] + speed[m] * dt * n / length, n)
			var i := int(at[m])
			var a: Vector2 = line.points[i]
			var b: Vector2 = line.points[(i + 1) % n]
			var p := a.lerp(b, at[m] - i)
			if m.previous_side >= 0.0 and m._line_side(p.x, p.y) < 0.0 and m._within_line(p.x, p.y):
				continue # (it's just run over the line by itself: put back behind it, the lap wouldn't count)
			var c = m._new_car(p.x, p.y, (b - a).angle())
			if m.lap_start != null: # (put there, not driven: or the lap would be a cut one)
				var done: int = m.gates.done
				m.gates.begin_at(Vector2(c.x, c.y))
				m.gates.done = maxi(done, m.gates.done) # (beside the line it takes it for a new lap)
			for key in ["x", "y", "heading", "z", "roll", "pitch"]:
				m.car.set(key, c.get(key))
			m.car.set("vx", speed[m] * cos(c.heading))
			m.car.set("vy", speed[m] * sin(c.heading))
		var r = g.remotes.get("h")
		if r != null and r.visual.visible and h.online.phase == "racing":
			var p: Vector3 = r.visual.position
			seen += 1
			var off: float = absf(p.y - g._ground_height(p.x, p.z))
			if off > worst:
				worst = off
				var low := INF
				var high := -INF
				for k in 9: # (the ground within a packet's travel: a kerb or a bank's edge)
					var y: float = g._ground_height(p.x + (k % 3 - 1) * 0.3, p.z + (k / 3 - 1) * 0.3)
					low = minf(low, y)
					high = maxf(high, y)
				where = "%.1f, %.1f, where the ground goes from %.2f to %.2f m" % [p.x, p.z, low, high]
			apart = maxf(apart, Vector2(p.x, p.z).distance_to(Vector2(h.car.x, h.car.y)))
	check("they see each other on the ground (at most %.1f cm off, %.1f m behind, %d frames)" % [worst * 100.0, apart, seen], seen > 100 and worst < 0.08 and apart < 4.0, where)
	var rows := func(m) -> Array: return m.online.standings.map(func(s) -> Array: return [s.id, s.laps])
	check("the race ends the same for both", h.online.phase == "results" and g.online.phase == "results" and rows.call(h) == rows.call(g) and rows.call(h)[0] == ["h", 2], [rows.call(h), rows.call(g), h.online.phase])
	print("      ", h.online.standings)
	for m in [h, g]:
		m._end_recording()
	check("the replay knows where it was", h.last_replay.get("track", {}).get("outdoor", "") == track.outdoor and h.last_replay.track.get("layout") == track.get("layout"))

	# A late packet: the car's carried on a little, over the hills not through them.
	var steep := 0
	var rise := 0.0
	for i in n:
		var a: Vector2 = line.points[i]
		var q: Vector2 = a + (line.points[(i + 1) % n] - a).normalized() * 3.0
		var climb: float = absf(g._ground_height(q.x, q.y) - g._ground_height(a.x, a.y))
		if climb > rise:
			rise = climb
			steep = i
	var from: Vector2 = line.points[steep]
	var way: Vector2 = (line.points[(steep + 1) % n] - from).normalized() * 12.0
	var there = g._new_car(from.x, from.y, way.angle())
	h.online.back_to_lobby()
	await until(func() -> bool: return g.online.phase == "lobby", 5.0)
	var stream = load("res://scripts/online/car_stream.gd").new()
	g.online._samples["h"] = stream
	stream.add({"x": from.x, "y": from.y, "heading": way.angle(), "vx": way.x, "vy": way.y, "yawRate": 0.0,
		"steer": 0.0, "wheelSpin": 0.0, "laps": 0.0, "lastCross": -1.0, "finishTime": -1.0, "z": there.z, "roll": there.roll, "pitch": there.pitch}, g.online.clock_ms() - 400.0, g.online.clock_ms() - 400.0)
	g._update_remotes()
	var ghost: Vector3 = g.remotes.h.visual.position
	var left: float = absf(ghost.y - g._ground_height(ghost.x, ghost.z))
	check("a late packet leaves it on the ground (%.1f m on, the ground %.0f cm different: %.1f cm off)" % [Vector2(ghost.x, ghost.z).distance_to(from), rise * 100.0, left * 100.0], left < 0.03 and rise > 0.05, ghost)

	# Heats' rolling start, and back indoors.
	h.online.back_to_lobby()
	h.online.set_practice_minutes(3)
	h.online.start_practice()
	check("timed practice", await until(func() -> bool: return g.online.practice_on(), 5.0))
	h.online.end_practice()
	await h._change_room_track({"track": hall, "speed_class": "club"})
	check("and back indoors", await until(func() -> bool: return g.online.track.name == hall.name and g.outdoor == null, 20.0) and FakeClient.docs["rooms/" + code].track.pieces is Array)
	await g._leave_room()

	# Hosting outdoors to begin with; joining it.
	await h._leave_room()
	await h._host_room({"track": track, "speed_class": "club"})
	code = h.online.connection.code
	await g._join_room(code)
	check("a room that starts outdoors", await until(func() -> bool: return g.online != null and g.online.connected and h.online.players.size() == 2, 20.0) and g.current_track.name == track.name)
	await g._leave_room()
	FakeClient.docs["rooms/" + code].track.outdoor.version = "newer"
	await g._join_room(code)
	check("a different version of the track is refused, before the host hears", g.online == null and not FakeClient.docs.has("rooms/%s/peers/g" % code) and g.menu._multi.error.contains("latest version"), g.menu._multi.error)
	await h._leave_room()

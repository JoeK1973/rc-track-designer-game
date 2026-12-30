## Computer drivers in a race meeting, in the real game: a host (this game) and a
## guest (only its room), with every packet passed between them. One heat or final
## is run on a track, and its result has to be the same for both.
##   godot --headless --xr-mode off --path . --script res://tools/meeting_test.gd -- --no-update --desktop
##     [--race=<track, e.g. cmcc>] [--cls=frontie] [--final] [--fuel] [--watch] [--people=2] [--shot=<picture.png>]
## (Give config/name a test name first. It takes about a minute and a half.)
extends SceneTree

const RoomConnection = preload("res://scripts/online/room_connection.gd")
const OnlineRace = preload("res://scripts/online/online_race.gd")
const RaceEvent = preload("res://scripts/online/race_event.gd")
const HURRY := 26000.0 # ms taken off the wait on the grid


class FakeConn extends RoomConnection:
	var other = null # the other one's OnlineRace

	func send_control(message: Dictionary, to := "") -> void:
		if other != null and (to == "" or to == other.self_id):
			other.connection.control.emit(self_id, JSON.parse_string(JSON.stringify(message)))

	func send_state(packet: PackedByteArray) -> void:
		if other == null:
			return
		if role == "host":
			var from: String = _id_at.get(int(packet[0]), "")
			for id in _id_at.values():
				if id == from and id != other.self_id:
					other.connection.state.emit(id, packet.duplicate())
		else:
			packet[0] = other.connection.index_for(self_id)
			other.connection.state.emit(self_id, packet)


var failures := 0
var _stops := 0
var _dry := 0


func _init() -> void:
	_run.call_deferred()


func check(what: String, ok: bool, detail = "") -> void:
	print(("ok    " if ok else "FAIL  ") + what + ("" if ok else "   " + str(detail)))
	if not ok:
		failures += 1


func _arg(name: String, otherwise := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--" + name:
			return "yes"
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return otherwise


func _conn(role: String, id: String) -> FakeConn:
	var c := FakeConn.new()
	c.role = role
	c.self_id = id
	c.host_id = "h"
	c.code = "TEST01"
	c.set_process(false)
	root.add_child(c)
	return c


func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 20:
		await process_frame
	var track = main.tracks[main.track_index]
	if _arg("race") != "":
		track = main.outdoor_tracks.filter(func(t) -> bool: return str(t.get("outdoor", "")).get_base_dir().get_file() == _arg("race"))[0]
	var cls := _arg("cls", "frontie")
	var conn := _conn("host", "h")
	main.client.uid = "h"
	main._enter_room(conn, "Host", track)
	var online = main.online
	main._join_field_thread()
	for i in 10:
		await process_frame
	var gconn := _conn("guest", "g")
	var guest = OnlineRace.new()
	root.add_child(guest)
	guest.setup(gconn, "g", "Guest", online.track)
	conn.other = guest
	gconn.other = online
	gconn.link_opened.emit("h")
	check("the guest is in", online.players.has("g"))
	var limit := {"tyres": "rubber"} if cls == "classic" else {"minFdr": 8.5}
	online.create_event({"classes": [cls], "fill": true, "rounds": 1, "heatMinutes": 1, "finalMinutes": 1, "limits": {cls: limit}})
	for i in 5:
		await process_frame
	if _arg("fuel") != "": # (1:5 cars, at a track with pits)
		check("there's refuelling to choose", online.fuel_matters())
		online.set_fuel(5)
		for i in 3:
			await process_frame
		check("the guest hears of it", online.fuel_on() == 5 and guest.fuel == 5, [online.fuel_on(), guest.fuel])
		check("a tank, and a box each", main.fuel != null and main.fuel_minutes == 5 and main.pits.kits.visible_instance_count >= 2)
		online._abilities["g"].erase("fuel")
		online._publish_roster()
		await process_frame
		check("none while there's someone without it", online.fuel_on() == 0 and guest.fuel == 0 and online.without_fuel() == ["Guest"], online.without_fuel())
		online._abilities["g"]["fuel"] = true
		online._publish_roster()
		await process_frame
	check("the host's car is the meeting's", main.speed_class == cls, main.speed_class)
	if cls in RaceEvent.GEARED:
		check("and held to its rules", main.derived.of(main.CarPhysics.car_of(cls)).maxSpeedFactor < main.CarSetup.derive(main.setups[cls]).of(main.CarPhysics.car_of(cls)).maxSpeedFactor)
	online.event_level("ai1", "hard")
	online.event_level("ai2", "easy")
	if _arg("watch") != "": # (the host isn't racing, and still has to drive them)
		online.event_enter(cls, false)
	online.event_start()
	if _arg("final") != "":
		var next: Dictionary = RaceEvent.next_race(online.event)
		RaceEvent.record(online.event, next.drivers.map(func(id: String) -> Dictionary: return {"id": id, "laps": 3 + id.length() % 3, "time": 60.0 + id.hash() % 100 * 0.1}))
		online.event_start_finals()
	online.next_at = RoomConnection.now_ms()
	online.start_event_race()
	var due: Dictionary = online.event.races[online.race_index]
	check("8 cars on the grid", online.grid_size == 8 and due.drivers.size() == 8, due.drivers)
	var bots: Array = online.computers()
	check("the host's game drives the computer's", main.room_drivers.cars.size() == bots.size() and bots.size() >= 6, bots.size())
	var spots := {}
	for c in main.room_drivers.cars:
		spots["%.2f %.2f" % [c.d.car.x, c.d.car.y]] = true
	check("each in its own place", spots.size() == bots.size(), spots.keys())
	if _arg("fuel") != "":
		check("fuel in the race, for the guest too", online.race_fuel == 5 and guest.race_fuel == 5 and (main.race.watching or (main.fuel != null and main.fuel.full())), [online.race_fuel, guest.race_fuel])
		check("everyone's box is their car's number", (main.race.watching or main.pits.number == online._car_number("h")) and main.room_drivers.cars.all(func(c) -> bool: return c.d.pit != null and c.d.pit._place.box == main.pits.place(online._car_number(c.id)).box))
		check("ten boxes are enough", main.pits.kits.visible_instance_count == 8, main.pits.kits.visible_instance_count)
		for c in main.room_drivers.cars: # (so they have to stop)
			c.d.pit.fuel.left = 48.0
	# No need to wait half a minute here.
	online._start_at_host -= HURRY
	online.count_to -= HURRY
	guest._start_at_host -= HURRY
	for key in ["start_at", "release_at", "own_start"]:
		main.race[key] -= HURRY
	for c in main.room_drivers.cars:
		c.from -= HURRY
	var costs: Array = [] # ms a frame the host spends on them
	var beside: Array = [] # and beside its frames
	var frames := 0
	var apart: Array = []
	var t0 := Time.get_ticks_msec()
	var shot := _arg("shot")
	var finished := false
	while Time.get_ticks_msec() - t0 < 115000:
		await process_frame
		frames += 1
		guest.update({"x": 0.0, "y": -50.0, "heading": 0.0, "vx": 0.0, "vy": 0.0, "yawRate": 0.0, "steer": 0.0, "wheelSpin": 0.0, "z": 0.0, "roll": 0.0, "pitch": 0.0},
			{"laps": 0, "lastCross": -1.0})
		if guest.phase == "countdown" and online.phase == "racing":
			guest.mark_racing()
		if online.phase == "racing":
			if _arg("fuel") != "":
				_stops = 0
				for c in main.room_drivers.cars:
					_stops += 1 if c.d.pit.stops > 0 or c.d.pit.lifted() else 0
					_dry += 1 if c.d.pit.fuel.out() and not c.d.finished else 0
			var seen: Array = guest.remote_cars()
			for c in seen:
				if online.live.has(c.id):
					apart.append(Vector2(c.pose.x - online.live[c.id].x, c.pose.y - online.live[c.id].y).length())
			costs.append(main.room_drivers.cost)
			beside.append(main.room_drivers.beside)
			if shot != "" and RoomConnection.now_ms() - main.race.start_at > 14000.0:
				root.get_viewport().get_texture().get_image().save_png(shot)
				shot = ""
		if not finished and online.phase == "racing" and online._finish_times.size() >= bots.size():
			finished = true
			# (the people here never moved: the race would wait for them)
			online.finish(-1.0 if main.race.watching else 70.0, 0)
			guest.finish(70.0, 0)
		if online.phase == "results":
			break
	if _arg("fuel") != "":
		var stops: Array = main.room_drivers.cars.map(func(c) -> int: return c.d.pit.stops)
		print("      stops: ", stops)
		check("they stopped for fuel, and nobody's empty", _stops >= bots.size() - 1 and _dry == 0, [_stops, _dry])
	check("it finished", online.phase == "results", [online.phase, online._finish_times])
	var results: Array = online.event.races[online.race_index].results if online.event.races[online.race_index].results != null else []
	print("      ", results.map(func(r) -> String: return "%s %d/%.2f" % [r.id, r.laps, r.time]))
	var ran: Array = results.filter(func(r) -> bool: return str(r.id).begins_with("ai"))
	check("every computer driver has a result past the time", ran.size() == bots.size() and ran.all(func(r) -> bool: return r.laps >= (2 if _arg("fuel") == "" else 1) and r.time >= 60.0), ran)
	var where := func(id: String) -> int: return ran.find_custom(func(r) -> bool: return r.id == id)
	check("the hard one beat the easy one", _arg("fuel") != "" or where.call("ai1") < where.call("ai2"), [where.call("ai1"), where.call("ai2")])
	check("the guest has the same results", JSON.stringify(guest.event) == JSON.stringify(online.event))
	# (a tenth of a second behind; one that's been marshalled jumps)
	apart.sort()
	var usual: float = apart[int(apart.size() * 0.99)] if not apart.is_empty() else INF
	check("the guest saw them where they were (%.2f m)" % usual, usual < 2.5, usual)
	costs.sort()
	beside.sort()
	print("      %d frames, %.1f ms on average; driving the %d cars: %.2f ms usually, %.2f ms at the slowest 1%%, and %.1f ms beside it (late for %d frames)" % [frames, (Time.get_ticks_msec() - t0) / float(frames),
		bots.size(), costs[costs.size() / 2], costs[int(costs.size() * 0.99)], beside[beside.size() / 2], main.room_drivers.missed])
	for i in 5:
		await process_frame
	check("they've stopped", main.room_drivers.cars.is_empty() and online.live.is_empty())
	online.end_event()
	check("and gone from the room", online.players.size() == 2, online.players.keys())
	print("FAILED: %d" % failures if failures > 0 else "all passed")
	quit(1 if failures > 0 else 0)

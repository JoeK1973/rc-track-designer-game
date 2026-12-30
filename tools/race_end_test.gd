## How races end (race_end.gd): a race over laps online with a host and guests
## wired together, one of them on a version from before the flag, and what a
## replay makes of it. The website's tools/raceEndCheck.mjs goes through the same.
##   godot --path . --headless -s res://tools/race_end_test.gd
extends SceneTree

const RoomConnection = preload("res://scripts/online/room_connection.gd")
const OnlineRace = preload("res://scripts/online/online_race.gd")
const CarStream = preload("res://scripts/online/car_stream.gd")
const RaceEnd = preload("res://scripts/race_end.gd")
const Replay = preload("res://scripts/replay.gd")


class FakeConn extends RoomConnection:
	var peers := {} # id -> OnlineRace

	func send_control(message: Dictionary, to := "") -> void:
		var wire := JSON.stringify(message)
		for id in peers.keys():
			if to == "" or to == id:
				peers[id].connection.control.emit(self_id, JSON.parse_string(wire))

	func send_state(_packet: PackedByteArray) -> void:
		pass

	func drop(id: String) -> void:
		var guest = peers[id]
		peers.erase(id)
		link_closed.emit(id)
		guest.connection.link_closed.emit(self_id)


var failures := 0
var rooms := {}
var slots := {}


func _init() -> void:
	_run.call_deferred()


func check(what: String, ok: bool, detail = "") -> void:
	print(("ok    " if ok else "FAIL  ") + what + ("" if ok else "   " + str(detail)))
	if not ok:
		failures += 1


func join(id: String) -> Node:
	var conn := FakeConn.new()
	conn.role = "host" if id == "h" else "guest"
	conn.self_id = id
	conn.host_id = "h"
	conn.code = "TEST01"
	root.add_child(conn)
	var r = OnlineRace.new()
	root.add_child(r)
	r.setup(conn, id, "Name " + id, {"name": "Test"})
	slots[id] = []
	r.race_start.connect(func(slot: int, _at: float, _laps: int, _minutes: int) -> void: slots[id].append(slot))
	rooms[id] = r
	if id != "h":
		rooms.h.connection.peers[id] = r
		conn.peers["h"] = rooms.h
		conn.link_opened.emit("h") # sends hello
	return r


func everyone(f: Callable) -> bool:
	return ["h", "g1", "g2"].all(func(id) -> bool: return f.call(rooms[id]))


const POSE := {"x": 0.0, "y": 0.0, "heading": 0.0, "vx": 0.0, "vy": 0.0, "yawRate": 0.0, "steer": 0.0, "wheelSpin": 0.0, "z": 0.0, "roll": 0.0, "pitch": 0.0}
var done := {} # id -> {laps, lastCross}


## A frame for everyone, their packets passed on.
func frame() -> void:
	for id in ["h", "g1", "g2"]:
		rooms[id]._last_sent = -1.0e9
		rooms[id].update(POSE, done[id])
		var sent: Dictionary = rooms[id]._self_race
		for to in ["h", "g1", "g2"]:
			if to != id:
				rooms[to]._samples[id] = CarStream.new()
				rooms[to]._samples[id].add({"laps": float(sent.laps), "lastCross": float(sent.lastCross),
					"finishTime": rooms[id]._finish_times.get(id, -1.0)}, -1.0, RoomConnection.now_ms())


## A race of 10 laps, with the clock at so many seconds.
func race(at: float) -> void:
	rooms.h.back_to_lobby()
	rooms.h.set_laps(10)
	rooms.h.ask_to_start()
	rooms.g1.set_ready(true)
	rooms.g2.set_ready(true)
	for id in ["h", "g1", "g2"]:
		rooms[id]._samples.clear()
		done[id] = {"laps": 0, "lastCross": -1.0}
		rooms[id].mark_racing()
		rooms[id]._start_at_host = RoomConnection.now_ms() + rooms[id]._clock_offset - at * 1000.0


func pass_time(seconds: float) -> void:
	for id in ["h", "g1", "g2"]:
		rooms[id]._start_at_host -= seconds * 1000.0


func order(id: String) -> Array:
	return rooms[id].standings.map(func(r) -> Array: return [r.id, int(r.laps), bool(r.finished)])


func _run() -> void:
	check("the laps done", RaceEnd.finishes(10, 100.0, 10, -1.0) and not RaceEnd.finishes(9, 100.0, 10, -1.0))
	check("a lap down, after the winner", RaceEnd.finishes(9, 100.1, 10, 100.0) and not RaceEnd.finishes(9, 99.9, 10, 100.0))
	check("first there ahead, more laps ahead of that", RaceEnd.place(9, 101.0, true, 0.0) > RaceEnd.place(9, 102.0, true, 0.0)
		and RaceEnd.place(9, 101.0, true, 0.0) < RaceEnd.place(9, 99.0, false, 9.4) and RaceEnd.place(8, 95.0, false, 8.9) < RaceEnd.place(9, 101.0, true, 0.0))

	var h = join("h")
	var g1 = join("g1")
	var g2 = join("g2")

	# g1 wins; the host's on the same lap; g2 is a lap down.
	race(105.0)
	done = {"h": {"laps": 9, "lastCross": 92.0}, "g1": {"laps": 9, "lastCross": 90.0}, "g2": {"laps": 8, "lastCross": 91.0}}
	frame()
	check("nobody's told to finish before there's a winner", everyone(func(r) -> bool: return r.flag_at < 0.0 and r.end_left() < 0.0))
	done.g1 = {"laps": 10, "lastCross": 100.0}
	g1.finish(100.0, 10)
	frame()
	check("the flag's out for everyone", everyone(func(r) -> bool: return is_equal_approx(r.flag_at, 100.0) and absf(r.end_left() - 40.0) < 1.0), [h.flag_at, g1.flag_at, g2.flag_at])
	check("the others are still racing", h.phase == "racing" and h.still_racing() == 2)
	done.g2 = {"laps": 9, "lastCross": 101.5}
	g2.finish(101.5, 9)
	frame()
	check("a lap down, home before second place", order("h") == [["g1", 10, true], ["h", 9, false], ["g2", 9, true]], order("h"))
	check("but it goes on", everyone(func(r) -> bool: return r.phase == "racing"))
	done.g2 = {"laps": 10, "lastCross": 104.0}
	frame()
	check("slowing-down laps don't count", order("h").filter(func(r) -> bool: return r[0] == "g2")[0][1] == 9, order("h"))
	h.finish(103.0, 10)
	check("over when the last is home: laps, then time", everyone(func(r) -> bool: return r.phase == "results") and
		["h", "g1", "g2"].all(func(id) -> bool: return order(id) == [["g1", 10, true], ["h", 10, true], ["g2", 9, true]]), [order("h"), order("g1"), order("g2")])

	# g2's version doesn't know the flag: it just goes on driving.
	race(105.0)
	done = {"h": {"laps": 9, "lastCross": 92.0}, "g1": {"laps": 9, "lastCross": 90.0}, "g2": {"laps": 8, "lastCross": 91.0}}
	frame()
	g1.finish(100.0, 10)
	h.finish(100.5, 10)
	frame()
	check("an older version that hasn't crossed since is waited for", h.phase == "racing")
	done.g2 = {"laps": 9, "lastCross": 104.0}
	frame()
	frame()
	check("and has finished when it does", h.phase == "results" and order("g1")[2] == ["g2", 9, true], order("g1"))

	# Someone's parked.
	race(105.0)
	done = {"h": {"laps": 9, "lastCross": 92.0}, "g1": {"laps": 9, "lastCross": 90.0}, "g2": {"laps": 3, "lastCross": 40.0}}
	frame()
	g1.finish(100.0, 10)
	h.finish(100.5, 10)
	pass_time(39.0)
	frame()
	check("they have 45 seconds", h.phase == "racing" and h.end_left() > 0.0, h.end_left())
	pass_time(1.5)
	frame()
	check("then it's over without them", everyone(func(r) -> bool: return r.phase == "results") and order("g1") == [["g1", 10, true], ["h", 10, true], ["g2", 3, false]], order("g1"))

	# The last one racing leaves.
	race(105.0)
	frame()
	g1.finish(100.0, 10)
	h.finish(100.5, 10)
	check("still one to come", h.phase == "racing")
	h.connection.drop("g2")
	check("over when they leave", h.phase == "results", h.phase)

	# A replay: car 2 is a lap down when car 1 wins, and drives on after.
	var rec := {"laps": 3, "minutes": 0, "cars": [{}, {}], "events": [
		{"t": 10.0, "car": 0, "laps": 1, "cross": 10.0, "time": -1.0, "best": 10.0}, {"t": 15.0, "car": 1, "laps": 1, "cross": 15.0, "time": -1.0, "best": 15.0},
		{"t": 20.0, "car": 0, "laps": 2, "cross": 20.0, "time": 10.0, "best": 10.0}, {"t": 30.0, "car": 0, "laps": 3, "cross": 30.0, "time": 10.0, "best": 10.0},
		{"t": 31.0, "car": 1, "laps": 2, "cross": 31.0, "time": 16.0, "best": 15.0}, {"t": 41.0, "car": 0, "laps": 4, "cross": 41.0, "time": 11.0, "best": 10.0}]}
	var at := func(t: float) -> Array: return Replay.places(rec, t).map(func(p) -> Array: return [p.index, p.laps, p.finished])
	check("a replay: still racing", at.call(30.5) == [[0, 3, true], [1, 1, false]], at.call(30.5))
	check("both home, and it stays that way", at.call(50.0) == [[0, 3, true], [1, 2, true]], at.call(50.0))
	print("%d failure%s" % [failures, "" if failures == 1 else "s"])
	quit(1 if failures > 0 else 0)

## Races waiting for drivers who aren't ready (online_race.gd), with a host and
## two guests wired together. The website's tools/readyCheck.mjs goes through
## the same.
##   godot --path . --headless -s res://tools/ready_test.gd
extends SceneTree

const RoomConnection = preload("res://scripts/online/room_connection.gd")
const OnlineRace = preload("res://scripts/online/online_race.gd")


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


func _run() -> void:
	var ids := ["h", "g1", "g2"]
	var h = join("h")
	var g1 = join("g1")
	var g2 = join("g2")
	check("nobody's ready to begin with", h.not_ready().size() == 3)
	g1.set_ready(true)
	check("everyone sees who's ready", ids.all(func(s) -> bool: return rooms[s].players.g1.ready == true and rooms[s].players.g2.ready == false))
	h.ask_to_start()
	check("the host is ready by asking, but it waits", g2.players.h.ready == true and h.phase == "lobby" and g1.waiting)
	check("everyone's told who for", g1.wait_text() == "Name g2 isn't ready", g1.wait_text())
	g2.set_ready(true)
	check("it starts when the last one is", ids.all(func(s) -> bool: return rooms[s].phase == "countdown" and not rooms[s].waiting))
	check("with everyone in it", slots == {"h": [0], "g1": [1], "g2": [2]}, slots)
	check("and they're asked again next time", ids.all(func(s) -> bool: return rooms[s].players.g1.ready == false))
	g1.set_ready(true)
	check("not during a race", h.players.g1.ready == false)
	h.back_to_lobby()

	h.ask_to_start()
	g1.set_ready(true)
	h.leave_out("g2")
	check("the host can race without one", h.phase == "countdown" and slots.g2[-1] == -1 and slots.g1[-1] == 1, [h.phase, slots])
	h.back_to_lobby()
	h.ask_to_start()
	h.stop_waiting()
	g1.set_ready(true)
	g2.set_ready(true)
	check("the host can change their mind", h.phase == "lobby")
	h.ask_to_start()
	check("everyone ready: straight away", h.phase == "countdown")
	h.back_to_lobby()

	h.create_event()
	check("no one to wait for while it's set up", h.due_drivers().is_empty() and not g1.asks_ready())
	h.set_event_config({"rounds": 1, "heatMinutes": 1, "finalSize": 6})
	h.event_start()
	check("the heat's drivers are asked", h.due_drivers().size() == 3 and g1.asks_ready() and not g1.self_ready())
	g1.set_ready(true)
	h.next_at = RoomConnection.now_ms() + 29000.0
	h.update_event()
	check("its countdown is held", h.phase == "lobby" and g2.waiting and g2.next_held == 30000.0 and g2.next_at == 0.0)
	check("and the boards say so", h.board_state().caption == "Name h and Name g2 aren't ready", h.board_state().caption)
	h.event_hold(false)
	check("carrying on isn't a way round it", h.next_held == 30000.0)
	h.set_ready(true)
	h.leave_out("g2")
	check("it goes on without them", g2.phase == "countdown" and g2.drivers.size() == 2 and slots.g2[-1] == -1)
	check("they're still in the event", g2.event.entries.size() == 3)
	h.finish(61.0, 5)
	g1.finish(62.0, 5)
	check("the break", h.event.stage == "break")
	h.event_start_finals()
	h.event_skip()
	check("starting early waits too", h.phase != "countdown" and h.waiting and g1.players.h.ready == true)
	g1.set_ready(true)
	h.remove_player("g2")
	await create_timer(0.5).timeout
	check("taking one out of the room", h.players.size() == 2 and h.phase == "countdown", h.phase)
	check("they're told", g2.message == "The host took you out of the room.", g2.message)
	h.back_to_lobby()
	h.end_event()

	# A driver whose version can't say isn't waited for.
	var old = join("g3")
	h.connection.control.emit("g3", {"t": "hello", "name": "Old", "livery": "blaze", "drives": float(OnlineRace.DRIVES)})
	check("an older version: not asked, not waited for", h.players.g3.ready == null and not old.asks_ready() and not h.not_ready().any(func(p) -> bool: return p.id == "g3"))

	print("%d failure%s" % [failures, "" if failures == 1 else "s"])
	quit(1 if failures > 0 else 0)

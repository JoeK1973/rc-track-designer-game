## What the host of an ordinary room can do (online_race.gd, host_panel.gd):
## timed practice, the grid, races over minutes, restarting and finishing one,
## with a host and guests wired together. The website's tools/hostCheck.mjs
## goes through the same.
##   godot --path . --headless -s res://tools/host_test.gd
extends SceneTree

const RoomConnection = preload("res://scripts/online/room_connection.gd")
const OnlineRace = preload("res://scripts/online/online_race.gd")
const MultiplayerPage = preload("res://scripts/multiplayer_page.gd")


class FakeConn extends RoomConnection:
	static var saved := {} # the room's track, as its document has it
	static var online := true # can it be reached?
	var peers := {} # id -> OnlineRace

	func send_control(message: Dictionary, to := "") -> void:
		var wire := JSON.stringify(message)
		for id in peers.keys():
			if to == "" or to == id:
				peers[id].connection.control.emit(self_id, JSON.parse_string(wire))

	func change_track(track: Dictionary) -> bool:
		await Engine.get_main_loop().process_frame
		if online:
			saved = {"track": track}
		return online

	func load_room(_code: String):
		await Engine.get_main_loop().process_frame
		return JSON.parse_string(JSON.stringify(saved)) if online else null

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
var places := {} # where each was put for a practice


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
	r.practice_start.connect(func(slot: int, count: int) -> void: places[id] = [slot, count])
	rooms[id] = r
	if id != "h":
		rooms.h.connection.peers[id] = r
		conn.peers["h"] = rooms.h
		conn.link_opened.emit("h") # sends hello
	return r


func everyone(f: Callable) -> bool:
	return ["h", "g1", "g2"].all(func(id) -> bool: return f.call(rooms[id]))


func start() -> void:
	rooms.h.ask_to_start()
	rooms.g1.set_ready(true)
	rooms.g2.set_ready(true)


func grid() -> Array:
	var ids := ["h", "g1", "g2"]
	ids.sort_custom(func(a, b) -> bool: return slots[a][-1] < slots[b][-1])
	return ids


func words(n: Node) -> String:
	var out := ""
	for c in n.find_children("*", "", true, false):
		if (c is Label or c is Button or c is RichTextLabel) and c.is_visible_in_tree():
			out += c.text + "|"
	return out


func _run() -> void:
	var h = join("h")
	var g1 = join("g1")
	join("g2")

	# Timed practice.
	g1.start_practice()
	check("a guest can't start one", h.practice == null)
	h.set_practice_minutes(10)
	h.start_practice()
	check("everyone's practice starts", everyone(func(r) -> bool: return r.practice_on() and r.practice.minutes == 10 and absf(r.practice_left() - 600.0) < 1.0))
	check("each has their own place", places == {"h": [0, 3], "g1": [1, 3], "g2": [2, 3]}, places)
	# (the lap has to have been begun after it was)
	g1.practice_lap(14.2)
	rooms.g2.practice_lap(13.9)
	h.practice_lap(15.0)
	h.practice_lap(14.0)
	check("everyone sees the best laps", everyone(func(r) -> bool: return r.practice.rows.map(func(x) -> Array: return [x.id, int(x.laps), x.best]) == [["g2", 1, 13.9], ["h", 2, 14.0], ["g1", 1, 14.2]]), g1.practice)
	check("the boards have them", g1.board_state().caption == "Practice · 10 min" and g1.board_state().rows[0].best == "13.90" and g1.board_state().timer > 598.0, g1.board_state())
	join("g3")
	check("someone joining late has them too", rooms.g3.practice_on() and rooms.g3.practice.rows.size() == 3)
	h.remove_player("g3")
	await create_timer(0.4).timeout
	h.practice.ends_at -= 595000.0
	h.practice_lap(14.5)
	check("a lap begun in time counts", h.practice.rows[1].laps == 3)
	h.practice.ends_at -= 6000.0
	h.update({"x": 0.0, "y": 0.0, "heading": 0.0, "vx": 0.0, "vy": 0.0, "yawRate": 0.0, "steer": 0.0, "wheelSpin": 0.0, "z": 0.0, "roll": 0.0, "pitch": 0.0}, {"laps": 0, "lastCross": -1.0})
	check("it ends by itself", not h.practice_on() and h.practice.over)
	h.practice.ends_at -= 60000.0
	h.practice_lap(12.0)
	check("one begun after doesn't", h.practice.rows[1].best == 14.0)
	h.start_practice()
	check("a new one starts afresh", everyone(func(r) -> bool: return r.practice_on() and r.practice.rows.is_empty()))
	h.practice_lap(14.0)
	g1.practice_lap(13.0)
	h.end_practice()
	check("the host can end it", everyone(func(r) -> bool: return not r.practice_on() and r.practice.rows.size() == 2))

	# The grid.
	start()
	check("room order", grid() == ["h", "g1", "g2"], slots)
	check("a race clears the practice", everyone(func(r) -> bool: return r.practice == null))
	h.back_to_lobby()
	h.set_grid("practice")
	start()
	check("practice times: who had none at the back", grid() == ["g1", "h", "g2"], slots)

	# During a race.
	var before: float = h._start_at_host
	h._start_at_host -= 10000.0
	h.mark_racing()
	g1.finish(9.0, 5)
	check("one's finished", h._finish_times.has("g1"))
	h.restart_race()
	check("restarted for everyone", everyone(func(r) -> bool: return r.phase == "countdown" and r._finish_times.is_empty()) and h._start_at_host >= before)
	check("on the same grid", grid() == ["g1", "h", "g2"], slots)
	rooms.g2.finish(8.0, 5)
	check("a finish from before it doesn't count", h._finish_times.is_empty())
	rooms.g2._finish_times.clear()
	h.finish_now()
	check("not finished before it starts", h.phase == "countdown")
	h._start_at_host -= 10000.0
	for id in ["h", "g1", "g2"]:
		rooms[id].mark_racing()
	rooms.g2.finish(9.0, 5)
	h.finish_now()
	check("finished early: results for all", everyone(func(r) -> bool: return r.phase == "results" and r.standings[0].id == "g2" and r.standings[0].finished))
	h.set_grid("result")
	h.race_again()
	check("race again waits for everyone", h.phase == "lobby" and h.waiting)
	g1.set_ready(true)
	rooms.g2.set_ready(true)
	check("the winner's at the front", h.phase == "countdown" and grid()[0] == "g2", slots)
	h.back_to_lobby()
	h.set_grid("reversed")
	start()
	check("or at the back", grid()[2] == "g2", slots)
	h.back_to_lobby()
	h.set_grid("random")
	start()
	var got := grid()
	got.sort()
	check("random has everyone once", got == ["g1", "g2", "h"] and ["h", "g1", "g2"].all(func(id) -> bool: return slots[id][-1] >= 0), slots)
	h.back_to_lobby()

	# Over minutes.
	h.set_race_minutes(5)
	check("guests know how long", g1.race_minutes == 5)
	start()
	check("a timed race", everyone(func(r) -> bool: return r.phase == "countdown" and r.minutes == 5 and r.board_state().caption == "5 minute race"), g1.board_state().caption)
	h._start_at_host -= 400000.0
	for id in ["h", "g1", "g2"]:
		rooms[id].mark_racing()
	h.finish(301.0, 20)
	g1.finish(302.0, 21)
	rooms.g2.finish(303.0, 20)
	check("laps, then time", everyone(func(r) -> bool: return r.phase == "results" and r.standings.map(func(x) -> String: return x.id) == ["g1", "h", "g2"]), g1.standings)
	h.back_to_lobby()

	# The page.
	var pages := {}
	for id in ["h", "g1"]:
		var p := MultiplayerPage.new()
		p.race = rooms[id]
		p.size = Vector2(1000, 760)
		root.add_child(p)
		rooms[id].changed.connect(p.refresh)
		p.refresh()
		pages[id] = p
	await process_frame
	var b := func(called: String) -> Button: return pages.h.find_child(called, true, false) as Button
	check("the host has the controls", words(pages.h).contains("Start race") and not words(pages.g1).contains("Start race"), words(pages.h))
	check("the guest's told what's next", words(pages.g1).contains("start the race (5 min)"), words(pages.g1))
	b.call("minutes_more").pressed.emit()
	check("+ goes to the next length", h.race_minutes == 8)
	b.call("length_0").pressed.emit()
	b.call("laps_more").pressed.emit()
	check("back to laps", h.race_minutes == 0 and h.laps == 10 and g1.race_minutes == 0, [h.race_minutes, h.laps])
	b.call("next_0").pressed.emit()
	b.call("start").pressed.emit()
	check("practice from the page", g1.practice_on() and words(pages.g1).contains("left"), words(pages.g1))
	g1.practice_lap(13.25)
	check("best laps on the page", words(pages.h).contains("13.250"), words(pages.h))
	b.call("next_1").pressed.emit()
	b.call("start").pressed.emit()
	check("a race can be asked for during it", h.waiting and h.practice_on() and b.call("start").text == "Don't start yet")
	g1.set_ready(true)
	rooms.g2.set_ready(true)
	check("the page changes during the race", words(pages.h).contains("Restart the race") and not words(pages.h).contains("Start race"), words(pages.h))
	b.call("stop").pressed.emit()
	check("stopped", everyone(func(r) -> bool: return r.phase == "lobby"))

	# Another track.
	var moved := {}
	for id in ["g1", "g2"]:
		rooms[id].track_changed.connect(func(t: Dictionary) -> void:
			moved[id] = moved.get(id, []) + [t.name]
			rooms[id].track = t)
	h.start_practice()
	FakeConn.online = false
	check("no connection: it says so, and stays", (await h.change_track({"name": "Nowhere"})) != "" and h.track.name == "Test" and h.track_no == 0 and not h.changing_track)
	FakeConn.online = true
	h.ask_to_start()
	var asked := []
	b.call("change_track").pressed.connect(func() -> void: asked.append(1))
	b.call("change_track").pressed.emit()
	check("the button's on the page", asked == [1] and not b.call("change_track").disabled)
	var going := func() -> String: return await h.change_track({"name": "Second"})
	going.call()
	h.ask_to_start()
	h.start_practice()
	check("nothing starts while it's changing", h.changing_track and not h.waiting and h.phase == "lobby")
	await process_frame
	check("the host's moved; the others are loading", h.track.name == "Second" and h.is_loading(h.players.g1) and words(pages.h).contains("loading the track") and h.practice == null, words(pages.h))
	h.ask_to_start()
	g1.set_ready(true)
	check("a race waits for them", h.phase == "lobby" and h.not_ready().size() == 2, h.players)
	for i in 5:
		await process_frame
	check("they follow", moved == {"g1": ["Second"], "g2": ["Second"]} and not h.is_loading(h.players.g1) and not h.is_loading(h.players.g2) and g1.message == "", [moved, h.players])
	check("and see where they are", words(pages.g1).contains("on Second"), words(pages.g1))
	g1.set_ready(true)
	rooms.g2.set_ready(true)
	check("then it starts", everyone(func(r) -> bool: return r.phase == "countdown"))
	check("not during a race", h.cant_change_track() != "" and (await h.change_track({"name": "Third"})) != "")
	h.back_to_lobby()
	# (one after another: straight to the last)
	FakeConn.saved = {"track": {"name": "Fourth"}}
	h.room_track_no = 3
	h.connection.send_control({"t": "track", "n": 2})
	h.connection.send_control({"t": "track", "n": 3})
	for i in 6:
		await process_frame
	check("two changes at once load the last", moved.g1 == ["Second", "Fourth"] and h.players.g1.at == 3, [moved, h.players])
	h.track_no = 3
	h.players.h.at = 3
	# Someone who joins afterwards has read the new track already.
	var late = join("g3")
	late.connection.room_info = {"track": {"name": "Fourth"}}
	late.track_changed.connect(func(_t) -> void: moved["g3"] = true)
	for i in 6:
		await process_frame
	check("a late one isn't moved twice", not moved.has("g3") and h.players.g3.at == 3, h.players)
	h.connection.control.emit("g3", {"t": "hello", "name": "Olga", "livery": "blaze", "ready": false, "drives": float(OnlineRace.DRIVES)})
	check("an older version can't follow", h.cant_change_track().contains("Olga") and b.call("change_track").disabled and words(pages.h).contains("Olga would be left behind"), words(pages.h))
	h.remove_player("g3")
	await create_timer(0.5).timeout
	check("so not with them here", h.cant_change_track() == "", h.cant_change_track())

	# Cars that drive differently can't share a room: an older guest, then an older host.
	for hello in [{}, {"drives": OnlineRace.DRIVES - 1.0}, {"drives": OnlineRace.DRIVES + 1.0}]:
		join("g4")
		var were: int = h.players.size()
		h.connection.control.emit("g4", {"t": "hello", "name": "Otto", "livery": "blaze", "ready": false}.merged(hello))
		await create_timer(0.5).timeout
		check("another version of the cars isn't let in %s" % hello, were == 4 and h.players.size() == 3 and h.message.contains("Otto couldn't join") and rooms.g4.message.contains("latest version"), [h.players.keys(), h.message, rooms.g4.message])
	var with_old = join("g5")
	check("the same one is", h.players.has("g5") and with_old.players.has("h"), h.players.keys())
	with_old.connection.control.emit("h", {"t": "roster", "players": [], "laps": 5.0})
	check("and we leave a host with another version", not h.players.has("g5") and not with_old.connected and with_old.message.contains("latest version"), with_old.message)

	h.start_practice()
	h.create_event()
	check("a race meeting has its own page", everyone(func(r) -> bool: return r.practice == null) and not words(pages.h).contains("Start race"), words(pages.h))
	h.start_practice()
	check("and no ordinary practice", h.practice == null)
	print("%d failure%s" % [failures, "" if failures == 1 else "s"])
	quit(1 if failures > 0 else 0)

## Checks the session browser, room passwords and joining at any time, with
## three copies of the game in one program and a pretend database. Give
## config/name a name with "dev" in it first.
##   godot --headless --xr-mode off --path . --script res://tools/session_browser_test.gd -- --desktop --no-update
## With a window (no --headless), --into=<folder> saves pictures as well.
extends SceneTree

const FirebaseClient = preload("res://scripts/firebase_client.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const RoomList = preload("res://scripts/online/room_list.gd")
const RaceEvent = preload("res://scripts/online/race_event.gd")


class FakeClient extends FirebaseClient:
	static var docs := {}
	static var writes := 0

	func _init(id: String) -> void:
		uid = id
		username = {"h": "Joe", "g": "Alex", "l": "Sam"}[id]

	func _ready() -> void:
		pass

	func is_signed_in() -> bool:
		return true

	static func now() -> String:
		return Time.get_datetime_string_from_system(true) + "Z"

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

	func firestore_commit(path: String, fields: Dictionary, mask = null, server_time: Array = [], must_exist = null) -> int:
		await Engine.get_main_loop().process_frame
		if must_exist == true and not docs.has(path):
			return 404
		if path.begins_with("rooms/"):
			writes += 1
		var d: Dictionary = docs.get(path, {}) if mask is Array else {}
		d.merge(through(fields), true)
		for f in server_time:
			d[f] = now()
		docs[path] = d
		return 200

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

	func fetch_rooms() -> Dictionary:
		await Engine.get_main_loop().process_frame
		var rows: Array = []
		for p: String in docs:
			if p.get_base_dir() == "rooms":
				rows.append({"code": p.get_file(), "data": docs[p], "at": timestamp_ms(now())})
		return {"rooms": RoomList.read(rows, uid, timestamp_ms), "error": ""}


var failures := 0
var into := ""


func _init() -> void:
	_run.call_deferred()


func check(called: String, ok: bool, got = "") -> void:
	print("%s  %s%s" % ["ok  " if ok else "FAIL", called, "" if ok else "  (%s)" % [got]])
	failures += 0 if ok else 1


func until(done: Callable, secs: float) -> bool:
	var stop := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < stop:
		if done.call():
			return true
		await process_frame
	return done.call()


func shoot(main, called: String) -> void:
	if into == "":
		return
	var hidden: Array = [] # (the other games are on top of it)
	for m in games:
		if m != main:
			hidden += m.find_children("*", "CanvasLayer", true, false).filter(func(c) -> bool: return c.visible)
	for c in hidden:
		c.visible = false
	for i in 14:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(into.path_join(called + ".png"))
	for c in hidden:
		c.visible = true


var games: Array = []


func _game(id: String):
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	main.client = FakeClient.new(id)
	main.add_child(main.client)
	main.menu._multi.client = main.client
	main.menu.welcome(2)
	main.menu._multi.refresh()
	games.append(main)
	return main


func _fake_room(code: String, host: String, extra: Dictionary) -> void:
	FakeClient.docs["rooms/" + code] = {"hostUid": "x" + code, "hostName": host, "trackName": "Tibshelf", "players": 3, "state": "racing", "locked": false,
		"classes": ["club"], "seenAt": FakeClient.now(), "createdAt": "2026-12-30T10:00:00Z", "expiresAt": "2099-01-01T00:00:00Z", "track": {}}.merged(extra, true)


func _lists() -> void:
	var ms := func(v) -> int: return int(v) if v != null else 0
	var row := func(code: String, more: Dictionary) -> Dictionary: return {"code": code, "at": 1000000, "data": {"hostUid": code, "hostName": "Chris", "trackName": "Hall", "players": 2, "state": "qualifying", "seenAt": 990000, "createdAt": 1}.merged(more, true)}
	var got := RoomList.read([row.call("A", {}), row.call("B", {"createdAt": 5, "locked": true}), row.call("C", {"seenAt": 1000000 - RoomList.GONE_MS - 1}), row.call("D", {"seenAt": null}), row.call("E", {"trackName": "", "state": "??", "players": "lots", "classes": "odd"})], "B", ms)
	check("live rooms only, the newest first", got.map(func(r) -> String: return r.code) == ["B", "A", "E"], got)
	check("yours is marked, and so is a password", got[0].mine and got[0].locked and not got[1].mine and not got[1].locked)
	check("odd ones are still safe to show", got[2].track == "Unnamed track" and got[2].state == "In the lobby" and got[2].players == 1 and got[2].classes == [], got[2])
	check("names", RoomList.room_name("Joe") == "Joe's room" and RoomList.room_name("Chris") == "Chris' room")
	# (the website's roomList.ts must make the same)
	check("the proof is the website's too", RoomList.proof("ABC234", "u1", "  café ") == "ABC234:u1:café".sha256_text())


func _run() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		print("FAIL  it stopped part way")
		quit(1))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--into="):
			into = a.get_slice("=", 1)
	_lists()
	var h = await _game("h")
	var g = await _game("g")
	var l = await _game("l")
	var hall: Dictionary = TrackLoader.load_file("res://tracks/sample.json")[0]
	_fake_room("OPEN22", "Chris", {"outdoor": true, "createdAt": "2026-12-30T09:00:00Z"})
	_fake_room("GONE22", "Old", {"seenAt": "2026-01-01T00:00:00Z"})
	_fake_room("CLUB22", "Maximilian", {"trackName": "A club with a really very long track name, R12", "state": "qualifying", "players": 9, "classes": ["club", "frontie", "mtc", "f1", "classic"]})

	# Hosting with a password typed on the page.
	for m in games:
		m._set_menu(true, "multi")
	h.menu._multi._set_password.text = " carpet "
	await h._host_room({"track": hall, "speed_class": "club"})
	var code: String = h.online.connection.code
	check("the room's in the database, marked as locked", await until(func() -> bool: return FakeClient.docs["rooms/" + code].has("seenAt"), 8.0) and FakeClient.docs["rooms/" + code].locked == true)
	check("but never the password", not JSON.stringify(FakeClient.docs).contains("carpet"))
	var page = g.menu._multi
	await page.look()
	check("it's on the list, and one whose host has gone isn't", page._found.map(func(r) -> String: return r.code).has(code) and page._found.size() == 3, page._found)
	await shoot(g, "browser")

	# The wrong password, then the right one.
	var room: Dictionary = page._found.filter(func(r) -> bool: return r.code == code)[0]
	page._want(room)
	check("it asks for the password", page._ask.visible and g.online == null)
	await shoot(g, "browser_password")
	page._ask_password.text = "tarmac"
	page._join_wanted()
	check("the wrong one is turned away", await until(func() -> bool: return page.error.contains("isn't right"), 20.0) and g.online == null and page._ask.visible, page.error)
	await shoot(g, "browser_wrong")
	page._ask_password.text = "carpet"
	page._join_wanted()
	check("the right one lets you in", await until(func() -> bool: return g.online != null and g.online.connected and h.online.players.size() == 2, 25.0), page.error)
	h._set_menu(true, "multi")
	await shoot(h, "room_host")
	g._set_menu(true, "multi")
	await shoot(g, "room_guest")

	# The host takes the password off, and starts a race. Someone comes in half way.
	h.menu._multi._lock.text = ""
	h.menu._multi._save_lock()
	check("the password can come off", await until(func() -> bool: return FakeClient.docs["rooms/" + code].locked == false, 8.0))
	h.online.set_laps(5)
	h.online.ask_to_start()
	g.online.set_ready(true)
	check("a race starts", await until(func() -> bool: return h.online.phase == "racing" and g.online.phase == "racing", 20.0), h.online.phase)
	check("the list says so", await until(func() -> bool: return FakeClient.docs["rooms/" + code].state == "racing", 8.0), FakeClient.docs["rooms/" + code].state)
	await l._join_room({"code": code, "password": ""})
	check("someone joins during the race", await until(func() -> bool: return l.online != null and l.online.connected and h.online.players.size() == 3, 25.0))
	check("and watches it", await until(func() -> bool: return l.online.phase == "racing", 8.0), l.online.phase)
	check("nobody else's race is touched", h.online.phase == "racing" and g.online.phase == "racing" and h.race.active and g.race.active)
	h.online.back_to_lobby()
	check("then everyone's in the lobby", await until(func() -> bool: return h.online.phase == "lobby" and g.online.phase == "lobby" and l.online.phase == "lobby", 8.0), [h.online.phase, g.online.phase, l.online.phase])

	# A race meeting. One driver goes, and comes back once it's under way.
	await l._leave_room()
	check("they can go again", await until(func() -> bool: return h.online.players.size() == 2, 25.0), h.online.players.size())
	h.online.speed_class = "club"
	h.online.create_event()
	h.online.set_event_config({"rounds": 2, "fill": false})
	h.online.event_start()
	check("the meeting starts", h.online.event.stage == "qualifying", h.online.event.stage)
	await l._join_room({"code": code, "password": ""})
	check("someone joins during it", await until(func() -> bool: return l.online != null and l.online.connected and l.online.event != null and h.online.players.size() == 3, 25.0))
	for m in games:
		m._set_menu(true)
		m.menu.open_event()
	await shoot(h, "meeting_host")
	await shoot(l, "meeting_guest")
	var places: Array = h.online.event_places("l")
	check("the host can put them in a heat", not places.is_empty(), places)
	var pick: Array = h.menu._event.find_children("place_l", "OptionButton", true, false)
	check("from the page", pick.size() == 1 and pick[0].item_count == places.size() + 1)
	if pick.size() == 1:
		pick[0].item_selected.emit(1)
	check("they're in it", RaceEvent.next_race(h.online.event).drivers.has("l"), RaceEvent.next_race(h.online.event))
	check("and their own game knows", await until(func() -> bool: return RaceEvent.entry(l.online.event, "l") != null and RaceEvent.next_race(l.online.event).drivers.has("l"), 5.0))
	await shoot(h, "meeting_host_after")
	check("writes to the database are few (%d)" % FakeClient.writes, FakeClient.writes < 25)
	await h._leave_room()
	check("the room goes when the host does", not FakeClient.docs.has("rooms/" + code))
	print("%d failure%s" % [failures, "" if failures == 1 else "s"])
	quit(1 if failures > 0 else 0)

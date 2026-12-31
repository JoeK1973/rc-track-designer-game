## The race event set-up page: its tabs, that only the host can change things,
## and that a gamepad's place is kept when the page is made afresh.
##   godot --headless --path . --script res://tools/event_page_test.gd
extends SceneTree

const RoomConnection = preload("res://scripts/online/room_connection.gd")
const OnlineRace = preload("res://scripts/online/online_race.gd")
const EventPage = preload("res://scripts/event_page.gd")
const RaceEvent = preload("res://scripts/online/race_event.gd")
const CarSetup = preload("res://scripts/car_setup.gd")


class FakeConn extends RoomConnection:
	var peers := {} # id -> OnlineRace (host: every guest; guest: the host)
	var sent: Array = [] # what went to "g1"

	func send_control(message: Dictionary, to := "") -> void:
		var wire: Dictionary = JSON.parse_string(JSON.stringify(message))
		for id in peers:
			if to == "" or to == id:
				if id == "g1":
					sent.append(wire.duplicate(true))
				peers[id].connection.control.emit(self_id, wire.duplicate(true))

	func send_state(_packet: PackedByteArray) -> void:
		pass


var failures := 0


func _init() -> void:
	_run.call_deferred()


func check(what: String, ok: bool, detail = "") -> void:
	print(("ok    " if ok else "FAIL  ") + what + ("" if ok else "   " + str(detail)))
	if not ok:
		failures += 1


func _race(id: String, role: String) -> Node:
	var conn := FakeConn.new()
	conn.role = role
	conn.self_id = id
	conn.host_id = "h"
	conn.code = "TEST01"
	root.add_child(conn)
	var r = OnlineRace.new()
	root.add_child(r)
	r.setup(conn, id, "Name " + id, {"name": "Test track"})
	return r


func _page(race) -> EventPage:
	var p := EventPage.new()
	p.race = race
	p.size = Vector2(1000, 700)
	root.add_child(p)
	race.changed.connect(p.refresh)
	return p


func _words(n: Node) -> String:
	var out := ""
	for c in n.find_children("*", "", true, false):
		if (c is Label or c is Button) and c.is_visible_in_tree():
			out += c.text + "|"
	return out


func _button(p: Node, called: String) -> Button:
	return p.find_child(called, true, false) as Button


## Classes, their rules, who's in what, and the computer drivers.
func _classes(host, guest, hp: EventPage, gp: EventPage) -> void:
	hp.show_tab(0)
	gp.show_tab(0)
	check("the only class can't be taken out", _button(hp, "class_club").disabled)
	check("no 1:5 cars indoors", _button(hp, "class_tc5") == null)
	_button(hp, "class_frontie").pressed.emit()
	check("a second class", host.event.config.classes == ["club", "frontie"], host.event.config.classes)
	check("nobody's in it yet", host.event.heats.size() == 1, host.event.heats)
	_button(gp, "enter_g1_frontie").pressed.emit()
	check("a guest goes in for it too", RaceEvent.entry(host.event, "g1").classes == ["club", "frontie"], host.event.entries)
	check("and is in that car to try it", guest.meeting_class() == "frontie", guest.meeting_class())
	check("a guest can't put others in", _button(gp, "enter_h_frontie").disabled)
	_button(hp, "enter_g1_club").pressed.emit()
	check("the host can change anyone's", RaceEvent.entry(host.event, "g1").classes == ["frontie"] and guest.meeting_class() == "frontie", host.event.entries)
	_button(hp, "enter_g1_club").pressed.emit()
	_button(hp, "fdr_frontie_more5").pressed.emit()
	_button(hp, "fdr_frontie_more5").pressed.emit()
	check("lowest FDR 4.5 for the frontie", host.event.config.limits == {"frontie": {"minFdr": 4.5}} and guest.limits("frontie") == {"minFdr": 4.5} and guest.limits("club") == {}, host.event.config.limits)
	_button(hp, "class_classic").pressed.emit()
	_button(hp, "tyres_classic_2").pressed.emit()
	check("rubber only for the Classic", guest.limits("classic") == {"tyres": "rubber"})
	check("the summary says so", _words(hp._foot).replace("\u00a0", " ").contains("Novice + Frontie (FDR 4.5 or higher) + Formula Classic (rubber tyres only)"), _words(hp._foot))
	var limited := CarSetup.held_to(CarSetup.baseline("frontie"), "frontie", {"minFdr": 9})
	check("a car is held to it", limited.fdr == 9.0 and CarSetup.baseline("frontie").fdr < 9.0)
	check("its own FDR if that's higher", CarSetup.held_to(limited, "frontie", {"minFdr": 4.5}).fdr == 9.0)
	check("and to the tyres", CarSetup.held_to(CarSetup.baseline("classic"), "classic", {"tyres": "rubber"}).classic.tyreKind == "rubber")
	_button(hp, "class_classic").pressed.emit()
	hp.show_tab(4)
	gp.show_tab(4)
	_button(hp, "fill_1").pressed.emit()
	check("full heats", host.event.heats.all(func(x) -> bool: return x.drivers.size() == 8), host.event.heats)
	var bot := _button(hp, "level_ai1")
	check("a computer driver starts at medium", bot != null and bot.text.contains("Medium"), _words(hp))
	bot.pressed.emit()
	check("one press: hard, for everyone to see", RaceEvent.entry(guest.event, "ai1").ai == "hard" and _words(gp).contains("· Hard"))
	check("only that one", RaceEvent.entry(guest.event, "ai2").ai == "medium")
	_button(hp, "all_levels_0").pressed.emit()
	check("all of them easy", host.event.entries.all(func(e) -> bool: return e.get("ai", "easy") == "easy"))
	_button(hp, "fill_0").pressed.emit()
	check("and none", host.event.entries.size() == 2)
	hp.show_tab(0)
	_button(hp, "class_frontie").pressed.emit()
	var can: Dictionary = host._abilities.duplicate(true)
	host._abilities["g1"] = {"meeting": 2, "classes": []}
	hp.refresh()
	check("no Club Racer with an older version in the room", not host.class_choices().has("pro") and _button(hp, "class_pro") == null)
	host._abilities["g1"] = {"meeting": 2, "classes": ["pro"]}
	hp.refresh()
	check("it's there when everyone has it", _button(hp, "class_pro") != null)
	host._abilities["g1"] = {"meeting": 2, "classes": ["pro", "hatch5", "tour5"]}
	check("no petrol cars indoors", ["tc5", "hatch5", "tour5"].all(func(c) -> bool: return not host.class_choices().has(c)), host.class_choices())
	var hall: Dictionary = host.track
	host.track = {"name": "Cotswold", "outdoor": {"track": "cotswold"}}
	check("but at their tracks, yes", ["tc5", "hatch5", "tour5"].all(func(c) -> bool: return host.class_choices().has(c)), host.class_choices())
	host.track = hall
	_button(hp, "class_pro").pressed.emit()
	check("and can be raced", host.event.config.classes == ["club", "pro"], host.event.config.classes)
	host._abilities["g2"] = {"meeting": 2, "classes": []}
	check("someone who hasn't got it only watches", not host._knows_meetings("g2") and host._knows_meetings("g1") and host.class_choices().has("pro"))
	_button(hp, "class_pro").pressed.emit()
	host._abilities = can
	check("back to one class", host.event.entries.all(func(e) -> bool: return e.classes == ["club"]) and guest.meeting_class() == "club", host.event.entries)


func _run() -> void:
	var host = _race("h", "host")
	var guest = _race("g1", "guest")
	host.connection.peers["g1"] = guest
	guest.connection.peers["h"] = host
	guest.connection.link_opened.emit("h")
	await process_frame
	var hp := _page(host)
	var gp := _page(guest)
	check("no tabs before there's an event", not hp._tabs.is_visible_in_tree())
	host.create_event()
	check("tabs while setting up", hp._tabs.is_visible_in_tree() and gp._tabs.is_visible_in_tree())
	for i in 5:
		hp.show_tab(i)
		gp.show_tab(i)
		var said := _words(hp)
		check("tab %d has its settings" % i, said.contains(["WHO'S IN WHAT", "Heat length", "Drivers per final", "Gap to next race", "Random heats"][i]), said)
		check("tab %d has only its own" % i, not said.contains(["Heat length", "Drivers per final", "Heat length", "Heat length", "Heat length"][i]))
		check("only tab %d is marked open" % i, range(5).all(func(k: int) -> bool: return hp._tabs.get_meta("buttons")[k].button_pressed == (k == i)))
		check("tab %d: Start is in view" % i, said.contains("Start the event") and said.contains("Cancel event"))
		check("tab %d: a guest can only look" % i, gp._content.find_children("*", "Button", true, false).all(func(b) -> bool: return b.disabled or (b.name as String).begins_with("enter_g1_")) and not _words(gp).contains("Start the event"))
	_classes(host, guest, hp, gp)
	hp.show_tab(1)
	_button(hp, "rounds_more").grab_focus()
	var rounds: int = host.event.config.rounds
	_button(hp, "rounds_more").pressed.emit()
	check("+ adds a round", host.event.config.rounds == rounds + 1, host.event.config.rounds)
	check("the gamepad stays on +", root.gui_get_focus_owner() == _button(hp, "rounds_more"), root.gui_get_focus_owner())
	check("the guest sees it", guest.event.config.rounds == rounds + 1)
	check("the summary has it", hp._foot.get_child(1).text.replace("\u00a0", " ").contains("%d rounds of" % (rounds + 1)), _words(hp._foot))
	_button(hp, "seeding_1").pressed.emit()
	check("seeding on", host.event.config.seeding and _words(hp).contains("Seeding run length"))
	hp.show_tab(4)
	check("no heats to set with a seeding run", not _words(hp).contains("Random heats") and _words(hp).contains("Name g1"), _words(hp))
	hp.show_tab(3)
	var gap: int = host.event.config.gapSeconds
	_button(hp, "gapSeconds_less").pressed.emit()
	check("the gap goes in half minutes", host.event.config.gapSeconds == gap - 30, host.event.config.gapSeconds)
	_button(hp, "breakOn_1").pressed.emit()
	check("a timed break has a length", _words(hp).contains("Break length"))
	hp.show_tab(2)
	_button(hp, "bumpUps_1").pressed.emit()
	_button(hp, "aLegs_more").pressed.emit()
	check("bump-ups and legs show their own settings", _words(hp).contains("Drivers bumped up") and _words(hp).contains("Legs that count"))
	host.event_start()
	check("no tabs once it's started", not hp._tabs.is_visible_in_tree() and not gp._tabs.is_visible_in_tree())
	check("the set-up's buttons are gone", hp._foot.get_child_count() == 0)
	check("the first race is up", _words(hp).contains("Next:"), _words(hp))
	# After a race, what's next waits for the announcer, and 5 seconds more.
	var wait: float = 5000.0 + host.event.config.gapSeconds * 1000.0
	host._over_at = 1.0
	host._talked = false
	host.next_at = RoomConnection.now_ms() + 100.0
	host.announcing(true)
	check("the countdown waits while it's talking", absf(host.next_at - RoomConnection.now_ms() - wait) < 200.0, host.next_at - RoomConnection.now_ms())
	check("for the guest too", absf(guest.next_at - host.next_at) < 200.0, guest.next_at - host.next_at)
	host.next_at -= 700.0
	host.announcing(false)
	check("5 seconds after it stops, it starts", absf(host.next_at - RoomConnection.now_ms() - wait) < 200.0 and absf(guest.next_at - host.next_at) < 200.0)
	host.next_at -= 9000.0
	var then: float = host.next_at
	host.announcing(true)
	check("what's said later doesn't hold it up", host.next_at == then)
	print("FAILED: %d" % failures if failures > 0 else "all passed")
	quit(1 if failures > 0 else 0)

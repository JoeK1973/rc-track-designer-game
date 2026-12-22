## The race event set-up page: its tabs, that only the host can change things,
## and that a gamepad's place is kept when the page is made afresh.
##   godot --headless --path . --script res://tools/event_page_test.gd
extends SceneTree

const RoomConnection = preload("res://scripts/online/room_connection.gd")
const OnlineRace = preload("res://scripts/online/online_race.gd")
const EventPage = preload("res://scripts/event_page.gd")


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
	for i in 4:
		hp.show_tab(i)
		gp.show_tab(i)
		var said := _words(hp)
		check("tab %d has its settings" % i, said.contains(["Heat length", "Drivers per final", "Gap to next race", "Random heats"][i]), said)
		check("tab %d has only its own" % i, not said.contains(["Drivers per final", "Heat length", "Heat length", "Heat length"][i]))
		check("only tab %d is marked open" % i, range(4).all(func(k: int) -> bool: return hp._tabs.get_meta("buttons")[k].button_pressed == (k == i)))
		check("tab %d: Start is in view" % i, said.contains("Start the event") and said.contains("Cancel event"))
		check("tab %d: a guest can only look" % i, gp._content.find_children("*", "Button", true, false).is_empty() and not _words(gp).contains("Start the event"))
	hp.show_tab(0)
	_button(hp, "rounds_more").grab_focus()
	var rounds: int = host.event.config.rounds
	_button(hp, "rounds_more").pressed.emit()
	check("+ adds a round", host.event.config.rounds == rounds + 1, host.event.config.rounds)
	check("the gamepad stays on +", root.gui_get_focus_owner() == _button(hp, "rounds_more"), root.gui_get_focus_owner())
	check("the guest sees it", guest.event.config.rounds == rounds + 1)
	check("the summary has it", hp._foot.get_child(1).text.replace("\u00a0", " ").contains("%d rounds of" % (rounds + 1)), _words(hp._foot))
	_button(hp, "seeding_1").pressed.emit()
	check("seeding on", host.event.config.seeding and _words(hp).contains("Seeding run length"))
	hp.show_tab(3)
	check("no heats to set with a seeding run", not _words(hp).contains("Random heats") and _words(hp).contains("Name g1"), _words(hp))
	hp.show_tab(2)
	var gap: int = host.event.config.gapSeconds
	_button(hp, "gapSeconds_less").pressed.emit()
	check("the gap goes in half minutes", host.event.config.gapSeconds == gap - 30, host.event.config.gapSeconds)
	_button(hp, "breakOn_1").pressed.emit()
	check("a timed break has a length", _words(hp).contains("Break length"))
	hp.show_tab(1)
	_button(hp, "bumpUps_1").pressed.emit()
	_button(hp, "aLegs_more").pressed.emit()
	check("bump-ups and legs show their own settings", _words(hp).contains("Drivers bumped up") and _words(hp).contains("Legs that count"))
	host.event_start()
	check("no tabs once it's started", not hp._tabs.is_visible_in_tree() and not gp._tabs.is_visible_in_tree())
	check("the set-up's buttons are gone", hp._foot.get_child_count() == 0)
	check("the first race is up", _words(hp).contains("Next:"), _words(hp))
	print("FAILED: %d" % failures if failures > 0 else "all passed")
	quit(1 if failures > 0 else 0)

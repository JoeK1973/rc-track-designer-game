## Pictures of the race meeting's pages, with two classes and computer drivers,
## and checks that they fit. Give config/name a test name first.
##   godot --xr-mode off --path . --resolution 1280x800 --script res://tools/meeting_shot.gd -- --desktop --no-update --into=<folder>
extends SceneTree

const RaceEvent = preload("res://scripts/online/race_event.gd")
const RoomConnection = preload("res://scripts/online/room_connection.gd")
const OnlineRace = preload("res://scripts/online/online_race.gd")

var into := ""
var bad := 0


func _init() -> void:
	_run.call_deferred()


func _shoot(called: String) -> void:
	for i in 12:
		await process_frame
	root.get_viewport().get_texture().get_image().save_png(into.path_join(called + ".png"))


## Everything on the page is inside its panel, side to side.
func _fits(page: Control, called: String) -> void:
	var box: Rect2 = page.get_global_rect().grow(1.0)
	for c in page.find_children("*", "Control", true, false):
		var r: Rect2 = c.get_global_rect()
		if c.is_visible_in_tree() and r.size.x > 0.0 and (r.end.x > box.end.x or r.position.x < box.position.x):
			print("FAIL  %s: %s %s runs out of %s" % [called, c.name, r, box])
			bad += 1
			return
	print("ok    %s fits" % called)


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--into="):
			into = a.get_slice("=", 1)
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 30:
		await process_frame
	var conn := RoomConnection.new()
	conn.role = "host"
	conn.self_id = "h"
	conn.host_id = "h"
	conn.code = "K7PW3D"
	conn.set_process(false)
	root.add_child(conn)
	main.client.uid = "h"
	main._enter_room(conn, "Joe", main.tracks[main.track_index])
	var online: OnlineRace = main.online
	var guests := ["Alex", "Sam", "Chris"]
	for i in guests.size():
		conn.control.emit("g%d" % i, {"t": "hello", "name": guests[i], "livery": "venom", "ready": false, "drives": float(OnlineRace.DRIVES), "tracks": true, "meeting": 2.0, "web": true})
	conn.control.emit("old", {"t": "hello", "name": "Pat", "livery": "venom", "ready": false, "drives": float(OnlineRace.DRIVES), "tracks": true, "web": true})
	online.speed_class = "club"
	online.create_event()
	online.set_event_config({"classes": ["club", "frontie", "classic"], "limits": {"frontie": {"minFdr": 4.5}, "classic": {"tyres": "rubber"}}, "fill": true, "rounds": 2})
	online.event_enter("frontie", true)
	online.event_enter_for("g1", "frontie", true)
	online.event_enter_for("g2", "classic", true)
	online.event_enter_for("g2", "club", false)
	online.event_level("ai2", "hard")
	online.event_level("ai3", "easy")
	main.menu.show_menu() if main.menu.has_method("show_menu") else main._set_menu(true)
	main.menu.open_event()
	var page = main.menu._event
	for i in page.TABS.size():
		page.show_tab(i)
		await _shoot("event_%d_%s" % [i, page.TABS[i][0].to_lower()])
		_fits(page, page.TABS[i][0])
		if i in [0, 4]:
			for s in page.find_children("*", "ScrollContainer", true, false):
				if s.is_visible_in_tree():
					s.scroll_vertical = 9999
			await _shoot("event_%d_%s_below" % [i, page.TABS[i][0].to_lower()])
	# The rules on the setup sheet.
	main._follow_meeting()
	main.menu._go_setup("frontie")
	await _shoot("setup")
	_fits(main.menu._pages.setup, "the setup sheet")
	# Part way through, then its results.
	online.event_start()
	main.menu.open_event()
	await _shoot("running")
	_fits(page, "while it's running")
	var guard := 0
	while online.event.stage != "done" and guard < 60:
		guard += 1
		if online.event.stage == "break":
			RaceEvent.start_finals(online.event)
		var next: Dictionary = RaceEvent.next_race(online.event)
		RaceEvent.record(online.event, next.drivers.map(func(id: String) -> Dictionary: return {"id": id, "laps": 20 - absi(hash(id)) % 6, "time": 300.0 + absi(hash(id + next.kind)) % 900 / 100.0}))
	online.changed.emit()
	await _shoot("results")
	_fits(page, "the results")
	print("%d failure%s" % [bad, "" if bad == 1 else "s"])
	quit(1 if bad > 0 else 0)

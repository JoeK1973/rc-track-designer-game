## How evenly the host's game runs over the start of a race meeting's heat and
## final, with 7 computer drivers: every frame's time, and what went on in the
## slow ones. In a window, by itself on the computer:
##   godot --path . --xr-mode off --resolution 1600x900 --script res://tools/start_lag.gd -- --desktop --no-update
##     [--race=<track>] [--cls=club] [--final-first] [--seconds=14]
## (Give config/name a test name first.)
extends SceneTree

const RoomConnection = preload("res://scripts/online/room_connection.gd")
const RaceEvent = preload("res://scripts/online/race_event.gd")


class FakeConn extends RoomConnection:
	func send_control(_message: Dictionary, _to := "") -> void:
		pass

	func send_state(_packet: PackedByteArray) -> void:
		pass


func _init() -> void:
	_run.call_deferred()


func _arg(name: String, otherwise := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--" + name:
			return "yes"
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return otherwise


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 60:
		await process_frame
	var track = main.tracks[main.track_index]
	if _arg("race") != "":
		track = main.outdoor_tracks.filter(func(t) -> bool: return str(t.get("outdoor", "")).get_base_dir().get_file() == _arg("race"))[0]
	var c := FakeConn.new()
	c.role = "host"
	c.self_id = "h"
	c.host_id = "h"
	c.code = "TEST01"
	c.set_process(false)
	root.add_child(c)
	main.client.uid = "h"
	main._enter_room(c, "Host", track)
	main._join_field_thread()
	var online = main.online
	for i in 120:
		await process_frame
	online.create_event({"classes": [_arg("cls", "club")], "fill": true, "rounds": 2, "heatMinutes": 1, "finalMinutes": 1})
	online.event_start()
	if _arg("final-first") != "":
		_to_finals(online)
		await _race(main, "final (first)")
		return quit()
	await _race(main, "heat 1")
	await _race(main, "heat 2")
	_to_finals(online)
	await _race(main, "final")
	quit()


func _to_finals(online) -> void:
	while true:
		var next = RaceEvent.next_race(online.event)
		if next == null or online.event.stage != "qualifying":
			break
		RaceEvent.record(online.event, next.drivers.map(func(id: String) -> Dictionary: return {"id": id, "laps": 3 + id.length() % 3, "time": 60.0 + id.hash() % 100 * 0.1}))
	online.event_start_finals()


func _race(main, what: String) -> void:
	var online = main.online
	online.next_at = RoomConnection.now_ms()
	online.event.id = "%s again" % online.event.id # (or the announcer takes it for the same race)
	var slow: Array = []
	var by := {}
	var t0 := Time.get_ticks_usec()
	online.start_event_race()
	main.voice.volume = 0.05
	print("--- %s: the start took %.0f ms; %d cars, rolling %s" % [what, (Time.get_ticks_usec() - t0) / 1000.0, main.room_drivers.cars.size() + 1, online.rolling])
	var hurried := false
	var last := Time.get_ticks_usec()
	var missed: int = main.room_drivers.missed
	var began := last
	var seconds := float(_arg("seconds", "14"))
	while true:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		if ms > 25.0:
			slow.append("%.1f s: %.0f" % [(now - began) / 1.0e6, ms])
		last = now
		if not hurried and now - began > 4.0e6:
			hurried = true
			var hurry: float = main.race.start_at - RoomConnection.now_ms() - 4000.0
			online._start_at_host -= hurry
			online.count_to -= hurry
			for key in ["start_at", "release_at", "own_start"]:
				main.race[key] -= hurry
			for k in main.room_drivers.cars:
				k.from -= hurry
		var at: float = (RoomConnection.now_ms() - main.race.start_at) / 1000.0
		if at > seconds:
			break
		var second := floori(at) if hurried else -100
		if not by.has(second):
			by[second] = {"frames": [], "cpu": [], "cost": [], "beside": [], "missed": 0}
		var b: Dictionary = by[second]
		b.frames.append(ms)
		b.cpu.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		b.cost.append(main.room_drivers.cost)
		b.beside.append(main.room_drivers.beside)
		b.missed += main.room_drivers.missed - missed
		missed = main.room_drivers.missed
	for s in by:
		var b: Dictionary = by[s]
		print("%5d s  %3d frames, worst %5.1f ms, middle %5.1f; drivers: %.2f worst, beside %5.1f middle %5.1f worst, late %d" % [s, b.frames.size(), b.frames.max(), _mid(b.frames),
			b.cost.max(), _mid(b.beside), b.beside.max(), b.missed])
	print("      frames over 25 ms, from when it was called: ", slow)
	online.event_abandon_race() if online.has_method("event_abandon_race") else online.back_to_lobby()
	for i in 30:
		await process_frame


func _mid(a: Array) -> float:
	var s := a.duplicate()
	s.sort()
	return s[s.size() / 2]

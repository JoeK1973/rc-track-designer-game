## Shared replays: what's sent, what's taken from one that comes, and (with the pretend
## store running, tools/replay_server) sharing, watching, keeping and deleting in the game.
##   godot --headless --xr-mode off --path . --script res://tools/sharing_test.gd
##   node tools/replay_server/test/pretend.mjs 8799 C:/somewhere/store.json 90
##   godot --xr-mode off --path . --script res://tools/sharing_test.gd -- --desktop --no-update --store=C:/somewhere/store.json [--out=<folder for pictures>]
## (The second runs the game itself: give config/name a name with "dev" in it first.)
extends SceneTree

const Replay = preload("res://scripts/replay.gd")
const ReplayStore = preload("res://scripts/replay_store.gd")
const SharedReplay = preload("res://scripts/shared_replay.gd")
const OutdoorRooms = preload("res://scripts/online/outdoor_rooms.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const Ghost = preload("res://scripts/ghost.gd")

var failures := 0
var out := ""
var main
var _store_url := ""
var ended := false # (a script error stops a part of it without a word)


class FakeClient extends Node:
	signal account_changed
	var uid := ""
	var username := ""
	var email := ""
	var said := ""
	var boss := false
	func is_signed_in() -> bool: return uid != ""
	func display_name() -> String: return username
	func token() -> String: return said
	func is_admin() -> bool: return boss


func check(what: String, ok: bool, detail = "") -> void:
	if not ok:
		failures += 1
	print("%s%s%s" % ["ok    " if ok else "FAIL  ", what, "" if ok else "   %s" % [detail]])


func _init() -> void:
	_run.call_deferred()


## cars drive round a circle of radius 3 m about at; the first is you, and the last a person from a room.
func _replay(track: Dictionary, at: Vector3, cars := 3, cls := "club") -> Dictionary:
	var rec := Replay.new()
	var setup := CarSetup.baseline(cls)
	setup.name = "Quick one"
	setup.punch = 7
	rec.begin({"what": "Race · 2 laps", "track": track, "speedClass": cls, "minutes": 0, "laps": 2, "fine_cars": [0], "setup": setup, "version": "9.9", "test": false,
		"line": [at.x, at.z, 1.0, 0.0],
		"cars": range(cars).map(func(i) -> Dictionary: return {"id": str(i + 1) if i < cars - 1 else "qwertyuiop", "car": i + 1, "name": ["secret.address", "Computer", "Real Person"][i % 3],
			"livery": "custom:Mine/a.png" if i == 0 else "blaze", "you": i == 0})})
	rec.set_start(5.0)
	var n := 0
	for k in 1500:
		var t := k * 0.02
		var poses := PackedFloat32Array()
		var fine := PackedFloat32Array()
		for i in cars:
			var a := t * 1.5 - i * 0.3
			var h := -a - PI / 2.0
			poses.append_array([at.x + 3.0 * cos(a), at.y, at.z + 3.0 * sin(a), 0, sin(h / 2.0), 0, cos(h / 2.0), 0.1, a * 50.0, 1])
			if i == 0:
				fine.append_array([at.x + 3.0 * cos(a), at.y, at.z + 3.0 * sin(a), 0, sin(h / 2.0), 0, cos(h / 2.0), 0.6, 0, 0.2, 0.1, 4.5, 1.5, 0, 6, 0, 0, 0, 0, 9000, 0, 0])
		rec.sample(t, poses, fine)
		if t > (n + 1) * TAU / 1.5 + 5.0:
			n += 1
			rec.lap(t, 0, n, t, 4.2 - n * 0.1, 4.1)
	return rec.finish()


## Where two setups aren't the same (7 and 7.0 are).
func _apart(a: Dictionary, b: Dictionary, at := "") -> Array:
	var out_of := []
	for key in b:
		if b[key] is Dictionary:
			out_of.append_array(_apart(a.get(key, {}), b[key], at + str(key) + "."))
		elif not a.has(key) or str(a[key]).trim_suffix(".0") != str(b[key]).trim_suffix(".0"):
			out_of.append([at + str(key), a.get(key), b[key]])
	return out_of


func _format() -> void:
	OutdoorRooms.versions()
	var Main = load("res://scripts/main.gd")
	var sample: Dictionary = TrackLoader.load_file("res://tracks/sample.json")[0]
	sample.id = "abc"
	var r := _replay(sample, Vector3(4, 0, 4))
	check("the replay to share", r.cars.size() == 3 and r.has("fine") and r.events.size() >= 2, r.keys())
	check("the people in it", SharedReplay.people(r) == ["Real Person"], SharedReplay.people(r))
	var path := "user://sharing_test.replay"
	var sent := SharedReplay.outgoing(r, Main._room_track(r.track), "Ann", true, false)
	check("nothing private goes with it", not var_to_str(sent.cars).contains("secret") and not var_to_str(sent.cars).contains("Real") and not var_to_str(sent).contains("custom:") and not var_to_str(sent.cars).contains("qwerty"), sent.cars)
	check("their names go if asked", str(SharedReplay.outgoing(r, Main._room_track(r.track), "Ann", true, true).cars[2].name) == "Real Person")
	check("no setup unless asked", not SharedReplay.outgoing(r, Main._room_track(r.track), "Ann", false, false).has("setup") and not SharedReplay.about(r, false).setup)
	SharedReplay.write(path, sent)
	var got := SharedReplay.read(path, "id1", "Ann")
	var g: Dictionary = got.replay
	check("it comes back", got.error == "" and not g.is_empty(), got.error)
	check("with everything", g.frames == r.frames and g.fine == r.fine and g.events.size() == r.events.size() and absf(g.seconds - r.seconds) < 0.06 and g.cars[0].name == "Ann" and g.cars[0].you, [g.seconds, r.seconds])
	check("on the same track, by its laps", Ghost.key_for(g.track, "club") == Ghost.key_for(r.track, "club"), [Ghost.key_for(g.track, "club"), Ghost.key_for(r.track, "club")])
	check("and by its layout", SharedReplay.course_of(g.track) == SharedReplay.course_of(r.track))
	var bent := sample.duplicate(true)
	bent.pieces.append({"type": "arc", "length": 4.0, "x": 31.25, "y": 44.4, "rotation": 30.0, "bend": 0.8})
	bent.name = "Mine"
	bent.id = "another"
	var after = SharedReplay.track_of(JSON.parse_string(JSON.stringify(Main._room_track(bent)))).track
	check("a curve makes it another, and it's the same after being sent", SharedReplay.course_of(bent) != SharedReplay.course_of(sample) and SharedReplay.course_of(after) == SharedReplay.course_of(bent))
	var moved := bent.duplicate(true)
	moved.pieces[0].x += 0.5
	var turned := bent.duplicate(true)
	turned.directionArrow = {"x": 50.0, "y": 50.0, "rotation": 180.0} if not (bent.directionArrow is Dictionary) else {"x": bent.directionArrow.x, "y": bent.directionArrow.y, "rotation": bent.directionArrow.rotation + 180.0}
	check("a barrier moved, or the other way round, is another", SharedReplay.course_of(moved) != SharedReplay.course_of(bent) and SharedReplay.course_of(turned) != SharedReplay.course_of(bent))
	check("its setup", g.setup.punch == 7 and g.setup.name == "Quick one" and _apart(g.setup, CarSetup.for_class(r.setup, "club")).is_empty(), _apart(g.setup, CarSetup.for_class(r.setup, "club")))
	var about := SharedReplay.about(r, true)
	check("what the list says", about.track == "indoor" and about["class"] == "club" and absf(about.best - 3.8) < 0.31 and about.cars == 3, about)

	# Every outdoor track, and one of the layouts in reverse.
	var bad := []
	for t in TrackLoader.outdoor_tracks():
		var back := SharedReplay.track_of(Main._room_track(t))
		if back.error != "" or back.note != "" or Ghost.key_for(back.track, "club") != Ghost.key_for(t, "club") or SharedReplay.course_of(back.track) != SharedReplay.course_of(t):
			bad.append([t.name, back.error, back.note])
	check("every outdoor track", bad.is_empty(), bad)
	var courses := {}
	for t in TrackLoader.outdoor_tracks():
		courses[SharedReplay.course_of(t)] = true
	check("each a layout of its own", courses.size() == TrackLoader.outdoor_tracks().size(), courses.size())
	var old: Dictionary = Main._room_track(TrackLoader.outdoor_tracks()[0])
	old.outdoor.version = "000"
	check("a track that's changed: watched, and it says so", SharedReplay.track_of(old).error == "" and SharedReplay.track_of(old).note != "")
	old.outdoor.track = "../../secret"
	check("a track that isn't here", SharedReplay.track_of(old).error.contains("doesn't have"))

	# Ones that aren't what they say.
	var spoil := func(change: Callable) -> Dictionary:
		var s := sent.duplicate(true)
		change.call(s)
		return SharedReplay.clean(bytes_to_var(var_to_bytes(s)), "x", "Bad")
	var refused := {
		"not a replay": func(s) -> void: s.clear(),
		"a newer kind": func(s) -> void: s.shared = 2,
		"a class there isn't": func(s) -> void: s.speedClass = "rocket",
		"a petrol car indoors": func(s) -> void: s.speedClass = "tc5",
		"no cars": func(s) -> void: s.cars = [],
		"cars that aren't": func(s) -> void: s.cars[1] = 5,
		"frames that don't fit": func(s) -> void: s.frames.resize(s.frames.size() - 1),
		"a place that's not a number": func(s) -> void: s.frames[40] = NAN,
		"a place at infinity": func(s) -> void: s.frames[41] = INF,
		"a lap by nobody": func(s) -> void: s.events[0].car = 9,
		"laps out of order": func(s) -> void: s.events[0].t = 29.0,
		"no track": func(s) -> void: s.track = {"outdoor": "user://x.json"},
	}
	for what in refused:
		var x: Dictionary = spoil.call(refused[what])
		check("refused: " + what, x.error != "" and x.replay.is_empty(), x.error)
	var odd: Dictionary = spoil.call(func(s) -> void:
		s.setup = {"punch": 1e9, "rearRideHeight": "x", "front": 5, "motor": [], "name": 7, "extra": "y"}
		s.cars[0].livery = "custom:../../x"
		s.cars[1].name = "A\u202eB\nC" + "x".repeat(100)
		s.cars[1].you = true
		s.fine.rows[3] = NAN
		s.line = ["a", 1, 2, 3]
		s.what = 5
		s.id = "../../oops"
		s.more = "z")
	var o: Dictionary = odd.replay
	check("odd things in one that's all right are left out", odd.error == "" and o.cars[0].livery == "blaze" and o.cars[1].name.length() == 24 and o.cars[1].name.begins_with("ABC") and not o.cars[1].you
		and not o.has("fine") and not o.has("line") and o.what == "" and o.id == "shared-x" and not o.has("more"), [odd.error, o.get("cars")])
	check("a setup within what the sheet allows", o.setup.punch <= 100 and o.setup.front is Dictionary and o.setup.motor is String and not o.setup.has("extra"), o.setup)
	CarSetup.derive(o.setup)
	var one := {"id": "a", "created": 5.0, "owner": "Bad\n", "name": "N" + "x".repeat(99), "class": "f1", "track": "", "title": 5, "setup": {"pan": {"frontRide": 1e9}, "extra": 1}}
	var e := SharedReplay.setup_entry(one)
	check("a shared setup, tidied", e.owner == "Bad" and e.name.length() == 60 and e.title == "" and e.note == "" and e.setup.pan.frontRide <= 6.5 and not e.setup.has("extra") and e.setup.car == "f1", e)
	one["class"] = "rocket"
	check("one of a class there isn't has nothing to use", SharedReplay.setup_entry(one).setup.is_empty() and SharedReplay.setup_entry(5).is_empty() and SharedReplay.setup_entry({"id": 4}).is_empty())
	var same := []
	for cls: String in CarSetup.CLASSES:
		var b := CarSetup.baseline(cls)
		same.append_array(_apart(SharedReplay.setup_of(JSON.parse_string(JSON.stringify(SharedReplay.setup_of(b, cls))), cls), b))
	check("every class's setup comes back the same", same.is_empty(), same)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer("GCPF".to_ascii_buffer())
	for v in [2, 4096, 0xFFFFFFF0, 0, 0]:
		f.store_32(v)
	f.close()
	check("a file that says it's enormous", SharedReplay.read(path, "x", "").error != "")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string("<html>no</html> and some more of it")
	f.close()
	check("a file that's something else", SharedReplay.read(path, "x", "").error != "")
	DirAccess.remove_absolute(path)
	ended = true


func _shot(name: String) -> void:
	for i in 12:
		await process_frame
	if out != "":
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg("%s/%s.jpg" % [out, name], 0.9)


func _until(what: String, done: Callable, seconds := 25.0) -> void:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while not done.call() and Time.get_ticks_msec() < end:
		await process_frame
	check(what, done.call())


## Presses the button that says this (the first in sight).
func _press(text: String, of: Node) -> bool:
	for b in of.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and (b.text == text or b.tooltip_text.begins_with(text)):
			b.pressed.emit()
			return true
	check("there's a button '%s'" % text, false)
	return false


func _game(store: Dictionary) -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 40:
		await process_frame
	var menu = main.menu
	menu.welcome(2)
	for f in DirAccess.get_files_at("user://replays") if DirAccess.dir_exists_absolute("user://replays") else PackedStringArray():
		DirAccess.remove_absolute("user://replays/" + f)
	var cloud = menu.replay_cloud
	cloud.url = ""
	menu.go_replays()
	await process_frame
	check("hidden until there's somewhere to share", not menu._replays._shared.visible)
	cloud.url = store.url
	_store_url = store.url
	var be := func(who: String, name: String, boss := false) -> void:
		var c := FakeClient.new()
		c.uid = who
		c.username = name
		c.said = str(store.tokens.get(who, ""))
		c.boss = boss
		cloud.client = c
		main.client.username = name # (what the game calls you)
		menu.shared_replays.forget()
		menu.share_replay.refresh()
		menu.shared_setups.forget()
		menu.share_setup.refresh()
	await _setups(be)
	be.call("", "")
	var tracks := TrackLoader.outdoor_tracks()
	var mendip: Dictionary = tracks.filter(func(t) -> bool: return str(t.name).contains("Standard"))[0]
	var r := _replay(TrackLoader.load_file("res://tracks/sample.json")[0], Vector3(4, 0, 4))
	var line: Dictionary = mendip.start_line
	var r2 := _replay(mendip, Vector3(line.a[0], 0.3, line.a[1]), 6, "tc5")
	ReplayStore.save(r)
	ReplayStore.save(r2)
	main._set_menu(true, "home")
	menu.go_replays()
	await _shot("1-replays")
	_press("Share", menu._replays)
	check("the page to share it", menu.current_page() == "share_replay")
	check("signed out: it asks you to sign in", not menu.share_replay._send.visible and menu.share_replay._sign_in.visible)
	be.call("ann", "Ann")
	await _shot("2-share")
	menu.share_replay._setup.button_pressed = true
	_press("Share it", menu.share_replay)
	await _until("it's shared", func() -> bool: return menu.share_replay._status.text == "It's shared.")
	print("      ", menu.share_replay._status.text)
	await _shot("3-shared")
	# (the indoor one, straight: and the first again)
	for one in [r, r2]:
		menu.share_replay.show_replay(one.id)
		menu.share_replay._send.pressed.emit()
		var waiting := func() -> bool: return not menu.share_replay._sending
		await _until("an answer", waiting)
		print("      ", menu.share_replay._status.text)
	check("not twice", menu.share_replay._status.text.contains("already"), menu.share_replay._status.text)

	# Somebody else looks.
	be.call("bob", "Bob")
	main._set_menu(true, "home")
	menu.go_replays()
	_press("Shared replays", menu._replays)
	var page = menu.shared_replays
	var listed := func() -> bool: return page._found != null and not page._loading
	await _until("the list", listed)
	check("both are there, and not his to delete", page._found.size() == 2 and page._found.all(func(e) -> bool: return not e.mine and e.owner == "Ann"), page._found)
	await _shot("4-list")
	page._tracks.select(1)
	page._tracks.item_selected.emit(1)
	await _until("a list again", listed)
	check("only the indoor one", page._found.size() == 1 and page._found[0].track == "indoor", page._found)
	page._tracks.select(0)
	page._tracks.item_selected.emit(0)
	await _until("and all of them", listed)
	var outdoor: Dictionary = page._found.filter(func(e) -> bool: return e.track == "mendip")[0]
	page.request.emit("watch", outdoor)
	await _until("it plays", func() -> bool: return main._replaying(), 40.0)
	check("on its track", str(main.current_track.name) == str(mendip.name) and main.replay.cars[0].name == "Ann" and main.replay.by == "Ann" and main.speed_class != "", main.current_track.name)
	await _shot("5-watching")
	main._on_replay_request("traces", null)
	for i in 60:
		await process_frame
	check("with its traces", main._tracing())
	await _shot("6-traces")
	main._on_replay_request("traces", null)
	main.replay_bar._keep.button_pressed = true # (as a click does)
	main.replay_bar._keep.pressed.emit()
	check("saved, and it says where", main.toast_label.text.contains("Saved in Replays") and main.replay_bar._keep != null, main.toast_label.text)
	await _shot("12-saved")
	main._on_replay_request("close", null)
	check("back to the list", menu.current_page() == "shared_replays", menu.current_page())
	menu.back()
	menu._replays.refresh()
	var kept := ReplayStore.list().filter(func(e) -> bool: return e.kept)
	check("kept with his, and whose it is", kept.size() == 1 and kept[0].by == "Ann" and not ReplayStore.open(kept[0].id).is_empty(), kept)
	_press("Saved", menu._replays)
	check("let go again, and it says so", menu._replays._hint.text.begins_with("Not saved"), menu._replays._hint.text)
	await process_frame
	_press("Save", menu._replays)
	check("saved from the list, and it says where", menu._replays._hint.text.begins_with("Saved here"), menu._replays._hint.text)
	await _shot("7-kept")
	menu.go("shared_replays")
	page.request.emit("setup", outdoor)
	await _until("the setup's with his", func() -> bool: return page._status.text.begins_with("Saved as"))
	print("      ", page._status.text)
	check("under her name", menu._pages.setup.saved.any(func(s) -> bool: return s.name == "Ann, Quick one" and CarSetup.suits(s, "tc5")), menu._pages.setup.saved.map(func(s) -> String: return s.name))

	# His own replay there, with her lap beside his.
	menu.back()
	var his := _replay(mendip, Vector3(line.a[0], 0.3, line.a[1]), 1, "tc5")
	ReplayStore.save(his)
	main._open_replay(his.id)
	await _until("his own plays", func() -> bool: return main._replaying() and main.replay.id == his.id, 40.0)
	main._on_replay_request("seek", 12.0)
	main._on_replay_request("traces", null)
	var tr = main.traces
	var worked := func() -> bool: return not tr._a.is_empty() and tr._job < 0
	await _until("his traces", worked)
	var last: int = tr._other_pick.item_count - 1
	check("another player's lap is offered", tr._other_pick.get_item_metadata(last) == "more", tr._other_pick.get_item_text(last))
	tr._other_pick.select(last)
	tr._other_pick.item_selected.emit(last)
	await _until("her lap's listed", func() -> bool: return tr._found.get_child_count() == 1 and tr._said.text.begins_with("Their best"))
	await _shot("10-choose")
	tr._found.get_child(0).pressed.emit()
	await _until("it's fetched and picked", func() -> bool: return str(tr._against).begins_with("shared ") and worked.call())
	check("her lap's beside his", tr._other.replay.by == "Ann" and not tr._b.is_empty() and not tr._chooser.visible and tr._side_title.text.contains("Ann's lap") and tr._other_pick.get_item_text(tr._other_pick.selected).begins_with("Ann's lap"), tr._side_title.text)
	await _shot("11-against-hers")
	be.call("", "")
	tr._open_chooser()
	check("signed out, it says so", tr._said.text.begins_with("Sign in"))
	main._on_replay_request("traces", null)
	check("closing it lets them go", tr._shared.is_empty() and not tr._chooser.visible)
	main._on_replay_request("close", null)
	be.call("ann", "Ann")
	var alone: Dictionary = await cloud.like(his)
	check("she isn't offered her own", alone.error == "" and alone.replays.is_empty(), alone)
	be.call("bob", "Bob")
	menu.go("shared_replays")

	# Gone while he looked; an administrator; her own.
	be.call("boss", "Boss", true)
	menu.shared_replays.refresh()
	await _until("the administrator's list", listed)
	_press("Delete", page)
	_press("Really delete?", page)
	await _until("one's gone", func() -> bool: return listed.call() and page._found.size() == 1)
	be.call("ann", "Ann")
	await _until("her list", listed)
	check("the room she's used", page._used > 0.0 and page._room.text.contains("50 MB"), page._room.text)
	await _shot("8-hers")
	_press("Delete", page)
	_press("Really delete?", page)
	await _until("none left", func() -> bool: return listed.call() and page._found.is_empty())
	outdoor.id = "00000000-0000-0000-0000-000000000000"
	page.request.emit("watch", outdoor)
	await _until("one that's gone says so", func() -> bool: return page._status.text.contains("isn't shared any more"))
	cloud.url = "http://127.0.0.1:9"
	page.forget()
	await _until("no connection says so", func() -> bool: return page._status.text.contains("internet connection"))
	await _shot("9-offline")
	menu._pages.setup.saved = menu._pages.setup.saved.filter(func(s) -> bool: return not str(s.name).begins_with("Ann,"))
	menu._pages.setup._store_saved()
	await _reports(be)
	ended = true


## Sharing a setup from the pause menu and the sheet, and using somebody else's.
func _setups(be: Callable) -> void:
	var menu = main.menu
	var sheet = menu._pages.setup
	var page = menu.shared_setups
	var share = menu.share_setup
	var listed := func() -> bool: return page._found != null and not page._loading
	be.call("ann", "Ann")
	var mendip: Dictionary = TrackLoader.outdoor_tracks().filter(func(t) -> bool: return str(t.name).contains("Standard"))[0]
	main._start_session({"track": mendip, "mode": "open", "minutes": 5, "speed_class": "club"}, false)
	main._set_menu(true, "pause")
	var mine := CarSetup.baseline("club")
	mine.name = "Mendip dry"
	mine.punch = 9
	mine.front.camber = -2.5
	main._on_menu_action("setup", mine)
	menu.refresh(main._menu_state())
	await _shot("s1-pause")
	_press("Share setup…", menu._pages.pause)
	check("setups: its page, with its name and the track", menu.current_page() == "share_setup" and share._name.text == "Mendip dry" and share._track.get_selected_metadata()[0] == "mendip" and share._about.text.contains("2 settings"), [share._name.text, share._about.text])
	share._note.text = "For a dry day, medium grip"
	_press("Share it", share)
	await _until("setups: it's shared", func() -> bool: return share._status.text == "It's shared.")
	print("      ", share._status.text)
	await _shot("s2-shared")
	menu.back()
	check("setups: Back is the pause menu", menu.current_page() == "pause")
	_press("Setup Sheet…", menu._pages.pause)
	await _shot("s3-sheet")
	_press("Share…", sheet)
	share._name.text = "From the sheet"
	_press("Share it", share)
	await _until("setups: and one from the sheet", func() -> bool: return share._status.text == "It's shared.")
	_press("See shared setups", share)
	await _until("setups: the list", listed)
	check("setups: both hers", page._found.size() == 2 and page._found.all(func(e) -> bool: return e.mine and e["class"] == "club"), page._found)
	menu.back()
	check("setups: Back is the sheet", menu.current_page() == "setup")

	# Somebody else uses one.
	be.call("bob", "Bob")
	sheet.saved = []
	var his := CarSetup.baseline("club")
	his.name = "His"
	his.punch = 4
	main._on_menu_action("setup", his)
	menu.refresh(main._menu_state())
	_press("Shared Setups…", sheet)
	await _until("setups: his list", listed)
	check("setups: hers, and not his to delete", page._found.size() == 2 and page._found.all(func(e) -> bool: return not e.mine and e.owner == "Ann"), page._found)
	await _shot("s4-list")
	_press("Save", page)
	check("setups: kept, and his car's as it was", sheet.saved.size() == 1 and sheet.saved[0].name.begins_with("Ann, ") and main.setup.punch == 4 and page._status.text.begins_with("Saved as"), page._status.text)
	_press("Use it", page)
	check("setups: it asks before losing his changes", main.setup.punch == 4 and page._status.text.contains("haven't saved"), page._status.text)
	await _shot("s5-asks")
	_press("Lose my changes?", page)
	check("setups: then it's on his car, and on the sheet", main.setup.punch == 9 and main.setup.front.camber == -2.5 and menu.current_page() == "setup" and sheet._name.text.begins_with("Ann, "), [main.setup.punch, menu.current_page()])
	await _shot("s6-used")
	check("setups: kept already, so nothing to lose", sheet.unsaved("club") == (sheet._name.text != "Ann, From the sheet") or not sheet.unsaved("club"))
	page._classes.select(0)
	menu.back()
	_press("Shared Setups…", menu._pages.pause)
	await _until("setups: from the pause menu", listed)
	page.forget()
	page._classes.select(3)
	page._classes.item_selected.emit(3)
	await _until("setups: another class's", func() -> bool: return listed.call() and page._found.is_empty())
	# From the main menu: every class, then only a track's.
	main._set_menu(true, "home")
	await _shot("s9-home")
	_press("SHARED SETUPS", menu._pages.home)
	await _until("setups: from the main menu", func() -> bool: return listed.call() and page._found.size() == 2 and page._classes.selected == 0)
	await _shot("s10-from-home")
	for i in page._tracks.item_count:
		if page._tracks.get_item_metadata(i) in ["adur", "mendip"]:
			page._tracks.select(i)
			page._tracks.item_selected.emit(i)
			var many := 2 if page._tracks.get_item_metadata(i) == "mendip" else 0
			await _until("setups: a track's (%s)" % page._tracks.get_item_text(i), func() -> bool: return listed.call() and page._found.size() == many)
	sheet.saved = []
	_press("Save", page)
	check("setups: saved from there", sheet.saved.size() == 1 and page._status.text.contains("in Load on the Novice setup sheet") and menu.current_page() == "shared_setups", page._status.text)
	menu.back()
	check("setups: Back is the main menu", menu.current_page() == "home")
	menu._go_shared_setups("")
	be.call("", "")
	await _shot("s7-signed-out")
	check("setups: signed out, it says so", page._status.text.begins_with("Sign in") and page._sign_in.visible)
	be.call("ann", "Ann")
	page._classes.select(0)
	page.forget()
	await _until("setups: hers again", func() -> bool: return listed.call() and page._found.size() == 2)
	for left in [1, 0]:
		_press("Delete", page)
		_press("Really delete?", page)
		await _until("setups: deleted", func() -> bool: return listed.call() and page._found.size() == left)
	sheet.saved = []
	sheet._store_saved()
	for c in ["club"]:
		main._on_menu_action("setup", CarSetup.baseline(c))
	main._on_menu_action("main_menu", null)
	await _shot("s8-main-menu")


func _run() -> void:
	var store := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--store="):
			store = a.trim_prefix("--store=")
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(out)
	if store == "":
		_format()
	elif not str(ProjectSettings.get_setting("application/config/name")).contains("dev"):
		check("run this with a test config/name", false)
	else:
		await _game(JSON.parse_string(FileAccess.get_file_as_string(store)))
	check("it got to the end", ended)
	print("%d failures" % failures)
	if main != null:
		main.queue_free()
		await process_frame
	quit(1 if failures > 0 else 0)


## Test mode's reports go to the store, and only an administrator can read them.
func _reports(be: Callable) -> void:
	var url: String = main.menu.replay_cloud.url
	main.menu.replay_cloud.url = _store_url
	main.menu._go_single(true)
	main.menu._go_tester("club")
	main.tester.set_value("mass", 1.5)
	main.tester.notes.tc = "Lazy, but steady"
	be.call("", "")
	await main._tester_send()
	check("a report needs signing in, and says so", main.menu.tester._status.text.begins_with("Not sent. Sign in"), main.menu.tester._status.text)
	be.call("ann", "Ann")
	await main._tester_send()
	check("then it's sent", main.menu.tester._status.text.begins_with("Sent"), main.menu.tester._status.text)
	var refused: Dictionary = await main.menu.replay_cloud._ask(HTTPClient.METHOD_GET, "/reports")
	be.call("boss", "Boss", true)
	var got: Dictionary = await main.menu.replay_cloud._ask(HTTPClient.METHOD_GET, "/reports")
	var all: Array = JSON.parse_string(got.body.get_string_from_utf8()).reports
	check("she can't read them, but an administrator can", refused.error != "" and all.size() == 1 and all[0].owner == "Ann" and all[0].notes == "Lazy, but steady"
		and all[0].moved[0].value == 1.5 and all[0].moved[0].standard == 1.3, all)
	main.tester.values.tc = {}
	main.tester.notes.tc = ""
	main.menu.open("home")
	main.menu.replay_cloud.url = url

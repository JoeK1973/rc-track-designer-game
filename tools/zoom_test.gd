## Checks zooming the view (view_zoom.gd): it runs the game. In a window, with a
## test config/name; a folder after --shots= gets pictures.
##   godot --path . --xr-mode off --resolution 1280x800 --script res://tools/zoom_test.gd -- --desktop --no-update
## and again with --designer, for the track designer.
extends SceneTree

const ViewZoom = preload("res://scripts/view_zoom.gd")

var failures := 0
var main
var shots := ""


func check(what: String, ok: bool) -> void:
	print("  ok  " if ok else "FAIL  ", what)
	failures += 0 if ok else 1


func _init() -> void:
	_run.call_deferred()


func _key(code: int, physical: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = physical
		e.pressed = down
		root.push_input(e)


func _wheel(button: int) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.position = Vector2(root.size) / 2.0
		e.global_position = e.position
		e.pressed = down
		root.push_input(e)


func _settle(name := "") -> void:
	for i in 50:
		await process_frame
	if name != "" and shots != "":
		root.get_texture().get_image().save_png("%s/zoom-%s.png" % [shots, name])


## The track designer: the same keys and the wheel, and everything still goes where the mouse is.
func _designer() -> void:
	main._set_menu(true, "home")
	main._open_designer()
	for i in 10:
		await process_frame
	var d = main.designer
	var raw = JSON.parse_string(FileAccess.get_file_as_string("res://tracks/sample.json"))
	var data: Dictionary = raw[0] if raw is Array else raw
	d.load_design(data.tracks[0] if data.has("tracks") else data, "", "", "Somebody", true)
	await _settle("designer-0")
	var c = d.canvas
	var fits: float = c._ppm
	var at: Vector2 = c.size * Vector2(0.3, 0.4)
	for i in 8: # (till neither side of it all fits)
		_mouse(c, MOUSE_BUTTON_WHEEL_UP, at)
	var under: Vector2 = c.px_to_m(at)
	_mouse(c, MOUSE_BUTTON_WHEEL_UP, at)
	_mouse(c, MOUSE_BUTTON_WHEEL_DOWN, at)
	_mouse(c, MOUSE_BUTTON_WHEEL_UP, at)
	check("designer: the wheel zooms in on what's under the mouse", c._ppm > fits * 3.0 and c.px_to_m(at).distance_to(under) < 0.02)
	for i in 6:
		_mouse(c, MOUSE_BUTTON_WHEEL_DOWN, at)
	_key(KEY_EQUAL, KEY_EQUAL)
	_key(KEY_PLUS, KEY_KP_ADD)
	check("designer: = and keypad + too", c._ppm > fits * 1.7)
	await _settle("designer-in")
	check("designer: a piece can still be picked", c.piece_at(c.m_to_px(d.model.path(d.model.pieces[0])[0].lerp(d.model.path(d.model.pieces[0])[-1], 0.5))) != null)
	c.zoom(2.0)
	var middle: Vector2 = c.px_to_m(c.size / 2.0)
	_mouse(c, MOUSE_BUTTON_MIDDLE, c.size / 2.0, true)
	var move := InputEventMouseMotion.new()
	move.position = c.size / 2.0 + Vector2(-60, 0)
	c._gui_input(move)
	c._fit()
	_mouse(c, MOUSE_BUTTON_MIDDLE, move.position, false)
	check("designer: dragging with the middle button moves it", absf(c.px_to_m(c.size / 2.0).x - middle.x - 60.0 / c._ppm) < 0.02)
	for i in 40:
		_mouse(c, MOUSE_BUTTON_WHEEL_UP, Vector2(2, 2))
	var corner: Vector2 = c.m_to_px(Vector2.ZERO)
	check("designer: not past the track's corner, or closer than it should go", corner.x <= c.MARGIN.left + 0.1 and corner.y <= c.MARGIN.top + 0.1 and is_equal_approx(c._zoom, c.MOST_ZOOM))
	check("designer: nothing's dropped behind the panels", c.px_to_pct(Vector2(c.size.x + 30, 50)) == null and c.px_to_pct(c.size / 2.0) != null)
	for i in 30:
		_key(KEY_MINUS, KEY_MINUS)
	check("designer: - goes back to all of it", c._zoom == 1.0 and is_equal_approx(c._ppm, fits))
	c.zoom(2.0)
	d._name.grab_focus()
	_key(KEY_MINUS, KEY_MINUS)
	check("designer: not while typing its name", is_equal_approx(c._zoom, 2.0))


func _mouse(c: Control, button: int, at: Vector2, down := true) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = at
	e.pressed = down
	c._gui_input(e)


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	check("in then out comes back to normal", is_equal_approx(ViewZoom.times(3) * ViewZoom.times(-3), 1.0) and is_equal_approx(ViewZoom.fov(65.0, 1.0), 65.0))
	check("never wider than it should be", ViewZoom.fov(80.0, 0.3) <= ViewZoom.WIDEST and ViewZoom.limit(99) == ViewZoom.IN and ViewZoom.limit(-99) == ViewZoom.OUT)
	check("from above: the whole track is centred, and close in it follows the car, not past the edge",
		ViewZoom.middle(2.0, 20.0, 12.0) == 10.0 and ViewZoom.middle(9.0, 20.0, 4.0) == 9.0 and ViewZoom.middle(0.0, 20.0, 4.0) == 3.25)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 120:
		await process_frame
	main.settings.zoom = {}
	main.help_shown = false
	main._start_session({"track": main.tracks[main.track_index], "mode": "open", "minutes": 5, "speed_class": "club"}, false)
	main._set_menu(false)
	for view: String in main.DESKTOP_CAMERAS if not OS.get_cmdline_user_args().has("--designer") else []:
		main.camera_mode = view
		main.cam_initialised = false
		await _settle(view + "-0")
		var was: float = main.desk_cam.fov
		var high: float = main.desk_cam.position.y
		_key(KEY_EQUAL, KEY_EQUAL)
		_key(KEY_PLUS, KEY_KP_ADD)
		_wheel(MOUSE_BUTTON_WHEEL_UP)
		check("%s: =, keypad + and the wheel each zoom in" % view, main.settings.zoom.get(view, 0) == 3)
		for i in 4:
			_wheel(MOUSE_BUTTON_WHEEL_UP)
		await _settle(view + "-in")
		check("%s: things are bigger" % view, main.desk_cam.position.y < high * 0.6 if view == "top" else main.desk_cam.fov < was * 0.65)
		_key(KEY_MINUS, KEY_MINUS)
		_key(KEY_MINUS, KEY_KP_SUBTRACT)
		for i in 5:
			_wheel(MOUSE_BUTTON_WHEEL_DOWN)
		await _settle()
		check("%s: - and the wheel back put it as it was" % view, main.settings.zoom[view] == 0 and
			(absf(main.desk_cam.position.y - high) < 0.05 if view == "top" else absf(main.desk_cam.fov - was) < 1.0))
		for i in 9:
			_key(KEY_MINUS, KEY_MINUS)
		await _settle(view + "-out")
		check("%s: out as far as it goes" % view, main.settings.zoom[view] == ViewZoom.OUT and main.desk_cam.fov <= ViewZoom.WIDEST + 0.01)
	if OS.get_cmdline_user_args().has("--designer"):
		await _designer()
		print("%d failures" % failures)
		quit(1 if failures else 0)
		return
	main.settings.zoom.chase = 4
	main._set_menu(true, "pause")
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	_key(KEY_EQUAL, KEY_EQUAL)
	check("not with the menu open", main.settings.zoom[main.camera_mode] == ViewZoom.OUT)
	var saved = JSON.parse_string(FileAccess.get_file_as_string(main.SETTINGS_PATH))
	check("and it's saved", saved is Dictionary and saved.get("zoom", {}).get("chase") == 4.0)
	main._set_menu(false)
	main.settings.keys.reset[1] = KEY_EQUAL
	_key(KEY_EQUAL, KEY_EQUAL)
	check("a key chosen for something else does that", main.settings.zoom[main.camera_mode] == ViewZoom.OUT)
	print("%d failures" % failures)
	quit(1 if failures else 0)

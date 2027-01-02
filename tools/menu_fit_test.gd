## Every page of the menu, the pop-ups and the full-screen editors in short
## windows and an ordinary one: are all the buttons inside the window, and does
## the mouse find each where it's drawn? With --pictures it saves what it saw.
##   godot --headless --xr-mode off --path . --script res://tools/menu_fit_test.gd -- --desktop --no-update
##   godot --xr-mode off --path . --script res://tools/menu_fit_test.gd -- --desktop --no-update --pictures=C:/somewhere
## --size=1280x720 and --part=pages (or rooms, or editors) do those only, so that several can run at once (give
## each its own APPDATA, or they'd share their settings).
## (Runs the game itself: give config/name a name with "dev" in it first.)
extends SceneTree

const RoomConnection = preload("res://scripts/online/room_connection.gd")
const SIZES := [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1024, 600), Vector2i(1600, 900)]

var failed := 0
var pictures := ""
var only := ""
var part := ""
var main
var menu


class FakeConn extends RoomConnection:
	func send_control(_message: Dictionary, _to := "") -> void:
		pass

	func send_state(_packet: PackedByteArray) -> void:
		pass


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _frames(n := 4) -> void:
	for i in n:
		await process_frame


func _buttons(of: Node, into: Array) -> Array:
	for c in of.get_children(true):
		if c is Window or c is CanvasItem and not c.visible:
			continue
		if c is BaseButton:
			into.append(c)
		_buttons(c, into)
	return into


## In a scrolling list (it can be scrolled to), if it's out of sight there now.
func _scrolled_away(b: Control) -> bool:
	var middle := b.get_global_rect().get_center()
	var p := b.get_parent()
	while p != null:
		if p is ScrollContainer and not p.get_global_rect().has_point(middle):
			return true
		p = p.get_parent()
	return false


func _point(at: Vector2, press := 0) -> void:
	var e: InputEventMouse = InputEventMouseMotion.new() if press == 0 else InputEventMouseButton.new()
	if press != 0:
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = press == 1
	e.position = at
	e.global_position = at
	root.push_input(e, true)


func _name_of(b: BaseButton) -> String:
	return b.text if b is Button and b.text != "" else (b.tooltip_text if b.tooltip_text != "" else str(b.name))


func _look(what: String, on: Control) -> void:
	await _frames()
	var window := Rect2(Vector2.ZERO, root.size).grow(0.5)
	var bad := []
	var seen := 0
	for b: BaseButton in _buttons(on, []):
		if not b.is_visible_in_tree() or _scrolled_away(b):
			continue
		seen += 1
		var r := b.get_global_rect()
		if on == main.designer and main.designer._settings.visible and b.text.contains("Picking list"):
			continue # below the window while the settings are open, at any size up to 1104 high
		if not window.encloses(r):
			bad.append("%s is outside (%s)" % [_name_of(b), r])
			continue
		if menu._welcome.visible and not menu._welcome.is_ancestor_of(b):
			continue # behind the pop-up
		_point(r.get_center())
		var under := root.gui_get_hovered_control()
		if under != b and (under == null or not b.is_ancestor_of(under)):
			bad.append("%s isn't under the mouse (%s is)" % [_name_of(b), under])
	_check(bad.is_empty() and seen > 0, "%dx%d %s: %d buttons" % [root.size.x, root.size.y, what, seen])
	if not on is PanelContainer:
		print("        needs ", on.get_children().map(func(c) -> Vector2: return c.get_combined_minimum_size() if c is Control else Vector2.ZERO), ", has ", on.size, " x ", on.scale.x)
	if on == menu: # (a page wider than its panel runs out of the side of it)
		for page in menu._pages:
			var c: Control = menu._pages[page]
			if c.is_visible_in_tree() and page != "home":
				if root.size.x >= 1200 and not main.in_vr:
					_check(menu.size.x >= menu.ROOMY.x - 1.0 and menu.size.y >= menu.SIZE.y and main.menu_centre.scale.x <= 1.0, "        the panel's its roomy size, drawn no bigger (%d x %d at %.2f)" % [menu.size.x, menu.size.y, main.menu_centre.scale.x])
				var room: float = c.get_parent().size.x
				_check(c.size.x <= room + 0.5 and c.get_combined_minimum_size().x <= room + 0.5, "        and inside its panel (%d of %d)" % [c.get_combined_minimum_size().x, room])
	for line in bad:
		print("        ", line)
	if pictures != "":
		await _frames(10)
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png("%s/%d_%s.png" % [pictures, root.size.y, what.replace(" ", "_").to_lower()])


func _page(page: String, what := "") -> void:
	main._set_menu(true, page)
	await _look(what if what != "" else page, menu)


func _run() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).contains("dev"):
		_check(false, "run this with a test config/name")
		quit(1)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pictures="):
			pictures = a.trim_prefix("--pictures=")
			DirAccess.make_dir_recursive_absolute(pictures)
		if a.begins_with("--size="):
			only = a.trim_prefix("--size=")
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(30)
	menu = main.menu
	root.mode = Window.MODE_WINDOWED
	for size: Vector2i in SIZES:
		if only != "" and only != "%dx%d" % [size.x, size.y]:
			continue
		root.size = size
		await _frames(6)
		_check(root.size == size, "the window is %dx%d" % [size.x, size.y])
		if part in ["", "pages"]:
			await _pages()
			await _drop_down()
			await _headset()
		if part in ["", "rooms"]:
			await _rooms()
		if part in ["", "editors"]:
			await _editors()
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)


func _pages() -> void:
	main._set_menu(true, "home")
	menu.welcome(0)
	await _look("pop-up transmitter", menu)
	menu.welcome(1)
	await _look("pop-up tutorial", menu)
	menu.welcome(2)
	await _page("home")
	# A real click, not just pointing.
	var at: Vector2 = menu._tutorial_button.get_global_rect().get_center()
	for press in [0, 1, 2]:
		_point(at, press)
		await _frames(2)
	_check(menu.current_page() == "tutorial", "a click on Tutorial opens it")
	await _look("tutorial", menu)
	menu._tutorial._start_chosen()
	await _look("tutorial step", menu)
	menu._tutorial._leave.pressed.emit()
	main._set_menu(true, "home")
	menu._go_single()
	await _look("single", menu)
	for i in range(1, 4):
		menu._single.go_tab(i)
		await _look("single tab %d" % (i + 1), menu)
	main._set_menu(true, "home")
	menu._go_setup("club")
	await _look("setup", menu)
	menu._pages.setup._show_help = true
	menu._pages.setup._refresh_info()
	await _look("setup help", menu)
	menu._pages.setup._show_help = false
	for i in menu._options.TABS.size():
		main._set_menu(true, "options")
		menu._options.show_tab(i)
		await _look("options %d" % (i + 1), menu)
	for page in ["signin", "pause", "session_results", "multi", "layouts", "public_layouts", "results", "leaderboard", "lap_times", "replays", "shared_replays", "share_replay", "shared_setups", "share_setup", "tester"]:
		await _page(page)
	# Test mode: each of its tabs, and its settings for each car.
	main._set_menu(true, "home")
	menu._go_single(true)
	for i in 4:
		menu._single.go_tab(i)
		await _look("test mode tab %d" % (i + 1), menu)
	var t = menu.tester.tester
	for i in menu.tester.CarFeel.CARS.size():
		menu.tester._car.select(i)
		menu.tester._car.item_selected.emit(i)
		_check(t.car == menu.tester.CarFeel.CARS[i], "the drop-down picks the %s" % menu.tester._car.text)
		await _page("tester", "test mode %d" % (i + 1))
	menu.tester._car.item_selected.emit(0)
	main._set_menu(true, "home")
	menu._start_setup(0)
	await _look("wizard", menu)
	menu._back_to_controls()
	menu._show_page("test")
	await _look("test", menu)
	main._set_menu(true, "home")


## A drop-down list opens under its button, wherever that's drawn. (Its shadow
## starts 12 px up and to the left.)
func _drop_down() -> void:
	main._set_menu(true, "options")
	menu._options.show_tab(0)
	await _frames()
	var b: OptionButton = menu._options._colour
	b.show_popup()
	await _frames()
	var list := b.get_popup()
	var r := b.get_global_rect()
	var at := Vector2(list.position - (Vector2i.ZERO if list.is_embedded() else root.position))
	_check(absf(at.x - r.position.x) < 15.0 and absf(at.y - r.end.y) < 15.0, "a drop-down list opens under its button (%s, %s)" % [at, r])
	list.hide()


## The headset's flat screen is its own size, whatever the window's (see vr_menu_test.gd).
func _headset() -> void:
	main.in_vr = true
	main._set_menu(true, "home")
	await _frames()
	_check(main.vr_viewport.size == main.FLAT_SIZE and menu.get_viewport() == main.vr_viewport and menu.get_global_transform().get_scale().is_equal_approx(Vector2.ONE)
		and Rect2(Vector2.ZERO, main.FLAT_SIZE).encloses(menu.get_global_rect()), "in the headset the menu is full size")
	main.in_vr = false # (as _apply_vr does it)
	main._host_menu()
	main._set_menu(true, "home")
	await _look("back on the monitor", menu)
	# Resized while it's open.
	var was := root.size
	for s: Vector2i in [Vector2i(1100, 640), Vector2i(1900, 1000), was]:
		root.size = s
		await _look("resized", menu)
	_check(menu.get_global_transform().get_scale().is_equal_approx(Vector2.ONE * minf(1.0, was.y / menu.SIZE.y)), "and shrunk only when it has to be")


## A room and a race meeting, with nobody in them.
func _rooms() -> void:
	var conn := FakeConn.new()
	conn.role = "host"
	conn.self_id = "h"
	conn.host_id = "h"
	conn.code = "ABC123"
	root.add_child(conn)
	main._enter_room(conn, "You", main.tracks[0])
	var online = main.online
	online.self_id = "h"
	online.players = {}
	for i in 6:
		var id: String = "h" if i == 0 else "p%d" % i
		online.players[id] = {"id": id, "name": "Driver %d" % i, "livery": "blaze", "index": i, "ready": i != 3, "out": false, "at": 0}
	online.changed.emit()
	await _page("multi", "room")
	await _page("pause", "pause in a room")
	online.create_event({})
	main._set_menu(true, "home")
	menu._on_multi_request("event", null)
	for i in menu._event.TABS.size():
		menu._event.show_tab(i)
		await _look("race meeting %d" % (i + 1), menu)
	main._leave_room()
	await _frames()
	main._set_menu(true, "home")


func _editors() -> void:
	main._open_designer()
	await _look("designer", main.designer)
	main.designer._settings.visible = true
	main.designer._refresh_all()
	await _look("designer settings", main.designer)
	main.designer._settings.visible = false
	await _look("designer settings shut", main.designer)
	main.designer._settings.visible = true
	main._on_designer_request("close", null)
	main._open_layout_editor({"track": main.outdoor_tracks.filter(func(t) -> bool: return str(t.outdoor).contains("/cmcc/"))[0], "mine": false})
	await _frames(20)
	await _look("layout editor", main.layout_editor)
	main._on_layout_request("close", "")
	main._set_menu(true, "home")
	main._open_livery_viewer()
	await _frames(20)
	await _look("livery viewer", main.livery_viewer)
	# The car with the longest name.
	main.livery_viewer.car = "tour5"
	main.livery_viewer._car.set_car("tour5")
	main.livery_viewer._show_shells()
	await _look("livery viewer, 1:5 4WD Touring", main.livery_viewer)
	main.livery_viewer.closed.emit()
	await _frames()
	# The ones still there (hidden) go on fitting the window once another's closed.
	var was := root.size
	for s: Vector2i in [Vector2i(900, 500), was]:
		root.size = s
		await _frames()
		for screen: Control in [main.designer, main.layout_editor]:
			var k := minf(1.0, minf(s.x / screen.LEAST.x, s.y / screen.LEAST.y))
			_check(is_equal_approx(screen.scale.x, k) and (screen.size * k).is_equal_approx(Vector2(s)), "the %s fits again at %dx%d (%.3f)" % ["designer" if screen == main.designer else "layout editor", s.x, s.y, screen.scale.x])

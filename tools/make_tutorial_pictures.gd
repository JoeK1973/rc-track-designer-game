## Takes the tutorial's pictures (assets/tutorial/) from the game itself. Run it
## again when a page's look changes, then look at what it made:
##   godot --path . --xr-mode off --resolution 1600x900 --script res://tools/make_tutorial_pictures.gd -- --desktop --no-update --liveries-dir=<an empty folder>
## (Give config/name a test name first, and be signed out: it uses made-up rooms
## and layouts, never the live database.)
extends SceneTree

const Ai = preload("res://scripts/ai_driver.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const RoomConnection = preload("res://scripts/online/room_connection.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const DIR := "res://assets/tutorial"
const SHAPE := 776.0 / 360.0 # as the page shows them
const WIDE := 1000 # the widest one's kept

var main
var menu


class FakeConn extends RoomConnection:
	func send_control(_message: Dictionary, _to := "") -> void:
		pass

	func send_state(_packet: PackedByteArray) -> void:
		pass


class SignedIn:
	var uid := "x"
	func is_signed_in() -> bool:
		return true


func _init() -> void:
	_run.call_deferred()


func _frames(n := 12) -> void:
	for i in n:
		await process_frame


func _shot(settle := 12) -> Image:
	await _frames(settle)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


func _save(img: Image, file: String) -> void:
	if img.get_width() > WIDE:
		img.resize(WIDE, roundi(WIDE / SHAPE), Image.INTERPOLATE_LANCZOS)
	img.save_jpg("%s/%s.jpg" % [DIR, file], 0.88)
	print(file, " ", img.get_size())


## The part of the window from (x, y), this wide.
func _part(img: Image, x: float, y: float, wide: float) -> Image:
	return img.get_region(Rect2i(roundi(x), roundi(y), roundi(wide), roundi(wide / SHAPE)))


## The menu's panel, from this far down it.
func _panel(file: String, down := 0.0) -> void:
	var img := await _shot()
	var r: Rect2 = menu.get_global_rect()
	_save(_part(img, r.position.x, r.position.y + minf(down, r.size.y - r.size.x / SHAPE), r.size.x), file)


## Four of them in one, named.
func _four(images: Array, names: Array, file: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 120
	root.add_child(layer)
	var back := ColorRect.new()
	back.color = Color(0.04, 0.045, 0.06)
	back.size = root.size
	layer.add_child(back)
	var each := Vector2(498, 498 / SHAPE)
	for i in 4:
		var t := TextureRect.new()
		t.texture = ImageTexture.create_from_image(images[i])
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.position = Vector2((i % 2) * (each.x + 4), (i / 2) * (each.y + 4))
		t.size = each
		t.clip_contents = true
		layer.add_child(t)
		var l := Label.new()
		l.text = names[i]
		l.add_theme_font_override("font", UiStyle.FONT_BOLD)
		l.add_theme_font_size_override("font_size", 24)
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.position = t.position + Vector2(14, 8)
		layer.add_child(l)
	var img := await _shot()
	_save(_part(img, 0, 0, each.x * 2 + 4), file)
	layer.queue_free()


func _track(folder: String) -> Dictionary:
	return main.outdoor_tracks.filter(func(t) -> bool: return str(t.outdoor).contains("/%s/" % folder))[0]


func _race(track: Dictionary, cls := "club") -> void:
	main._start_session({"track": track, "mode": "race", "minutes": 5, "speed_class": cls, "ai": 4, "skill": "medium", "race_laps": 5}, false)
	await _frames(5)
	var top: float = CarPhysics.SPEED_CLASSES[cls].maxSpeed * main.derived.of(CarPhysics.car_of(cls)).maxSpeedFactor * 0.92
	main.autopilot_driver = Ai.AiDriver.new(main.ai_line, Ai.SKILLS.medium, 0.6, top, CarSetup.CARS[CarPhysics.car_of(cls)])
	main.countdown = 0.0
	for d in main.ai_cars:
		d.tag.text = "" # (their names can fill the picture)


func _drive(seconds: float) -> void:
	var until: float = main.sim_time + seconds
	while main.sim_time < until:
		await process_frame


func _view(mode: String) -> void:
	main.camera_mode = mode
	main.cam_initialised = false


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(40)
	menu = main.menu
	menu.welcome(2)
	main.help_shown = false
	main.settings.show_fps = false
	var only := OS.get_environment("ONLY") # ("driving", "menus", "making" or "online": just those)
	for part: Array in [["driving", _driving], ["menus", _menus], ["making", _making], ["online", _online]]:
		if only in ["", part[0]]:
			await part[1].call()
	quit() # (at once: there's no real room to leave)


func _driving() -> void:
	main.settings.line_on = false
	await _race(_track("cmcc"))
	_view("chase")
	await _drive(3.2)
	_save(_part(await _shot(1), 290, 226, 1000), "driving_1")
	var views := []
	for v in ["rostrum", "chase", "onboard", "top"]:
		_view(v)
		await _drive(0.6)
		views.append(_part(await _shot(1), 200, 180, 1200))
	await _four(views, ["Rostrum", "Chase", "Onboard", "Top"], "driving_2")
	_view("chase")
	main.settings.line_on = true
	await _drive(4.0)
	_save(_part(await _shot(1), 290, 226, 1000), "driving_4")
	main.settings.line_on = false
	# Some to watch back, and laps for the list.
	await _drive(48.0)
	main._watch_replay("pause")
	await _frames(20)
	main._on_menu_action("replay_control", ["seek", 12.0])
	_save(_part(await _shot(30), 0, 900 - 1600 / SHAPE, 1600), "replays_1")
	main._stop_replay()
	await _frames()
	# Stuck in the barriers.
	main.autopilot_driver = null
	main._start_session({"track": main.tracks[0], "mode": "open", "minutes": 5, "speed_class": "club"}, false)
	main.countdown = 0.0
	_view("chase")
	main.autopilot = true
	await _drive(3.5)
	main.car = main._new_car(main.car.x, main.car.y, main.car.heading + 1.1) # (nose to the wall)
	await _drive(1.5)
	main.autopilot = false
	_view("chase")
	await _drive(1.0)
	_save(_part(await _shot(1), 290, 330, 1000), "driving_3")


func _menus() -> void:
	main._on_menu_action("main_menu", null)
	menu._go_single()
	await _panel("single_2", 300)
	menu._single._toggle_browser()
	await _panel("single_1", 410)
	menu._single._toggle_browser()
	menu.open("home")
	menu._go_setup("club")
	var sheet = menu._pages.setup
	for s in sheet.data.sections:
		for f in s.fields:
			if f.key == "camber":
				sheet._step(f, "front", 1)
	await _panel("setup_1", 120)
	sheet._show_help = true
	sheet._refresh_info()
	await _panel("setup_2", 410)
	sheet._show_help = false
	menu.open("home")
	menu._go_lap_times()
	await _panel("replays_2", 0)
	menu.open("home")
	menu.go("options")
	menu._options.show_tab(0)
	await _frames()
	menu._options._pages[0].scroll_vertical = 215
	await _panel("graphics_1", 130)
	menu._options._pages[0].scroll_vertical = 1130
	await _panel("graphics_2", 200)
	# Public Layouts, with layouts nobody made.
	menu.open("home")
	var found := []
	var tracks := ["cmcc", "snetterton", "mendip"]
	for i in tracks.size():
		found.append(OutdoorLayout.clean({"track": tracks[i], "name": ["Club night", "Summer series", "Short and twisty"][i], "barriers": OutdoorLayout.standard(tracks[i])}).merged(
			{"id": "x%d" % i, "owner": ["Sam", "Priya", "Alex"][i], "public": true}))
	var client = menu._public_layouts.client
	menu._public_layouts.client = SignedIn.new()
	menu._public_layouts._found = found
	menu.go("public_layouts")
	menu._public_layouts._found = found
	menu._public_layouts._loading = false
	menu._public_layouts._fill()
	await _panel("layouts_2", 130)
	menu._public_layouts._found = null
	menu._public_layouts.client = client
	menu.open("home")


func _making() -> void:
	main._open_designer()
	await _frames()
	var d = main.designer
	var raw = JSON.parse_string(FileAccess.get_file_as_string("res://tracks/sample.json"))
	var data: Dictionary = raw[0] if raw is Array else raw
	if data.has("tracks"):
		data = data.tracks[0]
	d.load_design(data, "", "", "", true)
	var first: Dictionary = d.model.pieces[0]
	d.canvas.set_selection([first.instanceId], first.instanceId)
	d._validate.button_pressed = false # (the sample's made with gaps)
	d._refresh_all()
	_save(_part(await _shot(), 0, 60, 1600), "designer_1")
	d._settings.visible = true
	d._refresh_all()
	_save(_part(await _shot(), 0, 0, 1600), "designer_2")
	d._settings.visible = false
	main._on_designer_request("close", null)
	main._open_layout_editor({"track": _track("cmcc"), "mine": false})
	_save(_part(await _shot(90), 0, 0, 1600), "layouts_1")
	main._on_layout_request("close", "")
	main._set_menu(true, "home")
	main._open_livery_viewer()
	await _frames(30)
	var v = main.livery_viewer
	v._folder_label.text = "Documents\\RC Track Sim\\Liveries"
	_save(_part(await _shot(), 0, 20, 1600), "liveries_1")
	v._show("template")
	v._folder_label.text = "Documents\\RC Track Sim\\Liveries"
	_save(_part(await _shot(30), 0, 900 - 1600 / SHAPE, 1600), "liveries_2")
	v.closed.emit()
	await _frames()
	var cars := []
	for c in ["tc", "fwd", "mtc", "f1"]:
		main.speed_class = {"tc": "club", "fwd": "frontie", "mtc": "mtc", "f1": "f1"}[c]
		main._open_livery_viewer()
		cars.append(_part(await _shot(50), 560, 220, 980))
		main.livery_viewer.closed.emit()
		await _frames()
	await _four(cars, ["Touring car", "Frontie", "MTC", "F1 Modern"], "single_3")
	main.speed_class = "club"


func _online() -> void:
	main._set_menu(true, "home")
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
	var names := ["You", "Sam", "Alex", "Priya", "Tom", "Mia"]
	for i in names.size():
		var id: String = "h" if i == 0 else "p%d" % i
		online.players[id] = {"id": id, "name": names[i], "livery": "blaze", "index": i, "ready": i != 3, "out": false, "at": 0}
	online.changed.emit()
	main._set_menu(true, "multi")
	await _panel("online_1", 0)
	online.create_event({})
	main._set_menu(true, "home")
	menu._on_multi_request("event", null)
	await _panel("online_2", 0)

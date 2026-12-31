## The headset's menus are a flat screen with nothing round it until you drive or watch a
## replay; the pause menu and what it opens are at the track, until you leave it. A pretend headset and hand controller: no real one is used.
## With --pictures it saves what the headset would show.
##   godot --headless --xr-mode off --path . --script res://tools/vr_menu_test.gd -- --desktop --no-update
##   godot --xr-mode off --path . --script res://tools/vr_menu_test.gd -- --desktop --no-update --pictures=C:/somewhere
## (Runs the game itself: give config/name a name with "dev" in it first.)
extends SceneTree

const RoomConnection = preload("res://scripts/online/room_connection.gd")
const ReplayStore = preload("res://scripts/replay_store.gd")


class FakeConn extends RoomConnection:
	func send_control(_message: Dictionary, _to := "") -> void:
		pass

	func send_state(_packet: PackedByteArray) -> void:
		pass


var main
var menu
var failed := 0
var pictures := ""
var hand: XRControllerTracker


func check(what: String, ok: bool) -> void:
	failed += 0 if ok else 1
	print(("ok    " if ok else "FAIL  ") + what)


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pictures="):
			pictures = a.substr(11)
	_run.call_deferred()


func frames(n := 6) -> void:
	for i in n:
		await process_frame


func shot(name: String) -> void:
	await frames(12)
	if pictures == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [pictures, name], 0.93)


## Only the flat screen's there, and the menu's on it as on a monitor.
func flat(what: String) -> void:
	await frames()
	check(what + ": the flat screen, and no track", main.flat_now and main.vr_panel.visible and main.xr_cam.cull_mask == main.FLAT_LAYER
		and main.xr_cam.environment == main.flat_env and main.vr_viewport.size == main.FLAT_SIZE)


func track(what: String, panel := false) -> void:
	await frames()
	check(what + ": the track's round you", not main.flat_now and main.vr_panel.visible == panel and main.xr_cam.cull_mask == 0xFFFFF and main.xr_cam.environment == null)


func button(text: String, of: Node) -> Button:
	for b: Button in of.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.to_lower() == text.to_lower():
			return b
	for l: Label in of.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and l.text.to_lower() == text.to_lower():
			var up := l.get_parent()
			while up != null and not up is Button:
				up = up.get_parent()
			if up != null:
				return up
	return null


## The PC's mouse, moved and clicked as the game gets it in the headset.
func mouse_to(at: Vector2, press := true) -> void:
	var move := InputEventMouseMotion.new()
	move.relative = at - (main.mouse_px if main.mouse_px.x >= 0.0 else Vector2(main.vr_viewport.size) / 2.0)
	main._input(move)
	await frames(2)
	if press:
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			main._input(e)
			await frames(2)


func _run() -> void:
	if not "dev" in str(ProjectSettings.get_setting("application/config/name")):
		print("give config/name a name with dev in it first")
		quit(1)
		return
	var f := FileAccess.open("user://settings.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"welcome": 2}))
	f.close()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await frames(20)
	menu = main.menu
	main.in_vr = true # (not _apply_vr: there's no headset to draw to, so the window shows its camera)
	main.xr_cam.current = true
	main._apply_quality()
	main.xr_cam.fov = 75.0
	main._set_menu(true, "home")
	await frames(10)
	main.xr_cam.position = Vector3(0, 1.65, 0) # (it only now says where the player's head is)
	await frames()
	check("the screen comes up to eye level once the headset's awake", absf(main.vr_panel.position.y - 1.55) < 0.01)
	await flat("main menu")
	check("the monitor's picture is behind it", main.menu_picture.is_visible_in_tree())
	check("it has all the monitor's buttons", button("Layout editor", menu) != null and button("Liveries", menu) != null and not button("Track designer", menu).disabled)
	await shot("1-home")

	# It stays put while you look about.
	var place: Transform3D = main.vr_panel.transform
	main.xr_cam.rotation.y = 0.6
	await mouse_to(button("Single player", menu).get_global_rect().get_center())
	await frames()
	check("the mouse opens Single player", menu.current_page() == "single")
	await flat("Single player")
	check("the screen stays where it was", main.vr_panel.transform.is_equal_approx(place))
	main.xr_cam.rotation.y = 0.0
	await shot("2-single")
	main._recentre()
	await frames()
	var middle: Vector3 = main.vr_panel.position - main.xr_cam.position
	check("straight ahead after recentring", absf(middle.x) < 0.01 and middle.z < -1.5)

	# A controller's laser.
	menu.open("home")
	await frames()
	hand = XRControllerTracker.new()
	hand.name = &"right_hand"
	hand.type = XRServer.TRACKER_CONTROLLER
	XRServer.add_tracker(hand)
	var at: Vector2 = button("Options", menu).get_global_rect().get_center()
	var px := Vector2(main.vr_viewport.size)
	var spot: Vector3 = main.vr_panel.transform * Vector3((at.x - px.x / 2.0) / 1000.0, (px.y / 2.0 - at.y) / 1000.0, 0)
	var from := Vector3(0.2, 1.2, -0.3)
	main.mouse_used_ms = -100000
	for trigger in [0.0, 1.0, 0.0]:
		hand.set_pose(&"aim", Transform3D(Basis.looking_at(spot - from), from), Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
		hand.set_input(&"trigger", trigger)
		await frames(3)
		if trigger == 0.0 and menu.current_page() == "home":
			await shot("3-laser")
	check("the laser opens Options", menu.current_page() == "options")
	XRServer.remove_tracker(hand)
	await frames()

	# The designer and the other screens, on it too.
	main._set_menu(true, "home")
	await frames()
	await mouse_to(button("Track designer", menu).get_global_rect().get_center())
	await flat("the track designer")
	check("the designer fills the screen", main.designer != null and main.designer.is_visible_in_tree() and main.designer.get_viewport() == main.vr_viewport
		and (main.designer.size * main.designer.scale).is_equal_approx(Vector2(main.FLAT_SIZE)))
	await shot("4-designer")
	main._on_designer_request("close", null)
	await frames()
	main._open_livery_viewer()
	await frames(20)
	await flat("the Livery Viewer")
	check("the headset's picture isn't switched off", not root.disable_3d)
	await mouse_to(Vector2(700, 450), false)
	var yaw: float = main.livery_viewer._yaw
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	main._input(e)
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(80, 0)
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	main._input(move)
	e = e.duplicate()
	e.pressed = false
	main._input(e)
	check("the mouse turns the car", not is_equal_approx(yaw, main.livery_viewer._yaw))
	await shot("5-liveries")
	main.livery_viewer.closed.emit()
	await flat("back from it")
	check("the menu's back", menu.is_visible_in_tree())
	main._open_layout_editor({"track": main.outdoor_tracks.filter(func(t) -> bool: return str(t.outdoor).contains("/cmcc/"))[0], "mine": false})
	await frames(20)
	await flat("the Layout editor")
	check("the editor's on the screen", main.layout_editor.is_visible_in_tree() and main.layout_editor.get_viewport() == main.vr_viewport)
	await shot("6-layouts")
	main._on_layout_request("close", "")

	# Driving, and pausing.
	main._start_session({"track": main.tracks[main.track_index], "mode": "open", "minutes": 5, "speed_class": "club"}, false)
	await track("driving")
	await shot("7-driving")
	main._menu_key()
	await track("paused", true)
	check("the pause menu's a panel of its own size", main.vr_viewport.size == Vector2i(menu.size.ceil()) and menu.is_visible_in_tree())
	await shot("8-paused")
	for page in ["options", "lap_times", "setup"]:
		menu.go(page)
		await track(page + " from there", true)
		await shot("8-paused-" + page)
		menu.back()
	await mouse_to(button("Options…", menu).get_global_rect().get_center())
	check("the mouse works on it", menu.current_page() == "options")
	menu.back()
	main._on_menu_action("camera", "chase")
	await frames(8)
	check("the panel looks the same size from the chase camera", is_equal_approx(main.placed_scale, main.origin.world_scale) and main.origin.world_scale < 0.5)
	main._on_menu_action("camera", "rostrum")
	await frames(8)
	main._menu_key()
	await track("driving again")
	main.autopilot = true
	await create_timer(4.0).timeout
	main.autopilot = false

	# A replay: its controls are over it.
	main._menu_key()
	await frames()
	main._watch_replay("pause")
	check("a replay's playing", main._replaying())
	await track("watching a replay")
	main._menu_key()
	await track("its controls", true)
	check("on a panel of their own size", main.vr_viewport.size == Vector2i(menu.size.ceil()) and menu.is_visible_in_tree())
	await shot("9-replay-controls")
	menu.go("options")
	await track("Options from there", true)
	menu.back()
	await track("and back", true)
	main._on_replay_request("close", null)
	await track("the pause menu after it", true)
	main._on_menu_action("main_menu", null)
	await flat("the main menu after it")

	# A replay from the main menu: at the track till it's left.
	main._start_replay(main.last_replay if not main.last_replay.is_empty() else ReplayStore.open(ReplayStore.list()[0].id), "replays")
	await track("a replay from the main menu")
	main._menu_key()
	await track("its controls", true)
	main._on_replay_request("close", null)
	await flat("the list of replays after it")
	check("on that page", menu.current_page() == "replays")

	# A room: its page is flat till they first drive.
	var conn := FakeConn.new()
	conn.role = "host"
	conn.self_id = "h"
	conn.host_id = "h"
	conn.code = "ABC123"
	root.add_child(conn)
	main._enter_room(conn, "You", main.tracks[0])
	main.online.self_id = "h"
	main.online.players = {"h": {"id": "h", "name": "You", "livery": "blaze", "index": 0, "ready": true, "out": false, "at": 0}}
	main.online.changed.emit()
	main._set_menu(true, "home")
	menu.go("multi")
	await flat("a room, before driving")
	main._on_menu_action("online_drive", null)
	await track("driving in it")
	main._menu_key()
	await track("paused in it", true)
	main._leave_room()
	await frames()
	await flat("out of the room")

	# On to the monitor.
	main._apply_vr(false)
	await frames()
	check("on the monitor, the menu's in the window", not main.flat_now and menu.is_visible_in_tree() and menu.get_viewport() == root and not main.vr_panel.visible)
	main._open_designer()
	await frames()
	check("... and so's the designer", main.designer.is_visible_in_tree() and main.designer.get_viewport() == root
		and (main.designer.size * main.designer.scale).is_equal_approx(root.get_visible_rect().size))
	print("%d failed" % failed)
	quit(1 if failed else 0)

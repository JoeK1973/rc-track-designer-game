## The steering wheel and bars that show what the driver's doing: as you drive, in a replay, their key and their switch.
##   godot --headless --fixed-fps 60 --xr-mode off --path . --script res://tools/controls_overlay_test.gd -- --desktop --no-update
## In a window, with --out=<folder>, it takes pictures too. (Runs the game itself: give config/name a test name first.)
extends SceneTree

const ControlsOverlay = preload("res://scripts/controls_overlay.gd")

var failed := 0
var main
var out := ""


func _check(ok: bool, what: String, detail = "") -> void:
	print("%s%s%s" % ["ok    " if ok else "FAIL  ", what, "" if ok else "   %s" % [detail]])
	if not ok:
		failed += 1


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	_run.call_deferred()


func _frames(n := 4) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	if out != "":
		await _frames(20)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [out, name])


func _press(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = key
		e.physical_keycode = key
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(2)


func _shows(ctl: Array) -> bool:
	var o = main.controls
	return o.visible and absf(o._now[0] - ctl[0]) < 0.01 and absf(o._now[1] - ctl[1]) < 0.01 \
		and absf(o._wheel.rotation - ctl[2] * ControlsOverlay.LOCK) < 0.01


## Inside the window, and clear of the list of keys and the replay's bar.
func _clear_of_others(what: String) -> void:
	var window := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	var box := Rect2(main.controls.position, ControlsOverlay.SIZE * main.controls.scale)
	_check(window.encloses(box), "%s: it's inside the window" % what, box)
	var hud: Control = main.race_hud
	for p: Control in [hud._laps_panel, hud._sectors_panel]:
		if hud.visible and p.visible:
			_check(not box.intersects(p.get_global_rect()), "%s: clear of the lap times" % what, [box, p.get_global_rect()])
	var bar: Control = main.replay_panel
	if bar.visible:
		_check(not box.intersects(Rect2(bar.position, bar.size * bar.scale)), "%s: clear of the replay's bar" % what)
	var h: Label = main.help_label
	if h.visible:
		var high: float = h.get_line_count() * h.get_line_height()
		_check(box.end.y <= h.global_position.y + h.size.y - high, "%s: clear of the list of keys" % what, [box, high])


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	if out == "": # (with no window it's tiny)
		root.size = Vector2i(1600, 900)
	await _frames(20)
	main.menu.welcome(2)
	_check(not main.controls.visible, "not on the main menu")
	main._show_controls(true)
	main._show_help(true)
	var track: Dictionary = main.outdoor_tracks.filter(func(t) -> bool: return str(t.outdoor).contains("/tibshelf/"))[0]
	main._start_session({"track": track, "mode": "open", "minutes": 5, "speed_class": "club", "ghost": false}, false)
	await _driving()
	await _key_and_switch()
	await _in_replay()
	await _headset()
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)


func _driving() -> void:
	await _frames(10)
	for ctl: Array in [[0.0, 0.0, 0.0], [1.0, 0.0, -1.0], [0.0, 0.5, 1.0], [0.8, 0.0, 0.35]]:
		main.test_input = ctl
		await _frames(3)
		_check(_shows(ctl), "driving: throttle %.1f, brake %.1f, steering %.2f" % ctl, [main.controls.visible, main.controls._now])
	_clear_of_others("driving")
	await _shot("controls-driving")
	var was := root.size
	for place: String in ControlsOverlay.PLACES:
		main._on_menu_action("controls_at", place)
		for window: Vector2i in [Vector2i(1024, 600), Vector2i(3440, 1440)]:
			root.size = window
			await _frames(6)
			_clear_of_others("%s, %d x %d" % [place, window.x, window.y])
			var mid: float = main.controls.position.x + ControlsOverlay.SIZE.x * main.controls.scale.x / 2.0
			_check(ControlsOverlay.PLACES[int(3.0 * mid / root.get_visible_rect().size.x)] == place, "%s: that's where it is" % place, mid)
		root.size = was
		await _shot("controls-" + place)
	_check(main.settings.controls_at == "right" and FileAccess.get_file_as_string("user://settings.json").contains("controls_at"), "and it's kept")
	await _frames(6)
	for i in 60:
		main.test_input = [0.5, 0.0, -0.4]
		await process_frame
	main.test_input = []
	main._set_menu(true, "pause")
	await _frames()
	_check(not main.controls.visible, "not behind the menu")
	main._set_menu(false)
	await _frames()
	_check(main.controls.visible, "and back again")


func _key_and_switch() -> void:
	var key: int = main.DEFAULT_KEYS.controls[0]
	for a: String in main.DEFAULT_KEYS:
		_check(a == "controls" or not main.DEFAULT_KEYS[a].has(key), "its key isn't used to %s" % a)
	await _press(key)
	_check(not main.controls.visible and not main.settings.controls, "its key hides it")
	await _press(key)
	_check(main.controls.visible and main.settings.controls, "and shows it")
	main._on_menu_action("controls", false)
	await _frames()
	_check(not main.controls.visible, "the switch in Options hides it")
	main._on_menu_action("controls", true)


func _in_replay() -> void:
	main.test_input = [0.6, 0.0, 0.5]
	for i in 90:
		await process_frame
	var r: Dictionary = main.recorder.so_far()
	main.test_input = []
	main._start_replay(r, "home")
	await _frames(5)
	main.replay_playing = false
	main.replay_t = r.seconds - 0.2
	await _frames(5)
	_check(_shows([0.6, 0.0, 0.5]), "in a replay: what was recorded", [main.controls.visible, main.controls._now])
	for place: String in ControlsOverlay.PLACES:
		main._on_menu_action("controls_at", place)
		await _frames(4)
		_clear_of_others("in a replay, %s" % place)
	await _shot("controls-replay")
	var key: int = main.DEFAULT_KEYS.controls[0]
	await _press(key)
	_check(not main.controls.visible, "its key hides it in a replay")
	await _press(key)
	_check(main.controls.visible, "and shows it")
	main._clear_replay()
	await _frames()


## The headset's, looked at by itself.
func _headset() -> void:
	var on: MeshInstance3D = main.vr_controls
	_check(not on.visible, "the headset's isn't shown on the monitor")
	ControlsOverlay.show_in_headset(on, [0.8, 0.45, -0.5])
	var c: Vector3 = on.mesh.material.get_shader_parameter("controls")
	_check(c.is_equal_approx(Vector3(0.8, 0.45, -0.5 * ControlsOverlay.LOCK)), "the headset's shows the same", c)
	_check(on.get_child(0).text == "80%" and on.get_child(1).text == "45%", "and the percentages")
	if out == "":
		return
	var view := SubViewport.new()
	view.size = Vector2i(944, 576)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.14
	cam.near = 0.01
	cam.position = Vector3(0, 0, 0.3)
	view.add_child(cam)
	var again := ControlsOverlay.in_headset()
	view.add_child(again)
	again.visible = true
	ControlsOverlay.show_in_headset(again, [0.8, 0.45, -0.5])
	await _frames(20)
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(out + "/controls-headset.png")

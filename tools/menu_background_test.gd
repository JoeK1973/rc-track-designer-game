## The picture behind the main menu: there when there's no session, gone (and the
## track drawn again) in one, back after it. With --pictures it saves what it saw,
## and times the graphics card with and without the track behind.
##   godot --xr-mode off --path . --script res://tools/menu_background_test.gd -- --desktop --no-update [--pictures=C:/somewhere]
## (Runs the game itself, in a window: give config/name a name with "dev" in it first.)
extends SceneTree

var main
var failed := 0
var pictures := ""


func check(what: String, ok: bool) -> void:
	failed += 0 if ok else 1
	print(("ok    " if ok else "FAIL  ") + what)


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pictures="):
			pictures = a.substr(11)
	_run.call_deferred()


func _shot(name: String) -> void:
	if pictures == "":
		return
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [pictures, name], 0.93)


func _gpu() -> float:
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var all := []
	for i in 60:
		await process_frame
		all.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	all.sort()
	return all[30]


func _run() -> void:
	if not "dev" in str(ProjectSettings.get_setting("application/config/name")):
		print("give config/name a name with dev in it first")
		quit(1)
		return
	# (Not a new player, who'd get the pop-ups over it.)
	var f := FileAccess.open("user://settings.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"welcome": 2}))
	f.close()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	main.menu.go("home")
	check("the picture's behind the main menu", main.menu_picture.is_visible_in_tree())
	check("the track is still drawn at first", not root.disable_3d)
	var before: float = await _gpu()
	await create_timer(2.5).timeout
	check("... and then isn't", root.disable_3d)
	print("      graphics card: %.2f ms a frame, then %.2f" % [before, await _gpu()])
	await _shot("home")
	main.menu.go("single")
	await _shot("single")
	main.menu.go("home")
	root.size = Vector2i(1200, 900)
	await _shot("home-4x3")
	root.size = Vector2i(1900, 620)
	await _shot("home-wide")
	root.size = Vector2i(1600, 900)
	main._start_session({"track": main.tracks[main.track_index], "mode": "open", "minutes": 5, "speed_class": "club"}, false)
	await create_timer(1.0).timeout
	check("driving: the track is drawn", not root.disable_3d and not main.menu_picture.is_visible_in_tree())
	await _shot("driving")
	main._set_menu(true, "pause")
	await create_timer(0.3).timeout
	check("paused: the track, not the picture", not root.disable_3d and not main.menu_picture.is_visible_in_tree())
	await _shot("pause")
	main._on_menu_action("main_menu", null)
	await create_timer(2.6).timeout
	check("back at the main menu: the picture", main.menu_picture.is_visible_in_tree() and root.disable_3d)
	main._open_livery_viewer()
	await create_timer(0.4).timeout
	check("the Livery Viewer covers it, and still no track", not main.menu_picture.is_visible_in_tree() and root.disable_3d)
	main.livery_viewer.closed.emit()
	await create_timer(0.3).timeout
	check("... and it's back afterwards", main.menu_picture.is_visible_in_tree())
	print("%d failed" % failed)
	quit(1 if failed else 0)

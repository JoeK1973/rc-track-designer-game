## The Single player page fits its panel whatever's picked: every track, type of car and session.
## (In the headset the panel can't grow: anything too tall pushed the Drive button off it.)
##   godot --headless --xr-mode off --path . --script res://tools/single_fit_test.gd -- --desktop --no-update [--picture=<file.png>]
## (Runs the game itself: give config/name a name with "dev" in it first. --picture needs a window.)
extends SceneTree


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var picture := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--picture="):
			picture = a.trim_prefix("--picture=")
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 20:
		await process_frame
	var menu = main.menu
	main._set_menu(true, "home")
	menu.go("single")
	var page = menu._pages.single
	page._set_pref("source", "local")
	for i in 5:
		await process_frame
	var failed := 0
	var most := 0.0
	var tried := 0
	for i in page._shown.size():
		page._list.select(i)
		page._show_track()
		for t in page.TYPES.size():
			if page._type_buttons[t].disabled:
				continue
			page._pick_type(t)
			for mode in ["open", "timed", "race"]:
				page._set_pref("mode", mode)
				for f in 2:
					await process_frame
				var needs: float = menu.get_combined_minimum_size().y
				most = maxf(most, needs)
				tried += 1
				var end: float = page._start.get_global_rect().end.y
				var bottom: float = menu.get_global_rect().end.y
				if needs > 790.5 or end > bottom:
					failed += 1
					print("FAIL  %s, %s, %s: needs %d of 790, Drive ends at %d of %d" % [page._shown[i].name, page.TYPES[t][0], mode, needs, end, bottom])
		if picture != "" and str(page._shown[i].name).contains("Short straight"):
			page._pick_type(page.TYPES.size() - 1)
			page._set_pref("mode", "open")
			for f in 10:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(picture)
	print("%d ways tried, the tallest needs %d of 790" % [tried, most])
	print("all passed" if failed == 0 and tried > 100 else "FAILED %d" % failed)
	main._quit()
	quit(1 if failed else 0)

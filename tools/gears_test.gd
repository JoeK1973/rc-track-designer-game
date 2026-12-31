## Setups from before the real motors: gears nobody chose move to the class's new
## ones, once, and a message says so.
##   godot --headless --xr-mode off --path . --script res://tools/gears_test.gd -- --desktop --no-update
## (Runs the game itself and clears its user:// files: give config/name a name with "dev" in it first.
## In a window, --picture=file.png after the -- takes a picture of the message.)
extends SceneTree

const CarSetup = preload("res://scripts/car_setup.gd")
const Welcome = preload("res://scripts/welcome.gd")

var failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _init() -> void:
	_run.call_deferred()


func _clear() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.ends_with(".json"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	for d in ["replays", "ghosts", "designs", "layouts"]:
		for f in DirAccess.get_files_at("user://" + d) if DirAccess.dir_exists_absolute("user://" + d) else PackedStringArray():
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://%s/%s" % [d, f]))


func _start(old = null):
	if old != null:
		old.queue_free()
		await process_frame
		await process_frame
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 4:
		await process_frame
	return main


func _put(file: String, what) -> void:
	var f := FileAccess.open("user://" + file, FileAccess.WRITE)
	f.store_string(JSON.stringify(what))


func _has(file: String):
	return JSON.parse_string(FileAccess.get_file_as_string("user://" + file))


func _near(a: float, b: float) -> bool:
	return absf(a - b) <= 0.03


func _run() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).contains("dev"):
		_check(false, "run this with a test config/name: it clears the player's files")
		quit(1)
		return
	# Somebody who's played before.
	_clear()
	_put("settings.json", {"welcome": 2})
	_put("current_setup.json", {"name": "Old one", "fdr": 5.5, "drag": 7}) # one for all: from before 26 Dec 2026
	_put("current_setup_club.json", {"car": "club", "name": "Mine", "fdr": 3.6})
	_put("current_setup_pro.json", {"car": "pro", "name": "Baseline", "fdr": 85.0 / 29.0 * 36.0 / 22.0, "gearPinion": 29, "gearSpur": 85, "punch": 6})
	_put("current_setup_modified.json", {"car": "modified", "name": "Quick", "fdr": 6.2})
	_put("current_setup_frontie.json", {"car": "frontie", "name": "Tall", "fdr": 3.5})
	_put("current_setup_mtc.json", {"car": "mtc", "name": "Baseline", "fdr": 4.8})
	_put("current_setup_tc5.json", {"car": "tc5", "name": "Petrol", "fdr": 5.5})
	var saved := [{"id": "a", "savedAt": 1, "setup": {"car": "club", "name": "By name", "fdr": 4.8}}]
	_put("saved_setups.json", saved)
	var before := FileAccess.get_file_as_string("user://saved_setups.json")
	var main = await _start()
	var s: Dictionary = main.setups
	_check(_near(s.beginner.fdr, 3.5) and s.beginner.name == "Old one", "Beginner, never given gears (5.5): 3.5 now, the rest the same (%.2f)" % s.beginner.fdr)
	_check(_near(s.pro.fdr, 4.0) and s.pro.punch == 6, "Club Racer on 29/85, the old 4.8: 4.0 now, its other settings kept (%.2f)" % s.pro.fdr)
	_check(_near(s.club.fdr, 3.6) and _near(s.modified.fdr, 6.2), "gears somebody chose stay (Novice %.2f, Modified %.2f)" % [s.club.fdr, s.modified.fdr])
	_check(_near(s.mtc.fdr, 4.8), "4.8 was never the MTC's start, so that was chosen too (%.2f)" % s.mtc.fdr)
	_check(_near(s.frontie.fdr, 4.5), "a frontie below the least it can have goes up to it (%.2f)" % s.frontie.fdr)
	_check(s.tc5.name == "Petrol" and not main.settings.gears_news.has("tc5"), "the petrol cars aren't touched")
	_check(main.settings.gears_news.keys() == ["beginner", "pro", "frontie"] or main.settings.gears_news.size() == 3, "three to tell about: %s" % [main.settings.gears_news])
	_check(FileAccess.get_file_as_string("user://saved_setups.json") == before, "setups saved by name are as they were")
	_check(_near(_has("current_setup_beginner.json").fdr, 3.5) and _near(_has("current_setup.json").fdr, 5.5), "saved, and the old file is left for older versions")
	var w: Welcome = main.menu._welcome
	_check(main.menu.current_page() == "home" and w.visible and w.stage == Welcome.GEARS, "the message is over the main menu")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--picture="):
			for i in 60:
				await process_frame
			root.get_texture().get_image().save_png(a.trim_prefix("--picture="))
	main = await _start(main)
	w = main.menu._welcome
	_check(w.visible and w.stage == Welcome.GEARS, "closed without an answer, it's said again")
	w.answered.emit(Welcome.GEARS, false)
	_check(not w.visible and main.menu.current_page() == "home", "OK puts it away")
	# From now on 4.8 is somebody's own choice.
	main._on_menu_action("setup", CarSetup.baseline("club").merged({"fdr": 4.8}, true))
	main = await _start(main)
	_check(not main.menu._welcome.visible and _near(main.setups.club.fdr, 4.8), "never again: 4.8 chosen since stays (%.2f)" % main.setups.club.fdr)

	# Nothing to move.
	main.queue_free()
	await process_frame
	await process_frame
	_clear()
	_put("settings.json", {"welcome": 2})
	_put("current_setup_club.json", {"car": "club", "name": "Mine", "fdr": 3.6})
	main = await _start()
	_check(not main.menu._welcome.visible and main.settings.gears_moved, "nothing moved, nothing said")

	# A new player.
	main.queue_free()
	await process_frame
	await process_frame
	_clear()
	main = await _start()
	_check(main.menu._welcome.stage == Welcome.CONTROLLER and main.settings.gears_moved and main.settings.gears_news.is_empty(), "a new player isn't told")
	_check(CarSetup.START_FDR.keys().all(func(c: String) -> bool: return CarSetup.new_gears(CarSetup.baseline(c), c).is_empty()), "no class's new gears count as old ones")
	main.queue_free()
	await process_frame
	await process_frame
	_clear()
	print("passed" if failed == 0 else "%d failed" % failed)
	quit(1 if failed else 0)

## A new player's first run: the transmitter pop-up and the tutorial's, that
## neither comes back, and the tutorial itself.
##   godot --headless --xr-mode off --path . --script res://tools/first_run_test.gd -- --desktop --no-update
## (Runs the game itself and clears its user:// files: give config/name a name with "dev" in it first.)
extends SceneTree

const TutorialPage = preload("res://scripts/tutorial_page.gd")
const Welcome = preload("res://scripts/welcome.gd")
const FILES := ["settings.json", "controller_bindings.json", "current_setup.json", "current_setup_club.json", "saved_setups.json", "account.json"]

var failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _init() -> void:
	_run.call_deferred()


func _clear() -> void:
	for f: String in FILES:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
	for d in ["replays", "ghosts", "designs", "layouts"]:
		for f in DirAccess.get_files_at("user://" + d) if DirAccess.dir_exists_absolute("user://" + d) else PackedStringArray():
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://%s/%s" % [d, f]))


## The game started again.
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


func _put(file: String, text: String) -> void:
	var f := FileAccess.open("user://" + file, FileAccess.WRITE)
	f.store_string(text)


func _run() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).contains("dev"):
		_check(false, "run this with a test config/name: it clears the player's files")
		quit(1)
		return
	_clear()
	var main = await _start()
	var w: Welcome = main.menu._welcome
	_check(main.menu.current_page() == "home" and w.visible and w.stage == Welcome.CONTROLLER, "a new player is first asked to set up a transmitter, over the main menu")
	main = await _start(main)
	w = main.menu._welcome
	_check(w.visible and w.stage == Welcome.CONTROLLER, "closed without an answer, it asks again")

	# Set up through the wizard: cancelled, then saved.
	w.setup_device.emit(0)
	_check(main.menu.current_page() in ["wizard", "test"] and not w.visible, "Set up opens the wizard")
	main.menu._back_to_controls()
	_check(main.menu.current_page() == "home" and w.visible and w.stage == Welcome.CONTROLLER, "cancelled, it's back to the question")
	w.setup_device.emit(0)
	main.menu._draft = {"steer": {"channel": 0, "centre": 0.0, "left": -1.0, "right": 1.0}, "throttle": {"channel": 1, "rest": 0.0, "full": 1.0}}
	main.menu._save_draft()
	_check(main.menu.current_page() == "home" and w.visible and w.stage == Welcome.TUTORIAL and main.bindings.size() == 1, "saved, it offers the tutorial")
	main = await _start(main)
	w = main.menu._welcome
	_check(w.visible and w.stage == Welcome.TUTORIAL and main.bindings.size() == 1, "started again, the transmitter isn't asked about, only the tutorial")
	w.answered.emit(Welcome.TUTORIAL, false)
	_check(main.menu.current_page() == "home" and not w.visible, "skipped, there's just the main menu")
	main = await _start(main)
	_check(main.menu.current_page() == "home" and not main.menu._welcome.visible, "started again, nothing's asked")
	_small_range(main.menu)
	main.menu._start_setup(0)
	main.menu._back_to_controls()
	_check(main.menu.current_page() == "options", "from Options the wizard goes back to Options")

	# Skipped outright.
	_clear()
	main = await _start(main)
	main.menu._welcome.answered.emit(Welcome.CONTROLLER, false)
	main.menu._welcome.answered.emit(Welcome.TUTORIAL, true)
	_check(main.menu.current_page() == "tutorial", "Show me round opens the tutorial")
	main = await _start(main)
	_check(not main.menu._welcome.visible, "both skipped or taken, neither comes back")

	# Somebody who's played an older version, whatever they have from it.
	for old in [["settings.json", "{\"volume\": 0.5}"], ["controller_bindings.json", "{}"], ["current_setup_club.json", "{}"], ["replays/x.json", "{}"]]:
		_clear()
		DirAccess.make_dir_recursive_absolute("user://replays")
		_put(old[0], old[1])
		main = await _start(main)
		_check(not main.menu._welcome.visible and main.settings.welcome == Welcome.DONE, "updated from before, with only %s: nothing's asked" % old[0])
	_clear()

	await _tutorial(main)
	print("FAILED %d" % failed if failed else "all passed")
	main._quit()
	await create_timer(3.0).timeout
	quit(1 if failed else 0)


## The wizard itself, with a pretend transmitter that sends only a sixth of the
## range. It's nudged a little further on the test page.
func _small_range(menu) -> void:
	menu._pad = 0
	var send := func(steer: float, trigger: float, frames: int) -> void:
		for i in frames:
			var ch := PackedFloat64Array()
			ch.resize(42)
			ch[0] = steer
			ch[1] = trigger
			menu._listen(ch, 1.0 / 60.0)
	var rest := PackedFloat64Array()
	rest.resize(42)
	menu._begin_step("left", {"rest": rest})
	for move in [["left", -0.17, 0.0], ["right", 0.17, 0.0], ["throttle", 0.0, 0.17], ["brake", 0.0, -0.17]]:
		_check(menu._step == move[0], "a transmitter with a small range gets to the wizard's %s step" % move[0])
		send.call(move[1], move[2], 20)
		_check(is_equal_approx(menu._progress.value, 1.0), "its bar is full at the most it sends")
		send.call(0.0, 0.0, 90)
	menu._skip()
	menu._skip()
	_check(menu.current_page() == "test", "and on to the test page")
	send.call(0.18, 0.17, 2)
	_check(menu._steer_bar.value > 0.99 and menu._throttle_bar.value > 0.99, "where full lock and full throttle fill their bars")
	send.call(0.17, 0.0, 2)
	_check(menu._steer_bar.value < 0.96 and is_equal_approx(menu._draft.steer.right, 0.18), "and going further there moves the end out")
	menu._back_to_controls()


func _tutorial(main) -> void:
	var menu = main.menu
	var t: TutorialPage = menu._tutorial
	menu.open("home")
	menu._tutorial_button.pressed.emit()
	_check(menu.current_page() == "tutorial" and t._list.visible, "the main menu's button opens it at its sections")
	var good := true
	var fits := true
	var steps := 0
	t._start_chosen()
	while t._running:
		steps += 1
		await process_frame
		await process_frame
		var file := "res://assets/tutorial/%s_%d.jpg" % [t._section().id, t._step + 1]
		good = good and ResourceLoader.exists(file) and t._picture.texture != null and not t._words.get_parsed_text().contains("{")
		if t._words.get_content_height() > t._words.size.y or menu.size.y > menu.SIZE.y or menu.size.x > menu.SIZE.x:
			fits = false
			print("      too big: ", file, " ", t._words.get_content_height(), " in ", t._words.size.y, ", menu ", menu.size)
		t._next.pressed.emit()
	_check(good and steps == 22, "all %d steps have a picture, and their keys filled in" % steps)
	_check(fits, "and fit the page")
	_check(main.settings.tutorial_seen.size() == TutorialPage.SECTIONS.size() and t._list.visible and t._start.disabled, "then it's back at the list, every section seen")
	t._switches[2].button_pressed = true
	t._switches[5].button_pressed = true
	t._start_chosen()
	_check(t._section().id == "setup" and t._queue.size() == 2, "only the sections switched on are shown")
	t._skip.pressed.emit()
	_check(t._section().id == "layouts" and t._step == 0, "one can be skipped from inside")
	t._leave.pressed.emit()
	_check(menu.current_page() == "tutorial" and t._list.visible, "and the lot left part way")
	t._leave.pressed.emit()
	_check(menu.current_page() == "home", "then it's the main menu")
	for pair in [["single", "single"], ["setup", "setup"], ["multi", "multi"], ["layouts", "layouts"], ["replays", "replays"], ["options", "options"]]:
		menu.open("home")
		menu.go("tutorial")
		t._begin([0])
		menu._on_tutorial_request("try", pair[0])
		var there: String = menu.current_page()
		menu.back()
		_check(there == pair[1] and menu.current_page() == "tutorial" and t._running, "trying %s, Back carries on with the tutorial" % pair[0])
	main._on_menu_action("designer", null)
	_check(main.designer_open, "so does the track designer")
	main._on_designer_request("close", null)
	_check(menu.current_page() == "tutorial", "... which closes back to it")
	main._on_menu_action("tutorial_drive", null)
	_check(main.session_mode == "open" and not main.menu_open, "Have a drive starts open practice")
	# In a headset, what's only on the monitor can be read about but not opened.
	main._on_menu_action("main_menu", null)
	t.refresh(main._menu_state().merged({"in_vr": true}, true))
	t._begin([4])
	_check(t._try.disabled, "in a headset the designer can't be opened from it")

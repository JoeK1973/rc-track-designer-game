## The Single player page fits its panel whatever's picked: every track, type of car, class and session,
## on all four tabs, and what's picked is what starts.
## (In the headset the panel can't grow: anything too tall pushed the Drive button off it.)
##   godot --headless --xr-mode off --path . --script res://tools/single_fit_test.gd -- --desktop --no-update [--pictures=<folder>]
## (Runs the game itself: give config/name a name with "dev" in it first. --pictures needs a window.)
extends SceneTree

const Liveries = preload("res://scripts/liveries.gd")
const Cards = preload("res://scripts/cards.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const LayoutStore = preload("res://scripts/layout_store.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const PicCard = preload("res://scripts/pic_card.gd")

var main
var menu
var page
var failed := 0
var most := 0.0
var tried := 0
var pictures := ""


func _init() -> void:
	_run.call_deferred()


func _frames(n := 2) -> void:
	for i in n:
		await process_frame


func _check(what: String, ok: bool, got = "") -> void:
	if not ok:
		failed += 1
	print("%s  %s%s" % ["ok  " if ok else "FAIL", what, "" if ok else "  (%s)" % str(got)])


func _fits(what: String) -> void:
	await _frames()
	var needs: Vector2 = page.get_combined_minimum_size() + Vector2(44, 44) # (and the panel round it: on a monitor that may be bigger)
	most = maxf(most, needs.y)
	tried += 1
	var end: float = page._start.get_global_rect().end.y
	var bottom: float = menu.get_global_rect().end.y
	if needs.y > 790.5 or needs.x > 820.5 or end > bottom or not page._start.is_visible_in_tree():
		failed += 1
		print("FAIL  %s: needs %s of 820 x 790, Drive ends at %d of %d" % [what, needs, end, bottom])


func _click(c: Control) -> void:
	var at := c.get_global_rect().get_center()
	for press in [0, 1, 2]:
		var e: InputEventMouse = InputEventMouseMotion.new() if press == 0 else InputEventMouseButton.new()
		if press > 0:
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = press == 1
		e.position = root.get_final_transform() * (menu.get_viewport().get_screen_transform() * at if menu.get_viewport() != root else at)
		e.global_position = e.position
		root.push_input(e)
		await _frames(2)


func _shot(name: String) -> void:
	if pictures == "":
		return
	await _frames(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [pictures, name])


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pictures="):
			pictures = a.trim_prefix("--pictures=")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(20)
	menu = main.menu
	page = menu._single
	menu.welcome(2)
	main._set_menu(true, "home")
	menu._go_single()
	page._set_pref("source", "local")
	page._set_pref("speed_class", "club")
	page._set_pref("mode", "race")
	await _frames(8)
	await _everything_there()
	await _setups()
	await _all_fit()
	await _remembered()
	await _hosting()
	print("%d ways tried, the tallest needs %d of 790" % [tried, most])
	print("all passed" if failed == 0 and tried > (20 if pictures != "" else 100) else "FAILED %d" % failed)
	main._quit()
	quit(1 if failed else 0)


func _everything_there() -> void:
	var no_picture: Array = page.local_tracks.filter(func(t) -> bool: return Cards.track_picture(t) == null or Cards.length_of(t) <= 0.0).map(func(t) -> String: return t.name)
	_check("every outdoor track has its picture and length (tools/make_card_pictures.gd)", no_picture.is_empty(), no_picture)
	var bare: Array = []
	for car: String in main.LIVERY_KEYS:
		for part: Array in Cards.liveries_of(car):
			for id: String in part[1]:
				if Cards.car_picture(car, id) == null or Cards.car_picture(car, id).atlas.get_height() < Cards.car_picture(car, id).region.end.y:
					bare.append(car + " " + id)
	_check("and every livery its picture", bare.is_empty(), bare)
	await _shot("1-track")
	var at: int = page._shown.find_custom(func(t) -> bool: return t.name == "Colchester")
	page._make_cards(99)
	page._grid.get_child(at).pressed.emit()
	await _frames()
	_check("a click on a card picks it", page._picked.name == "Colchester" and page._grid.get_child(at).picked, page._picked.name)
	_check("and only it", page._grid.get_children().filter(func(c) -> bool: return c.picked).size() == 1)
	_check("the tab says so", page._tab_buttons[0].get_meta("sub").text == "Colchester")
	# The same with the mouse, on a card and on a tab.
	page._make_cards(99)
	page._scroll.scroll_vertical = 0
	await _frames(3)
	await _click(page._grid.get_child(1))
	_check("the mouse picks a card", page._picked.name == page._shown[1].name, page._picked.name)
	await _click(page._tab_buttons[2])
	_check("and opens a tab", page.tab == page.SETUP, page.tab)
	page.go_tab(page.TRACK)
	page._pick(page._shown[at])
	page._next.pressed.emit()
	await _frames()
	_check("Next goes to the car", page.tab == page.CAR and page._pages[page.CAR].visible and not page._pages[page.TRACK].visible)
	_check("no 1:5 car there", page._type_cards[4].disabled)
	page._livery_row.get_children().filter(func(c) -> bool: return c is PicCard)[2].pressed.emit()
	await _frames()
	_check("a click on a livery puts it on", main.settings.livery == "scarlet" and page._livery_row.get_children().any(func(c) -> bool: return c is PicCard and c.picked and c.get_meta("id") == "scarlet"), main.settings.livery)
	await _shot("2-car")
	page._pick_type(2)
	await _frames(4)
	await _shot("2-car-mtc")
	page._pick_type(5)
	await _frames(4)
	await _shot("2-car-pan")
	_check("one body: no choice", not page._body_row.visible or Liveries.SHELLS.has(CarPhysics.car_of(page.speed_class())))
	page._set_pref("speed_class", "gt12")
	await _frames(4)
	main._on_menu_action("car_livery", {"car": "gt12", "id": "venom"})
	await _frames(4)
	var worn := func() -> Array: return page._livery_row.get_children().filter(func(c) -> bool: return c is PicCard).map(func(c) -> String: return c.get_meta("id"))
	_check("two bodies to pick from", page._body_row.visible and page._body_row.get_node("bodies").get_meta("buttons").size() == 2 and worn.call() == Liveries.STOCK, worn.call())
	page._body_row.get_node("bodies").get_meta("buttons")[1].pressed.emit()
	await _frames(4)
	_check("the other one, in the same colour", main.settings.gt12_livery == "gc_venom" and worn.call() == Liveries.EXTRA_BODIES.coupe.liveries.keys(), main.settings.gt12_livery)
	await _shot("2-car-body")
	page._body_row.get_node("bodies").get_meta("buttons")[0].pressed.emit()
	await _frames(4)
	_check("and back", main.settings.gt12_livery == "venom", main.settings.gt12_livery)
	page._pick_type(0)
	page._back.pressed.emit()
	_check("Back goes back", page.tab == page.TRACK)


func _row(title: String) -> Button:
	for b in page._setup_list.get_children():
		if b.get_meta("title") == title:
			return b
	return null


func _setups() -> void:
	var sheet = page.sheet
	sheet.saved = sheet.saved.filter(func(s) -> bool: return not str(s.name).begins_with("Fit test"))
	sheet.show_class("club")
	sheet.put_on(-1)
	page.go_tab(page.SETUP)
	await _frames()
	var base := str(CarSetup.baseline("club").name)
	_check("the baseline's ticked", _row(base).button_pressed and page._setup_list.get_child_count() == sheet.saved_for("club").size() + 1)
	_check("with its main settings", page._setup_rows.get_child_count() > 4, page._setup_rows.get_child_count())
	await _shot("3-setup")
	sheet.setups.club.name = "Fit test one"
	sheet.setups.club.punch = 14.0
	sheet.setups.club.front.camber = -2.5
	sheet._apply(sheet.setup)
	page.refresh()
	await _frames()
	_check("one that's not saved says so", page._setup_list.get_child(0).button_pressed and page._setup_list.get_child(0).get_meta("sub").text.begins_with("Not saved yet"), page._setup_list.get_child(0).get_meta("sub").text)
	_check("and what's different", page._setup_rows.get_child_count() == 2, page._setup_rows.get_child_count())
	_row(base).pressed.emit()
	await _frames()
	_check("it asks before losing it", page._ask.visible and sheet.changed_count("club") == 2)
	await _fits("setup, asking")
	await _shot("3-setup-asking")
	page._ask.find_child("save", true, false).pressed.emit()
	await _frames()
	_check("Save it first saves it, then swaps", sheet.changed_count("club") == 0 and sheet.saved.any(func(s) -> bool: return s.name == "Fit test one") and not page._ask.visible)
	_row("Fit test one").pressed.emit()
	await _frames()
	_check("a saved one goes straight on", sheet.changed_count("club") == 2 and float(main.setups.club.punch) == 14.0 and _row("Fit test one").button_pressed)
	_row(base).pressed.emit()
	await _frames()
	_check("and off again, without asking", sheet.changed_count("club") == 0 and not page._ask.visible)
	for cls: String in CarSetup.CLASSES: # (each has its own main settings to say)
		if CarPhysics.suits_track(cls, page._picked):
			page._set_pref("speed_class", cls)
			await _fits("setup, " + cls)
			_check("%s: %d settings, for its own class" % [cls, page._setup_rows.get_child_count()], page._setup_rows.get_child_count() > 3 and sheet.cls == cls)
	page._set_pref("speed_class", "club")


func _all_fit() -> void:
	for i in page.local_tracks.size():
		var t: Dictionary = page.local_tracks[i]
		if pictures != "" and not t.name in ["Cotswold", "Colchester"]: # (they're all tried without)
			continue
		page.go_tab(page.TRACK)
		page._pick(t)
		await _fits("%s, track" % t.name)
		for k in page.TYPES.size():
			if page._type_cards[k].disabled and page.tab == page.CAR:
				continue
			if not CarPhysics.suits_track(page.TYPES[k][2][0], t):
				continue
			page._pick_type(k)
			page.go_tab(page.CAR)
			await _fits("%s, %s" % [t.name, page.TYPES[k][0]])
			page.go_tab(page.SESSION)
			for mode in ["open", "timed", "race"]:
				page._set_pref("mode", mode)
				await _fits("%s, %s, %s" % [t.name, page.TYPES[k][0], mode])
		if str(t.name) == "Cotswold":
			page._set_pref("speed_class", "tour5")
			await _shot("4-session-1-5")
			page.go_tab(page.CAR)
			await _shot("2-car-1-5")
	page._pick_type(0)
	page._pick(page.local_tracks.filter(func(t) -> bool: return t.name == "Colchester")[0])
	page.go_tab(page.SESSION)
	await _shot("4-session")


func _remembered() -> void:
	_check("the track's remembered", main.settings.single.track == page._picked_key and page._picked_key.begins_with("local/"), main.settings.single.track)
	page._set_pref("source", "files")
	await _frames()
	_check("looking at another list doesn't lose it", page._picked.name == "Colchester", page._picked.name)
	# As it is when the game's next opened.
	page._picked = null
	page._picked_key = ""
	page._wanted_read = false
	page._set_pref("source", "local")
	_check("and picked again next time", page._picked.name == "Colchester", page._picked.name)
	page.prefs.track = "mine/not-read-yet"
	page._wanted_read = false
	page._picked = null
	page._picked_key = ""
	page.refresh()
	_check("until a website track's been read, there's one to drive", page._picked != null and not page._start.disabled)
	page._online.mine = [{"id": "not-read-yet", "name": "Club night", "trackLength": 10.0, "trackWidth": 8.0, "pieces": [], "owner": ""}]
	page.prefs.source = "mine"
	page._settle(page._online.mine, true)
	_check("then it's that one", page._picked.name == "Club night", page._picked.name)
	page._online.mine = null
	page._set_pref("source", "local")
	# A layout of the player's own: picked, changed and deleted.
	var l: Dictionary = OutdoorLayout.clean({"id": "fittest", "name": "Fit test", "track": "cmcc", "barriers": OutdoorLayout.standard("cmcc")})
	l["id"] = "fittest"
	DirAccess.make_dir_recursive_absolute(LayoutStore.DIR)
	var f := FileAccess.open(LayoutStore._path("fittest"), FileAccess.WRITE)
	f.store_string(JSON.stringify(l))
	f.close()
	page.layouts_changed()
	page.show_layout("fittest")
	await _frames(4)
	_check("a layout just made is picked", str(page._picked.name).contains("Fit test") and page._delete_layout.visible and page._edit_layout.text == "Change it", page._picked.name)
	await _fits("my layouts")
	await _shot("1-layouts")
	page._delete_layout_pressed()
	page._delete_layout_pressed()
	await _frames(4)
	_check("and once it's deleted another is", page._picked != null and not str(page._picked.name).contains("Fit test"), page._picked)
	page._set_pref("source", "local")
	# A long list's made a bit at a time.
	var many: Array = []
	for i in 130:
		many.append({"id": str(i), "name": "Club track %d" % i, "trackLength": 20.0, "trackWidth": 12.0, "pieces": main.tracks[0].pieces, "owner": "A driver with a long name"})
	page._online.public = many
	page.go_tab(page.TRACK)
	page.prefs.source = "public"
	page.client = Account.new()
	page.refresh()
	await _frames(4)
	_check("130 public tracks: only the first are made", page._grid.get_child_count() in [24, 48], page._grid.get_child_count())
	await _shot("1-public")
	var made: int = page._grid.get_child_count() # (24, or 48 if the list before was left scrolled down)
	page._scroll.scroll_vertical = 1100
	await _frames(4)
	_check("then more as they're scrolled to", page._grid.get_child_count() > made and page._grid.get_child_count() < 130, page._grid.get_child_count())
	page._search.text = "track 77"
	page._fill_list()
	await _frames(4)
	_check("a search finds one", page._shown.size() == 1 and page._grid.get_child_count() == 1)
	page._grid.get_child(0).pressed.emit()
	page._search.text = ""
	page._fill_list()
	_check("Leaderboard is for the website's tracks", page._board.visible)
	page.client.free()
	page.client = main.client
	page._online.public = null
	page._set_pref("source", "local")
	page._pick(page.local_tracks[0])


class Account extends Node:
	var uid := "a"

	func is_signed_in() -> bool:
		return true

	func fetch_layouts(_which: String) -> Dictionary:
		return {"layouts": [], "error": ""}

	func fetch_tracks(_which: String) -> Dictionary:
		return {"tracks": [], "error": ""}


func _hosting() -> void:
	var asked: Array = []
	var hear := func(what: String, arg) -> void:
		if what != "prefs":
			asked.append([what, arg])
	page.request.disconnect(menu._on_single_request)
	page.request.connect(hear)
	page.go_tab(page.SESSION)
	page._set_pref("mode", "race")
	page._start.pressed.emit()
	_check("Race asks for a race on that track", asked[0][0] == "start" and asked[0][1].track == page._picked and asked[0][1].mode == "race" and asked[0][1].speed_class == page.speed_class(), asked[0][0])
	menu._on_multi_request("host", null)
	await _frames()
	_check("hosting: only the track and the car", page.tab == 0 and page._tab_buttons.filter(func(b) -> bool: return b.visible).size() == 2 and page._start.text == "Host room")
	await _fits("hosting, track")
	await _shot("5-hosting")
	page._next.pressed.emit()
	await _fits("hosting, car")
	_check("no Next after the car", not page._next.visible)
	page._start.pressed.emit()
	_check("Host room hosts", asked[-1][0] == "host", asked[-1][0])
	page.request.disconnect(hear)
	page.request.connect(menu._on_single_request)

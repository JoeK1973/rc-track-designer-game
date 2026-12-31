## The track lists' headings: A to Z, Z to A and newest, on every page that has them, by real clicks.
##   godot --headless --xr-mode off --path . --script res://tools/track_order_test.gd -- --desktop --no-update
## With --pictures=C:/somewhere (and no --headless) it saves what it saw.
## (Runs the game itself: give config/name a name with "dev" in it first.)
extends SceneTree

const TrackOrder = preload("res://scripts/track_order.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")

var failed := 0
var pictures := ""
var main
var menu


## Signed in, with nothing real behind it.
class Account extends Node:
	var uid := "me"
	var username := "Sam"
	var layouts: Array = []
	var tracks: Array = []
	func is_signed_in() -> bool: return true
	func fetch_layouts(_which: String) -> Dictionary:
		await Engine.get_main_loop().process_frame
		return {"layouts": layouts, "error": ""}
	func fetch_tracks(_which: String) -> Dictionary:
		await Engine.get_main_loop().process_frame
		return {"tracks": tracks, "error": "", "cached": false}


func _init() -> void:
	_run.call_deferred()


func check(what: String, ok: bool, got = "") -> void:
	print(("ok    " if ok else "FAIL  ") + what + ("" if ok else "   got: %s" % [got]))
	if not ok:
		failed += 1


func _frames(n := 5) -> void:
	for i in n:
		await process_frame


func _shot(what: String) -> void:
	if pictures == "":
		return
	await _frames(12)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [pictures, what])


## Presses a heading where it's drawn.
func _click(b: Button) -> void:
	await _frames()
	var at := b.get_global_rect().get_center()
	for press in [0, 1, 2]:
		var e: InputEventMouse = InputEventMouseMotion.new() if press == 0 else InputEventMouseButton.new()
		if press != 0:
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = press == 1
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await _frames(2)


func _in_order(names: Array, down := false) -> bool:
	for i in names.size() - 1:
		var c: int = str(names[i]).naturalnocasecmp_to(str(names[i + 1]))
		if (c < 0 if down else c > 0):
			return false
	return names.size() > 1


func _run() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).contains("dev"):
		check("run this with a test config/name", false)
		quit(1)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pictures="):
			pictures = a.trim_prefix("--pictures=")
			DirAccess.make_dir_recursive_absolute(pictures)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TrackOrder.PATH))
	var names := ["Track 10", "beta", "Track 2", "Alpha", "Beta"]
	var same := func(n) -> String: return n
	check("A to Z: capitals don't matter, 2 before 10", TrackOrder.by_name(names, same) == ["Alpha", "beta", "Beta", "Track 2", "Track 10"], TrackOrder.by_name(names, same))
	check("Z to A", TrackOrder.by_name(names, same, true) == ["Track 10", "Track 2", "beta", "Beta", "Alpha"], TrackOrder.by_name(names, same, true))
	check("the list given isn't changed", names[0] == "Track 10")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(30)
	menu = main.menu
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 860)
	await _frames(6)
	await _single()
	await _layouts()
	await _designer()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TrackOrder.PATH))
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)


func _single() -> void:
	menu.welcome(2)
	main._set_menu(true, "home")
	menu._go_single()
	var p = menu._single
	p._set_pref("source", "local")
	var first := str(p._selected_track().name)
	check("the track picked for a new player is still the first one", first == str(p.local_tracks[0].name), first)
	p._toggle_browser()
	await _frames()
	var listed := func() -> Array: return p._shown.map(func(t) -> String: return t.name)
	# (each group in order, the UK's first)
	var grouped := func(down: bool) -> bool:
		var home: Array = p._shown.filter(func(t) -> bool: return TrackLoader.country(t) == "")
		var abroad: Array = p._shown.filter(func(t) -> bool: return TrackLoader.country(t) != "")
		return p._shown == home + abroad and [home, abroad].all(func(g: Array) -> bool: return _in_order(g.map(func(t) -> String: return t.name), down))
	check("outdoor tracks start A to Z (%d)" % p._shown.size(), grouped.call(false) and p._shown.size() == p.local_tracks.size(), listed.call())
	check("and the rows say the same, with the country of those abroad", range(p._shown.size()).all(func(i) -> bool:
		var where := TrackLoader.country(p._shown[i])
		return p._list.get_item_text(p._row(i)).begins_with(p._shown[i].name + (", " + where if where != "" else "") + "   ")))
	var headings: Array = range(p._list.item_count).filter(func(i) -> bool: return not p._list.is_item_selectable(i)).map(func(i) -> String: return p._list.get_item_text(i))
	check("headings over the UK's and the rest, if there are any abroad", headings == (["UK", "International"] if p._shown.any(func(t) -> bool: return TrackLoader.country(t) != "") else []), headings)
	check("no Newest there", not p._order._newest.visible)
	check("several rows show", p._list.size.y > 200.0, p._list.size)
	await _shot("1-single-a-to-z")
	await _click(p._order._name)
	check("a click: Z to A", grouped.call(true) and p._order._name.get_node("arrow").down, listed.call())
	check("the same track is still picked", str(p._selected_track().name) == first, p._selected_track().name)
	check("and it shows the top of the list", p._list.get_v_scroll_bar().value == 0.0, p._list.get_v_scroll_bar().value)
	await _shot("2-single-z-to-a")
	check("remembered", JSON.parse_string(FileAccess.get_file_as_string(TrackOrder.PATH)) == {"single": "za"})
	TrackOrder._saved = null
	p.refresh()
	check("and still so when the game's next opened", grouped.call(true))
	p._list.select(p._row(0))
	p._show_track()
	check("a click on a row picks what it says", str(p._selected_track().name) == str(p._shown[0].name) and p._name.text == str(p._shown[0].name).to_upper(), p._name.text)
	await _click(p._order._name)
	check("again: A to Z", grouped.call(false))
	p._toggle_browser()


func _layouts() -> void:
	var acc := Account.new()
	root.add_child(acc)
	for n in [["Zigzag", "cmcc"], ["Ampersand", "ulster"], ["Middle", "snetterton"]]: # (newest first)
		acc.layouts.append(OutdoorLayout.clean({"id": n[0], "name": n[0], "track": n[1], "barriers": OutdoorLayout.standard(n[1]), "owner": "Alex", "public": true}))
	var p = menu._layouts
	p.client = acc
	p._public = true
	main._set_menu(true, "layouts")
	await _frames(8)
	var sorters: Array = p.find_children("sort", "", true, false)
	var tiles: Array = p.find_children("cmcc", "", true, false)[0].get_parent().get_children()
	var titles := func() -> Array: return p.find_children("cmcc", "", true, false)[0].get_parent().get_children().map(func(t) -> String: return t.get_meta("title").text)
	check("the editor's tracks A to Z (%d)" % tiles.size(), _in_order(titles.call()), titles.call())
	await _shot("3-layout-editor")
	await _click(sorters[0]._name)
	check("and Z to A", _in_order(titles.call(), true), titles.call())
	var rows := func() -> Array: return p._list.get_children().map(func(r) -> String: return r.get_child(0).text.get_slice(" ", 0))
	check("its layouts start newest first", rows.call() == ["Zigzag", "Ampersand", "Middle"], rows.call())
	await _click(p._order._name)
	check("then A to Z", rows.call() == ["Ampersand", "Middle", "Zigzag"], rows.call())
	await _click(p._order._newest)
	check("and newest again", rows.call() == ["Zigzag", "Ampersand", "Middle"], rows.call())
	var q = menu._public_layouts
	q.client = acc
	q._found = null
	main._set_menu(true, "public_layouts")
	await _frames(8)
	var cards := func() -> Array: return q._grid.get_children().map(func(c) -> String: return c.get_meta("id"))
	check("Public Layouts start newest first", cards.call() == ["Zigzag", "Ampersand", "Middle"], cards.call())
	await _click(q._order._name)
	check("A to Z", cards.call() == ["Ampersand", "Middle", "Zigzag"], cards.call())
	await _shot("4-public-layouts")
	await _click(q._order._name)
	check("Z to A", cards.call() == ["Zigzag", "Middle", "Ampersand"], cards.call())
	var s = menu._single
	s.client = acc
	acc.tracks = [{"name": "Newest one", "trackLength": 10.0, "trackWidth": 8.0, "pieces": [], "owner": ""}, {"name": "Attic", "trackLength": 9.0, "trackWidth": 8.0, "pieces": [], "owner": ""}]
	main._set_menu(true, "home")
	menu._go_single()
	s._set_pref("source", "mine")
	await _frames(8)
	s._toggle_browser()
	await _frames()
	var mine := func() -> Array: return s._shown.map(func(t) -> String: return t.name)
	check("your website tracks A to Z", mine.call() == ["Attic", "Newest one"], mine.call())
	await _shot("6-my-tracks")
	await _click(s._order._newest)
	check("or newest first", mine.call() == ["Newest one", "Attic"], mine.call())
	s._set_pref("source", "layouts")
	await _frames()
	for source: String in s.SOURCES:
		s._set_pref("source", source)
		await _frames()
		check("%s fits the panel" % source, s.get_combined_minimum_size().x <= s.get_parent().size.x + 0.5, [s.get_combined_minimum_size().x, s.get_parent().size.x])
	s._set_pref("source", "layouts")
	s._delete_layout.text = "Really delete it?"
	await _frames()
	check("and when it asks before deleting", s.get_combined_minimum_size().x <= s.get_parent().size.x + 0.5)
	s._delete_layout.text = "Delete"
	await _shot("7-layouts")
	s._set_pref("source", "local")
	var here: Array = s._shown.filter(func(t) -> bool: return TrackLoader.country(t) == "").map(func(t) -> String: return t.name)
	var abroad: Array = s._shown.filter(func(t) -> bool: return TrackLoader.country(t) != "").map(func(t) -> String: return t.name)
	check("the outdoor tracks have no dates, so A to Z, the UK's first", mine.call() == here + abroad and _in_order(here) and _in_order(abroad), mine.call())


func _designer() -> void:
	main._open_designer()
	await _frames(8)
	var d = main.designer
	var acc := Account.new()
	root.add_child(acc)
	acc.tracks = [{"id": "1", "name": "Newest one", "trackLength": 10.0, "trackWidth": 8.0}, {"id": "2", "name": "Attic", "trackLength": 9.0, "trackWidth": 8.0}]
	d.client = acc
	d._show_open()
	d._open_tabs.current_tab = 1
	await _frames(8)
	var page: Control = d._open_tabs.get_current_tab_control()
	var list: ItemList = page.find_children("*", "ItemList", true, false)[0]
	var rows := func() -> Array: return range(list.item_count).map(func(i) -> String: return list.get_item_text(i).get_slice("   ", 0))
	check("the designer's website tracks A to Z", rows.call() == ["Attic", "Newest one"], rows.call())
	page.get_meta("order")._name.pressed.emit()
	check("Z to A", rows.call() == ["Newest one", "Attic"], rows.call())
	check("what opens is what the row says", page.get_meta("items")[0].name == "Newest one")
	await _shot("5-designer-open")
	d._open_tabs.current_tab = 0
	await _frames()
	check("this computer's list opens too", (d._open_tabs.get_current_tab_control().get_child(2).get_child(0) as Label).text.contains("computer"))
	d._open_dialog.hide()

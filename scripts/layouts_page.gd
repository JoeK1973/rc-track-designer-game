## Main menu → Layout editor: start a new layout on any outdoor track with
## loose barriers (every one in OutdoorLayout.TRACKS), carry on with one of
## yours, or copy one that somebody has shared.
extends VBoxContainer

## "back", "edit" ({track, mine}), "deleted"
signal request(what: String, arg)

const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const LayoutStore = preload("res://scripts/layout_store.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const TrackOrder = preload("res://scripts/track_order.gd")
const DIM := Color(0.62, 0.64, 0.68)

var client # FirebaseClient
var _bases := {} # track name -> its menu entry
var _public := false # which list is showing
var _found := {"mine": false, "public": null} # asked for online yet?
var _loading := ""
var _error := ""
var _asked := 0 # so an answer for another account, or an older one, is dropped
var _which: PanelContainer
var _list: VBoxContainer
var _order: TrackOrder # of the layouts
var _status: Label


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	UiStyle.header(self, "Layout editor", "road", func() -> void: request.emit("back", null))
	var above := HBoxContainer.new()
	add_child(above)
	var start := UiStyle.section("Start a new layout", 16)
	start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	above.add_child(start)
	var tile_order := TrackOrder.new()
	tile_order.setup("layout_tracks")
	above.add_child(tile_order)
	var tracks := GridContainer.new()
	tracks.add_theme_constant_override("h_separation", 14)
	tracks.add_theme_constant_override("v_separation", 14)
	var all := TrackLoader.outdoor_tracks().filter(func(t) -> bool: return OutdoorLayout.track_of(t) != "")
	if all.size() <= 12:
		add_child(tracks)
	else: # (more than fit: they scroll, with half a row showing that there are more)
		var hold := ScrollContainer.new()
		hold.custom_minimum_size.y = 486
		hold.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		add_child(hold)
		hold.add_child(tracks)
	# In rows of up to four, so that the names can be read.
	tracks.columns = clampi(all.size(), 3, 4)
	var wide := 246.0 if tracks.columns == 3 else 181.0
	var titles: Array = []
	var tiles := {} # its place in the list -> its tile
	for t in all:
		var name := OutdoorLayout.track_of(t)
		var own: bool = not t.has("layout") # (else one of its club's other layouts, to copy)
		if own:
			_bases[name] = t
		var title := str(t.name)
		var what := "Move the %s" % OutdoorLayout.piece(name, 2)
		if title.contains(": "): # ("Mendip Raceway: Standard" is too long for a tile)
			what = "%s layout" % title.get_slice(": ", 1)
			title = title.get_slice(" ", 0).trim_suffix(":")
		title = title.trim_suffix(" Racing Centre").trim_suffix(" Arena")
		var b := UiStyle.tile(tracks, title, what, "road",
			"res://assets/layouts/%s.png" % name, func() -> void: request.emit("edit", {"track": t, "mine": false}), Vector2(wide, 180 if all.size() <= 4 else 128))
		b.name = name if own else "%s %s" % [name, t.layout.name]
		tiles[all.find(t)] = b
		titles.append(b.get_meta("title"))
	var smallest: int = titles.map(func(l: Label) -> int: return l.get_theme_font_size("font_size")).min()
	for l: Label in titles: # (all the same size)
		l.add_theme_font_size_override("font_size", smallest)
	var arrange := func() -> void:
		for i in tile_order.sorted(tiles.keys(), func(k) -> String: return str(all[k].name)):
			tracks.move_child(tiles[i], -1)
	arrange.call()
	tile_order.changed.connect(arrange)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	var title := UiStyle.section("Or open one", 16)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	_order = TrackOrder.new()
	_order.setup("layouts", true, "new")
	_order.changed.connect(_fill)
	row.add_child(_order)
	_which = UiStyle.segmented(["My layouts", "Public Layouts"], func(i: int) -> void:
		_public = i == 1
		refresh())
	row.add_child(_which)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 17)
	_status.add_theme_color_override("font_color", DIM)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)


## Another account, or none: what was found online is no use.
func clear_online() -> void:
	_asked += 1
	_loading = ""
	_error = ""
	_found = {"mine": false, "public": null}
	if is_visible_in_tree():
		refresh()


## One was saved or deleted: it may have been shared.
func layouts_changed() -> void:
	_found.public = null


## Shows what's on this computer at once, then what's online (each list is
## only asked for once).
func refresh() -> void:
	UiStyle.segmented_select(_which, 1 if _public else 0)
	_fill()
	var key := "public" if _public else "mine"
	if client == null or not client.is_signed_in() or _loading == key:
		return
	if (_found.public != null) if _public else _found.mine:
		return
	_asked += 1
	var asked := _asked
	_loading = key
	_error = ""
	_fill()
	var r: Dictionary = await client.fetch_layouts(key)
	if not is_instance_valid(self) or asked != _asked:
		return
	_loading = ""
	_error = r.error
	if r.error == "":
		if key == "mine":
			LayoutStore.merge(r.layouts, client.uid)
			_found.mine = true
		else:
			_found.public = r.layouts
	_fill()


func _fill() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var signed_in: bool = client != null and client.is_signed_in()
	var all: Array = LayoutStore.list() if not _public else (_found.public if _found.public != null else [])
	all = all.filter(func(l) -> bool: return _bases.has(l.track))
	if _loading == ("public" if _public else "mine"):
		_status.text = "Loading…"
	elif _public and not signed_in:
		_status.text = "Sign in from the main menu to see the layouts other players have shared."
	elif _error != "":
		_status.text = _error
	elif all.is_empty():
		_status.text = "Nobody has shared a layout yet." if _public else "None yet: click a track above to make your first."
	elif _public:
		_status.text = "Copying one makes your own version to change. Theirs stays as it is."
	else:
		_status.text = "To race one, pick it in Single player, under Layouts."
	for l in _order.sorted(all, func(l) -> String: return str(l.name)):
		_add_row(l)


func _add_row(l: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_list.add_child(row)
	var name := Label.new()
	name.text = "%s   ·   %s" % [l.name if str(l.name) != "" else "(no name)", str(_bases[l.track].name).get_slice(": ", 0)]
	if l.get("reverse", false):
		name.text += "   ·   reverse"
	if _public and str(l.owner) != "":
		name.text += "   ·   by " + str(l.owner)
	elif not _public and l.public:
		name.text += "   ·   shared"
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text = true
	row.add_child(name)
	var public := _public
	_button("Copy it" if public else "Change it", func() -> void:
		request.emit("edit", {"track": OutdoorLayout.entry(_bases[l.track], l), "mine": not public}), row)
	if not public:
		var del: Button = _button("Delete", Callable(), row)
		del.pressed.connect(_delete.bind(l, del))


func _button(text: String, on_press: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 18)
	if on_press.is_valid():
		b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _delete(l: Dictionary, b: Button) -> void:
	if b.text == "Delete":
		b.text = "Really delete it?"
		return
	b.disabled = true
	var gone: bool = await LayoutStore.delete(l, client)
	if not is_instance_valid(self):
		return
	if gone:
		layouts_changed()
		request.emit("deleted", l.id)
	_fill()
	if not gone:
		_status.text = "It's in your profile and couldn't be deleted there: sign in and check your connection."

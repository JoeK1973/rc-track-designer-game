## Main menu → Public Layouts: every outdoor layout players have shared, with
## its picture, to race or (on the monitor) to copy into the layout editor.
extends VBoxContainer

## "back", "sign_in", "race" ({layouts, id}), "edit" ({track, mine})
signal request(what: String, arg)

const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const TrackOrder = preload("res://scripts/track_order.gd")
const AT_ONCE := 12 # cards; more with a button, so that hundreds don't cost anything
const COLUMNS := 3

var client # FirebaseClient
var can_copy := true # (the layout editor is on the monitor only)

var _bases := {} # track name -> its menu entry
var _found = null # layouts, the newest first (null: not asked for yet)
var _loading := false
var _error := ""
var _asked := 0 # so an answer for another account, or an older one, is dropped
var _track := "" # only this track's ("" = all)
var _most := AT_ONCE
var _tracks: OptionButton
var _search: LineEdit
var _refresh: Button
var _sign_in: Button
var _status: Label
var _order: TrackOrder
var _scroll: ScrollContainer
var _grid: GridContainer
var _more: Button


## The track from above with the layout's barriers on it.
class Picture extends Control:
	static var _small := {} # track name -> its picture, at about this size (the editor's is far bigger)

	var layout := {}
	var start_line := {}

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	static func small(name: String) -> Texture2D:
		if not _small.has(name):
			var image: Image = load("%s/%s.png" % [OutdoorLayout.DIR, name]).get_image()
			if image.is_compressed():
				image.decompress()
			var wide := mini(640, image.get_width())
			image.resize(wide, maxi(1, roundi(float(image.get_height()) * wide / image.get_width())), Image.INTERPOLATE_LANCZOS)
			image.generate_mipmaps()
			_small[name] = ImageTexture.create_from_image(image)
		return _small[name]

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.045, 0.06))
		var metres := OutdoorLayout.size_of(layout.track)
		var k := minf(size.x / metres.x, size.y / metres.y)
		var origin := (size - metres * k) / 2.0
		draw_texture_rect(small(layout.track), Rect2(origin, metres * k), false, Color(0.72, 0.72, 0.74))
		for b in layout.barriers:
			var run := PackedVector2Array()
			for p in OutdoorLayout.run_of(b, layout.track):
				run.append(origin + p * k)
			if run.size() > 1:
				draw_polyline(run, Color(0, 0, 0, 0.6), 4.5, true)
				draw_polyline(run, Color(1.0, 0.8, 0.15), 2.5, true)
		if start_line.has("a"):
			var a := origin + Vector2(start_line.a[0], start_line.a[1]) * k
			var b := origin + Vector2(start_line.b[0], start_line.b[1]) * k
			draw_line(a, b, UiStyle.ACCENT, 2.5, true)
			# Which way round.
			var d := Vector2.from_angle(float(start_line.dir))
			var n := d.orthogonal() * 5.0
			var tip := (a + b) / 2.0 + d * 13.0
			draw_colored_polygon(PackedVector2Array([tip, tip - d * 9.0 + n, tip - d * 9.0 - n]), UiStyle.ACCENT)


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	UiStyle.header(self, "Public Layouts", "users", func() -> void: request.emit("back", null))
	for t in TrackLoader.outdoor_tracks():
		if OutdoorLayout.track_of(t) != "" and not t.has("layout"):
			_bases[OutdoorLayout.track_of(t)] = t
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	add_child(tools)
	_tracks = UiStyle.select(func(i: int) -> void:
		_track = str(_tracks.get_item_metadata(i))
		_from_the_top(), 250)
	tools.add_child(_tracks)
	_search = LineEdit.new()
	_search.placeholder_text = "Search by layout or creator"
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t: String) -> void: _from_the_top())
	tools.add_child(_search)
	_refresh = _button("Refresh", func() -> void:
		_found = null
		refresh(), tools)
	_refresh.icon = UiStyle.icon("refresh")
	_sign_in = _button("Sign in…", func() -> void: request.emit("sign_in", null), tools)
	_sign_in.icon = UiStyle.icon("login")
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 17)
	_status.add_theme_color_override("font_color", UiStyle.DIM)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var under := HBoxContainer.new()
	under.add_theme_constant_override("separation", 12)
	add_child(under)
	under.add_child(_status)
	_order = TrackOrder.new()
	_order.setup("public_layouts", true, "new")
	_order.changed.connect(_from_the_top)
	under.add_child(_order)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	add_child(_scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 12)
	_scroll.add_child(col)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	col.add_child(_grid)
	_more = _button("Show more", func() -> void:
		_most += AT_ONCE
		_fill(), col)
	_more.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


func _button(text: String, on_press: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


## Another account, or none: what was found is no use.
func clear_online() -> void:
	_asked += 1
	_loading = false
	_error = ""
	_found = null
	if is_visible_in_tree():
		refresh()


## One was saved or deleted: it may have been shared. (Asked for again when
## the page is next opened.)
func layouts_changed() -> void:
	_asked += 1
	_loading = false
	_found = null


func _signed_in() -> bool:
	return client != null and client.is_signed_in()


## Shows the page's list, asking for it only once (until Refresh).
func refresh() -> void:
	if not _signed_in() or _loading or _found != null:
		_fill()
		return
	_asked += 1
	var asked := _asked
	_loading = true
	_error = ""
	_fill()
	var r: Dictionary = await client.fetch_layouts("public")
	if not is_instance_valid(self) or asked != _asked:
		return
	_loading = false
	_error = r.error
	if r.error == "":
		_found = r.layouts.filter(func(l) -> bool: return _bases.has(l.track))
	_fill()


func _from_the_top() -> void:
	_most = AT_ONCE
	_scroll.scroll_vertical = 0
	_fill()


## The tracks somebody has shared a layout of, and how many.
func _fill_tracks(all: Array) -> void:
	_tracks.clear()
	_tracks.add_item("All tracks (%d)" % all.size())
	_tracks.set_item_metadata(0, "")
	for name in TrackOrder.by_name(_bases.keys(), _track_name):
		var n := all.filter(func(l) -> bool: return l.track == name).size()
		if n > 0:
			_tracks.add_item("%s (%d)" % [_track_name(name), n])
			_tracks.set_item_metadata(-1, name)
			if name == _track:
				_tracks.select(_tracks.item_count - 1)
	if _tracks.selected <= 0:
		_track = ""
		_tracks.select(0)


func _track_name(name: String) -> String:
	return str(_bases[name].name).get_slice(": ", 0)


func _fill() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	var signed_in := _signed_in()
	var all: Array = _found if signed_in and _found != null else []
	if signed_in and _found != null:
		_fill_tracks(all)
	_tracks.visible = not all.is_empty()
	_search.visible = not all.is_empty()
	_order.visible = not all.is_empty()
	_refresh.visible = signed_in
	_refresh.disabled = _loading
	_sign_in.visible = not signed_in
	var q := _search.text.strip_edges().to_lower()
	var shown := all.filter(func(l) -> bool:
		return (_track == "" or l.track == _track) and (q == "" or str(l.name).to_lower().contains(q) or str(l.owner).to_lower().contains(q)))
	if not signed_in:
		_status.text = "Sign in with your RC Track Designer account to see the layouts other players have shared for the outdoor tracks."
	elif _loading:
		_status.text = "Loading…"
	elif _error != "":
		_status.text = _error
	elif all.is_empty():
		_status.text = "Nobody has shared a layout yet. To share one of yours, open it in the Layout editor, turn on Public Layouts and press Save."
	elif shown.is_empty():
		_status.text = "None match."
	else:
		_status.text = "Layouts players have made for the outdoor tracks."
	for l in _order.sorted(shown, func(l) -> String: return str(l.name)).slice(0, _most):
		_card(l)
	_more.visible = shown.size() > _most
	_more.text = "Show more (%d left)" % (shown.size() - _most)


func _card(l: Dictionary) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.card_style(10))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta("id", l.id)
	_grid.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	card.add_child(col)
	var track := OutdoorLayout.entry(_bases[l.track], l)
	var pic := Picture.new()
	pic.layout = l
	pic.start_line = track.get("start_line", {})
	pic.custom_minimum_size = Vector2(0, 124)
	col.add_child(pic)
	var name := _line(l.name if str(l.name) != "" else "(no name)", 20, Color.WHITE, col)
	name.add_theme_font_override("font", UiStyle.FONT_BOLD)
	_line(_track_name(l.track) + (" · in reverse" if l.get("reverse", false) else ""), 16, UiStyle.ACCENT_TEXT, col)
	_line("by " + (str(l.owner) if str(l.owner) != "" else "a player"), 16, UiStyle.DIM, col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	var race := _button("Race it", func() -> void: request.emit("race", {"layouts": _found, "id": l.id}), row)
	race.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if can_copy:
		var copy := _button("Copy it", func() -> void: request.emit("edit", {"track": track, "mine": false}), row)
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.tooltip_text = "Makes your own version to change in the layout editor. Theirs stays as it is."


func _line(text: String, font_size: int, color: Color, parent: Control) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	parent.add_child(l)
	return l

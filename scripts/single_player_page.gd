## Single player: four tabs, in the order you'd choose things in (Joe, 31 Dec 2026): the track, the car
## (its type, class and livery), its setup, and the session. Next and Back step through them, a click on a tab
## goes straight there, and the button that starts it is on them all: everything's remembered from last time.
## Hosting an online room is the first two of them. A page of the in-app menu, so it works on the desktop and
## on the VR panel, which can't grow: tools/single_fit_test.gd checks that it all fits.
extends VBoxContainer

const CarPhysics = preload("res://scripts/car_physics.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const AiDriver = preload("res://scripts/ai_driver.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const LayoutStore = preload("res://scripts/layout_store.gd")
const TrackOrder = preload("res://scripts/track_order.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const SetupSheet = preload("res://scripts/setup_sheet.gd")
const Liveries = preload("res://scripts/liveries.gd")
const Pits = preload("res://scripts/pits.gd")
const Battery = preload("res://scripts/battery.gd")
const Cards = preload("res://scripts/cards.gd")
const PicCard = preload("res://scripts/pic_card.gd")

## "start" ({track, mode, minutes, speed_class, ghost, ai, skill, race_laps, race_minutes (0: it's over laps),
## leaderboard (a website track: laps count for its lap records)}), "leaderboard" (track), "host" (the same, to host an
## online room), "change_track" (the same, for the room we're hosting), "prefs" (the choices, to remember), "open_file", "sign_in",
## "setup", "shared_setups", "tests" (Test mode's settings), "lap_times", "back", "home", "layout" ({track, mine}: make or change an outdoor layout),
## "car_livery" ({car, id}), "liveries" (the Livery Viewer).
signal request(what: String, arg)

const SOURCES := {"local": "Outdoor tracks", "layouts": "Layouts", "files": "My designs", "mine": "My tracks", "public": "Public tracks"}
const DIM := Color(0.62, 0.64, 0.68)
const MOST_MINUTES := 60 # of timed practice
## How long a race can be: [laps, or 0], [0, or minutes].
const LENGTHS := [[3, 0], [5, 0], [8, 0], [10, 0], [15, 0], [20, 0], [30, 0], [50, 0], [100, 0], [0, 5], [0, 10], [0, 15], [0, 20], [0, 30], [0, 45], [0, 60]]
const TANKS := [0, 5, 10, 15, 20, 30] # minutes (0: no refuelling)
const AI_COUNTS := [1, 2, 3, 4, 5]
const MODES := [["open", "Open practice", "road", "As long as you like"], ["timed", "Timed practice", "stopwatch", "Against the clock"], ["race", "Race", "flag", "Against the computer"]]
## The types of car: name, what it is, its classes (with more than one, a drop-down picks).
const TYPES := [
	["Touring car", "Four-wheel drive", ["beginner", "club", "pro", "modified"]],
	["Frontie", "", ["frontie"]],
	["MTC", "", ["mtc"]],
	["Formula", "Rear-wheel drive", ["f1", "classic"]],
	["1:5 petrol", "8 outdoor tracks", ["tc5", "hatch5", "tour5"]],
	["1:12 Pan car", "Rear-wheel drive", ["lmp12", "gt12", "gt12evo", "lmgt3", "mini", "miniclub"]],
]
const TABS := ["Track", "Car", "Setup", "Session"]
enum {TRACK, CAR, SETUP, SESSION}
const ACROSS := 4 # track cards
const AT_ONCE := 24 # made at a time, more as they're scrolled to

var client # FirebaseClient
var sheet: SetupSheet # the menu's: it has every class's setup, and the saved ones
var local_tracks: Array = [] # the outdoor tracks
var designs: Array = [] # from the track designer, and the open file's tracks
var liveries := {} # each car's: its id -> the livery's
var can_share := false: # setups
	set(yes):
		can_share = yes
		if _shared != null:
			_shared.visible = yes
var prefs := {"source": "local", "mode": "open", "minutes": 5, "speed_class": "club", "ghost": true, "ghost_of": "session", "ai": 3, "skill": "medium", "race_laps": 5, "race_minutes": 0, "fuel": 0, "battery": false, "track": ""}
## Picking the track for an online room: Start becomes "Host room".
var host_mode := false
## ... for a race meeting: hosting opens straight into the meeting setup.
var meeting := false
## ... for the room we're already hosting, which moves to it.
var changing := false
var tab := TRACK
## Test mode: the same, with its settings a press away, and laps that don't count.
var testing := false
var tester # Tester

var _online := {"mine": null, "public": null} # fetched lists (null = not yet)
## Outdoor layouts, as tracks: your own (here and in your profile) and
## everyone's Public Layouts (null = not fetched yet).
var _layouts := {"mine": null, "public": null}
var _layouts_public := false # which of the two is listed
var _layouts_loading := ""
var _layouts_error := ""
var _picked = null # the track to drive, whichever list is showing
var _picked_key := "" # "<list>/<which>" (_key)
var _wanted := "" # the one to pick as soon as it's listed
var _wanted_read := false # last time's has been looked for
var _shown: Array = [] # tracks in the list, in order
var _cards: Array[PicCard] = [] # one each, as far as they've been made
var _abroad := -1 # where the ones outside the UK start in it (-1: it isn't in two parts)
var _made := "" # what the cards were made for
var _loading := ""
var _status_text := ""
var _last_class := {} # the class last picked of a type (its place in TYPES)
var _liveries_made := ""
var _asking := -2 # the saved setup (-1: the baseline) to use once it's said that this one can go

var _top: HBoxContainer # the header
var _leave: Button
var _tab_buttons: Array[Button] = []
var _pages: Array[Control] = []
# Track
var _sources: PanelContainer
var _order: TrackOrder
var _search: LineEdit
var _open_file: Button
var _refresh: Button
var _sign_in: Button
var _which_layouts: PanelContainer
var _scroll: ScrollContainer
var _grid: GridContainer
var _status: Label
var _name: Label
var _details: Label
var _edit_layout: Button
var _delete_layout: Button
var _board: Button
# Car
var _type_cards: Array[PicCard] = []
var _class_row: HBoxContainer
var _livery_row: HBoxContainer
var _body_row: HBoxContainer # which body, for a car with more than one
var _bodies_made := ""
var _worn := {} # body -> the livery it last had on
var _livery_scroll: ScrollContainer
# Setup
var _setup_list: VBoxContainer
var _setup_title: Label
var _setup_rows: VBoxContainer
var _setup_name: Label
var _setup_note: Label
var _ask: VBoxContainer
var _ask_text: Label
var _shared: Button
# Session
var _mode_buttons := {}
var _options_title: Label
var _laps_row: HBoxContainer
var _length: OptionButton
var _ai_row: HBoxContainer
var _ai_count: Label
var _skill_row: HBoxContainer
var _skill: PanelContainer
var _minutes_row: HBoxContainer
var _minutes: SpinBox
var _fuel_row: HBoxContainer
var _tank: Label
var _battery_row: HBoxContainer
var _battery: TextureButton
var _ghost_row: HBoxContainer
var _ghost: PanelContainer
var _tests_note: Label
var _sum_track: PicCard
var _sum_car: PicCard
var _sum_title: Label
var _sum_text: Label
# Bottom
var _back: Button
var _tests: Button
var _next: Button
var _start: Button


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_top = UiStyle.header(self, "Single player", "steering-wheel", func() -> void: request.emit("back" if host_mode else "home", null))
	_leave = _top.get_child(-1)
	_build_tabs()
	_build_track()
	_build_car()
	_build_setup()
	_build_session()
	_build_bottom()
	refresh()


# --- Tabs ------------------------------------------------------------------------------

func _build_tabs() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	for i in TABS.size():
		var b := _choice("", "", func() -> void: go_tab(i))
		b.custom_minimum_size = Vector2(0, 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_two_lines(b, "%d  %s" % [i + 1, TABS[i].to_upper()], "")
		row.add_child(b)
		_tab_buttons.append(b)


## How many of the tabs there are to go through: a room's session is the host's to choose once it's open, and
## the setup is yours there.
func _tabs_used() -> int:
	return 2 if host_mode else TABS.size()


func go_tab(i: int) -> void:
	tab = clampi(i, 0, _tabs_used() - 1)
	_asking = -2
	refresh()
	if tab == TRACK:
		_show_picked()


func _tab(gap := 10) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", gap)
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(page)
	_pages.append(page)
	return page


# --- 1 Track ---------------------------------------------------------------------------

func _build_track() -> void:
	var page := _tab()
	var top := HBoxContainer.new()
	page.add_child(top)
	_sources = UiStyle.segmented(SOURCES.values(), func(i: int) -> void:
		_scroll.scroll_vertical = 0
		_set_pref("source", SOURCES.keys()[i]))
	top.add_child(_sources)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	page.add_child(tools)
	_order = TrackOrder.new()
	_order.setup("single")
	_order.changed.connect(func() -> void:
		_fill_list()
		_scroll.scroll_vertical = 0)
	tools.add_child(_order)
	_which_layouts = UiStyle.segmented(["My layouts", "Public Layouts"], func(i: int) -> void:
		_layouts_public = i == 1
		refresh())
	tools.add_child(_which_layouts)
	_search = LineEdit.new()
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t: String) -> void: _fill_list())
	tools.add_child(_search)
	_open_file = UiStyle.button("Open track file…", func() -> void: request.emit("open_file", null), tools)
	_refresh = UiStyle.button("Refresh", func() -> void:
		if prefs.source == "layouts":
			_fetch_layouts()
		else:
			_fetch(prefs.source), tools)
	_refresh.icon = UiStyle.icon("refresh")
	_sign_in = UiStyle.button("Sign in…", func() -> void: request.emit("sign_in", null), tools)
	_sign_in.icon = UiStyle.icon("login")
	_status = UiStyle.wrapped("", 17, DIM)
	page.add_child(_status)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size = Vector2(0, 120)
	_scroll.follow_focus = true
	page.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = ACROSS
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 9)
	_grid.add_theme_constant_override("v_separation", 9)
	_grid.resized.connect(_shape_cards)
	_scroll.add_child(_grid)
	_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _more_cards())
	_scroll.resized.connect(_more_cards)
	# The one picked.
	var strip := UiStyle.card(page, 10)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	strip.add_child(row)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	_name = _line("", 26, Color.WHITE)
	words.add_child(_name)
	_details = _line("", 16, DIM, false)
	words.add_child(_details)
	_delete_layout = UiStyle.button("Delete", _delete_layout_pressed, row)
	_edit_layout = UiStyle.button("", _edit_layout_pressed, row)
	_edit_layout.name = "edit_layout"
	_edit_layout.icon = UiStyle.icon("route")
	_board = UiStyle.button("Leaderboard", func() -> void:
		if _picked != null:
			request.emit("leaderboard", _picked), row)
	_board.icon = UiStyle.icon("trophy")
	for b: Button in [_delete_layout, _edit_layout, _board]:
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Cards keep their shape on a wider panel.
func _shape_cards() -> void:
	var wide := (_grid.size.x - 9.0 * (ACROSS - 1)) / ACROSS
	var high := maxf(106.0, roundf(wide * 0.6))
	for c in _cards:
		if c.custom_minimum_size.y != high:
			c.custom_minimum_size.y = high


## The next of them, when the last ones made are nearly in sight.
func _more_cards() -> void:
	if not is_visible_in_tree():
		return
	while _cards.size() < _shown.size():
		var have := _cards.size()
		var high: float = (_cards[0].custom_minimum_size.y + 9.0) * ceilf(float(have) / ACROSS) if have > 0 else 0.0
		if have > 0 and high > _scroll.scroll_vertical + _scroll.size.y + 400.0:
			return
		_make_cards(have + AT_ONCE)


func _make_cards(up_to: int) -> void:
	for i in range(_cards.size(), mini(up_to, _shown.size())):
		var t: Dictionary = _shown[i]
		if _abroad >= 0 and (i == 0 or i == _abroad):
			_add_heading("International" if i == _abroad else "UK")
		var c := PicCard.new("track")
		c.title = _track_name(t)
		c.tooltip_text = c.title
		c.picture = Cards.track_picture(t)
		var metres := Cards.length_of(t)
		c.sub = "%.1f m" % metres if metres > 0.0 else ("" if str(t.get("outdoor", "")) != "" else _size_text(t) + " m")
		if c.picture == null:
			c.set_map(t)
		if (prefs.source == "public" or _listing_public()) and str(t.get("owner", "")) != "":
			c.by = "by " + str(t.owner)
		elif prefs.source == "layouts" and not _layouts_public and t.layout.public:
			c.by = "shared"
		elif t.get("official", false) and str(t.get("outdoor", "")) == "":
			c.by = "★ official"
		elif prefs.source == "local":
			c.by = TrackLoader.country(t)
		c.pressed.connect(func() -> void: _pick(t))
		c.picked = _key(t) == _picked_key
		_grid.add_child(c)
		_cards.append(c)
		_grey(c, t)
	_shape_cards()


## A row of its own over the cards that come next.
func _add_heading(text: String) -> void:
	while _grid.get_child_count() % ACROSS > 0: # (the last row's empty places)
		_grid.add_child(Control.new())
	var l := UiStyle.section(text, 16)
	l.name = text
	_grid.add_child(l)
	for i in ACROSS - 1:
		_grid.add_child(Control.new())


## With a 1:5 car chosen, the tracks it can't run on can't be picked (as its card can't be on those).
func _grey(c: PicCard, t: Dictionary) -> void:
	var can := CarPhysics.suits_track(speed_class(), t)
	if c.disabled == not can:
		return
	c.disabled = not can
	if can:
		c.sub = c.get_meta("sub")
	else:
		c.set_meta("sub", c.sub)
		c.sub = "Not for 1:5 cars"
	c.tooltip_text = _track_name(t) if can else "The 1:5 cars race at " + _big_tracks()
	c.queue_redraw()


func _listing_public() -> bool:
	return prefs.source == "layouts" and _layouts_public


## Scrolls to the track that's picked, if it's in the list.
func _show_picked() -> void:
	var at := _shown.find_custom(func(t) -> bool: return _key(t) == _picked_key)
	if at < 0:
		return
	_make_cards(at + 1)
	await get_tree().process_frame
	await get_tree().process_frame
	if at < _cards.size():
		_scroll.ensure_control_visible(_cards[at])


# --- 2 Car -----------------------------------------------------------------------------

func _build_car() -> void:
	var page := _tab(7)
	page.add_child(UiStyle.section("Type of car", 16))
	var types := GridContainer.new()
	types.columns = 3
	types.add_theme_constant_override("h_separation", 9)
	types.add_theme_constant_override("v_separation", 9)
	types.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(types)
	for i in TYPES.size():
		var c := PicCard.new("car", Vector2(180, 116))
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.title = TYPES[i][0]
		c.pressed.connect(func() -> void: _pick_type(i))
		types.add_child(c)
		_type_cards.append(c)
	page.add_child(UiStyle.section("Class", 16))
	_class_row = HBoxContainer.new()
	_class_row.add_theme_constant_override("separation", 8)
	page.add_child(_class_row)
	var row := HBoxContainer.new()
	page.add_child(row)
	var l := UiStyle.section("Livery", 16)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	_body_row = UiStyle.row(row)
	var viewer := UiStyle.button("Livery Viewer", func() -> void: request.emit("liveries", null), row)
	viewer.name = "viewer"
	viewer.icon = UiStyle.icon("brush")
	viewer.add_theme_font_size_override("font_size", 17)
	viewer.add_theme_constant_override("icon_max_width", 18)
	_livery_scroll = ScrollContainer.new()
	_livery_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_livery_scroll.follow_focus = true
	_livery_scroll.custom_minimum_size = Vector2(0, 106)
	page.add_child(_livery_scroll)
	_livery_row = HBoxContainer.new()
	_livery_row.add_theme_constant_override("separation", 8)
	_livery_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_livery_scroll.add_child(_livery_row)


func _show_car() -> void:
	var now := speed_class()
	var at := type_of(now)
	for i in TYPES.size():
		var c := _type_cards[i]
		var classes: Array = TYPES[i][2]
		var can := CarPhysics.suits_track(classes[0], _picked)
		c.disabled = not can
		c.sub = _about_type(i) if can else ("Not at this track" if str(_picked.get("outdoor", "")) != "" else "Outdoor tracks only")
		c.tooltip_text = "" if can else "The 1:5 cars race at " + _big_tracks()
		c.picked = i == at
		c.picture = _car_picture(CarPhysics.car_of(now if i == at else _class_of_type(i)))
		c.queue_redraw()
	for b in _class_row.get_children():
		_class_row.remove_child(b)
		b.queue_free()
	var many: bool = TYPES[at][2].size() > 4
	for c: String in TYPES[at][2]:
		var b := _choice("", "", func() -> void: _set_pref("speed_class", c))
		b.custom_minimum_size = Vector2(0, 54)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.name = c
		_two_lines(b, CarSetup.CLASSES[c], "Top %d km/h" % _top_speed(c), "", 17 if many else 19)
		b.set_pressed_no_signal(c == now)
		_class_row.add_child(b)
	_show_liveries(CarPhysics.car_of(now))


func _car_picture(car: String) -> Texture2D:
	var its := Cards.car_picture(car, str(liveries.get(car, "")))
	return its if its != null else Cards.car_picture(car, Liveries.plain(car))


## Which body, for a car with more than one: two or three side by side, or a drop-down of more.
func _show_bodies(car: String, body: String) -> void:
	var bodies: Dictionary = Liveries.SHELLS.get(car, {})
	_body_row.visible = bodies.size() > 1
	if _bodies_made != car:
		_bodies_made = car
		for n in _body_row.get_children():
			_body_row.remove_child(n)
			n.queue_free()
		if bodies.size() > 1:
			var l := UiStyle.section("Body", 16)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_body_row.add_child(l)
			var pick := func(i: int) -> void: _pick_body(car, bodies.keys()[i])
			var choice: Control
			if bodies.size() <= 3:
				choice = UiStyle.segmented(bodies.values(), pick)
			else:
				choice = UiStyle.select(pick, 200)
				for id: String in bodies:
					choice.add_item(bodies[id])
			choice.name = "bodies"
			_body_row.add_child(choice)
	if bodies.size() > 1:
		var choice := _body_row.get_node("bodies")
		if choice is OptionButton:
			choice.select(bodies.keys().find(body))
		else:
			UiStyle.segmented_select(choice, bodies.keys().find(body))


## The livery says which body it is: what this one had on last, or the same colours.
func _pick_body(car: String, body: String) -> void:
	var now := str(liveries.get(car, ""))
	if Liveries.body_for(now, car) == body:
		return
	var id: String = _worn.get(body, Liveries.on_body(now, body))
	if Liveries.is_custom(id) and not Liveries.exists(id):
		id = Liveries.on_body(now, body)
	request.emit("car_livery", {"car": car, "id": id})


## The liveries for a car's body: the game's, then the player's own designs.
func _show_liveries(car: String) -> void:
	var now := str(liveries.get(car, ""))
	var body := Liveries.body_for(now, car)
	_worn[body] = now
	_show_bodies(car, body)
	var own: Array = Liveries.list_custom().filter(func(c) -> bool: return Liveries.fits(c.id, car) and Liveries.body_for(c.id, car) == body)
	var made := body + str(own.map(func(c) -> String: return c.id))
	if made != _liveries_made:
		_liveries_made = made
		for n in _livery_row.get_children():
			_livery_row.remove_child(n)
			n.queue_free()
		var parts := Liveries.stock_for(body)
		if not own.is_empty():
			var mine := {}
			for c in own:
				mine[c.id] = str(c.name).get_slice(" / ", str(c.name).get_slice_count(" / ") - 1)
			parts = parts + [["My designs", mine]]
		for part: Array in parts:
			if part[0] != "":
				var l := UiStyle.wrapped(part[0], 15, UiStyle.ACCENT_TEXT)
				l.add_theme_font_override("font", UiStyle.FONT_SEMIBOLD)
				l.custom_minimum_size = Vector2(66, 0)
				l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				_livery_row.add_child(l)
			for id: String in part[1]:
				var c := PicCard.new("livery", Vector2(118, 92))
				c.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
				c.set_meta("id", id)
				c.title = part[1][id]
				c.tooltip_text = c.title
				c.picture = Cards.car_picture(car, id)
				c.icon_name = "brush"
				c.pressed.connect(func() -> void: request.emit("car_livery", {"car": car, "id": id}))
				_livery_row.add_child(c)
		_see_livery.call_deferred()
	for c in _livery_row.get_children():
		if c is PicCard:
			c.picked = c.get_meta("id") == now


func _see_livery() -> void:
	await get_tree().process_frame
	for c in _livery_row.get_children():
		if c is PicCard and c.picked:
			_livery_scroll.ensure_control_visible(c)


# --- 3 Setup ---------------------------------------------------------------------------

func _build_setup() -> void:
	var page := _tab()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(row)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.85
	row.add_child(left)
	_setup_title = UiStyle.section("", 16)
	left.add_child(_setup_title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(scroll)
	_setup_list = VBoxContainer.new()
	_setup_list.add_theme_constant_override("separation", 8)
	_setup_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_setup_list)
	_shared = UiStyle.button("Shared Setups…", func() -> void: request.emit("shared_setups", null), left)
	_shared.icon = UiStyle.icon("users")
	_shared.visible = can_share
	var card := UiStyle.card(row, 14)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	card.add_child(col)
	col.add_child(UiStyle.section("On your car", 16))
	_setup_name = _line("", 26, Color.WHITE)
	col.add_child(_setup_name)
	_setup_note = UiStyle.wrapped("", 16, DIM)
	col.add_child(_setup_note)
	var list := ScrollContainer.new()
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(list)
	_setup_rows = VBoxContainer.new()
	_setup_rows.add_theme_constant_override("separation", 2)
	_setup_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(_setup_rows)
	_ask = VBoxContainer.new()
	_ask.add_theme_constant_override("separation", 8)
	col.add_child(_ask)
	_ask_text = UiStyle.wrapped("", 17, UiStyle.ACCENT_TEXT)
	_ask.add_child(_ask_text)
	var answers := HBoxContainer.new()
	answers.add_theme_constant_override("separation", 8)
	_ask.add_child(answers)
	UiStyle.button("Save it first", func() -> void:
		var wanted: Dictionary = sheet.saved[_asking].duplicate(true) if _asking >= 0 else {}
		sheet._save_current()
		_put_on(sheet.saved.find_custom(func(s) -> bool: return s.name == wanted.name) if not wanted.is_empty() else -1), answers).name = "save"
	UiStyle.button("Swap anyway", func() -> void: _put_on(_asking), answers).name = "swap"
	UiStyle.button("Cancel", func() -> void:
		_asking = -2
		_show_setup(), answers).name = "cancel"
	UiStyle.button("Open the Setup Sheet", func() -> void: request.emit("setup", null), col).icon = UiStyle.icon("tool")


func _show_setup() -> void:
	if sheet == null or not sheet.is_node_ready():
		return
	var cls := speed_class()
	if sheet.cls != cls:
		sheet.show_class(cls)
	_setup_title.text = ("Your %s setups" % CarSetup.CLASSES[cls]).to_upper()
	for n in _setup_list.get_children():
		_setup_list.remove_child(n)
		n.queue_free()
	var changed: int = sheet.changed_count(cls)
	var saved: Array = sheet.saved_for(cls)
	var on: Array = saved.filter(func(i: int) -> bool: return sheet.is_on_car(i, cls))
	var now := str(sheet.setups[cls].name)
	# (of two the same, the one it's called)
	var at: int = -1 if changed == 0 and not on.any(func(i: int) -> bool: return sheet.saved[i].name == now) else (-2 if on.is_empty() else on[maxi(0, on.find_custom(func(i: int) -> bool: return sheet.saved[i].name == now))])
	if at == -2:
		_setup_row(now if now != "" else "Your setup", "Not saved yet · " + _changes(changed), true, func() -> void:
			_asking = -2
			_show_setup())
	_setup_row(str(CarSetup.baseline(cls).name), "A good start on any track", at == -1, func() -> void: _choose_setup(-1))
	for i: int in saved:
		var n: int = sheet.changes_in(i, cls)
		_setup_row(str(sheet.saved[i].name), "Saved · " + (_changes(n) if n > 0 else "the same as the baseline"), i == at, func() -> void: _choose_setup(i))
	_setup_name.text = now if now != "" else "Your setup"
	_setup_note.text = "The baseline: its main settings." if changed == 0 else "What's different from the baseline. Grey is the baseline's own."
	for n in _setup_rows.get_children():
		_setup_rows.remove_child(n)
		n.queue_free()
	for each: Array in sheet.in_short():
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, 30)
		row.add_theme_constant_override("separation", 12)
		var l := _line(each[0], 18, UiStyle.TEXT, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if each[2] != "":
			var was := _line(each[2], 17, DIM, false)
			was.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			row.add_child(was)
		var v := _line(each[1], 19, UiStyle.ACCENT_TEXT)
		v.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		v.custom_minimum_size = Vector2(48, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(v)
		_setup_rows.add_child(row)
	_ask.visible = _asking != -2
	if _ask.visible:
		_ask_text.text = "The setup on your car isn't saved. Put \"%s\" on instead?" % (sheet.saved[_asking].name if _asking >= 0 else CarSetup.baseline(cls).name)


static func _changes(n: int) -> String:
	return "%d change%s" % [n, "" if n == 1 else "s"]


func _setup_row(title: String, about: String, on: bool, press: Callable) -> void:
	var b := _choice("", "", press)
	b.custom_minimum_size = Vector2(0, 58)
	_two_lines(b, title, about)
	b.set_pressed_no_signal(on)
	b.set_meta("title", title)
	_setup_list.add_child(b)


## i: its place in the saved ones, or -1 for the baseline.
func _choose_setup(i: int) -> void:
	if sheet.unsaved(speed_class()):
		_asking = i
		_show_setup()
	else:
		_put_on(i)


func _put_on(i: int) -> void:
	_asking = -2
	sheet.put_on(i)
	refresh()


# --- 4 Session -------------------------------------------------------------------------

func _build_session() -> void:
	var page := _tab(12)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 9)
	page.add_child(modes)
	for m in MODES:
		var b := _choice("", "", func() -> void: _set_pref("mode", m[0]))
		b.custom_minimum_size = Vector2(0, 78)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_two_lines(b, m[1], m[3], m[2])
		modes.add_child(b)
		_mode_buttons[m[0]] = b
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 12)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(both)
	var card := UiStyle.card(both, 14)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)
	_options_title = UiStyle.section("", 17)
	_options_title.add_theme_color_override("font_color", Color.WHITE)
	_options_title.size_flags_vertical = Control.SIZE_FILL
	col.add_child(_options_title)
	_length = UiStyle.select(func(i: int) -> void:
		if LENGTHS[i][0] > 0:
			prefs.race_laps = LENGTHS[i][0]
		_set_pref("race_minutes", LENGTHS[i][1]), 146)
	for l in LENGTHS:
		_length.add_item("%d laps" % l[0] if l[0] > 0 else "%d min" % l[1])
	_laps_row = _option_row(col, "Length", _length)
	var ai_box := _stepper(func(d: int) -> void: _step_list("ai", AI_COUNTS, d))
	_ai_count = ai_box.get_meta("value")
	_ai_row = _option_row(col, "Opponents", ai_box)
	var labels: Array = []
	for k in AiDriver.SKILLS:
		labels.append(AiDriver.SKILLS[k].label)
	_skill = UiStyle.segmented(labels, func(i: int) -> void: _set_pref("skill", AiDriver.SKILLS.keys()[i]))
	_skill_row = _option_row(col, "Level", _skill)
	# Typed in, or a minute at a time with the arrows.
	_minutes = SpinBox.new()
	_minutes.min_value = 1
	_minutes.max_value = MOST_MINUTES
	_minutes.step = 1
	_minutes.rounded = true
	_minutes.suffix = "min"
	_minutes.select_all_on_focus = true
	_minutes.custom_minimum_size = Vector2(136, 38)
	_minutes.add_theme_constant_override("buttons_width", 30)
	_minutes.get_line_edit().add_theme_font_override("font", UiStyle.FONT_BOLD)
	_minutes.get_line_edit().add_theme_font_size_override("font_size", 20)
	# A click picks the whole number, so typing replaces it.
	_minutes.get_line_edit().gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			_minutes.get_line_edit().select_all.call_deferred())
	_minutes.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_minutes.value_changed.connect(func(v: float) -> void: _set_pref("minutes", int(v)))
	_minutes_row = _option_row(col, "Length", _minutes)
	var tank_box := _stepper(func(d: int) -> void: _step_list("fuel", TANKS, d))
	_tank = tank_box.get_meta("value")
	_fuel_row = _option_row(col, "Fuel tank", tank_box)
	_fuel_row.tooltip_text = "How long a full tank lasts when you're racing (longer if you drive gently). Refuel by stopping in the box in the pit lane"
	_battery = UiStyle.switch(func(on: bool) -> void: _set_pref("battery", on))
	_battery_row = _option_row(col, "Battery usage", _battery)
	_battery_row.tooltip_text = "The car starts strong and fades as its battery runs down: punch first, then top speed. Shows the volts and the mAh used. Every session starts on a full one, and so does Reset in practice. Pick your pack on the setup sheet"
	_ghost = UiStyle.segmented(["Off", "This Session", "All Time"], func(i: int) -> void:
		prefs.ghost = i > 0
		_set_pref("ghost_of", "ever" if i == 2 else ("session" if i == 1 else prefs.ghost_of)))
	_ghost_row = _option_row(col, "Ghost Car", _ghost)
	_ghost_row.tooltip_text = "Race a see-through replay of your best lap: this session's, or the best you've ever done on this track. Until you've done a lap this session, it's your best ever"
	_tests_note = UiStyle.wrapped("Laps in Test mode don't count for the leaderboards, and there's no ghost car. Test settings and setups you change here "
		+ "stay here.", 16, DIM)
	col.add_child(_tests_note)
	# What's been chosen.
	card = UiStyle.card(both, 14)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)
	var ready := UiStyle.section("Ready to go", 17)
	ready.add_theme_color_override("font_color", Color.WHITE)
	ready.size_flags_vertical = Control.SIZE_FILL
	col.add_child(ready)
	_sum_track = PicCard.new("track", Vector2(200, 150))
	_sum_track.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sum_track.pressed.connect(func() -> void: go_tab(TRACK))
	col.add_child(_sum_track)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_sum_car = PicCard.new("livery", Vector2(130, 96))
	_sum_car.size_flags_horizontal = Control.SIZE_FILL
	_sum_car.pressed.connect(func() -> void: go_tab(CAR))
	row.add_child(_sum_car)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	_sum_title = _line("", 21, Color.WHITE)
	words.add_child(_sum_title)
	_sum_text = _line("", 17, DIM, false)
	words.add_child(_sum_text)
	var times := UiStyle.button("Lap times", func() -> void: request.emit("lap_times", null), col)
	times.icon = UiStyle.icon("stopwatch")


func _show_session() -> void:
	for key in _mode_buttons:
		_mode_buttons[key].set_pressed_no_signal(key == prefs.mode)
	var racing: bool = prefs.mode == "race"
	_options_title.text = ("Race" if racing else ("Timed practice" if prefs.mode == "timed" else "Practice")).to_upper()
	_laps_row.visible = racing
	_ai_row.visible = racing
	_skill_row.visible = racing
	_minutes_row.visible = prefs.mode == "timed"
	_ghost_row.visible = not racing and not testing
	_tests_note.visible = testing
	_length.select(_length_at())
	_ai_count.text = "%d car%s" % [int(prefs.ai), "" if int(prefs.ai) == 1 else "s"]
	_minutes.set_value_no_signal(int(prefs.minutes))
	UiStyle.segmented_select(_ghost, 0 if not prefs.ghost else (2 if prefs.ghost_of == "ever" else 1))
	_battery.set_pressed_no_signal(bool(prefs.battery))
	UiStyle.segmented_select(_skill, AiDriver.SKILLS.keys().find(prefs.skill))
	_show_tank()
	var cls := speed_class()
	var car := CarPhysics.car_of(cls)
	if _picked != null:
		_sum_track.title = _track_name(_picked)
		_sum_track.picture = Cards.track_picture(_picked)
		_sum_track.set_map(_picked if _sum_track.picture == null else null)
		var metres := Cards.length_of(_picked)
		_sum_track.sub = "%.1f m" % metres if metres > 0.0 else ""
	_sum_track.queue_redraw()
	_sum_car.picture = _car_picture(car)
	_sum_car.title = Liveries.display_name(str(liveries.get(car, "")))
	for part: Array in Cards.liveries_of(car):
		_sum_car.title = part[1].get(liveries.get(car, ""), _sum_car.title)
	_sum_car.sub = str(Liveries.SHELLS.get(car, {}).get(Liveries.body_for(str(liveries.get(car, "")), car), ""))
	_sum_car.queue_redraw()
	_sum_title.text = _car_text(cls)
	_sum_text.text = _setup_text(cls)


func _length_at() -> int:
	return maxi(0, LENGTHS.find([0, int(prefs.race_minutes)] if int(prefs.race_minutes) > 0 else [int(prefs.race_laps), 0]))


# --- Pieces ----------------------------------------------------------------------------

## A full-width choice in a step card: dark, orange outline when chosen.
func _choice(text: String, icon_name: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(0, 58)
	b.add_theme_font_override("font", UiStyle.FONT_BOLD)
	b.add_theme_font_size_override("font_size", 20)
	if icon_name != "":
		b.icon = UiStyle.icon(icon_name)
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.1, 0.11, 0.135)
	n.set_corner_radius_all(9)
	n.set_border_width_all(1)
	n.border_color = UiStyle.LINE
	n.content_margin_left = 12
	n.content_margin_right = 12
	var h := n.duplicate()
	h.border_color = Color(UiStyle.ACCENT, 0.5)
	var on := n.duplicate()
	on.bg_color = Color(0.2, 0.13, 0.07)
	on.border_color = UiStyle.ACCENT
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("icon_pressed_color", UiStyle.ACCENT_TEXT)
	b.add_theme_color_override("icon_hover_pressed_color", UiStyle.ACCENT_TEXT)
	b.pressed.connect(on_press)
	return b


## − value + in one well; on_step(-1 or 1). Its meta "value" is the Label.
func _stepper(on_step: Callable) -> PanelContainer:
	var well := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.055, 0.06, 0.075)
	s.set_corner_radius_all(9)
	s.set_border_width_all(1)
	s.border_color = UiStyle.LINE
	s.set_content_margin_all(2)
	well.add_theme_stylebox_override("panel", s)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	well.add_child(row)
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(0, 0, 0, 0)
	flat.set_corner_radius_all(7)
	var hov := flat.duplicate()
	hov.bg_color = Color(1, 1, 1, 0.06)
	var v := Label.new()
	v.custom_minimum_size = Vector2(68, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_theme_font_override("font", UiStyle.FONT_BOLD)
	v.add_theme_font_size_override("font_size", 20)
	for d in [-1, 1]:
		var b := Button.new()
		b.text = "−" if d < 0 else "+"
		b.custom_minimum_size = Vector2(34, 34)
		b.focus_mode = Control.FOCUS_ALL
		for st in ["normal", "pressed"]:
			b.add_theme_stylebox_override(st, flat)
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_color_override("font_color", DIM)
		var dd: int = d
		b.pressed.connect(func() -> void: on_step.call(dd))
		row.add_child(b)
		if d < 0:
			row.add_child(v)
	well.set_meta("value", v)
	return well


func _option_row(col: VBoxContainer, title: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size = Vector2(0, 40)
	col.add_child(row)
	var l := UiStyle.section(title, 15)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	return row


## A bold name over a small orange line, inside a _choice() with no text, and an icon beside them.
func _two_lines(b: Button, title: String, sub: String, icon_name := "", size_ := 19) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12 if size_ > 17 else 9
	row.offset_right = -8 if size_ > 17 else -4
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	if icon_name != "":
		var pic := TextureRect.new()
		pic.texture = UiStyle.icon(icon_name)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(30, 30)
		pic.modulate = UiStyle.ACCENT_TEXT
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pic)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -5)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(box)
	var t := _line(title, size_, Color.WHITE)
	box.add_child(t)
	var l := _line(sub, 15, UiStyle.ACCENT_TEXT, false)
	box.add_child(l)
	b.set_meta("sub", l)


## Text on one line, cut short if there isn't room.
func _line(text: String, size_: int, colour: Color, bold := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiStyle.FONT_BOLD if bold else UiStyle.FONT_SEMIBOLD)
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", colour)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _step_list(key: String, values: Array, dir: int) -> void:
	var i := values.find(int(prefs[key]))
	if i < 0:
		i = values.find(5) if values.has(5) else 0
	_set_pref(key, values[clampi(i + dir, 0, values.size() - 1)])


# --- Bottom ----------------------------------------------------------------------------

func _build_bottom() -> void:
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	add_child(bottom)
	_back = UiStyle.button("Back", func() -> void: go_tab(tab - 1), bottom)
	_back.icon = UiStyle.icon("arrow-left")
	_back.custom_minimum_size = Vector2(0, 54)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(gap)
	_tests = UiStyle.button("", func() -> void: request.emit("tests", null), bottom)
	_tests.name = "tests"
	_tests.icon = UiStyle.icon("adjustments-horizontal")
	_tests.custom_minimum_size = Vector2(0, 54)
	_tests.tooltip_text = "Sliders for how the car drives, and reports of what you think"
	_next = UiStyle.button("Next", func() -> void: go_tab(tab + 1), bottom)
	_next.custom_minimum_size = Vector2(0, 54)
	_start = UiStyle.primary(UiStyle.button("Start", _start_pressed, bottom), "player-play")
	_start.custom_minimum_size = Vector2(180, 54)
	_start.add_theme_font_size_override("font_size", 26)


# --- State -----------------------------------------------------------------------------

## Shows the current choices and track list (on open, and after sign-in).
func refresh() -> void:
	if not is_node_ready():
		return
	if not _wanted_read and str(prefs.get("track", "")) != "": # the one from last time
		_wanted_read = true
		_wanted = str(prefs.track)
		var list := _wanted.get_slice("/", 0)
		_layouts_public = list == "shared"
		if SOURCES.has("layouts" if _layouts_public else list):
			prefs.source = "layouts" if _layouts_public else list
	tab = mini(tab, _tabs_used() - 1)
	UiStyle.set_title(_top, ("Race meeting: pick the track" if meeting else ("Move the room: pick the track" if changing else "Host a room: pick the track")) if host_mode else ("Test mode" if testing else "Single player"))
	_leave.text = "Back" if host_mode else "Main menu"
	UiStyle.segmented_select(_sources, SOURCES.keys().find(prefs.source))
	_start.text = ("Open the meeting" if meeting else ("Move the room here" if changing else "Host room")) if host_mode else ("Race" if prefs.mode == "race" else "Drive")
	_start.icon = UiStyle.icon("users" if host_mode and not meeting else ("flag" if host_mode or prefs.mode == "race" else "player-play"))
	var online: bool = prefs.source in ["mine", "public"]
	var signed_in: bool = client != null and client.is_signed_in()
	var laid: bool = prefs.source == "layouts"
	_which_layouts.visible = laid
	UiStyle.segmented_select(_which_layouts, 1 if _layouts_public else 0)
	_search.placeholder_text = "Search by track or creator" if online else "Search"
	_open_file.visible = prefs.source == "files"
	_refresh.visible = (online or laid) and signed_in
	_sign_in.visible = (online or laid) and not signed_in
	if laid and _layouts[_layouts_key()] == null and _layouts_loading == "":
		_fetch_layouts()
	if online and signed_in and _online[prefs.source] == null and _loading != prefs.source:
		_fetch(prefs.source)
	_fill_list()


## The tab that's open, and what the others say.
func _show_tabs() -> void:
	for i in TABS.size():
		_pages[i].visible = i == tab
		_tab_buttons[i].visible = i < _tabs_used()
		_tab_buttons[i].set_pressed_no_signal(i == tab)
	var cls := speed_class()
	if type_of(prefs.speed_class) >= 0:
		_last_class[type_of(prefs.speed_class)] = prefs.speed_class
	var said := [_track_name(_picked) if _picked != null else "None yet", _car_text(cls), _setup_text(cls), _session_text()]
	for i in TABS.size():
		_tab_buttons[i].get_meta("sub").text = said[i]
	_tests.visible = testing
	if testing:
		var moved := 0 if tester == null or not tester.on else (tester.values[CarPhysics.feel_of(cls)] as Dictionary).size()
		_tests.text = "Test settings" + (" (%d)" % moved if moved > 0 else "")
	_back.visible = tab > 0
	_next.visible = tab < _tabs_used() - 1
	if tab > 0:
		_back.text = TABS[tab - 1]
	if _next.visible:
		_next.text = "Next: %s  ›" % TABS[tab + 1]
	_start.disabled = _picked == null
	match tab:
		CAR:
			_show_car()
		SETUP:
			_show_setup()
		SESSION:
			_show_session()


func _car_text(cls: String) -> String:
	return ("Touring · " if type_of(cls) == 0 else "") + str(CarSetup.CLASSES[cls])


func _setup_text(cls: String) -> String:
	var s := "" if sheet == null else str(sheet.setups[cls].name)
	return s if s != "" else "Your setup"


func _session_text() -> String:
	match prefs.mode:
		"race":
			return "Race · " + _length.get_item_text(_length_at())
		"timed":
			return "Timed practice · %d min" % int(prefs.minutes)
	return "Open practice"


## Forget fetched lists (after signing in or out).
func clear_online() -> void:
	_online = {"mine": null, "public": null}
	_status_text = ""
	layouts_changed()


## The menu's page is opened afresh: from the first tab.
func open_at(which := TRACK) -> void:
	tab = which
	_asking = -2
	refresh()
	if tab == TRACK:
		_show_picked()


# --- The track picked ------------------------------------------------------------------

## Which one it is, for remembering it: "<list>/<which>".
func _key(t: Dictionary) -> String:
	if prefs.source == "layouts":
		return ("shared/" if _layouts_public else "layouts/") + str(t.layout.id)
	if prefs.source in ["mine", "public"] and str(t.get("id", "")) != "":
		return "%s/%s" % [prefs.source, t.id]
	return "%s/%s|%s" % [prefs.source, str(t.get("outdoor", "")).get_base_dir().get_file(), t.name]


func _picked_list() -> String:
	var list := _picked_key.get_slice("/", 0)
	return "layouts" if list == "shared" else list


func _pick(t: Dictionary) -> void:
	_wanted = ""
	_picked = t
	_picked_key = _key(t)
	_set_pref("track", _picked_key)


## After a list's been read: the one wanted if it's there, and the one picked as it is now.
func _settle(all: Array, finished: bool) -> void:
	var found := false
	for want in ([_wanted] if _wanted != "" else []) + [_picked_key]:
		var at := all.find_custom(func(t) -> bool: return _key(t) == want)
		if at >= 0:
			_picked = all[at]
			_picked_key = want
			found = true
			if want == _wanted:
				_wanted = ""
				prefs.track = want
			break
	var here: bool = _picked_key.get_slice("/", 0) == ("shared" if _listing_public() else prefs.source)
	if finished and here and not found and _picked != null: # (it's been deleted)
		_picked = null
	if _picked == null and not local_tracks.is_empty(): # (whatever the order: what's picked for you doesn't depend on it)
		_picked = local_tracks[0]
		_picked_key = "local/%s|%s" % [str(_picked.get("outdoor", "")).get_base_dir().get_file(), _picked.name]


func _selected_track():
	return _picked


# --- Layouts for the outdoor tracks -----------------------------------------------------

func _layouts_key() -> String:
	return "public" if _layouts_public else "mine"


## One was saved or deleted: list yours again. (Everyone's too: it may be shared.)
func layouts_changed() -> void:
	_layouts = {"mine": null, "public": null}
	_layouts_error = ""
	if _picked_key.begins_with("layouts/") and _picked != null:
		var id := _picked_key.trim_prefix("layouts/")
		var here := _as_tracks(LayoutStore.list().filter(func(l) -> bool: return str(l.id) == id))
		if not here.is_empty():
			_picked = here[0]


## Yours are read from this computer at once, then from your profile; either
## is only asked for once, until Refresh.
func _fetch_layouts() -> void:
	var key := _layouts_key()
	if key == "mine":
		_layouts.mine = _as_tracks(LayoutStore.list())
	_layouts_error = ""
	if client == null or not client.is_signed_in():
		_fill_list()
		return
	_layouts_loading = key
	_fill_list()
	var r: Dictionary = await client.fetch_layouts(key)
	_layouts_loading = ""
	_layouts_error = r.error
	if key == "mine":
		_layouts.mine = _as_tracks(LayoutStore.merge(r.layouts, client.uid))
	else:
		_layouts.public = _as_tracks(r.layouts)
	if prefs.source == "layouts":
		refresh()


## Your saved layout, picked and ready to race (back from the editor).
func show_layout(id: String) -> void:
	_layouts_public = false
	_search.text = ""
	_wanted = "layouts/" + id
	_wanted_read = true
	tab = TRACK
	_set_pref("source", "layouts")


## Somebody's shared layout, picked and ready to race (from the Public Layouts page, which has them all).
func show_public_layout(layouts: Array, id: String) -> void:
	_layouts_public = true
	_layouts.public = _as_tracks(layouts)
	_layouts_error = ""
	_search.text = ""
	_wanted = "shared/" + id
	_wanted_read = true
	tab = CAR
	_set_pref("source", "layouts")


## Layouts as tracks to list and drive.
static func _as_tracks(layouts: Array) -> Array:
	var bases := {}
	for t in TrackLoader.outdoor_tracks().filter(func(b) -> bool: return not b.has("layout")):
		bases[OutdoorLayout.track_of(t)] = t
	return layouts.filter(func(l) -> bool: return bases.has(l.track)).map(func(l) -> Dictionary: return OutdoorLayout.entry(bases[l.track], l))


func _edit_layout_pressed() -> void:
	if _picked != null:
		request.emit("layout", {"track": _picked, "mine": _picked_key.begins_with("layouts/")})


func _delete_layout_pressed() -> void:
	var t = _selected_track()
	if t == null:
		return
	if _delete_layout.text == "Delete":
		_delete_layout.text = "Really delete it?"
		return
	_delete_layout.text = "Delete"
	_delete_layout.disabled = true
	var gone: bool = await LayoutStore.delete(t.layout, client)
	if gone:
		_picked = null
		_layouts.mine = _as_tracks(LayoutStore.list())
		_layouts.public = null
	refresh()
	if not gone:
		_status.text = "It's in your profile and couldn't be deleted there: sign in and check your connection."


func _set_pref(key: String, value) -> void:
	prefs[key] = value
	request.emit("prefs", prefs)
	refresh()


## Last time's list shows at once (it's kept on this computer), and what the website sends takes its place.
func _fetch(which: String) -> void:
	if client == null or not client.is_signed_in():
		return
	_loading = which
	_status_text = ""
	if _online[which] == null:
		var kept: Array = client.cached_tracks(which)
		if not kept.is_empty():
			_online[which] = kept
	_fill_list()
	var who: String = client.uid
	var result: Dictionary = await client.fetch_tracks(which)
	if _loading == which:
		_loading = ""
	if client.uid != who: # (signed out, or somebody else is in)
		return
	if result.error == "" or not result.tracks.is_empty() or _online[which] == null:
		_online[which] = result.tracks
	if prefs.source == which:
		_status_text = result.error
		_fill_list()


func _fill_list() -> void:
	_shown = []
	var everything: Array = [] # (before the search)
	var finished := true
	var signed_in: bool = client != null and client.is_signed_in()
	var text := ""
	if prefs.source == "local":
		everything = local_tracks
		text = "Real outdoor circuits that come with the game. Only drivers with the game can join: the website doesn't have them." if host_mode else "Real outdoor circuits that come with the game."
	elif prefs.source == "layouts":
		var all = _layouts[_layouts_key()]
		everything = all if all != null else []
		finished = all != null and _layouts_loading == ""
		if _layouts_loading == _layouts_key():
			text = "Loading…"
		elif _layouts_public and not signed_in:
			text = "Sign in with your RC Track Designer account to drive the layouts other players have shared."
		elif _layouts_error != "":
			text = _layouts_error
		elif all != null and not all.is_empty():
			text = "%d layout%s" % [all.size(), "" if all.size() == 1 else "s"]
		else:
			text = "Nobody has shared a layout yet." if _layouts_public else "None yet: under Outdoor tracks, pick one that offers Make a layout, such as Colchester."
		if host_mode:
			text += "   Only drivers with the game can join."
	elif prefs.source == "files":
		everything = designs
		text = "Your designs from the track designer and the tracks in the open file. Open a JSON exported from the website, or sign in to use your website tracks."
	elif not signed_in:
		text = "Sign in with your RC Track Designer account (the website's) to drive your own tracks and everyone's public ones."
	elif _loading == prefs.source and _online[prefs.source] == null:
		text = "Loading…"
	else:
		var all = _online[prefs.source]
		everything = all if all != null else []
		finished = all != null and _loading == ""
		if all != null:
			text = "%d track%s" % [all.size(), "" if all.size() == 1 else "s"]
			if all.is_empty():
				text = "No tracks yet: design one on the website." if prefs.source == "mine" else "No public tracks yet."
		if _loading == prefs.source:
			text += "   Checking for new ones…"
		elif _status_text != "":
			text += "   " + _status_text
	_settle(everything, finished)
	var q := _search.text.strip_edges().to_lower()
	_shown = everything.filter(func(t) -> bool: return q == "" or str(t.name).to_lower().contains(q) or str(t.get("owner", "")).to_lower().contains(q))
	if q != "" and _shown.is_empty() and not everything.is_empty():
		text = "Nothing called that here."
	_order.offer_newest(prefs.source != "local")
	_shown = _order.sorted(_shown, _track_name)
	# The tracks that come with the game: those in the UK, then the rest, with a heading over each.
	_abroad = -1
	if prefs.source == "local":
		var away: Array = _shown.filter(func(t) -> bool: return TrackLoader.country(t) != "")
		if not away.is_empty():
			_abroad = _shown.size() - away.size()
			_shown = _shown.filter(func(t) -> bool: return TrackLoader.country(t) == "") + away
	_status.text = text
	_status.visible = prefs.source != "local" or host_mode or _shown.is_empty()
	# Made again only when something in it's different: this is called for every choice.
	var made := str([prefs.source, _layouts_public, _shown.map(func(t) -> Array: return [_key(t), t.name, t.get("owner", ""), hash(t.get("layout")), hash(t.get("pieces")) if prefs.source == "files" else t.get("updated", "")])])
	if made != _made:
		_made = made
		for c in _grid.get_children():
			_grid.remove_child(c)
			c.queue_free()
		_cards.clear()
		_more_cards.call_deferred()
	else:
		for i in _cards.size():
			_cards[i].picked = _key(_shown[i]) == _picked_key
			_grey(_cards[i], _shown[i])
	_show_track()
	_show_tabs()


static func _track_name(t) -> String:
	return t.name if str(t.name).strip_edges() != "" else "(unnamed track)"


static func _size_text(t) -> String:
	return "%s × %s" % [str(snappedf(t.trackLength, 0.01)), str(snappedf(t.trackWidth, 0.01))]


## What's said of the track picked, under the cards.
func _show_track() -> void:
	var t = _picked
	if t == null:
		_name.text = "No track"
		_details.text = "Pick one above"
	else:
		_name.text = _track_name(t)
		var bits: PackedStringArray = []
		if str(t.get("owner", "")) != "":
			bits.append("by " + str(t.owner))
		if TrackLoader.country(t) != "":
			bits.append(TrackLoader.country(t))
		if t.get("official", false):
			bits.append("★ official" + (" (%s)" % t.club if str(t.get("club", "")) != "" else ""))
		bits.append(_size_text(t) + " m")
		if t.get("layout") is Dictionary:
			var n: int = t.layout.barriers.size()
			bits.append("%d %s" % [n, OutdoorLayout.piece(t.layout.track, n)])
		elif str(t.get("outdoor", "")) != "":
			bits.append("outdoor circuit")
			if Cards.length_of(t) > 0.0:
				bits.append("racing line %.1f m" % Cards.length_of(t))
		else:
			bits.append("%d pieces" % (t.pieces.size() if t.get("pieces") is Array else 0))
		_details.text = " · ".join(bits)
	var mine := _picked_key.begins_with("layouts/")
	_edit_layout.visible = OutdoorLayout.track_of(t) != "" and not host_mode
	_edit_layout.text = "Make a layout" if t == null or not (t.get("layout") is Dictionary) else ("Change it" if mine else "Copy it")
	_delete_layout.visible = mine and prefs.source == "layouts" and not host_mode
	_delete_layout.disabled = t == null
	_delete_layout.text = "Delete"
	_board.visible = _picked_list() in ["mine", "public"] and not host_mode and not testing
	_board.disabled = t == null or str(t.get("id", "")) == ""


# --- The car's class -------------------------------------------------------------------

## The motor's top speed on the gears the class starts with (km/h), whatever yours has now: it's for telling the classes
## apart (Jon's, 31 Dec 2026). Air and tyres hold it to less than this on the track.
static func _top_speed(c: String) -> int:
	if not _tops.has(c):
		var info: Dictionary = CarPhysics.SPEED_CLASSES[c]
		var top: float = float(info.maxSpeed) * CarSetup.derive(CarSetup.baseline(c)).of(CarPhysics.feel_of(c)).maxSpeedFactor
		if info.has("most_revs"): # (its speed controller holds it to these)
			top *= minf(1.0, float(info.most_revs) / (float(info.kv) * float(info.volts)))
		_tops[c] = roundi(top * 3.6)
	return _tops[c]


static var _tops := {} # each class's, once it's worked out


static func type_of(c: String) -> int:
	return TYPES.find_custom(func(t) -> bool: return t[2].has(c))


## The class of a type to have if it's picked: the one it had last, or the usual one.
func _class_of_type(i: int) -> String:
	var classes: Array = TYPES[i][2]
	return _last_class.get(i, "club" if classes.has("club") else classes[0])


func pick_class(c: String) -> void:
	_set_pref("speed_class", c)


func _pick_type(i: int) -> void:
	_set_pref("speed_class", _class_of_type(i))


## "4 classes", or a single class's motor.
static func _about_type(i: int) -> String:
	var classes: Array = TYPES[i][2]
	return "%d classes" % classes.size() if classes.size() > 1 else str(CarPhysics.SPEED_CLASSES[classes[0]].label).get_slice("(", 1).trim_suffix(")")


## The class to drive on the track picked: the 1:5 cars only go to some, and are
## chosen again when the track's one of those.
func speed_class() -> String:
	return CarPhysics.class_on(prefs.speed_class, _picked)


func _big_tracks() -> String:
	var names: Array = []
	for t in local_tracks:
		var name := str(t.name).get_slice(":", 0)
		if CarPhysics.suits_track("tc5", t) and not t.has("layout") and not names.has(name):
			names.append(name)
	names.sort()
	return ", ".join(names)


## Refuelling is for the 1:5 cars, on tracks with a box to do it in; battery usage is for the electric ones.
func _show_tank() -> void:
	_fuel_row.visible = _has_tank()
	_battery_row.visible = not host_mode and Battery.has(speed_class())
	_tank.text = "Off" if int(prefs.fuel) == 0 else "%d min" % int(prefs.fuel)


func _has_tank() -> bool:
	return not host_mode and speed_class() in CarSetup.BIG and Pits.has(_picked)


func _start_pressed() -> void:
	var t = _picked
	if t == null:
		return
	_minutes.apply() # a number typed but not entered yet
	request.emit(("change_track" if changing else "host") if host_mode else "start", {"track": t, "mode": prefs.mode, "minutes": int(prefs.minutes), "speed_class": speed_class(), "meeting": host_mode and meeting,
		"test": testing and not host_mode, "leaderboard": _picked_list() in ["mine", "public"] and str(t.get("id", "")) != "",
		"ghost": bool(prefs.ghost), "ghost_of": str(prefs.ghost_of), "ai": int(prefs.ai), "skill": str(prefs.skill), "race_laps": int(prefs.race_laps), "race_minutes": int(prefs.race_minutes),
		"fuel": int(prefs.fuel) if _has_tank() else 0})

## Single player: the chosen track up top (name, details and a map), then
## three steps side by side (session, its options, car class) and Race.
## "Change track" swaps the steps for the track browser (the outdoor tracks, your
## designs on this computer, your website tracks or public tracks). A page of the in-app menu, so it works on
## the desktop and on the VR panel.
extends VBoxContainer

const CarPhysics = preload("res://scripts/car_physics.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const AiDriver = preload("res://scripts/ai_driver.gd")
const TrackMap = preload("res://scripts/track_map.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const LayoutStore = preload("res://scripts/layout_store.gd")
const TrackOrder = preload("res://scripts/track_order.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const Pits = preload("res://scripts/pits.gd")

## "start" ({track, mode, minutes, speed_class, ghost, ai, skill, race_laps, race_minutes (0: it's over laps),
## leaderboard (a website track: laps count for its lap records)}), "leaderboard" (track), "host" (the same, to host an
## online room), "change_track" (the same, for the room we're hosting), "prefs" (the choices, to remember), "open_file", "sign_in",
## "setup", "back", "layout" ({track, mine}: make or change an outdoor layout).
signal request(what: String, arg)

const SOURCES := {"local": "Outdoor tracks", "layouts": "Layouts", "files": "My designs", "mine": "My tracks", "public": "Public tracks"}
const DIM := Color(0.62, 0.64, 0.68)
const FAINT := Color(0.5, 0.53, 0.58)
const MOST_MINUTES := 60 # of timed practice
## How long a race can be: [laps, or 0], [0, or minutes].
const LENGTHS := [[3, 0], [5, 0], [8, 0], [10, 0], [15, 0], [20, 0], [30, 0], [50, 0], [100, 0], [0, 5], [0, 10], [0, 15], [0, 20], [0, 30], [0, 45], [0, 60]]
const TANKS := [0, 5, 10, 15, 20, 30] # minutes (0: no refuelling)
const AI_COUNTS := [1, 2, 3, 4, 5]
const MODES := [["open", "Open practice", "road"], ["timed", "Timed practice", "stopwatch"], ["race", "Race vs AI", "flag"]]
## The types of car: name, what it is, its classes (with more than one, a drop-down picks).
const TYPES := [
	["Touring car", "Four-wheel drive", ["beginner", "club", "pro", "modified"]],
	["Frontie", "", ["frontie"]],
	["MTC", "", ["mtc"]],
	["Formula", "Rear-wheel drive", ["f1", "classic"]],
	["1:5 petrol", "8 outdoor tracks", ["tc5", "hatch5", "tour5"]],
	["1:12 Pan car", "Rear-wheel drive", ["lmp12", "gt12", "gt12evo", "lmgt3", "mini", "miniclub"]],
]

## The track's name, on one line if one of these gets it on (two if not), and the map beside it: narrow enough that
## both buttons go on one row. (The page has to fit the headset's panel, which can't grow: tools/single_fit_test.gd.)
const NAME_SIZES := [46, 42, 38, 34, 30]
const MAP_WIDE := 350.0

var client # FirebaseClient
var local_tracks: Array = [] # the outdoor tracks
var designs: Array = [] # from the track designer, and the open file's tracks
var prefs := {"source": "local", "mode": "open", "minutes": 5, "speed_class": "club", "ghost": true, "ai": 3, "skill": "medium", "race_laps": 5, "race_minutes": 0, "fuel": 0}
## Picking the track for an online room: Start becomes "Host room".
var host_mode := false
## ... for a race meeting: hosting opens straight into the meeting setup.
var meeting := false
## ... for the room we're already hosting, which moves to it.
var changing := false

var _online := {"mine": null, "public": null} # fetched lists (null = not yet)
## Outdoor layouts, as tracks: your own (here and in your profile) and
## everyone's Public Layouts (null = not fetched yet).
var _layouts := {"mine": null, "public": null}
var _layouts_public := false # which of the two is listed
var _layouts_loading := ""
var _layouts_error := ""
var _pick_layout := "" # its id, as soon as it's listed
var _shown: Array = [] # tracks in the list, in order
var _loading := ""
var _status_text := ""
var _browsing := false # the track browser is showing instead of the steps

var _top: HBoxContainer # the header
# Hero
var _hero: HBoxContainer
var _source_caption: Label
var _name: Label
var _details: Label
var _map: Control
var _change: Button
var _edit_layout: Button
# Browser
var _browser: VBoxContainer
var _sources: PanelContainer
var _order: TrackOrder
var _list: ItemList
var _search: LineEdit
var _status: Label
var _sign_in: Button
var _open_file: Button
var _refresh: Button
var _which_layouts: PanelContainer
var _delete_layout: Button
var _done: Button
# Steps
var _steps: HBoxContainer
var _session_card: PanelContainer
var _options_card: PanelContainer
var _options_title: Label
var _mode_buttons := {}
var _type_buttons: Array[Button] = [] # one for each of TYPES
var _class: OptionButton
var _class_row: VBoxContainer
var _last_class := {} # the class last picked of a type (its place in TYPES)
var _laps_row: HBoxContainer
var _length: OptionButton
var _ai_row: HBoxContainer
var _ai_count: Label
var _skill_row: HBoxContainer
var _skill: PanelContainer
var _minutes_row: HBoxContainer
var _fuel_row: HBoxContainer
var _tank: Label
var _minutes: SpinBox
var _ghost_row: HBoxContainer
var _ghost: TextureButton
# Bottom
var _start: Button
var _board: Button


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	_top = UiStyle.header(self, "Single player", "steering-wheel", func() -> void: request.emit("back", null))
	_build_hero()
	_build_browser()
	_build_steps()
	_build_bottom()
	refresh()


# --- The chosen track ------------------------------------------------------------------

func _build_hero() -> void:
	var hero := HBoxContainer.new()
	_hero = hero
	hero.add_theme_constant_override("separation", 18)
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(hero)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero.add_child(left)
	_source_caption = UiStyle.section("Track", 15)
	left.add_child(_source_caption)
	_name = Label.new()
	_name.add_theme_font_override("font", UiStyle.FONT_BOLD)
	_name.add_theme_font_size_override("font_size", NAME_SIZES[0])
	_name.add_theme_color_override("font_color", Color.WHITE)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name.max_lines_visible = 2
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	left.add_child(_name)
	_details = _label("", 19, DIM)
	left.add_child(_details)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	left.add_child(gap)
	var row := HFlowContainer.new() # (on to a second line rather than widen the page)
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	left.add_child(row)
	_change = _button("Change track", _toggle_browser, row)
	_change.icon = UiStyle.icon("list")
	_edit_layout = _button("", _edit_layout_pressed, row)
	_edit_layout.name = "edit_layout"
	_edit_layout.icon = UiStyle.icon("route")
	# The map, in a dark well.
	var well := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.04, 0.045, 0.06, 0.85)
	s.set_corner_radius_all(14)
	s.set_border_width_all(1)
	s.border_color = UiStyle.LINE
	well.add_theme_stylebox_override("panel", s)
	well.custom_minimum_size = Vector2(MAP_WIDE, 0)
	hero.add_child(well)
	_map = TrackMap.new()
	_map.custom_minimum_size = Vector2(MAP_WIDE, 208)
	well.add_child(_map)


func _toggle_browser() -> void:
	_browsing = not _browsing
	refresh()
	if _browsing and _search.visible:
		_search.grab_focus()


# --- Track browser ----------------------------------------------------------------------

func _build_browser() -> void:
	_browser = VBoxContainer.new()
	_browser.add_theme_constant_override("separation", 10)
	_browser.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_browser)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	_browser.add_child(top)
	_sources = UiStyle.segmented(SOURCES.values(), func(i: int) -> void: _set_pref("source", SOURCES.keys()[i]))
	top.add_child(_sources)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	_done = UiStyle.primary(_button("Done", _toggle_browser, top), "player-play")
	_done.icon = null
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	_browser.add_child(tools)
	_order = TrackOrder.new()
	_order.setup("single")
	_order.changed.connect(func() -> void: _fill_list(true))
	tools.add_child(_order)
	_which_layouts = UiStyle.segmented(["My layouts", "Public Layouts"], func(i: int) -> void:
		_layouts_public = i == 1
		refresh())
	tools.add_child(_which_layouts)
	_search = LineEdit.new()
	_search.placeholder_text = "Search by track or creator"
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t: String) -> void: _fill_list())
	tools.add_child(_search)
	_open_file = _button("Open track file…", func() -> void: request.emit("open_file", null), tools)
	_refresh = _button("Refresh", func() -> void:
		if prefs.source == "layouts":
			_fetch_layouts()
		else:
			_fetch(prefs.source), tools)
	_refresh.icon = UiStyle.icon("refresh")
	_sign_in = _button("Sign in…", func() -> void: request.emit("sign_in", null), tools)
	_sign_in.icon = UiStyle.icon("login")
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.custom_minimum_size = Vector2(0, 120)
	_list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_list.item_selected.connect(func(_i: int) -> void:
		_remember()
		_show_track())
	_list.item_activated.connect(func(_i: int) -> void:
		_browsing = false
		refresh())
	_browser.add_child(_list)
	_status = _label("", 17, DIM)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var under := HBoxContainer.new()
	_browser.add_child(under)
	under.add_child(_status)
	_delete_layout = _button("Delete", _delete_layout_pressed, under)


# --- Steps -----------------------------------------------------------------------------

func _build_steps() -> void:
	_steps = HBoxContainer.new()
	_steps.add_theme_constant_override("separation", 12)
	add_child(_steps)

	# 1 Session
	_session_card = _step_card(1, "Session")
	var col: VBoxContainer = _session_card.get_meta("body")
	for m in MODES:
		var b := _choice(m[1], m[2], func() -> void: _set_pref("mode", m[0]))
		col.add_child(b)
		_mode_buttons[m[0]] = b

	# 2 Options for the session
	_options_card = _step_card(2, "Race")
	_options_title = _options_card.get_meta("title")
	col = _options_card.get_meta("body")
	_length = UiStyle.select(func(i: int) -> void:
		if LENGTHS[i][0] > 0:
			prefs.race_laps = LENGTHS[i][0]
		_set_pref("race_minutes", LENGTHS[i][1]), 136)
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
	_skill_row = _option_row(col, "AI", _skill)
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
	_ghost = UiStyle.switch(func(on: bool) -> void: _set_pref("ghost", on))
	_ghost_row = _option_row(col, "Ghost car", _ghost)
	_ghost_row.tooltip_text = "Race a see-through replay of your best lap on this track"

	# 3 Car class
	var cls := _step_card(3, "Car class")
	col = cls.get_meta("body")
	col.add_theme_constant_override("separation", 3)
	for i in TYPES.size():
		var b := _choice("", "", func() -> void: _pick_type(i))
		b.custom_minimum_size.y = 37 # (all of them have to fit the menu)
		var classes: Array = TYPES[i][2]
		_two_lines(b, TYPES[i][0], _about_class(classes[0]) if classes.size() == 1 else "%s · %d classes" % [TYPES[i][1], classes.size()])
		b.set_meta("about", _two_lines_sub(b).text)
		col.add_child(b)
		_type_buttons.append(b)
	_class_row = VBoxContainer.new()
	_class_row.add_theme_constant_override("separation", 2)
	col.add_child(_class_row)
	_class_row.add_child(UiStyle.section("Class", 15))
	_class = UiStyle.select(func(i: int) -> void: _set_pref("speed_class", _class.get_item_metadata(i)), 0)
	_class.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_class_row.add_child(_class)


## "17.5T FWD · top 57 km/h"
static func _about_class(c: String) -> String:
	var info: Dictionary = CarPhysics.SPEED_CLASSES[c]
	var motor: String = str(info.label).get_slice("(", 1).trim_suffix(")") + (" FWD" if info.get("fwd", false) else "")
	# (with two motors to choose from there's less room)
	return ("%s · %d km/h" if motor.contains("/") else "%s · top %d km/h") % [motor, _top_speed(c)]


static func _top_speed(c: String) -> int:
	return roundi(float(CarPhysics.SPEED_CLASSES[c].maxSpeed) * 3.6)


static func type_of(c: String) -> int:
	return TYPES.find_custom(func(t) -> bool: return t[2].has(c))


## A type of car: the class of it that was picked last, or the usual one.
func _pick_type(i: int) -> void:
	var classes: Array = TYPES[i][2]
	_set_pref("speed_class", _last_class.get(i, "club" if classes.has("club") else classes[0]))


## A numbered step card; its meta "body" is the column to fill, "title" the heading.
func _step_card(n: int, title: String) -> PanelContainer:
	var card := UiStyle.card(_steps, 14)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.0
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	var num := PanelContainer.new()
	var ns := StyleBoxFlat.new()
	ns.bg_color = UiStyle.ACCENT
	ns.set_corner_radius_all(14)
	ns.content_margin_left = 9
	ns.content_margin_right = 9
	num.add_theme_stylebox_override("panel", ns)
	num.custom_minimum_size = Vector2(28, 28)
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nl := Label.new()
	nl.text = str(n)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nl.add_theme_font_override("font", UiStyle.FONT_BOLD)
	nl.add_theme_font_size_override("font_size", 18)
	nl.add_theme_color_override("font_color", Color(0.1, 0.06, 0.02))
	num.add_child(nl)
	head.add_child(num)
	var t := UiStyle.section(title, 17)
	t.add_theme_color_override("font_color", Color.WHITE)
	head.add_child(t)
	card.set_meta("body", col)
	card.set_meta("title", t)
	return card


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


## A bold name over a small orange line, inside a _choice() with no text.
func _two_lines_sub(b: Button) -> Label:
	return b.find_children("*", "Label", true, false)[1]


func _two_lines(b: Button, title: String, sub: String) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", -7)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 12
	box.offset_right = -12
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	var t := Label.new()
	t.text = title
	t.add_theme_font_override("font", UiStyle.FONT_BOLD)
	t.add_theme_font_size_override("font_size", 18)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(t)
	var l := Label.new()
	l.text = sub
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS # (never out of the button)
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_constant_override("line_spacing", -5)
	l.add_theme_color_override("font_color", UiStyle.ACCENT_TEXT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l)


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


# --- Bottom ------------------------------------------------------------------------------

func _build_bottom() -> void:
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	add_child(bottom)
	var setup := _button("Setup Sheet", func() -> void: request.emit("setup", null), bottom)
	setup.icon = UiStyle.icon("tool")
	setup.custom_minimum_size = Vector2(0, 52)
	_board = _button("Leaderboard", func() -> void:
		if _selected_track() != null:
			request.emit("leaderboard", _selected_track()), bottom)
	_board.icon = UiStyle.icon("trophy")
	_board.custom_minimum_size = Vector2(0, 52)
	var times := _button("Lap times", func() -> void: request.emit("lap_times", null), bottom)
	times.icon = UiStyle.icon("stopwatch")
	times.custom_minimum_size = Vector2(0, 52)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(gap)
	_start = UiStyle.primary(_button("Start", _start_pressed, bottom), "player-play")
	_start.custom_minimum_size = Vector2(240, 58)
	_start.add_theme_font_size_override("font_size", 26)


func _label(text: String, size := 20, color := Color(0.92, 0.92, 0.92)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _button(text: String, on_press: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _step_list(key: String, values: Array, dir: int) -> void:
	var i := values.find(int(prefs[key]))
	if i < 0:
		i = values.find(5) if values.has(5) else 0
	_set_pref(key, values[clampi(i + dir, 0, values.size() - 1)])


# --- State ---------------------------------------------------------------------------------

## Shows the current choices and track list (on open, and after sign-in).
func refresh() -> void:
	if not is_node_ready():
		return
	UiStyle.set_title(_top, ("Race meeting: pick the track" if meeting else ("Move the room: pick the track" if changing else "Host a room: pick the track")) if host_mode else "Single player")
	UiStyle.segmented_select(_sources, SOURCES.keys().find(prefs.source))
	for key in _mode_buttons:
		_mode_buttons[key].set_pressed_no_signal(key == prefs.mode)
	var racing: bool = prefs.mode == "race"
	_session_card.visible = not host_mode
	_options_card.visible = not host_mode
	_options_title.text = ("Race" if racing else ("Timed" if prefs.mode == "timed" else "Practice")).to_upper()
	_laps_row.visible = racing
	_ai_row.visible = racing
	_skill_row.visible = racing
	_minutes_row.visible = prefs.mode == "timed"
	_ghost_row.visible = not racing
	_length.select(maxi(0, LENGTHS.find([0, int(prefs.race_minutes)] if int(prefs.race_minutes) > 0 else [int(prefs.race_laps), 0])))
	_ai_count.text = "%d car%s" % [int(prefs.ai), "" if int(prefs.ai) == 1 else "s"]
	_minutes.set_value_no_signal(int(prefs.minutes))
	_ghost.set_pressed_no_signal(bool(prefs.ghost))
	UiStyle.segmented_select(_skill, AiDriver.SKILLS.keys().find(prefs.skill))
	_start.text = ("Open the meeting" if meeting else ("Move the room here" if changing else "Host room")) if host_mode else ("Race" if racing else "Drive")
	_start.icon = UiStyle.icon("flag" if host_mode and meeting else ("users" if host_mode else "player-play"))
	var online: bool = prefs.source in ["mine", "public"]
	var signed_in: bool = client != null and client.is_signed_in()
	var laid: bool = prefs.source == "layouts"
	_which_layouts.visible = laid
	UiStyle.segmented_select(_which_layouts, 1 if _layouts_public else 0)
	_delete_layout.visible = laid and not _layouts_public
	_search.placeholder_text = "Search" if laid else "Search by track or creator" # (less room there)
	_delete_layout.text = "Delete"
	_search.visible = online or laid
	_open_file.visible = prefs.source == "files"
	_refresh.visible = (online or laid) and signed_in
	_sign_in.visible = (online or laid) and not signed_in
	if laid and _layouts[_layouts_key()] == null and _layouts_loading == "":
		_fetch_layouts()
	if online and signed_in and _online[prefs.source] == null and _loading != prefs.source:
		_fetch(prefs.source)
	_fill_list()


## Forget fetched lists (after signing in or out).
func clear_online() -> void:
	_online = {"mine": null, "public": null}
	_status_text = ""
	layouts_changed()


# --- Layouts for the outdoor tracks -----------------------------------------------------

func _layouts_key() -> String:
	return "public" if _layouts_public else "mine"


## One was saved: list yours again. (Everyone's too: it may be shared.)
func layouts_changed() -> void:
	_layouts = {"mine": null, "public": null}
	_layouts_error = ""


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
	_browsing = false
	_search.text = ""
	_pick_layout = id
	_set_pref("source", "layouts")


## Somebody's shared layout, picked and ready to race (from the Public Layouts page, which has them all).
func show_public_layout(layouts: Array, id: String) -> void:
	_layouts_public = true
	_layouts.public = _as_tracks(layouts)
	_layouts_error = ""
	_browsing = false
	_search.text = ""
	_pick_layout = id
	_set_pref("source", "layouts")


## Layouts as tracks to list and drive.
static func _as_tracks(layouts: Array) -> Array:
	var bases := {}
	for t in TrackLoader.outdoor_tracks().filter(func(b) -> bool: return not b.has("layout")):
		bases[OutdoorLayout.track_of(t)] = t
	return layouts.filter(func(l) -> bool: return bases.has(l.track)).map(func(l) -> Dictionary: return OutdoorLayout.entry(bases[l.track], l))


func _edit_layout_pressed() -> void:
	var t = _selected_track()
	if t != null:
		request.emit("layout", {"track": t, "mine": prefs.source == "layouts" and not _layouts_public})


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
		_layouts.mine = _as_tracks(LayoutStore.list())
		_layouts.public = null
	refresh()
	if not gone:
		_status.text = "It's in your profile and couldn't be deleted there: sign in and check your connection."


func _set_pref(key: String, value) -> void:
	prefs[key] = value
	request.emit("prefs", prefs)
	refresh()


## Keeps which track is picked in this list, for next time (each list has its own).
func _remember(t = _selected_track()) -> void:
	if t == null or str(prefs.get("tracks", {}).get(prefs.source, "")) == _key(t):
		return
	prefs["tracks"] = prefs.get("tracks", {}).merged({prefs.source: _key(t)}, true)
	request.emit("prefs", prefs)


## What tells a track from the rest of its list, whatever it's renamed on the website.
static func _key(t) -> String:
	if t.get("layout") is Dictionary and str(t.layout.get("id", "")) != "":
		return str(t.layout.id)
	return str(t.id) if str(t.get("id", "")) != "" else "%s %s" % [t.get("outdoor", ""), t.name]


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
		_fill_list(false, true)


## from_top: show the start of the list, not the track picked (it's just been sorted).
## still: leave it scrolled where it is (nobody pressed anything: new tracks have come).
func _fill_list(from_top := false, still := false) -> void:
	var previous = _selected_track()
	_list.clear()
	_shown = []
	var signed_in: bool = client != null and client.is_signed_in()
	var text := ""
	if prefs.source == "local":
		_shown = local_tracks
		text = "Real outdoor circuits that come with the game. Only drivers with the game can join: the website doesn't have them." if host_mode else "Real outdoor circuits that come with the game."
	elif prefs.source == "layouts":
		var all = _layouts[_layouts_key()]
		var q := _search.text.strip_edges().to_lower()
		for t in (all if all != null else []):
			if q == "" or str(t.name).to_lower().contains(q) or str(t.owner).to_lower().contains(q):
				_shown.append(t)
		if _layouts_loading == _layouts_key():
			text = "Loading…"
		elif _layouts_public and not signed_in:
			text = "Sign in with your RC Track Designer account to drive the layouts other players have shared."
		elif _layouts_error != "":
			text = _layouts_error
		elif all != null and not all.is_empty():
			text = "%d layout%s" % [_shown.size(), "" if _shown.size() == 1 else "s"]
		else:
			text = "Nobody has shared a layout yet." if _layouts_public else "None yet: under Outdoor tracks, pick one that offers Make a layout, such as Colchester."
		if host_mode:
			text += "   Only drivers with the game can join."
	elif prefs.source == "files":
		_shown = designs
		text = "Your designs from the track designer and the tracks in the open file. Open a JSON exported from the website, or sign in to use your website tracks."
	elif not signed_in:
		text = "Sign in with your RC Track Designer account (the website's) to drive your own tracks and everyone's public ones."
	elif _loading == prefs.source and _online[prefs.source] == null:
		text = "Loading…"
	else:
		var all = _online[prefs.source]
		var q := _search.text.strip_edges().to_lower()
		for t in (all if all != null else []):
			if q == "" or str(t.name).to_lower().contains(q) or str(t.owner).to_lower().contains(q):
				_shown.append(t)
		if all != null:
			text = "%d track%s" % [_shown.size(), "" if _shown.size() == 1 else "s"]
			if all.is_empty():
				text = "No tracks yet: design one on the website." if prefs.source == "mine" else "No public tracks yet."
		if _loading == prefs.source:
			text += "   Checking for new ones…"
		elif _status_text != "":
			text += "   " + _status_text
	_order.offer_newest(prefs.source != "local")
	var first = _shown[0] if not _shown.is_empty() else null # (whatever the order: what's picked for you doesn't depend on it)
	_shown = _order.sorted(_shown, _track_name)
	for t in _shown:
		var line := "%s   %s m" % [_track_name(t), _size_text(t)]
		if (prefs.source == "public" or prefs.source == "layouts" and _layouts_public) and str(t.get("owner", "")) != "":
			line += "   by " + str(t.owner)
		if t.get("official", false):
			line += "   ★ official"
		if prefs.source == "layouts" and not _layouts_public and t.layout.public:
			line += "   shared"
		_list.add_item(line)
	_status.text = text
	# Keep the selection (same track) or pick the first.
	var pick := maxi(0, _shown.find(first))
	for i in _shown.size():
		if previous != null and (_shown[i] == previous or still and str(previous.get("id", "")) != "" and str(_shown[i].get("id", "")) == str(previous.id)):
			pick = i # (or it's been changed on the website since)
	# The one you picked from this list last, even if that was before the game was closed.
	var last := str(prefs.get("tracks", {}).get(prefs.source, ""))
	for i in _shown.size():
		if last != "" and _key(_shown[i]) == last:
			pick = i
	if _pick_layout != "" and prefs.source == "layouts":
		for i in _shown.size():
			if str(_shown[i].layout.id) == _pick_layout:
				pick = i
				_remember(_shown[i])
		if _layouts_loading == "" and not _shown.is_empty():
			_pick_layout = ""
	if not _shown.is_empty():
		_list.select(pick)
		if from_top:
			_list.get_v_scroll_bar().value = 0.0
		elif not still:
			_list.ensure_current_is_visible()
	_show_track()


static func _track_name(t) -> String:
	return t.name if str(t.name).strip_edges() != "" else "(unnamed track)"


static func _size_text(t) -> String:
	return "%s × %s" % [str(snappedf(t.trackLength, 0.01)), str(snappedf(t.trackWidth, 0.01))]


## The hero shows the selected track; the browser opens by itself when there
## is nothing to pick yet.
func _show_track() -> void:
	_show_classes()
	_show_tank()
	var t = _selected_track()
	_source_caption.text = ("SELECTED TRACK · " + SOURCES[prefs.source]).to_upper()
	if t == null:
		_name.text = "No track"
		_details.text = "Pick one with Change track"
		_map.set_track(null)
	else:
		_name.text = _track_name(t).to_upper()
		var bits: PackedStringArray = []
		if str(t.get("owner", "")) != "":
			bits.append("by " + str(t.owner))
		if t.get("official", false):
			bits.append("★ official" + (" (%s)" % t.club if str(t.get("club", "")) != "" else ""))
		bits.append(_size_text(t) + " m")
		if t.get("layout") is Dictionary:
			var n: int = t.layout.barriers.size()
			bits.append("%d %s" % [n, OutdoorLayout.piece(t.layout.track, n)])
		elif str(t.get("outdoor", "")) != "":
			bits.append("outdoor circuit")
		else:
			bits.append("%d pieces" % (t.pieces.size() if t.get("pieces") is Array else 0))
		_details.text = " · ".join(bits)
		_map.set_track(t)
	_fit_name()
	_edit_layout.visible = OutdoorLayout.track_of(t) != "" and not host_mode
	_edit_layout.text = "Make a layout" if t == null or not (t.get("layout") is Dictionary) else ("Copy it" if _layouts_public or prefs.source != "layouts" else "Change it")
	_delete_layout.disabled = t == null
	_delete_layout.text = "Delete"
	var browse := _browsing or t == null
	_browser.visible = browse
	_map.custom_minimum_size.y = 130.0 if browse else 208.0 # (smaller, for more of the list)
	_hero.size_flags_vertical = Control.SIZE_FILL if browse else Control.SIZE_EXPAND_FILL
	_steps.visible = not browse
	_done.visible = t != null
	_change.text = "Use this track" if browse and t != null else "Change track"
	_start.disabled = t == null
	_board.visible = prefs.source in ["mine", "public"] and not host_mode
	_board.disabled = t == null or str(t.get("id", "")) == ""


func _fit_name() -> void:
	var room := 776.0 - 18.0 - MAP_WIDE
	var fits: int = NAME_SIZES[-1]
	for n: int in NAME_SIZES:
		if UiStyle.FONT_BOLD.get_string_size(_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x <= room - 4.0:
			fits = n
			break
	_name.add_theme_font_size_override("font_size", fits)


## The class to drive on the track picked: the 1:5 cars only go to some, and are
## chosen again when the track's one of those.
func speed_class() -> String:
	return CarPhysics.class_on(prefs.speed_class, _selected_track())


func _show_classes() -> void:
	var t = _selected_track()
	var now: String = prefs.speed_class if t == null else speed_class()
	var at := type_of(now)
	if type_of(prefs.speed_class) >= 0:
		_last_class[type_of(prefs.speed_class)] = prefs.speed_class
	for i in TYPES.size():
		var b := _type_buttons[i]
		var can: bool = t == null or CarPhysics.suits_track(TYPES[i][2][0], t)
		b.disabled = not can
		b.modulate.a = 1.0 if can else 0.45
		_two_lines_sub(b).text = b.get_meta("about") if can else ("Not at this track" if str(t.get("outdoor", "")) != "" else "Outdoor tracks only")
		b.tooltip_text = "" if can else "The 1:5 cars race at " + _big_tracks()
		b.set_pressed_no_signal(i == at)
	var classes: Array = TYPES[at][2] if at >= 0 else []
	_class_row.visible = classes.size() > 1
	_class.clear()
	for c: String in classes:
		_class.add_item("%s · %d km/h" % [str(CarPhysics.SPEED_CLASSES[c].label).get_slice(" (", 0), _top_speed(c)])
		_class.set_item_metadata(_class.item_count - 1, c)
	_class.select(classes.find(now))


func _big_tracks() -> String:
	var names: Array = []
	for t in local_tracks:
		var name := str(t.name).get_slice(":", 0)
		if CarPhysics.suits_track("tc5", t) and not t.has("layout") and not names.has(name):
			names.append(name)
	names.sort()
	return ", ".join(names)


func _selected_track():
	var sel := _list.get_selected_items() if _list != null else PackedInt32Array()
	if sel.is_empty() or sel[0] >= _shown.size():
		return null
	return _shown[sel[0]]


## Refuelling is for the 1:5 cars, on tracks with a box to do it in.
func _show_tank() -> void:
	_fuel_row.visible = not host_mode and speed_class() in CarSetup.BIG and Pits.has(_selected_track())
	_tank.text = "Off" if int(prefs.fuel) == 0 else "%d min" % int(prefs.fuel)


func _start_pressed() -> void:
	var t = _selected_track()
	if t == null:
		return
	_minutes.apply() # a number typed but not entered yet
	_remember(t)
	request.emit(("change_track" if changing else "host") if host_mode else "start", {"track": t, "mode": prefs.mode, "minutes": int(prefs.minutes), "speed_class": speed_class(), "meeting": host_mode and meeting,
		"leaderboard": prefs.source in ["mine", "public"] and str(t.get("id", "")) != "",
		"ghost": bool(prefs.ghost), "ai": int(prefs.ai), "skill": str(prefs.skill), "race_laps": int(prefs.race_laps), "race_minutes": int(prefs.race_minutes),
		"fuel": int(prefs.fuel) if _fuel_row.visible else 0})

## The track designer (port of the website's components/TrackDesigner.tsx),
## full screen on the desktop. Everything the website's designer does: signed
## in, designs save to your account (trackDesigns), with public/private,
## official club tracks (club reps and admins), copies of public tracks and
## comments, all under the website's Firestore rules. Signed out, designs
## save on this computer (user://designs). Track sets load from your account
## (or use the built-in pieces).
extends Control

## "close" (back to the main menu), "drive" (track dictionary), "tracks_changed"
## (a website track was saved: lists of tracks are out of date).
signal request(what: String, arg)

const DesignModel = preload("res://scripts/designer/design_model.gd")
const TrackGeometry = preload("res://scripts/track_geometry.gd")
const DesignCanvas = preload("res://scripts/designer/design_canvas.gd")
const ViewZoom = preload("res://scripts/view_zoom.gd")
const DesignStore = preload("res://scripts/designer/design_store.gd")
const TrackSets = preload("res://scripts/designer/track_sets.gd")
const PitTables = preload("res://scripts/pit_tables.gd")
const ViewPoints = preload("res://scripts/view_points.gd")
const HallPlan = preload("res://scripts/designer/hall_plan.gd")
const HallKind = preload("res://scripts/hall_kind.gd")
const HallMargins = preload("res://scripts/hall_margins.gd")
const HallBoards = preload("res://scripts/hall_boards.gd")
const RostrumStand = preload("res://scripts/rostrum_stand.gd")
const PdfExport = preload("res://scripts/designer/pdf_export.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const TrackOrder = preload("res://scripts/track_order.gd")
const Assets = preload("res://scripts/assets.gd")

## The smallest window it fits in at full size (a smaller one shrinks it).
const LEAST := Vector2(1536, 860)
const BG := Color(0.055, 0.062, 0.078)
const PANEL := UiStyle.CARD
const DIM := Color(0.62, 0.64, 0.68)
const OK_COLOUR := Color(0.45, 0.85, 0.55)
const WARN_COLOUR := Color(1.0, 0.72, 0.45)
const ERROR_COLOUR := Color(1.0, 0.5, 0.42)
const SNAP_MODES := [["45", "45 degrees"], ["22.5", "22.5 degrees"], ["infinite", "Infinite / Free rotation"]]

var client # FirebaseClient
var model := DesignModel.new()
var canvas: DesignCanvas
var read_only := false
var read_only_owner := ""
var dirty := false
var angle_snap := "45"
var track_sets: Array = []
var track_set_notice := ""
var visibility := "private"
var official := {"on": false, "club_id": "", "club_name": ""}
var profile = null # the website profile (username, role, clubId) when signed in
var clubs: Array = [] # [{id, name}] the clubs you can publish official tracks for
var busy := false

var _visibility_buttons := {}
var _visibility_box: VBoxContainer
var _club_box: VBoxContainer
var _club_pick: OptionButton
var _club_fixed: Label
var _official_check: CheckBox
var _comments_button: Button
var _comments_dialog: AcceptDialog
var _comments_list: VBoxContainer
var _comment_text: TextEdit
var _comment_status: Label
var _comment_post: Button
var _comment_as: Label
var _comments: Array = []
var _editing_comment := ""

var _name: LineEdit
var _badge: Label
var _save: Button
var _copy: Button
var _pdf: Button
var _drive: Button
var _message: Label
var _settings: PanelContainer
var _length: SpinBox
var _width: SpinBox
var _rostrum_height: SpinBox
var _hall: OptionButton
var _rostrum_buttons := {}
var _margin_rows := {} # side: {on: CheckBox, gap: SpinBox, tables: CheckBox}
var _margin_note: Label
var _timing_on: CheckBox
var _timing_corner: OptionButton
var _board_rows := {} # "info" / "tv": {on: CheckBox, side: OptionButton, at: HSlider}
var _hall_plan: HallPlan
var _table_add: Button
var _table_turn: Button
var _table_remove: Button
var _table_note: Label
var _point_adds: Array[Button] = []
var _point_remove: Button
var _point_note: Label
var _grid_count: SpinBox
var _grid_gap: SpinBox
var _sets: OptionButton
var _set_note: Label
var _palette: VBoxContainer
var _area_title: Label
var _placed: Label
var _validation_bar: Label
var _tools := {}
var _snap_mode: OptionButton
var _angle_box: HBoxContainer
var _angle_value: Label
var _validate: CheckButton
var _messages: VBoxContainer
var _message_count: Label
var _picking_toggle: Button
var _picking: VBoxContainer
var _open_dialog: AcceptDialog
var _open_tabs: TabContainer
var _confirm: ConfirmationDialog
var _file_dialog: FileDialog
var _validation_index := 0
var _page: ScrollContainer # all that's under the toolbar
var _work: HBoxContainer # the pieces and the track, under the settings
var _sets_loading := false
var _website_lists := {"mine": null, "public": null}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)
	_build_toolbar(root)
	_message = UiStyle.label("", 15, WARN_COLOUR)
	_message.visible = false
	root.add_child(_message)
	# All under the toolbar scrolls, where the settings and the track don't both fit.
	_page = ScrollContainer.new()
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_page)
	var parts := VBoxContainer.new()
	parts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parts.add_theme_constant_override("separation", 8)
	_page.add_child(parts)
	_build_settings(parts)
	_work = HBoxContainer.new()
	_work.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_work.add_theme_constant_override("separation", 10)
	parts.add_child(_work)
	_build_palette(_work)
	_build_area(_work)
	_page.resized.connect(_fit_page, CONNECT_DEFERRED)
	parts.minimum_size_changed.connect(_fit_page, CONNECT_DEFERRED)
	_settings.visibility_changed.connect(func() -> void: _page.scroll_vertical = 0)
	_build_dialogs()
	_build_comments()
	model.changed.connect(_on_model_changed)
	canvas.model = model
	canvas.selection_changed.connect(_refresh_tools)
	canvas.edited.connect(_mark_dirty)
	new_design()
	_refresh_sets()
	_load_profile()


## Where the settings and the track don't both fit, the track has the whole of the page to itself once it's scrolled to,
## as it does with the settings closed.
func _fit_page() -> void:
	var least := 0.0
	for part: Control in _work.get_children():
		least = maxf(least, part.get_combined_minimum_size().y)
	var above := _settings.get_combined_minimum_size().y + 8.0 if _settings.visible else 0.0
	_work.custom_minimum_size.y = 0.0 if above + least <= _page.size.y else _page.size.y


# --- Building the screen ---------------------------------------------------------------------

func _button(text: String, on_press: Callable, parent: Control, tip := "") -> Button:
	var b := UiStyle.button(text, on_press, parent)
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 16)
	return b


func _panel(parent: Control, colour := PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiStyle.card_style(12, colour))
	parent.add_child(p)
	return p


func _build_toolbar(root: VBoxContainer) -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	root.add_child(bar)
	var logo := TextureRect.new()
	logo.texture = Assets.texture("res://assets/ui/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(190, 64)
	bar.add_child(logo)
	_badge = UiStyle.label("", 15, WARN_COLOUR)
	_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.add_child(_badge)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(gap)
	_name = LineEdit.new()
	_name.placeholder_text = "Name this track design"
	_name.custom_minimum_size = Vector2(280, 0)
	_name.add_theme_font_size_override("font_size", 16)
	_name.text_changed.connect(func(t: String) -> void:
		model.name = t
		_mark_dirty())
	bar.add_child(_name)
	_button("New", func() -> void: _confirm_discard(new_design), bar, "Start a new design")
	bar.get_child(-1).custom_minimum_size = Vector2(0, 40)
	_button("Open…", _show_open, bar, "Open a design from this computer or the website")
	_save = _button("Save", save_design, bar, "Save this design (to your account when signed in)")
	_save.icon = UiStyle.icon("device-floppy")
	_copy = _button("Make a copy", make_copy, bar, "Copy this public track to your account to edit it")
	_comments_button = _button("Comments", _show_comments, bar, "Comments on this public track")
	_pdf = _button("Export PDF", _export_pdf, bar, "Export the track layout as a PDF")
	_button("Settings", func() -> void: _settings.visible = not _settings.visible, bar, "Track size, rostrum and the gaps to the walls").icon = UiStyle.icon("settings")
	_drive = UiStyle.primary(_button("Drive track", _drive_pressed, bar, "Drive this layout"), "player-play")
	_button("Main menu", func() -> void: _confirm_discard(func() -> void: request.emit("close", null)), bar).icon = UiStyle.icon("arrow-left")


func _build_settings(root: VBoxContainer) -> void:
	_settings = _panel(root)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	_settings.add_child(rows)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	rows.add_child(row)
	var info := VBoxContainer.new()
	info.add_child(UiStyle.label("Track settings", 20, Color.WHITE))
	var about := UiStyle.label("The racing area, and the hall round it.", 14, DIM)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(172, 0)
	info.add_child(about)
	row.add_child(info)
	_length = _spin("Track length", row)
	_width = _spin("Track width", row)
	_length.value_changed.connect(func(v: float) -> void:
		model.track_length = v
		model.touch()
		_mark_dirty())
	_width.value_changed.connect(func(v: float) -> void:
		model.track_width = v
		model.touch()
		_mark_dirty())
	var ros := VBoxContainer.new()
	ros.add_child(UiStyle.label("Rostrum position", 14, DIM))
	var buttons := HBoxContainer.new()
	ros.add_child(buttons)
	for pos in ["top", "bottom", "left", "right"]:
		var b := _button(pos.capitalize(), func() -> void:
			model.rostrum = pos
			model.touch()
			_mark_dirty(), buttons)
		b.toggle_mode = true
		_rostrum_buttons[pos] = b
	row.add_child(ros)
	_rostrum_height = _spin("Rostrum height", row)
	_rostrum_height.min_value = RostrumStand.LOWEST
	_rostrum_height.max_value = RostrumStand.HIGHEST
	_rostrum_height.step = RostrumStand.STEP
	_rostrum_height.tooltip_text = "How high the drivers stand above the floor: %s m is the usual. Its steps take up the same room at any height" % RostrumStand.STANDARD
	_rostrum_height.value_changed.connect(func(v: float) -> void:
		model.rostrum_height = RostrumStand.normalise(v)
		_mark_dirty())
	_visibility_box = VBoxContainer.new()
	row.add_child(_visibility_box)
	_build_boards(row)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	var close := _button("×", func() -> void: _settings.visible = false, row, "Close settings")
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var row2 := _build_margins(rows)
	_visibility_box.add_child(UiStyle.label("Who can view this track?", 14, DIM))
	var vis := HBoxContainer.new()
	_visibility_box.add_child(vis)
	for v in ["private", "public"]:
		var b := _button(v.capitalize(), func() -> void:
			if v == "private" and official.on:
				return
			visibility = v
			_mark_dirty(), vis)
		b.toggle_mode = true
		_visibility_buttons[v] = b
	_visibility_buttons.private.tooltip_text = "Only you can see this track"
	_visibility_buttons.public.tooltip_text = "Other signed-in users can see this track"
	_club_box = VBoxContainer.new()
	_club_box.add_child(UiStyle.label("Club publishing", 14, DIM))
	var club_row := HBoxContainer.new()
	club_row.add_theme_constant_override("separation", 10)
	_club_box.add_child(club_row)
	_club_pick = OptionButton.new()
	_club_pick.add_theme_font_size_override("font_size", 15)
	_club_pick.item_selected.connect(func(i: int) -> void:
		official.club_id = str(_club_pick.get_item_metadata(i))
		_refresh_all())
	club_row.add_child(_club_pick)
	_club_fixed = UiStyle.label("", 15)
	_club_fixed.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	club_row.add_child(_club_fixed)
	_official_check = CheckBox.new()
	_official_check.text = "Official track for this club"
	_official_check.add_theme_font_size_override("font_size", 15)
	_official_check.focus_mode = Control.FOCUS_NONE
	_official_check.toggled.connect(func(on: bool) -> void: _set_official(on))
	club_row.add_child(_official_check)
	var club_help := UiStyle.label("Making a track official automatically makes it public. Club Reps can only publish for their assigned club.", 13, DIM)
	club_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	club_help.custom_minimum_size = Vector2(300, 0)
	_club_box.add_child(club_help)
	row2.add_child(_club_box)


## Margins: a gap between the track and the wall on each side, how big, and
## whether it has pit tables; with a plan of the hall they make. Returns the
## row they are in. Kept low, to leave room for the track area.
func _build_margins(rows: VBoxContainer) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 24)
	rows.add_child(row)
	var box := VBoxContainer.new()
	row.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	head.add_child(UiStyle.label("Hall", 14, DIM))
	_hall = OptionButton.new()
	_hall.add_theme_font_size_override("font_size", 15)
	_hall.focus_mode = Control.FOCUS_NONE
	_hall.allow_reselect = true
	_hall.tooltip_text = "Which hall the track is in. The Forest of Dean, Holbeach, Rug Racers, Essex Winter Series, Kettering, UMCC Belfast, Crewe, Stoke and St Austell ones come at their real size: change the track's size and pick it again to make it fit"
	for kind: String in HallKind.KINDS:
		_hall.add_item(HallKind.LABELS[kind])
	_hall.item_selected.connect(func(i: int) -> void:
		model.set_hall(HallKind.KINDS[i])
		_rostrum_height.set_value_no_signal(model.rostrum_height)
		_mark_dirty()
		_refresh_all())
	head.add_child(_hall)
	head.add_child(UiStyle.label("Margins between the track and the walls", 14, DIM))
	_margin_note = UiStyle.label("", 13, UiStyle.ACCENT)
	head.add_child(_margin_note)
	box.add_child(head)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 20)
	box.add_child(sides)
	for side: String in HallMargins.SIDES:
		var on := CheckBox.new()
		on.text = side.capitalize()
		on.tooltip_text = "Is there a gap between the track and the wall on this side?"
		on.custom_minimum_size = Vector2(98, 0)
		var gap := SpinBox.new()
		gap.min_value = 0.0
		gap.max_value = HallMargins.MAX_GAP
		gap.step = 0.05
		gap.custom_arrow_step = 0.1
		gap.suffix = "m"
		gap.custom_minimum_size = Vector2(110, 0)
		gap.get_line_edit().add_theme_font_size_override("font_size", 16)
		var tables := CheckBox.new()
		tables.text = "Pit tables"
		tables.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tables.tooltip_text = "Pit tables need a gap of %s m or more" % HallMargins.TABLE_ROOM
		for c: CheckBox in [on, tables]:
			c.add_theme_font_size_override("font_size", 15)
			c.focus_mode = Control.FOCUS_NONE
		on.toggled.connect(func(yes: bool) -> void: _set_margin(side, 1.0 if yes else 0.0, yes and tables.button_pressed))
		gap.value_changed.connect(func(v: float) -> void: _set_margin(side, v, tables.button_pressed))
		tables.toggled.connect(func(yes: bool) -> void: _set_margin(side, gap.value, yes))
		var cell := VBoxContainer.new()
		var line := HBoxContainer.new()
		line.add_child(on)
		line.add_child(gap)
		cell.add_child(line)
		cell.add_child(tables)
		sides.add_child(cell)
		_margin_rows[side] = {"on": on, "gap": gap, "tables": tables}
	var points := HBoxContainer.new()
	points.add_theme_constant_override("separation", 10)
	box.add_child(points)
	for kind: String in ViewPoints.KINDS:
		var add := _button("Add a %s point" % kind, func() -> void:
			_hall_plan.pick_point(model.add_view_point(kind))
			_mark_dirty(), points, "Puts a %s point on the plan: then drag it to where they stand, on the track or round it" % kind)
		add.add_theme_color_override("font_color", ViewPoints.COLOURS[kind].lightened(0.35))
		_point_adds.append(add)
	_point_remove = _button("Remove", func() -> void:
		model.remove_view_point(_hall_plan.point)
		_hall_plan.pick_point(-1)
		_mark_dirty(), points, "Takes away the marshal or spectator point picked on the plan")
	_point_note = UiStyle.label("", 13, DIM)
	_point_note.custom_minimum_size = Vector2(300, 0)
	_point_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_point_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	points.add_child(_point_note)
	_hall_plan = HallPlan.new()
	_hall_plan.model = model
	_hall_plan.custom_minimum_size = Vector2(330, 165)
	_hall_plan.tooltip_text = "The hall: drag a pit table, or a marshal or spectator point, to move it"
	row.add_child(_hall_plan)
	_hall_plan.picked.connect(_refresh_margins)
	_hall_plan.moved.connect(_mark_dirty)
	var tables := VBoxContainer.new()
	tables.add_theme_constant_override("separation", 4)
	row.add_child(tables)
	_table_add = _button("Add a pit table", _add_table, tables, "Puts a folding table (1.8 × 0.75 m) by a wall: then drag it on the plan")
	var line := HBoxContainer.new()
	tables.add_child(line)
	_table_turn = _button("↻ Turn", func() -> void:
		var t: Dictionary = model.pit_tables[_hall_plan.selected]
		model.move_pit_table(_hall_plan.selected, Vector2(t.x, t.y), 0 if t.turn == 90 else 90)
		_mark_dirty(), line, "Turns the table picked on the plan")
	_table_remove = _button("Remove", func() -> void:
		model.remove_pit_table(_hall_plan.selected)
		_hall_plan.pick(-1)
		_mark_dirty(), line, "Takes away the table picked on the plan")
	_table_note = UiStyle.label("", 13, DIM)
	_table_note.custom_minimum_size = Vector2(190, 0)
	_table_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tables.add_child(_table_note)
	return row


## The race information board and the TV: on or off, which wall and where along it.
func _build_boards(row: HBoxContainer) -> void:
	var boards := VBoxContainer.new()
	boards.add_theme_constant_override("separation", 2)
	row.add_child(boards)
	for key: String in HallBoards.KEYS:
		var on := CheckBox.new()
		on.text = "Race board" if key == "info" else "TV"
		on.add_theme_color_override("font_color", HallPlan.BOARDS[key].lightened(0.35))
		on.add_theme_font_size_override("font_size", 15)
		on.custom_minimum_size = Vector2(130, 0)
		on.focus_mode = Control.FOCUS_NONE
		on.tooltip_text = "Is there a %s on a wall?" % HallBoards.LABELS[key].to_lower().replace("tv", "TV")
		var side := OptionButton.new()
		side.add_theme_font_size_override("font_size", 15)
		side.tooltip_text = "Which wall"
		for s: String in HallMargins.SIDES:
			side.add_item(s.capitalize())
		var at := HSlider.new()
		at.min_value = 0.0
		at.max_value = 1.0
		at.step = 0.01
		at.custom_minimum_size = Vector2(90, 0)
		at.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		at.tooltip_text = "Where along the wall (it keeps clear of doors)"
		on.toggled.connect(func(yes: bool) -> void: _set_board(key, "on", yes))
		side.item_selected.connect(func(i: int) -> void: _set_board(key, "side", HallMargins.SIDES[i]))
		at.value_changed.connect(func(v: float) -> void: _set_board(key, "at", v))
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		for c: Control in [on, side, at]:
			line.add_child(c)
		boards.add_child(line)
		_board_rows[key] = {"on": on, "side": side, "at": at}
	# The timing board, in a corner of the hall.
	_timing_on = CheckBox.new()
	_timing_on.text = "Timing board"
	_timing_on.add_theme_color_override("font_color", HallPlan.BOARDS.timing)
	_timing_on.add_theme_font_size_override("font_size", 15)
	_timing_on.custom_minimum_size = Vector2(130, 0)
	_timing_on.focus_mode = Control.FOCUS_NONE
	_timing_on.tooltip_text = "Is there a big timing board in a corner of the hall? It turns to face the rostrum"
	_timing_on.toggled.connect(func(yes: bool) -> void: _set_board("timing", "on", yes))
	_timing_corner = OptionButton.new()
	_timing_corner.add_theme_font_size_override("font_size", 15)
	_timing_corner.tooltip_text = "Which corner, as on the plan"
	for c: String in HallBoards.CORNERS:
		_timing_corner.add_item(c.capitalize())
	_timing_corner.item_selected.connect(func(i: int) -> void: _set_board("timing", "corner", HallBoards.CORNERS[i]))
	var timing := HBoxContainer.new()
	timing.add_theme_constant_override("separation", 8)
	timing.add_child(_timing_on)
	timing.add_child(_timing_corner)
	boards.add_child(timing)


func _set_margin(side: String, gap: float, tables: bool) -> void:
	model.set_margin(side, gap, tables)
	_mark_dirty()


func _add_table() -> void:
	var i := model.add_pit_table()
	if i < 0:
		_table_note.text = "No room: the gap by a wall needs to be %s m or more." % PitTables.DEEP
		_table_note.add_theme_color_override("font_color", UiStyle.ACCENT)
		return
	_hall_plan.pick(i)
	_mark_dirty()


func _set_board(key: String, what: String, value) -> void:
	model.set_board(key, what, value)
	_mark_dirty()


func _refresh_margins() -> void:
	var walls: Dictionary = model.hall_boards if model.hall_boards != null else HallBoards.standard(model.rostrum, model.hall_bounds())
	for key: String in _board_rows:
		var r: Dictionary = _board_rows[key]
		r.on.set_pressed_no_signal(walls[key].on)
		r.side.select(HallMargins.SIDES.find(walls[key].side))
		r.at.set_value_no_signal(walls[key].at)
		r.on.disabled = read_only
		r.side.disabled = read_only or not walls[key].on
		r.at.editable = not read_only and walls[key].on
	_timing_on.set_pressed_no_signal(walls.timing.on)
	_timing_corner.select(HallBoards.CORNERS.find(HallBoards.corner_of(walls, model.rostrum)))
	_timing_on.disabled = read_only
	_timing_corner.disabled = read_only or not walls.timing.on
	var m: Dictionary = model.hall_margins if model.hall_margins != null else HallMargins.standard(model.rostrum)
	var real := HallMargins.effective(HallMargins.with_mats(m, model.mats_side()), model.rostrum)
	var notes: Array[String] = []
	var tight := false
	for side: String in _margin_rows:
		var r: Dictionary = _margin_rows[side]
		var gap: float = m[side].gap
		r.on.set_pressed_no_signal(gap > 0.0)
		r.gap.set_value_no_signal(gap)
		r.tables.set_pressed_no_signal(m[side].pitTables)
		r.on.disabled = read_only
		r.gap.editable = not read_only and gap > 0.0
		var fits: bool = real[side].gap >= HallMargins.TABLE_ROOM - 0.001
		r.tables.disabled = read_only or (not fits and not m[side].pitTables)
		if side == model.rostrum and gap < HallMargins.ROSTRUM_ROOM:
			notes.append("%s: just enough room is left for the rostrum (%s m)." % [side.capitalize(), HallMargins.ROSTRUM_ROOM])
		elif side == model.mats_side() and gap < HallMargins.MATS_ROOM:
			notes.append("%s: just enough room is left for the crash mats (%s m)." % [side.capitalize(), HallMargins.MATS_ROOM])
		elif not fits and (gap > 0.0 or m[side].pitTables):
			tight = true
	if tight:
		notes.append("Pit tables need a gap of %s m or more." % HallMargins.TABLE_ROOM)
	_margin_note.text = "  ".join(notes)
	if _hall_plan.selected >= model.pit_tables.size():
		_hall_plan.selected = -1
	_hall_plan.read_only = read_only
	var one := _hall_plan.selected >= 0
	_table_add.disabled = read_only or model.pit_tables.size() >= PitTables.MOST
	_table_turn.disabled = read_only or not one
	_table_remove.disabled = read_only or not one
	var stand := TrackGeometry.rostrum_placement(model.rostrum, model.safe_length(), model.safe_width(), model.real_margins(), model.pit_tables, model.hall)
	var kept := PitTables.placed(model.pit_tables, model.real_margins(), model.rostrum, model.safe_length(), model.safe_width())
	var lost := model.pit_tables.size() - kept.filter(func(t) -> bool: return not PitTables.under_rostrum(t, stand, TrackGeometry.STEPS_RUN)).size()
	_table_note.add_theme_color_override("font_color", UiStyle.ACCENT if lost > 0 else DIM)
	_table_note.text = "%d table%s left out: no room with the rostrum and track." % [lost, "" if lost == 1 else "s"] if lost > 0 \
		else ("Drag tables on the plan. The rostrum makes room for them." if not model.pit_tables.is_empty() else "")
	if _hall_plan.point >= model.view_points.size():
		_hall_plan.point = -1
	for b in _point_adds:
		b.disabled = read_only or model.view_points.size() >= ViewPoints.MOST
	_point_remove.disabled = read_only or _hall_plan.point < 0
	_point_note.text = "%s is picked: drag it to where they stand." % ViewPoints.labels(model.view_points)[_hall_plan.point] if _hall_plan.point >= 0 \
		else ("Drag the points on the plan. " if not model.view_points.is_empty() else "") + "They're places to watch races and replays from."
	_hall_plan.queue_redraw()


func _spin(caption: String, parent: Control) -> SpinBox:
	var box := VBoxContainer.new()
	box.add_child(UiStyle.label(caption, 14, DIM))
	var s := SpinBox.new()
	s.min_value = 1.0
	s.max_value = 50.0
	s.step = 0.1
	s.suffix = "m"
	s.custom_minimum_size = Vector2(130, 0)
	s.get_line_edit().add_theme_font_size_override("font_size", 16)
	box.add_child(s)
	parent.add_child(box)
	return s


func _build_palette(work: HBoxContainer) -> void:
	var panel := _panel(work)
	panel.custom_minimum_size = Vector2(270, 0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	scroll.add_child(col)
	var pieces_head := UiStyle.section("Track pieces", 15)
	pieces_head.add_theme_color_override("font_color", UiStyle.ACCENT_TEXT)
	col.add_child(pieces_head)
	var avail := UiStyle.label("Available pieces", 24, Color.WHITE)
	avail.add_theme_font_override("font", UiStyle.FONT_BOLD)
	col.add_child(avail)
	col.add_child(UiStyle.label("Track set", 14, DIM))
	_sets = OptionButton.new()
	_sets.add_theme_font_size_override("font_size", 15)
	_sets.fit_to_longest_item = false
	_sets.clip_text = true
	_sets.item_selected.connect(func(i: int) -> void:
		model.track_set_id = str(_sets.get_item_metadata(i))
		track_set_notice = ""
		canvas.set_selection([], "")
		_mark_dirty()
		_refresh_all())
	col.add_child(_sets)
	_set_note = UiStyle.label("", 14, DIM)
	_set_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_set_note)
	_palette = VBoxContainer.new()
	_palette.add_theme_constant_override("separation", 6)
	col.add_child(_palette)
	var hint := UiStyle.label("Drag a piece onto the track area. Click a piece to select it, drag to move it (it snaps to nearby ends and walls), Ctrl/Shift-click or drag a box to select several.\n\nKeys: arrows rotate (←/→) and change length (↑/↓), Delete removes, L locks, Ctrl+Z / Ctrl+Y undo and redo.", 13, DIM)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)


func _group(parent: Control, caption: String) -> HBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.add_child(UiStyle.section(caption, 13))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	box.add_child(row)
	parent.add_child(box)
	return row


func _build_area(work: HBoxContainer) -> void:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	work.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	_area_title = UiStyle.label("", 16, DIM)
	_area_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_area_title)
	_validation_bar = UiStyle.label("", 16, OK_COLOUR)
	head.add_child(_validation_bar)
	_placed = UiStyle.label("", 15, DIM)
	_placed.custom_minimum_size = Vector2(110, 0)
	_placed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(_placed)
	# Editing tools, grouped as on the website.
	var tools_panel := _panel(col)
	var tools := HFlowContainer.new()
	tools.add_theme_constant_override("h_separation", 18)
	tools.add_theme_constant_override("v_separation", 6)
	tools_panel.add_child(tools)
	var g := _group(tools, "Edit")
	_tools.undo = _button("↶ Undo", _undo, g, "Undo last change (Ctrl+Z)")
	_tools.redo = _button("↷ Redo", _redo, g, "Redo last undone change (Ctrl+Y)")
	_tools.delete = _button("Delete", _delete, g, "Delete selected piece(s) (Delete)")
	g = _group(tools, "Transform")
	_tools.shorter = _button("← − →", func() -> void: _change_length(-1), g, "Use the next shorter available piece (↓)")
	_tools.longer = _button("← + →", func() -> void: _change_length(1), g, "Use the next longer available piece (↑)")
	_tools.rot_left = _button("↺ 45°", func() -> void: _rotate(-1), g, "Rotate anti-clockwise (←)")
	_tools.rot_right = _button("↻ 45°", func() -> void: _rotate(1), g, "Rotate clockwise (→)")
	_tools.duplicate = _button("Duplicate", _duplicate, g, "Duplicate selected piece(s)")
	g = _group(tools, "Angle snapping")
	_snap_mode = OptionButton.new()
	_snap_mode.add_theme_font_size_override("font_size", 15)
	for m in SNAP_MODES:
		_snap_mode.add_item(m[1])
	_snap_mode.item_selected.connect(func(i: int) -> void:
		angle_snap = SNAP_MODES[i][0]
		_refresh_tools())
	g.add_child(_snap_mode)
	_angle_box = HBoxContainer.new()
	_angle_value = UiStyle.label("", 16)
	_angle_value.custom_minimum_size = Vector2(70, 0)
	_angle_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_angle_value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_angle_box.add_child(_angle_value)
	_tools.angle_up = _button("▲", func() -> void: _nudge_angle(1), _angle_box, "Increase rotation by 1 degree")
	_tools.angle_down = _button("▼", func() -> void: _nudge_angle(-1), _angle_box, "Decrease rotation by 1 degree")
	g.add_child(_angle_box)
	g = _group(tools, "Validation")
	_validate = CheckButton.new()
	_validate.text = "Validate connections & layout"
	_validate.add_theme_font_size_override("font_size", 15)
	_validate.focus_mode = Control.FOCUS_NONE
	_validate.button_pressed = true
	_validate.toggled.connect(func(on: bool) -> void:
		canvas.validation = on
		canvas.queue_redraw()
		_refresh_all())
	g.add_child(_validate)
	g = _group(tools, "Curve")
	_tools.arc = _button("Draw curve", func() -> void:
		canvas.arc_mode = not canvas.arc_mode
		if canvas.arc_mode:
			canvas.flex_mode = ""
			canvas.measure_mode = false
			canvas.start_line_mode = false
			canvas.grid_mode = false
		_refresh_tools(), g, "A curved barrier: click its two ends (they snap to the ends of other pieces), then move the mouse to bend it and click again. Select it later to drag its ends, or the blue dot for its apex")
	g = _group(tools, "Flexible barrier & tape")
	_tools.flex = _button("Draw flexible barrier", func() -> void: _draw_flex("flex"), g, "The red and white one that bends: click each point it goes through, then the last one again to finish. Select it later to move its points, pull out new ones from the small dots, or right-click one to take it out")
	_tools.orange = _button("Lay orange tape", func() -> void: _draw_flex("orange-tape"), g, "Orange tape on the floor, to help drivers see the inside and outside edges of the track. It's only a guide: cars drive over it. Click each point it curves through, then the last one again to finish")
	_tools.tape = _button("Lay masking tape", func() -> void: _draw_flex("tape"), g, "Masking tape stuck to the floor, to show where cars are put down or pulled off: click each point, then the last one again to finish. Cars drive over it")
	g = _group(tools, "Bot dot curve")
	for colour in ["orange", "green"]:
		_tools[colour + "_dots"] = _button(colour.capitalize() + " dots", func() -> void: _draw_flex(colour + "-dots"), g, "A curve of 250 mm %s bot dots, 10 mm apart: click each point it goes through, then the last one again to finish. Select it later to move its points. Cars drive over them. Single dots are in the list of pieces" % colour)
	g = _group(tools, "Measure")
	_tools.measure = _button("Measure", func() -> void:
		canvas.measure_mode = not canvas.measure_mode
		if canvas.measure_mode:
			canvas.start_line_mode = false
			canvas.grid_mode = false
			canvas.arc_mode = false
			canvas.flex_mode = ""
		_refresh_tools(), g, "Click two points to measure (on a piece, it measures to its centre line)")
	_tools.measure_delete = _button("Delete measurement", func() -> void:
		model.delete_measurement(canvas.selected_measurement)
		canvas.selected_measurement = -1
		_mark_dirty(), g, "Delete the selected measurement")
	g = _group(tools, "Race direction")
	_tools.arrow = _button("➜ Add arrow", func() -> void:
		if model.direction_arrow == null:
			model.direction_arrow = {"x": 50.0, "y": 20.0, "rotation": 0.0}
			model.touch()
			_mark_dirty(), g, "Add a race direction arrow (drag it to move)")
	_tools.arrow_left = _button("↺", func() -> void: _rotate_arrow(-1), g, "Rotate arrow anti-clockwise 45 degrees")
	_tools.arrow_right = _button("↻", func() -> void: _rotate_arrow(1), g, "Rotate arrow clockwise 45 degrees")
	_tools.arrow_delete = _button("Delete", func() -> void:
		model.direction_arrow = null
		model.touch()
		_mark_dirty(), g, "Delete race direction arrow")
	g = _group(tools, "Start / timing line")
	_tools.start_line = _button("Draw start line", func() -> void:
		canvas.start_line_mode = not canvas.start_line_mode
		if canvas.start_line_mode:
			canvas.measure_mode = false
			canvas.grid_mode = false
			canvas.arc_mode = false
			canvas.flex_mode = ""
		_refresh_tools(), g, "Click the two ends of the start line, across the track (on a pipe, it snaps to its centre line). Cars line up behind it for heats, practice and timed sessions, and laps are timed across it")
	_tools.start_flip = _button("⇅ Flip", func() -> void:
		model.flip_start_line()
		_mark_dirty(), g, "Race the other way across the start line")
	_tools.start_delete = _button("Delete", func() -> void:
		canvas.start_line_mode = false
		model.delete_start_line()
		_mark_dirty(), g, "Delete the start line")
	g = _group(tools, "Finals grid")
	_tools.grid = _button("Place grid", func() -> void:
		canvas.grid_mode = not canvas.grid_mode
		if canvas.grid_mode:
			canvas.measure_mode = false
			canvas.start_line_mode = false
			canvas.arc_mode = false
			canvas.flex_mode = ""
		_refresh_tools(), g, "Click where the front position goes: the rest line up behind it. Finals start from these, place 1 at the front (12 at most). Drag them to move; Ctrl/Shift-click or drag a box to select several")
	_grid_count = _grid_spin(g, 1, TrackGeometry.MAX_GRID, 1, "How many to place at a time", func(v: float) -> void: if canvas != null: canvas.grid_count = int(v))
	_grid_count.value = 1
	g.add_child(UiStyle.label("spaced", 15, DIM))
	_grid_gap = _grid_spin(g, 0.5, 10.0, 0.1, "How far apart they are, front to front", func(v: float) -> void: if canvas != null: canvas.grid_spacing = v)
	_grid_gap.suffix = "m"
	_grid_gap.value = 1.1
	_tools.grid_left = _button("↺", func() -> void: _rotate_grid(-1), g, "Turn the selected positions anti-clockwise, by the angle snapping step")
	_tools.grid_right = _button("↻", func() -> void: _rotate_grid(1), g, "Turn the selected positions clockwise, by the angle snapping step")
	_tools.grid_flip = _button("⇅ Flip", func() -> void:
		if canvas.selected_grid.is_empty():
			model.flip_grid(range(model.grid.size()))
		else:
			canvas.set_grid_selection(model.flip_grid(canvas.selected_grid))
		_mark_dirty(), g, "For racing the other way: turns the selected positions (or all of them) round and reverses their order")
	_tools.grid_delete = _button("Delete", _delete_grid, g, "Delete the selected positions")
	g = _group(tools, "Lock")
	_tools.lock = _button("Lock", _toggle_lock, g, "Lock or unlock selected piece(s) (L)")
	# The track area.
	canvas = DesignCanvas.new()
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.custom_minimum_size = Vector2(400, 300)
	col.add_child(canvas)
	# Messages and the picking list.
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	col.add_child(bottom)
	var msg_panel := _panel(bottom)
	msg_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msg_panel.custom_minimum_size = Vector2(0, 116)
	var msg_col := VBoxContainer.new()
	msg_panel.add_child(msg_col)
	var mh := HBoxContainer.new()
	msg_col.add_child(mh)
	var mt := UiStyle.label("Messages", 19, Color.WHITE)
	mt.add_theme_font_override("font", UiStyle.FONT_BOLD)
	mt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mh.add_child(mt)
	_message_count = UiStyle.label("", 14, DIM)
	mh.add_child(_message_count)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	msg_col.add_child(scroll)
	_messages = VBoxContainer.new()
	_messages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_messages)
	var pick_panel := _panel(bottom)
	pick_panel.custom_minimum_size = Vector2(300, 116)
	var pick_col := VBoxContainer.new()
	pick_panel.add_child(pick_col)
	_picking_toggle = _button("▤ Picking list  ⌄", func() -> void:
		_picking.visible = not _picking.visible
		_refresh_picking(), pick_col)
	var pick_scroll := ScrollContainer.new()
	pick_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pick_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pick_col.add_child(pick_scroll)
	_picking = VBoxContainer.new()
	_picking.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_picking.visible = false
	pick_scroll.add_child(_picking)


## In the headset Windows' own file window would open on the monitor, out of sight.
func show_dialogs_inside(inside: bool) -> void:
	_file_dialog.use_native_dialog = not inside


func _build_dialogs() -> void:
	_confirm = ConfirmationDialog.new()
	_confirm.title = "Unsaved changes"
	_confirm.dialog_text = "This design has changes that aren't saved. Discard them?"
	_confirm.ok_button_text = "Discard"
	add_child(_confirm)
	_file_dialog = FileDialog.new()
	_file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.use_native_dialog = true
	_file_dialog.filters = PackedStringArray(["*.pdf ; PDF"])
	_file_dialog.title = "Export the track layout"
	_file_dialog.file_selected.connect(_write_pdf)
	add_child(_file_dialog)
	_open_dialog = AcceptDialog.new()
	_open_dialog.title = "Open a track design"
	_open_dialog.ok_button_text = "Close"
	_open_dialog.min_size = Vector2i(760, 560)
	_open_tabs = TabContainer.new()
	_open_tabs.custom_minimum_size = Vector2(740, 500)
	_open_dialog.add_child(_open_tabs)
	for tab in [["local", "This computer"], ["mine", "My website tracks"], ["public", "Public tracks"]]:
		var page := VBoxContainer.new()
		page.name = tab[1]
		page.set_meta("source", tab[0])
		var order := TrackOrder.new()
		order.setup("designs_" + tab[0], true)
		order.changed.connect(func() -> void: _fill_open_tab(page))
		page.add_child(order)
		page.set_meta("order", order)
		var list := ItemList.new()
		list.size_flags_vertical = Control.SIZE_EXPAND_FILL
		list.add_theme_font_size_override("font_size", 16)
		list.item_activated.connect(func(i: int) -> void: _open_item(tab[0], i))
		page.add_child(list)
		var row := HBoxContainer.new()
		page.add_child(row)
		var status := UiStyle.label("", 14, DIM)
		status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(status)
		if tab[0] == "local":
			_button("Delete", func() -> void: _delete_local(list), row, "Delete the selected design from this computer")
		else:
			_button("Refresh", func() -> void:
				_website_lists[tab[0]] = null
				_fill_open_tab(page), row)
		_button("Open", func() -> void:
			var sel := list.get_selected_items()
			if not sel.is_empty():
				_open_item(tab[0], sel[0]), row)
		_open_tabs.add_child(page)
	_open_tabs.tab_changed.connect(func(i: int) -> void: _fill_open_tab(_open_tabs.get_child(i)))
	add_child(_open_dialog)


# --- Designs ---------------------------------------------------------------------------------

func _confirm_discard(then: Callable) -> void:
	if not dirty or read_only:
		then.call()
		return
	for c in _confirm.confirmed.get_connections():
		_confirm.confirmed.disconnect(c.callable)
	_confirm.confirmed.connect(then, CONNECT_ONE_SHOT)
	_confirm.popup_centered()


func new_design() -> void:
	model.load_dict({"trackLength": 12, "trackWidth": 8, "rostrum": "bottom", "placedPieces": [], "hallMargins": HallMargins.none()})
	model.local_id = ""
	model.website_id = ""
	read_only = false
	read_only_owner = ""
	visibility = "private"
	official = {"on": false, "club_id": "", "club_name": ""}
	_settings.visible = true
	_after_load()
	_pick_default_set("")


func _after_load() -> void:
	canvas.whole()
	canvas.read_only = read_only
	canvas.measure_mode = false
	canvas.start_line_mode = false
	canvas.grid_mode = false
	canvas.arc_mode = false
	canvas.flex_mode = ""
	canvas.set_selection([], "")
	_name.text = model.name
	_length.set_value_no_signal(model.track_length)
	_width.set_value_no_signal(model.track_width)
	_rostrum_height.set_value_no_signal(model.rostrum_height)
	dirty = false
	_show_message("")
	_refresh_all()


func load_design(data: Dictionary, local_id := "", website_id := "", owner := "", editable := true) -> void:
	model.load_dict(data)
	model.local_id = local_id
	model.website_id = website_id
	read_only = not editable
	read_only_owner = owner
	visibility = "public" if data.get("visibility") == "public" else "private"
	official = {"on": data.get("officialClubTrack") == true,
		"club_id": str(data.get("officialClubId", "")) if data.get("officialClubId") is String else "",
		"club_name": str(data.get("officialClubName", "")) if data.get("officialClubName") is String else ""}
	_settings.visible = false
	_after_load()
	_pick_default_set(model.track_set_id)


func save_design() -> void:
	if busy:
		return
	if read_only:
		_show_message("This is a public track and can only be viewed here. Make a copy to edit it.")
		return
	if model.name.strip_edges() == "":
		_show_message("Please enter a name for your track design.")
		_name.grab_focus()
		return
	if not _signed_in():
		_save_here("Sign in to save it to your account.")
		return
	if model.track_set_id == "" or model.track_set_id == DesignStore.BUILT_IN_SET.id:
		_save_here("To save it to your account too, pick a track set under Available pieces: one of yours, or one that's been shared. (The website needs a real one.)")
		return
	var role := _role()
	var club := ""
	if official.on:
		club = official.club_id if official.club_id != "" else (_assigned_club() if role == "clubRep" else "")
		if club == "":
			_show_message("Your Club Rep account must be assigned to a club before it can publish an official track." if role == "clubRep" else "Select a club for this official track.")
			return
	var club_name := _club_name(club) if club != "" else ""
	busy = true
	_show_message("Saving…")
	_refresh_all()
	await _refresh_username()
	var data := _track_fields()
	data["visibility"] = "public" if official.on else visibility
	# Somebody else's track set: the track is saved with your own copy of it.
	var picked = current_set()
	var new_set := {}
	if picked is Dictionary and TrackSets.is_public(picked, client.uid):
		var mine := TrackSets.copy_of(picked, track_sets, client.uid)
		if mine == "":
			new_set = TrackSets.copied(picked, client.uid, data.ownerName, data.ownerUsername, client.new_doc_id)
			mine = client.new_doc_id()
		data["trackSetId"] = mine
	var code := 0
	var creating := model.website_id == ""
	if creating:
		data["officialClubTrack"] = official.on
		data["officialClubId"] = club if club != "" else null
		data["officialClubName"] = club_name if club_name != "" else null
		data["officialClubTrackBy"] = client.uid if official.on else null
		var stamps := ["createdAt", "updatedAt"]
		if official.on:
			stamps.append("officialClubTrackAt")
		else:
			data["officialClubTrackAt"] = null
		var id: String = client.new_doc_id()
		code = await _commit_track(id, data, null, stamps, false, new_set)
		if code == 200:
			model.website_id = id
	else:
		var mask := data.keys()
		if data.visibility == "public":
			mask.append("ownerEmail") # (deleted, as the website does)
		if not data.has("hall"):
			mask.append("hall") # (deleted: back in the club hall)
		code = await _commit_track(model.website_id, data, mask, ["updatedAt"], true, new_set)
	busy = false
	if code == 200:
		dirty = false
		official.club_id = club
		official.club_name = club_name
		if not new_set.is_empty():
			track_sets.push_front(new_set.merged({"id": data.trackSetId}))
		if model.track_set_id != data.trackSetId:
			model.track_set_id = data.trackSetId
			track_set_notice = ""
			_fill_sets()
		_show_message(("Track design saved successfully." if creating else "Track changes saved successfully.") +
			("" if new_set.is_empty() else " The track set was added to your own as \"%s\"." % new_set.name))
		request.emit("tracks_changed", null)
	elif code == 403 and _username() == "":
		_save_here("Your account can't save tracks until it has a username: set one at rc-track-sim.vercel.app/account, then press Save again.", true)
	else:
		_save_here("It couldn't be saved to your account. Please try again later.", true)
	_refresh_all()


## Saves it on this computer, so it's never lost, and says why it isn't in their account.
func _save_here(why: String, failed := false) -> void:
	var first := model.local_id == ""
	var id := DesignStore.write(model.local_id, model.to_dict())
	if id == "":
		_show_message("Unable to save the track design. Please try again.", true)
		return
	model.local_id = id
	dirty = failed and model.website_id != "" # (the website still has the old one)
	_show_message(("Track design saved on this computer. " if first else "Track changes saved on this computer. ") + why, failed)
	_refresh_all()


## Saves the track, and with it your copy of its track set if there's a new
## one: both are saved, or neither.
func _commit_track(id: String, data: Dictionary, mask, stamps: Array, must_exist: bool, new_set: Dictionary) -> int:
	if new_set.is_empty():
		return await client.firestore_commit("trackDesigns/" + id, data, mask, stamps, must_exist)
	return await client.firestore_commit_all([
		client.write_of("trackSets/" + str(data.trackSetId), new_set, null, ["createdAt", "updatedAt"], false),
		client.write_of("trackDesigns/" + id, data, mask, stamps, must_exist)])


## Your username as it is now: it can be chosen on the website while the game
## is running, and the rules refuse a track with any other.
func _refresh_username() -> void:
	var now = await client.fetch_profile()
	if now is Dictionary:
		profile = now


## The fields every save writes (the website's trackData, without the
## official-club ones).
func _track_fields() -> Dictionary:
	var d := model.to_dict()
	d.erase("copiedFrom")
	d["ownerId"] = client.uid
	d["ownerName"] = str(profile.get("displayName", "")) if profile is Dictionary and profile.get("displayName") != null else ""
	d["ownerUsername"] = _username()
	return d


func make_copy() -> void:
	if not read_only or busy or not _signed_in():
		return
	busy = true
	_refresh_all()
	await _refresh_username()
	var data := _track_fields()
	data["name"] = "%s (Copy)" % (model.name.strip_edges() if model.name.strip_edges() != "" else "Untitled Track")
	data["visibility"] = "private"
	for f in ["officialClubTrack", "officialClubId", "officialClubName", "officialClubTrackBy", "officialClubTrackAt"]:
		data[f] = false if f == "officialClubTrack" else null
	var id: String = client.new_doc_id()
	var code: int = await client.firestore_commit("trackDesigns/" + id, data, null, ["createdAt", "updatedAt"], false)
	busy = false
	if code != 200:
		_show_message("Unable to copy this public track. Please try again.", true)
		_refresh_all()
		return
	load_design(data, "", id, "", true)
	_show_message("Copied to your tracks. You can edit it now.")
	request.emit("tracks_changed", null)


func _set_official(on: bool) -> void:
	if busy or on == official.on:
		return
	if model.website_id == "":
		official.on = on
		if on:
			visibility = "public"
		_mark_dirty()
		return
	var role := _role()
	var club: String = _assigned_club() if role == "clubRep" else official.club_id
	if on and club == "":
		_show_message("Your Club Rep account is not assigned to a club." if role == "clubRep" else "Select a club before marking this track official.")
		_refresh_all()
		return
	var club_name := _club_name(club) if club != "" else ""
	var fields := {"officialClubTrack": on, "officialClubId": club if on else null, "officialClubName": club_name if on and club_name != "" else null,
		"officialClubTrackBy": client.uid if on else null, "visibility": "public" if on else visibility}
	var stamps := ["updatedAt"]
	if on:
		stamps.append("officialClubTrackAt")
	else:
		fields["officialClubTrackAt"] = null
	busy = true
	_refresh_all()
	var code: int = await client.firestore_commit("trackDesigns/" + model.website_id, fields, fields.keys() + (["officialClubTrackAt"] if on else []), stamps, true)
	busy = false
	if code == 200:
		official = {"on": on, "club_id": club if on else "", "club_name": club_name if on else ""}
		if on:
			visibility = "public"
		_show_message(("Track marked official for %s." % (club_name if club_name != "" else "the selected club")) if on else "Official track status removed.")
		request.emit("tracks_changed", null)
	else:
		_show_message("Unable to change official track status. Please try again.", true)
	_refresh_all()


# --- Account ------------------------------------------------------------------------------------

func _signed_in() -> bool:
	return client != null and client.is_signed_in()


func _role() -> String:
	return str(profile.get("role", "user")) if profile is Dictionary else "user"


func _assigned_club() -> String:
	return str(profile.get("clubId", "")) if profile is Dictionary and profile.get("clubId") is String else ""


func _username() -> String:
	if profile is Dictionary and str(profile.get("username", "")).strip_edges() != "":
		return str(profile.username).strip_edges()
	return str(profile.get("displayName", "")) if profile is Dictionary and profile.get("displayName") != null else ""


func _club_name(id: String) -> String:
	for c in clubs:
		if c.id == id:
			return c.name
	return official.club_name if id == official.club_id else ""


## Your profile and the clubs you can publish for (call when the account changes).
func _load_profile() -> void:
	profile = null
	clubs = []
	if not _signed_in():
		_refresh_all()
		return
	profile = await client.fetch_profile()
	match _role():
		"admin":
			var r: Dictionary = await client.firestore_list("clubs")
			for d in r.docs:
				if str(d.data.get("name", "")) != "":
					clubs.append({"id": d.id, "name": str(d.data.name)})
			clubs.sort_custom(func(a, b) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0)
		"clubRep":
			if _assigned_club() != "":
				var c: Dictionary = await client.firestore_get("clubs/" + _assigned_club())
				if c.data is Dictionary:
					clubs = [{"id": _assigned_club(), "name": str(c.data.get("name", ""))}]
	_refresh_all()


# --- Comments ----------------------------------------------------------------------------

func _build_comments() -> void:
	_comments_dialog = AcceptDialog.new()
	_comments_dialog.title = "Track comments"
	_comments_dialog.ok_button_text = "Close"
	_comments_dialog.min_size = Vector2i(720, 600)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(700, 540)
	col.add_theme_constant_override("separation", 8)
	_comments_dialog.add_child(col)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_comments_list = VBoxContainer.new()
	_comments_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_comments_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_comments_list)
	_comment_status = UiStyle.label("", 14, WARN_COLOUR)
	_comment_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_comment_status)
	col.add_child(UiStyle.label("Add a comment", 14, DIM))
	_comment_text = TextEdit.new()
	_comment_text.placeholder_text = "Share a thought about this track…"
	_comment_text.custom_minimum_size = Vector2(0, 90)
	_comment_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_comment_text.text_changed.connect(func() -> void:
		if _comment_text.text.length() > 1000:
			_comment_text.text = _comment_text.text.left(1000)
		_comment_post.disabled = busy or _comment_text.text.strip_edges() == "")
	col.add_child(_comment_text)
	var foot := HBoxContainer.new()
	col.add_child(foot)
	_comment_as = UiStyle.label("", 14, DIM)
	_comment_as.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_comment_as)
	_comment_post = _button("Post comment", _post_comment, foot)
	add_child(_comments_dialog)


func _show_comments() -> void:
	if model.website_id == "":
		return
	_comments_dialog.popup_centered()
	_editing_comment = ""
	await _load_comments()


func _load_comments() -> void:
	_comment_status.text = "Loading comments…"
	_render_comments()
	var r: Dictionary = await client.firestore_list("trackDesigns/%s/comments" % model.website_id)
	if r.code != 200:
		_comments = []
		_comment_status.text = "Unable to load comments for this track."
	else:
		_comments = r.docs.map(func(d) -> Dictionary:
			var c: Dictionary = d.data.duplicate()
			c["id"] = d.id
			return c)
		_comments.sort_custom(func(a, b) -> bool: return str(a.get("createdAt", "~")) < str(b.get("createdAt", "~")))
		_comment_status.text = ""
	_comments_button.text = "Comments (%d)" % _comments.size()
	_render_comments()


static func _comment_date(stamp) -> String:
	var ms: int = load("res://scripts/firebase_client.gd").timestamp_ms(stamp)
	if ms <= 0:
		return "Just now"
	var d := Time.get_date_dict_from_unix_time(ms / 1000)
	return "%d %s %d" % [d.day, ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][d.month - 1], d.year]


func _render_comments() -> void:
	for c in _comments_list.get_children():
		c.queue_free()
	_comment_as.text = "Commenting as " + (_username() if _username() != "" else "Racer")
	_comment_post.disabled = busy or _comment_text.text.strip_edges() == ""
	if _comments.is_empty():
		_comments_list.add_child(UiStyle.label("No comments yet. Be the first to comment." if _comment_status.text == "" else "", 15, DIM))
		return
	for c in _comments:
		var card := _panel(_comments_list, Color(0.17, 0.18, 0.22))
		var col := VBoxContainer.new()
		card.add_child(col)
		var head := HBoxContainer.new()
		col.add_child(head)
		var who := UiStyle.label("%s   ·   %s" % [str(c.get("authorUsername", "Racer")) if str(c.get("authorUsername", "")) != "" else "Racer", _comment_date(c.get("createdAt"))], 15, Color.WHITE)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(who)
		var own: bool = str(c.get("authorId", "")) == client.uid
		if own and _editing_comment != c.id:
			_button("Edit", func() -> void:
				_editing_comment = c.id
				_render_comments(), head).disabled = busy
			_button("Delete", func() -> void: _delete_comment(c), head).disabled = busy
		if _editing_comment == c.id:
			var edit := TextEdit.new()
			edit.text = str(c.get("text", ""))
			edit.custom_minimum_size = Vector2(0, 90)
			edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			col.add_child(edit)
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_END
			col.add_child(row)
			_button("Cancel", func() -> void:
				_editing_comment = ""
				_render_comments(), row).disabled = busy
			_button("Save changes", func() -> void: _save_comment(c, edit.text), row).disabled = busy
		else:
			var text := UiStyle.label(str(c.get("text", "")), 15)
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(text)


func _post_comment() -> void:
	var text := _comment_text.text.strip_edges()
	if busy or text == "" or model.website_id == "":
		return
	if _username() == "":
		_comment_status.text = "Your account needs a username before you can comment."
		return
	busy = true
	_render_comments()
	var id: String = client.new_doc_id()
	var fields := {"authorId": client.uid, "authorUsername": _username(), "text": text}
	var code: int = await client.firestore_commit("trackDesigns/%s/comments/%s" % [model.website_id, id], fields, null, ["createdAt"], false)
	busy = false
	if code == 200:
		_comment_text.text = ""
		fields["id"] = id
		_comments.append(fields)
		_comments_button.text = "Comments (%d)" % _comments.size()
		_comment_status.text = ""
	else:
		_comment_status.text = "Unable to add your comment. Please try again."
	_render_comments()


func _save_comment(c: Dictionary, new_text: String) -> void:
	var text := new_text.strip_edges().left(1000)
	if text == "":
		_comment_status.text = "Comment cannot be empty."
		return
	busy = true
	_render_comments()
	var code: int = await client.firestore_commit("trackDesigns/%s/comments/%s" % [model.website_id, c.id], {"text": text}, ["text"], [], true)
	busy = false
	if code == 200:
		c.text = text
		_editing_comment = ""
		_comment_status.text = ""
	else:
		_comment_status.text = "Unable to save your comment. Please try again."
	_render_comments()


func _delete_comment(c: Dictionary) -> void:
	var ask := ConfirmationDialog.new()
	ask.dialog_text = "Delete this comment?"
	ask.ok_button_text = "Delete"
	ask.confirmed.connect(func() -> void:
		busy = true
		_render_comments()
		var code: int = await client.firestore_delete("trackDesigns/%s/comments/%s" % [model.website_id, c.id])
		busy = false
		if code == 200:
			_comments.erase(c)
			_comments_button.text = "Comments (%d)" % _comments.size()
			_comment_status.text = ""
		else:
			_comment_status.text = "Unable to delete your comment. Please try again."
		_render_comments())
	ask.visibility_changed.connect(func() -> void:
		if not ask.visible:
			ask.queue_free())
	add_child(ask)
	ask.popup_centered()


func _show_message(text: String, error := false) -> void:
	_message.text = text
	_message.visible = text != ""
	_message.add_theme_color_override("font_color", ERROR_COLOUR if error else WARN_COLOUR)


func _mark_dirty() -> void:
	if not read_only:
		dirty = true
		if _message.visible and _message.text.begins_with("Track"):
			_show_message("")
	_refresh_all()


func _on_model_changed() -> void:
	canvas.queue_redraw()


func _drive_pressed() -> void:
	if model.pieces.is_empty():
		return
	var track = TrackLoader.normalise(model.to_dict())
	if track != null:
		if track.name == "":
			track.name = "Untitled Track"
		request.emit("drive", track)


func _export_pdf() -> void:
	if model.pieces.is_empty():
		return
	var base := model.name.strip_edges() if model.name.strip_edges() != "" else "track-layout"
	_file_dialog.current_file = base.validate_filename() + ".pdf"
	_file_dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	_file_dialog.popup_centered_ratio(0.6)


func _write_pdf(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_show_message("Couldn't write %s." % path.get_file(), true)
		return
	f.store_buffer(PdfExport.build(model, model.picking_list(_connector_types())))
	f.close()
	_show_message("Exported %s." % path.get_file())
	OS.shell_open(path)


# --- Opening ----------------------------------------------------------------------------------

func _show_open() -> void:
	_confirm_discard(func() -> void:
		_open_dialog.popup_centered()
		_fill_open_tab(_open_tabs.get_current_tab_control()))


func _fill_open_tab(page: Control) -> void:
	var source: String = page.get_meta("source")
	var list: ItemList = page.get_child(1)
	var status: Label = page.get_child(2).get_child(0)
	var order: TrackOrder = page.get_meta("order")
	list.clear()
	var items: Array = []
	if source == "local":
		items = order.sorted(DesignStore.list(), func(d) -> String: return _design_name(d.data))
		for d in items:
			list.add_item("%s   %s × %s m   %d pieces   %s" % [_design_name(d.data), d.data.get("trackLength", "?"), d.data.get("trackWidth", "?"),
				(d.data.get("placedPieces", []) as Array).size(), Time.get_datetime_string_from_unix_time(d.modified, true).substr(0, 16)])
		status.text = "%d design%s saved on this computer." % [items.size(), "" if items.size() == 1 else "s"] if not items.is_empty() else "No designs saved on this computer yet."
	elif client == null or not client.is_signed_in():
		status.text = "Sign in with your RC Track Designer account (in the main menu) to open your website tracks and public tracks."
	elif _website_lists[source] == null:
		status.text = "Loading…"
		var r: Dictionary = await client.fetch_tracks(source)
		_website_lists[source] = r.tracks
		if _open_dialog.visible and _open_tabs.get_current_tab_control() == page:
			_fill_open_tab(page)
			if r.error != "":
				status.text = r.error
		return
	else:
		items = order.sorted(_website_lists[source], _design_name)
		for t in items:
			var line := "%s   %s × %s m" % [_design_name(t), str(snappedf(t.trackLength, 0.01)), str(snappedf(t.trackWidth, 0.01))]
			if source == "public" and str(t.get("owner", "")) != "":
				line += "   by " + str(t.owner)
			if t.get("official", false):
				line += "   ★ official"
			list.add_item(line)
		status.text = ("%d track%s. " % [items.size(), "" if items.size() == 1 else "s"]) + \
			("Your own tracks open for editing; Save updates them on the website." if source == "mine" else "Other people's public tracks open view only; make a copy to edit one.")
	page.set_meta("items", items)


static func _design_name(d: Dictionary) -> String:
	var n := str(d.get("name", "")).strip_edges()
	return n if n != "" else "(unnamed track)"


func _open_item(source: String, i: int) -> void:
	var page := _open_tabs.get_current_tab_control()
	var items: Array = page.get_meta("items", [])
	if i < 0 or i >= items.size():
		return
	if source == "local":
		var d: Dictionary = items[i]
		_open_dialog.hide()
		load_design(d.data, d.id)
		return
	var t: Dictionary = items[i]
	var status: Label = page.get_child(2).get_child(0)
	status.text = "Opening…"
	# The full design (measurements, locks, track set) isn't in the list.
	var full = await client.fetch_design(str(t.id))
	if not (full is Dictionary):
		status.text = "Couldn't open this track from the website."
		return
	_open_dialog.hide()
	var mine: bool = str(full.get("ownerId", "")) == client.uid
	load_design(full, "", str(t.id), str(t.get("owner", "")), mine)


func _delete_local(list: ItemList) -> void:
	var sel := list.get_selected_items()
	var page := _open_tabs.get_current_tab_control()
	var items: Array = page.get_meta("items", [])
	if sel.is_empty() or sel[0] >= items.size():
		return
	var d: Dictionary = items[sel[0]]
	var ask := ConfirmationDialog.new()
	ask.dialog_text = "Delete \"%s\" from this computer? This can't be undone." % _design_name(d.data)
	ask.ok_button_text = "Delete"
	ask.confirmed.connect(func() -> void:
		DesignStore.remove(d.id)
		if model.local_id == d.id:
			model.local_id = ""
			dirty = true
		_fill_open_tab(page))
	ask.visibility_changed.connect(func() -> void:
		if not ask.visible:
			ask.queue_free())
	add_child(ask)
	ask.popup_centered()


# --- Track sets ----------------------------------------------------------------------------

## Reloads the track sets (call when the account changes).
func refresh_account() -> void:
	_website_lists = {"mine": null, "public": null}
	_refresh_sets()
	_load_profile()


func _refresh_sets() -> void:
	if _sets_loading:
		return
	if client == null or not client.is_signed_in():
		track_sets = [DesignStore.BUILT_IN_SET]
		_fill_sets()
		return
	_sets_loading = true
	if track_sets.is_empty():
		track_sets = [DesignStore.BUILT_IN_SET]
		_fill_sets()
	_set_note.text = "Loading track sets…"
	_set_note.visible = true
	var r: Dictionary = await client.fetch_track_sets()
	_sets_loading = false
	track_sets = r.sets + [DesignStore.BUILT_IN_SET]
	_fill_sets()
	if r.error != "":
		_set_note.text = r.error
	if model.track_set_id == "" or not track_sets.any(func(s) -> bool: return s.id == model.track_set_id):
		_pick_default_set(model.track_set_id)


func _pick_default_set(saved: String) -> void:
	track_set_notice = ""
	if saved != "" and track_sets.any(func(s) -> bool: return s.id == saved):
		model.track_set_id = saved
	else:
		if saved != "" and not _sets_loading:
			track_set_notice = "This design was saved with a different track set. Your first available track set has been selected."
		model.track_set_id = track_sets[0].id if not track_sets.is_empty() else ""
	_fill_sets()


func _fill_sets() -> void:
	_sets.clear()
	for i in track_sets.size():
		_sets.add_item(TrackSets.label(track_sets[i], client.uid if client != null else ""))
		_sets.set_item_tooltip(i, _sets.get_item_text(i))
		_sets.set_item_metadata(i, track_sets[i].id)
		if track_sets[i].id == model.track_set_id:
			_sets.select(i)
	_sets.disabled = read_only
	var signed_in: bool = client != null and client.is_signed_in()
	_set_note.text = track_set_notice if track_set_notice != "" else \
		("" if signed_in else "Sign in (main menu) to use your website track sets; until then every piece is available.")
	_set_note.visible = _set_note.text != ""
	_fill_palette()
	_refresh_all()


func current_set():
	for s in track_sets:
		if s.id == model.track_set_id:
			return s
	return null


func _connector_types() -> Array:
	var s = current_set()
	var out: Array = []
	if s != null:
		for p in s.get("pieces", []):
			if str(p.get("type", "")) in DesignModel.CONNECTOR_TYPES:
				out.append(str(p.type))
	return out


func _fill_palette() -> void:
	for c in _palette.get_children():
		c.queue_free()
	var s = current_set()
	if s == null:
		return
	var order := {"straight": 0, "oval": 1, "low-straight": 2, "orange-dot": 3, "green-dot": 4, "yellow-marker": 5, "red-marker": 6}
	var list: Array = s.get("pieces", []).filter(func(p) -> bool: return order.has(str(p.get("type", ""))))
	list.sort_custom(func(a, b) -> bool:
		if order[a.type] != order[b.type]:
			return order[a.type] < order[b.type]
		return float(a.get("length", 0)) > float(b.get("length", 0)))
	for p in list:
		_palette.add_child(_piece_card(p))


func _piece_card(p: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 50)
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = read_only
	var marker := DesignModel.is_marker(p.type)
	var dot := DesignModel.FloorPiece.is_dot(p.type)
	var kind: String = {"straight": "Straight", "oval": "Oval end", "low-straight": "White straight (low)", "orange-dot": "Orange dot", "green-dot": "Green dot", "yellow-marker": "Yellow marker", "red-marker": "Red marker"}[p.type]
	var q = p.get("quantity")
	var qty := "1" if q == null else ("Unlimited" if float(q) == 0.0 else str(int(q)))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var base = b.get_theme_stylebox(state)
		if base is StyleBox:
			var box: StyleBox = base.duplicate()
			box.content_margin_left = 78.0
			b.add_theme_stylebox_override(state, box)
	b.text = "%s   %s   · Qty %s" % ["%d mm" % roundi(DesignModel.FloorPiece.dot_size(p.get("length")) * 1000.0) if dot else "30 cm" if marker else DesignModel.format_length(float(p.get("length", 0))), kind, qty]
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 15)
	var icon := Control.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(10, 12)
	icon.size = Vector2(56, 26)
	icon.draw.connect(_draw_piece_icon.bind(icon, str(p.type), DesignModel.FloorPiece.dot_size(p.get("length"))))
	b.add_child(icon)
	b.button_down.connect(func() -> void:
		if not read_only:
			canvas.begin_palette_drag(p))
	return b


func _draw_piece_icon(icon: Control, type: String, size := 0.3) -> void:
	var ink := Color(0.92, 0.92, 0.92)
	match type:
		"straight":
			icon.draw_line(Vector2(0, 13), Vector2(56, 13), ink, 3.0)
		"oval":
			icon.draw_line(Vector2(0, 13), Vector2(48, 13), ink, 3.0)
			icon.draw_set_transform(Vector2(48, 13), 0.0, Vector2(0.7, 1.0))
			icon.draw_arc(Vector2.ZERO, 11.0, 0, TAU, 24, ink, 2.0, true)
			icon.draw_set_transform(Vector2.ZERO)
		"low-straight":
			icon.draw_rect(Rect2(0, 9, 56, 8), Color.WHITE)
		"orange-dot", "green-dot":
			var paint := DesignCanvas._dot_paint(type)
			icon.draw_circle(Vector2(20, 13), 11.0 * size / 0.3, paint[1], true, -1.0, true)
			icon.draw_circle(Vector2(20, 13), 11.0 * size / 0.3 - 1.5, paint[0], true, -1.0, true)
		"yellow-marker":
			icon.draw_circle(Vector2(20, 13), 11.0, DesignCanvas.YELLOW)
			icon.draw_arc(Vector2(20, 13), 10.0, 0, TAU, 24, DesignCanvas.YELLOW_EDGE, 2.0, true)
		"red-marker":
			icon.draw_circle(Vector2(20, 13), 11.0, DesignCanvas.RED)
			icon.draw_arc(Vector2(20, 13), 10.0, 0, TAU, 24, DesignCanvas.RED_EDGE, 2.0, true)


# --- Editing ---------------------------------------------------------------------------------

func _rotation_step() -> float:
	return 22.5 if angle_snap == "22.5" else (1.0 if angle_snap == "infinite" else 45.0)


func _rotate(direction: int) -> void:
	if read_only or canvas.selected.is_empty():
		return
	model.rotate(canvas.selected, direction, _rotation_step())
	_mark_dirty()


func _nudge_angle(direction: int) -> void:
	var p = model.find(canvas.primary)
	if read_only or angle_snap != "infinite" or canvas.selected.size() != 1 or p == null:
		return
	model.set_rotation(p.instanceId, float(p.rotation) + direction)
	_mark_dirty()


func _change_length(direction: int) -> void:
	if read_only or canvas.primary == "":
		return
	var p = model.find(canvas.primary)
	model.change_length(canvas.primary, direction, DesignModel.available_lengths(p, current_set()))
	_mark_dirty()


func _duplicate() -> void:
	if read_only:
		return
	var ids := model.duplicate_pieces(canvas.selected)
	if not ids.is_empty():
		canvas.set_selection(ids, ids[0])
		_mark_dirty()


func _toggle_lock() -> void:
	if read_only or canvas.selected.is_empty():
		return
	model.toggle_lock(canvas.selected)
	_mark_dirty()


func _delete() -> void:
	if read_only:
		return
	if model.delete_pieces(canvas.selected):
		canvas.set_selection([], "")
		_mark_dirty()


func _undo() -> void:
	if not read_only and model.undo():
		canvas.set_selection([], "")
		_mark_dirty()


func _redo() -> void:
	if not read_only and model.redo():
		canvas.set_selection([], "")
		_mark_dirty()


func _grid_spin(parent: Control, lowest: float, highest: float, step: float, tip: String, on_change: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lowest
	s.max_value = highest
	s.step = step
	s.tooltip_text = tip
	s.custom_minimum_size = Vector2(84, 0)
	s.get_line_edit().add_theme_font_size_override("font_size", 15)
	s.value_changed.connect(on_change)
	parent.add_child(s)
	return s


func _rotate_grid(direction: int) -> void:
	if read_only or canvas.selected_grid.is_empty():
		return
	canvas.set_grid_selection(model.rotate_grid(canvas.selected_grid, direction * _rotation_step()))
	_mark_dirty()


## Starts drawing a flexible barrier or tape, or stops.
func _draw_flex(type: String) -> void:
	canvas.flex_mode = "" if canvas.flex_mode == type else type
	if canvas.flex_mode != "":
		canvas.arc_mode = false
		canvas.measure_mode = false
		canvas.start_line_mode = false
		canvas.grid_mode = false
	_refresh_tools()


func _delete_grid() -> void:
	if read_only or canvas.selected_grid.is_empty():
		return
	model.delete_grid(canvas.selected_grid)
	canvas.set_grid_selection([])
	_mark_dirty()


func _rotate_arrow(direction: int) -> void:
	if read_only or model.direction_arrow == null:
		return
	model.direction_arrow.rotation = DesignModel.normalise_rotation(float(model.direction_arrow.rotation) + direction * 45.0)
	model.touch()
	_mark_dirty()


func _select_next_issue() -> void:
	var ends := model.disconnected_endpoints()
	if ends.is_empty():
		return
	var e: Dictionary = ends[_validation_index % ends.size()]
	canvas.set_selection([e.id], e.id)
	_validation_index = (_validation_index + 1) % ends.size()


## (Before the GUI: otherwise the arrow keys move the keyboard focus instead.)
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey) or not event.pressed:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit or _open_dialog.visible or _confirm.visible:
		return
	var closer := ViewZoom.key(event)
	if closer != 0:
		canvas.zoom(1.15 if closer > 0 else 1.0 / 1.15)
		get_viewport().set_input_as_handled()
		return
	if read_only or canvas.is_busy():
		return
	var mod: bool = event.ctrl_pressed or event.meta_pressed
	var key: int = event.keycode
	var handled := true
	if mod and not event.shift_pressed and key == KEY_Z:
		_undo()
	elif (mod and key == KEY_Y) or (event.meta_pressed and event.shift_pressed and key == KEY_Z):
		_redo()
	elif key == KEY_ESCAPE and canvas.arc_mode:
		canvas.arc_mode = false
		_refresh_tools()
	elif key == KEY_ESCAPE and canvas.flex_mode != "":
		canvas.flex_mode = ""
		_refresh_tools()
	elif key in [KEY_ENTER, KEY_KP_ENTER] and canvas.flex_mode != "":
		canvas.finish_flex()
		_refresh_tools()
	elif key in [KEY_DELETE, KEY_BACKSPACE] and canvas.flex_mode != "":
		canvas.undo_flex_point()
	elif key in [KEY_DELETE, KEY_BACKSPACE] and canvas.flex_point >= 0:
		canvas.delete_flex_point()
	elif not mod and key == KEY_L and not canvas.selected.is_empty():
		_toggle_lock()
	elif key == KEY_DELETE or key == KEY_BACKSPACE:
		if canvas.selected_measurement >= 0:
			model.delete_measurement(canvas.selected_measurement)
			canvas.selected_measurement = -1
			_mark_dirty()
		elif not canvas.selected_grid.is_empty():
			_delete_grid()
		else:
			_delete()
	elif key in [KEY_LEFT, KEY_RIGHT] and not canvas.selected_grid.is_empty():
		_rotate_grid(-1 if key == KEY_LEFT else 1)
	elif key == KEY_LEFT and not canvas.selected.is_empty():
		_rotate(-1)
	elif key == KEY_RIGHT and not canvas.selected.is_empty():
		_rotate(1)
	elif key == KEY_UP and canvas.primary != "":
		_change_length(1)
	elif key == KEY_DOWN and canvas.primary != "":
		_change_length(-1)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


# --- Showing state ---------------------------------------------------------------------------

func _refresh_all() -> void:
	if canvas == null:
		return
	canvas.queue_redraw()
	for pos in _rostrum_buttons:
		_rostrum_buttons[pos].set_pressed_no_signal(model.rostrum == pos)
		_rostrum_buttons[pos].disabled = read_only
	_refresh_margins()
	_length.editable = not read_only
	_width.editable = not read_only
	_rostrum_height.editable = not read_only and model.hall != HallKind.EWS # (they stand on its balcony)
	_hall.select(HallKind.KINDS.find(model.hall))
	_hall.disabled = read_only
	_name.editable = not read_only
	_save.visible = not read_only
	_copy.visible = read_only
	_copy.disabled = busy or not _signed_in()
	_save.disabled = busy
	if _signed_in():
		_save.text = "Saving…" if busy else ("Save Track" if model.website_id == "" else ("Save Changes" if dirty else "Saved ✓"))
	else:
		_save.text = "Save" if model.local_id == "" else ("Save changes" if dirty else "Saved ✓")
	_comments_button.visible = model.website_id != "" and visibility == "public" and _signed_in()
	_visibility_box.visible = not read_only
	for v in _visibility_buttons:
		_visibility_buttons[v].set_pressed_no_signal(visibility == v or (v == "public" and official.on))
		_visibility_buttons[v].disabled = busy or (v == "private" and official.on)
	var role := _role()
	_club_box.visible = _signed_in() and ((role == "clubRep" and _assigned_club() != "") or role == "admin")
	_club_pick.visible = role == "admin"
	_club_fixed.visible = role != "admin"
	if role == "admin":
		_club_pick.clear()
		_club_pick.add_item("Select a club…")
		_club_pick.set_item_metadata(0, "")
		for c in clubs:
			_club_pick.add_item(c.name)
			_club_pick.set_item_metadata(_club_pick.item_count - 1, c.id)
			if c.id == official.club_id:
				_club_pick.select(_club_pick.item_count - 1)
		_club_pick.disabled = official.on or busy
	else:
		var n := _club_name(_assigned_club())
		_club_fixed.text = "Club: " + (n if n != "" else (official.club_name if official.club_name != "" else "Assigned club"))
	_official_check.set_pressed_no_signal(official.on)
	_official_check.disabled = busy or read_only or (role == "admin" and official.club_id == "")
	_pdf.disabled = model.pieces.is_empty()
	_drive.disabled = model.pieces.is_empty()
	var badge := ""
	if official.on:
		badge = "OFFICIAL TRACK" + (" · " + official.club_name if official.club_name != "" else "") + "   "
	if read_only:
		badge += "Public track · View only" + (" · by " + read_only_owner if read_only_owner != "" else "")
	elif model.website_id != "":
		badge += ("Your track · " + visibility.capitalize()) + (" · changed" if dirty else "")
	elif model.local_id != "":
		badge += "On this computer" + (" · changed" if dirty else "")
	else:
		badge += "New track"
	_badge.text = badge
	_area_title.text = "Editable track area   %sm × %sm · 1m grid" % [DesignModel._trim(model.safe_length(), 3), DesignModel._trim(model.safe_width(), 3)]
	_placed.text = "%d placed" % model.pieces.size()
	_refresh_validation()
	_refresh_picking()
	_refresh_tools()


func _refresh_tools() -> void:
	if canvas == null:
		return
	var sel: Array = canvas.selected
	var p = model.find(canvas.primary)
	var lengths := DesignModel.available_lengths(p, current_set())
	var idx := -1
	if p != null:
		for k in lengths.size():
			if absf(lengths[k] - float(p.length)) < 0.000001:
				idx = k
	_tools.undo.disabled = read_only or model.undo_stack.is_empty()
	_tools.redo.disabled = read_only or model.redo_stack.is_empty()
	_tools.delete.disabled = read_only or sel.is_empty()
	_tools.shorter.disabled = read_only or p == null or idx <= 0
	_tools.longer.disabled = read_only or p == null or idx == -1 or idx >= lengths.size() - 1
	var step := "45°" if angle_snap == "45" else ("22.5°" if angle_snap == "22.5" else "1°")
	_tools.rot_left.text = "↺ " + step
	_tools.rot_right.text = "↻ " + step
	_tools.rot_left.disabled = read_only or p == null
	_tools.rot_right.disabled = read_only or p == null
	_tools.duplicate.disabled = read_only or sel.is_empty()
	_snap_mode.disabled = read_only
	_angle_box.visible = angle_snap == "infinite"
	_angle_value.text = ("%d°" % roundi(float(p.rotation))) if sel.size() == 1 and p != null else "Multiple"
	var one_unlocked: bool = sel.size() == 1 and p != null and not p.get("locked", false)
	_tools.angle_up.disabled = read_only or not one_unlocked
	_tools.angle_down.disabled = read_only or not one_unlocked
	_tools.arc.text = "Cancel" if canvas.arc_mode else "Draw curve"
	_tools.arc.disabled = read_only
	_tools.flex.text = "Cancel" if canvas.flex_mode == "flex" else "Draw flexible barrier"
	_tools.tape.text = "Cancel" if canvas.flex_mode == "tape" else "Lay masking tape"
	_tools.orange.text = "Cancel" if canvas.flex_mode == "orange-tape" else "Lay orange tape"
	_tools.orange.disabled = read_only
	_tools.flex.disabled = read_only
	for colour in ["orange", "green"]:
		_tools[colour + "_dots"].text = "Cancel" if canvas.flex_mode == colour + "-dots" else colour.capitalize() + " dots"
		_tools[colour + "_dots"].disabled = read_only
	_tools.tape.disabled = read_only
	_tools.measure.text = "Exit measure" if canvas.measure_mode else "Measure"
	_tools.measure_delete.disabled = read_only or canvas.selected_measurement < 0
	var has_arrow: bool = model.direction_arrow != null
	_tools.arrow.text = "➜ Arrow placed" if has_arrow else "➜ Add arrow"
	_tools.arrow.disabled = read_only
	for k in ["arrow_left", "arrow_right", "arrow_delete"]:
		_tools[k].visible = has_arrow
		_tools[k].disabled = read_only
	var has_line: bool = model.start_line != null
	_tools.start_line.text = "Cancel" if canvas.start_line_mode else ("Redraw start line" if has_line else "Draw start line")
	_tools.start_line.disabled = read_only
	for k in ["start_flip", "start_delete"]:
		_tools[k].visible = has_line and not canvas.start_line_mode
		_tools[k].disabled = read_only
	var placed: int = model.grid.size()
	_tools.grid.text = "Cancel" if canvas.grid_mode else ("Place grid" if placed == 0 else "Place more (%d of %d)" % [placed, TrackGeometry.MAX_GRID])
	_tools.grid.disabled = read_only or placed >= TrackGeometry.MAX_GRID
	_grid_count.editable = not read_only
	_grid_gap.editable = not read_only
	for k in ["grid_left", "grid_right", "grid_flip", "grid_delete"]:
		_tools[k].visible = placed > 0 and not canvas.grid_mode
		_tools[k].disabled = read_only or (k != "grid_flip" and canvas.selected_grid.is_empty())
	var all_locked := not sel.is_empty() and model.pieces.filter(func(q) -> bool: return sel.has(q.instanceId) and q.get("locked", false)).size() == sel.size()
	_tools.lock.text = "Unlock" if all_locked else "Lock"
	_tools.lock.disabled = read_only or sel.is_empty()


func _message_row(text: String, colour: Color, button_text := "", on_press = null) -> void:
	var row := HBoxContainer.new()
	var l := UiStyle.label(text, 15, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	if button_text != "":
		_button(button_text, on_press, row)
	_messages.add_child(row)


func _refresh_validation() -> void:
	for c in _messages.get_children():
		c.queue_free()
	var on := _validate.button_pressed
	var ends: Array = model.disconnected_endpoints() if on else []
	var hits: Array = model.collisions() if on else []
	var outside: Array = model.boundary_violations() if on else []
	var inventory: Array = model.inventory_issues(current_set()) if on else []
	var total := ends.size() + hits.size() + outside.size() + inventory.size()
	_message_count.text = "%d issue%s" % [total, "" if total == 1 else "s"]
	_message_count.add_theme_color_override("font_color", OK_COLOUR if total == 0 else WARN_COLOUR)
	if not on:
		_validation_bar.text = "✓ Validation disabled"
		_validation_bar.add_theme_color_override("font_color", DIM)
		_message_row("✓ Validation disabled: validation checks are switched off in the editing tools.", DIM)
		return
	if total == 0:
		_validation_bar.text = "✓ Track layout looks valid"
		_validation_bar.add_theme_color_override("font_color", OK_COLOUR)
		_message_row("✓ All checks passed: the track is connected, inside the boundary, collision-free and within inventory.", OK_COLOUR)
		return
	_validation_bar.text = "⚠ Track layout needs attention"
	_validation_bar.add_theme_color_override("font_color", WARN_COLOUR)
	if not ends.is_empty():
		_message_row("! %d disconnected track %s found." % [ends.size(), "end" if ends.size() == 1 else "ends"], ERROR_COLOUR, "Select next", _select_next_issue)
	if not hits.is_empty():
		_message_row("! Overlap detected: %d overlapping %s. Move the highlighted pieces apart." % [hits.size(), "piece" if hits.size() == 1 else "pieces"], ERROR_COLOUR)
	if not outside.is_empty():
		_message_row("! Boundary warning: %d piece%s outside the track area." % [outside.size(), "" if outside.size() == 1 else "s"], WARN_COLOUR)
	for issue in inventory:
		_message_row("i Track set inventory: " + issue, Color(0.55, 0.75, 1.0))


func _refresh_picking() -> void:
	for c in _picking.get_children():
		c.queue_free()
	_picking_toggle.text = "▤ Picking list  " + ("⌃" if _picking.visible else "⌄")
	if not _picking.visible:
		return
	var rows := model.picking_list(_connector_types())
	if rows.is_empty():
		_picking.add_child(UiStyle.label("Add track pieces to build the picking list.", 14, DIM))
		return
	for section in ["Track Pieces", "Markers", "Connectors"]:
		var part := rows.filter(func(r) -> bool: return r.section == section)
		if part.is_empty():
			continue
		_picking.add_child(UiStyle.label(section, 14, Color.WHITE))
		for r in part:
			var row := HBoxContainer.new()
			var l := UiStyle.label(r.label, 14, DIM)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			row.add_child(UiStyle.label(str(r.quantity), 14, Color.WHITE))
			_picking.add_child(row)

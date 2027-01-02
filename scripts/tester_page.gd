## Test mode's settings: a slider for everything in CarFeel.FIELDS on any
## car, with saved sets, and reports to send or copy.
extends VBoxContainer

const CarFeel = preload("res://scripts/car_feel.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const Tester = preload("res://scripts/tester.gd")
const OptionsPage = preload("res://scripts/options_page.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

## "changed" (sliders or car), "drive" (speed class), "setup" (a setup
## dictionary to use), "sheet" (open the setup sheet), "send" and "copy" (a report), "back".
signal request(what: String, arg)

const TC_CLASSES := ["beginner", "club", "modified"]
const MOVED := Color(1.0, 0.68, 0.3)

var tester: Tester
var setups: Dictionary = {} # each class's setup sheet

var _car: OptionButton
var _class: OptionButton
var _on: TextureButton
var _tabs: PanelContainer
var _about: Label
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _name: LineEdit
var _notes: LineEdit
var _load: MenuButton
var _delete: Button
var _drive: Button
var _send: Button
var _status: Label
var _group := 0
var _message_until := 0
var _store_at := 0


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	UiStyle.header(self, "Test settings", "adjustments-horizontal", func() -> void:
		_store_now()
		request.emit("back", null))
	_build()
	refresh()


func _exit_tree() -> void:
	_store_now()


func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	if _message_until > 0 and now > _message_until:
		_message_until = 0
		_refresh_status()
	if _store_at > 0 and now > _store_at:
		_store_now()


## Writes the file a moment after the last change, not on every slider step.
func _store_soon() -> void:
	_store_at = Time.get_ticks_msec() + 800


func _store_now() -> void:
	if _store_at > 0 and tester != null:
		tester.store()
	_store_at = 0


func _build() -> void:
	var top := UiStyle.row(self)
	_car = UiStyle.select(func(i: int) -> void:
		tester.car = CarFeel.CARS[i]
		_changed()
		refresh(), 230)
	for c: String in CarFeel.CARS:
		_car.add_item(CarFeel.CAR_NAMES[c])
	top.add_child(_car)
	_class = UiStyle.select(func(i: int) -> void:
		tester.tc_class = TC_CLASSES[i]
		_changed(), 210)
	for c: String in TC_CLASSES:
		_class.add_item(CarPhysics.SPEED_CLASSES[c].label)
	top.add_child(_class)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	var l := UiStyle.wrapped("Use my changes", 19, UiStyle.TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(l)
	_on = UiStyle.switch(func(v: bool) -> void:
		tester.on = v
		_changed())
	top.add_child(_on)

	_tabs = UiStyle.segmented(CarFeel.GROUPS.map(func(g: Array) -> String: return g[0]), func(i: int) -> void:
		_group = i
		_build_rows()
		_scroll.scroll_vertical = 0)
	for b: Button in _tabs.get_meta("buttons"):
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_tabs)
	_about = UiStyle.wrapped("", 16, UiStyle.DIM)
	add_child(_about)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 4)
	_scroll.add_child(_rows)

	_notes = LineEdit.new()
	_notes.placeholder_text = "How does it feel? What would you change?"
	_notes.max_length = Tester.NOTES_MAX
	_notes.text_changed.connect(func(t: String) -> void:
		tester.notes[tester.car] = t
		_store_soon())
	add_child(_notes)
	var r := UiStyle.row(self)
	_name = LineEdit.new()
	_name.placeholder_text = "Name for these settings"
	_name.max_length = Tester.NAME_MAX
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_changed.connect(func(t: String) -> void:
		tester.names[tester.car] = t
		_refresh_saved()
		_store_soon())
	r.add_child(_name)
	UiStyle.button("Save", func() -> void:
		var n := tester.save_current(setups[tester.speed_class()])
		refresh()
		say("Saved \"%s\"" % n), r)
	_load = MenuButton.new()
	_load.flat = false
	_load.get_popup().id_pressed.connect(func(i: int) -> void:
		if i < tester.saved.size():
			_use(tester.saved[i].duplicate(true), "Loaded"))
	r.add_child(_load)
	_delete = UiStyle.button("Delete", func() -> void:
		var n := str(tester.names[tester.car]).strip_edges()
		tester.delete_saved(n)
		_refresh_saved()
		say("Deleted \"%s\"" % n), r)
	r = UiStyle.row(self)
	_drive = UiStyle.primary(UiStyle.button("Drive", func() -> void:
		_store_now()
		request.emit("drive", tester.speed_class()), r), "steering-wheel")
	UiStyle.button("Setup Sheet…", func() -> void: request.emit("sheet", null), r)
	_send = UiStyle.button("Send report", func() -> void:
		_store_now()
		request.emit("send", null), r)
	_send.tooltip_text = "Sends these settings and what you've said about them to the people who make the game, with your username"
	UiStyle.button("Copy", func() -> void: request.emit("copy", null), r).tooltip_text = "Copies the report, to paste into a message to another driver"
	UiStyle.button("Paste", func() -> void:
		var e := Tester.read_report(DisplayServer.clipboard_get())
		if e.is_empty():
			say("There's no test report on the clipboard: copy one first")
		else:
			_use(e, "Loaded"), r)
	UiStyle.button("All to standard", func() -> void:
		tester.values[tester.car] = {}
		_changed()
		refresh()
		say("The %s is back to standard" % CarFeel.CAR_NAMES[tester.car].to_lower()), r)
	_status = UiStyle.wrapped("", 16, UiStyle.DIM)
	add_child(_status)


func _use(e: Dictionary, did: String) -> void:
	request.emit("setup", tester.use(e))
	_changed()
	refresh()
	say("%s \"%s\"" % [did, e.name if e.name != "" else "settings with no name"])


func _changed() -> void:
	_store_soon()
	_refresh_status()
	request.emit("changed", null)


## While a report's on its way.
func sending(on: bool) -> void:
	_send.disabled = on
	_send.text = "Sending…" if on else "Send report"


func say(text: String) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", MOVED)
	_message_until = Time.get_ticks_msec() + 5000


## Shows the tester's settings (after opening the page, or loading a set).
func refresh() -> void:
	if tester == null or not is_node_ready():
		return
	_car.select(CarFeel.CARS.find(tester.car))
	UiStyle.segmented_select(_tabs, _group)
	_class.visible = tester.car == "tc"
	_class.select(TC_CLASSES.find(tester.tc_class))
	_on.set_pressed_no_signal(tester.on)
	if _name.text != tester.names[tester.car]:
		_name.text = tester.names[tester.car]
	if _notes.text != tester.notes[tester.car]:
		_notes.text = tester.notes[tester.car]
	_refresh_saved()
	_build_rows()
	_refresh_status()


func _refresh_saved() -> void:
	var popup := _load.get_popup()
	popup.clear()
	var here := false
	for i in tester.saved.size():
		var e: Dictionary = tester.saved[i]
		popup.add_item("%s (%s)" % [e.name, CarFeel.CAR_NAMES[e.car]], i)
		here = here or e.name == str(tester.names[tester.car]).strip_edges()
	_load.disabled = tester.saved.is_empty()
	_load.text = "Load…" if not tester.saved.is_empty() else "None saved"
	_delete.visible = here


func _refresh_status() -> void:
	if _message_until > 0:
		return
	_status.add_theme_color_override("font_color", UiStyle.DIM)
	var n: int = tester.values[tester.car].size()
	if n == 0:
		_status.text = "Nothing changed: this is the standard %s." % CarFeel.CAR_NAMES[tester.car].to_lower()
	else:
		_status.text = "%d slider%s moved (orange)%s. They're only on your car in Test mode." % [n, "" if n == 1 else "s", "" if tester.on else ", but switched off"]


func _build_rows() -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	_about.text = CarFeel.GROUPS[_group][1]
	for f: Dictionary in CarFeel.FIELDS:
		if f.group == _group and CarFeel.has_car(f, tester.car):
			_slider(f)


func _slider(f: Dictionary) -> void:
	var key: String = f.key
	var standard: float = f[tester.car]
	var panel := UiStyle.card(_rows, 10)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	panel.add_child(col)
	var line := UiStyle.row(col)
	var title := UiStyle.wrapped(f.label, 20, UiStyle.TEXT)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.add_theme_font_override("font", UiStyle.FONT_SEMIBOLD)
	title.custom_minimum_size = Vector2(262, 0)
	line.add_child(title)
	var s := HSlider.new()
	var range := CarFeel.limits(f, tester.car)
	s.min_value = range[0]
	s.max_value = range[1]
	s.step = range[2]
	s.scrollable = false # the wheel scrolls the page
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(150, 26)
	OptionsPage.style_slider(s)
	line.add_child(s)
	var value := UiStyle.wrapped("", 20, UiStyle.TEXT)
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_font_override("font", UiStyle.FONT_BOLD)
	value.custom_minimum_size = Vector2(112, 0)
	line.add_child(value)
	var back := Button.new()
	back.icon = UiStyle.icon("restore")
	back.tooltip_text = "Back to standard: " + Tester.number(f, standard)
	back.focus_mode = Control.FOCUS_ALL
	line.add_child(back)
	col.add_child(UiStyle.wrapped("More: %s  Less: %s" % [f.up, f.down], 15, UiStyle.DIM))
	var show := func() -> void:
		var moved: bool = tester.values[tester.car].has(key)
		value.text = Tester.number(f, tester.value(key))
		value.add_theme_color_override("font_color", MOVED if moved else UiStyle.TEXT)
		back.disabled = not moved
		back.modulate.a = 1.0 if moved else 0.25
	s.set_value_no_signal(tester.value(key))
	show.call()
	s.value_changed.connect(func(v: float) -> void:
		tester.set_value(key, v)
		show.call()
		_changed())
	back.pressed.connect(func() -> void:
		tester.set_value(key, standard)
		s.set_value_no_signal(standard)
		show.call()
		_changed())
	s.set_meta("key", key)

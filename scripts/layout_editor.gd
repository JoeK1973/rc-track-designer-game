## Makes layouts for the outdoor tracks with loose barriers (OutdoorLayout):
## a picture of the track with its hoses or pipes to move, and a check, as you
## go, of the way round. Fills the screen, on the monitor only, like the track
## designer.
extends Control

## "close" (the layout's id, "" if it was never saved), "drive" (track), "changed" (a layout was saved).
signal request(what: String, arg)

const ViewZoom = preload("res://scripts/view_zoom.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const OutdoorTrack = preload("res://scripts/outdoor_track.gd")
const LayoutStore = preload("res://scripts/layout_store.gd")
const LayoutCanvas = preload("res://scripts/layout_canvas.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const Ai = preload("res://scripts/ai_driver.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
## The smallest window it fits in at full size (a smaller one shrinks it).
const LEAST := Vector2(1070, 640)

const DIM := Color(0.68, 0.7, 0.74)
const GOOD := Color(0.45, 0.85, 0.55)
const BAD := Color(1.0, 0.55, 0.45)

var client # FirebaseClient
var layout := {} # OutdoorLayout's
var dirty := false
var busy := false
var canvas: LayoutCanvas

var _base_track := {} # the track's menu entry
var _outdoor = null
var _title: Label
var _name: LineEdit
var _public: TextureButton
var _public_note: Label
var _save: Button
var _drive: Button
var _undo: Button
var _redo: Button
var _standard: Button
var _reverse: TextureButton
var _delete: Button
var _straighten: Button
var _count: Label
var _lap: Label
var _how: Label
var _message: Label
var _confirm: ConfirmationDialog
var _thread: Thread
var _stale := false # the check doesn't match the barriers yet
var _wait := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.055, 0.062, 0.078)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	_build_bar(root)
	var work := HBoxContainer.new()
	work.size_flags_vertical = Control.SIZE_EXPAND_FILL
	work.add_theme_constant_override("separation", 12)
	root.add_child(work)
	canvas = LayoutCanvas.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas.edited.connect(_on_edited)
	canvas.picked.connect(_refresh)
	work.add_child(canvas)
	_build_side(work)
	_confirm = ConfirmationDialog.new()
	_confirm.title = "Unsaved changes"
	_confirm.dialog_text = "This layout has changes that aren't saved. Discard them?"
	_confirm.ok_button_text = "Discard"
	add_child(_confirm)


func _label(text: String, size: int, colour: Color, parent: Control) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	parent.add_child(l)
	return l


func _button(text: String, on_press: Callable, parent: Control, icon := "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	if icon != "":
		b.icon = UiStyle.icon(icon)
	parent.add_child(b)
	return b


func _build_bar(root: VBoxContainer) -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	root.add_child(bar)
	_title = _label("", 26, Color.WHITE, bar)
	_title.add_theme_font_override("font", UiStyle.FONT_BOLD)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(gap)
	_undo = _button("Undo", func() -> void: canvas.undo(), bar)
	_undo.name = "undo"
	_redo = _button("Redo", func() -> void: canvas.redo(), bar)
	_name = LineEdit.new()
	_name.placeholder_text = "Name this layout"
	_name.max_length = 60
	_name.custom_minimum_size = Vector2(280, 0)
	_name.text_changed.connect(func(t: String) -> void:
		layout.name = t
		_touched())
	bar.add_child(_name)
	_save = _button("Save", save, bar, "device-floppy")
	_drive = UiStyle.primary(_button("Drive it", drive, bar), "player-play")
	_button("Back", func() -> void: _or_discard(func() -> void:
		dirty = false
		request.emit("close", str(layout.id))), bar, "arrow-left")


func _build_side(work: HBoxContainer) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	work.add_child(column)
	var scroll := ScrollContainer.new() # (a small window hasn't room for it all)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(330, 0)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 12)
	scroll.add_child(side)
	var check := _card(side, "The way round")
	_lap = _wrapped("", 18, GOOD, check)
	_wrapped("The blue line is the shortest way round. If it cuts through somewhere, close that gap.", 15, DIM, check)
	var way := HBoxContainer.new()
	way.add_theme_constant_override("separation", 10)
	check.add_child(way)
	_reverse = UiStyle.switch(func(on: bool) -> void:
		layout.reverse = on
		_face()
		_touched()
		_check_soon(0.0))
	_reverse.name = "reverse"
	way.add_child(_reverse)
	_label("Run it in reverse", 17, Color.WHITE, way)
	var picked := _card(side, "Barriers")
	_count = _wrapped("", 16, Color.WHITE, picked)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	picked.add_child(row)
	_delete = _button("Delete", func() -> void: canvas.delete_selected(), row)
	_straighten = _button("Straighten", func() -> void: canvas.straighten(), row)
	var all := HBoxContainer.new()
	all.add_theme_constant_override("separation", 8)
	picked.add_child(all)
	_button("Clear them all", func() -> void: canvas.replace([]), all)
	_standard = _button("Standard", func() -> void: canvas.replace(OutdoorLayout.standard(layout.track)), all)
	_standard.tooltip_text = "Put the barriers back where the track has them"
	_how = _wrapped("", 15, DIM, _card(side, "How to"))
	var share := _card(side, "Public Layouts")
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	share.add_child(line)
	_public = UiStyle.switch(func(on: bool) -> void:
		layout.public = on
		_touched())
	line.add_child(_public)
	_label("Share this layout", 17, Color.WHITE, line)
	_public_note = _wrapped("", 15, DIM, share)
	_message = _wrapped("", 17, GOOD, column) # (always in sight)


func _card(parent: Control, title: String) -> VBoxContainer:
	var card := UiStyle.card(parent, 14)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	col.add_child(UiStyle.section(title, 15))
	return col


func _wrapped(text: String, size: int, colour: Color, parent: Control) -> Label:
	var l := _label(text, size, colour, parent)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(290, 0)
	return l


# --- Opening and saving ----------------------------------------------------------------

## track: an outdoor track's menu entry; with a layout on it, that's opened (a
## copy of it, if it's someone else's), else a new one from the standard lap.
## Opens one, once it's all right to lose any changes left unsaved in the last
## (driving a layout leaves it open here).
func open_after_check(track: Dictionary, mine := false) -> void:
	_or_discard(func() -> void: open(track, mine))


func open(track: Dictionary, mine := false) -> void:
	var name := OutdoorLayout.track_of(track)
	if name == "":
		return
	_outdoor = OutdoorTrack.open(OutdoorLayout.path_of(name))
	_base_track = TrackLoader.load_file(OutdoorLayout.path_of(name))[0]
	# (Mendip as it comes is its club's Long, and Standard is another layout.)
	_standard.text = str(_base_track.name).get_slice(": ", 1) if str(_base_track.name).contains(": ") else "Standard"
	var l = OutdoorLayout.clean(track.get("layout"))
	dirty = false
	if l == null:
		l = {"id": "", "name": "", "track": name, "barriers": OutdoorLayout.standard(name), "reverse": false, "owner": "", "public": false}
	elif not mine:
		l.id = ""
		l.name = ("%s (copy)" % l.name).left(60)
		l.owner = ""
		l.public = false
	layout = l
	_name.text = l.name
	_public.set_pressed_no_signal(l.public)
	_say("")
	canvas.open(name, _outdoor, l.barriers)
	_reverse.set_pressed_no_signal(l.reverse)
	_face()
	_check_soon(0.0)
	_refresh()


## The start line's arrow, the way the lap is run.
func _face() -> void:
	var sl: Dictionary = _outdoor.meta.start_line
	canvas.start_line = OutdoorLayout.turned(sl) if layout.reverse else sl
	canvas.lap = PackedVector2Array() # (until it's been worked out again)
	canvas.queue_redraw()


## The layout being worked on, as a track to drive.
func as_track() -> Dictionary:
	var l := layout.duplicate(true)
	l.barriers = canvas.barriers.duplicate(true)
	return OutdoorLayout.entry(_base_track, l)


func drive() -> void:
	request.emit("drive", as_track())


func save() -> void:
	if busy:
		return
	if str(layout.name).strip_edges() == "":
		_say("Give the layout a name first.", BAD)
		_name.grab_focus()
		return
	busy = true
	_say("Saving…", DIM)
	_refresh()
	var l: Dictionary = OutdoorLayout.clean(layout.merged({"barriers": canvas.barriers}, true))
	if client != null and client.is_signed_in():
		l.owner = client.username
	var r: Dictionary = await LayoutStore.save(l, client)
	busy = false
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if r.ok:
		layout.id = l.id
		if OutdoorLayout.clean(layout.merged({"barriers": canvas.barriers}, true)).barriers == l.barriers and str(layout.name).strip_edges() == l.name and layout.public == l.public and layout.reverse == l.reverse:
			dirty = false
	if not r.ok:
		_say(r.error, BAD)
	elif r.online:
		_say("Saved to your profile%s." % (" and shared in Public Layouts" if l.public else ""), GOOD)
	elif r.error != "":
		_say("Saved on this computer, but not to your profile (%s). Press Save to try again." % r.error, BAD)
	else:
		_say("Saved on this computer. Sign in to keep it in your profile.", GOOD)
	request.emit("changed", null)
	_refresh()


func _or_discard(then: Callable) -> void:
	if not dirty:
		then.call()
		return
	for c in _confirm.confirmed.get_connections():
		_confirm.confirmed.disconnect(c.callable)
	_confirm.confirmed.connect(then, CONNECT_ONE_SHOT)
	_confirm.popup_centered()


func _say(text: String, colour := GOOD) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", colour)


func _touched() -> void:
	dirty = true
	_say("")
	_refresh()


func _on_edited() -> void:
	_touched()
	_check_soon()


func _refresh() -> void:
	if layout.is_empty():
		return
	var name: String = layout.track
	_title.text = "%s layout%s" % [_base_track.name, "  •" if dirty else ""]
	_undo.disabled = not canvas.can_undo()
	_redo.disabled = not canvas.can_redo()
	_save.disabled = busy
	var n := canvas.barriers.size()
	_count.text = "%d %s laid, %.0f m in all" % [n, OutdoorLayout.piece(name, n),
		canvas.barriers.reduce(func(sum: float, b) -> float: return sum + OutdoorLayout.length_of(OutdoorLayout.run_of(b, name)), 0.0)]
	_delete.disabled = canvas.selected < 0
	_straighten.disabled = canvas.selected < 0 or canvas.barriers[canvas.selected].pts.size() <= 4
	var p := OutdoorLayout.piece(name)
	_how.text = "Drag on the track to lay a new %s. Its ends jump to the nearest kerb.\nClick a %s to pick it, drag it to move it.\nDrag a big dot to move an end, a small one to bend it.\nDelete key removes it. Wheel zooms, right-drag moves the picture." % [p, p]
	var signed_in: bool = client != null and client.is_signed_in()
	_public.disabled = not signed_in
	_public_note.text = "Everyone can find it, drive it and copy it, with your username on it. Press Save after changing this." if signed_in else "Sign in from the main menu to share it."


func refresh_account() -> void:
	_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.pressed or _name.has_focus():
		return
	var k := event as InputEventKey
	var mod := k.ctrl_pressed or k.meta_pressed # (Cmd on a Mac)
	if k.keycode in [KEY_DELETE, KEY_BACKSPACE]:
		canvas.delete_selected()
	elif mod and k.keycode == KEY_Z:
		if k.shift_pressed:
			canvas.redo()
		else:
			canvas.undo()
	elif mod and k.keycode == KEY_Y:
		canvas.redo()
	elif mod and k.keycode == KEY_S:
		save()
	elif k.keycode == KEY_ESCAPE:
		canvas._pick(-1)
	elif ViewZoom.key(k) != 0:
		canvas.zoom(1.15 if ViewZoom.key(k) > 0 else 1.0 / 1.15)
	else:
		return
	get_viewport().set_input_as_handled()


# --- The way round ---------------------------------------------------------------------

func _check_soon(wait := 0.15) -> void:
	_stale = true
	_wait = wait


func checking() -> bool:
	return _stale or _thread != null


func _process(delta: float) -> void:
	if _thread != null and not _thread.is_alive():
		var r: Dictionary = _thread.wait_to_finish()
		_thread = null
		if not _stale:
			_show_check(r)
	if _stale and _thread == null:
		_wait -= delta
		if _wait <= 0.0:
			_stale = false
			_thread = Thread.new()
			_thread.start(find_lap.bind(_outdoor, layout.track, canvas.barriers.duplicate(true), layout.reverse))


## {points, length, blocked: a barrier lies on the start line}. (On a thread.)
static func find_lap(outdoor, name: String, barriers: Array, reverse := false) -> Dictionary:
	var t = outdoor.with_layout({"track": name, "barriers": barriers, "reverse": reverse})
	var b = t.built()
	# (Not its very ends: Snetterton's own pipe starts at one.)
	var la := Vector2(b.line_ax, b.line_ay)
	var lb := Vector2(b.line_bx, b.line_by)
	var in_from := (lb - la).normalized() * 0.3
	for s in barriers:
		var run := OutdoorLayout.run_of(s, name)
		for i in run.size() - 1:
			if Geometry2D.segment_intersects_segment(run[i], run[i + 1], la + in_from, lb - in_from) != null:
				return {"points": PackedVector2Array(), "length": 0.0, "blocked": true}
	var line := Ai.RacingLine.new()
	line.build(t.lane_field(), b, true)
	return {"points": line.points if line.ok else PackedVector2Array(), "length": line.length, "blocked": false}


func _show_check(r: Dictionary) -> void:
	canvas.lap = r.points
	canvas.queue_redraw()
	var ok: bool = not r.points.is_empty()
	_lap.add_theme_color_override("font_color", GOOD if ok else BAD)
	if ok:
		_lap.text = "One lap: about %.0f m" % r.length
	elif r.blocked:
		_lap.text = "There's a %s across the start line." % OutdoorLayout.piece(layout.track)
	else:
		_lap.text = "No way round: the cars can't get back to the start line. Leave gaps of at least 30 cm."


func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null

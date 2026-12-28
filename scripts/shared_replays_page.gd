## Replays → Shared replays: the ones players have shared, to watch (and compare
## laps with in the traces). Yours can be deleted here; an administrator can
## delete any.
extends VBoxContainer

signal request(what: String, arg) # "back", "sign_in", "watch" (an entry), "setup" (an entry)

const ReplaysPage = preload("res://scripts/replays_page.gd")
const ReplayBar = preload("res://scripts/replay_bar.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

var cloud: # ReplayCloud
	set(value):
		cloud = value
		cloud.progress.connect(func(part: float) -> void:
			if _busy != "":
				_status.text = "Getting it… %d%%" % roundi(part * 100.0))

var _found = null # null: not asked for yet
var _next := ""
var _used := 0.0
var _most := 0.0
var _loading := false
var _error := ""
var _asked := 0
var _admin := false
var _admin_of := "" # whose account that was asked for
var _busy := "" # the one being fetched
var _sure := "" # the one about to be deleted
var _tracks: OptionButton
var _classes: OptionButton
var _whose: OptionButton
var _refresh: Button
var _sign_in: Button
var _status: Label
var _room: Label
var _list: VBoxContainer
var _tools: HBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	UiStyle.header(self, "Shared replays", "users", func() -> void: request.emit("back", null))
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 8)
	add_child(_tools)
	_tracks = _choice([["All tracks", ""], ["Indoor tracks", "indoor"]], 215)
	var seen := {}
	for path: String in TrackLoader.BUILT_IN_OUTDOOR:
		var list := TrackLoader.load_file(path) if FileAccess.file_exists(path) else []
		if not list.is_empty():
			seen[path.get_base_dir().get_file()] = str(list[0].name).get_slice(": ", 0)
	var ids := seen.keys()
	ids.sort_custom(func(a, b) -> bool: return seen[a].naturalnocasecmp_to(seen[b]) < 0)
	for id in ids:
		_tracks.add_item(seen[id])
		_tracks.set_item_metadata(-1, id)
	_classes = _choice([["All classes", ""]] + CarSetup.CLASSES.keys().map(func(c) -> Array: return [CarSetup.CLASSES[c], c]), 165)
	_whose = _choice([["Everyone's", ""], ["Only mine", "1"]], 140)
	_refresh = _button("Refresh", func() -> void: _ask_afresh(), _tools)
	_refresh.icon = UiStyle.icon("refresh")
	_sign_in = _button("Sign in…", func() -> void: request.emit("sign_in", null), self)
	_sign_in.icon = UiStyle.icon("login")
	_sign_in.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_status = _label("", 17, UiStyle.DIM, self)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	_room = _label("", 16, UiStyle.DIM, self)


func _choice(items: Array, width: int) -> OptionButton:
	var o := UiStyle.select(func(_i: int) -> void: _ask_afresh(), width)
	o.fit_to_longest_item = false
	o.clip_text = true
	o.size_flags_horizontal = SIZE_EXPAND_FILL
	for item in items:
		o.add_item(item[0])
		o.set_item_metadata(-1, item[1])
	_tools.add_child(o)
	return o


func _label(text: String, font_size: int, colour: Color, parent: Control) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", colour)
	parent.add_child(l)
	return l


func _button(text: String, on_press: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


## Another account, or one's been shared: what was found is no use.
func forget() -> void:
	_asked += 1
	_loading = false
	_found = null
	_error = ""
	_sure = ""
	if is_visible_in_tree():
		refresh()


func _ask_afresh() -> void:
	forget()


## On opening: asks for the list only if it hasn't got it.
func refresh() -> void:
	if not cloud.signed_in() or _loading or _found != null:
		_fill()
		return
	_more("")


func _more(after: String) -> void:
	_asked += 1
	var asked := _asked
	_loading = true
	_error = ""
	_fill()
	var r: Dictionary = await cloud.fetch(str(_tracks.get_selected_metadata()), str(_classes.get_selected_metadata()), str(_whose.get_selected_metadata()) != "", after)
	if not is_instance_valid(self) or asked != _asked:
		return
	if _admin_of != str(cloud.client.uid):
		var admin: bool = await cloud.client.is_admin()
		if not is_instance_valid(self) or asked != _asked:
			return
		_admin = admin
		_admin_of = str(cloud.client.uid)
	_loading = false
	_error = r.error
	if r.error == "":
		_found = r.replays if after == "" else _found + r.replays
		_next = r.next
		_used = r.used
		_most = r.most
	_fill()


## The one that's being fetched ("": none), and what went wrong with it, or what's been done.
func fetching(id: String, said := "") -> void:
	_busy = id
	_fill()
	if id != "":
		_status.text = "Getting it…"
	elif said != "":
		_status.text = said


func _fill() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var signed_in: bool = cloud.signed_in()
	_tools.visible = signed_in
	_sign_in.visible = not signed_in
	_refresh.disabled = _loading
	_room.visible = signed_in and _most > 0.0
	_room.text = "You've used %.1f of your %d MB." % [_used / 1e6, roundi(_most / 1e6)]
	var found: Array = _found if signed_in and _found != null else []
	if not signed_in:
		_status.text = "Sign in with your RC Track Designer account to watch the replays other players have shared."
	elif _loading:
		_status.text = "Loading…"
	elif _error != "":
		_status.text = _error
	elif found.is_empty():
		_status.text = "Nobody has shared one yet. To share one of yours, press Share beside it in Replays." if _tracks.selected + _classes.selected + _whose.selected <= 0 else "There aren't any of those."
	else:
		_status.text = "The newest are first. On a monitor, press Traces while you watch one to compare its laps with yours."
	for e in found:
		_row(e)
	if not found.is_empty() and _next != "":
		var more := _button("Show more", func() -> void: _more(_next), _list)
		more.size_flags_horizontal = SIZE_SHRINK_CENTER
		more.disabled = _loading


func _row(e: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.set_meta("id", e.id)
	_list.add_child(row)
	var watch := _button("", func() -> void: request.emit("watch", e), row)
	watch.icon = UiStyle.icon("player-play")
	watch.tooltip_text = "Watch it (%.1f MB)" % (float(e.bytes) / 1e6)
	watch.disabled = _busy != ""
	var names := VBoxContainer.new()
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", -2)
	row.add_child(names)
	for line in [["%s · %s" % [e.title if str(e.title) != "" else "Untitled track", e.what], 21, Color.WHITE],
			[" · ".join(["by %s" % e.owner, CarSetup.CLASSES.get(e.class, "a newer class"), "best lap %.3f" % float(e.best) if e.best != null else "", ReplayBar.clock(e.seconds),
				"%d cars" % int(e.cars) if e.cars > 1 else "", "Test mode" if e.test else ""].filter(func(t: String) -> bool: return t != "")), 16, UiStyle.ACCENT_TEXT],
			[ReplaysPage._when(e.driven), 15, UiStyle.DIM]]:
		var l := _label(line[0], line[1], line[2], names)
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if e.setup:
		var setup := _button("Save setup", func() -> void: request.emit("setup", e), row)
		setup.tooltip_text = "Puts the car's setup with yours, on the setup sheet"
		setup.disabled = _busy != ""
	if e.mine or _admin:
		_button("Really delete?" if _sure == e.id else "Delete", func() -> void: _delete(e.id), row)


func _delete(id: String) -> void:
	if _sure != id:
		_sure = id
		_fill()
		return
	_sure = ""
	var asked := _asked
	var error: String = await cloud.delete(id)
	if not is_instance_valid(self) or asked != _asked:
		return
	if error == "":
		forget()
	else:
		_fill()
		_status.text = error

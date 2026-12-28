## Shared setups (from the main menu, the setup sheet or the pause menu): the ones players have
## shared, to use or save. Yours can be deleted here; an administrator can delete any.
extends VBoxContainer

signal request(what: String, arg) # "back", "sign_in", "used" (its class: it's on the sheet now)

const ReplaysPage = preload("res://scripts/replays_page.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

var cloud # ReplayCloud
var sheet # SetupSheet
var _found = null # null: not asked for yet
var _next := ""
var _loading := false
var _error := ""
var _said := "" # what's just been done
var _asked := 0
var _admin := false
var _admin_of := "" # whose account that was asked for
var _sure := "" # the button that's about to do something for good
var _tracks: OptionButton
var _classes: OptionButton
var _whose: OptionButton
var _refresh: Button
var _sign_in: Button
var _status: Label
var _list: VBoxContainer
var _tools: HBoxContainer

static var _names := {}


## The outdoor tracks: id -> name, in order.
static func track_names() -> Dictionary:
	if _names.is_empty():
		var seen := {}
		for path: String in TrackLoader.BUILT_IN_OUTDOOR:
			var list := TrackLoader.load_file(path) if FileAccess.file_exists(path) else []
			if not list.is_empty():
				seen[path.get_base_dir().get_file()] = str(list[0].name).get_slice(": ", 0)
		var ids := seen.keys()
		ids.sort_custom(func(a, b) -> bool: return seen[a].naturalnocasecmp_to(seen[b]) < 0)
		for id: String in ids:
			_names[id] = seen[id]
	return _names


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	UiStyle.header(self, "Shared setups", "tool", func() -> void: request.emit("back", null))
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation", 8)
	add_child(_tools)
	_classes = _choice([["All classes", ""]] + CarSetup.CLASSES.keys().map(func(c) -> Array: return [CarSetup.CLASSES[c], c]), 165)
	var names := track_names()
	_tracks = _choice([["All tracks", ""], ["Indoor tracks", "indoor"]] + names.keys().map(func(id) -> Array: return [names[id], id]), 215)
	_whose = _choice([["Everyone's", ""], ["Only mine", "1"]], 140)
	_refresh = _button("Refresh", forget, _tools)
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


func _choice(items: Array, width: int) -> OptionButton:
	var o := UiStyle.select(func(_i: int) -> void: forget(), width)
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


## On opening: those for a class ("": them all), for any track and by anyone.
func show_class(cls: String) -> void:
	_classes.select(1 + CarSetup.CLASSES.keys().find(cls)) # (not there: the first, all of them)
	_tracks.select(0)
	_whose.select(0)
	forget()


## Another account, another choice, or one's been shared: what was found is no use.
func forget() -> void:
	_asked += 1
	_loading = false
	_found = null
	_error = ""
	_said = ""
	_sure = ""
	if is_visible_in_tree():
		refresh()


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
	_said = ""
	_fill()
	var r: Dictionary = await cloud.setups(str(_tracks.get_selected_metadata()), str(_classes.get_selected_metadata()), str(_whose.get_selected_metadata()) != "", after)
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
		_found = r.setups if after == "" else _found + r.setups
		_next = r.next
	_fill()


func _fill() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var signed_in: bool = cloud.signed_in()
	_tools.visible = signed_in
	_sign_in.visible = not signed_in
	_refresh.disabled = _loading
	var found: Array = _found if signed_in and _found != null else []
	if not signed_in:
		_status.text = "Sign in with your RC Track Designer account to use the setups other players have shared."
	elif _loading:
		_status.text = "Loading…"
	elif _error != "":
		_status.text = _error
	elif _said != "":
		_status.text = _said
	elif found.is_empty():
		_status.text = "There aren't any of those yet. To share yours, press Share on the setup sheet."
	else:
		_status.text = "The newest are first. Use it puts one on your car now; Save only adds it to your own."
	for e in found:
		_row(e)
	if not found.is_empty() and _next != "":
		var more := _button("Show more", func() -> void: _more(_next), _list)
		more.size_flags_horizontal = SIZE_SHRINK_CENTER
		more.disabled = _loading


func _row(e: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_list.add_child(row)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", -2)
	row.add_child(names)
	for line in [[e.name, 21, Color.WHITE],
			[" · ".join(["by %s" % e.owner, CarSetup.CLASSES.get(e["class"], "a newer class"), e.title if e.title != "" else "any track"]), 16, UiStyle.ACCENT_TEXT],
			[" · ".join([e.note, ReplaysPage._when(e.created)].filter(func(t: String) -> bool: return t != "")), 15, UiStyle.DIM]]:
		var l := _label(line[0], line[1], line[2], names)
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.tooltip_text = line[0] # (all of it)
		l.mouse_filter = MOUSE_FILTER_PASS
	if not e.setup.is_empty(): # (a newer version's class: nothing to put it on)
		_button("Lose my changes?" if _sure == "use " + e.id else "Use it", func() -> void: _use(e), row)
		_button("Save", func() -> void: _keep(e), row)
	if e.mine or _admin:
		_button("Really delete?" if _sure == e.id else "Delete", func() -> void: _delete(e.id), row)


func _under(e: Dictionary) -> String:
	return e.name if e.mine else ("%s, %s" % [e.owner, e.name]).left(60)


## On the sheet, and so on the car. If what's there now isn't saved, it asks first.
func _use(e: Dictionary) -> void:
	if sheet.unsaved(e["class"]) and _sure != "use " + e.id:
		_sure = "use " + e.id
		_said = "Your %s setup has changes you haven't saved. Press again to use this one instead." % CarSetup.CLASSES[e["class"]]
		_fill()
		return
	_sure = ""
	_said = ""
	_fill()
	sheet.use(e.setup, _under(e), e["class"])
	request.emit("used", e["class"])


func _keep(e: Dictionary) -> void:
	var under: String = sheet.add_saved(e.setup, _under(e), e["class"])
	_sure = ""
	_said = "Saved as \"%s\", in Load on the %s setup sheet." % [under, CarSetup.CLASSES[e["class"]]]
	_fill()


func _delete(id: String) -> void:
	if _sure != id:
		_sure = id
		_fill()
		return
	_sure = ""
	var asked := _asked
	var error: String = await cloud.delete_setup(id)
	if not is_instance_valid(self) or asked != _asked:
		return
	if error == "":
		forget()
	else:
		_said = error
		_fill()

## What Shared replays and Shared setups have in common: choices along the top, a list of what other players have shared,
## fetched a page at a time, and a Delete on yours (an administrator has one on them all).
##
## A page built on this has its own _ready, and says how its list is fetched and shown: _ask, _found_in, _words, _row and _remove.
extends VBoxContainer

signal request(what: String, arg) # "back", "sign_in", and the page's own

const CarSetup = preload("res://scripts/car_setup.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

var _found = null # an Array, or null: not asked for yet
var _next := "" # where the next page of them starts ("": that's all)
var _loading := false
var _error := ""
var _asked := 0 # (an answer to anything but the last question is no use)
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


# --- What each page has of its own ------------------------------------------------

func _cloud() -> Object: # ReplayCloud
	return null


## Asks for a page of them, with the choices as they are: what the cloud answers.
func _ask(_track: String, _cls: String, _mine: bool, _after: String) -> Dictionary:
	return {}


## The entries in that answer.
func _found_in(_answer: Dictionary) -> Array:
	return []


## What to say over the list. found: what's in it (none if it's loading, or went wrong).
func _words(_found_now: Array) -> String:
	return ""


## Adds one to the list.
func _row(_entry: Dictionary) -> void:
	pass


## Deletes one for good: what went wrong, or "".
func _remove(_id: String) -> String:
	return ""


# --- The page ---------------------------------------------------------------------

func _begin(title: String, icon_name: String) -> void:
	add_theme_constant_override("separation", 10)
	UiStyle.header(self, title, icon_name, func() -> void: request.emit("back", null))
	_tools = UiStyle.row(self)


func _choose_track() -> void:
	var names := track_names()
	_tracks = _choice([["All tracks", ""], ["Indoor tracks", "indoor"]] + names.keys().map(func(id) -> Array: return [names[id], id]), 215)


func _choose_class() -> void:
	_classes = _choice([["All classes", ""]] + CarSetup.CLASSES.keys().map(func(c) -> Array: return [CarSetup.CLASSES[c], c]), 165)


## All under the choices: call it once they're there.
func _finish() -> void:
	_whose = _choice([["Everyone's", ""], ["Only mine", "1"]], 140)
	_refresh = UiStyle.button("Refresh", forget, _tools, false)
	_refresh.icon = UiStyle.icon("refresh")
	_sign_in = UiStyle.button("Sign in…", func() -> void: request.emit("sign_in", null), self, false)
	_sign_in.icon = UiStyle.icon("login")
	_sign_in.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_status = UiStyle.wrapped("", 17, UiStyle.DIM, self)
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


## Another account, another choice, or one's been shared: what was found is no use.
func forget() -> void:
	_asked += 1
	_loading = false
	_found = null
	_error = ""
	_sure = ""
	if is_visible_in_tree():
		refresh()


## On opening: asks for the list only if it hasn't got it.
func refresh() -> void:
	if not _cloud().signed_in() or _loading or _found != null:
		_fill()
		return
	_more("")


func _more(after: String) -> void:
	_asked += 1
	var asked := _asked
	_loading = true
	_error = ""
	_fill()
	var r := await _ask(str(_tracks.get_selected_metadata()), str(_classes.get_selected_metadata()), str(_whose.get_selected_metadata()) != "", after)
	if not is_instance_valid(self) or asked != _asked:
		return
	if _admin_of != str(_cloud().client.uid):
		var admin: bool = await _cloud().client.is_admin()
		if not is_instance_valid(self) or asked != _asked:
			return
		_admin = admin
		_admin_of = str(_cloud().client.uid)
	_loading = false
	_error = r.error
	if r.error == "":
		_found = _found_in(r) if after == "" else _found + _found_in(r)
		_next = r.next
	_fill()


func _fill() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var signed_in: bool = _cloud().signed_in()
	_tools.visible = signed_in
	_sign_in.visible = not signed_in
	_refresh.disabled = _loading
	var found: Array = _found if signed_in and _found != null else []
	if signed_in and _loading:
		_status.text = "Loading…"
	elif signed_in and _error != "":
		_status.text = _error
	else:
		_status.text = _words(found)
	for e in found:
		_row(e)
	if not found.is_empty() and _next != "":
		var more := UiStyle.button("Show more", func() -> void: _more(_next), _list)
		more.size_flags_horizontal = SIZE_SHRINK_CENTER
		more.size_flags_vertical = SIZE_SHRINK_CENTER
		more.disabled = _loading


## Three lines about one: [words, size, colour] each, in row.
func _about(row: HBoxContainer, lines: Array) -> VBoxContainer:
	var names := VBoxContainer.new()
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", -2)
	row.add_child(names)
	for line: Array in lines:
		var l := UiStyle.label(line[0], line[1], line[2], names)
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return names


func _delete_button(e: Dictionary, row: HBoxContainer) -> void:
	if e.mine or _admin:
		UiStyle.button("Really delete?" if _sure == e.id else "Delete", func() -> void: _delete(e.id), row, false)


func _delete(id: String) -> void:
	if _sure != id:
		_sure = id
		_fill()
		return
	_sure = ""
	var asked := _asked
	var error := await _remove(id)
	if not is_instance_valid(self) or asked != _asked:
		return
	if error == "":
		forget()
	else:
		_not_deleted(error)


func _not_deleted(error: String) -> void:
	_fill()
	_status.text = error

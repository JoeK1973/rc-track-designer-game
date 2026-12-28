## Shares the setup on the sheet (from there, or the pause menu): its name, which
## track it's for, a few words about it, and sending it.
extends VBoxContainer

signal request(what: String, arg) # "back", "sign_in", "shared" (see them)

const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const SharedSetupsPage = preload("res://scripts/shared_setups_page.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

var cloud # ReplayCloud
var sheet # SetupSheet
var _cls := ""
var _sending := false
var _about: Label
var _name: LineEdit
var _track: OptionButton
var _note: LineEdit
var _status: Label
var _send: Button
var _sign_in: Button
var _see: Button


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	UiStyle.header(self, "Share your setup", "users", func() -> void: request.emit("back", null))
	var group := UiStyle.group(self, "What you're sharing", "tool")
	_about = _label(18, UiStyle.ACCENT_TEXT, self)
	_about.reparent(_padded(group))
	_name = _field("What to call it", 60)
	UiStyle.setting_row(group, "Name", "Sharing one of the same name again replaces it.", _name)
	_track = UiStyle.select(func(_i: int) -> void: pass, 340)
	_track.fit_to_longest_item = false
	_track.clip_text = true
	UiStyle.setting_row(group, "Track", "The one it's good at.", _track)
	_note = _field("Such as: for a hot, dusty track", 120)
	UiStyle.setting_row(group, "A few words", "If you like.", _note)
	_label(17, UiStyle.DIM, self).text = "Everyone who's signed in will be able to see it and use it, with your name on it. You can delete it whenever you like, from Shared setups."
	_status = _label(19, UiStyle.ACCENT_TEXT, self)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_send = UiStyle.primary(Button.new(), "users")
	_send.text = "Share it"
	_send.pressed.connect(_share)
	row.add_child(_send)
	_sign_in = _button("Sign in…", "sign_in", row)
	_sign_in.icon = UiStyle.icon("login")
	_see = _button("See shared setups", "shared", row)


func _padded(group: Control) -> MarginContainer:
	var m := MarginContainer.new() # (in line with the rows under it)
	for side in ["left", "right", "top"]:
		m.add_theme_constant_override("margin_" + side, 8 if side == "top" else 16)
	group.add_child(m)
	return m


func _field(hint: String, most: int) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.max_length = most
	e.custom_minimum_size = Vector2(340, 0)
	e.text_changed.connect(func(_t: String) -> void: refresh())
	return e


func _label(font_size: int, colour: Color, parent: Control) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _button(text: String, what: String, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func() -> void: request.emit(what, null))
	parent.add_child(b)
	return b


## On opening: a class's setup, as it is on the sheet. here: {id, title} of the track being driven, or {}.
func show_setup(cls: String, here: Dictionary) -> void:
	if _sending:
		return
	_cls = cls
	var n: int = sheet.changed_count(cls)
	_about.text = "%s · %s" % [CarPhysics.SPEED_CLASSES[cls].label, "the baseline setup, with nothing changed" if n == 0 else "%d setting%s changed from the baseline" % [n, "" if n == 1 else "s"]]
	_name.text = str(sheet.setups[cls].name)
	_note.text = ""
	_status.text = ""
	_track.clear()
	_add_track("Any track", "", "")
	if not here.is_empty():
		_add_track(here.title, here.id, here.title)
		_track.select(1)
	var names := SharedSetupsPage.track_names()
	for id: String in names:
		if id != here.get("id", ""):
			_add_track(names[id], id, names[id])
	refresh()


func _add_track(text: String, id: String, title: String) -> void:
	_track.add_item(text)
	_track.set_item_metadata(-1, [id, title])


## Also after signing in or out.
func refresh() -> void:
	var signed_in: bool = cloud != null and cloud.signed_in()
	_send.visible = signed_in
	_send.disabled = _sending or _name.text.strip_edges() == ""
	_sign_in.visible = not signed_in
	if not signed_in:
		_status.text = "Sign in with your RC Track Designer account to share setups."
	elif _status.text.begins_with("Sign in"):
		_status.text = ""


func _share() -> void:
	_sending = true
	_status.text = "Sending it…"
	refresh()
	var track: Array = _track.get_selected_metadata()
	var error: String = await cloud.share_setup(sheet.setups[_cls], _cls, _name.text.strip_edges(), track[0], track[1], _note.text.strip_edges())
	if not is_instance_valid(self):
		return
	_sending = false
	_status.text = error if error != "" else "It's shared."
	refresh()

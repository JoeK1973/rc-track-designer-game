## Replays → Share: what goes with it, and sending it.
extends VBoxContainer

signal request(what: String, arg) # "back", "sign_in", "send" ({id, setup, names}), "shared" (see them)

const SharedReplay = preload("res://scripts/shared_replay.gd")
const ReplayStore = preload("res://scripts/replay_store.gd")
const ReplayBar = preload("res://scripts/replay_bar.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

var cloud # ReplayCloud
var _id := ""
var _sending := false
var _title: Label
var _about: Label
var _names_row: HBoxContainer
var _setup_row: HBoxContainer
var _setup: TextureButton
var _names: TextureButton
var _status: Label
var _send: Button
var _sign_in: Button
var _see: Button


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	UiStyle.header(self, "Share a replay", "users", func() -> void: request.emit("back", null))
	var group := UiStyle.group(self, "What you're sharing", "player-play")
	var in_a_bit := MarginContainer.new() # (in line with the rows under it)
	for side in ["left", "right", "top"]:
		in_a_bit.add_theme_constant_override("margin_" + side, 6 if side == "top" else 16)
	group.add_child(in_a_bit)
	var lines := VBoxContainer.new()
	in_a_bit.add_child(lines)
	_title = _label(22, Color.WHITE, lines)
	_about = _label(17, UiStyle.DIM, lines)
	_setup = UiStyle.switch(func(_on: bool) -> void: pass)
	_setup_row = UiStyle.setting_row(group, "Include my car setup", "Anyone who watches it can save the setup as one of theirs.", _setup)
	_names = UiStyle.switch(func(_on: bool) -> void: pass)
	_names_row = UiStyle.setting_row(group, "Show the other drivers' names", "", _names)
	_label(17, UiStyle.DIM, self).text = "Everyone who's signed in will be able to watch it and compare laps with it, with your name on it, and see the track it's on. You can delete it whenever you like, from Shared replays."
	_status = _label(19, UiStyle.ACCENT_TEXT, self)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	_send = UiStyle.primary(Button.new(), "users")
	_send.text = "Share it"
	_send.pressed.connect(func() -> void: request.emit("send", {"id": _id, "setup": _setup.button_pressed and _setup_row.visible, "names": _names.button_pressed}))
	row.add_child(_send)
	_sign_in = Button.new()
	_sign_in.text = "Sign in…"
	_sign_in.icon = UiStyle.icon("login")
	_sign_in.pressed.connect(func() -> void: request.emit("sign_in", null))
	row.add_child(_sign_in)
	_see = Button.new()
	_see.text = "See shared replays"
	_see.pressed.connect(func() -> void: request.emit("shared", null))
	row.add_child(_see)


func _label(font_size: int, colour: Color, parent: Control) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


## On opening: the replay to share.
func show_replay(id: String) -> void:
	if _sending:
		return
	_id = id
	_status.text = ""
	_see.visible = false
	_setup.set_pressed_no_signal(false)
	_names.set_pressed_no_signal(false)
	var r := ReplayStore.open(id)
	_send.disabled = r.is_empty()
	if r.is_empty():
		_title.text = ""
		_about.text = "That replay can't be read."
		_setup_row.visible = false
		_names_row.visible = false
		return
	_title.text = "%s · %s" % [r.what, r.track.get("name", "") if str(r.track.get("name", "")) != "" else "Untitled track"]
	var lap := SharedReplay.best(r)
	_about.text = " · ".join([CarSetup.CLASSES.get(r.speedClass, ""), ReplayBar.clock(r.seconds), "%d cars" % r.cars.size() if r.cars.size() > 1 else "",
		"best lap %.3f" % lap if lap > 0.0 else "", "driven in Test mode" if r.get("test", false) else ""].filter(func(t: String) -> bool: return t != ""))
	_setup_row.visible = r.get("setup") is Dictionary
	var others := SharedReplay.people(r)
	_names_row.visible = not others.is_empty()
	UiStyle.set_note(_names_row, "%s %s in it. Ask before you turn this on: without it they're just numbered." % [", ".join(others.slice(0, 5)) + (" and others" if others.size() > 5 else ""),
		"was" if others.size() == 1 else "were"])
	refresh()


## Also after signing in or out.
func refresh() -> void:
	var signed_in: bool = cloud != null and cloud.signed_in()
	_send.visible = signed_in
	_sign_in.visible = not signed_in
	if not signed_in:
		_status.text = "Sign in with your RC Track Designer account to share replays."
	elif _status.text.begins_with("Sign in"):
		_status.text = ""


func sending() -> void:
	_sending = true
	_send.disabled = true
	_status.text = "Sending it…"


## error: "" when it's there.
func sent(error: String) -> void:
	_sending = false
	_send.disabled = error == ""
	_see.visible = error == ""
	_status.text = error if error != "" else "It's shared."

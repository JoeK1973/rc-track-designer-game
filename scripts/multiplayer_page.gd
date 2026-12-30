## Multiplayer: online rooms shared with the website (port of the website's
## components/drive/OnlinePanel.tsx). Host a room on a track (picked on the
## single player page) or join one from the list of those open now; then the
## lobby, laps, start, standings and results. A page of the in-app menu (desktop and VR).
extends VBoxContainer

const OutdoorRooms = preload("res://scripts/online/outdoor_rooms.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const ReadyPanel = preload("res://scripts/ready_panel.gd")
const HostPanel = preload("res://scripts/host_panel.gd")
const RoomList = preload("res://scripts/online/room_list.gd")
const RaceEvent = preload("res://scripts/online/race_event.gd")

## "back", "sign_in", "host" (pick a track to host on), "host_meeting" (the
## same, opening straight into race meeting setup), "join" ({code, password}),
## "change_track" (pick another for the room we're hosting),
## "leave", "lobby", "drive", "event" (the race event page), "results" (saved race events)
signal request(what: String, arg)

const DIM := Color(0.62, 0.64, 0.68)
const LOOK := 10.0 # s between looks at which rooms are open, while the page is
const INVITE_URL := "https://rc-track-sim.vercel.app/race?room=%s"
const LINK_LABELS := {
	"waiting": "waiting for the host to answer…",
	"answering": "answering…",
	"connecting": "connecting…",
	"connected": "connected ✓",
	"failed": "couldn't connect ✕",
}

var client # FirebaseClient
var race # OnlineRace, while in a room
var busy := false
var error := ""

var _out: VBoxContainer # not in a room
var _in: VBoxContainer # in a room
var _signed_out: Label
var _sign_in: Button
var _host: Button
var _meeting: Button
var _set_password: LineEdit # for the room we host
var _browser: PanelContainer # the rooms open now
var _rooms: VBoxContainer
var _rooms_note: Label
var _ask: PanelContainer # for a room's password
var _ask_title: Label
var _ask_password: LineEdit
var _found: Array = [] # rooms (room_list.gd)
var _wanted := {} # the one we want to join
var _look_left := 0.0
var _looking := false
var _looked := false
var _look_error := ""
var _rooms_key := ""
var _status: Label
var _room_name: Label
var _lock_row: HBoxContainer # host: the room's password
var _lock: LineEdit
var _lock_save: Button
var _room_track: Label
var _invite: Label
var _copy: Button
var _phase: Label
var _people: RichTextLabel
var _ready_scroll: ScrollContainer
var _ready_panel: ReadyPanel
var _host_card: PanelContainer
var _host_panel: HostPanel
var _results_lobby: Button # after an event's race
var _message: Label
var _drive: Button
var _event: Button
var _results: Button


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	UiStyle.header(self, "Multiplayer", "users", func() -> void: request.emit("back", null))

	# Not in a room ---------------------------------------------------------------------
	_out = VBoxContainer.new()
	_out.add_theme_constant_override("separation", 14)
	_out.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_out)
	_signed_out = _label("Sign in with your RC Track Designer account to see who's racing, and to host or join a room. Each driver needs their own account.", 19)
	_out.add_child(_signed_out)
	_sign_in = UiStyle.primary(_button("Sign in…", func() -> void: request.emit("sign_in", null), _row(_out)), "login")
	_sign_in.custom_minimum_size = Vector2(220, 52)
	var tiles := _row(_out)
	tiles.add_theme_constant_override("separation", 20)
	_host = UiStyle.tile(tiles, "Host a room", "Pick a track and race", "users", "tile_multi",
		func() -> void: request.emit("host", null), Vector2(378, 130))
	_meeting = UiStyle.tile(tiles, "Host a race meeting", "Heats, qualifying, A to Z finals", "flag", "tile_single",
		func() -> void: request.emit("host_meeting", null), Vector2(378, 130))
	_set_password = _password_box("Password for the room you host (leave empty to let anyone in)")
	_out.add_child(_set_password)
	_browser = UiStyle.card(_out, 14)
	_browser.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	_browser.add_child(list)
	var top := _row(list)
	var title := UiStyle.section("Rooms open now")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	_button("Refresh", look, top).icon = UiStyle.icon("refresh")
	_rooms_note = _label("", 18, DIM)
	list.add_child(_rooms_note)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	list.add_child(scroll)
	_rooms = VBoxContainer.new()
	_rooms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rooms.add_theme_constant_override("separation", 0)
	scroll.add_child(_rooms)
	_ask = UiStyle.card(_out, 14)
	var ask := VBoxContainer.new()
	ask.add_theme_constant_override("separation", 8)
	_ask.add_child(ask)
	_ask_title = _label("", 20)
	ask.add_child(_ask_title)
	var ask_row := _row(ask)
	_ask_password = _password_box("Password")
	_ask_password.text_submitted.connect(func(_t: String) -> void: _join_wanted())
	ask_row.add_child(_ask_password)
	UiStyle.primary(_button("Join", _join_wanted, ask_row), "login").custom_minimum_size = Vector2(130, 0)
	_button("Cancel", func() -> void:
		_wanted = {}
		error = ""
		refresh(), ask_row)
	_status = _label("", 18, Color(1.0, 0.72, 0.45))
	_out.add_child(_status)
	_results = _button("Results…", func() -> void: request.emit("results", null), _row(_out))
	_results.icon = UiStyle.icon("trophy")

	# In a room ---------------------------------------------------------------------------
	_in = VBoxContainer.new()
	_in.add_theme_constant_override("separation", 10)
	_in.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_in)
	var code_row := _row(_in)
	_room_name = _label("", 34, UiStyle.ACCENT_TEXT)
	_room_name.add_theme_font_override("font", UiStyle.FONT_BOLD)
	_room_name.autowrap_mode = TextServer.AUTOWRAP_OFF
	code_row.add_child(_room_name)
	_room_track = _label("", 19, DIM)
	_room_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_room_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_row.add_child(_room_track)
	var inv := _row(_in)
	_invite = _label("", 17, DIM)
	_invite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_invite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inv.add_child(_invite)
	_copy = _button("Copy website link", func() -> void:
		DisplayServer.clipboard_set(INVITE_URL % race.connection.code)
		_copy.text = "Copied ✓"
		get_tree().create_timer(2.0).timeout.connect(func() -> void: _copy.text = "Copy website link"), inv)
	_lock_row = _row(_in)
	_lock = _password_box("No password: anyone can come in")
	_lock.text_changed.connect(func(_t: String) -> void: _show_lock())
	_lock.text_submitted.connect(func(_t: String) -> void: _save_lock())
	_lock_row.add_child(_lock)
	_lock_save = _button("Set password", _save_lock, _lock_row)
	_phase = _label("", 22, Color.WHITE)
	_in.add_child(_phase)
	_ready_scroll = ScrollContainer.new()
	_ready_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ready_scroll.size_flags_stretch_ratio = 3.0
	_ready_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_ready_scroll.custom_minimum_size = Vector2(0, 200)
	_in.add_child(_ready_scroll)
	_ready_panel = ReadyPanel.new()
	_ready_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ready_scroll.add_child(_ready_panel)
	_people = RichTextLabel.new()
	_people.bbcode_enabled = true
	_people.fit_content = false
	_people.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_people.add_theme_font_size_override("normal_font_size", 20)
	_people.add_theme_font_size_override("bold_font_size", 20)
	_in.add_child(_people)
	_host_card = UiStyle.card(_in, 12)
	_host_panel = HostPanel.new()
	_host_card.add_child(_host_panel)
	_host_panel.change_track.connect(func() -> void: request.emit("change_track", null))
	_message = _label("", 18, Color(1.0, 0.72, 0.45))
	_in.add_child(_message)
	var bottom := _row(_in)
	_button("Leave room", func() -> void: request.emit("leave", null), bottom)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(gap)
	_event = _button("Race event…", func() -> void: request.emit("event", null), bottom)
	_results_lobby = _button("Back to lobby", func() -> void: request.emit("lobby", null), bottom)
	_drive = _button("Drive", func() -> void: request.emit("drive", null), bottom)
	refresh()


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


func _row(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	if parent != null:
		parent.add_child(r)
	return r


## (Shown as it's typed: it's for telling friends, not a secret from the player.)
func _password_box(hint: String) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.max_length = RoomList.MOST_PASSWORD
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return e


## What was typed for the room we're about to host.
func host_password() -> String:
	return RoomList.tidy_password(_set_password.text)


func _save_lock() -> void:
	race.set_password(_lock.text)
	_show_lock()


func _show_lock() -> void:
	var now: String = race.connection.password
	_lock_save.disabled = RoomList.tidy_password(_lock.text) == now
	_lock_save.text = "Remove password" if RoomList.tidy_password(_lock.text) == "" and now != "" else ("Password set ✓" if now != "" and _lock_save.disabled else "Set password")


# --- the rooms open now ----------------------------------------------------------------

func _signed() -> bool:
	return client != null and client.is_signed_in()


## Looks for them again.
func look() -> void:
	if _looking or not _signed():
		return
	_looking = true
	_look_left = LOOK
	var r: Dictionary = await client.fetch_rooms()
	if not is_instance_valid(self):
		return
	_looking = false
	_looked = true
	_look_error = r.error
	if r.error == "":
		_found = r.rooms
	_show_rooms()


func _show_rooms() -> void:
	_rooms_note.text = _look_error if _look_error != "" else ("Looking…" if not _looked else "Nobody has a room open just now. Host one and it's listed here for everyone else.")
	_rooms_note.visible = _look_error != "" or _found.is_empty()
	var key := JSON.stringify([_found, busy])
	if key == _rooms_key:
		return
	_rooms_key = key
	# (a gamepad stays on the room it was on)
	var held := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var on: String = str(held.name) if held != null and _rooms.is_ancestor_of(held) else ""
	for c in _rooms.get_children():
		_rooms.remove_child(c)
		c.queue_free()
	for room in _found:
		var side := _row(null)
		if room.locked:
			var ic := TextureRect.new()
			ic.texture = UiStyle.icon("lock")
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.custom_minimum_size = Vector2(22, 22)
			ic.modulate = UiStyle.ACCENT_TEXT
			ic.tooltip_text = "Needs a password"
			side.add_child(ic)
		var n := _label("%d driver%s" % [room.players, "" if room.players == 1 else "s"], 18)
		n.autowrap_mode = TextServer.AUTOWRAP_OFF
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		side.add_child(n)
		var b := _button("Yours" if room.mine else "Join", func() -> void: _want(room), side)
		b.name = "join_" + room.code
		b.disabled = busy or room.mine
		b.custom_minimum_size = Vector2(100, 0)
		var classes: Array = room.classes.map(func(c) -> String: return RaceEvent.class_name_of(c)).filter(func(c) -> bool: return c != "")
		var line := UiStyle.setting_row(_rooms, RoomList.room_name(room.host), "%s   ·   %s%s" % [room.track, room.state, "   ·   " + ", ".join(classes) if not classes.is_empty() else ""], side)
		line.get_meta("title").clip_text = true
	var again: Node = _rooms.find_child(on, true, false) if on != "" else null
	if again is Button and not again.disabled:
		again.grab_focus()


func _want(room: Dictionary) -> void:
	_wanted = room
	error = ""
	if room.locked:
		_ask_password.text = ""
		refresh()
		_ask_password.grab_focus()
	else:
		request.emit("join", {"code": room.code, "password": ""})


func _join_wanted() -> void:
	if not busy and RoomList.tidy_password(_ask_password.text) != "":
		request.emit("join", {"code": _wanted.code, "password": _ask_password.text})


## The practice clock runs on, and the list of rooms is kept up to date.
func _process(delta: float) -> void:
	if race == null and is_visible_in_tree():
		_look_left -= delta
		if _look_left <= 0.0 and not busy:
			look()
	if race != null and is_visible_in_tree() and race.phase == "lobby" and race.practice_on():
		_phase.text = _lobby_text()


func _outdoors() -> bool:
	return race != null and OutdoorRooms.is_outdoor_room(race.track)


func _lobby_text() -> String:
	if not race.connected:
		return "Connecting to the host…"
	if race.practice_on():
		var left := ceili(race.practice_left())
		return "Practice · %d:%02d left" % [left / 60, left % 60]
	if race.practice != null:
		return "Practice is over"
	if race.is_host():
		return "Lobby · %d driver%s. The race starts when everyone in it is ready." % [race.sorted_players().size(), "" if race.sorted_players().size() == 1 else "s"]
	return "Lobby · waiting for the host to start the race (%s)" % ("%d min" % race.race_minutes if race.race_minutes > 0 else "%d laps" % race.laps)


static func format_time(seconds) -> String:
	if seconds == null or not is_finite(float(seconds)):
		return "--"
	var minutes := int(floor(float(seconds) / 60.0))
	var rest := float(seconds) - minutes * 60
	return ("%d:%06.3f" % [minutes, rest]) if minutes > 0 else ("%.3f" % rest)


## Shows the current state (call when anything changes).
func refresh() -> void:
	if not is_node_ready():
		return
	var signed_in: bool = client != null and client.is_signed_in()
	_out.visible = race == null
	_in.visible = race != null
	if race == null:
		_signed_out.visible = not signed_in
		_sign_in.visible = not signed_in
		_host.get_parent().visible = signed_in
		_host.disabled = busy
		_meeting.visible = signed_in
		_meeting.disabled = busy
		_host.get_meta("update").call()
		_meeting.get_meta("update").call()
		_set_password.visible = signed_in
		_set_password.editable = not busy
		_ask.visible = signed_in and _wanted.get("locked", false)
		if _ask.visible:
			_ask_title.text = "%s has a password" % RoomList.room_name(_wanted.host)
			_ask_password.editable = not busy
		_browser.visible = signed_in
		_status.text = "Working…" if busy and error == "" else error
		_status.visible = _status.text != ""
		_results.visible = signed_in
		_show_rooms()
		return
	_wanted = {}
	_look_left = 0.0 # (looked for afresh when we're back)
	var host: bool = race.is_host()
	_room_name.text = race.room_name()
	_room_track.text = "on " + (str(race.track.get("name", "")) if str(race.track.get("name", "")).strip_edges() != "" else "an unnamed track")
	_invite.text = "It's in the list on everyone's Multiplayer page." + (" Outdoor tracks need the game, not the website." if _outdoors() else "")
	_copy.visible = not _outdoors()
	_lock_row.visible = host
	if host:
		if not _lock.has_focus():
			_lock.text = race.connection.password
		_show_lock()
	match race.phase:
		"lobby":
			_phase.text = _lobby_text()
		"countdown":
			_phase.text = "Race starting…"
		"racing":
			_phase.text = "Racing · " + ("%d min" % race.minutes if race.minutes > 0 else "%d laps" % race.laps)
		"results":
			_phase.text = "Results"
	var t := ""
	# (with an event on, who's ready is on its page)
	var lobby: bool = race.phase == "lobby" and race.event == null
	_ready_scroll.visible = lobby
	if lobby:
		_ready_panel.race = race
		_ready_panel.refresh()
	if race.phase == "lobby":
		for p in race.sorted_players() if not lobby else []:
			var tags := ""
			if p.id == race.connection.host_id:
				tags += "  [color=#a0a4aa](host)[/color]"
			if p.id == race.self_id:
				tags += "  [color=#ffb066](you)[/color]"
			t += "● %s%s\n" % [str(p.name), tags]
		for id in race.link_info:
			var info: Dictionary = race.link_info[id]
			if info.status != "connected":
				t += "[color=#a0a4aa]%s: %s[/color]\n" % [info.name, LINK_LABELS.get(info.status, info.status)]
	else:
		var pos := 1
		for row in race.standings:
			var name_text := str(row.name)
			if row.self:
				name_text = "[b]%s[/b]" % name_text
			if race.phase == "results" and race.minutes > 0:
				t += "P%d   %s   [color=#a0a4aa]%s[/color]\n" % [pos, name_text, "%d laps  %s" % [row.laps, format_time(row.time)] if row.laps > 0 else "no laps"]
				pos += 1
				continue
			var detail := "%d lap%s" % [row.laps, "" if row.laps == 1 else "s"]
			if row.finished:
				detail += "  " + format_time(row.time)
			elif race.phase == "results":
				detail += ", not finished"
			t += "P%d   %s   [color=#a0a4aa]%s[/color]\n" % [pos, name_text, detail]
			pos += 1
	_people.text = t
	_people.visible = t != ""
	# (the refuelling row takes some of the lists' room: they scroll)
	var less := 100 if host and race.event == null and race.fuel_matters() else 0
	_people.custom_minimum_size = Vector2(0, 60 if lobby else 180 - less)
	_ready_scroll.custom_minimum_size = Vector2(0, 200 - less)
	var in_event: bool = race.event != null
	_event.text = ("Race event: " + {"setup": "setting up", "seeding": "seeding", "qualifying": "qualifying", "break": "break",
		"finals": "finals", "done": "results"}.get(race.event.stage, "") + "…") if in_event else "Race event…"
	_event.visible = host or in_event
	_host_panel.race = race
	_host_panel.refresh()
	_host_card.visible = host and not in_event
	_results_lobby.visible = host and in_event and race.phase == "results"
	_drive.text = "Back to the car" if race.phase in ["countdown", "racing"] else "Drive"
	_message.text = race.message
	if race.phase == "results" and race.message == "":
		_message.text = "The replay is saved: once you've left the room, it's under Replays on the main menu"

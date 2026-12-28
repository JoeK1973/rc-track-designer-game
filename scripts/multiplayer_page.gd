## Multiplayer: private online rooms shared with the website (port of the
## website's components/drive/OnlinePanel.tsx). Host a room on a track (picked
## on the single player page) or join one with its code; then the lobby, laps,
## start, standings and results. A page of the in-app menu (desktop and VR).
extends VBoxContainer

const OutdoorRooms = preload("res://scripts/online/outdoor_rooms.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const ReadyPanel = preload("res://scripts/ready_panel.gd")
const HostPanel = preload("res://scripts/host_panel.gd")

## "back", "sign_in", "host" (pick a track to host on), "host_meeting" (the
## same, opening straight into race meeting setup), "join" (code),
## "change_track" (pick another for the room we're hosting),
## "leave", "lobby", "drive", "event" (the race event page), "results" (saved race events)
signal request(what: String, arg)

const DIM := Color(0.62, 0.64, 0.68)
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
var _code: LineEdit
var _meeting: Button
var _meeting_hint: Label
var _join: Button
var _status: Label
var _room_code: Label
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
	add_child(_out)
	_out.add_child(_label("Race friends in a private room, on the desktop, in VR or on the website. The host picks the track; everyone else joins with the room code (or the website's invite link). Outdoor tracks are only for drivers with the game.", 19, DIM))
	_signed_out = _label("Sign in with your RC Track Designer account to host or join a room. Each driver needs their own account.", 19)
	_out.add_child(_signed_out)
	_sign_in = UiStyle.primary(_button("Sign in…", func() -> void: request.emit("sign_in", null), _row(_out)), "login")
	_sign_in.custom_minimum_size = Vector2(220, 52)
	var tiles := _row(_out)
	tiles.add_theme_constant_override("separation", 20)
	_host = UiStyle.tile(tiles, "Host a room", "Pick a track, share the code", "users", "tile_multi",
		func() -> void: request.emit("host", null), Vector2(378, 170))
	_meeting = UiStyle.tile(tiles, "Host a race meeting", "Heats, qualifying, A to Z finals", "flag", "tile_single",
		func() -> void: request.emit("host_meeting", null), Vector2(378, 170))
	_meeting_hint = _label("A race meeting room opens at once with its code to give your drivers; set up the meeting while they join.", 17, DIM)
	_out.add_child(_meeting_hint)
	var join_card := UiStyle.card(_out, 14)
	var j := _row(join_card)
	j.add_theme_constant_override("separation", 12)
	var jc := UiStyle.section("Join a room")
	jc.custom_minimum_size = Vector2(130, 0)
	j.add_child(jc)
	_code = LineEdit.new()
	_code.placeholder_text = "Room code"
	_code.max_length = 6
	_code.custom_minimum_size = Vector2(220, 0)
	_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code.add_theme_font_override("font", UiStyle.FONT_BOLD)
	_code.add_theme_font_size_override("font_size", 26)
	_code.text_changed.connect(func(t: String) -> void:
		var caret := _code.caret_column
		_code.text = t.to_upper()
		_code.caret_column = caret
		_update_join())
	_code.text_submitted.connect(func(_t: String) -> void: _join_pressed())
	j.add_child(_code)
	_join = UiStyle.primary(_button("Join", _join_pressed, j), "login")
	_join.custom_minimum_size = Vector2(150, 0)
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
	_room_code = _label("", 40, UiStyle.ACCENT_TEXT)
	_room_code.add_theme_font_override("font", UiStyle.FONT_BOLD)
	_room_code.autowrap_mode = TextServer.AUTOWRAP_OFF
	code_row.add_child(_room_code)
	_room_track = _label("", 19, DIM)
	_room_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_room_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_row.add_child(_room_track)
	var inv := _row(_in)
	_invite = _label("", 17, DIM)
	_invite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_invite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inv.add_child(_invite)
	_copy = _button("Copy invite link", func() -> void:
		DisplayServer.clipboard_set(race.connection.code if _outdoors() else INVITE_URL % race.connection.code)
		_copy.text = "Copied ✓", inv)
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
	parent.add_child(r)
	return r


func _join_pressed() -> void:
	if not _join.disabled:
		request.emit("join", _code.text)


func _update_join() -> void:
	_join.disabled = busy or _code.text.length() != 6


## The practice clock runs on.
func _process(_delta: float) -> void:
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
		_meeting_hint.visible = signed_in
		_code.editable = signed_in and not busy
		_status.text = "Working…" if busy and error == "" else error
		_results.visible = signed_in
		_update_join()
		return
	var host: bool = race.is_host()
	_room_code.text = "Room " + race.connection.code
	_room_track.text = "on " + (str(race.track.get("name", "")) if str(race.track.get("name", "")).strip_edges() != "" else "an unnamed track")
	_invite.text = "Outdoor track: drivers need the game, not the website. They join with this code." if _outdoors() else "Website invite: " + INVITE_URL % race.connection.code
	var copy_text := "Copy room code" if _outdoors() else "Copy invite link"
	if _copy.text.begins_with("Copy "):
		_copy.text = copy_text
	else:
		get_tree().create_timer(2.0).timeout.connect(func() -> void: _copy.text = copy_text)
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
	_people.custom_minimum_size = Vector2(0, 60 if lobby else 180)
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

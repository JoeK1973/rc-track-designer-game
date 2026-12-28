## The replays saved on this computer, to watch, keep or delete. A page of the
## in-app menu (the website: components/sim/Replays.tsx).
extends VBoxContainer

signal request(what: String, arg) # "back", "watch" or "share" (a replay's id), "shared" (other players')

const ReplayStore = preload("res://scripts/replay_store.gd")
const ReplayBar = preload("res://scripts/replay_bar.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

var can_share := false # (there's somewhere to)
var _list: VBoxContainer
var _shared: Button
var _sure := "" # the one about to be deleted


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	var top := UiStyle.header(self, "Replays", "player-play", func() -> void: request.emit("back", null))
	_shared = _button("Shared replays", func() -> void: request.emit("shared", null), top)
	_shared.icon = UiStyle.icon("users")
	top.move_child(_shared, top.get_child_count() - 2) # (Back is always at the end)
	_shared.tooltip_text = "The ones other players have shared"
	var hint := _label("Every session you drive, and every race you drive or watch in a room, is saved here by itself. The last %d stay, and any you keep stay until you delete them." % ReplayStore.RECENT, 17, UiStyle.DIM, self)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)


func _label(text: String, size: int, colour: Color, parent: Control) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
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


static func _when(at: float) -> String:
	var zone: int = Time.get_time_zone_from_system().bias * 60
	var d := Time.get_datetime_dict_from_unix_time(int(at / 1000.0) + zone)
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s %d, %02d:%02d" % [d.day, months[d.month - 1], d.year, d.hour, d.minute]


## On opening, and after a change.
func refresh() -> void:
	_shared.visible = can_share
	for c in _list.get_children():
		c.queue_free()
	var entries := ReplayStore.list()
	if entries.is_empty():
		_label("No replays yet: drive a session and it will be here.", 20, UiStyle.TEXT, _list)
	for e in entries:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_list.add_child(row)
		var watch := _button("", func() -> void: request.emit("watch", e.id), row)
		watch.icon = UiStyle.icon("player-play")
		watch.tooltip_text = "Watch it"
		var names := VBoxContainer.new()
		names.size_flags_horizontal = SIZE_EXPAND_FILL
		names.add_theme_constant_override("separation", -2)
		row.add_child(names)
		var title := _label("%s · %s" % [e.what, e.track if str(e.track) != "" else "Untitled track"], 21, Color.WHITE, names)
		title.clip_text = true
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_label("%s · %s%s" % [_when(e.at), ReplayBar.clock(e.seconds), " · %d cars" % e.cars if e.cars > 1 else ""] + (" · shared by %s" % e.by if str(e.get("by", "")) != "" else ""), 16, UiStyle.DIM, names)
		if can_share and str(e.get("by", "")) == "":
			_button("Share", func() -> void: request.emit("share", e.id), row)
		var keep := _button("Kept" if e.kept else "Keep", func() -> void:
			ReplayStore.keep(e.id, not e.kept)
			refresh(), row)
		keep.toggle_mode = true
		keep.set_pressed_no_signal(e.kept)
		_button("Really delete?" if _sure == e.id else "Delete", func() -> void:
			if _sure == e.id:
				ReplayStore.delete(e.id)
				_sure = ""
			else:
				_sure = e.id
			refresh(), row)

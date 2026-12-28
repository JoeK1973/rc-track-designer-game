## The controls for a replay that's playing: along the bottom of the monitor,
## and (in VR) a page of the menu. The website's ReplayBar.tsx is the same.
extends VBoxContainer

const UiStyle = preload("res://scripts/ui_style.gd")
const SPEEDS := [0.05, 0.1, 0.25, 0.5, 1.0, 2.0, 4.0]

## "traces" (the charts on or off), "play", "seek" (seconds), "speed" (times), "follow" (a car, or -1: the
## leader), "place" (where to watch from), "keep" (bool), "close" (back to where
## it was opened from), "main_menu"
signal request(what: String, arg)

var _play: Button
var _at: Label
var _slider: HSlider
var _length: Label
var _speed: OptionButton
var _follow_label: Label
var _follow: OptionButton
var _place: OptionButton
var _keep: Button
var _saved: Label # where it is (in the headset: the monitor has a message for it)
var _traces: Button
var _close: Button
var _keys: Label
var _for := "" # the replay the choices are for


static func clock(seconds: float) -> String:
	var s := maxi(0, floori(seconds))
	return "%d:%02d" % [s / 60, s % 60]


static func speed_text(speed: float) -> String:
	return "%s×" % str(speed).trim_suffix(".0")


## menu: on the menu's panel (bigger, over more lines) rather than along the bottom.
func _init(menu := false) -> void:
	add_theme_constant_override("separation", 14 if menu else 8)
	var row := _row(self)
	_play = _button("Play", func() -> void: request.emit("play", null), row)
	_play.custom_minimum_size.x = 92
	_at = _text("0:00", row)
	_slider = HSlider.new()
	_slider.step = 0.05
	_slider.size_flags_horizontal = SIZE_EXPAND_FILL
	_slider.size_flags_vertical = SIZE_SHRINK_CENTER
	_slider.custom_minimum_size = Vector2(240, 30)
	_slider.focus_mode = FOCUS_NONE
	_slider.value_changed.connect(func(v: float) -> void: request.emit("seek", v))
	row.add_child(_slider)
	_length = _text("0:00", row)
	row = _row(self)
	_text("Speed", row)
	_speed = _choice(row, 90, func(i: int) -> void: request.emit("speed", SPEEDS[i]))
	for s in SPEEDS:
		_speed.add_item(speed_text(s))
	_follow_label = _text("Follow", row)
	_follow = _choice(row, 170, func(i: int) -> void: request.emit("follow", i - 1))
	if menu:
		row = _row(self)
	_text("Watch from", row)
	_place = _choice(row, 160, func(i: int) -> void: request.emit("place", i))
	if not menu: # (they're for the monitor)
		_traces = _button("Traces", func() -> void: request.emit("traces", null), row)
		_traces.toggle_mode = true
		_traces.icon = UiStyle.icon("route")
		_traces.tooltip_text = "Charts of the speed, controls and more, and laps against each other"
	_keep = _button("Save", func() -> void: request.emit("keep", _keep.button_pressed), row)
	_keep.toggle_mode = true
	_keep.tooltip_text = "Only the last 10 replays are there, besides the ones you save"
	if menu:
		row = _row(self)
		_button("From the beginning", func() -> void: request.emit("seek", 0.0), row)
	_close = _button("Leave", func() -> void: request.emit("close", null), row)
	_button("Main menu", func() -> void: request.emit("main_menu", null), row)
	if menu:
		_saved = _text("", self)
		_saved.add_theme_color_override("font_color", UiStyle.ACCENT_TEXT)
	_keys = _text("", self)
	_keys.add_theme_font_size_override("font_size", 15)
	_keys.add_theme_color_override("font_color", UiStyle.DIM)
	_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_keys.visible = not menu


func _row(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	parent.add_child(r)
	return r


func _text(text: String, parent: Control) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 18)
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	parent.add_child(l)
	return l


## (None of them take the keyboard: the arrow keys and the space bar are the replay's.)
func _button(text: String, on_press: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _choice(parent: Control, width: int, on_choice: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = FOCUS_NONE
	o.custom_minimum_size.x = width
	o.item_selected.connect(on_choice)
	parent.add_child(o)
	return o


## v: {id, t, seconds, playing, speed, follow, cars, place, places, kept, close (the button's text), tracing}
func show_view(v: Dictionary) -> void:
	var what := "%s %s %s" % [v.id, v.seconds, v.close] # (a session still being driven gets longer)
	if _for != what:
		_for = what
		_follow.clear()
		_follow.add_item("The leader")
		for c in v.cars:
			_follow.add_item("%d · %s" % [c.car, c.name])
		_place.clear()
		for p in v.places:
			_place.add_item(p)
		_slider.max_value = v.seconds
		_length.text = clock(v.seconds)
		_follow.visible = v.cars.size() > 1
		_follow_label.visible = _follow.visible
		_place.disabled = v.places.size() < 2
		_place.tooltip_text = "Add marshal or spectator points to the track in the designer to watch from them" if _place.disabled else "Up and down arrows"
		_keys.text = "Space: play or pause · ← →: back or on 5 seconds · , and .: a tiny step · T: traces%s%s · Esc: leave" % [
			"" if _place.disabled else " · ↑ ↓: camera", " · F: next car" if _follow.visible else ""]
		_close.text = v.close
	if _traces != null:
		_traces.set_pressed_no_signal(v.get("tracing", false))
		_keys.visible = not v.get("tracing", false)
	_play.text = "Pause" if v.playing else "Play"
	_play.icon = UiStyle.icon("player-pause" if v.playing else "player-play")
	_at.text = clock(v.t)
	_slider.set_value_no_signal(v.t)
	_speed.select(SPEEDS.find(v.speed))
	_follow.select(v.follow + 1)
	_place.select(v.place)
	_keep.set_pressed_no_signal(v.kept)
	_keep.text = "Saved" if v.kept else "Save"
	if _saved != null:
		_saved.text = "Saved in Replays, on the main menu" if v.kept else ""

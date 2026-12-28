## The traces, with a replay on the monitor: charts of a lap along the bottom, the track
## from above and what each corner gained or lost at the top, and the replay between them.
## The lap on them is the one the replay's in. The working out is telemetry.gd's, on a
## thread, as a long session takes a moment.
extends Control

const Telemetry = preload("res://scripts/telemetry.gd")
const BestLaps = preload("res://scripts/best_laps.gd")
const Replay = preload("res://scripts/replay.gd")
const Plot = preload("res://scripts/trace_plot.gd")
const TraceMap = preload("res://scripts/trace_map.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const ReplaysPage = preload("res://scripts/replays_page.gd")

## "seek" (seconds), "traces" (close them), "settings" (they've changed: save them)
signal request(what: String, arg)

## The charts there are, in the order they're shown.
const ALL := ["gap", "speed", "pedals", "steering", "side_g", "long_g", "revs", "balance", "turning", "suspension"]
const NAMES := {"gap": "Time gap", "speed": "Speed", "pedals": "Throttle/brake", "steering": "Steering", "side_g": "Cornering g",
	"long_g": "Speeding up and braking g", "revs": "Motor revs", "balance": "Understeer and oversteer", "turning": "How fast it's turning", "suspension": "Suspension"}
const USUAL := ["gap", "speed", "pedals", "steering"]
const BACK := Color(0.055, 0.062, 0.08, 0.93)
const COVER := 0.55 # how much of the height the charts have, and
const COVER_BIG := 0.86 # when they're made bigger

var settings: Dictionary
var cloud # ReplayCloud: where other players' shared laps come from
var replay := {}
var _line = null
var _racing := PackedVector2Array()
var _car := -1
var _laps: Array = [] # this car's (see Telemetry.laps)
var _others: Array = [] # what it can be compared with: [{replay, car, from, to, time, name, key}]
var _shared: Array = [] # and the other players' laps that have been fetched for it, the same
var _way = null
var _corners: Array = []
var _traces := {} # key -> trace, of laps already worked out
var _lap := -1 # which of _laps is shown
var _against := "auto" # "auto", "none" or one of _others' keys
var _other := {} # the one it is
var _a := {}
var _b := {}
var _job := -1
var _job_out := {}
var _job_for := ""
var _big := false
var _covered := 0.0
var _t := 0.0

var _bottom: PanelContainer
var _side: PanelContainer
var _map_card: PanelContainer
var _plot: Plot
var _map: TraceMap
var _lap_pick: OptionButton
var _other_pick: OptionButton
var _charts: MenuButton
var _whole: Button
var _repeat: Button
var _ghost: Button
var _bigger: Button
var _note: Label
var _list: VBoxContainer
var _side_title: Label
var _chooser: PanelContainer # to pick another player's lap
var _found: VBoxContainer
var _said: Label
var _asked := 0


func _init(with: Dictionary) -> void:
	settings = with
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiStyle.make_theme()
	for type in ["Button", "OptionButton", "MenuButton"]:
		theme.set_font_size("font_size", type, 17)
	_bottom = _card()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_bottom.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	_key(Plot.LAP, row)
	_lap_pick = _choice(row, 190, func(i: int) -> void: request.emit("seek", _laps[_lap_pick.get_item_id(i)].from))
	_lap_pick.tooltip_text = "The lap you're looking at: the one the replay is in"
	_text("against", row)
	_key(Plot.OTHER, row)
	_other_pick = _choice(row, 300, func(i: int) -> void:
		if _other_pick.get_item_metadata(i) == "more":
			_fill_others() # (it's still what it was)
			_open_chooser()
			return
		_against = _other_pick.get_item_metadata(i)
		_choose_other())
	_ghost = _button("Ghost", "The other lap's car on the track, as far into its lap", row)
	_ghost.toggle_mode = true
	_ghost.button_pressed = settings.trace_ghost
	_ghost.toggled.connect(func(on: bool) -> void:
		settings.trace_ghost = on
		request.emit("settings", null))
	_repeat = _button("Repeat", "Play this lap, or the part you've zoomed in on, over and over", row)
	_repeat.toggle_mode = true
	_note = _text("", row)
	_note.size_flags_horizontal = SIZE_EXPAND_FILL
	_note.clip_text = true
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_whole = _button("Whole lap", "Zoom back out", row)
	_whole.pressed.connect(func() -> void: _plot.show_part(0.0, _plot.length))
	_charts = MenuButton.new()
	_charts.text = "Charts"
	_charts.flat = false
	_charts.focus_mode = FOCUS_NONE
	row.add_child(_charts)
	var menu := _charts.get_popup()
	menu.hide_on_checkable_item_selection = false
	for i in ALL.size():
		menu.add_check_item(NAMES[ALL[i]], i)
		menu.set_item_checked(i, ALL[i] in settings.traces)
	menu.id_pressed.connect(func(i: int) -> void:
		var on := not menu.is_item_checked(i)
		menu.set_item_checked(i, on)
		settings.traces = ALL.filter(func(k: String) -> bool: return k in settings.traces and k != ALL[i] or on and k == ALL[i])
		request.emit("settings", null)
		_show_lanes(true))
	_bigger = _button("Bigger", "More room for the charts", row)
	_bigger.toggle_mode = true
	_bigger.toggled.connect(func(on: bool) -> void: _big = on)
	_button("Close", "T", row).pressed.connect(func() -> void: request.emit("traces", null))
	_plot = Plot.new()
	_plot.size_flags_vertical = SIZE_EXPAND_FILL
	_plot.tooltip_text = ""
	_plot.scrub.connect(_scrub)
	box.add_child(_plot)
	_side = _card()
	var side_box := VBoxContainer.new()
	side_box.add_theme_constant_override("separation", 6)
	_side.add_child(side_box)
	_side_title = _text("", side_box)
	_side_title.add_theme_font_override("font", UiStyle.FONT_BOLD)
	_side_title.add_theme_font_size_override("font_size", 20)
	_side_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)
	_map_card = _card()
	_map = TraceMap.new()
	_map.scrub.connect(_scrub)
	_map_card.add_child(_map)
	_make_chooser()
	_plot.zoomed.connect(func() -> void:
		_whole.disabled = not _plot.is_zoomed()
		_map.show_part(_plot.from, _plot.to))


func _card() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiStyle.card_style(12, BACK))
	add_child(p)
	return p


func _text(text: String, parent: Control) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 17)
	parent.add_child(l)
	return l


func _key(colour: Color, parent: Control) -> void:
	var c := ColorRect.new()
	c.color = colour
	c.custom_minimum_size = Vector2(16, 5)
	c.size_flags_vertical = SIZE_SHRINK_CENTER
	parent.add_child(c)


## (None of them take the keyboard: the keys are the replay's.)
func _button(text: String, tip: String, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = FOCUS_NONE
	parent.add_child(b)
	return b


func _choice(parent: Control, width: int, on_choice: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = FOCUS_NONE
	o.custom_minimum_size.x = width
	o.clip_text = true
	o.fit_to_longest_item = false
	o.item_selected.connect(on_choice)
	parent.add_child(o)
	return o


# --- What main.gd calls -------------------------------------------------------------------

## line: the track's start line (see Telemetry.crossing); racing: its racing line (see
## Telemetry.corners).
func show_replay(r: Dictionary, line, racing: PackedVector2Array) -> void:
	settle()
	BestLaps.settle()
	replay = r
	_shared = []
	_close_chooser()
	_line = line
	_racing = racing
	_car = -1
	_map.set_track(r.track)
	visible = true


func close() -> void:
	settle()
	visible = false
	_close_chooser()
	_shared = []
	replay = {}
	_car = -1
	_forget()


## Where it goes: the part of the window above the replay's bar.
func fit(room: Rect2) -> void:
	var k := clampf(minf(room.size.y / 780.0, room.size.x / 1330.0), 0.6, 2.5)
	scale = Vector2(k, k)
	position = room.position
	size = room.size / k
	var tall := size.y * (COVER_BIG if _big else COVER)
	_place(_bottom, Rect2(14, size.y - tall, size.x - 28, tall))
	var above := size.y - tall - 24.0
	_side.visible = not _big and not _a.is_empty()
	_map_card.visible = _side.visible
	_place(_side, Rect2(14, 14, 350, above))
	var wide := clampf(above * 1.25, 200.0, 420.0)
	_place(_map_card, Rect2(size.x - 14 - wide, 14, wide, above))
	_place(_chooser, Rect2((size.x - 560.0) / 2.0, 14, 560, maxf(260.0, above)))
	_covered = tall * k / maxf(1.0, get_viewport_rect().size.y) + 1.0 - room.size.y / maxf(1.0, get_viewport_rect().size.y)


static func _place(c: Control, r: Rect2) -> void:
	if c.position != r.position or c.size != r.size:
		c.position = r.position
		c.size = r.size


## How much of the window's height has the charts and the bar over it (for the camera).
func covered() -> float:
	return clampf(_covered, 0.0, 0.7)


## Every frame: which car's being followed, and when.
func follow(car: int, t: float) -> void:
	_t = t
	if car != _car:
		_car = car
		_forget()
		_start("car", _look_through.bind(replay, car, _line, _racing))
	_collect()
	if _laps.is_empty():
		return
	var now := _lap
	if _lap < 0 or t < _laps[_lap].from - 0.001 or t >= _laps[_lap].to:
		now = _laps.size() - 1
		for i in _laps.size():
			if t < _laps[i].to:
				now = i
				break
	if now != _lap:
		_lap = now
		_lap_pick.select(_lap_pick.get_item_index(_lap))
		_choose_other()
	_work()
	_show_place()


## With Repeat on: where to go back to when the end's been reached (-1: not yet).
func repeat_from(t: float) -> float:
	if not _repeat.button_pressed or _a.is_empty() or _lap < 0 or _a.get("lap", -1) != _lap:
		return -1.0
	var lap: Dictionary = _laps[_lap]
	var from: float = lap.from + Telemetry.value(_a, _a.t, _plot.from) + 0.001
	var to: float = lap.from + Telemetry.value(_a, _a.t, _plot.to)
	return from if t >= to - 0.005 and to - from > 0.1 else -1.0


## Where the other lap's car is, as far into its lap (see Replay.STRIDE; empty: there isn't one).
func other_pose(t: float) -> PackedFloat32Array:
	if _other.is_empty() or _b.is_empty() or _lap < 0:
		return PackedFloat32Array()
	var at: float = _other.from + t - _laps[_lap].from
	return Replay.smooth_pose(_other.replay, _other.car, at) if at <= _other.to + 0.5 and at >= _other.from else PackedFloat32Array()


## Waits for the thread (before anything it's reading goes).
func settle() -> void:
	if _job >= 0:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
	_job_for = ""


# --- Working it out ---------------------------------------------------------------------------

func _forget() -> void:
	settle()
	_laps = []
	_others = []
	_corners = []
	_way = null
	_traces = {}
	_lap = -1
	_other = {}
	_a = {}
	_b = {}
	_lap_pick.clear()
	_other_pick.clear()
	_plot.clear()
	_map.show_laps({}, {}, [])


func _start(what: String, how: Callable) -> void:
	_job_for = what
	_note.text = "Working it out…"
	var out := {}
	_job_out = out
	_job = WorkerThreadPool.add_task(func() -> void: out.result = how.call())


func _collect() -> void:
	if _job < 0 or not WorkerThreadPool.is_task_completed(_job):
		return
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	var what := _job_for
	_job_for = ""
	_note.text = ""
	var got = _job_out.get("result")
	if what == "car" and got is Dictionary:
		_laps = got.laps
		_others = got.others
		_way = got.way
		_corners = got.corners
		_fill_picks()
	elif got is Dictionary:
		_traces[what] = got


## (on a thread) A car's laps, what they can be compared with, and the way round.
static func _look_through(r: Dictionary, car: int, line, racing: PackedVector2Array) -> Dictionary:
	var out := {"laps": Telemetry.laps(r, car, line), "others": [], "way": null, "corners": []}
	var best = Telemetry.quickest(out.laps)
	if best == null:
		return out
	for l in out.laps:
		if l.timed:
			out.others.append({"replay": r, "car": car, "from": l.from, "to": l.to, "time": l.time, "name": "Lap %d%s" % [l.lap, ", the best here" if l == best else ""], "key": "lap %d" % l.lap})
	for i in r.cars.size():
		if i == car:
			continue
		var theirs = Telemetry.quickest(Telemetry.laps(r, i, line))
		if theirs != null:
			out.others.append({"replay": r, "car": i, "from": theirs.from, "to": theirs.to, "time": theirs.time, "name": "%s's best" % r.cars[i].name, "key": "car %d" % i})
	var first := true
	for l in BestLaps.read(r.track, r.speedClass):
		if l.id != r.id:
			var day := Time.get_datetime_dict_from_unix_time(int(l.at / 1000.0))
			out.others.append({"replay": l.replay, "car": 0, "from": l.from, "to": l.to, "time": l.time, "key": "kept " + str(l.id),
				"name": "%s, %d/%d%s" % ["Your best before" if first else "Another day", day.day, day.month, " · " + l.setup if str(l.setup) != "" else ""]})
			first = false
	out.way = Telemetry.path(Telemetry.run(r, car, best.from, best.to))
	out.corners = Telemetry.corners(out.way, racing)
	return out


static func _lay_out(r: Dictionary, car: int, from: float, to: float, way) -> Dictionary:
	return Telemetry.trace(Telemetry.run(r, car, from, to), way)


func _fill_picks() -> void:
	_lap_pick.clear()
	for i in _laps.size():
		var l: Dictionary = _laps[i]
		_lap_pick.add_item("Lap %d · %s" % [l.lap, time_text(l.time)] if l.timed else "Not timed, from %d:%02d" % [int(l.from) / 60, int(l.from) % 60], i)
	_fill_others()


func _fill_others() -> void:
	_other_pick.clear()
	_other_pick.add_item("The best to compare with")
	_other_pick.set_item_metadata(0, "auto")
	_other_pick.add_item("Nothing")
	_other_pick.set_item_metadata(1, "none")
	for o in _others + _shared:
		_other_pick.add_item("%s · %s" % [o.name, time_text(o.time)])
		_other_pick.set_item_metadata(_other_pick.item_count - 1, o.key)
	if cloud != null and cloud.ready_to_use() and _way != null:
		_other_pick.add_item("Another player's lap…")
		_other_pick.set_item_metadata(-1, "more")
	var known := false
	for i in _other_pick.item_count:
		if _other_pick.get_item_metadata(i) == _against:
			_other_pick.select(i)
			known = true
	if not known:
		_against = "auto"
		_other_pick.select(0)
	_name_best()


func _name_best() -> void:
	_other_pick.set_item_text(0, "The best: %s · %s" % [str(_other.name).get_slice(",", 0), time_text(_other.time)] if _against == "auto" and not _other.is_empty() else "The best to compare with")


static func time_text(seconds: float) -> String:
	return "%d:%06.3f" % [int(seconds) / 60, fmod(seconds, 60.0)] if seconds >= 60.0 else "%.3f" % seconds


## By itself: this session's best lap; for that lap, your best from before, or the next best here.
func _choose_other() -> void:
	_other = {}
	_a = {}
	_b = {}
	if _lap < 0 or not _laps[_lap].timed or _against == "none":
		return
	var me := "lap %d" % _laps[_lap].lap
	if _against != "auto":
		for o in _others + _shared:
			if o.key == _against:
				_other = o
		return
	var best := {}
	for o in _others:
		if str(o.key).begins_with("lap ") and (best.is_empty() or o.time < best.time):
			best = o
	if best.get("key") != me:
		_other = best
		return
	for o in _others:
		if str(o.key).begins_with("kept "):
			_other = o
			return
	for o in _others:
		if o.key != me and str(o.key).begins_with("lap ") and (_other.is_empty() or o.time < _other.time):
			_other = o


## Has what's to be shown worked out, a lap at a time.
func _work() -> void:
	if _job >= 0 or not _a.is_empty() or _lap < 0:
		return
	var lap: Dictionary = _laps[_lap]
	var mine := "lap %d" % lap.lap if lap.timed else "part %d" % _lap
	if not _traces.has(mine):
		_start(mine, _lay_out.bind(replay, _car, lap.from, lap.to, _way if lap.timed else null))
		return
	if not _other.is_empty() and not _traces.has(_other.key):
		_start(_other.key, _lay_out.bind(_other.replay, _other.car, _other.from, _other.to, _way))
		return
	_a = _traces[mine]
	_a.lap = _lap
	_b = {} if _other.is_empty() else _traces[_other.key]
	_show_lanes(true)
	_map.show_laps(_a, _b, _corners if lap.timed else [])
	_map.show_part(_plot.from, _plot.to)
	_whole.disabled = not _plot.is_zoomed()
	_show_report()
	_name_best()


# --- Another player's lap ----------------------------------------------------------------------

func _make_chooser() -> void:
	_chooser = _card()
	_chooser.visible = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_chooser.add_child(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	var title := _text("Compare with another player", row)
	title.add_theme_font_override("font", UiStyle.FONT_BOLD)
	title.add_theme_font_size_override("font_size", 20)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	_button("Cancel", "", row).pressed.connect(_close_chooser)
	_said = _text("", box)
	_said.add_theme_color_override("font_color", UiStyle.DIM)
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_found = VBoxContainer.new()
	_found.size_flags_horizontal = SIZE_EXPAND_FILL
	_found.add_theme_constant_override("separation", 6)
	scroll.add_child(_found)


func _close_chooser() -> void:
	_asked += 1
	_chooser.visible = false


## Players' shared laps on this very track, in this class.
func _open_chooser() -> void:
	_asked += 1
	var asked := _asked
	_chooser.visible = true
	_chooser.move_to_front()
	for c in _found.get_children():
		c.queue_free()
	if not cloud.signed_in():
		_said.text = "Sign in from the main menu to compare with the laps other players have shared."
		return
	_said.text = "Looking…"
	var r: Dictionary = await cloud.like(replay)
	if not is_instance_valid(self) or asked != _asked:
		return
	# (not the one that's playing)
	var found: Array = r.replays.filter(func(e) -> bool: return e.best != null and "shared-" + str(e.id) != str(replay.id))
	if r.error != "":
		_said.text = r.error
	elif found.is_empty():
		_said.text = "Nobody else has shared a lap of this track in this class yet."
	else:
		_said.text = "Their best laps on this track and layout, in the same class, the quickest first."
	for e in found:
		var b := _button("%s   %s%s\n%s" % [time_text(float(e.best)), e.owner, " · Test mode" if e.test else "", ReplaysPage._when(e.driven)], "Compare with it (%.1f MB to fetch)" % (float(e.bytes) / 1e6), _found)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.pressed.connect(_fetch.bind(e))


func _fetch(e: Dictionary) -> void:
	var key := "shared " + str(e.id)
	if not _shared.any(func(o) -> bool: return o.key == key):
		_asked += 1
		var asked := _asked
		for b in _found.get_children():
			b.disabled = true
		_said.text = "Getting %s's lap…" % e.owner
		var got: Dictionary = await cloud.open(e)
		if not is_instance_valid(self) or asked != _asked:
			return
		var lap := {}
		if got.error == "":
			lap = await _lap_of(got.replay, _line)
			if not is_instance_valid(self) or asked != _asked:
				return
		if lap.is_empty():
			_said.text = got.error if got.error != "" else "There isn't a whole lap in that one."
			for b in _found.get_children():
				b.disabled = false
			return
		lap.name = "%s's lap%s" % [got.replay.by, " (Test mode)" if got.replay.test else ""]
		lap.key = key
		_shared.append(lap)
	_against = key
	_close_chooser()
	_fill_others()
	_choose_other()


## The driver's own best lap in a shared replay (or anyone's, if they weren't driving).
func _lap_of(r: Dictionary, line) -> Dictionary:
	var out := {}
	var task := WorkerThreadPool.add_task(func() -> void:
		var mine := range(r.cars.size()).filter(func(i: int) -> bool: return r.cars[i].you)
		for i: int in mine if not mine.is_empty() else range(r.cars.size()):
			var best = Telemetry.quickest(Telemetry.laps(r, i, line))
			if best != null and (out.is_empty() or best.time < out.time):
				out.merge({"replay": r, "car": i, "from": best.from, "to": best.to, "time": best.time}, true))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	return out


# --- Showing it -----------------------------------------------------------------------------------

func _scrub(x: float) -> void:
	if not _a.is_empty() and _a.lap == _lap and _lap >= 0:
		request.emit("seek", _laps[_lap].from + clampf(Telemetry.value(_a, _a.t, x), 0.001, _laps[_lap].to - _laps[_lap].from - 0.002))


func _show_place() -> void:
	if _a.is_empty() or _a.lap != _lap:
		_plot.set_at(-1.0)
		return
	var into: float = _t - _laps[_lap].from
	_plot.set_at(Telemetry.place_at(_a, into))
	var cars: Array = []
	if not _b.is_empty():
		var there := other_pose(_t)
		if not there.is_empty():
			cars.append([Vector2(there[0], there[2]), Plot.OTHER])
	var p := Replay.smooth_pose(replay, _car, _t)
	cars.append([Vector2(p[0], p[2]), Plot.LAP])
	_map.show_cars(cars)


func _lane(title: String, a: PackedFloat32Array, b: PackedFloat32Array, text: Callable, more := {}) -> Dictionary:
	var low := INF
	var high := -INF
	for v in [a, b]:
		for n in v:
			low = minf(low, n)
			high = maxf(high, n)
	if a.is_empty() and b.is_empty():
		low = 0.0
		high = 0.0
	var lane := {"title": title, "a": a, "b": b, "text": text, "low": low, "high": high, "zero": false, "up": "", "down": "", "share": 1.0}
	var least: float = more.get("least", 0.0)
	if more.get("both", false): # (as far one way as the other)
		var most := maxf(least, maxf(-low, high)) * 1.05
		lane.low = -most
		lane.high = most
		lane.zero = true
	else: # (from a bit under the lowest: what matters is the ups and downs)
		var room := maxf(least, high - low) * 0.08
		lane.low = maxf(0.0, low - room)
		lane.high = maxf(lane.low + least, high + room)
	lane.merge(more, true)
	return lane


static func _times(v: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var out := v.duplicate()
	for i in out.size():
		out[i] *= k
	return out


## Both laps' numbers for a chart; made: the channels are there -> the numbers.
func _pair(needs: Array, made: Callable) -> Array:
	return [_a, _b].map(func(tr: Dictionary) -> PackedFloat32Array:
		return made.call(tr.ch) if not tr.is_empty() and tr.ch.has_all(needs) else PackedFloat32Array())


func _show_lanes(keep: bool) -> void:
	if _a.is_empty():
		return
	var out: Array = []
	for key in settings.traces:
		match key:
			"gap":
				if not _b.is_empty():
					out.append(_lane("Time gap", Telemetry.gap(_a, _b), PackedFloat32Array(), func(v: float) -> String:
						return "%.3f s %s" % [absf(v), "behind" if v > 0.0 else "ahead"], {"both": true, "least": 0.1, "fit": 0.06, "gap": true, "up": "behind", "down": "ahead"}))
			"speed":
				var p := _pair(["speed"], func(ch: Dictionary) -> PackedFloat32Array: return _times(ch.speed, 3.6))
				out.append(_lane("Speed", p[0], p[1], func(v: float) -> String: return "%.1f km/h" % v, {"least": 5.0, "fit": 5.0, "share": 1.5}))
			"pedals":
				var p := _pair(["throttle", "brake"], func(ch: Dictionary) -> PackedFloat32Array:
					var v: PackedFloat32Array = ch.throttle.duplicate()
					for i in v.size():
						v[i] -= ch.brake[i]
					return v)
				out.append(_lane("Throttle/brake", p[0], p[1], func(v: float) -> String:
					return "Throttle %.0f%%" % (v * 100.0) if v > 0.004 else ("Brake %.0f%%" % (-v * 100.0) if v < -0.004 else "Neither"),
					{"both": true, "least": 1.0, "up": "throttle", "down": "brake"}))
			"steering":
				# (an older replay has only which way the wheels were turned)
				var p := _pair(["steer"], func(ch: Dictionary) -> PackedFloat32Array:
					return ch.stick if ch.has("stick") else _times(ch.steer, 1.0 / CarPhysics.MAX_STEER))
				out.append(_lane("Steering", p[0], p[1], func(v: float) -> String:
					return "%s %.0f%%" % ["Right" if v > 0.0 else "Left", absf(v) * 100.0] if absf(v) > 0.004 else "Straight", {"both": true, "least": 1.0, "up": "right", "down": "left"}))
			"side_g":
				var p := _pair(["ay"], func(ch: Dictionary) -> PackedFloat32Array: return _times(ch.ay, 1.0 / Telemetry.G))
				out.append(_lane("Cornering g", p[0], p[1], func(v: float) -> String:
					return "%.2f g %s" % [absf(v), "right" if v > 0.0 else "left"], {"both": true, "least": 1.0, "up": "right", "down": "left"}))
			"long_g":
				var p := _pair(["ax"], func(ch: Dictionary) -> PackedFloat32Array: return _times(ch.ax, 1.0 / Telemetry.G))
				out.append(_lane("Forward g", p[0], p[1], func(v: float) -> String: return "%+.2f g" % v,
					{"both": true, "least": 1.0, "up": "speeding up", "down": "slowing down"}))
			"revs":
				var p := _pair(["rpm"], func(ch: Dictionary) -> PackedFloat32Array: return ch.rpm)
				out.append(_lane("Motor revs", p[0], p[1], func(v: float) -> String: return "%d,%03d rpm" % [int(v) / 1000, int(v) % 1000] if v >= 1000.0 else "%.0f rpm" % v, {"least": 5000.0}))
			"balance":
				var p := _pair(["slip_f", "slip_r"], func(ch: Dictionary) -> PackedFloat32Array:
					var v: PackedFloat32Array = ch.slip_f.duplicate()
					for i in v.size():
						v[i] = clampf(rad_to_deg(absf(v[i]) - absf(ch.slip_r[i])), -30.0, 30.0)
					return v)
				out.append(_lane("Balance", p[0], p[1], func(v: float) -> String:
					return "%s %.1f°" % ["Understeer" if v > 0.0 else "Oversteer", absf(v)], {"both": true, "least": 5.0, "up": "front slides", "down": "back slides"}))
			"turning":
				var p := _pair(["yaw"], func(ch: Dictionary) -> PackedFloat32Array: return _times(ch.yaw, 180.0 / PI))
				out.append(_lane("Turning", p[0], p[1], func(v: float) -> String:
					return "%.0f°/s %s" % [absf(v), "right" if v > 0.0 else "left"], {"both": true, "least": 90.0, "up": "right", "down": "left"}))
			"suspension":
				for w in [["fl", "Front left"], ["fr", "Front right"], ["rl", "Back left"], ["rr", "Back right"]]:
					var p := _pair([w[0]], func(ch: Dictionary) -> PackedFloat32Array: return _times(ch[w[0]], 1000.0))
					out.append(_lane(w[1], p[0], p[1], func(v: float) -> String: return "%+.1f mm" % v,
						{"both": true, "least": 2.0, "share": 0.7, "up": "squashed", "down": "stretched"}))
	_plot.show_lanes(out, _corners if not _a.by_time else [], _a, keep)


## What each corner gained and lost, in words. Pressing one zooms in on it.
func _show_report() -> void:
	for c in _list.get_children():
		c.queue_free()
	if _b.is_empty():
		_side_title.text = "No lap to compare with" if _laps[_lap].timed else "Not a timed lap"
		_say("Pick one next to \"against\", below." if _laps[_lap].timed else "Pick a lap below, or play on to the next one, to see where time's gained and lost.")
		if not _laps[_lap].timed:
			return
	else:
		var gap: float = _laps[_lap].time - _other.time
		_side_title.text = "%.3f s %s than %s" % [absf(gap), "slower" if gap > 0.0 else "quicker", _other.name if str(_other.key).begins_with("shared ") else str(_other.name).get_slice(",", 0).replace("Lap", "lap").replace("Your", "your").replace("Another day", "your other lap")]
	for c in (Telemetry.report(_a, _b, _corners) if not _b.is_empty() else _corners.map(func(one) -> Dictionary: return {"corner": one, "lost": null, "why": []})):
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 16)
		var text := "T%d %s" % [c.corner.n, "right" if c.corner.right else "left"]
		if c.lost != null:
			text += "   %.2f s %s" % [absf(c.lost), "lost" if c.lost > 0.0 else "gained"] if absf(c.lost) >= 0.005 else "   level"
			b.add_theme_color_override("font_color", Plot.OTHER.lightened(0.35) if c.lost >= 0.02 else (Plot.LAP.lightened(0.35) if c.lost <= -0.02 else UiStyle.TEXT))
		if not c.why.is_empty():
			text += "\n" + ", ".join(c.why)
		b.text = text
		b.tooltip_text = "Go there, and zoom in on it"
		b.pressed.connect(func() -> void:
			_plot.show_part(c.corner.start, c.corner.end)
			_scrub(_plot.from))
		_list.add_child(b)


func _say(text: String) -> void:
	var l := _text(text, _list)
	l.add_theme_color_override("font_color", UiStyle.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

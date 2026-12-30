## A race event in a multiplayer room (heats, qualifying, finals): the host
## sets it up and runs it race by race; everyone else follows along. Also
## shows a saved event's results (Multiplayer → Results). A page of the in-app
## menu (desktop and VR). The rules are in online/race_event.gd.
extends VBoxContainer

## "back", "drive"
signal request(what: String, arg)

const RaceEvent = preload("res://scripts/online/race_event.gd")
const RoomConnection = preload("res://scripts/online/room_connection.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const ReadyPanel = preload("res://scripts/ready_panel.gd")
const HostPanel = preload("res://scripts/host_panel.gd")
const LEVELS := ["Easy", "Medium", "Hard"]
const DIM := Color(0.62, 0.64, 0.68)
const ACCENT := Color(1.0, 0.69, 0.4)
const STAGES := {"setup": "Setting up", "seeding": "Seeding run", "qualifying": "Qualifying",
	"break": "Comfort break", "finals": "Finals", "done": "Finished"}
## The set-up's tabs (the website's EventPanel.tsx has the same).
const TABS := [["Classes", "tool"], ["Qualifying", "stopwatch"], ["Finals", "trophy"], ["Breaks", "player-pause"], ["Heats", "users"]]

var race # OnlineRace while in a room
var saved = null # a stored event to show (results view), when not in a room

var _top: HBoxContainer # the header
var _sub: Label
var _room: Label # whose room it is, while in one
var _tabs: HBoxContainer # while setting up
var _tab := 0
var _content: VBoxContainer
var _foot: VBoxContainer # under the scrolling part: always in view
var _break_label: Label
var _next_label: Label
var _key := ""


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_top = UiStyle.header(self, "Race event", "flag", func() -> void: request.emit("back", null))
	_room = _label("", 30, ACCENT)
	_room.add_theme_font_override("font", UiStyle.FONT_BOLD)
	add_child(_room)
	_sub = _label("", 19, DIM)
	add_child(_sub)
	_tabs = UiStyle.tab_bar(self, TABS, show_tab)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	scroll.add_child(_content)
	_foot = VBoxContainer.new()
	_foot.add_theme_constant_override("separation", 10)
	add_child(_foot)
	refresh()


## Opens one of the set-up's tabs.
func show_tab(i: int) -> void:
	_tab = i
	_key = ""
	(_content.get_parent() as ScrollContainer).scroll_vertical = 0
	refresh()


func _process(_delta: float) -> void:
	if _next_label != null and is_instance_valid(_next_label) and race != null:
		var until = race.next_left()
		if until != null:
			_next_label.text = "Starts in %d:%02d" % [ceili(until) / 60, ceili(until) % 60] + (" · on hold" if race.next_held >= 0.0 else "")
	if _break_label != null and is_instance_valid(_break_label) and race != null and race.break_ends_at > 0.0:
		var left := maxf(0.0, (race.break_ends_at - RoomConnection.now_ms()) / 1000.0)
		_break_label.text = "Finals start in %d:%02d" % [int(left) / 60, int(left) % 60]


func _ev():
	if race != null:
		return race.event
	return saved


func _host() -> bool:
	return race != null and race.is_host()


# --- building blocks -----------------------------------------------------------------------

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


func _section(text: String) -> void:
	var l := _label(text.to_upper(), 16, ACCENT)
	_content.add_child(l)


## The settings can be changed (the host, before the event starts).
func _editable() -> bool:
	return _host() and _ev().stage == "setup"


## A whole-number setting: [−] value [+] for the host, just the value for
## everyone else.
func _stepper(box: VBoxContainer, caption: String, note: String, key: String, lo: int, hi: int, unit := "", step := 1, text := "") -> void:
	var value: int = _ev().config[key]
	var shown := text if text != "" else "%d%s" % [value, unit]
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	var v := _label(shown, 20)
	v.autowrap_mode = TextServer.AUTOWRAP_OFF
	v.custom_minimum_size = Vector2(96, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if _editable() else HORIZONTAL_ALIGNMENT_RIGHT
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if _editable():
		var less := _button("−", func() -> void: _set_config(key, maxi(lo, value - step)), r)
		less.disabled = value <= lo
		less.name = key + "_less"
		less.custom_minimum_size = Vector2(48, 0)
	r.add_child(v)
	if _editable():
		var more := _button("+", func() -> void: _set_config(key, mini(hi, value + step)), r)
		more.disabled = value >= hi
		more.name = key + "_more"
		more.custom_minimum_size = Vector2(48, 0)
	UiStyle.setting_row(box, caption, note, r)


## On/off (or two choices) setting.
func _choice(box: VBoxContainer, caption: String, note: String, key: String, options: Array, labels: Array) -> void:
	var at := options.find(_ev().config[key])
	if not _editable():
		var v := _label(labels[at], 20)
		v.autowrap_mode = TextServer.AUTOWRAP_OFF
		UiStyle.setting_row(box, caption, note, v)
		return
	var well := UiStyle.segmented(labels, func(i: int) -> void: _set_config(key, options[i]))
	UiStyle.segmented_select(well, at)
	for i in options.size():
		(well.get_meta("buttons")[i] as Button).name = "%s_%d" % [key, i]
	UiStyle.setting_row(box, caption, note, well)


func _set_config(key: String, value) -> void:
	var cfg: Dictionary = _ev().config.duplicate()
	cfg[key] = value
	race.set_event_config(cfg)


## What a class's name goes in front of ("" with only one class).
func _tagged(ev: Dictionary, cls: String, text: String) -> String:
	return RaceEvent.class_name_of(cls) + " · " + text if ev.config.classes.size() > 1 else text


## A row's worth of things that go on to another line when they don't fit.
func _flow(parent: Control) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 10)
	f.add_theme_constant_override("v_separation", 4)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(f)
	return f


## A button that's on or off.
func _tick(text: String, on: bool, able: bool, on_press: Callable, parent: Control, called: String) -> void:
	var b := _button(("✓ " if on else "") + text, on_press, parent)
	b.name = called
	b.disabled = not able
	b.add_theme_font_size_override("font_size", 18)
	if on:
		for state in ["font_color", "font_hover_color", "font_focus_color", "font_disabled_color"]:
			b.add_theme_color_override(state, ACCENT)


## The classes in the meeting, the host's rules for their cars, and who's in what.
func _classes(ev: Dictionary) -> void:
	var cfg: Dictionary = ev.config
	var all: Array = race.class_choices() if race != null else cfg.classes
	var c := UiStyle.group(_content, "Car classes", "tool")
	var picks := _flow(_padded(c, "Each has its own heats, table and finals. A driver can be in more than one."))
	for cls in all:
		var on: bool = cfg.classes.has(cls)
		if on or _editable():
			_tick(RaceEvent.class_name_of(cls), on, _editable() and not (on and cfg.classes.size() == 1), func() -> void:
				_set_config("classes", cfg.classes.filter(func(k) -> bool: return k != cls) if on else cfg.classes + [cls]), picks, "class_" + cls)
	var ruled: Array = cfg.classes.filter(func(k) -> bool: return k in RaceEvent.GEARED or k in RaceEvent.TYRED)
	if not ruled.is_empty():
		var r := UiStyle.group(_content, "Rules for the cars", "flag")
		for cls in ruled:
			if cls in RaceEvent.GEARED:
				_fdr_rule(r, cls)
			else:
				_tyre_rule(r, cls)
	if race == null:
		return
	var d := UiStyle.group(_content, "Who's in what", "users")
	var me: String = race.self_id
	var people: Array = ev.entries.filter(func(e) -> bool: return not e.has("ai"))
	people.sort_custom(func(a, b) -> bool: return a.id == me and b.id != me)
	for e in people:
		var f := HFlowContainer.new()
		f.add_theme_constant_override("h_separation", 6)
		f.alignment = FlowContainer.ALIGNMENT_END
		f.custom_minimum_size = Vector2(430, 0)
		f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for cls in cfg.classes:
			var on: bool = e.classes.has(cls)
			_tick(RaceEvent.class_name_of(cls), on, e.id == me or _host(), func() -> void:
				if e.id == me:
					race.event_enter(cls, not on)
				else:
					race.event_enter_for(e.id, cls, not on), f, "enter_%s_%s" % [e.id, cls])
		UiStyle.setting_row(d, str(e.name) + (" (you)" if e.id == me else ""), "", f)
	var mine = RaceEvent.entry(ev, me)
	if mine != null and mine.classes.size() > 1:
		var now: int = mine.classes.find(race.meeting_class())
		var well := UiStyle.segmented(mine.classes.map(func(k) -> String: return RaceEvent.class_name_of(k)), func(i: int) -> void: race.try_class(mine.classes[i]))
		UiStyle.segmented_select(well, now)
		UiStyle.setting_row(d, "Your car now", "To try, or set up, before the start. In the meeting it changes by itself for each race", well)
	for p in race.sorted_players():
		if _host() and not race._knows_meetings(p.id):
			_content.add_child(_label("%s can only watch: they need the latest version." % str(p.name), 16, DIM))


## A place in a group for something that isn't a setting row, with a line of words over it.
func _padded(box: VBoxContainer, words: String) -> VBoxContainer:
	var m := MarginContainer.new()
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 16)
	for side in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	box.add_child(m)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	m.add_child(col)
	col.add_child(_label(words, 16, DIM))
	return col


func _set_limit(cls: String, limit: Dictionary) -> void:
	var limits: Dictionary = _ev().config.limits.duplicate(true)
	limits[cls] = limit
	_set_config("limits", limits)


## The lowest FDR (final drive ratio) a class's cars may have.
func _fdr_rule(box: VBoxContainer, cls: String) -> void:
	var least: float = float(RaceEvent.limits_for(_ev(), cls).get("minFdr", RaceEvent.FDR_LEAST))
	var any: bool = least <= RaceEvent.FDR_LEAST
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	var v := _label("Any" if any else "%.1f" % least, 20)
	v.autowrap_mode = TextServer.AUTOWRAP_OFF
	v.custom_minimum_size = Vector2(56, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for by: float in [-0.5, -0.1, 0.0, 0.1, 0.5]:
		if by == 0.0:
			r.add_child(v)
		elif _editable():
			var to := clampf(least + by, RaceEvent.FDR_LEAST, RaceEvent.FDR_MOST)
			var b := _button(("+" if by > 0.0 else "−") + "%.1f" % absf(by), func() -> void: _set_limit(cls, {"minFdr": to}), r)
			b.name = "fdr_%s_%s%d" % [cls, "more" if by > 0.0 else "less", roundi(absf(by) * 10.0)]
			b.disabled = is_equal_approx(to, least)
			b.add_theme_font_size_override("font_size", 18)
	UiStyle.setting_row(box, RaceEvent.class_name_of(cls) + ": lowest FDR", "A car geared lower than this on its setup sheet races at this", r)


func _tyre_rule(box: VBoxContainer, cls: String) -> void:
	var now: String = RaceEvent.limits_for(_ev(), cls).get("tyres", "")
	var kinds := ["", "foam", "rubber"]
	var words := ["Any", "Foam only", "Rubber only"]
	var control: Control
	if _editable():
		control = UiStyle.segmented(words, func(i: int) -> void: _set_limit(cls, {"tyres": kinds[i]}))
		UiStyle.segmented_select(control, kinds.find(now))
		for i in kinds.size():
			(control.get_meta("buttons")[i] as Button).name = "tyres_%s_%d" % [cls, i]
	else:
		control = _label(words[kinds.find(now)], 20)
		control.autowrap_mode = TextServer.AUTOWRAP_OFF
	UiStyle.setting_row(box, RaceEvent.class_name_of(cls) + ": tyres", "Everyone in the class races on these", control)


## A computer driver, with its level on a button for the host: press for the next one.
func _computer(e: Dictionary, parent: Control) -> void:
	var at: int = RaceEvent.LEVELS.find(e.ai)
	var text := "%s · %s" % [e.name, LEVELS[at]]
	if _host() and race.can_set_level(e.id):
		var b := _button(text, func() -> void: race.event_level(e.id, RaceEvent.LEVELS[(at + 1) % 3]), parent)
		b.name = "level_" + str(e.id)
		b.add_theme_font_size_override("font_size", 17)
		b.tooltip_text = "Press to change how good this driver is"
	else:
		var l := _label(text, 17, DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		parent.add_child(l)


## The settings for the computer drivers.
func _computers(ev: Dictionary) -> void:
	var g := UiStyle.group(_content, "Computer drivers", "users")
	_choice(g, "Fill empty places", "Every heat is made up to %d. When someone joins, they take a computer driver's place" % ev.config.heatSize,
		"fill", [false, true], ["Off", "On"])
	var bots: Array = ev.entries.filter(func(e) -> bool: return e.has("ai"))
	if not ev.config.fill or bots.is_empty():
		return
	var same: bool = bots.all(func(e) -> bool: return e.ai == bots[0].ai)
	if _editable():
		var well := UiStyle.segmented(LEVELS, func(i: int) -> void: race.event_all_levels(RaceEvent.LEVELS[i]))
		UiStyle.segmented_select(well, RaceEvent.LEVELS.find(bots[0].ai) if same else -1)
		for i in 3:
			(well.get_meta("buttons")[i] as Button).name = "all_levels_%d" % i
		UiStyle.setting_row(g, "How good they all are", "Or press one of them in a heat below to change just that one", well)
	else:
		UiStyle.setting_row(g, "How good they are", "", _label(LEVELS[RaceEvent.LEVELS.find(bots[0].ai)] if same else "Mixed", 20))


func _names(ids: Array) -> String:
	return ", ".join(ids.map(func(id) -> String: return _name(id)))


func _name(id: String) -> String:
	return RaceEvent.entry_name(_ev(), id)


static func short_result(r) -> String:
	if not (r is Dictionary):
		return "—"
	var t := float(r.time)
	return "%d/%d:%05.2f" % [int(r.laps), int(t / 60.0), t - int(t / 60.0) * 60.0]


## A table: [[cells]] with the first row as the header.
func _table(rows: Array, highlight := "") -> void:
	var grid := GridContainer.new()
	grid.columns = rows[0].size()
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 4)
	for i in rows.size():
		for cell in rows[i]:
			var me: bool = i > 0 and highlight != "" and rows[i][1] == highlight
			var l := _label(str(cell), 17, DIM if i == 0 else (ACCENT if me else Color(0.92, 0.92, 0.92)))
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
			grid.add_child(l)
	_content.add_child(grid)


# --- the page ------------------------------------------------------------------------------

## Shows the current state (call when anything changes).
func refresh() -> void:
	if not is_node_ready():
		return
	var ev = _ev()
	_room.visible = race != null
	if race != null:
		_room.text = race.room_name()
	var key := JSON.stringify([ev, race.trying if race != null else "", race.phase if race != null else "", race.next_held >= 0.0 if race != null else false, _host(),
		race.players.values().map(func(p) -> Array: return [p.id, p.ready]) if race != null else [], race.waiting if race != null else false, race.class_choices() if race != null else [],
		[race.fuel, race.fuel_matters(), race.without_fuel()] if race != null else []])
	if key == _key:
		return
	_key = key
	# (everything's made afresh: a gamepad stays on the button it was on)
	var held := get_viewport().gui_get_focus_owner()
	var on: String = str(held.name) if held != null and (_content.is_ancestor_of(held) or _foot.is_ancestor_of(held)) else ""
	for box in [_content, _foot]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	_tabs.get_parent().visible = ev != null and ev.stage == "setup"
	_break_label = null
	_next_label = null
	if ev == null:
		UiStyle.set_title(_top, "Race event")
		if _host():
			_sub.text = "Run a race meeting in this room: heats, qualifying rounds and A to Z finals. Everyone in the room is entered; anyone who joins during setup is added, and you can put latecomers in any heat."
			_button("Set up a race event", func() -> void: race.create_event(), _row(_content)).custom_minimum_size = Vector2(300, 56)
		else:
			_sub.text = "No race event in this room. The host can set one up."
		return
	UiStyle.set_title(_top, "Race event" + (" · " + str(ev.trackName) if str(ev.get("trackName", "")) != "" else ""))
	_sub.text = STAGES.get(ev.stage, ev.stage) + "   ·   " + drivers_text(ev)
	if ev.stage == "setup":
		for i in TABS.size():
			(_tabs.get_meta("buttons")[i] as Button).set_pressed_no_signal(i == _tab)
		_setup(ev)
		var again: Node = find_child(on, true, false) if on != "" and not on.begins_with("@") else null
		if again is Button:
			again.grab_focus()
	else:
		_running(ev)


## "3 drivers and 5 computer drivers"
static func drivers_text(ev: Dictionary) -> String:
	var bots: int = ev.entries.filter(func(e) -> bool: return e.has("ai")).size()
	var people: int = ev.entries.size() - bots
	return "%d driver%s" % [people, "" if people == 1 else "s"] + (" and %d computer driver%s" % [bots, "" if bots == 1 else "s"] if bots > 0 else "")


func _setup(ev: Dictionary) -> void:
	var cfg: Dictionary = ev.config
	match _tab:
		0:
			_classes(ev)
		1:
			var q := UiStyle.group(_content, "Qualifying", "stopwatch")
			_stepper(q, "Rounds", "How many times each heat runs", "rounds", 1, 10)
			_stepper(q, "Heat length", "", "heatMinutes", 1, 30, " min")
			_stepper(q, "Drivers in a heat", "At most", "heatSize", 2, RaceEvent.MAX_HEAT)
			_choice(q, "Ranking", "Split: your best single run counts. Round by round: points for your place in each round",
				"ranking", ["split", "rounds"], ["Split (laps + time)", "Round by round"])
			if cfg.ranking == "rounds":
				_stepper(q, "Rounds that count", "Each driver's best ones", "countBest", 1, cfg.rounds)
			var s := UiStyle.group(_content, "Seeding", "list")
			_choice(s, "Seeding run", "A run in random heats comes first; its results set the qualifying heats", "seeding", [false, true], ["Off", "On"])
			if cfg.seeding:
				_stepper(s, "Seeding run length", "", "seedMinutes", 1, 10, " min")
		2:
			var f := UiStyle.group(_content, "Finals", "trophy")
			_stepper(f, "Drivers per final", "Finals run from the lowest letter up; the A final is last", "finalSize", 2, RaceEvent.MAX_HEAT)
			_stepper(f, "Final length", "", "finalMinutes", 1, 60, " min")
			_choice(f, "Bump-ups", "The first home in each final also race in the next one up", "bumpUps", [false, true], ["Off", "On"])
			if cfg.bumpUps:
				_stepper(f, "Drivers bumped up", "", "bumpCount", 1, cfg.finalSize - 1)
			var a := UiStyle.group(_content, "A final", "flag")
			_stepper(a, "Legs", "How many times the A final runs. Other finals are one leg", "aLegs", 1, 5)
			if cfg.aLegs > 1:
				_stepper(a, "Legs that count", "Each driver's best ones", "aCountBest", 1, cfg.aLegs)
		3:
			var b := UiStyle.group(_content, "Between races", "stopwatch")
			var gap: int = cfg.get("gapSeconds", 120)
			if cfg.has("gapSeconds"):
				_stepper(b, "Gap to next race", "Each race starts by itself this long after the last one ends. Its drivers can practise until 30 seconds before, when their cars are put in their starting places",
					"gapSeconds", 30, 600, "", 30, _clock(gap) + " min")
			if _host() and race.fuel_matters():
				var w := UiStyle.group(_content, "Refuelling", "flag")
				var pick := UiStyle.select(func(i: int) -> void:
					race.set_fuel(race.FUEL_OPTIONS[i])
					refresh(), 190)
				pick.name = "fuel"
				for n in race.FUEL_OPTIONS:
					pick.add_item("Off" if n == 0 else "%d minute tank" % n)
				pick.select(maxi(0, race.FUEL_OPTIONS.find(race.fuel)))
				UiStyle.setting_row(w, "1:5 cars' fuel", HostPanel.fuel_note(race) + " In every heat and final", pick)
			var k := UiStyle.group(_content, "Comfort break before the finals", "player-pause")
			_choice(k, "Finals start", "", "breakOn", [false, true], ["When the host says", "After a timed break"])
			if cfg.breakOn:
				_stepper(k, "Break length", "The host can still start them sooner", "breakMinutes", 1, 60, " min")
		4:
			_computers(ev)
			if cfg.seeding:
				for cls in cfg.classes:
					_section(_tagged(ev, cls, "Drivers"))
					var who := _flow(_content)
					for e in ev.entries:
						if e.classes.has(cls):
							_driver(ev, e.id, who)
				_content.add_child(_label("The seeding run sets the qualifying heats, so there's nothing to do here. Turn it off under Qualifying to set them yourself.", 16, DIM))
			else:
				_section("Qualifying heats")
				_heats(ev)
				if _host():
					_button("Random heats", func() -> void: race.event_allocate_random(), _row(_content)).name = "random"
	# Always in view, whichever tab is open.
	_foot.add_child(UiStyle.rule())
	_foot.add_child(_label(summary(cfg), 18, DIM))
	if _host():
		var r := _row(_foot)
		var start := UiStyle.primary(_button("Start the event", func() -> void: race.event_start(), r), "flag")
		start.custom_minimum_size = Vector2(240, 56)
		start.disabled = ev.entries.is_empty() or race.phase in ["countdown", "racing"]
		_button("Cancel event", func() -> void: race.end_event(), r)
	else:
		_foot.add_child(_label("Waiting for the host to start the event.", 18, ACCENT))


static func _clock(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60, seconds % 60]


## The whole set-up in a line (the website's setupSummary has the same words).
static func summary(cfg: Dictionary) -> String:
	var parts: Array = []
	if cfg.classes != [""]:
		parts.append(" + ".join(cfg.classes.map(func(c) -> String: return RaceEvent.class_name_of(c) + (" (%s)" % RaceEvent.limits_text(cfg.limits[c]) if cfg.limits.has(c) else ""))))
	if cfg.seeding:
		parts.append("%d min seeding run" % cfg.seedMinutes)
	parts.append("%d round%s of %d min" % [cfg.rounds, "" if cfg.rounds == 1 else "s", cfg.heatMinutes])
	if cfg.fill:
		parts.append("heats made up to %d with computer drivers" % cfg.heatSize)
	parts.append("%d min finals of up to %d" % [cfg.finalMinutes, cfg.finalSize] + (", %d bumped up" % cfg.bumpCount if cfg.bumpUps else ""))
	if cfg.aLegs > 1:
		parts.append("A final of %d legs" % cfg.aLegs)
	if cfg.has("gapSeconds"):
		parts.append("%s between races" % _clock(cfg.gapSeconds))
	if cfg.breakOn:
		parts.append("%d min break" % cfg.breakMinutes)
	# (a line breaks between the parts, not inside one)
	return "   ·   ".join(parts.map(func(p: String) -> String: return p.replace(" ", "\u00a0")))


## A driver's name; for a computer driver, with its level.
func _driver(ev: Dictionary, id: String, parent: Control) -> void:
	var e = RaceEvent.entry(ev, id)
	if e != null and e.has("ai"):
		_computer(e, parent)
		return
	var n := _label(_name(id), 18)
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(n)


## Heats with ◀ ▶ to move drivers (host, while the heats can change).
func _heats(ev: Dictionary) -> void:
	var edit := _host() and RaceEvent.can_edit_heats(ev)
	for h in ev.heats.size():
		var heat: Dictionary = ev.heats[h]
		var r := _row(_content)
		var cap := _label("Heat %d" % (h + 1) + ("\n" + RaceEvent.class_name_of(heat.cls) if ev.config.classes.size() > 1 else ""), 18, DIM)
		cap.custom_minimum_size = Vector2(110, 0)
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(cap)
		var drivers := _flow(r)
		var before: bool = h > 0 and ev.heats[h - 1].cls == heat.cls
		var after: bool = h + 1 < ev.heats.size() and ev.heats[h + 1].cls == heat.cls
		for id in heat.drivers:
			var chip := HBoxContainer.new()
			chip.add_theme_constant_override("separation", 2)
			drivers.add_child(chip)
			var person: bool = not RaceEvent.is_computer(ev, id)
			if edit and person and before:
				_button("◀", func() -> void: race.event_move(id, h - 1, h), chip)
			_driver(ev, id, chip)
			if edit and person:
				_button("▶", func() -> void: race.event_move(id, h + 1 if after else ev.heats.size(), h), chip)
	if edit:
		_content.add_child(_label("◀ ▶ move a driver to the heat before or after (past the last heat makes a new one). Up to %d a heat." % ev.config.heatSize, 16, DIM))


func _running(ev: Dictionary) -> void:
	var me: String = race.self_id if race != null else ""
	if race != null and ev.stage != "done":
		_late_drivers(ev, me, true)
	# What's next.
	var next = RaceEvent.next_race(ev)
	if race != null and ev.stage != "done":
		var busy: bool = race.phase in ["countdown", "racing"]
		if busy:
			_content.add_child(_label("On track: " + (race.race_title if race.race_title != "" else "a race"), 22, Color.WHITE))
			_button("Back to the car" if race.is_racing(me) else "Watch", func() -> void: request.emit("drive", null), _row(_content))
		elif ev.stage == "break":
			_content.add_child(_label("Comfort break. The finals are next.", 22, Color.WHITE))
			if race.break_ends_at > 0.0:
				_break_label = _label("", 20, ACCENT)
				_content.add_child(_break_label)
			if _host():
				_button("Start the finals now", func() -> void: race.event_start_finals(), _row(_content)).custom_minimum_size = Vector2(300, 56)
			else:
				_content.add_child(_label("Waiting for the host to start the finals.", 18, DIM))
		elif next != null:
			var mine: bool = next.drivers.has(me)
			_content.add_child(_label("Next: " + RaceEvent.race_title(next) + ("  (you're in it)" if mine else ""), 22, ACCENT if mine else Color.WHITE))
			var rule := RaceEvent.limits_text(RaceEvent.limits_for(ev, next.cls))
			_content.add_child(_label(_names(next.drivers) + "   ·   %d min" % next.minutes + ("   ·   " + rule if rule != "" else ""), 18, DIM))
			_next_label = _label("", 24, ACCENT)
			_content.add_child(_next_label)
			var r := _row(_content)
			UiStyle.primary(_button("Practise" if race.can_drive(me) else "Watch", func() -> void: request.emit("drive", null), r), "flag").custom_minimum_size = Vector2(180, 56)
			var holding: bool = race.next_held >= 0.0
			if _host() and not race.waiting:
				_button("Carry on" if holding else "Hold the countdown", func() -> void: race.event_hold(not holding), r)
				_button("Start in 30 seconds", func() -> void: race.event_skip(), r)
			if ev.config.has("gapSeconds"):
				_section("Drivers in this race")
				var who := ReadyPanel.new()
				who.race = race
				_content.add_child(who)
				who.refresh()
			var bots: Array = next.drivers.filter(func(id) -> bool: return RaceEvent.is_computer(ev, id))
			if not bots.is_empty():
				_section("Computer drivers in it" + (" (press one to change its level)" if _host() else ""))
				var chips := _flow(_content)
				for id in bots:
					_driver(ev, id, chips)
		if ev.stage == "qualifying" and RaceEvent.can_edit_heats(ev):
			_section("Qualifying heats" + (" (from the seeding run)" if ev.config.seeding else ""))
			_heats(ev)
	if race != null and ev.stage != "done":
		_late_drivers(ev, me, false)
	for cls in ev.config.classes:
		_results(ev, cls, me)
	if _host():
		var r := _row(_content)
		_button("End event" if ev.stage == "done" else "Abandon event", func() -> void: race.end_event(), r)


## The people in the room, for the host to put in any heat or final still to
## come. outside: those who aren't in the meeting (they came in late, or are back
## again); otherwise the ones who are, who may want to move.
func _late_drivers(ev: Dictionary, me: String, outside: bool) -> void:
	if not _host():
		if outside and RaceEvent.entry(ev, me) == null:
			_content.add_child(_label("You've come in during the meeting, so you're watching for now. The host can put you in a heat.", 18, ACCENT))
		return
	var people: Array = race.sorted_players().filter(func(p) -> bool: return (RaceEvent.entry(ev, p.id) == null) == outside)
	if people.is_empty():
		return
	var g := UiStyle.group(_content, "In the room, but not in the meeting" if outside else "Move a driver, or add a race", "users")
	for p in people:
		var places: Array = race.event_places(p.id)
		var there: Array = places.filter(func(x) -> bool: return x.in).map(func(x) -> String: return x.title)
		var free: Array = places.filter(func(x) -> bool: return not x.in and not x.full)
		var note: String = "Next in: " + ", ".join(there) if not there.is_empty() else ("They can still race: pick a heat" if outside and not free.is_empty() else "No more races as it stands")
		var pick: OptionButton = null
		if not race._knows_meetings(p.id):
			note = "Can only watch: they need the latest version"
		elif not free.is_empty():
			pick = UiStyle.select(func(i: int) -> void:
				if i > 0:
					var why: String = race.event_place(p.id, free[i - 1])
					if why != "":
						race.say(why)
						_key = ""
						refresh(), 260)
			pick.name = "place_" + str(p.id)
			pick.add_item("Put them in…" if there.is_empty() else "Move, or add…")
			for x in free:
				pick.add_item(x.title + (" · %d in it" % x.count if x.count > 0 else ""))
		UiStyle.setting_row(g, str(p.name) + (" (you)" if p.id == me else ""), note, pick)


## A class's results so far.
func _results(ev: Dictionary, cls: String, me: String) -> void:
	if ev.stage in ["done"]:
		_section(_tagged(ev, cls, "Overall"))
		var rows: Array = [["Pos", "Driver", "Final"]]
		for r in RaceEvent.overall(ev, cls):
			rows.append([str(r.position), r.name, r.letter])
		_table(rows, _name(me) if me != "" else "")
	var finals: Array = ev.finals.filter(func(f) -> bool: return f.cls == cls)
	if ev.stage in ["finals", "done"]:
		for f in finals:
			if ev.races.any(func(r) -> bool: return r.kind == "final" and r.cls == cls and r.letter == f.letter and r.results != null):
				_final_table(ev, cls, f.letter, me)
	if ev.stage in ["break", "finals", "done"] and not finals.is_empty():
		_section(_tagged(ev, cls, "Finals"))
		for f in finals:
			_content.add_child(_label("%s Final: %s" % [f.letter, _names(f.drivers)], 17))
	if ev.races.any(func(r) -> bool: return r.kind == "qual" and r.cls == cls and r.results != null):
		_qualifying_table(ev, cls, me)
	if ev.races.any(func(r) -> bool: return r.kind == "seed" and r.cls == cls and r.results != null):
		_section(_tagged(ev, cls, "Seeding run"))
		var rows: Array = [["Pos", "Driver", "Result"]]
		var pos := 1
		for id in RaceEvent.seeding_order(ev, cls):
			var res = null
			for race_ in ev.races:
				if race_.kind == "seed" and race_.cls == cls:
					for x in (race_.results if race_.results != null else []):
						if x.id == id:
							res = x
			rows.append([str(pos), _name(id), short_result(res)])
			pos += 1
		_table(rows, _name(me) if me != "" else "")


func _qualifying_table(ev: Dictionary, cls: String, me: String) -> void:
	var rounds_mode: bool = ev.config.ranking == "rounds"
	_section(_tagged(ev, cls, "Qualifying · ") + ("round by round, best %d of %d count" % [ev.config.countBest, ev.config.rounds] if rounds_mode else "split (best result)"))
	var head: Array = ["Pos", "Driver"]
	for i in ev.config.rounds:
		head.append("R%d" % (i + 1))
	head.append("Points" if rounds_mode else "Best")
	var rows: Array = [head]
	var pos := 1
	for row in RaceEvent.qualifying_table(ev, cls):
		var cells: Array = [str(pos), row.name]
		for i in row.results.size():
			var text := short_result(row.results[i])
			if rounds_mode and row.positions[i] > 0:
				text += " (%d)" % row.positions[i]
			cells.append(text)
		cells.append(str(row.points) if rounds_mode else short_result(row.best))
		rows.append(cells)
		pos += 1
	_table(rows, _name(me) if me != "" else "")


func _final_table(ev: Dictionary, cls: String, letter: String, me: String) -> void:
	var legs: int = ev.config.aLegs if letter == "A" else 1
	_section(_tagged(ev, cls, "%s Final" % letter) + (" · %d legs, best %d count" % [legs, ev.config.aCountBest] if legs > 1 else ""))
	var head: Array = ["Pos", "Driver"]
	if legs > 1:
		for i in legs:
			head.append("Leg %d" % (i + 1))
		head.append("Points")
	else:
		head.append("Result")
	var rows: Array = [head]
	var pos := 1
	for row in RaceEvent.final_table(ev, letter, cls):
		var cells: Array = [str(pos), row.name]
		if legs > 1:
			for i in legs:
				var res = row.results[i] if i < row.results.size() else null
				cells.append(short_result(res) + (" (%d)" % row.positions[i] if i < row.positions.size() and row.positions[i] > 0 else ""))
			cells.append(str(row.points))
		else:
			cells.append(short_result(row.results[0] if not row.results.is_empty() else null))
		rows.append(cells)
		pos += 1
	_table(rows, _name(me) if me != "" else "")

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
const DIM := Color(0.62, 0.64, 0.68)
const ACCENT := Color(1.0, 0.69, 0.4)
const STAGES := {"setup": "Setting up", "seeding": "Seeding run", "qualifying": "Qualifying",
	"break": "Comfort break", "finals": "Finals", "done": "Finished"}
## The set-up's tabs (the website's EventPanel.tsx has the same).
const TABS := [["Qualifying", "stopwatch"], ["Finals", "trophy"], ["Breaks", "player-pause"], ["Heats", "users"]]

var race # OnlineRace while in a room
var saved = null # a stored event to show (results view), when not in a room

var _top: HBoxContainer # the header
var _sub: Label
var _room: Label # the room code, while in a live room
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
		_room.text = "Room %s   ·   give your drivers this code" % race.connection.code if _host() else "Room %s" % race.connection.code
	var key := JSON.stringify([ev, race.phase if race != null else "", race.next_held >= 0.0 if race != null else false, _host(),
		race.players.values().map(func(p) -> Array: return [p.id, p.ready]) if race != null else [], race.waiting if race != null else false])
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
			_sub.text = "Run a race meeting in this room: heats, qualifying rounds and A to Z finals. Everyone in the room is entered; anyone who joins during setup is added."
			_button("Set up a race event", func() -> void: race.create_event(), _row(_content)).custom_minimum_size = Vector2(300, 56)
		else:
			_sub.text = "No race event in this room. The host can set one up."
		return
	UiStyle.set_title(_top, "Race event" + (" · " + str(ev.trackName) if str(ev.get("trackName", "")) != "" else ""))
	_sub.text = STAGES.get(ev.stage, ev.stage) + "   ·   %d driver%s" % [ev.entries.size(), "" if ev.entries.size() == 1 else "s"]
	if ev.stage == "setup":
		for i in TABS.size():
			(_tabs.get_meta("buttons")[i] as Button).set_pressed_no_signal(i == _tab)
		_setup(ev)
		var again: Node = find_child(on, true, false) if on != "" and not on.begins_with("@") else null
		if again is Button:
			again.grab_focus()
	else:
		_running(ev)


func _setup(ev: Dictionary) -> void:
	var cfg: Dictionary = ev.config
	match _tab:
		0:
			var q := UiStyle.group(_content, "Qualifying", "stopwatch")
			_stepper(q, "Rounds", "How many times each heat runs", "rounds", 1, 10)
			_stepper(q, "Heat length", "", "heatMinutes", 1, 30, " min")
			_choice(q, "Ranking", "Split: your best single run counts. Round by round: points for your place in each round",
				"ranking", ["split", "rounds"], ["Split (laps + time)", "Round by round"])
			if cfg.ranking == "rounds":
				_stepper(q, "Rounds that count", "Each driver's best ones", "countBest", 1, cfg.rounds)
			var s := UiStyle.group(_content, "Seeding", "list")
			_choice(s, "Seeding run", "A run in random heats comes first; its results set the qualifying heats", "seeding", [false, true], ["Off", "On"])
			if cfg.seeding:
				_stepper(s, "Seeding run length", "", "seedMinutes", 1, 10, " min")
		1:
			var f := UiStyle.group(_content, "Finals", "trophy")
			_stepper(f, "Drivers per final", "Finals run from the lowest letter up; the A final is last", "finalSize", 2, 6)
			_stepper(f, "Final length", "", "finalMinutes", 1, 30, " min")
			_choice(f, "Bump-ups", "The first home in each final also race in the next one up", "bumpUps", [false, true], ["Off", "On"])
			if cfg.bumpUps:
				_stepper(f, "Drivers bumped up", "", "bumpCount", 1, cfg.finalSize - 1)
			var a := UiStyle.group(_content, "A final", "flag")
			_stepper(a, "Legs", "How many times the A final runs. Other finals are one leg", "aLegs", 1, 5)
			if cfg.aLegs > 1:
				_stepper(a, "Legs that count", "Each driver's best ones", "aCountBest", 1, cfg.aLegs)
		2:
			var b := UiStyle.group(_content, "Between races", "stopwatch")
			var gap: int = cfg.get("gapSeconds", 120)
			if cfg.has("gapSeconds"):
				_stepper(b, "Gap to next race", "Each race starts by itself this long after the last one ends. Its drivers can practise until 30 seconds before, when their cars are put in their starting places",
					"gapSeconds", 30, 600, "", 30, _clock(gap) + " min")
			var k := UiStyle.group(_content, "Comfort break before the finals", "player-pause")
			_choice(k, "Finals start", "", "breakOn", [false, true], ["When the host says", "After a timed break"])
			if cfg.breakOn:
				_stepper(k, "Break length", "The host can still start them sooner", "breakMinutes", 1, 60, " min")
		3:
			if cfg.seeding:
				_section("Drivers")
				_content.add_child(_label(_names(ev.entries.map(func(e) -> String: return e.id)), 19))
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
	if cfg.seeding:
		parts.append("%d min seeding run" % cfg.seedMinutes)
	parts.append("%d round%s of %d min" % [cfg.rounds, "" if cfg.rounds == 1 else "s", cfg.heatMinutes])
	parts.append("%d min finals of up to %d" % [cfg.finalMinutes, cfg.finalSize] + (", %d bumped up" % cfg.bumpCount if cfg.bumpUps else ""))
	if cfg.aLegs > 1:
		parts.append("A final of %d legs" % cfg.aLegs)
	if cfg.has("gapSeconds"):
		parts.append("%s between races" % _clock(cfg.gapSeconds))
	if cfg.breakOn:
		parts.append("%d min break" % cfg.breakMinutes)
	# (a line breaks between the parts, not inside one)
	return "   ·   ".join(parts.map(func(p: String) -> String: return p.replace(" ", "\u00a0")))


## Heats with ◀ ▶ to move drivers (host, while the heats can change).
func _heats(ev: Dictionary) -> void:
	var edit := _host() and RaceEvent.can_edit_heats(ev)
	for h in ev.heats.size():
		var r := _row(_content)
		var cap := _label("Heat %d" % (h + 1), 18, DIM)
		cap.custom_minimum_size = Vector2(90, 0)
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(cap)
		var drivers := HFlowContainer.new() # (on to another line when they don't fit)
		drivers.add_theme_constant_override("h_separation", 10)
		drivers.add_theme_constant_override("v_separation", 4)
		drivers.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(drivers)
		for id in ev.heats[h]:
			var chip := HBoxContainer.new()
			chip.add_theme_constant_override("separation", 2)
			drivers.add_child(chip)
			if edit and h > 0:
				_button("◀", func() -> void: race.event_move(id, h - 1), chip)
			var n := _label(_name(id), 18)
			n.autowrap_mode = TextServer.AUTOWRAP_OFF
			n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			chip.add_child(n)
			if edit:
				_button("▶", func() -> void: race.event_move(id, h + 1), chip)
	if edit:
		_content.add_child(_label("◀ ▶ move a driver to the heat before or after (past the last heat makes a new one). Up to 6 a heat.", 16, DIM))


func _running(ev: Dictionary) -> void:
	var me: String = race.self_id if race != null else ""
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
			_content.add_child(_label(_names(next.drivers) + "   ·   %d min" % next.minutes, 18, DIM))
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
		if ev.stage == "qualifying" and RaceEvent.can_edit_heats(ev):
			_section("Qualifying heats (from the seeding run)")
			_heats(ev)
	# Results so far.
	if ev.stage in ["done"]:
		_section("Overall")
		var rows: Array = [["Pos", "Driver", "Final"]]
		for r in RaceEvent.overall(ev):
			rows.append([str(r.position), r.name, r.letter])
		_table(rows, _name(me) if me != "" else "")
	if ev.stage in ["finals", "done"]:
		for f in ev.finals:
			if not ev.races.any(func(r) -> bool: return r.kind == "final" and r.letter == f.letter and r.results != null):
				continue
			_final_table(ev, f.letter, me)
	if ev.stage in ["break", "finals", "done"]:
		_section("Finals")
		for f in ev.finals:
			_content.add_child(_label("%s Final: %s" % [f.letter, _names(f.drivers)], 17))
	if ev.races.any(func(r) -> bool: return r.kind == "qual" and r.results != null):
		_qualifying_table(ev, me)
	if ev.races.any(func(r) -> bool: return r.kind == "seed" and r.results != null):
		_section("Seeding run")
		var rows: Array = [["Pos", "Driver", "Result"]]
		var pos := 1
		for id in RaceEvent.seeding_order(ev):
			var res = null
			for race_ in ev.races:
				if race_.kind == "seed":
					for x in (race_.results if race_.results != null else []):
						if x.id == id:
							res = x
			rows.append([str(pos), _name(id), short_result(res)])
			pos += 1
		_table(rows, _name(me) if me != "" else "")
	if _host():
		var r := _row(_content)
		_button("End event" if ev.stage == "done" else "Abandon event", func() -> void: race.end_event(), r)


func _qualifying_table(ev: Dictionary, me: String) -> void:
	var rounds_mode: bool = ev.config.ranking == "rounds"
	_section("Qualifying · " + ("round by round, best %d of %d count" % [ev.config.countBest, ev.config.rounds] if rounds_mode else "split (best result)"))
	var head: Array = ["Pos", "Driver"]
	for i in ev.config.rounds:
		head.append("R%d" % (i + 1))
	head.append("Points" if rounds_mode else "Best")
	var rows: Array = [head]
	var pos := 1
	for row in RaceEvent.qualifying_table(ev):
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


func _final_table(ev: Dictionary, letter: String, me: String) -> void:
	var legs: int = ev.config.aLegs if letter == "A" else 1
	_section("%s Final" % letter + (" · %d legs, best %d count" % [legs, ev.config.aCountBest] if legs > 1 else ""))
	var head: Array = ["Pos", "Driver"]
	if legs > 1:
		for i in legs:
			head.append("Leg %d" % (i + 1))
		head.append("Points")
	else:
		head.append("Result")
	var rows: Array = [head]
	var pos := 1
	for row in RaceEvent.final_table(ev, letter):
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

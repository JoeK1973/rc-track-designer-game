## What the host of an ordinary room can do (not a race meeting: that has its
## own page): start a timed practice or a race, over laps or minutes, choose
## the grid, and stop, restart or finish a race (the website:
## components/drive/HostPanel.tsx).
extends VBoxContainer

const UiStyle = preload("res://scripts/ui_style.gd")
const DIM := Color(0.62, 0.64, 0.68)
## What the grid can be in the order of: [the room's name for it, shown].
const GRIDS := [["room", "Room order"], ["practice", "Practice times"], ["result", "Last result"],
	["reversed", "Last result, reversed"], ["random", "Random"]]

## The host wants to pick another track.
signal change_track

var race # OnlineRace
var racing := true # the next thing is a race (or a practice)
var _key := ""


func _init() -> void:
	add_theme_constant_override("separation", 8)


func _row() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	add_child(r)
	return r


func _label(text: String, parent: Control, size := 18, color := DIM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(l)
	return l


func _button(called: String, text: String, on_press: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.name = called
	b.text = text
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _gap(parent: Control) -> void:
	var g := Control.new()
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(g)


func _segmented(called: String, labels: Array, at: int, on_pick: Callable, parent: Control) -> void:
	var well := UiStyle.segmented(labels, on_pick)
	UiStyle.segmented_select(well, at)
	for i in labels.size():
		(well.get_meta("buttons")[i] as Button).name = "%s_%d" % [called, i]
	parent.add_child(well)


## [−] value [+] through a list of choices.
func _stepper(called: String, options: Array, value: int, unit: String, on_pick: Callable, parent: Control) -> void:
	var i := maxi(0, options.find(value))
	_button(called + "_less", "−", func() -> void: on_pick.call(options[i - 1]), parent).disabled = i == 0
	var v := _label("%d %s" % [value, unit], parent, 20, Color(0.92, 0.92, 0.92))
	v.custom_minimum_size = Vector2(84, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(called + "_more", "+", func() -> void: on_pick.call(options[i + 1]), parent).disabled = i == options.size() - 1


## Shows the current state (call when anything changes).
func refresh() -> void:
	visible = race != null and race.is_host() and race.event == null
	if not visible:
		return
	var key := JSON.stringify([race.phase, race.waiting, race.laps, race.race_minutes, race.grid_by, race.practice_minutes, race.practice_on(), racing, race.track.get("name", ""), race.cant_change_track(),
		race.fuel, race.fuel_matters(), race.without_fuel()])
	if key == _key:
		return
	_key = key
	# (everything's made afresh: a gamepad stays on the button it was on)
	var held := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var on: String = str(held.name) if held != null and is_ancestor_of(held) else ""
	for c in get_children():
		remove_child(c)
		c.queue_free()
	match race.phase:
		"countdown", "racing":
			_during()
		"results":
			_after()
		_:
			_before()
	var again: Node = find_child(on, true, false) if on != "" and not on.begins_with("@") else null
	if again is Button and not again.disabled:
		again.grab_focus()


func _before() -> void:
	var top := _row()
	_label("Next", top)
	_segmented("next", ["Practice", "Race"], 1 if racing else 0, func(i: int) -> void:
		racing = i == 1
		refresh(), top)
	if racing:
		_segmented("length", ["Laps", "Time"], 1 if race.race_minutes > 0 else 0, func(i: int) -> void: race.set_race_minutes(5 if i == 1 else 0), top)
		if race.race_minutes > 0:
			_stepper("minutes", race.MINUTE_OPTIONS, race.race_minutes, "min", race.set_race_minutes, top)
		else:
			_stepper("laps", race.LAP_OPTIONS, race.laps, "laps", race.set_laps, top)
		var second := _row()
		_label("Grid", second)
		var pick := UiStyle.select(func(i: int) -> void: race.set_grid(GRIDS[i][0]), 250)
		pick.name = "grid"
		for g in GRIDS:
			pick.add_item(g[1])
		pick.select(GRIDS.map(func(g) -> String: return g[0]).find(race.grid_by))
		second.add_child(pick)
		_gap(second)
		_start(second)
		_fuel_row()
		_track_row()
		return
	_stepper("practice", race.PRACTICE_OPTIONS, race.practice_minutes, "min", race.set_practice_minutes, top)
	var under := _row()
	var note := _label("" if race.practice_on() else "Everyone goes to the start, and the best laps are listed.", under, 17)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start(under)
	_fuel_row()
	_track_row()


## Refuelling: for the 1:5 cars, where there are pits.
func _fuel_row() -> void:
	if not race.fuel_matters():
		return
	var r := _row()
	_label("Refuelling", r)
	var pick := UiStyle.select(func(i: int) -> void: race.set_fuel(race.FUEL_OPTIONS[i]), 190)
	pick.name = "fuel"
	for n in race.FUEL_OPTIONS:
		pick.add_item("Off" if n == 0 else "%d minute tank" % n)
	pick.select(maxi(0, race.FUEL_OPTIONS.find(race.fuel)))
	r.add_child(pick)
	var note := _label(fuel_note(race), r, 17)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL


static func fuel_note(of) -> String:
	if of.fuel == 0:
		return "Nobody needs to stop."
	var old: Array = of.without_fuel()
	if not old.is_empty():
		return "Off for now: %s need%s the latest version of the game." % [" and ".join(old) if old.size() < 3 else "%d drivers" % old.size(), "s" if old.size() == 1 else ""]
	return "Each driver stops in the pit box with their car's number."


## Where the room is, and the way to somewhere else.
func _track_row() -> void:
	var r := _row()
	var why: String = race.cant_change_track()
	_label("Track", r)
	var called := str(race.track.get("name", "")).strip_edges()
	var l := _label(why if why != "" else (called if called != "" else "an unnamed track"), r, 17 if why != "" else 20, DIM if why != "" else Color(0.92, 0.92, 0.92))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if why != "":
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		l.clip_text = true
	var b := _button("change_track", "Change track…", func() -> void: change_track.emit(), r)
	b.disabled = why != ""
	b.tooltip_text = "Everyone in the room moves with you"


func _start(row: HBoxContainer) -> void:
	if race.practice_on():
		_button("end_practice", "End practice", func() -> void: race.end_practice(), row)
	if racing and race.waiting:
		_button("start", "Don't start yet", func() -> void: race.stop_waiting(), row).custom_minimum_size = Vector2(190, 48)
		return
	var b := _button("start", "Start race" if racing else ("Start again" if race.practice_on() else "Start practice"),
		func() -> void: race.ask_to_start() if racing else race.start_practice(), row)
	UiStyle.primary(b, "flag" if racing else "stopwatch").custom_minimum_size = Vector2(190, 48)


func _during() -> void:
	var r := _row()
	_button("restart", "Restart the race", func() -> void: race.restart_race(), r)
	if race.phase == "racing":
		_button("finish_now", "Finish it now", func() -> void: race.finish_now(), r).tooltip_text = "The result is the order they're in"
	_button("stop", "Stop it, no result", func() -> void: race.back_to_lobby(), r)


func _after() -> void:
	_track_row()
	var r := _row()
	_button("lobby", "Back to the lobby", func() -> void: race.back_to_lobby(), r)
	_gap(r)
	UiStyle.primary(_button("again", "Race again", func() -> void: race.race_again(), r), "flag").custom_minimum_size = Vector2(190, 48)

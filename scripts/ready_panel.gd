## Who's ready for the next race, with the button to say you are; the host can
## go without whoever isn't, or take them out of the room. Shown in the lobby
## and between an event's races (the website: components/drive/ReadyPanel.tsx).
## During and after a timed practice it has the best laps too, fastest first.
extends VBoxContainer

const UiStyle = preload("res://scripts/ui_style.gd")
const DIM := Color(0.62, 0.64, 0.68)
const GOOD := Color(0.5, 0.86, 0.6)
const WAITING := Color(1.0, 0.7, 0.48)

var race # OnlineRace
var _key := ""


func _init() -> void:
	add_theme_constant_override("separation", 6)


func _label(text: String, size: int, color: Color, parent: Control) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(l)
	return l


func _button(text: String, on_press: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _row() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	add_child(r)
	return r


func _state(p: Dictionary) -> String:
	if race.is_loading(p):
		return "loading the track…"
	if p.out:
		return "sitting this one out"
	if p.ready is bool:
		return "✓ ready" if p.ready else "not ready"
	return "can't say (older version)"


## Shows the current state (call when anything changes).
func refresh() -> void:
	if race == null:
		return
	var host: bool = race.is_host()
	# In the lobby the drivers left out are listed too: they can still change their mind.
	var due: Array = race.due_drivers()
	var shown: Array = race.sorted_players()
	if race.event != null:
		shown = shown.filter(func(p) -> bool: return due.has(p.id))
	var times := {}
	if race.practice != null:
		for row in race.practice.rows:
			times[row.id] = row
		shown = race.practice.rows.map(func(x) -> String: return x.id).filter(func(id) -> bool: return race.players.has(id)).map(func(id) -> Dictionary: return race.players[id]) \
			+ shown.filter(func(p) -> bool: return not times.has(p.id))
	var key := JSON.stringify([shown.map(func(p) -> Array: return [p.id, p.name, p.ready, p.out, race.is_loading(p)]), race.waiting, host, race.asks_ready(), race.practice != null, times])
	if key == _key:
		return
	_key = key
	for c in get_children():
		c.queue_free()
	for p in shown:
		var r := _row()
		var tags := ("  (host)" if p.id == race.connection.host_id else "") + ("  (you)" if p.id == race.self_id else "")
		var who := _label(str(p.name) + tags, 20, Color.WHITE if p.id == race.self_id else Color(0.92, 0.92, 0.92), r)
		who.custom_minimum_size = Vector2(170 if race.practice != null else 260, 34)
		who.clip_text = true
		who.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if race.practice != null:
			var row = times.get(p.id)
			_label("%.3f" % row.best if row != null else "no time", 20, UiStyle.ACCENT_TEXT if row != null else DIM, r).custom_minimum_size = Vector2(80, 0)
			_label("%d lap%s" % [row.laps, "" if row.laps == 1 else "s"] if row != null else "", 17, DIM, r).custom_minimum_size = Vector2(70, 0)
		if shown.size() > 1 or race.event != null:
			var waiting: bool = p.ready is bool and not p.ready
			_label(_state(p), 19, DIM if p.out or p.ready == null else (WAITING if waiting else GOOD), r).custom_minimum_size = Vector2(110 if race.practice != null and p.ready != null and not p.out else 170, 0)
			if host and waiting and not p.out and race.waiting:
				_button("Race without " + ("me" if p.id == race.self_id else "them"), func() -> void: race.leave_out(p.id), r)
		if host and p.id != race.self_id:
			_button("Remove", func() -> void: race.remove_player(p.id), r).tooltip_text = "Takes them out of the room"
	var missing: Array = race.not_ready()
	if race.waiting and not missing.is_empty():
		var l := _label("On hold: %s %s ready. " % [", ".join(missing.map(func(p) -> String: return str(p.name))), "isn't" if missing.size() == 1 else "aren't"]
			+ ("The race starts by itself when everyone is. Or race without them (they stay and watch), or remove them from the room." if host
			else "The race starts when everyone is, or when the host goes ahead without them."), 18, WAITING, self)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if host and missing.size() > 1:
			_button("Race without all of them", func() -> void: race.leave_out_not_ready(), _row())
	if race.asks_ready():
		var me: bool = race.self_ready()
		var b := _button("✓ You're ready (undo)" if me else "I'm ready", func() -> void: race.set_ready(not me), _row())
		b.custom_minimum_size = Vector2(240, 50)
		if not me:
			UiStyle.primary(b)

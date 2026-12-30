## Lap times: every session driven since the game started, with its laps, to
## look through and save as spreadsheet files. A page of the in-app menu.
extends VBoxContainer

signal request(what: String, arg) # "back"

const LapLog = preload("res://scripts/lap_log.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const Sectors = preload("res://scripts/sectors.gd")

var log_: LapLog
var _at := -1 # the session shown
var _count := 0
var _title: Label
var _sub: Label
var _text: RichTextLabel
var _status: Label
var _older: Button
var _newer: Button
var _save: Button
var _save_all: Button
var _open: Button


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	UiStyle.header(self, "Lap times", "stopwatch", func() -> void: request.emit("back", null))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 0)
	row.add_child(names)
	_title = Label.new()
	_title.add_theme_font_override("font", UiStyle.FONT_BOLD)
	_title.add_theme_font_size_override("font_size", 28)
	_title.add_theme_color_override("font_color", Color.WHITE)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title.clip_text = true
	names.add_child(_title)
	_sub = Label.new()
	_sub.add_theme_font_size_override("font_size", 18)
	_sub.add_theme_color_override("font_color", UiStyle.DIM)
	names.add_child(_sub)
	_older = _button("Older", func() -> void: _show(_at - 1), row)
	_newer = _button("Newer", func() -> void: _show(_at + 1), row)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("normal_font_size", 20)
	_text.add_theme_font_size_override("bold_font_size", 21)
	add_child(_text)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 16)
	_status.add_theme_color_override("font_color", UiStyle.ACCENT_TEXT)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	add_child(foot)
	_save = _button("Save this session", func() -> void: _write([log_.sessions[_at]]), foot)
	_save.icon = UiStyle.icon("device-floppy")
	_save_all = _button("Save all sessions", func() -> void: _write(log_.sessions), foot)
	_open = _button("Open folder", func() -> void: OS.shell_open(LapLog.folder()), foot)


func _button(text: String, on_press: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _write(list: Array) -> void:
	var path := LapLog.save(list)
	_status.text = "Saved in Documents: %s" % path if path != "" else "Couldn't save the file in %s" % LapLog.folder()
	_open.visible = DirAccess.dir_exists_absolute(LapLog.folder())


## On opening: the latest session.
func refresh() -> void:
	_status.text = ""
	_open.visible = DirAccess.dir_exists_absolute(LapLog.folder())
	_show(log_.sessions.size() - 1)


func _process(_delta: float) -> void:
	# (a race carries on online while this is open)
	if is_visible_in_tree() and _at >= 0 and _at < log_.sessions.size() and log_.sessions[_at].laps.size() != _count:
		_show(_at)


func _show(i: int) -> void:
	var n := log_.sessions.size()
	_at = clampi(i, 0, n - 1) if n > 0 else -1
	_older.disabled = _at <= 0
	_newer.disabled = _at >= n - 1
	for b: Button in [_save, _save_all]:
		b.disabled = n == 0
	_save_all.visible = n > 1
	if _at < 0:
		_title.text = "No laps yet"
		_sub.text = "Every lap you drive is listed here, until you close the game"
		_text.text = ""
		return
	var s: Dictionary = log_.sessions[_at]
	_count = s.laps.size()
	var sum := LapLog.summary(s)
	_title.text = "%s · %s" % [s.track, s.what]
	_sub.text = "%s · %s · session %d of %d" % [s.when, s.speed_class, _at + 1, n]
	var t := "[b]%d lap%s[/b]" % [sum.laps, "" if sum.laps == 1 else "s"]
	if sum.best != null:
		t += "     [b]Best[/b]  %.3f     [b]Average[/b]  %.3f" % [sum.best, sum.average]
	var parts = LapLog.sectors(s)
	if parts != null and parts.ideal != null:
		t += "     [b]Ideal[/b]  %.3f" % parts.ideal
	t += "\n\n"
	if not s.result.is_empty():
		t += "[table=5]"
		for head in ["Pos   ", "Driver      ", "Laps   ", "Time      ", "Best lap"]:
			t += "[cell][b]%s[/b][/cell]" % head
		for k in s.result.size():
			var r: Dictionary = s.result[k]
			var c := "ffb066" if r.you else "e8e8ea"
			for v in [str(k + 1), str(r.name).replace("[", "[lb]") + "   ", str(r.laps), "%.2f" % r.time if r.time > 0.0 else "--", "%.3f" % r.best if r.best > 0.0 else "--"]:
				t += "[cell][color=#%s]%s[/color][/cell]" % [c, v]
		t += "[/table]\n\n"
	t += "[table=%d]" % (3 if parts == null else 6)
	if parts != null:
		for head in ["", "Time", "S1", "S2", "S3", ""]:
			t += "[cell][b]%s[/b][/cell]" % head
	for k in s.laps.size():
		var lap: Dictionary = s.laps[k]
		var mark := "[color=#ffb066]best[/color]" if lap.counted and lap.time == sum.best else ("" if lap.counted else "[color=#a0a4aa]cut, not counted[/color]")
		t += "[cell]Lap %d      [/cell][cell]%.3f      [/cell]" % [k + 1, lap.time]
		if parts != null: # (the quickest of each in purple)
			for part in Sectors.COUNT:
				var time = lap.sectors[part] if part < lap.sectors.size() else null
				var fastest: bool = time != null and lap.counted and time == parts.best[part]
				t += "[cell][color=#%s]%s      [/color][/cell]" % [Sectors.COLOURS.purple.to_html(false) if fastest else "c4c7cc", "%.3f" % time if time != null else "--"]
		t += "[cell]%s[/cell]" % mark
	_text.text = t + "[/table]"

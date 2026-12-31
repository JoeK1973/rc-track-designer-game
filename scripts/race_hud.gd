## The driving display on the monitor (VR has its own): laps and lap times top
## left, the clock top centre and the race positions top right. The website's
## RaceHud.tsx shows the same in the website's own style.
extends Control

const UiStyle = preload("res://scripts/ui_style.gd")
const Sectors = preload("res://scripts/sectors.gd")

const PANEL := Color(0.055, 0.062, 0.08, 0.82)
const BAD := Color(1.0, 0.5, 0.42)
const MAX_ROWS := 10
## The window height (px) it's drawn at its own size for.
const HEIGHT := 900.0
const SMALL := 0.85

## Window px kept clear at each side (triple screens: the side screens).
var side := 0.0
## Window px kept clear at the top right (the FPS counter).
var right_drop := 0.0
## Drawn smaller, by SMALL (Options → Graphics → Text size).
var small := false
## The sector times top right, above the race positions, instead of under the lap times.
var sectors_right := false

var _laps_panel: PanelContainer
var _laps: Label
var _total: Label
var _times := {}
var _speed: Label
var _fuel: VBoxContainer
var _fuel_name: Label # "Fuel", or "Battery" for an electric car
var _fuel_text: Label
var _fuel_back: ColorRect
var _fuel_bar: ColorRect
var _class: Label
var _sectors_panel: PanelContainer
var _sectors: Array = [] # each one's {bar, name, time, gap}
var _split: Label
var _ideal: Label
var _flash_panel: PanelContainer # the split, as it happens
var _flash_name: Label
var _flash: Label
var _clock_panel: PanelContainer
var _what: Label
var _time: Label
var _note: Label
var _prompt_panel: PanelContainer
var _prompt: Label
var _camera_panel: PanelContainer
var _camera: Label
var _places_panel: PanelContainer
var _places_head: Label
var _laps_head: Label
var _rows: Array = []
var _numbers := FontVariation.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	# Figures of one width, so the clock doesn't shake.
	_numbers.base_font = UiStyle.FONT_BOLD
	_numbers.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	_build_laps()
	_build_sectors()
	_build_clock()
	_build_places()


func _panel() -> Array:
	var p := PanelContainer.new()
	var style := UiStyle.card_style(14, PANEL)
	style.content_margin_top = 9
	style.content_margin_bottom = 11
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(col)
	return [p, col]


func _label(parent: Control, text: String, px: int, colour := UiStyle.TEXT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font if font != null else _numbers)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", colour)
	parent.add_child(l)
	return l


func _build_laps() -> void:
	var made := _panel()
	_laps_panel = made[0]
	_laps_panel.custom_minimum_size.x = 216
	var col: VBoxContainer = made[1]
	_label(col, "LAPS", 17, UiStyle.ACCENT_TEXT, UiStyle.FONT_BOLD)
	col.add_child(UiStyle.rule())
	var big := HBoxContainer.new()
	big.add_theme_constant_override("separation", 4)
	col.add_child(big)
	_laps = _label(big, "0", 56, Color.WHITE)
	_total = _label(big, "", 30, UiStyle.DIM)
	_total.size_flags_vertical = SIZE_SHRINK_END
	for l: Label in [_laps, _total]:
		l.add_theme_constant_override("line_spacing", 0)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", -2)
	col.add_child(grid)
	for key in ["Lap", "Last", "Best"]:
		_label(grid, key, 20, UiStyle.DIM, UiStyle.FONT_SEMIBOLD)
		var v := _label(grid, "", 22)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_times[key] = v
	var foot := HBoxContainer.new()
	col.add_child(foot)
	_speed = _label(foot, "", 22)
	_speed.size_flags_horizontal = SIZE_EXPAND_FILL
	_class = _label(foot, "", 18, UiStyle.DIM, UiStyle.FONT_SEMIBOLD)
	_fuel = VBoxContainer.new()
	_fuel.add_theme_constant_override("separation", 4)
	col.add_child(_fuel)
	_fuel.add_child(UiStyle.rule())
	var row := HBoxContainer.new()
	_fuel.add_child(row)
	_fuel_name = _label(row, "Fuel", 20, UiStyle.DIM, UiStyle.FONT_SEMIBOLD)
	_fuel_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_fuel_text = _label(row, "", 20)
	_fuel_back = ColorRect.new()
	_fuel_back.color = Color(1, 1, 1, 0.12)
	_fuel_back.custom_minimum_size.y = 8
	_fuel_back.mouse_filter = MOUSE_FILTER_IGNORE
	_fuel.add_child(_fuel_back)
	_fuel_bar = ColorRect.new()
	_fuel_bar.mouse_filter = MOUSE_FILTER_IGNORE
	_fuel_back.add_child(_fuel_bar)
	_fuel_bar.set_anchors_preset(PRESET_FULL_RECT)
	_fuel.visible = false


func _build_sectors() -> void:
	var made := _panel()
	_sectors_panel = made[0]
	_sectors_panel.custom_minimum_size.x = 216
	var col: VBoxContainer = made[1]
	_label(col, "SECTORS", 17, UiStyle.ACCENT_TEXT, UiStyle.FONT_BOLD)
	col.add_child(UiStyle.rule())
	for k in Sectors.COUNT:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		col.add_child(row)
		var bar := ColorRect.new()
		bar.custom_minimum_size = Vector2(6, 22)
		bar.size_flags_vertical = SIZE_SHRINK_CENTER
		bar.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(bar)
		var name := _label(row, "S%d" % (k + 1), 20, UiStyle.DIM, UiStyle.FONT_SEMIBOLD)
		var time := _label(row, "", 22)
		time.size_flags_horizontal = SIZE_EXPAND_FILL
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var gap := _label(row, "", 18, UiStyle.DIM)
		gap.custom_minimum_size.x = 62
		gap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_sectors.append({"row": row, "bar": bar, "name": name, "time": time, "gap": gap})
	col.add_child(UiStyle.rule())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("v_separation", -2)
	col.add_child(grid)
	var made_values := []
	for key in ["Split", "Ideal"]:
		_label(grid, key, 20, UiStyle.DIM, UiStyle.FONT_SEMIBOLD)
		var v := _label(grid, "", 22)
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		made_values.append(v)
	_split = made_values[0]
	_ideal = made_values[1]
	made = _panel()
	_flash_panel = made[0]
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	made[1].add_child(line)
	_flash_name = _label(line, "", 24, UiStyle.DIM, UiStyle.FONT_BOLD)
	_flash_name.size_flags_vertical = SIZE_SHRINK_CENTER
	_flash = _label(line, "", 38)


## fuel: Fuel.state(), or null for a car that isn't using any; battery: Battery.state(), the same.
func _show_fuel(fuel, battery) -> void:
	var f = fuel if fuel != null else battery
	_fuel.visible = f != null
	if f == null:
		return
	_fuel_name.text = "Fuel" if fuel != null else "Battery"
	_fuel_text.text = fuel_text(f) if fuel != null else battery_text(f)
	_fuel_text.add_theme_color_override("font_color", BAD if f.low else UiStyle.TEXT)
	_fuel_bar.color = BAD if f.low else (Color(0.95, 0.7, 0.2) if f.part <= 0.25 else Color(0.5, 0.86, 0.6))
	_fuel_bar.anchor_right = f.part


## "8.06 V · 245 mAh": its volts now, and what's been used.
static func battery_text(b: Dictionary) -> String:
	return "%.2f V · %d mAh" % [b.volts, floori(b.used)]


## "12 min · 24 laps", or in seconds at the end.
static func fuel_text(f: Dictionary) -> String:
	if f.out:
		return "Empty"
	var out := "%d min" % floori(f.time / 60.0) if f.time >= 120.0 else "%d s" % floori(f.time)
	return out + (" · %d lap%s" % [floori(f.laps), "" if floori(f.laps) == 1 else "s"] if f.laps >= 0.0 else "")


## s: Sectors.state(), or null to hide them.
func _show_sectors(s) -> void:
	_sectors_panel.visible = s != null
	_flash_panel.visible = s != null and s.flash
	if s == null:
		return
	for k in _sectors.size():
		var r: Dictionary = _sectors[k]
		var t = s.rows[k]
		var colour: Color = Sectors.COLOURS[t.kind] if t != null else Color(1, 1, 1, 0.12)
		r.bar.color = colour
		r.time.text = "%.3f" % t.time if t != null else "--.---"
		r.time.add_theme_color_override("font_color", colour if t != null else UiStyle.DIM)
		r.gap.text = Sectors.gap_text(t.gap) if t != null else ""
		r.row.modulate.a = 0.45 if t != null and t.old else 1.0
	_ideal.text = _lap_text(s.ideal)
	_split.text = Sectors.gap_text(s.split.gap) if s.split != null else "--.---"
	_split.add_theme_color_override("font_color", _gap_colour(s.split.gap) if s.split != null else UiStyle.DIM)
	if s.flash:
		_flash_name.text = "S%d" % s.split.sector if s.split.sector < Sectors.COUNT else "LAP"
		_flash_name.add_theme_color_override("font_color", Sectors.COLOURS[s.split.kind])
		_flash.text = Sectors.gap_text(s.split.gap)
		_flash.add_theme_color_override("font_color", _gap_colour(s.split.gap))


static func _gap_colour(gap: float) -> Color:
	return Sectors.COLOURS.green if gap < 0.0 else Sectors.COLOURS.yellow


static func _lap_text(seconds) -> String:
	if seconds == null:
		return "--.---"
	var minutes := floori(seconds / 60.0)
	return "%d:%06.3f" % [minutes, seconds - minutes * 60.0] if minutes > 0 else "%.3f" % seconds


func _build_clock() -> void:
	var made := _panel()
	_clock_panel = made[0]
	_clock_panel.custom_minimum_size.x = 220
	var col: VBoxContainer = made[1]
	col.add_theme_constant_override("separation", -4)
	_what = _label(col, "", 18, UiStyle.ACCENT_TEXT, UiStyle.FONT_BOLD)
	_time = _label(col, "", 58, Color.WHITE)
	_note = _label(col, "", 19, UiStyle.DIM, UiStyle.FONT_SEMIBOLD)
	for l: Label in [_what, _time, _note]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Under it: something to do or wait for, and the camera in use.
	made = _panel()
	_prompt_panel = made[0]
	_prompt = _label(made[1], "", 20, Color(1.0, 0.82, 0.68), UiStyle.FONT_SEMIBOLD)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made = _panel()
	_camera_panel = made[0]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	made[1].add_child(row)
	_label(row, "CAMERA", 16, UiStyle.ACCENT_TEXT, UiStyle.FONT_BOLD).size_flags_vertical = SIZE_SHRINK_CENTER
	_camera = _label(row, "", 21, Color.WHITE, UiStyle.FONT_SEMIBOLD)


func _build_places() -> void:
	var made := _panel()
	_places_panel = made[0]
	_places_panel.custom_minimum_size.x = 270
	var col: VBoxContainer = made[1]
	col.add_theme_constant_override("separation", 2)
	var head := HBoxContainer.new()
	col.add_child(head)
	_places_head = _label(head, "POSITIONS", 17, UiStyle.ACCENT_TEXT, UiStyle.FONT_BOLD)
	_places_head.size_flags_horizontal = SIZE_EXPAND_FILL
	_laps_head = _label(head, "LAPS", 15, UiStyle.DIM, UiStyle.FONT_BOLD)
	col.add_child(UiStyle.rule())
	for i in MAX_ROWS:
		var p := PanelContainer.new()
		col.add_child(p)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		p.add_child(row)
		var pos := _label(row, "", 23, Color.WHITE)
		pos.custom_minimum_size.x = 22
		pos.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var car := _label(row, "", 17, UiStyle.TEXT)
		car.custom_minimum_size.x = 26
		car.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		car.size_flags_vertical = SIZE_SHRINK_CENTER
		var chip := UiStyle._box(Color(1, 1, 1, 0.1), 5, Color(0, 0, 0, 0))
		car.add_theme_stylebox_override("normal", chip)
		var names := VBoxContainer.new()
		names.add_theme_constant_override("separation", -2)
		names.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(names)
		var who := _label(names, "", 21, UiStyle.TEXT, UiStyle.FONT_SEMIBOLD)
		who.size_flags_horizontal = SIZE_EXPAND_FILL
		who.clip_text = true
		who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var about := _label(names, "", 15, UiStyle.DIM, UiStyle.FONT_SEMIBOLD)
		about.visible = false
		var flag := TextureRect.new()
		flag.texture = UiStyle.icon("flag")
		flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		flag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		flag.custom_minimum_size = Vector2(18, 18)
		flag.modulate = UiStyle.ACCENT_TEXT
		row.add_child(flag)
		var laps := _label(row, "", 22)
		laps.custom_minimum_size.x = 24
		laps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_rows.append({"panel": p, "pos": pos, "car": car, "name": who, "about": about, "flag": flag, "laps": laps})


## s: {what, time (text, "" for none), note, driving (false: just watching),
##  laps, total (null: not over laps), lap, last, best (texts), valid, timing
##  (false: the track has no start line), speed, speed_class,
##  places: [{car, name, laps, finished, you, about (a few words under the name, or none)}] in race order (places_by: what
##  their last column is, if not laps);
##  and if there are any: ready: [{name, ready (null: can't say), you}], the
##  next race's drivers, shown instead; prompt, under the clock; camera, the
##  one in use while watching; sectors, Sectors.state(); fuel, Fuel.state(); battery, Battery.state()}
func show_state(s: Dictionary) -> void:
	_laps_panel.visible = s.driving
	_show_sectors(s.get("sectors") if s.driving else null)
	_show_fuel(s.get("fuel"), s.get("battery"))
	_laps.text = str(s.laps) if s.timing else "–"
	_total.text = "/ %d" % s.total if s.total != null else ""
	_times.Lap.text = s.lap + ("" if s.valid else "  cut")
	_times.Lap.add_theme_color_override("font_color", UiStyle.TEXT if s.valid else BAD)
	_times.Last.text = s.last
	_times.Best.text = s.best
	_speed.text = "%.0f km/h" % s.speed
	_class.text = str(s.speed_class).replace(" (23cc Petrol)", "").replace("Club Racer (17.5T)", "Club Racer") # (or there isn't room beside the speed)
	_what.text = str(s.what).to_upper()
	_time.text = s.time
	_time.visible = s.time != ""
	_note.text = s.note
	_note.visible = s.note != ""
	_prompt.text = s.get("prompt", "")
	_prompt_panel.visible = _prompt.text != ""
	_camera.text = s.get("camera", "")
	_camera_panel.visible = _camera.text != ""
	var ready: Array = s.get("ready", [])
	var places: Array = s.places if ready.is_empty() else ready.map(func(d) -> Dictionary:
		return {"car": "", "name": d.name, "laps": "✓ ready" if d.ready == true else ("–" if d.ready == null else "not yet"), "finished": false, "you": d.you})
	_places_head.text = "POSITIONS" if ready.is_empty() else "READY TO RACE"
	_laps_head.visible = ready.is_empty()
	_laps_head.text = s.get("places_by", "LAPS")
	_places_panel.visible = not places.is_empty()
	# Too many to fit: the leaders, and you at the bottom if you're further back.
	var you := -1
	for i in places.size():
		if places[i].you:
			you = i
	for k in MAX_ROWS:
		var r: Dictionary = _rows[k]
		r.panel.visible = k < places.size()
		if k >= places.size():
			continue
		var i: int = you if k == MAX_ROWS - 1 and you > k else k
		var p: Dictionary = places[i]
		r.pos.text = str(i + 1)
		r.pos.visible = ready.is_empty()
		r.car.text = str(p.car)
		r.car.visible = ready.is_empty()
		r.laps.add_theme_color_override("font_color", UiStyle.TEXT if ready.is_empty() else (Color(1.0, 0.7, 0.48) if ready[i].ready == false else Color(0.5, 0.86, 0.6)))
		r.name.text = p.name
		r.about.text = p.get("about", "")
		r.about.visible = r.about.text != ""
		r.flag.visible = p.finished
		r.laps.text = str(p.laps)
		r.name.add_theme_color_override("font_color", Color.WHITE if p.you else UiStyle.TEXT)
		if r.get("you") != p.you:
			r.you = p.you
			var back := UiStyle._box(Color(UiStyle.ACCENT, 0.22) if p.you else Color(0, 0, 0, 0), 6, Color(UiStyle.ACCENT, 0.75) if p.you else Color(0, 0, 0, 0))
			back.content_margin_left = 4
			back.content_margin_right = 8
			r.panel.add_theme_stylebox_override("panel", back)
	_place()


## Window px from the top to just below the clock.
func below_clock() -> float:
	var lowest := _clock_panel
	for p: PanelContainer in [_prompt_panel, _camera_panel, _flash_panel]:
		if p.visible:
			lowest = p
	return (lowest.position.y + lowest.size.y) * scale.y


func _place() -> void:
	var window := get_viewport_rect().size
	var each := window.x - side * 2.0
	var k := clampf(minf(window.y / HEIGHT, each / 1100.0), 0.6, 2.5) * (SMALL if small else 1.0)
	scale = Vector2(k, k)
	position = Vector2(side, 0)
	size = Vector2(each, window.y) / k
	for p: PanelContainer in [_laps_panel, _sectors_panel, _clock_panel, _prompt_panel, _camera_panel, _flash_panel, _places_panel]:
		p.size = p.get_combined_minimum_size()
	_laps_panel.position = Vector2(14, 14)
	_clock_panel.position = Vector2((size.x - _clock_panel.size.x) / 2.0, 14)
	var y := _clock_panel.position.y + _clock_panel.size.y + 8.0
	for p: PanelContainer in [_prompt_panel, _camera_panel, _flash_panel]:
		if p.visible:
			p.position = Vector2((size.x - p.size.x) / 2.0, y)
			y += p.size.y + 8.0
	var right := 14 + right_drop / k
	if sectors_right:
		_sectors_panel.position = Vector2(size.x - _sectors_panel.size.x - 14, right)
		if _sectors_panel.visible:
			right += _sectors_panel.size.y + 8.0
	else:
		_sectors_panel.position = Vector2(14, 14 + _laps_panel.size.y + 8.0)
	_places_panel.position = Vector2(size.x - _places_panel.size.x - 14, right)

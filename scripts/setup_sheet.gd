## The setup sheet: port of components/drive/SetupSheet.tsx as a page of the
## in-app menu (desktop overlay and VR panel). Field ranges, help text and the
## handling advice come from data/setup_fields.json, generated from the web
## sim's carSetup.ts by tools/export_setup_fields.mjs.
##
## Every value has − / + (or ◀ / ▶ for choices) buttons (no typing needed in VR); changes apply to the
## car straight away. Each class (Beginner, Novice, Club Racer, Modified, Frontie, MTC) has its own
## setup, and the sheet is only ever for the class selected; the front-wheel drive
## ones have no rear diff and can't have a spool (their rules), so it isn't asked.
## Named setups are kept in user://saved_setups.json and,
## when signed in, in your account (Firestore setups/{uid}: one document with
## the whole list, written only when you save or delete one). Their "car" says
## which class they're for; those without (saved before that) are offered for
## them all, until saved for one. Names are used once each, whichever the class: accounts and older versions tell
## setups apart by them.
extends VBoxContainer

const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const RaceEvent = preload("res://scripts/online/race_event.gd")

signal changed(setup: Dictionary)
signal done
signal share # what's on the sheet
signal others # see the ones other players have shared

const DATA_PATH := "res://data/setup_fields.json"
const SAVED_PATH := "user://saved_setups.json"
## Settings shown as whole numbers, as the gears are: the punch, and each car's brakes and shocks.
const SetupDiagram = preload("res://scripts/setup_diagram.gd")
const WHOLE := ["punch", "brakeStrength", "dragBrake", "rearBrake", "rearDrag", "classicBrake", "classicDrag", "lmpRearBrake", "lmpRearDrag", "discBrake", "brakeBias", "steeringExpo", "throttleExpo", "pistonHoles", "shockOil", "oilFront", "oilRear"]
const CHANGED := Color(1.0, 0.68, 0.3)
const NORMAL := Color(0.92, 0.92, 0.92)
const DIM := Color(0.62, 0.64, 0.68)

var data: Dictionary
var cls := "club"
var setups := CarSetup.baselines()
var _behind := false # the setups have changed since they were last shown
var setup: Dictionary: # the one shown
	get:
		return setups[cls]
var saved: Array = []
var limits := {}: # class -> the race meeting's rules for it (race_event.gd), while we're in one
	set(value):
		limits = value
		if is_node_ready():
			_refresh_hint()
var client # FirebaseClient, set by the menu
var _synced_uid := ""

var _values := {} # "key|axle" -> Label
var _rows := {} # key -> row Control
var _all_rows := [] # [field, row]: two cars can have a setting of the same name
var _heads := [] # [its title and headings, its fields] for each section
var _class: Label
var _name: LineEdit
var _load: MenuButton
var _delete: Button
var _hint: Label
var _sharing := [] # the buttons for it
var _info: RichTextLabel
var _diagram: SetupDiagram # the 1:5 cars'
var _help_button: Button
var _rollout: Label # the 1:12 cars', worked out from their gears and rear tyres
var _own_rollouts := {} # and the formula cars': class -> Label
var _ratios := {} # the same cars' final drive ratios, but the F1 Modern's, which is a setting's row
var _last := {} # {field, axle, dir}
var _selected := {} # {field, axle}
var _show_help := false
var _message := ""
var _message_until := 0


func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	saved = _load_saved()
	add_theme_constant_override("separation", 8)

	var top := UiStyle.header(self, "Setup Sheet", "tool")
	_class = UiStyle.label("", 22, UiStyle.ACCENT_TEXT)
	top.add_child(_class)
	UiStyle.primary(UiStyle.button("Done", func() -> void: done.emit(), top)).size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var tools := UiStyle.row(self)
	_name = LineEdit.new()
	_name.max_length = 60
	_name.placeholder_text = "Setup Name"
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_changed.connect(func(t: String) -> void:
		setup.name = t
		changed.emit(setup)
		_refresh_tools())
	tools.add_child(_name)
	UiStyle.button("Save", _save_current, tools).icon = UiStyle.icon("device-floppy")
	_load = MenuButton.new()
	_load.text = "Load…"
	_load.flat = false
	_load.get_popup().id_pressed.connect(_load_index)
	tools.add_child(_load)
	_delete = UiStyle.button("Delete", _delete_current, tools)
	UiStyle.button("Baseline", func() -> void:
		_apply(CarSetup.baseline(cls))
		_last = {}
		_flash("Back to the baseline setup"), tools)

	_hint = UiStyle.label("", 17, DIM)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART # (on one line it pushed the sheet wider than the menu)
	_hint.max_lines_visible = 2
	_hint.custom_minimum_size = Vector2(0, 48)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var under := UiStyle.row(self)
	under.add_child(_hint)
	for each: Array in [["Share…", share.emit, "Let other players use this setup"], ["Shared Setups…", others.emit, "The ones other players have shared"]]:
		var b := UiStyle.button(each[0], each[1], under)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.tooltip_text = each[2]
		_sharing.append(b)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	add_child(body)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.75
	body.add_child(scroll)
	var table := VBoxContainer.new()
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_theme_constant_override("separation", 4)
	scroll.add_child(table)
	for section in data.sections:
		_build_section(table, section)

	var aside := VBoxContainer.new()
	aside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(aside)
	_diagram = SetupDiagram.new()
	aside.add_child(_diagram)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = false
	_info.scroll_active = true
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_info.add_theme_font_size_override("normal_font_size", 17)
	_info.add_theme_font_size_override("bold_font_size", 18)
	aside.add_child(_info)
	_help_button = UiStyle.button("Handling Help", func() -> void:
		_show_help = not _show_help
		_refresh_info(), aside)
	show_class(cls)


func _process(_delta: float) -> void:
	if _message != "" and Time.get_ticks_msec() > _message_until:
		_message = ""
		_refresh_hint()


# --- Layout helpers ---------------------------------------------------------------

func _build_section(table: VBoxContainer, section: Dictionary) -> void:
	var title := UiStyle.section(section.title, 20)
	title.add_theme_color_override("font_color", UiStyle.ACCENT_TEXT)
	table.add_child(title)
	var heads := [title]
	_heads.append([heads, section.fields])
	var has_axle := false
	for f in section.fields:
		has_axle = has_axle or bool(f.get("axle", false))
	if has_axle:
		var head := UiStyle.row(table)
		heads.append(head)
		var blank := Control.new()
		blank.custom_minimum_size = Vector2(150, 0)
		blank.size_flags_horizontal = Control.SIZE_EXPAND_FILL # (as the labels under it)
		head.add_child(blank)
		for t in ["Front", "Rear"]:
			var l := UiStyle.label(t, 16, DIM)
			l.custom_minimum_size = Vector2(150, 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			head.add_child(l)
	for f in section.fields:
		var row := UiStyle.row(table)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		var text: String = f.label + ("  " + f.unit if f.has("unit") else "")
		var l := UiStyle.label(text, 17)
		l.custom_minimum_size = Vector2(150, 0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL # (on one line, if the panel's wide enough)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(l)
		if f.get("worked", false): # (only shown: other settings make it)
			_values["%s|%s" % [f.key, CarSetup.parts(f)[0]]] = _figure(row)
		elif f.get("axle", false):
			_stepper(row, f, "front")
			_stepper(row, f, "rear")
		else:
			_stepper(row, f, CarSetup.parts(f)[0])
		row.mouse_entered.connect(func() -> void:
			_selected = {"field": f, "axle": _selected.get("axle", "front") if f.get("axle", false) else ""}
			_refresh_info())
		_rows[f.key] = row
		_all_rows.append([f, row, l])
		if f.key == "ratio" and f.get("pan", false):
			_own_rollouts.f1 = _build_rollout(table, "The pinion and the spur gear set it, on 62 mm rear tyres.")
		elif f.key == "lmpSpur":
			_ratios.lmp12 = _build_ratio(table)
			_rollout = _build_rollout(table, "The pinion, the spur gear and the rear tyres set it.")
		elif f.key == "pinion" and f.get("classic", false):
			_ratios.classic = _build_ratio(table)
			_own_rollouts.classic = _build_rollout(table, "The pinion sets it, on 55 mm rear tyres.")


func _build_ratio(table: VBoxContainer) -> Label:
	return _build_shown(table, "Final Drive Ratio", "How many times the motor turns for each turn of the back wheels: the spur gear's teeth over the pinion's.")


## How far a car with no belts goes for each turn of its motor. It's only shown: its gears and rear tyres set it.
func _build_rollout(table: VBoxContainer, why: String) -> Label:
	return _build_shown(table, "Rollout  mm", "How far the car goes for each turn of the motor. " + why)


## A row that's only shown.
func _build_shown(table: VBoxContainer, title: String, tip: String) -> Label:
	var row := UiStyle.row(table)
	row.tooltip_text = tip
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var l := UiStyle.label(title, 17)
	l.custom_minimum_size = Vector2(150, 0)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	return _figure(row)


## A figure that's only shown, where a setting has its buttons.
func _figure(row: HBoxContainer) -> Label:
	var l := UiStyle.label("", 17)
	l.custom_minimum_size = Vector2(308, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(l)
	return l


func _stepper(row: HBoxContainer, f: Dictionary, axle: String) -> void:
	var box := HBoxContainer.new()
	box.custom_minimum_size = Vector2(150 if f.get("axle", false) else 308, 0) # (one for both ends spans both)
	box.add_theme_constant_override("separation", 2)
	row.add_child(box)
	var minus := Button.new()
	minus.text = "◀" if f.has("options") else "−"
	minus.custom_minimum_size = Vector2(36, 0)
	_steps(minus, f, axle, -1)
	box.add_child(minus)
	var value := UiStyle.label("", 17)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.clip_text = true
	box.add_child(value)
	var plus := Button.new()
	plus.text = "▶" if f.has("options") else "+"
	plus.custom_minimum_size = Vector2(36, 0)
	_steps(plus, f, axle, 1)
	box.add_child(plus)
	_values["%s|%s" % [f.key, axle]] = value


## A − or + button: a step a press, and where there are a lot of them, more while it's held.
func _steps(b: Button, f: Dictionary, axle: String, dir: int) -> void:
	if f.has("options") or not f.has("max") or (float(f.max) - float(f.min)) / float(f.get("step", 1.0)) < 39.0:
		b.pressed.connect(func() -> void: _step(f, axle, dir))
		return
	var held := {"press": 0}
	b.button_down.connect(func() -> void:
		held.press += 1
		var press: int = held.press
		_step(f, axle, dir)
		await get_tree().create_timer(0.4).timeout
		while is_instance_valid(b) and b.is_inside_tree() and b.button_pressed and held.press == press:
			_step(f, axle, dir)
			await get_tree().create_timer(0.07).timeout)


# --- Values -----------------------------------------------------------------------

func _read(s: Dictionary, f: Dictionary, axle: String):
	return s[axle][f.key] if axle != "" else s[f.key]


static func _same(a, b) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return is_equal_approx(float(a), float(b))
	return str(a) == str(b)


static func _decimals(step: float) -> int:
	var t := String.num(step, 6)
	return t.length() - t.find(".") - 1 if t.contains(".") else 0


func _format(f: Dictionary, v) -> String:
	f = _own(f)
	if f.get("worked", false):
		return "%.2f" % float(v)
	if not f.has("options") and (f.get("unit", "") in ["T", "teeth"] or f.key in WHOLE): # (there's no half a tooth)
		return str(roundi(float(v)))
	if f.has("options"):
		for o in f.options:
			if _same(o.value, v):
				return str(o.label)
		return str(v)
	if f.key == "trackWidth": # (kept as the touring car's: the MTC is this much narrower, the F1 car wider)
		v = float(v) - float(CarSetup.CARS[CarPhysics.car_of(cls)].narrower)
	return String.num(float(v), _decimals(float(f.get("step", 1.0))))


## Position of a value in the field's options/range, for "up"/"down" wording.
func _rank(f: Dictionary, v) -> float:
	if f.has("options"):
		match f.key:
			"shockPosition":
				return 2.0 if v == "upright" else (1.0 if v == "middle" else 0.0)
			"frontAxle":
				return 1.0 if v == "spool" else 0.0
			"frontTyre", "rearTyre", "frontFoam", "rearFoam":
				return 2.0 if v == "soft" else (1.0 if v == "medium" else 0.0)
			"shoreFront": # (the control tyre's among the others, not before them)
				return CarSetup.hardness(CarSetup.rubber_of(cls), float(v))
			"diffRear": # (the grease among the oils)
				return CarSetup.big_lock(float(v))
		for i in f.options.size():
			if _same(f.options[i].value, v):
				return float(i)
		return 0.0
	return float(v)


## A setting as this class's car has it.
func _own(f: Dictionary) -> Dictionary:
	return CarSetup.field_for(f, cls)


func _step(f: Dictionary, axle: String, delta: int) -> void:
	f = _own(f)
	if f.get("fixed", false): # (only shown: its rules leave no choice)
		return
	var current = _read(setup, f, axle)
	var next
	if f.has("options"):
		var i := 0
		for j in f.options.size():
			if _same(f.options[j].value, current):
				i = j
		next = f.options[clampi(i + delta, 0, f.options.size() - 1)].value
	else:
		var step := float(f.get("step", 1.0))
		var v := clampf(float(current) + delta * step, float(f.get("min", -INF)), float(f.get("max", INF)))
		next = float(String.num(v, _decimals(step)))
	if _same(next, current):
		return
	if f.key in ["gearPinion", "gearSpur"]:
		var makes := CarSetup.geared(next if f.key == "gearPinion" else setup.gearPinion, next if f.key == "gearSpur" else setup.gearSpur, cls)
		if makes < CarSetup.least_fdr(cls) - CarSetup.FDR_CLOSE or makes > CarSetup.FDRS[1] + CarSetup.FDR_CLOSE:
			_flash("Those gears would make it %.2f: the final drive ratio can be from %.1f to 9" % [makes, CarSetup.least_fdr(cls)])
			return
	_last = {"field": f, "axle": axle, "dir": "up" if _rank(f, next) > _rank(f, current) else "down"}
	_selected = {"field": f, "axle": axle}
	var s := setup.duplicate(true)
	if axle != "":
		s[axle][f.key] = next
	else:
		s[f.key] = next
	if f.key in ["gearPinion", "gearSpur"]:
		s.fdr = CarSetup.geared(s.gearPinion, s.gearSpur, cls)
	elif f.key in ["panPinion", "panSpur"]:
		s.pan.ratio = float(s.pan.panSpur) / float(s.pan.panPinion)
	_apply(s)


func _apply(s: Dictionary) -> void:
	setups[cls] = CarSetup.for_class(s, cls)
	_show()
	changed.emit(setup)


## Every class's setup (called when the menu opens).
func set_setups(all: Dictionary) -> void:
	for c: String in CarSetup.CLASSES:
		setups[c] = CarSetup.for_class(all[c], c)
	_behind = not is_visible_in_tree()
	if not _behind:
		_show()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _behind and is_visible_in_tree():
		_show()


## The class selected: the sheet is for that one.
func show_class(c: String) -> void:
	if c != cls:
		_last = {}
		_selected = {}
	cls = c if CarSetup.CLASSES.has(c) else "club"
	_show()


## Whether this class's car has this setting, as it's set now (the front-wheel drive
## ones: no rear diff or spool; only the MTC and Modified have a choice of motor; the formula cars, the 1:5 ones and the 1:12 ones: their own
## settings and the few they share). Keep the same as hasField on the website.
func _has(f: Dictionary, which := cls) -> bool:
	if f.get("fourWheel", false) and which in CarSetup.FRONT_DRIVE:
		return false
	if which in CarSetup.PAN:
		return (f.get(CarSetup.PAN[which], false) and not f.key in CarSetup.TWELFTHS.get(CarSetup.same_as(which), {}).get("fixed", [])) or f.key in CarSetup.shared(which)
	if f.get("pan", false) or f.get("classic", false) or f.get("tc5", false) or f.get("hatch5", false) or f.get("tour5", false) or f.get("lmp12", false):
		return false
	return (not f.has("onlyClass") or which in f.onlyClass) and f.get("onlyMotor", setups[which].motor) == setups[which].motor


func _show() -> void:
	if not is_node_ready():
		return
	_behind = false
	_class.text = CarPhysics.SPEED_CLASSES[cls].label
	var base := CarSetup.baseline(cls)
	for section in data.sections:
		for f in section.fields:
			for axle in CarSetup.parts(f):
				var label: Label = _values["%s|%s" % [f.key, axle]]
				var v = _read(setup, f, axle)
				label.text = _format(f, v)
				var plain: bool = absf(float(v) - float(_read(base, f, axle))) <= CarSetup.FDR_CLOSE if f.get("worked", false) else _same(v, _read(base, f, axle))
				var colour := NORMAL if plain else CHANGED
				if label.get_theme_color("font_color") != colour: # (giving it one again takes as long as a new one)
					label.add_theme_color_override("font_color", colour)
	for each: Array in _all_rows:
		each[1].visible = _has(each[0])
		var own := _own(each[0])
		each[2].text = own.label + ("  " + own.unit if own.get("unit", "") != "" else "")
		if each[0].has("own") and not own.get("worked", false): # (choices for one car can be a range for another)
			for part: String in CarSetup.parts(each[0]):
				var box: Node = _values["%s|%s" % [each[0].key, part]].get_parent()
				box.get_child(0).text = "◀" if own.has("options") else "−"
				box.get_child(2).text = "▶" if own.has("options") else "+"
				for b: Button in [box.get_child(0), box.get_child(2)]:
					b.disabled = own.get("fixed", false)
					b.modulate.a = 0.0 if b.disabled else 1.0
	var twelfth: bool = CarSetup.TWELFTHS.has(CarSetup.same_as(cls))
	_show_figure(_rollout, twelfth, "%.1f", CarSetup.rollout_of, base)
	_show_figure(_ratios.lmp12, twelfth, "%.2f", CarSetup.plain_ratio, base)
	_show_figure(_ratios.classic, cls == "classic", "%.2f", CarSetup.plain_ratio, base)
	for c: String in _own_rollouts:
		_show_figure(_own_rollouts[c], c == cls, "%.1f", CarSetup.rollout_of, base)
	for part: Array in _heads:
		for node: Control in part[0]:
			node.visible = part[1].any(_has)
	if _name.text != str(setup.name):
		_name.text = str(setup.name)
	_refresh_tools()
	_refresh_hint()
	_refresh_info()


## figure: what works it out, from a setup and its class.
func _show_figure(label: Label, yes: bool, how: String, figure: Callable, base: Dictionary) -> void:
	label.get_parent().visible = yes
	if yes:
		var now: float = figure.call(setup, cls)
		label.text = how % now
		label.add_theme_color_override("font_color", NORMAL if is_equal_approx(now, figure.call(base, cls)) else CHANGED)


## Is there anywhere to share setups?
func can_share(yes: bool) -> void:
	for b: Button in _sharing:
		b.visible = yes


## How many of a class's settings aren't the baseline's.
func changed_count(which: String) -> int:
	return _apart(setups[which], CarSetup.baseline(which), which)


## Whether a class's setup would be lost if another took its place.
func unsaved(which: String) -> bool:
	return changed_count(which) > 0 and not saved.any(func(item) -> bool: return CarSetup.suits(item, which) and _apart(setups[which], CarSetup.for_class(item, which), which) == 0)


## The main settings, as Single player lists them (each car has some of them).
const MAIN := ["motor", "motorTiming", "firstGear", "secondGear", "gearPinion", "gearSpur", "fdr", "panPinion", "panSpur", "ratio", "pinion", "lmpPinion", "lmpSpur", "timing", "lmpTiming",
	"frontAxle", "punch", "brakeStrength", "dragBrake", "rearBrake", "rearDrag", "classicBrake", "classicDrag", "lmpRearBrake", "lmpRearDrag", "discBrake", "brakeBias", "diffPads", "diffRamp", "diffFront", "diffRear",
	"tyreKind", "frontTyre", "rearTyre", "lmpFrontTyre", "lmpRearTyre", "tread", "shoreFront", "shoreRear"]


## What to say about the setup on a class's car: [[setting, value, the baseline's]] for all that's not the
## baseline's, or if it is the baseline, its main settings ("" for the baseline's). The sheet has to be for that class.
func in_short() -> Array:
	var base := CarSetup.baseline(cls)
	var changed_only := changed_count(cls) > 0
	var out := []
	for section in data.sections:
		for f in section.fields:
			if not _has(f) or (not changed_only and not f.key in MAIN):
				continue
			for axle in CarSetup.parts(f):
				var v = _read(setup, f, axle)
				var usual = _read(base, f, axle)
				if changed_only and (_same(v, usual) or f.get("worked", false)):
					continue
				var own := _own(f)
				var title: String = own.label + ("  " + own.unit if own.get("unit", "") != "" else "")
				if axle in ["front", "rear"]:
					title = axle.capitalize() + " " + title
				elif title.get_slice("  ", 0) in ["Ride Height", "Droop", "Track Width", "Springs", "Shock Oil", "Shock Position", "Anti-Roll Bar", "Camber", "Toe", "Roll Centre Spacers"]: # (the other cars' say which end in their heading)
					title = ("Front " if str(section.title).begins_with("Front") else "Rear ") + title
				out.append([title, _format(f, v), _format(f, usual) if changed_only else "", MAIN.find(f.key)])
	if not changed_only:
		out.sort_custom(func(a, b) -> bool: return a[3] < b[3])
	return out


## The saved setups a class can have, as their places in saved.
func saved_for(which: String) -> Array:
	return range(saved.size()).filter(func(i: int) -> bool: return CarSetup.suits(saved[i], which))


## Whether a saved one is what's on the car.
func is_on_car(i: int, which: String) -> bool:
	return _apart(setups[which], CarSetup.for_class(saved[i], which), which) == 0


## How many settings of a saved one aren't the baseline's.
func changes_in(i: int, which: String) -> int:
	return _apart(CarSetup.for_class(saved[i], which), CarSetup.baseline(which), which)


## Puts the baseline (-1) or a saved one on the car, for the sheet's class.
func put_on(i: int) -> void:
	if i >= 0:
		_load_index(i)
		return
	_last = {}
	_apply(CarSetup.baseline(cls))


## How many settings differ between two of a class's setups.
func _apart(a: Dictionary, b: Dictionary, which: String) -> int:
	var n := 0
	for section in data.sections:
		for f in section.fields:
			for axle in (CarSetup.parts(f) if _has(f, which) and not f.get("worked", false) else []):
				if not _same(_read(a, f, axle), _read(b, f, axle)):
					n += 1
	return n


func _refresh_hint() -> void:
	var n := changed_count(cls)
	var text := "Changes apply straight away. "
	text += "This is the baseline setup." if n == 0 else "%d setting%s changed from baseline (orange)." % [n, "" if n == 1 else "s"]
	if CarSetup.TWELFTHS.get(CarSetup.same_as(cls), {}).get("fixed", []).has("lmpRearTyre"):
		text += "  Control tyres: %d shore." % int(setup.lmp12.lmpRearTyre)
	if _signed_in():
		text += "  Saved setups are kept in your account."
	var rule: Dictionary = limits.get(cls, {})
	if not rule.is_empty():
		var held := CarSetup.held_to(setup, cls, rule)
		text = "This race meeting: %s. " % RaceEvent.limits_text(rule)
		if held.fdr != setup.fdr:
			text += "Your sheet says %.2f, so your car runs at %.2f." % [float(setup.fdr), float(held.fdr)]
		elif held.classic.tyreKind != setup.classic.tyreKind:
			text += "Your sheet says %s, so your car runs on %s." % [setup.classic.tyreKind, held.classic.tyreKind]
		else:
			text += "Your setup is within it."
	_hint.text = _message if _message != "" else text


func _effect(f: Dictionary, axle: String, dir: String) -> String:
	var h: Dictionary = f.help
	if axle == "rear":
		return str(h.get("upRear", h.up)) if dir == "up" else str(h.get("downRear", h.down))
	return str(h.up) if dir == "up" else str(h.down)


func _refresh_info() -> void:
	var t := ""
	_diagram.visible = cls in CarSetup.BIG
	if _diagram.visible:
		var on: Dictionary = _selected if not _selected.is_empty() else _last
		_diagram.show_setting(setup[cls], on.field.key if not on.is_empty() else "")
	if _show_help:
		_help_button.text = "Back to Setting Help"
		for item in data[{"f1": "panHelp", "classic": "classicHelp", "tc5": "tc5Help", "hatch5": "hatch5Help", "tour5": "hatch5Help", "lmp12": "lmp12Help", "gt12": "lmp12Help", "gt12evo": "lmp12Help", "lmgt3": "lmp12Help", "mini": "lmp12Help"}.get(CarSetup.same_as(cls), "handlingHelp")]:
			t += "[b]%s[/b]\n" % item.problem
			var i := 1
			for fix: String in item.fixes:
				if fix.contains("foams") and CarSetup.TWELFTHS.get(CarSetup.same_as(cls), {}).get("fixed", []).has("lmpRearTyre"):
					continue # (control tyres)
				if CarSetup.same_as(cls) == "mini" and ["oil", "diff", "Side springs screwed", "pod angle", "rear track"].any(func(w: String) -> bool: return fix.to_lower().contains(w.to_lower())) and not fix.contains("ingpin"):
					continue # (its rules leave it none of these)
				if cls in CarSetup.FRONT_DRIVE:
					if fix.contains("rear diff"):
						continue
					fix = fix.trim_suffix(", or a gear diff instead of a solid axle")
				t += "%d. %s\n" % [i, fix]
				i += 1
			t += "\n"
		_info.text = t
		return
	_help_button.text = "Handling Help"
	if not _last.is_empty():
		var lf := _own(_last.field)
		t += "[color=#ffb066]Effect of your last change[/color]\n[b]%s%s %s[/b]\n%s\n\n" % [
			lf.label, (" (%s)" % _last.axle) if _last.axle in ["front", "rear"] else "", "▲" if _last.dir == "up" else "▼",
			_effect(lf, _last.axle, _last.dir)]
	var sel: Dictionary = _selected if not _selected.is_empty() else ({"field": _last.field, "axle": _last.axle} if not _last.is_empty() else {})
	if sel.is_empty():
		t += "[color=#a0a4aa]Point at a setting to see what it does. Make one change at a time and drive a few laps to feel the difference.[/color]"
	else:
		var f := _own(sel.field)
		t += "[b]%s[/b]\n" % f.label
		if f.get("axle", false):
			t += "[b]Front ▲[/b] %s\n[b]Front ▼[/b] %s\n" % [_effect(f, "front", "up"), _effect(f, "front", "down")]
			if f.help.has("upRear") or f.help.has("downRear"):
				t += "[b]Rear ▲[/b] %s\n[b]Rear ▼[/b] %s\n" % [_effect(f, "rear", "up"), _effect(f, "rear", "down")]
		else:
			t += "[b]▲[/b] %s\n[b]▼[/b] %s\n" % [_effect(f, "", "up"), _effect(f, "", "down")]
		if f.help.has("note") and not (cls in CarSetup.FRONT_DRIVE and f.key == "frontDiffOil"): # (about the spool)
			t += "\n[color=#a0a4aa]%s[/color]" % f.help.note
	_info.text = t


# --- Saved setups -------------------------------------------------------------------

func _load_saved() -> Array:
	if not FileAccess.file_exists(SAVED_PATH):
		return []
	var list = JSON.parse_string(FileAccess.get_file_as_string(SAVED_PATH))
	if not (list is Array):
		return []
	var out := []
	for item in list:
		out.append(CarSetup.normalise(item))
	return out


func _store_saved() -> void:
	var f := FileAccess.open(SAVED_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(saved, "  "))


func _refresh_tools() -> void:
	var popup := _load.get_popup()
	popup.clear()
	var exists := false
	for i in saved.size():
		if CarSetup.suits(saved[i], cls):
			popup.add_item(str(saved[i].name), i)
			exists = exists or str(saved[i].name) == str(setup.name)
	_load.disabled = popup.item_count == 0
	_load.text = "Load…" if popup.item_count > 0 else "No Saved Setups"
	_delete.visible = exists


## The name a class's setup is saved under: with the class added if that name
## is another class's, so none replaces another's.
static func name_for(list: Array, wanted: String, for_which: String) -> String:
	var wide := "%s (%s)" % [wanted.left(45).strip_edges(), CarSetup.CLASSES[for_which]]
	var name_now := wanted
	var n := 1
	while list.any(func(item) -> bool: return str(item.name) == name_now and not CarSetup.suits(item, for_which)):
		name_now = wide if n == 1 else "%s %d" % [wide, n]
		n += 1
	return name_now


func _save_current() -> void:
	var setup_name := str(setup.name).strip_edges()
	if setup_name == "":
		setup_name = "My setup"
	setup_name = name_for(saved, setup_name, cls)
	var entry := setup.duplicate(true)
	entry.name = setup_name
	var list := []
	for item in saved:
		if str(item.name) != setup_name:
			list.append(item)
	list.append(entry)
	list.sort_custom(func(a, b) -> bool: return str(a.name).naturalnocasecmp_to(str(b.name)) < 0)
	saved = list
	_store_saved()
	_apply(entry)
	_flash('Saved "%s", in Load on the %s setup sheet' % [setup_name, CarSetup.CLASSES[cls]])
	_push_cloud()


## Puts somebody else's with yours, for its class: the name it's under. (One you have already isn't added again.)
func add_saved(theirs: Dictionary, wanted: String, for_which: String) -> String:
	var name_now := name_for(saved, wanted, for_which)
	var entry := theirs.duplicate(true)
	entry.name = name_now
	saved = saved.filter(func(item) -> bool: return str(item.name) != name_now) + [entry]
	saved.sort_custom(func(a, b) -> bool: return str(a.name).naturalnocasecmp_to(str(b.name)) < 0)
	_store_saved()
	_refresh_tools()
	_push_cloud()
	return name_now


## Puts somebody else's on the sheet, for its class.
func use(theirs: Dictionary, called: String, for_which: String) -> void:
	show_class(for_which)
	_last = {}
	var s := theirs.duplicate(true)
	s.name = called
	_apply(s)
	_flash('"%s" is on your car. Press Save to have it in Load' % called)


func _load_index(i: int) -> void:
	if i < 0 or i >= saved.size():
		return
	_last = {}
	_apply(saved[i].duplicate(true))
	_flash('Loaded "%s"' % saved[i].name)


func _delete_current() -> void:
	var setup_name := str(setup.name)
	var list := []
	for item in saved:
		if str(item.name) != setup_name or not CarSetup.suits(item, cls):
			list.append(item)
	if list.size() == saved.size():
		return
	saved = list
	_store_saved()
	_refresh_tools()
	_flash('Deleted "%s" from saved setups' % setup_name)
	_push_cloud()


func _signed_in() -> bool:
	return client != null and client.is_signed_in()


## After signing in: your account's setups, plus any only on this computer
## (which are then uploaded). From then on every save and delete goes to both.
func sync_cloud() -> void:
	if not _signed_in() or _synced_uid == client.uid:
		return
	_synced_uid = client.uid
	var r: Dictionary = await client.firestore_get("setups/" + client.uid)
	if r.code != 200 and r.code != 404:
		_synced_uid = "" # try again next time
		return
	var cloud: Array = []
	if r.data is Dictionary and r.data.get("setups") is Array:
		for item in r.data.setups:
			if item is Dictionary:
				cloud.append(CarSetup.normalise(item))
	var names := cloud.map(func(item) -> String: return str(item.name))
	var merged := cloud.duplicate()
	for item in saved:
		if not names.has(str(item.name)):
			merged.append(item)
	merged.sort_custom(func(a, b) -> bool: return str(a.name).naturalnocasecmp_to(str(b.name)) < 0)
	saved = merged
	_store_saved()
	if is_node_ready():
		_refresh_tools()
	if merged.size() != cloud.size():
		_push_cloud()


## Forget which account was synced (signed out).
func signed_out() -> void:
	_synced_uid = ""


func _push_cloud() -> void:
	if not _signed_in() or _synced_uid != client.uid:
		return
	var code: int = await client.firestore_write("setups/" + client.uid,
		{"setups": saved, "updatedAt": {"__timestamp": int(Time.get_unix_time_from_system() * 1000.0)}})
	if code != 200:
		_flash("Saved on this computer only (account: error %d)" % code)


func _flash(text: String) -> void:
	_message = text
	_message_until = Time.get_ticks_msec() + 4000
	_refresh_hint()

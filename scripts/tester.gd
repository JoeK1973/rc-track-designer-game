## Test mode: the test drivers' own adjustments to the car's physics, their
## saved sets, and the text they copy to report them.
##
## Opened with a password (only its salted hash is in data/tester.json; set
## another with tools/tester/set_password.gd). The lock keeps ordinary
## players from wandering in; it isn't secrecy, as anyone could build the game
## without it. The adjustments only ever change your own car, offline.
extends RefCounted

const CarPhysics = preload("res://scripts/car_physics.gd")
const CarFeel = preload("res://scripts/car_feel.gd")
const CarSetup = preload("res://scripts/car_setup.gd")

const PATH := "user://tester.json"
const LOCK := "res://data/tester.json"
const CODE := "RCTEST1:" # starts the part of a report the game can read back
const CODE_END := ":END"
const NAME_MAX := 60
const NOTES_MAX := 600
const SAVED_MAX := 100

## Which file it's kept in (tests use another).
var path := PATH
## Use the adjustments (off = the standard car, to compare).
var on := true
var car := "tc"
var tc_class := "club"
var values := {"tc": {}, "pro": {}, "fwd": {}, "mtc": {}, "f1": {}, "classic": {}, "tc5": {}, "hatch5": {}, "tour5": {}, "lmp12": {}, "gt12": {}, "gt12evo": {}, "lmgt3": {}, "mini": {}}
var names := {"tc": "", "pro": "", "fwd": "", "mtc": "", "f1": "", "classic": "", "tc5": "", "hatch5": "", "tour5": "", "lmp12": "", "gt12": "", "gt12evo": "", "lmgt3": "", "mini": ""}
var notes := {"tc": "", "pro": "", "fwd": "", "mtc": "", "f1": "", "classic": "", "tc5": "", "hatch5": "", "tour5": "", "lmp12": "", "gt12": "", "gt12evo": "", "lmgt3": "", "mini": ""}
var saved: Array = [] # {name, car, class, notes, values, setup}
## unlocked(), kept by the main scene so it needn't read the lock every frame.
var unlocked_now := false
var _opened_with := ""


func load_from_disk() -> void:
	if not FileAccess.file_exists(path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary):
		return
	_opened_with = str(d.get("opened", ""))
	on = str(d.get("on", true)) == "true"
	car = _car(d.get("car"))
	tc_class = _tc_class(d.get("class"))
	for c: String in CarFeel.CARS:
		values[c] = CarFeel.clean(CarFeel.from_older(_dict(d.get("values")).get(c), c, _base(d)), c)
		names[c] = str(_dict(d.get("names")).get(c, "")).left(NAME_MAX)
		notes[c] = str(_dict(d.get("notes")).get(c, "")).left(NOTES_MAX)
	saved = []
	if d.get("saved") is Array:
		for item in d.saved:
			var e := clean_entry(item)
			if not e.is_empty():
				saved.append(e)


func store() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"base": CarFeel.BASE, "opened": _opened_with, "on": on, "car": car, "class": tc_class,
			"values": values, "names": names, "notes": notes, "saved": saved}, "  "))


static func _dict(v) -> Dictionary:
	return v if v is Dictionary else {}


## Which standard cars it was made on (CarFeel.BASE): the first ones didn't say.
static func _base(d: Dictionary) -> int:
	var v = d.get("base")
	return int(v) if (v is float or v is int) and is_finite(float(v)) else 1


static func _car(v) -> String:
	return v if v is String and v in CarFeel.CARS else "tc"


static func _class_for(which: String, tc) -> String:
	return "frontie" if which == "fwd" else (which if which in ["pro", "mtc", "f1", "classic", "tc5", "hatch5", "tour5", "lmp12", "gt12", "gt12evo", "lmgt3", "mini"] else _tc_class(tc))


static func _tc_class(v) -> String:
	return v if v is String and v in ["beginner", "club", "modified"] else "club"


# --- The lock ----------------------------------------------------------------------

static func _lock() -> Dictionary:
	return _dict(JSON.parse_string(FileAccess.get_file_as_string(LOCK))) if FileAccess.file_exists(LOCK) else {}


static func hash_password(password: String, salt: String, rounds: int) -> String:
	var h := (salt + password.strip_edges().to_lower()).sha256_text()
	for i in rounds:
		h = (salt + h).sha256_text()
	return h


func unlocked() -> bool:
	return _opened_with != "" and _opened_with == str(_lock().get("hash", ""))


func unlock(password: String) -> bool:
	var lock := _lock()
	if lock.is_empty() or hash_password(password, str(lock.salt), int(lock.rounds)) != str(lock.hash):
		return false
	_opened_with = str(lock.hash)
	store()
	return true


# --- The settings now ---------------------------------------------------------------

## Opens on the class being driven.
func show_class(cls: String) -> void:
	if not CarPhysics.SPEED_CLASSES.has(cls):
		return
	car = CarPhysics.feel_of(cls)
	if car == "tc":
		tc_class = cls


func speed_class() -> String:
	return _class_for(car, tc_class)


func set_value(key: String, v: float) -> void:
	var all: Dictionary = values[car].duplicate()
	all[key] = v
	values[car] = CarFeel.clean(all, car)


func value(key: String) -> float:
	return float(values[car].get(key, CarFeel.field(key)[car]))


## Are any of a car's sliders moved, and in use?
func changes(which: String) -> bool:
	return on and not (values[which] as Dictionary).is_empty()


# --- Saved sets -----------------------------------------------------------------------

func entry(setup: Dictionary) -> Dictionary:
	return {"base": CarFeel.BASE, "name": str(names[car]).strip_edges(), "car": car, "class": speed_class(), "notes": str(notes[car]).strip_edges(),
		"values": (values[car] as Dictionary).duplicate(), "setup": setup_changes(setup)}


## Saves the settings now under their name (over any of the same name).
func save_current(setup: Dictionary) -> String:
	if str(names[car]).strip_edges() == "":
		names[car] = "%s test %d" % [CarFeel.CAR_NAMES[car], saved.size() + 1]
	var e := entry(setup)
	saved = saved.filter(func(s: Dictionary) -> bool: return s.name != e.name)
	saved.append(e)
	saved.sort_custom(func(a, b) -> bool: return str(a.name).naturalnocasecmp_to(str(b.name)) < 0)
	if saved.size() > SAVED_MAX:
		saved.resize(SAVED_MAX)
	store()
	return e.name


func delete_saved(entry_name: String) -> void:
	saved = saved.filter(func(s: Dictionary) -> bool: return s.name != entry_name)
	store()


## Puts a saved or pasted set on its car. Returns the setup sheet that goes with it.
func use(e: Dictionary) -> Dictionary:
	car = e.car
	if car == "tc":
		tc_class = _tc_class(e["class"])
	values[car] = (e.values as Dictionary).duplicate()
	names[car] = e.name
	notes[car] = e.notes
	on = true
	store()
	return CarSetup.for_class(with_changes(e.setup, speed_class()), speed_class())


static func clean_entry(e) -> Dictionary:
	if not (e is Dictionary):
		return {}
	var c := _car(e.get("car"))
	var cls := _class_for(c, e.get("class"))
	return {"base": CarFeel.BASE, "name": _line(e.get("name"), NAME_MAX), "car": c, "class": cls,
		"notes": _line(e.get("notes"), NOTES_MAX), "values": CarFeel.clean(CarFeel.from_older(e.get("values"), c, _base(e)), c),
		"setup": setup_changes(CarSetup.for_class(with_changes(_dict(e.get("setup")), cls), cls))}


static func _line(v, longest: int) -> String:
	return str(v).replace("\n", " ").replace("\r", " ").strip_edges().left(longest) if v is String else ""


# --- The setup sheet that goes with them ----------------------------------------------

static func _setup_fields() -> Array:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/setup_fields.json"))
	var out := []
	for section in data.sections:
		out.append_array(section.fields)
	return out


## What a setup changes from the baseline: {"front.spring": 2.8, "shoreFront": 28.0}.
static func setup_changes(setup: Dictionary) -> Dictionary:
	var out := {}
	for f in _setup_fields():
		for axle: String in CarSetup.parts(f):
			var now = setup[axle][f.key] if axle != "" else setup[f.key]
			var base = CarSetup.DEFAULT_SETUP[axle][f.key] if axle != "" else CarSetup.DEFAULT_SETUP[f.key]
			if str(now) != str(base) and not ((now is float or now is int) and is_equal_approx(float(now), float(base))):
				out[(axle + "." if axle != "" else "") + str(f.key)] = now
	return out


static func _plain(key: String):
	var axle := key.get_slice(".", 0) if key.contains(".") else ""
	return CarSetup.DEFAULT_SETUP[axle][key.get_slice(".", 1)] if axle != "" else CarSetup.DEFAULT_SETUP[key]


## The baseline setup with those changes: only real settings, in range.
static func with_changes(changed: Dictionary, cls := "") -> Dictionary:
	var setup := CarSetup.default_setup()
	# (a report from before the rubber tyres had shores: for_class finds the ones it meant)
	if str(changed.get("tyre")) in CarSetup.TYRE_GRIP:
		setup.tyre = changed.tyre
	for car: String in CarSetup.BIG:
		for key: String in ["tyreFront", "tyreRear"]:
			if str(changed.get(car + "." + key)) in CarSetup.TYRE_GRIP:
				setup[car][key] = changed[car + "." + key]
	changed = changed.duplicate()
	for car: String in CarSetup.BIG:
		CarSetup.modern_big(changed, car, car + ".")
	for each: Dictionary in _setup_fields():
		var f := CarSetup.field_for(each, cls)
		for axle: String in CarSetup.parts(f):
			var v = changed.get((axle + "." if axle != "" else "") + str(f.key))
			if v == null:
				continue
			if f.has("options"):
				var ok := false
				for o in f.options:
					if typeof(o.value) == typeof(v) and o.value == v:
						ok = true
				if not ok:
					continue
			elif not (v is float or v is int) or not is_finite(float(v)):
				continue
			else:
				v = clampf(float(v), float(f.get("min", v)), float(f.get("max", v)))
			if axle != "":
				setup[axle][f.key] = v
			else:
				setup[f.key] = v
	if not changed.is_empty():
		setup.name = "Test setup"
	return setup


# --- Reports ---------------------------------------------------------------------------

static func number(f: Dictionary, v: float) -> String:
	var places := 0
	while places < 3 and not is_equal_approx(float(f.step) * 10.0 ** places, roundf(float(f.step) * 10.0 ** places)):
		places += 1
	var unit: String = f.unit
	return String.num(v, places).pad_decimals(places) + ("" if unit == "" else (unit if unit in ["%", "°"] else " " + unit))


## The settings now in plain words, with a line the game can read back.
func report(setup: Dictionary, label: String, version: String, best := 0.0, track := "") -> String:
	var e := entry(setup)
	var out: Array[String] = ["RC Track Designer test report"]
	out.append("Settings: %s" % (e.name if e.name != "" else "(no name)"))
	out.append("Car: %s, %s" % [CarFeel.CAR_NAMES[car], label])
	if best > 0.0:
		out.append("Best lap: %.3f s on %s" % [best, track])
	out.append("Notes: %s" % (e.notes if e.notes != "" else "(none)"))
	out.append("")
	out.append("Changed from standard:")
	for f: Dictionary in CarFeel.FIELDS:
		if e.values.has(f.key):
			out.append("- %s: %s (standard %s)" % [f.label, number(f, e.values[f.key]), number(f, f[car])])
	if e.values.is_empty():
		out.append("- nothing on the sliders")
	# (Kept against DEFAULT_SETUP, as older versions have it; told against what the class starts with.)
	var start := setup_changes(CarSetup.baseline(e["class"]))
	for key: String in e.setup.merged(start):
		var now = e.setup.get(key, _plain(key))
		if not start.has(key) or str(now) != str(start[key]):
			out.append("- Setup sheet, %s: %s" % [key.trim_prefix("pan.").trim_prefix("classic.").trim_prefix("tc5.").trim_prefix("hatch5.").trim_prefix("tour5.").trim_prefix("lmp12.").replace(".", " "), now])
	out.append("")
	out.append("Game version %s. To load it: copy all of this, then Test mode > Paste." % version)
	out.append(CODE + Marshalls.utf8_to_base64(JSON.stringify(e)) + CODE_END)
	return "\n".join(out)


## The settings in a report (or just its code line), or {} if there aren't any.
static func read_report(text: String) -> Dictionary:
	var from := text.rfind(CODE)
	if from < 0 or text.length() > 200000:
		return {}
	from += CODE.length()
	var to := text.find(CODE_END, from)
	if to < 0:
		return {}
	# (chat apps and email fold long lines)
	var code := ""
	for ch in text.substr(from, to - from):
		if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9") or ch in ["+", "/", "="]:
			code += ch
	if code == "" or code.length() % 4 != 0:
		return {}
	var parser := JSON.new()
	if parser.parse(Marshalls.base64_to_raw(code).get_string_from_utf8()) != OK:
		return {}
	return clean_entry(parser.data)


static func folder() -> String:
	var docs := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	return (docs if docs != "" else ProjectSettings.globalize_path("user://")).path_join("RC Track Sim/Test reports")


## Keeps a report as a text file too: its path, or "" if it couldn't.
static func save_report(text: String, settings_name: String, dir := folder()) -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	var base := settings_name if settings_name != "" else "Test"
	for c in "\\/:*?\"<>|.":
		base = base.replace(c, "")
	var file := dir.path_join("%s %s.txt" % [base.strip_edges().left(60), Time.get_datetime_string_from_system(false, true).replace(":", "")])
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(text)
	return file

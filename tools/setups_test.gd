## Each class's own setup, and the setup sheet that makes them.
##   godot --headless --path . --script res://tools/setups_test.gd
## (Saves in user://: give config/name a test name first.)
extends SceneTree

const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const CarFeel = preload("res://scripts/car_feel.gd")
const SetupSheet = preload("res://scripts/setup_sheet.gd")
const SinglePlayerPage = preload("res://scripts/single_player_page.gd")

var failed := 0


class SignedIn:
	func is_signed_in() -> bool:
		return true


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


## The heading over the touring cars' own anti-roll bars.
func _touring_head(sheet) -> Control:
	for h: Array in sheet._heads:
		if h[1].any(func(f: Dictionary) -> bool: return f.key == "antiRollBar"):
			return h[0][0]
	return null


func _init() -> void:
	_run.call_deferred()


func _names(sheet: SetupSheet) -> Array:
	var popup := sheet._load.get_popup()
	return range(popup.item_count).map(func(i: int) -> String: return popup.get_item_text(i))


func _run() -> void:
	# What the frontie can have.
	var spool := CarSetup.default_setup()
	spool.frontAxle = "spool"
	spool.rearDiffOil = 20000.0
	spool.caster = 7.0
	var f := CarSetup.for_class(spool, "frontie")
	_check(f.frontAxle == "gearDiff" and f.rearDiffOil == 2000.0 and f.caster == 7.0, "a frontie gets a gear diff and no rear diff, the rest as set")
	_check(CarSetup.for_class(spool, "mtc").frontAxle == "gearDiff" and CarSetup.for_class(spool, "mtc").rearDiffOil == 2000.0 and not CarSetup.suits(spool, "mtc"), "nor has the MTC")
	_check(["beginner", "club", "pro", "modified"].all(func(c: String) -> bool: return CarSetup.for_class(spool, c).frontAxle == "spool"), "the touring cars keep a spool")
	var with := CarSetup.derive(spool)
	var without := CarSetup.derive(f)
	_check(with.frontLock == 1.0 and with.fwd.frontLock == without.fwd.frontLock and with.fwd.frontLock < 0.9, "whatever the setup says, the physics gives it no spool")
	_check(with.fwd.gripR.off == without.fwd.gripR.off and with.fwd.yawDamping == without.fwd.yawDamping, "and no rear diff")
	_check(CarSetup.CLASSES.keys() == CarPhysics.SPEED_CLASSES.keys(), "every class has a setup")
	var all := CarSetup.baselines()
	all.club = CarSetup.for_class(spool, "club")
	var each := CarSetup.derive_all(all)
	for c: String in CarSetup.TOURING:
		var b := CarSetup.baseline(c)
		_check(b.frontAxle == "spool" and b.rear.downstop == 5.5 and b.rear.rollCentre == 2.0 and b.dragBrake == 0.0 and b.brakeStrength == 60.0 and b.punch == 10.0 and absf(b.fdr - CarSetup.START_FDR[c]) <= 0.015 and b.front == CarSetup.DEFAULT_SETUP.front and b.rear.toe == 2.5 and b.car == c, "a new %s car starts with Joe's setup" % c)
	_check(["frontie", "mtc", "f1"].all(func(c: String) -> bool: return CarSetup.baseline(c) == CarSetup.for_class({"fdr": CarSetup.START_FDR[c]} if CarSetup.START_FDR.has(c) else null, c)), "the other cars start as they did, on their own gears")
	_check(each.club.caster == 7.0 and each.beginner.caster == 4.0 and each.modified.caster == 4.0 and each.frontie.fwd.caster == 4.0 and each.mtc.mtc.caster == 4.0, "each class drives with its own setup")

	# The rubber tyres.
	for c: String in ["club", "mtc"]:
		var start: Array = [28.0, 28.0] if c == "club" else [32.0, 24.0]
		var usual := CarSetup.baseline(c)
		_check([usual.shoreFront, usual.shoreRear] == start and usual.tyre == "medium", "a %s starts on %s" % [c, start])
		var was := CarSetup.for_class({"tyre": "soft"}, c)
		_check(was.shoreFront == start[0] - 4.0 and was.shoreRear == 24.0 and CarSetup.for_class(was, c) == was, "an old soft setup has softer ones")
		var hard := CarSetup.for_class({"tyre": "hard"}, c)
		_check(hard.shoreFront > start[0] and hard.shoreRear > start[1] and CarSetup.for_class(hard, c) == hard, "and a hard one harder")
		was.tyre = "medium" # (as the website would)
		was = CarSetup.for_class(was, c)
		_check([was.shoreFront, was.shoreRear] == start, "one changed where there are no shores has what it was changed to")
		var odd := CarSetup.for_class({"shoreFront": 36, "shoreRear": 28}, c)
		_check(odd.shoreFront == 36.0 and odd.shoreRear == (36.0 if c == "club" else 28.0), "only the MTC has another behind")
	_check(CarSetup.for_class({"shoreFront": 40}, "mtc").shoreFront == 40.0 and CarSetup.for_class({"shoreFront": 40}, "club").shoreFront == 36.0, "only the MTC has a 40")
	var control := CarSetup.baseline("frontie")
	var softest := CarSetup.for_class({"tyre": "soft"}, "frontie")
	var hardest := CarSetup.for_class({"shoreFront": 36}, "frontie")
	_check(control.shoreFront == 0.0 and control.shoreRear == 0.0 and control.tyre == "medium" and CarSetup.for_class(control, "frontie") == control, "the Frontie starts on the control tyre")
	_check(softest.shoreFront == 24.0 and softest.shoreRear == 24.0 and hardest.shoreRear == 36.0 and hardest.tyre == "hard", "and can have others, all four alike")
	softest.tyre = "medium"
	_check(CarSetup.for_class(softest, "frontie").shoreFront == 0.0, "medium, where there are no shores, is the control tyre")
	var mus: Array = [24, 28, 30, 0, 32, 34, 36].map(func(shore: int) -> float: return CarSetup.derive(CarSetup.for_class({"shoreFront": shore}, "frontie")).fwd.mu)
	_check(range(6).all(func(i: int) -> bool: return mus[i] > mus[i + 1]), "its grip is between medium soft's and medium's")
	for c: String in CarSetup.BIG:
		var usual: Dictionary = CarSetup.baseline(c)[c]
		var was: Dictionary = CarSetup.for_class({c: {"tyreFront": "hard", "tyreRear": "soft"}}, c)[c]
		_check(usual.shoreFront == 42.0 and usual.shoreRear == 42.0 and was.shoreFront == 46.0 and was.shoreRear == 36.0, "the %s's are its own" % c)
	for kind: String in CarSetup.RUBBER:
		var it: Dictionary = CarSetup.RUBBER[kind]
		_check([0, 1].all(func(end: int) -> bool: return ["low", "medium", "high"].all(func(g: String) -> bool: return CarSetup.rubber_grip(kind, end, it.usual[end], g) == 1.0) and CarSetup.rubber_bite(kind, end, it.usual[end]) == 1.0), "what a %s starts on changes nothing" % kind)
		_check(CarSetup.rubber_grip(kind, 0, it.soft[0], "medium") > 1.03 and absf(CarSetup.rubber_grip(kind, 0, it.hard[0], "medium") - (0.963 if kind == "big" else 0.94)) < 0.02, "soft and hard grip about as they did")
		var best := {}
		for g: String in ["low", "medium", "high"]:
			best[g] = it.soft[0] if kind == "frontie" else it.shores[0]
			for shore: float in it.shores:
				if CarSetup.rubber_grip(kind, 0, shore, g) > CarSetup.rubber_grip(kind, 0, best[g], g):
					best[g] = shore
		_check(best.low == it.shores.filter(func(x: float) -> bool: return x > 0.0)[0] and best.high > best.low, "the softest grips best with little grip, and goes off with a lot")
	var softer := CarSetup.derive(CarSetup.for_class({"shoreFront": 24, "shoreRear": 24}, "mtc")).mtc
	var plain := CarSetup.derive(CarSetup.baseline("mtc")).mtc
	_check(softer.mu * softer.gripF.mid > plain.mu * plain.gripF.mid * 1.05 and absf(softer.mu * softer.gripR.mid - plain.mu * plain.gripR.mid) < 1e-4 and softer.cornerF < plain.cornerF and softer.cornerR == plain.cornerR, "a softer front changes only the front: more grip, less sharp")
	for section: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/setup_fields.json")).sections:
		for field: Dictionary in section.fields.filter(func(x: Dictionary) -> bool: return x.key in ["shoreFront", "shoreRear"]):
			for c: String in CarSetup.CLASSES:
				if c in field.get("onlyClass", []) or (c in CarSetup.BIG and field.get(c, false)):
					var choices: Array = CarSetup.field_for(field, c).options
					_check(choices.map(func(o: Dictionary) -> float: return o.value) == CarSetup.RUBBER[CarSetup.rubber_of(c)].shores and choices.all(func(o: Dictionary) -> bool: return str(o.label) == "Control" if o.value == 0.0 else str(o.label).ends_with("(%d)" % int(o.value))), "the sheet has a %s's tyres, by name and shore" % c)

	# The sheet.
	if FileAccess.file_exists(SetupSheet.SAVED_PATH) and not str(ProjectSettings.get_setting("application/config/name")).contains("dev"):
		_check(false, "run this with a test config/name: it changes the saved setups")
		quit(1)
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SetupSheet.SAVED_PATH))
	var sheet := SetupSheet.new()
	root.add_child(sheet)
	await process_frame
	var last := {}
	sheet.changed.connect(func(s: Dictionary) -> void: last.s = s)
	var old := CarSetup.default_setup()
	old.name = "Old one"
	var old_spool := spool.duplicate(true)
	old_spool.name = "Old spool"
	sheet.saved = [old, old_spool]
	sheet.set_setups(all)
	sheet.show_class("club")
	_check(sheet._rows.frontAxle.visible and sheet._rows.rearDiffOil.visible and sheet._class.text == "Novice (21.5T)", "a touring car's sheet has both diffs, and says its class")
	sheet.show_class("frontie")
	_check(not sheet._rows.frontAxle.visible and not sheet._rows.rearDiffOil.visible and sheet._rows.frontDiffOil.visible, "the frontie's has only the front diff's oil")
	_check(sheet.changed_count(sheet.cls) == 0, "at its baseline, whatever the others have")
	sheet.show_class("mtc")
	_check(not sheet._rows.frontAxle.visible and not sheet._rows.rearDiffOil.visible and sheet._class.text == "MTC (21.5T/17.5T)", "nor the MTC's")
	_check(sheet._format({"key": "trackWidth", "step": 0.5}, 188.0).begins_with("163"), "which shows how wide it really is")
	# Its motors: the 21.5T has open timing, the 17.5T a fixed 45 degrees.
	var fields := {}
	for section in sheet.data.sections:
		for field in section.fields:
			fields[field.key] = field
	_check(sheet._rows.motor.visible and sheet._rows.motorTiming.visible and sheet.setup.motor == "21.5T", "it has a choice of motor, the 21.5T first, with timing")
	sheet._step(fields.motorTiming, "", 1)
	_check(sheet.setup.motorTiming == 41.0 and last.s.motorTiming == 41.0, "whose timing changes")
	sheet._step(fields.motor, "", 1)
	_check(sheet.setup.motor == "17.5T" and not sheet._rows.motorTiming.visible and sheet.setup.motorTiming == 40.0, "the 17.5T's is fixed and not on the sheet")
	_check(sheet.changed_count(sheet.cls) == 1, "one change from the baseline")
	_check(CarSetup.for_class(JSON.parse_string(JSON.stringify(sheet.setup)), "mtc").motor == "17.5T", "it's saved with the setup")
	var other := CarSetup.for_class(sheet.setup, "frontie")
	_check(other.motorTiming == 45.0, "the Frontie's timing is fixed at 45°")
	_check(other.motor == "21.5T" and is_equal_approx(CarSetup.derive(other).fwd.maxSpeedFactor, 5.5 / other.fdr), "no other class gets one")
	_check(CarSetup.for_class({"motor": "3.5T", "motorTiming": "lots"}, "mtc").motor == "21.5T" and CarSetup.for_class({"motorTiming": 200}, "mtc").motorTiming == 60.0, "nor a motor or timing that isn't allowed")
	sheet._step(fields.motor, "", -1)
	sheet.show_class("club")
	_check(not sheet._rows.motor.visible and not sheet._rows.motorTiming.visible, "a touring car's sheet has neither")
	sheet.show_class("frontie")
	sheet._show_help = true
	sheet._refresh_info()
	_check(not sheet._info.text.contains("rear diff") and not sheet._info.text.contains("solid axle"), "its advice doesn't mention what it hasn't got")
	var caster: Dictionary = {}
	for section in sheet.data.sections:
		for field in section.fields:
			if field.key == "caster":
				caster = field
	sheet._step(caster, "", 1)
	_check(last.s.car == "frontie" and last.s.caster == 5.0 and sheet.setups.club.caster == 7.0 and sheet.setups.beginner.caster == 4.0, "a change is for the class shown")

	# The belt cars' gears make their final drive ratio (Jon's internal ratios, 30 Dec 2026).
	for each_class: String in CarSetup.GEARBOXES:
		var b := CarSetup.baseline(each_class)
		_check(absf(b.fdr - CarSetup.START_FDR[each_class]) <= 0.015 and b.gearSpur < 90.0 and absf(CarSetup.geared(b.gearPinion, b.gearSpur, each_class) - b.fdr) <= 0.005, "a new %s car's gears (%d/%d) make its ratio, %.2f" % [each_class, b.gearPinion, b.gearSpur, b.fdr])
	# The class list says what each does on the gears it starts with.
	var tops := {}
	for each_class: String in CarPhysics.SPEED_CLASSES:
		tops[each_class] = SinglePlayerPage._top_speed(each_class)
	_check(tops.beginner < tops.club and tops.club < tops.pro and tops.pro < tops.modified, "the touring cars' top speeds go up class by class %s" % tops)
	var older := CarSetup.for_class({"fdr": 4.2}, "club")
	_check(absf(older.fdr - 4.2) <= 0.015 and absf(CarSetup.geared(older.gearPinion, older.gearSpur, "club") - older.fdr) <= 0.005, "a setup with only a ratio gets gears that make it (%d/%d)" % [older.gearPinion, older.gearSpur])
	var back := CarSetup.for_class(JSON.parse_string(JSON.stringify(older)), "club")
	_check(back.gearPinion == older.gearPinion and back.gearSpur == older.gearSpur and is_equal_approx(back.fdr, older.fdr), "and they're saved with it")
	var kept := sheet.setups.duplicate(true)
	sheet.set_setups(CarSetup.baselines())
	sheet.show_class("club")
	_check(sheet._rows.gearPinion.visible and sheet._rows.fdr.visible and sheet._values["fdr|"].text == "3.51" and not sheet._rollout.get_parent().visible, "the sheet says a touring car's ratio, and no rollout")
	_check(sheet._values["gearPinion|"].text == "41" and sheet._values["gearSpur|"].text == "88", "its gears are whole teeth")
	_check(sheet._values["punch|"].text == "10" and sheet._values["brakeStrength|"].text == "60" and sheet._values["dragBrake|"].text == "0", "and its punch and brakes whole numbers")
	_check(sheet._values["pistonHoles|front"].text == "4" and sheet._values["shockOil|front"].text == "450" and sheet._values["antiRollBar|front"].text == "1.2", "and its shocks, with the anti-roll bar's mm in its label")
	sheet._step(fields.gearPinion, "", -1)
	_check(sheet._values["fdr|"].text == "3.60" and is_equal_approx(last.s.fdr, 88.0 / 40.0 * 36.0 / 22.0) and sheet.changed_count("club") == 1, "a tooth fewer and it's higher (%s): one change" % sheet._values["fdr|"].text)
	sheet._step(fields.gearPinion, "", 1)
	_check(sheet.changed_count("club") == 0 and sheet._values["fdr|"].get_theme_color("font_color") == SetupSheet.NORMAL, "and back again")
	for each_ratio: Array in [["lmp12", "1.95"], ["lmgt3", "1.95"], ["classic", "4.04"]]:
		sheet.show_class(each_ratio[0])
		var said: Label = sheet._ratios["classic" if each_ratio[0] == "classic" else "lmp12"]
		_check(said.text == each_ratio[1] and said.get_parent().visible, "the %s says its ratio (%s)" % [each_ratio[0], said.text])
	# The MTC's wheelbase.
	for mm: float in CarSetup.MTC_BASES:
		var long := CarSetup.derive(CarSetup.for_class({"mtcBase": mm}, "mtc")).mtc
		_check(absf(long.L - mm / 1000.0) < 1e-6 and absf(long.a + long.b - long.L) < 1e-6, "an MTC can be %d mm" % mm)
	_check(CarSetup.for_class({"mtcBase": 300}, "mtc").mtcBase == 237.0 and CarSetup.for_class({"mtcBase": 210}, "frontie").mtcBase == 225.0, "nothing else, and nor can another car")
	sheet.show_class("mtc")
	_check(sheet._rows.mtcBase.visible and sheet._values["fdr|"].text == "4.91", "the MTC's, on its own internal ratio")
	for each_car: Array in [["f1", "72.1"], ["classic", "42.7"]]:
		sheet.show_class(each_car[0])
		_check(sheet._own_rollouts[each_car[0]].text == each_car[1] and sheet._own_rollouts[each_car[0]].get_parent().visible and not sheet._rows.fdr.visible, "the %s says its rollout (%s mm)" % [each_car[0], sheet._own_rollouts[each_car[0]].text])

	sheet.set_setups(kept)
	# The F1 car's own sheet.
	sheet.show_class("f1")
	_check(CarSetup.baseline("f1").pan == CarSetup.DEFAULT_SETUP.pan and sheet._rows.panPinion.visible and sheet._rows.ratio.visible and sheet._values["ratio|pan"].text == "2.70", "the F1 car has gears too, and says its ratio")
	sheet._step(fields.panPinion, "pan", 1)
	_check(is_equal_approx(last.s.pan.ratio, 81.0 / 31.0) and sheet._own_rollouts.f1.text == "74.5", "a tooth more: %s mm" % sheet._own_rollouts.f1.text)
	sheet._step(fields.panPinion, "pan", -1)
	var f1_older: Dictionary = CarSetup.for_class({"pan": {"ratio": 3.1}}, "f1").pan
	_check(absf(f1_older.ratio - 3.1) <= 0.005 and absf(f1_older.panSpur / f1_older.panPinion - 3.1) <= 0.005, "a setup with only a ratio gets gears that make it")
	_check(sheet._rows.centreSpring.visible and sheet._rows.sideSpring.visible and sheet._rows.trackGrip.visible and not sheet._rows.antiRollBar.visible and not sheet._rows.rearDiffOil.visible and not sheet._rows.fdr.visible, "the F1 car has its own settings, not a touring car's")
	_check(sheet._heads[0][0][0].visible and not _touring_head(sheet).visible and sheet.changed_count(sheet.cls) == 0, "without empty headings, at its baseline")
	sheet._step(fields.sideSpring, "pan", 1)
	_check(last.s.car == "f1" and is_equal_approx(last.s.pan.sideSpring, 0.85) and sheet.setups.club.pan.sideSpring == 0.8 and sheet.changed_count(sheet.cls) == 1, "which change")
	sheet._show_help = false
	sheet._refresh_info()
	_check(sheet._info.text.contains("Effect of your last change") and not sheet._info.text.contains("(pan)"), "saying what that does")
	sheet._show_help = true
	sheet._refresh_info()
	_check(sheet._info.text.contains("locks up") and not sheet._info.text.contains("anti-roll"), "with advice of its own")
	sheet._show_help = false
	sheet.show_class("club")
	var angles := []
	for c: String in CarPhysics.SPEED_CLASSES:
		var b := CarSetup.baseline(c)
		var car: String = CarPhysics.feel_of(c)
		var usual := CarSetup.derive(b).of(car)
		var angle: float = b.steeringAngle
		var more := b.duplicate(true)
		more.steeringAngle = minf(35.0, angle + 5.0)
		more = CarSetup.for_class(JSON.parse_string(JSON.stringify(more)), c)
		var s := CarSetup.derive(more).of(car)
		var before := b.duplicate(true)
		before.erase("steeringAngle")
		if not (absf(angle - rad_to_deg(CarFeel.standard(car).max_steer)) < 0.06 and usual.steerLock == 1.0 and absf(s.steerLock - more.steeringAngle / angle) < 0.01 and CarSetup.for_class(before, c).steeringAngle == angle):
			angles.append([c, angle, usual.steerLock, s.steerLock])
	_check(angles.is_empty(), "every class has a steering angle to set, which starts at its car's own %s" % [angles])
	for c: String in CarPhysics.SPEED_CLASSES:
		sheet.show_class(c)
		_check(sheet._all_rows.all(func(r: Array) -> bool: return r[1].visible == sheet._has(r[0])), "%s's sheet has its own settings and nobody else's" % c)
	sheet.show_class("club")
	_check(not sheet._rows.centreSpring.visible and not sheet._heads[0][0][0].visible and _touring_head(sheet).visible, "a touring car hasn't got them")
	# The Formula Classic's.
	sheet.show_class("classic")
	_check(sheet._rows.tPlate.visible and sheet._rows.pinion.visible and sheet._rows.trackGrip.visible and not sheet._rows.sideSpring.visible and not sheet._rows.antiRollBar.visible and not sheet._rows.timing.visible and sheet.changed_count(sheet.cls) == 0, "the Formula Classic has its own too")
	sheet._step(fields.pinion, "classic", 1)
	_check(last.s.car == "classic" and last.s.classic.pinion == 24.0 and sheet.setups.f1.classic.pinion == 23.0 and absf(CarSetup.ratio_of(last.s, "classic") - 5.5 * 23.0 / 24.0) < 0.001, "which change")
	sheet._show_help = true
	sheet._refresh_info()
	_check(sheet._info.text.contains("T-plate"), "with advice of its own")
	sheet._show_help = false
	sheet.show_class("frontie")

	# Saved ones.
	_check(_names(sheet) == ["Old one"], "older setups are offered for the frontie, but not with a spool")
	sheet.show_class("modified")
	_check(_names(sheet) == ["Old one", "Old spool"], "and for the touring cars")
	sheet._load_index(0)
	sheet._save_current()
	_check(sheet.saved.size() == 2 and sheet.saved[0].car == "modified", "saved for one class, an older one is that class's")
	for c in ["beginner", "club"]:
		sheet.show_class(c)
		_check(_names(sheet) == ["Old spool"], "so it isn't offered for %s" % c)
	sheet.setup.name = "Old one"
	sheet._save_current()
	_check(sheet.setup.name == "Old one (Novice)" and sheet.saved.size() == 3 and sheet.saved[0].caster == 4.0, "saving doesn't replace another class's")
	sheet._save_current()
	_check(sheet.saved.size() == 3, "saving again replaces its own")
	sheet.show_class("frontie")
	sheet.setup.name = "Old spool"
	sheet._save_current()
	_check(sheet.setup.name == "Old spool (Frontie)" and _names(sheet) == ["Old spool (Frontie)"], "the frontie can't replace one it can't have")
	sheet.show_class("club")
	_check(_names(sheet) == ["Old one (Novice)", "Old spool"], "a touring car isn't offered the frontie's")
	sheet._load_index(sheet._load.get_popup().get_item_id(0))
	_check(last.s.name == "Old one (Novice)" and last.s.car == "club" and last.s.caster == 7.0, "the right one loads")
	sheet.setup.name = "Old one"
	sheet._delete_current()
	_check(sheet.saved.size() == 4, "another class's can't be deleted")
	sheet.setup.name = "Old one (Novice)"
	sheet._delete_current()
	_check(sheet.saved.size() == 3 and not _names(sheet).has("Old one (Novice)"), "its own can, alone")
	_check(SetupSheet.name_for([{"name": "A", "car": "club"}, {"name": "A (Frontie)", "car": "club"}], "A", "frontie") == "A (Frontie) 2", "a name is never another class's")
	# It fits the menu (820 wide, 22 of margin each side), whatever its line says.
	sheet.client = SignedIn.new()
	sheet._message = "" # (what was deleted, still showing)
	for c: String in CarSetup.CLASSES:
		sheet.show_class(c)
		await process_frame
		_check(sheet._hint.text.contains("account") and sheet.get_combined_minimum_size().x <= 776.0, "%s's sheet fits the menu, signed in" % c)
	sheet._flash('Saved "%s"' % "Long name ".repeat(6))
	await process_frame
	_check(sheet.get_combined_minimum_size().x <= 776.0, "and with a long message")
	# Its labels are in Title Case (AGENTS.md).
	var small := RegEx.create_from_string("(^|[^A-Za-z'])(?!of\\b|to\\b|the\\b|and\\b|in\\b|on\\b|at\\b|mm\\b|c?St\\b)[a-z]")
	var wrong: Array = []
	var written: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/setup_fields.json"))
	for section: Dictionary in written.sections:
		var labels: Array = [section.title]
		for each_field: Dictionary in section.fields:
			for one: Dictionary in [each_field] + each_field.get("own", {}).values():
				labels.append(one.get("label", ""))
				labels.append_array(one.get("options", []).map(func(o: Dictionary) -> String: return str(o.label)))
		wrong.append_array(labels.filter(func(l: String) -> bool: return small.search(l.replace("N/mm", "")) != null))
	_check(wrong.is_empty(), "every label is in Title Case %s" % str(wrong))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SetupSheet.SAVED_PATH))
	sheet.queue_free()
	await process_frame
	_exponential()
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)


## A transmitter's exponential, on every class's sheet.
func _exponential() -> void:
	_check(CarSetup.expo(0.37, 0.0) == 0.37 and CarSetup.expo(-0.37, 0.0) == -0.37, "no exponential changes nothing")
	_check(CarSetup.expo(0.3, -50.0) < 0.3 and CarSetup.expo(0.3, 50.0) > 0.3, "below 0 is gentler near the middle, above 0 sharper")
	var fine := true
	for percent: float in [-100.0, -40.0, 0.0, 40.0, 100.0]:
		var last := -1.0
		for i in range(-20, 21):
			var v := CarSetup.expo(i / 20.0, percent)
			fine = fine and v >= last and is_equal_approx(v, -CarSetup.expo(-i / 20.0, percent))
			last = v
		fine = fine and is_equal_approx(CarSetup.expo(1.0, percent), 1.0) and CarSetup.expo(0.0, percent) == 0.0
	_check(fine, "it's the same both ways, never goes back on itself, and full is always full")
	var without := CarPhysics.SPEED_CLASSES.keys().filter(func(c: String) -> bool:
		var sheet := SetupSheet.new()
		root.add_child(sheet)
		sheet.show_class(c)
		var has: Array = sheet.data.sections.reduce(func(all: Array, s: Dictionary) -> Array: return all + s.fields, []).filter(
			func(f: Dictionary) -> bool: return f.key in ["steeringExpo", "throttleExpo"] and sheet._has(f, c))
		sheet.free()
		return has.size() != 2)
	_check(without.is_empty(), "both are on every class's sheet %s" % [without])

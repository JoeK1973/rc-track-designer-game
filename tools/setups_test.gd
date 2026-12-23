## Each car's own setup, and the setup sheet that makes them.
##   godot --headless --path . --script res://tools/setups_test.gd
## (Saves in user://: give config/name a test name first.)
extends SceneTree

const CarSetup = preload("res://scripts/car_setup.gd")
const SetupSheet = preload("res://scripts/setup_sheet.gd")

var failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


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
	var f := CarSetup.for_car(spool, "fwd")
	_check(f.frontAxle == "gearDiff" and f.rearDiffOil == 2000.0 and f.caster == 7.0, "a frontie gets a gear diff and no rear diff, the rest as set")
	_check(CarSetup.for_car(spool, "tc").frontAxle == "spool", "the touring car keeps its spool")
	var with := CarSetup.derive(spool)
	var without := CarSetup.derive(f)
	_check(with.frontLock == 1.0 and with.fwd.frontLock == without.fwd.frontLock and with.fwd.frontLock < 0.9, "whatever the setup says, the physics gives it no spool")
	_check(with.fwd.gripR.off == without.fwd.gripR.off and with.fwd.yawDamping == without.fwd.yawDamping, "and no rear diff")
	var both := CarSetup.derive_cars({"tc": spool, "fwd": CarSetup.for_car(null, "fwd")})
	_check(both.frontLock == 1.0 and both.caster == 7.0 and both.fwd.caster == 4.0, "each car drives with its own setup")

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
	sheet.saved = [old]
	sheet.set_setups({"tc": spool, "fwd": CarSetup.default_setup()})
	_check(sheet._rows.frontAxle.visible and sheet._rows.rearDiffOil.visible, "the touring car's sheet has both diffs")
	sheet.show_car("fwd")
	_check(not sheet._rows.frontAxle.visible and not sheet._rows.rearDiffOil.visible and sheet._rows.frontDiffOil.visible, "the frontie's has only the front diff's oil")
	_check(sheet._changed_count() == 0 and sheet.setups.tc.caster == 7.0, "at its baseline, whatever the touring car has")
	sheet._show_help = true
	sheet._refresh_info()
	_check(not sheet._info.text.contains("rear diff") and not sheet._info.text.contains("solid axle"), "its advice doesn't mention what it hasn't got")
	var caster: Dictionary = {}
	for section in sheet.data.sections:
		for field in section.fields:
			if field.key == "caster":
				caster = field
	sheet._step(caster, "", 1)
	_check(last.s.car == "fwd" and last.s.caster == 5.0 and sheet.setups.tc.caster == 7.0, "a change is for the car shown")

	# Saved ones.
	_check(_names(sheet) == ["Old one"], "setups from before are offered for the frontie")
	sheet.setup.name = "Old one"
	sheet._save_current()
	_check(sheet.setup.name == "Old one (Frontie)" and sheet.saved.size() == 2 and not sheet.saved[0].has("car"), "saving doesn't replace one that may be the touring car's")
	sheet._save_current()
	_check(sheet.saved.size() == 2, "saving again replaces its own")
	sheet.show_car("tc")
	_check(_names(sheet) == ["Old one"], "the touring car isn't offered the frontie's")
	sheet.setup.name = "Old one"
	sheet._save_current()
	_check(sheet.saved.size() == 2 and sheet.saved[0].car == "tc" and sheet.saved[0].frontAxle == "spool", "its own older one is replaced, and is now its own")
	sheet.show_car("fwd")
	_check(_names(sheet) == ["Old one (Frontie)"], "so the frontie isn't offered it")
	sheet._load_index(sheet._load.get_popup().get_item_id(0))
	_check(last.s.name == "Old one (Frontie)" and last.s.caster == 5.0, "the right one loads")
	sheet._delete_current()
	_check(sheet.saved.size() == 1 and sheet.saved[0].name == "Old one", "and is deleted alone")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SetupSheet.SAVED_PATH))
	sheet.queue_free()
	await process_frame
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)

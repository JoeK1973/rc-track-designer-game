## Test mode: every slider, its own setups, saved sets and reports.
##   godot --headless --path . --script res://tools/tester_test.gd
extends SceneTree

const CarFeel = preload("res://scripts/car_feel.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const TrackColliders = preload("res://scripts/track_colliders.gd")
const Tester = preload("res://scripts/tester.gd")
const TestMode = preload("res://scripts/test_mode.gd")
const DT := 1.0 / 500.0

var failed := 0
# A 6 m square box to bump into.
var walls := TrackColliders.new(PackedFloat64Array([-3, -3, 3, -3, 0.02, 3, -3, 3, 3, 0.02, 3, 3, -3, 3, 0.02, -3, 3, -3, -3, 0.02]), PackedFloat64Array())
var close := TrackColliders.new(PackedFloat64Array([-2.5, 0.4, 0, 0.4, 0.02, 0, 0.4, 0, 2.3, 0.02, 0, 2.3, -2.5, 2.3, 0.02, -2.5, 2.3, -2.5, 0.4, 0.02]), PackedFloat64Array()) # (a 1:12 can miss the others all the way through its drive)


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


## A drive that uses everything: power, lifts, brakes, both ways, and walls.
func _drive(cls: String, s: CarSetup.Derived, steps := 3000, grass := false, box = walls) -> Array:
	var c := CarPhysics.create_state(-2.0, 1.0, 0.0)
	var wildest := 0.0
	for i in steps:
		var t := i * DT
		var power := 1.0 if fmod(t, 1.4) < 0.9 else 0.0
		var brake := 0.7 if fmod(t, 2.8) > 2.5 else 0.0
		CarPhysics.step_car(c, 0.0 if brake > 0.0 else power, brake, sin(t * 2.3) if t > 0.4 else 0.0, cls, DT, box, s)
		CarPhysics.update_tipped(c, DT)
		var most := maxf(maxf(absf(c.vx), absf(c.vy)), maxf(absf(c.vz) * 3.0, absf(c.yawRate) / 5.0))
		if not is_finite(most + c.x + c.y + c.z + c.qw):
			return [c, INF]
		wildest = maxf(wildest, most)
	return [c, wildest]


## How fast it still is after 0.2 s of all its brakes from 10 m/s, in the open.
func _locked(cls: String, s: CarSetup.Derived) -> float:
	var open := TrackColliders.new(PackedFloat64Array(), PackedFloat64Array())
	var c := CarPhysics.create_state(0.0, 0.0, 0.0)
	while c.forwardSpeed < 10.0:
		CarPhysics.step_car(c, 1.0, 0.0, 0.0, cls, DT, open, s)
	for i in roundi(0.2 / DT):
		CarPhysics.step_car(c, 0.0, 1.0, 0.0, cls, DT, open, s)
	return c.forwardSpeed


## How fast it still is after lifting off at 18 m/s, in the open.
func _coast(cls: String, s: CarSetup.Derived) -> float:
	var open := TrackColliders.new(PackedFloat64Array(), PackedFloat64Array())
	var c := CarPhysics.create_state(0.0, 0.0, 0.0)
	c.vx = 18.0
	for i in 400:
		CarPhysics.step_car(c, 0.0, 0.0, 0.0, cls, DT, open, s)
	return c.forwardSpeed


func _same(a: CarPhysics.State, b: CarPhysics.State) -> bool:
	return a.x == b.x and a.y == b.y and a.z == b.z and a.yawRate == b.yawRate and a.heading == b.heading


## Straight on, then steering and braking together: [the most the tail's out of line (degrees),
## how far the car's way turned in half a second, the most its front wheels were locked].
func _braking(cls: String, v: float, steer: float, brake: float, strength: float, values: Dictionary) -> Array:
	var setup: Dictionary = CarSetup.baseline(cls)
	setup.brakeStrength = strength
	var s := CarSetup.derive(setup, {CarPhysics.feel_of(cls): values})
	var c := CarPhysics.create_state(0, 0, 0)
	c.vx = v
	var g := TrackColliders.new(PackedFloat64Array(), PackedFloat64Array())
	var out := [0.0, 0.0, 0.0]
	for i in 250:
		CarPhysics.step_car(c, 0.0, brake, steer, cls, 0.002, g, s)
		if Vector2(c.vx, c.vy).length() > 1.0:
			out[0] = maxf(out[0], absf(rad_to_deg(wrapf(c.heading - atan2(c.vy, c.vx), -PI, PI))))
			out[1] = rad_to_deg(atan2(c.vy, c.vx))
		out[2] = maxf(out[2], c.lockF)
	return out


func _init() -> void:
	var base := CarSetup.default_setup()
	var standard := CarSetup.derive(base)
	var f := CarFeel.STANDARD
	_check(f.mass == CarPhysics.MASS and f.inertia == CarPhysics.INERTIA and f.roll_inertia == CarPhysics.ROLL_INERTIA and f.pitch_inertia == CarPhysics.PITCH_INERTIA \
		and f.max_steer == CarPhysics.MAX_STEER and f.shape == CarPhysics.SHAPE and f.load_sensitivity == CarPhysics.LOAD_SENSITIVITY and f.drag == 0.0058 \
		and f.rolling == CarPhysics.ROLLING and f.light_bounce == CarPhysics.LIGHT_BOUNCE and f.hard_bounce == CarPhysics.HARD_BOUNCE and f.pitch_share == 1.0 - CarPhysics.GEOMETRIC_PITCH \
		and CarFeel.STANDARD_FWD.share_front == CarPhysics.FWD_SHARE, "the sliders start from the numbers the website has too")

	# Each slider set to its standard number is the standard car, and moving it changes the drive.
	for car: String in CarFeel.CARS:
		var cls := Tester._class_for(car, "club")
		base = CarSetup.baseline(cls) if CarSetup.TWELFTHS.has(car) else CarSetup.default_setup() # (the 1:12 cars share settings, but not where they start)
		if CarSetup.TWELFTHS.has(car):
			base.lmp12.lmpRearDrag = 5.0 # (the GT12 starts with none, for its slider to change)
		standard = CarSetup.derive(base)
		var part := standard.of(car)
		var plain: CarPhysics.State = _drive(cls, standard, 1500)[0]
		var off := []
		var dead := []
		for d: Dictionary in CarFeel.FIELDS:
			if not CarFeel.has_car(d, car):
				continue
			var fresh := CarSetup.derive(base)
			var p := fresh.of(car)
			CarFeel.apply(p, {d.key: d[car]}, car)
			var got: CarPhysics.State = _drive(cls, fresh, 500)[0]
			var want: CarPhysics.State = _drive(cls, standard, 500)[0]
			if absf(got.x - want.x) + absf(got.y - want.y) + absf(got.heading - want.heading) > 1e-6:
				off.append(d.key)
			var most := CarFeel.limits(d, car)
			if most[0] > d[car] or most[1] < d[car]:
				off.append(d.key + " range")
			if d.key not in ["grass_drag", "grass_pull"] and _same(_drive(cls, CarSetup.derive(base, {car: {d.key: most[1]}}), 1500)[0], plain) \
					and _same(_drive(cls, CarSetup.derive(base, {car: {d.key: most[0]}}), 1500)[0], plain):
				# (the frontie's motor only spins its wheels with more pull, and the 1:5 car's brakes only lock with more push)
				var hard := func(v: float) -> CarPhysics.State: return _drive(cls, CarSetup.derive(base, {car: {("brakes" if d.key == "lock_grip" else "acceleration"): 250.0 if car in CarSetup.BELTED and d.key == "lock_grip" else 200.0, d.key: v}}), 1500)[0]
				if d.key == "drag_brake" and not is_equal_approx(_coast(cls, CarSetup.derive(base, {car: {d.key: most[0]}})), _coast(cls, standard)):
					continue # (the 1:5 car's engine only slows it while the clutch holds: faster than the box allows)
				if CarSetup.TWELFTHS.has(car) or d.key == "brakes": # (small and slow away, or quick, they can be stopped at a wall when the brakes come on)
					var room = close if d.group == 5 else TrackColliders.new(PackedFloat64Array(), PackedFloat64Array())
					var ends := [most[0], most[1]].map(func(v: float) -> CarPhysics.State: return _drive(cls, CarSetup.derive(base, {car: {d.key: v, "brakes": 300.0}}), 3000, false, room)[0]) \
							if d.key == "lock_grip" else [most[0], most[1]].map(func(v: float) -> CarPhysics.State: return _drive(cls, CarSetup.derive(base, {car: {d.key: v}}), 3000, false, room)[0])
					if not _same(ends[0], ends[1]):
						continue
					if d.key == "lock_grip": # (one that slows a lot off the power never locks up in that drive: straight from speed, then)
						ends = [most[0], most[1]].map(func(v: float) -> float: return _locked(cls, CarSetup.derive(base, {car: {d.key: v, "brakes": 300.0}})))
						if absf(ends[0] - ends[1]) > 0.05:
							continue
				if d.key not in ["spin_grip", "lock_grip"] or _same(hard.call(most[0]), hard.call(most[1])):
					dead.append(d.key)
		_check(off.is_empty(), "%s: every slider's standard number is the standard car %s" % [car, off])
		_check(dead.is_empty(), "%s: every slider does something %s" % [car, dead])
		if CarSetup.TWELFTHS.has(car): # (as it starts: its drag brake moves the back's hold off the power)
			part = CarSetup.derive(CarSetup.baseline(cls)).of(car)
		_check(is_equal_approx(part.h * 1000.0, CarFeel.field("cg_height")[car]) and absf((1.0 - part.a / part.L) * 100.0 - CarFeel.field("front_weight")[car]) < 0.01
			and absf(part.gripF.on * 100.0 - CarFeel.field("front_on")[car]) < 1e-6 and absf(part.gripF.off * 100.0 - CarFeel.field("front_off")[car]) < 1e-6
			and absf(part.gripR.on * 100.0 - CarFeel.field("rear_on")[car]) < 1e-6 and absf(part.gripR.off * 100.0 - CarFeel.field("rear_off")[car]) < 1e-6, "%s: the numbers shown are the car's real ones" % car)

	base = CarSetup.default_setup()
	standard = CarSetup.derive(base)
	var small := CarFeel.STANDARD_MTC
	_check(small.mass == CarFeel.field("mass").mtc and is_equal_approx(small.inertia * 1000.0, CarFeel.field("inertia_yaw").mtc) and is_equal_approx(small.roll_inertia * 1000.0, CarFeel.field("inertia_roll").mtc)
		and is_equal_approx(small.pitch_inertia * 1000.0, CarFeel.field("inertia_pitch").mtc) and small.share_front == CarPhysics.FWD_SHARE, "the MTC's start from its own weight")

	# One car's sliders leave the other alone, and other cars on the track too.
	var tuned := CarSetup.derive(base, {"fwd": {"mass": 2.0, "grip": 60.0}})
	_check(_same(_drive("club", tuned)[0], _drive("club", standard)[0]), "the frontie's sliders leave the touring car alone")
	_check(CarFeel.STANDARD.mass == 1.3 and CarFeel.STANDARD_FWD.mass == 1.3 and CarPhysics.create_state(0, 0, 0).feel.mass == 1.3, "and every other car")

	# Reports from before 28 Dec 2026 were made on the older frontie, F1 car and Formula Classic.
	for car: String in ["fwd", "f1", "classic"]:
		var now := CarFeel.from_older({"grip": 110.0, "mass": 1.0}, car, 1)
		_check(is_equal_approx(now.grip * CarFeel.WAS[car].by.grip, 110.0) and now.mass == 1.0 and now.servo_speed == 10.5 and CarFeel.from_older({}, car, 1).is_empty() \
			and CarFeel.from_older({"grip": 110.0}, car, CarFeel.BASE) == {"grip": 110.0}, "%s: an older report still drives as it did" % car)
		var e := Tester.clean_entry({"car": car, "values": {"grip": 110.0}})
		_check(Tester.clean_entry(e).values == e.values and e.values.size() > 5, "and is only brought up to date once")
	# The 1:5 changed after that (BASE 3).
	var five := CarFeel.from_older({"grip_rear": 120.0, "rc_rear": 3.0}, "tc5", 2)
	_check(is_equal_approx(five.grip_rear, 96.0) and is_equal_approx(five.grip_front * 1.21, 100.0) and five.rc_rear == 0.0 and five.pull_front == 60.0, "a 1:5's older report still drives as it did")
	_check(CarFeel.from_older({"grip": 110.0}, "tc5", 3) == {"grip": 110.0} and CarFeel.from_older({"grip": 110.0}, "f1", 2) == {"grip": 110.0}, "and newer ones are left alone, as are the other cars' since they changed")
	_check(CarFeel.from_older({"grip": 110.0}, "tc", 1) == {"grip": 110.0}, "a touring car's gets the newer car's brakes")

	# The Pro 17.5T is a Club car with these on Test mode's sliders, and nobody else's.
	var motors := CarPhysics.SPEED_CLASSES
	var pro: Dictionary = CarFeel.PRO.merged({"top_speed": 100.0 * motors.pro.maxSpeed / motors.club.maxSpeed, "acceleration": 100.0 * motors.pro.drive / motors.club.drive})
	var as_club = CarSetup.derive(base, {"tc": pro}).of("tc")
	var as_pro = standard.of("pro")
	var differs := func(x, y, but: Array) -> Array: # (their motors' pull in a bend is each class's own, CarPhysics.BENDS)
		return x.get_property_list().filter(func(q) -> bool: return q.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and q.type != TYPE_OBJECT and q.name not in but \
			and not (is_equal_approx(x.get(q.name), y.get(q.name)) if x.get(q.name) is float else str(x.get(q.name)) == str(y.get(q.name)))).map(func(q) -> String: return q.name)
	var odd: Array = differs.call(as_club, as_pro, ["maxSpeedFactor", "driveFactor"]) + differs.call(as_club.feel, as_pro.feel, [])
	_check(odd.is_empty(), "the Club Racer handles as the touring car did in Joe's report, on its own motor %s" % [odd])
	_check(not _same(_drive("pro", standard)[0], _drive("club", standard)[0]) and CarPhysics.car_of("pro") == "tc" and CarFeel.STANDARD.max_steer == CarPhysics.MAX_STEER, "and Club is as it was")
	_check(_same(_drive("club", CarSetup.derive(base, {"pro": {"grip": 60.0}}))[0], _drive("club", standard)[0])
		and _same(_drive("pro", CarSetup.derive(base, {"tc": {"grip": 60.0}}))[0], _drive("pro", standard)[0]), "each has its own sliders")
	_check(absf(CarPhysics.ahead_of("pro", standard) - standard.pro.L * 0.05) < 1e-6 and CarPhysics.ahead_of("club", standard) == 0.0 and CarPhysics.ahead_of("f1", standard) == 0.0, "it's drawn where its wheels are")

	# A touring car goes in straight: no spin on a lift or the brakes, and locked up it goes on.
	for cls in ["beginner", "club", "pro", "modified"]:
		var most := 0.0
		for v: float in [6.0, 9.0, 12.0, 15.0]:
			for lock: float in [0.3, 0.5, 1.0]:
				for brake: float in [0.0, 0.5, 1.0]:
					most = maxf(most, _braking(cls, v, lock, brake, 60.0, {})[0])
		_check(most < 15.0, "%s: the back stays in line lifting and braking (%.1f degrees at most)" % [cls, most])
		var free := _braking(cls, 9.0, 0.6, 0.0, 100.0, {})
		var locked := _braking(cls, 9.0, 0.6, 1.0, 100.0, {"brakes": 300.0})
		_check(locked[2] > 0.9 and locked[0] < 15.0 and absf(locked[1]) < absf(free[1]) * 0.25, "%s: locked up, it goes straight on (%.0f degrees of turn, not %.0f)" % [cls, locked[1], free[1]])
	for key in ["top_speed", "acceleration", "punch", "brakes"]:
		_check(CarFeel.limits(CarFeel.field(key), "tc")[1] == 300.0 and CarFeel.limits(CarFeel.field(key), "pro")[1] == 300.0, "%s goes to 300%%" % key)

	# The effects point the way the page says.
	var slow: CarPhysics.State = CarPhysics.create_state(0, 0, 0)
	var quick: CarPhysics.State = CarPhysics.create_state(0, 0, 0)
	var open := TrackColliders.new(PackedFloat64Array(), PackedFloat64Array())
	var heavy := CarSetup.derive(base, {"tc": {"inertia_yaw": 30.0}})
	for i in 530:
		CarPhysics.step_car(slow, 0.5, 0.0, 1.0 if i > 500 else 0.0, "club", DT, open, heavy)
		CarPhysics.step_car(quick, 0.5, 0.0, 1.0 if i > 500 else 0.0, "club", DT, open, standard)
	_check(slow.yawRate < quick.yawRate * 0.8, "more turning inertia starts turning more slowly (%.1f against %.1f rad/s)" % [slow.yawRate, quick.yawRate])

	# Anything a tester can do, with any setup sheet, never breaks the physics.
	seed(5)
	var worst := 0.0
	var broke := 0
	var fields := Tester._setup_fields()
	for n in 60:
		var car: String = CarFeel.CARS[n % 4]
		var v := {}
		for d: Dictionary in CarFeel.FIELDS:
			if CarFeel.has_car(d, car):
				v[d.key] = [d.min, d.max][randi() % 2] if n < 45 else randf_range(d.min, d.max)
		var sheet := {}
		for d in fields:
			for axle: String in (["front.", "rear."] if d.get("axle", false) else [""]):
				sheet[axle + d.key] = d.options[randi() % d.options.size()].value if d.has("options") else [d.min, d.max][randi() % 2]
		var r := _drive(Tester._class_for(car, "modified"), CarSetup.derive(Tester.with_changes(sheet), {car: CarFeel.clean(v, car)}), 1500)
		if r[1] > 60.0:
			broke += 1
			print("      wild: ", car, " ", r[1], " ", v)
		else:
			worst = maxf(worst, r[1])
	_check(broke == 0, "60 cars at the ends of the sliders all stay in one piece (wildest %.0f)" % worst)

	# Saving and reports.
	var t := Tester.new()
	t.path = "user://tester_test.json"
	t.car = "fwd"
	t.set_value("mass", 1.5)
	t.set_value("front_on", -25.5)
	t.set_value("drive_front", 20.0) # not on this car
	t.set_value("grip", 9999.0)
	t.set_value("punch", 100.0) # the standard number
	_check(t.values.fwd == {"mass": 1.5, "front_on": -25.5, "grip": 160.0}, "sliders keep to their range and their car")
	t.names.fwd = "Tail/happy: 1"
	t.notes.fwd = "Pushes wide é"
	var sheet := base.duplicate(true)
	sheet.front.spring = 2.8
	sheet.caster = 6.0
	t.save_current(sheet)
	var again := Tester.new()
	again.path = t.path
	again.load_from_disk()
	_check(again.values == t.values and again.saved.size() == 1 and again.car == "fwd", "they're there next time")
	var text := t.report(sheet, "Frontie (17.5T)", "1.2.3", 9.876, "Sample")
	_check(text.contains("Weight of the car: 1.50 kg (standard 1.30 kg)") and text.contains("front spring: 2.8") and text.contains("9.876"), "a report says what changed in plain words")
	var sent := t.sent(sheet, "Frontie (17.5T)", "1.2.3", "6.8", {"best": 9.876, "laps": 4, "track": "cmcc", "title": "Colchester"})
	var mass: Dictionary = sent.moved.filter(func(m: Dictionary) -> bool: return m.key == "mass")[0]
	_check(sent["class"] == "frontie" and sent.moved.size() == 3 and mass.value == 1.5 and mass.standard == 1.3 and mass.span > 0.0 and mass.label == "Weight of the car"
		and sent.setup["front.spring"] == 2.8 and sent.best == 9.876 and sent.drives == "6.8", "one that's sent says what was standard too")
	_check(t.sent(sheet, "", "", "1.1", {}).best == null, "with no lap if there wasn't one")
	var folded := ""
	for i in text.length():
		folded += text[i] + ("\r\n" if i % 60 == 59 and i > text.rfind("RCTEST1:") + 8 and i < text.length() - 6 else "")
	for way: String in [text, "Hi\n> " + folded + "\nbye"]:
		var e := Tester.read_report(way)
		var u := Tester.new()
		u.path = t.path
		var back: Dictionary = u.use(e) if not e.is_empty() else {}
		_check(not e.is_empty() and e.values == t.values.fwd and e.notes == "Pushes wide é" and u.car == "fwd" and back.front.spring == 2.8 and back.caster == 6.0, "and can be pasted back in")
	_check(CarSetup.for_class(Tester.with_changes({"tyre": "soft"}, "club"), "club").shoreRear == 24.0 and CarSetup.for_class(Tester.with_changes({"tc5.tyreFront": "hard"}, "tc5"), "tc5").tc5.shoreFront == 46.0, "an older one's soft and hard tyres are the ones they were")
	for bad: String in ["", "hello", "RCTEST1:", "RCTEST1:%%%:END", "RCTEST1:AAAA:END", "RCTEST1:" + Marshalls.utf8_to_base64("[1,2]") + ":END"]:
		_check(Tester.read_report(bad).is_empty(), "nonsense is turned away (%s)" % bad.left(20))
	var nasty := Tester.read_report("RCTEST1:" + Marshalls.utf8_to_base64(JSON.stringify({"car": 5, "class": [], "name": {}, "values": {"mass": "x", "grip": -1e300, "nope": 1}, "setup": {"tyre": "lava", "front.spring": "a", "caster": 1e9}})) + ":END")
	CarSetup.derive(Tester.with_changes(nasty.setup), {"tc": nasty.values})
	_check(nasty.car == "tc" and nasty.values == {"grip": 40.0} and not nasty.setup.has("tyre"), "made-up numbers are cleaned")
	var file := Tester.save_report(text, t.names.fwd, ProjectSettings.globalize_path("user://reports_test"))
	_check(file != "" and FileAccess.get_file_as_string(file) == text, "reports are kept as files")
	DirAccess.remove_absolute(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://reports_test"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(t.path))
	_own_setups()
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)


## Test mode's setups are its own: what's done in it doesn't reach the player's.
func _own_setups() -> void:
	var paths := CarPhysics.SPEED_CLASSES.keys().map(func(c: String) -> String: return TestMode.PATH % c)
	if paths.any(func(p: String) -> bool: return FileAccess.file_exists(p)):
		print("      (Test mode's setups not tried: there are real ones here)")
		return
	var own := CarSetup.baselines()
	own.club.punch = 3.0
	var mode := TestMode.new()
	var there := mode.enter(own)
	_check(mode.on and there.size() == own.size() and there.club.punch == 3.0, "Test mode starts from your own setups")
	there.club.punch = 9.0
	there.club.front.camber = -3.0
	mode.keep("club", there.club)
	var back := mode.leave()
	_check(not mode.on and back.club.punch == 3.0 and back.club.front.camber != -3.0, "and yours are as they were when you come out")
	var again := TestMode.new().enter(own)
	_check(again.club.punch == 9.0 and again.mtc == own.mtc, "but Test mode's are there next time")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TestMode.PATH % "club"))

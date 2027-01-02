## The 1:5 touring car: its engine, clutch, diff and brakes, how it handles, its sound and its shell.
##   godot --headless --path . --script res://tools/tc5_test.gd -- --liveries-dir=<somewhere>/tc5_test_liveries
extends SceneTree

const Assets = preload("res://scripts/assets.gd")
const Liveries = preload("res://scripts/liveries.gd")
const OnlineRace = preload("res://scripts/online/online_race.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const CarFeel = preload("res://scripts/car_feel.gd")
const CarVisual = preload("res://scripts/car_visual.gd")
const TrackColliders = preload("res://scripts/track_colliders.gd")
const DT := 1.0 / 500.0

var failed := 0
var open := TrackColliders.new([], []) # nothing to hit


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


## How much tighter (+) or wider (-) the bend gets 0.2 s after the throttle
## changes, and the biggest slide angle (degrees) in the 0.8 s after.
func _bend(cls: String, speed: float, steer: float, throttle: float, brake: float, s: CarSetup.Derived) -> Array:
	var c := CarPhysics.create_state(0.0, 0.0, 0.0)
	while c.forwardSpeed < speed:
		CarPhysics.step_car(c, 1.0, 0.0, 0.0, cls, DT, open, s)
	var sum := 0.0
	for i in 500:
		var e := speed - Vector2(c.vx, c.vy).length()
		sum += e * DT
		CarPhysics.step_car(c, clampf(e * 0.8 + sum * 2.0 + 0.2, 0.0, 1.0), 0.0, steer, cls, DT, open, s)
	var before := c.yawRate / Vector2(c.vx, c.vy).length()
	var after := 0.0
	var slide := 0.0
	for i in 400:
		CarPhysics.step_car(c, throttle, brake, steer, cls, DT, open, s)
		var v := Vector2(c.vx, c.vy)
		if i == 99:
			after = c.yawRate / v.length()
		if v.length() > 1.0:
			slide = maxf(slide, rad_to_deg(absf(angle_difference(v.angle(), c.heading))))
	return [after / before - 1.0, slide]


func _init() -> void:
	_run.call_deferred()


## Up to a speed in a straight line.
func _at(speed: float, s: CarSetup.Derived) -> CarPhysics.State:
	var c := CarPhysics.create_state(0.0, 0.0, 0.0)
	while c.forwardSpeed < speed:
		CarPhysics.step_car(c, 1.0, 0.0, 0.0, "tc5", DT, open, s)
	return c


## The default setup with some of its settings changed.
func _with(changes: Dictionary) -> CarSetup.Derived:
	var s := CarSetup.default_setup()
	s.tc5.merge(changes, true)
	return CarSetup.derive(s)


## Metres to stop from 14 m/s, and the most each end locks.
func _stop(s: CarSetup.Derived, brake: float) -> Array:
	var c := _at(14.0, s)
	var from := c.x
	var lock := [0.0, 0.0]
	for i in 4000:
		CarPhysics.step_car(c, 0.0, brake, 0.0, "tc5", DT, open, s)
		lock = [maxf(lock[0], c.lockF), maxf(lock[1], c.lock)]
		if c.forwardSpeed < 0.1:
			break
	return [c.x - from, lock[0], lock[1]]


func _run() -> void:
	var s := CarSetup.derive(CarSetup.default_setup())
	var f := s.tc5
	for at: Array in [[6.0, 1.0], [9.0, 0.8], [13.0, 0.5]]:
		var on := _bend("tc5", at[0], at[1], 0.5, 0.0, s)
		var off := _bend("tc5", at[0], at[1], 0.0, 0.0, s)
		var brake := _bend("tc5", at[0], at[1], 0.0, 0.4, s)
		_check(maxf(maxf(on[1], off[1]), brake[1]) < 25.0, "at %.0f m/s it doesn't spin on part throttle, off it or braking gently (%d°, %d°, %d°)" % [at[0], roundi(on[1]), roundi(off[1]), roundi(brake[1])])
	# What its two test drivers cured (28 Dec 2026).
	var floored := _bend("tc5", 11.0, 0.5, 1.0, 0.0, s)
	_check(floored[1] < 15.0, "nor floored in the middle of a corner (%d°)" % roundi(floored[1]))
	_check(absf(f.a + f.b - 0.52) < 1e-6 and f.feel.mass > 9.0 and f.petrol and not f.pan and not s.petrol, "a 10 kg car, 520 mm between its axles")
	for mm: int in [500, 505, 510, 520]:
		var w := _with({"longBase": mm}).tc5
		_check(absf(w.a + w.b - mm / 1000.0) < 1e-6, "or %d" % mm)
	var c := CarPhysics.create_state(0.0, 0.0, 0.0)
	for i in 1500:
		CarPhysics.step_car(c, 0.0, 0.0, 0.0, "tc5", DT, open, s)
	_check(c.wheels_down == 4 and absf(c.z - f.h) < 0.001 and absf(c.pitch) < 0.01, "it sits level on its wheels at its ride height (%.1f mm out)" % ((c.z - f.h) * 1000.0))
	c = CarPhysics.create_state(0.0, 0.0, 0.0)
	for i in 10000:
		CarPhysics.step_car(c, 1.0, 0.0, 0.0, "tc5", DT, open, s)
	_check(c.forwardSpeed * 3.6 > 90.0 and c.forwardSpeed * 3.6 < 98.0, "flat out at %.0f km/h" % (c.forwardSpeed * 3.6))

	print("brakes")
	var usual := _stop(s, 1.0)
	var front := _stop(_with({"brakeBias": 85, "discBrake": 90.0}), 1.0)
	var back := _stop(_with({"brakeBias": 35, "discBrake": 90.0}), 1.0)
	_check(usual[1] < 0.5 and usual[2] < 0.5, "all four discs stop it from 50 km/h in %.1f m without locking" % usual[0])
	_check(front[1] > 0.9 and front[2] < 0.1, "too much on the front locks the front wheels (%.1f m)" % front[0])
	_check(back[2] > 0.9 and back[1] < 0.1, "too much on the back locks the back ones (%.1f m)" % back[0])
	var spin := _bend("tc5", 11.0, 0.5, 0.0, 1.0, _with({"brakeBias": 35, "discBrake": 90.0}))
	_check(spin[1] > 40.0, "which spins it in a corner (%d°)" % roundi(spin[1]))

	print("clutch, gears and diff")
	var after := {}
	for spring: String in ["low", "medium", "high"]:
		for shoes: String in ["mixed", "aluminium"]:
			c = CarPhysics.create_state(0.0, 0.0, 0.0)
			var d := _with({"clutchSpring": spring, "clutchShoes": shoes, "trackGrip": "high"})
			for i in 400:
				CarPhysics.step_car(c, 1.0, 0.0, 0.0, "tc5", DT, open, d)
			after[spring + " " + shoes] = c.forwardSpeed
	_check(after["low mixed"] < after["medium mixed"] and after["medium mixed"] < after["high mixed"] and after["medium mixed"] < after["medium aluminium"], "the clutch: harder launches from low to high, and with aluminium shoes %s" % after)
	_check(_with({"firstGear": 35}).tc5.maxSpeedFactor > 1.02 and _with({"firstGear": 33}).tc5.maxSpeedFactor < 0.98 and _with({"secondGear": 25}).tc5.maxSpeedFactor > 1.03, "more teeth, a higher top speed")
	var locks := []
	for pads: Array in [["rain", 1], ["wet", 1], ["low", 2], ["medium", 2], ["medium", 3]]:
		locks.append(_with({"diffPads": pads[0], "diffRamp": pads[1]}).tc5.lsdOn)
	_check(locks[0] < 0.1 and range(4).all(func(i: int) -> bool: return locks[i] < locks[i + 1]) and locks[2] == 0.35 and locks[3] == 0.55 and locks[4] == 0.8, "the diff: from nearly open in the rain to tight for high grip %s" % [locks])
	_check(CarSetup.for_class({"tc5": {"diffPads": "wet", "diffRamp": 3.0}}, "tc5").tc5.diffRamp == 1.0 and CarSetup.for_class({"tc5": {"diffPads": "low", "diffRamp": 3.0}}, "tc5").tc5.diffRamp == 3.0, "rain and wet are only on ramp 1")
	var thick := _with({"diffFluid": "thick"}).tc5
	_check(thick.lsdOn > f.lsdOn and thick.lsdOff > f.lsdOff, "the thicker fluid drags more, pulling or not")
	_check(_with({"diffRamp": 3}).tc5.lsdOn > f.lsdOn and f.lsdOn > _with({"diffRamp": 1}).tc5.lsdOn, "and a steeper ramp squeezes it harder")
	var idle := CarPhysics.engine_revs(0.0, 0.0, 20.0, 12000.0)
	_check(idle < 4000.0 and CarPhysics.engine_revs(1.0, 1.0, 20.0, 12000.0) == 12000.0 and CarPhysics.engine_revs(20.0, 1.0, 20.0, 12000.0) == CarPhysics.TOP_REVS, "the engine ticks over, waits for the clutch, then goes with the wheels")

	print("tyres")
	_tyres("tc5")
	print("older setups")
	var old: Dictionary = CarSetup.for_class({"car": "tc5", "tc5": {"oilFront": 500.0, "oilRear": 450.0, "diffPads": "high", "diffRamp": 1.0, "camberFront": -4.0, "shoreRear": 50.0}}, "tc5").tc5
	_check(old.oilFront == 3000.0 and old.oilRear == 3000.0 and old.diffPads == "medium" and old.diffRamp == 3.0 and old.camberFront == -2.0 and old.shoreRear == 46.0 and old.tread == "slick", "an older setup gets the nearest to what it had")
	_check(CarSetup.for_class({"tc5": {"oilFront": 1000.0}}, "tc5").tc5.oilFront == 6000.0 and CarSetup.for_class({"tc5": {"oilFront": 1000.0, "tread": "semi"}}, "tc5").tc5.oilFront == 1000.0, "1,000 oil is told from the old 1,000")
	_check(CarSetup.for_class(CarSetup.for_class({"tc5": old}, "tc5"), "tc5").tc5 == old, "and it only happens once")
	var report: Dictionary = load("res://scripts/tester.gd").with_changes({"tc5.oilFront": 250.0, "tc5.diffPads": "high"}, "tc5").tc5
	_check(report.oilFront == 1500.0 and report.diffPads == "medium" and report.diffRamp == 3.0, "and so does an older test report")
	var shared: Dictionary = load("res://scripts/shared_replay.gd").setup_of({"name": "x", "tc5": {"oilFront": 250.0, "diffPads": "high", "shoreFront": 50.0}}, "tc5").tc5
	_check(shared.oilFront == 1500.0 and shared.diffPads == "medium" and shared.diffRamp == 3.0 and shared.shoreFront == 46.0, "and an older shared setup")

	print("grass")
	var field := Ground.new()
	field.grass = true
	field.hold = 0.38 # (as a track's: GRASS_DRAG, GRASS_GRIP, GRASS_SPIN in outdoor_track.gd)
	field.grip = 0.8 * 0.38
	open.terrain = field
	for id: String in ["tc5", "hatch5", "tour5"]:
		var off := CarPhysics.create_state(0.0, 0.0, 0.0)
		for i in 1000:
			CarPhysics.step_car(off, 0.6, 0.0, 0.0, id, DT, open, CarSetup.derive(CarSetup.baseline(id)))
		_check(off.forwardSpeed > 1.2 and off.forwardSpeed < 6.0, "%s drives off the grass, slowly (%.1f m/s after 2 s)" % [id, off.forwardSpeed])
	open.terrain = null

	print("holes, shims and weights")
	var holes: Dictionary = CarSetup.for_class({"tc5": {"shockFront": "upright", "shockRear": "inclined", "rollFront": 3.0, "rollRear": 0.0, "ballastFront": 150.0, "ballastRear": 200.0, "barFront": 0.0, "barRear": 5.0, "casterFront": 7.0}}, "tc5")
	var h: Dictionary = holes.tc5
	_check([h.shockLowFront, h.shockTopRear, h.shimA, h.shimB, h.hubRear, h.weightA, h.weightD, h.weightE, h.barFront, h.barRear] == [2.0, 1.0, 6.0, 3.0, "low", 150.0, 100.0, 100.0, 5.5, 4.5] and not h.has("rollFront") and not h.has("ballastRear"), "an older setup gets the nearest holes, shims and weights")
	_check(CarSetup.for_class(holes, "tc5") == holes, "once only")
	_check(CarSetup.derive(holes).tc5.hrf > f.hrf + 0.005, "and leans as it did")
	_check(_with({"shockTopFront": 3.0}).tc5.kWheelF < f.kWheelF and _with({"shockLowRear": 2.0}).tc5.kWheelR > f.kWheelR and _with({"shockTopRear": 6.0}).tc5.cWheelR > f.cWheelR, "an upright shock is stiffer")
	_check(_with({"barHoleFront": 4.0}).tc5.kBarF > f.kBarF and _with({"barHoleRear": 1.0}).tc5.kBarR < f.kBarR, "further out, a bar does more")
	_check(_with({"shimA": 6.0}).tc5.hrf > f.hrf and _with({"shimB": 3.0, "shimC": 3.0}).tc5.hrf > f.hrf and _with({"hubRear": "low"}).tc5.hrr < f.hrr and _with({"plateRear": 2.0}).tc5.hrr > f.hrr, "the shims move the roll centres")
	_check(_with({"shimC": 3.0}).tc5.antiDiveFactor < 1.0 and _with({"shimB": 3.0}).tc5.antiDiveFactor > 1.0, "and how much it dives")
	_check(absf(_with({"spacerFront": 0.0}).tc5.tf - f.tf + 0.004) < 1e-6 and _with({"steerHole": 3.0}).tc5.steerRate < f.steerRate, "spacers widen it, and the steering arm's holes slow it")
	_check(_with({"weightA": 300.0}).tc5.b > f.b and _with({"weightC": 150.0}).tc5.b < f.b and _with({"weightD": 100.0, "weightE": 100.0}).tc5.offside == 0.0 and _with({"weightD": 100.0}).tc5.offside > 0.0, "weights go where they are")
	var right := _bend("tc5", 9.0, 0.5, 0.4, 0.0, _with({"weightD": 150.0}))
	var left := _bend("tc5", 9.0, -0.5, 0.4, 0.0, _with({"weightD": 150.0}))
	_check(right[1] < 10.0 and left[1] < 10.0, "one on one side doesn't upset it")
	var diagram: Script = load("res://scripts/setup_diagram.gd")
	var drawn: Array = CarSetup.DEFAULT_SETUP.tc5.keys().filter(func(k: String) -> bool: return not k.begins_with("tyre") and not k.ends_with("For"))
	for id: String in ["hatch5", "tour5"]:
		drawn.append_array(CarSetup.DEFAULT_SETUP[id].keys().filter(func(k: String) -> bool: return not k.begins_with("tyre") and not k.ends_with("For")))
	_check(drawn.all(func(k: String) -> bool: return diagram.HOLES.has(k) or diagram.PARTS.has(k)), "the diagram shows them all %s" % [drawn.filter(func(k: String) -> bool: return not diagram.HOLES.has(k) and not diagram.PARTS.has(k))])

	print("setup")
	var most := 0.0
	for speed: float in [8.0, 13.0, 18.0]:
		for steer: float in [-1.0, 1.0]:
			c = _at(speed, s)
			for i in 1000:
				CarPhysics.step_car(c, 0.4, 0.0, steer * (1.0 if i % 400 < 200 else -1.0), "tc5", DT, open, s)
				most = maxf(most, absf(c.roll))
	_check(rad_to_deg(most) < 25.0, "it doesn't roll over when thrown from side to side (leans %.0f°)" % rad_to_deg(most))
	_check(c.sph.size() == 16 * 4 and c.reach > 0.5, "and it has its own bumpers and wheels to hit things with")
	var touring := CarSetup.default_setup()
	touring.front.spring = 3.4
	touring.brakeStrength = 30.0
	touring.punch = 9.0
	var same := CarSetup.derive(touring).tc5
	_check(same.kWheelF == f.kWheelF and same.brakeDecel == f.brakeDecel and same.punchRate == f.punchRate, "a touring car's settings do nothing to it")
	var fitted := CarSetup.for_class(touring, "tc5")
	_check(fitted.punch == CarSetup.DEFAULT_SETUP.punch and fitted.tc5 == CarSetup.DEFAULT_SETUP.tc5 and not CarSetup.suits(touring, "tc5"), "an older setup loads with its own settings at their baseline")
	touring.car = "tc5"
	touring.tc5.diffPads = "wet"
	_check(CarSetup.for_class(JSON.parse_string(JSON.stringify(touring)), "tc5").tc5.diffPads == "wet" and CarSetup.suits(touring, "tc5") and CarSetup.for_class(touring, "club").tc5.diffPads == "medium", "its settings are saved, for it alone")
	# Every setting goes to the ends of its range without upsetting the car.
	var fields: Array = []
	for section: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/setup_fields.json")).sections:
		fields.append_array(section.fields.filter(func(x: Dictionary) -> bool: return x.get("tc5", false)))
	var keys: Array = CarSetup.DEFAULT_SETUP.tc5.keys().filter(func(k: String) -> bool: return not k.begins_with("tyre") and not k.ends_with("For")) # (those are for older versions)
	_check(fields.size() == keys.size() and fields.all(func(x: Dictionary) -> bool: return x.key in keys), "all %d are on its setup sheet" % fields.size())
	var bad: Array[String] = []
	for x: Dictionary in fields:
		for v in ([x.options[0].value, x.options[-1].value] if x.has("options") else [x.min, x.max]):
			var ds := _with({x.key: v})
			var e := CarPhysics.create_state(0.0, 0.0, 0.0)
			for i in 700:
				CarPhysics.step_car(e, 1.0 if i < 300 else 0.3, 0.0, 0.0 if i < 300 else 0.6, "tc5", DT, open, ds)
			if not is_finite(e.x) or e.wheels_down < 2 or absf(e.roll) > 0.12 or absf(e.z - ds.tc5.h) > 0.008 or e.forwardSpeed < 2.0:
				bad.append("%s %s" % [x.key, v])
	_check(bad.is_empty(), "each works at both ends of its range %s" % [bad])
	_check(CarFeel.field("mass").tc5 == f.feel.mass, "test mode starts from its own numbers")
	for x: Dictionary in CarFeel.FIELDS:
		var range := CarFeel.limits(x, "tc5")
		if CarFeel.has_car(x, "tc5") and (x.tc5 < range[0] or x.tc5 > range[1]):
			_check(false, "%s is outside its slider" % x.key)

	print("sound")
	var voice = load("res://scripts/petrol_voice.gd").new(44100.0)
	var loud := []
	for at: Array in [[55.0, 0.0], [290.0, 1.0]]:
		for i in 20:
			voice.render(4416, at[0], at[1], 20.0, 0.0, 0.0, 0.0, 1.0)
		var sum := 0.0
		var peak := 0.0
		for v: Vector2 in voice.render(22048, at[0], at[1], 20.0, 0.0, 0.0, 0.0, 1.0):
			sum += v.x * v.x
			peak = maxf(peak, absf(v.x))
		loud.append(sqrt(sum / 22048.0))
		_check(is_finite(sum) and peak < 1.0, "it never clips (%.2f)" % peak)
	_check(loud[0] > 0.005 and loud[1] > loud[0] * 3.0, "quiet ticking over, loud flat out %s" % [loud])

	var car := CarVisual.new()
	car.livery = "scarlet"
	root.add_child(car)
	await process_frame
	var count := car.get_child_count()
	for hi: bool in [false, true]:
		car.set_detail(hi)
		car.set_car("tc5")
		await process_frame
		_check(car.pivots.size() == 4 and absf(car.pivots[0].position.x - f.a) < 0.0005 and absf(car.pivots[2].position.x + f.b) < 0.0005, "its wheels are where the physics has them")
		_check(absf(car.pivot_heights[0] - f.wheel) < 0.0015 and absf(car.pivot_heights[2] - f.wheel) < 0.0015, "on wheels of its own")
		var wide := []
		for i in [0, 2]:
			var tyre := AABB()
			for mi: MeshInstance3D in Assets.meshes(car.spinners[i]):
				tyre = tyre.merge(mi.mesh.get_aabb()) if tyre.size != Vector3.ZERO else mi.mesh.get_aabb()
			_check(absf(tyre.size.y / 2.0 - car.pivot_heights[i]) < 0.0015, "which reach the ground")
			wide.append(tyre.size.z)
		_check(wide[1] > wide[0] + 0.002, "the back ones wider (%.0f and %.0f mm)" % [wide[0] * 1000.0, wide[1] * 1000.0])
		for part: Array in Liveries.stock_for("tc5"):
			for id: String in part[1]:
				car.set_livery(id)
				_check(car.livery == id and car._body_material.albedo_texture != null and car._body_material.albedo_texture.resource_path.ends_with("tc5_%s.jpg" % id), "it has %s paint" % id)
				_check(id in OnlineRace.LIVERY_IDS and CarVisual.LIVERY_BASES.has(id), "which goes online")
		var painted := 0
		for mi: MeshInstance3D in Assets.meshes(car._body):
			for i in mi.mesh.get_surface_count():
				painted += int(mi.get_surface_override_material(i) == car._body_material)
		_check(painted == 1, "one painted part (%d)" % painted)
		car.set_livery("apex")
		car.set_car("fwd")
		await process_frame
		_check(car.livery == "blaze", "the frontie can't wear the 1-5 Touring's own")
		car.set_car("tc5")
		await process_frame
		_check(car.livery == "apex", "which it has back afterwards")
		car.set_livery("scarlet")
		car.pose_wheels(0.2, 1.0, [0.0, 0.0, 0.0, 0.0])
		_check(car._chassis.size() == (6 if hi else 0), "its own chassis is there" if hi else "with no chassis under the game's body")
		if hi:
			_check(absf(car._steer_link.position.z) > 0.003, "whose steering follows the wheels")
		car.set_wheelbase(0.5)
		_check(absf(car.pivots[0].position.x - car.pivots[2].position.x - 0.5) < 1e-4, "its wheels move for a shorter wheelbase")
		car.set_wheelbase(0.52)
		car.set_car("tc")
		car.set_detail(false)
		await process_frame
		_check(car.get_child_count() == count and car.livery == "scarlet", "back to the touring car, with nothing left over")
	car.set_car("tc5")
	_check(OnlineRace.CAR_IDS.find("tc5") == 5 and OnlineRace.LIVERY_IDS.find("speckle") == 27 and OnlineRace.LIVERY_IDS.find("ember") == 32 and OnlineRace.LIVERY_IDS.find("apex") == 37, "the older cars and liveries keep their places online")
	_check(not Liveries.fits("apex", "tc") and not Liveries.fits("apex", "f1") and not Liveries.fits("dart", "tc5") and not Liveries.fits("apex", "mtc") and Liveries.fits("apex", "tc5") and not Liveries.fits("midas", "tc5") and Liveries.is_stock("apex"), "its paint jobs are its own")

	_check(Liveries.folder().ends_with("tc5_test_liveries"), "(run with -- --liveries-dir=<somewhere>/tc5_test_liveries)")
	if Liveries.folder().ends_with("tc5_test_liveries"):
		var to := Liveries.install_template("tc5")
		_check(to.ends_with("1-5 Touring/Template"), "the template goes in its folder")
		var psd := FileAccess.get_file_as_bytes(to.path_join("1-5 Touring template.psd"))
		_check(psd.size() > 1000000 and psd.slice(0, 4).get_string_from_ascii() == "8BPS", "unpacked, a Photoshop file")
		_check(FileAccess.get_file_as_string(to.path_join("README.txt")).contains("1-5 Touring"), "with its instructions")
		var id := "custom:1-5 Touring/Template/Painted 1-5 Touring.png"
		_check(Liveries.fits(id, "tc5") and not Liveries.fits(id, "fwd") and not Liveries.fits(id, "tc") and not Liveries.fits(id, "mtc"), "its designs fit only it")
		car.set_detail(true)
		car.set_livery(id)
		_check(car.livery == id and car._body_material.albedo_texture == Liveries.texture(id), "the car wears one")
		_check(Liveries.guide_texture("tc5") != null, "the guide's there")
	car.queue_free()

	print("the Livery Viewer's body-off button")
	var viewer: Control = load("res://scripts/livery_viewer.gd").new()
	root.add_child(viewer)
	await process_frame
	for id: String in ["tc5"]:
		viewer.car = id
		viewer._car.set_car(id)
		viewer._body_button.pressed.emit()
		_check(viewer._car._body_off and viewer._body_button.text == "Put the body back on", "%s: it lifts the body off" % id)
		await create_timer(0.5).timeout
		var shown: Node3D = viewer._car
		_check(not shown._body.visible and shown._chassis.size() >= 6 and shown._chassis[0].visible and (shown._inside == null or not shown._inside.visible), "leaving the chassis")
		shown.set_livery("scarlet")
		shown._rebuild()
		_check(not shown._body.visible, "which stays bare when the car's rebuilt")
		viewer._body_button.pressed.emit()
		await create_timer(0.5).timeout
		_check(shown._body.visible and shown._body.position.y == 0.0 and not shown._body_off, "and puts it back where it was")
	viewer._body_button.pressed.emit()
	viewer._list.item_selected.emit(viewer._ids.find("scarlet"))
	_check(not viewer._car._body_off, "choosing a livery puts it back on")
	viewer.queue_free()
	await _outdoors_only()
	await process_frame
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)


## Grass everywhere, or nowhere.
class Ground:
	var grass := false
	var hold := 0.1
	var grip := 1.0
	var thick := false
	func height_at(_x: float, _y: float) -> float: return 0.0
	func ground(_x: float, _y: float, _vx: float, _vy: float) -> PackedFloat64Array: return PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	func grip_at(_x: float, _y: float) -> float: return grip
	func spin_grip_at(_x: float, _y: float) -> float: return 0.75
	func front_grip_at(_x: float, _y: float) -> float: return 1.0
	func drag_at(_x: float, _y: float) -> float: return hold if grass else 0.0


## The most it corners at (g) at 9 m/s with its tyres like that, and how far it leans when it's thrown about.
func _corner(cls: String, s: CarSetup.Derived, warm: float, dirty: float) -> Array:
	var c := _at(9.0, s)
	var most := 0.0
	for i in 500:
		c.warm = warm
		c.dirty = dirty
		CarPhysics.step_car(c, clampf((9.0 - c.forwardSpeed) * 0.8 + 0.25, 0.0, 0.7), 0.0, minf(1.0, i * DT / 0.6), cls, DT, open, s)
		if i > 350:
			most += absf(c.ay) / 9.81 / 149.0
	var lean := 0.0
	c = _at(13.0, s)
	for i in 1500:
		c.warm = warm
		CarPhysics.step_car(c, 0.5, 0.0, 1.0 if i % 400 < 200 else -1.0, cls, DT, open, s)
		lean = maxf(lean, rad_to_deg(absf(c.roll)))
	return [most, lean]


func _tyres(cls: String) -> void:
	var got := {}
	for grip: String in ["low", "medium", "high"]:
		for tread: String in ["slick", "semi"]:
			var s := CarSetup.default_setup()
			s.trackGrip = grip
			s[cls].tread = tread
			var d := CarSetup.derive(s)
			got[grip + " " + tread] = [_corner(cls, d, 1.0, 0.0), _corner(cls, d, 0.0, 0.0), _corner(cls, d, 1.0, 1.0)]
			print("  %s %s: warm %.2f g leaning %.1f, cold %.2f g, after the grass %.2f g" % [grip, tread, got[grip + " " + tread][0][0], got[grip + " " + tread][0][1], got[grip + " " + tread][1][0], got[grip + " " + tread][2][0]])
	_check(got["low semi"][1][0] > got["low slick"][1][0] * 1.03 and got["low semi"][0][0] > got["low slick"][0][0], "semi slicks grip better on a cold, slippery track")
	_check(got["medium slick"][0][0] > got["medium semi"][0][0], "slicks steer more once they're warm")
	_check(got["medium semi"][2][0] > got["medium slick"][2][0] * 1.03, "the grass spoils slicks more")
	_check(got["high semi"][0][1] > got["high slick"][0][1] * 1.5 and got["medium semi"][0][1] < got["medium slick"][0][1] * 1.3, "semi slicks grip roll where there's a lot of grip, and only there")
	var times := []
	for tread: String in ["slick", "semi"]:
		var s := CarSetup.default_setup()
		s[cls].tread = tread
		var d := CarSetup.derive(s)
		var on := Ground.new()
		open.terrain = on
		var c := CarPhysics.create_state(0.0, 0.0, 0.0)
		var t := 0.0
		while c.warm < 0.9 and t < 120.0:
			CarPhysics.step_car(c, clampf(10.0 - c.forwardSpeed, 0.0, 1.0), 0.0, 0.3 if int(t / 3.0) % 2 else -0.3, cls, DT, open, d)
			t += DT
		on.grass = true
		for i in 200:
			CarPhysics.step_car(c, 0.5, 0.0, 0.0, cls, DT, open, d)
		on.grass = false
		_check(c.dirty > 0.95, "a trip onto the grass covers them")
		var gone := 0.0
		while c.dirty > 0.0 and gone < 1000.0:
			CarPhysics.step_car(c, clampf(10.0 - c.forwardSpeed, 0.0, 1.0), 0.0, 0.0, cls, DT, open, d)
			gone += absf(c.forwardSpeed) * DT
		times.append([t, gone])
		open.terrain = null
	_check(times[0][0] > times[1][0] * 2.0 and times[0][0] > 15.0 and times[0][0] < 60.0, "semi slicks warm up much sooner (%.0f s, slicks %.0f s)" % [times[1][0], times[0][0]])
	_check(times[0][1] > 200.0 and times[1][1] < 100.0, "and are clean again sooner (%.0f m, slicks %.0f m)" % [times[1][1], times[0][1]])


## Joe's rule: the petrol cars are only for eight of the outdoor tracks.
func _outdoors_only() -> void:
	var hall := {"name": "Hall", "trackLength": 20.0, "trackWidth": 10.0, "pieces": []}
	var circuit: Dictionary = load("res://scripts/track_loader.gd").outdoor_tracks().filter(func(t) -> bool: return t.outdoor.contains("/cotswold/"))[0]
	_check(CarPhysics.class_on("tc5", circuit) == "tc5" and CarPhysics.class_on("tc5", hall) == "club", "it races outdoors, and is Novice indoors")
	_check(CarPhysics.SPEED_CLASSES.keys().all(func(c) -> bool: return c in CarSetup.BIG or CarPhysics.suits_track(c, hall)), "every other class goes indoors")
	var all: Array = load("res://scripts/track_loader.gd").outdoor_tracks()
	var at: Array = all.filter(func(t) -> bool: return CarPhysics.suits_track("tc5", t)).map(func(t) -> String: return t.outdoor.get_base_dir().get_file())
	var once := {}
	for t in at:
		once[t] = true
	at = once.keys()
	at.sort()
	_check(at == ["brookland", "cotswold", "craigavon", "crystal_palace", "homestead", "mendip", "snetterton", "stannes", "wombwell"] and CarPhysics.SPEED_CLASSES.keys().all(func(c) -> bool: return c in CarSetup.BIG or all.all(func(t) -> bool: return CarPhysics.suits_track(c, t))), "it's for Joe's eight tracks (%s), and every other class goes to them all" % [at])
	_check(CarPhysics.class_on("tc5", {"outdoor": {"track": "tibshelf"}, "pieces": null}) == "club" and CarPhysics.class_on("tc5", {"outdoor": {"track": "cotswold"}, "pieces": null}) == "tc5", "online rooms and their meetings too")
	var page = load("res://scripts/single_player_page.gd").new()
	page.local_tracks = [circuit, hall]
	page.prefs.speed_class = "tc5"
	root.add_child(page)
	await process_frame
	var asked: Array = []
	page.request.connect(func(what: String, arg) -> void:
		if what == "start":
			asked.append(arg.speed_class))
	page.refresh()
	for i in [0, 1, 0]:
		page._pick([circuit, hall][i])
		page._start_pressed()
		page._show_car()
		_check(page._type_cards[4].disabled == (i == 1) and page._type_cards[0].picked == (i == 1), "%s: %s" % ["indoors" if i else "outdoors", "it can't be picked" if i else "it's still picked"])
	_check(asked == ["tc5", "club", "tc5"], "and that's what starts (%s)" % [asked])
	page.queue_free()
	var board = load("res://scripts/leaderboard_page.gd").new()
	root.add_child(board)
	await process_frame
	_check(not board._classes.has("tc5") and board._classes.has("classic") and board._class.item_count == board._classes.size(), "the lap record boards, all indoor tracks, leave it out")
	board.queue_free()

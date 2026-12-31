## The LMP12, a 1:12 pan car: its size and gearing, how it handles, and its stand-in body.
##   godot --headless --path . --script res://tools/lmp12_test.gd
extends SceneTree

const Liveries = preload("res://scripts/liveries.gd")
const OnlineRace = preload("res://scripts/online/online_race.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const CarFeel = preload("res://scripts/car_feel.gd")
const CarVisual = preload("res://scripts/car_visual.gd")
const TrackColliders = preload("res://scripts/track_colliders.gd")
const Leaderboard = preload("res://scripts/leaderboard_page.gd")
const DT := 1.0 / 500.0

var failed := 0
var open := TrackColliders.new([], []) # nothing to hit


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _with(changes: Dictionary) -> CarSetup.Derived:
	var t := CarSetup.default_setup()
	t.lmp12.merge(changes, true)
	return CarSetup.derive(t)


func _up_to(cls: String, speed: float, s: CarSetup.Derived) -> CarPhysics.State:
	var c := CarPhysics.create_state(0.0, 0.0, 0.0)
	for i in 10000:
		if c.forwardSpeed >= speed:
			break
		CarPhysics.step_car(c, 1.0, 0.0, 0.0, cls, DT, open, s)
	return c


## How much tighter (+) or wider (-) the bend gets 0.2 s after the throttle
## changes, and the biggest slide angle (degrees) in the 0.8 s after.
func _bend(cls: String, speed: float, steer: float, throttle: float, brake: float, s: CarSetup.Derived) -> Array:
	var c := _up_to(cls, speed, s)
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


## The most it corners at (g), held at that speed.
func _corner(cls: String, speed: float, s: CarSetup.Derived) -> float:
	var most := 0.0
	for steer: float in [0.4, 0.6, 0.8, 1.0]:
		var c := _up_to(cls, speed, s)
		var sum := 0.0
		var g := 0.0
		for i in 750:
			var e := speed - Vector2(c.vx, c.vy).length()
			sum += e * DT
			CarPhysics.step_car(c, clampf(e * 0.8 + sum * 2.0 + 0.2, 0.0, 1.0), 0.0, steer, cls, DT, open, s)
			if i >= 500:
				g += absf(c.yawRate) * Vector2(c.vx, c.vy).length() / 9.81 / 250.0
		most = maxf(most, g)
	return most


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var s := CarSetup.derive(CarSetup.default_setup())
	var l := s.lmp12
	print("its size and gearing")
	_check(absf(l.L - 0.2) < 1e-6 and absf(l.tf + CarSetup.CARS.lmp12.tyre - 0.172) < 1e-6 and absf(l.tr + CarSetup.CARS.lmp12.tyre_back - 0.172) < 1e-6, "200 mm wheelbase, 172 mm wide")
	_check(l.feel.mass == 0.87 and absf(l.wheel - 0.02025) < 1e-9 and absf(l.wheel_back - 0.02075) < 1e-9 and l.pan, "870 g on 40.5 and 41.5 mm tyres, a pan car")
	_check(absf(CarSetup.lmp12_rollout(CarSetup.DEFAULT_SETUP.lmp12) - 66.9) < 0.05, "39/76 is a 66.9 mm rollout (%.2f)" % CarSetup.lmp12_rollout(CarSetup.DEFAULT_SETUP.lmp12))
	var top: float = CarPhysics.SPEED_CLASSES.lmp12.maxSpeed
	_check(absf(top - 4100.0 * CarPhysics.SPEED_CLASSES.lmp12.volts / 60.0 * CarSetup.lmp12_rollout(CarSetup.DEFAULT_SETUP.lmp12) / 1000.0) < 1e-6 and l.maxSpeedFactor == 1.0, "which its top speed is worked out from (%.0f km/h)" % (top * 3.6))
	_check(absf(_with({"lmpPinion": 42.0}).lmp12.maxSpeedFactor - 42.0 / 39.0) < 1e-6 and absf(_with({"lmpRearSize": 40.0}).lmp12.maxSpeedFactor - 40.0 / 41.5) < 1e-6 and absf(_with({"lmpSpur": 80.0}).lmp12.maxSpeedFactor - 76.0 / 80.0) < 1e-6, "pinion, spur and worn rear tyres change it as they should")
	var worn := _with({"lmpFrontSize": 41.3}).lmp12
	_check(worn.maxSpeedFactor == 1.0 and absf(worn.wheel - 0.02065) < 1e-9 and worn.wheel_back == l.wheel_back and absf(_with({"lmpRearSize": 41.4}).lmp12.maxSpeedFactor - 41.4 / 41.5) < 1e-9, "the front ones don't, and are a size of their own")
	for sizes: Array in [[39.0, 46.0], [46.0, 39.0]]:
		var odd := _with({"lmpFrontSize": sizes[0], "lmpRearSize": sizes[1]})
		var level := CarPhysics.create_state(0.0, 0.0, 0.0)
		for i in 1500:
			CarPhysics.step_car(level, 0.0, 0.0, 0.0, "lmp12", DT, open, odd)
		_check(level.wheels_down == 4 and absf(level.pitch) < 0.01 and absf(level.z - odd.lmp12.h) < 0.0006, "it sits level on %.0f mm fronts and %.0f mm rears" % sizes)

	print("how it handles")
	var diff := _with({"lmpAxleDiff": 1000.0}).lmp12
	var last := INF
	var in_order := true
	for shore: float in CarSetup.SHORES:
		var on := _with({"lmpFrontTyre": shore}).lmp12
		in_order = in_order and on.gripF.mid < last and on.gripR.mid == l.gripR.mid
		last = on.gripF.mid
	_check(in_order, "each harder front tyre holds less, and leaves the back alone")
	var hard := _with({"lmpRearTyre": 38.0}).lmp12
	_check(absf(hard.gripR.mid / l.gripR.mid - 0.9646) < 0.001 and hard.cornerR > l.cornerR and hard.gripF.mid == l.gripF.mid, "38 shore rears hold 3.5% less than 35, and react sooner")
	var kept: Dictionary = CarSetup.for_class(JSON.parse_string('{"car": "lmp12", "lmp12": {"lmpFrontTyre": "soft", "lmpRearTyre": "hard"}}'), "lmp12").lmp12
	_check(kept.lmpFrontTyre == 32.0 and kept.lmpRearTyre == 38.0 and CarSetup.for_class({"lmp12": {"lmpFrontTyre": 45}}, "lmp12").lmp12.lmpFrontTyre == 45.0, "setups saved with soft, medium or hard still load")
	_check(l.rearLock == 1.0 and diff.rearLock < 0.2 and diff.gripF.mid > l.gripF.mid and diff.gripR.off < l.gripR.off and diff.yawDamping < l.yawDamping, "its axle is solid; a diff turns more freely, less steadily")
	var c := CarPhysics.create_state(0.0, 0.0, 0.0)
	for i in 1500:
		CarPhysics.step_car(c, 0.0, 0.0, 0.0, "lmp12", DT, open, s)
	_check(c.wheels_down == 4 and absf(c.z - l.h) < 0.0006 and absf(c.pitch) < 0.01, "it sits level on its wheels at its ride height (%.2f mm out)" % ((c.z - l.h) * 1000.0))
	var tops := {}
	var pull := {}
	for cls: String in ["mtc", "f1", "lmp12", "club"]:
		c = CarPhysics.create_state(0.0, 0.0, 0.0)
		for i in 5000:
			CarPhysics.step_car(c, 1.0, 0.0, 0.0, cls, DT, open, s)
			if i == 499:
				pull[cls] = c.forwardSpeed
		tops[cls] = c.forwardSpeed
		if cls == "lmp12":
			_check(absf(c.heading) < 0.001 and absf(c.z - l.h) < 0.003 and c.wheels_down == 4, "flat out it runs straight, pressed down %.1f mm by the air" % ((l.h - c.z) * 1000.0))
	print("      top %s m/s, after 1 s %s" % [tops, pull])
	_check(tops.lmp12 > tops.mtc and tops.lmp12 < tops.f1 * 1.2, "a little quicker in a straight line than the F1 car (%.0f km/h, F1 %.0f)" % [tops.lmp12 * 3.6, tops.f1 * 3.6])
	var g := {}
	for cls: String in ["club", "f1", "lmp12"]:
		g[cls] = _corner(cls, 6.0, s)
	_check(g.lmp12 > g.f1 and g.lmp12 > g.club and g.lmp12 < 2.0 * g.club, "it corners harder than either (%.2f g; F1 %.2f, Club %.2f)" % [g.lmp12, g.f1, g.club])
	for at: Array in [[3.0, 1.0], [4.5, 0.8], [6.0, 0.6], [8.0, 0.5]]:
		var on := _bend("lmp12", at[0], at[1], 1.0, 0.0, s)
		var off := _bend("lmp12", at[0], at[1], 0.0, 0.0, s)
		var brake := _bend("lmp12", at[0], at[1], 0.0, 0.5, s)
		_check(on[0] > -0.75 and on[0] < 0.35, "at %.1f m/s it follows its line on power (%d%%)" % [at[0], roundi(on[0] * 100)])
		_check(off[0] > -0.15 and off[0] < 1.0, "and off it (%d%%)" % roundi(off[0] * 100))
		_check(maxf(maxf(on[1], off[1]), brake[1]) < 25.0, "without spinning, half brake included (%d°, %d°, %d°)" % [roundi(on[1]), roundi(off[1]), roundi(brake[1])])
	c = _up_to("lmp12", 8.0, s)
	for i in 100:
		CarPhysics.step_car(c, 0.0, 0.5, 0.0, "lmp12", DT, open, s)
	_check(c.lock == 0.0, "half brake in a straight line doesn't lock the back")
	var lean := 0.0
	for speed: float in [4.0, 6.0, 9.0]:
		for steer: float in [-1.0, 1.0]:
			c = _up_to("lmp12", speed, s)
			for i in 1000:
				CarPhysics.step_car(c, 0.4, 0.0, steer * (1.0 if i % 300 < 150 else -1.0), "lmp12", DT, open, s)
				lean = maxf(lean, absf(c.roll))
	_check(rad_to_deg(lean) < 12.0, "it doesn't roll over when thrown from side to side (leans %.1f°)" % rad_to_deg(lean))
	# Into another car.
	var far := 0.0
	for hit: float in [2.0, 6.0]:
		var a := _up_to("lmp12", hit, s)
		var b := CarPhysics.create_state(a.x + 0.42, a.y + 0.03, PI)
		CarPhysics.fit_remote(b, "lmp12")
		for i in 500:
			CarPhysics.step_car(a, 0.0, 0.0, 0.0, "lmp12", DT, open, s)
			CarPhysics.collide_cars(a, b, false)
			far = maxf(far, maxf(absf(a.z), absf(a.yawRate) / 100.0))
		_check(is_finite(a.x) and is_finite(a.yawRate) and far < 0.6, "it survives hitting another at %.0f m/s" % hit)
	var other := CarPhysics.create_state(0.0, 0.0, 0.0)
	var usual := other.sph.duplicate()
	CarPhysics.fit_remote(other, "lmp12")
	_check(other.sph != usual and other.feel.mass == 0.87, "someone else's is its own size and weight too")

	print("its setup sheet")
	var sheet := preload("res://scripts/setup_sheet.gd").new()
	root.add_child(sheet)
	await process_frame
	sheet.set_setups(CarSetup.baselines())
	sheet.show_class("lmp12")
	for section: Dictionary in sheet.data.sections:
		for f: Dictionary in section.fields:
			if f.key == "lmpFrontSize":
				for i in 12:
					sheet._step(f, "lmp12", -1)
				_check(sheet._format(f, sheet.setup.lmp12.lmpFrontSize) == "39.3" and sheet.setup.lmp12.lmpFrontSize == 39.3 and sheet.setup.lmp12.lmpRearSize == 41.5, "tyres go down 0.1 mm at a time, front and rear apart")
				var row: Button = sheet._values["lmpFrontSize|lmp12"].get_parent().get_child(0)
				row.button_pressed = false
				row.button_down.emit()
				_check(sheet.setup.lmp12.lmpFrontSize == 39.2, "a press of the button is one step")
	sheet.queue_free()
	var keys: Array = CarSetup.DEFAULT_SETUP.lmp12.keys()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/setup_fields.json"))
	var fields: Array = []
	for section: Dictionary in data.sections:
		fields.append_array(section.fields.filter(func(x: Dictionary) -> bool: return x.get("lmp12", false)))
	_check(fields.size() == keys.size() and fields.all(func(x: Dictionary) -> bool: return x.key in keys), "all %d settings are on it" % fields.size())
	_check(keys.all(func(k: String) -> bool: return str(data.defaultSetup.lmp12[k]) == str(CarSetup.DEFAULT_SETUP.lmp12[k])), "with the same baseline")
	_check(fields.all(func(x: Dictionary) -> bool:
		var v = CarSetup.DEFAULT_SETUP.lmp12[x.key]
		return x.options.any(func(o) -> bool: return str(o.value) == str(v)) if x.has("options") else (v >= x.min and v <= x.max)), "which is in every range")
	var bad: Array[String] = []
	var idle: Array[String] = []
	var plain := CarPhysics.create_state(0.0, 0.0, 0.0)
	_drive(plain, s)
	for x: Dictionary in fields:
		var moved := false
		for v in ([x.options[0].value, x.options[-1].value] if x.has("options") else [x.min, x.max]):
			var ds := _with({x.key: v})
			var e := CarPhysics.create_state(0.0, 0.0, 0.0)
			_drive(e, ds)
			moved = moved or absf(e.x - plain.x) + absf(e.y - plain.y) > 1e-6
			if not is_finite(e.x) or e.wheels_down < 2 or absf(e.roll) > 0.1 or absf(e.z - ds.lmp12.h) > 0.004 or e.forwardSpeed < 2.0:
				bad.append("%s %s" % [x.key, v])
		if not moved:
			idle.append(x.key)
	_check(bad.is_empty(), "each works at both ends of its range %s" % [bad])
	_check(idle.is_empty(), "and every one changes something %s" % [idle])
	var mine := CarSetup.for_class({"car": "lmp12", "lmp12": {"lmpSideSpring": 1.0}, "pan": {"sideSpring": 2.3}, "punch": 9.0}, "lmp12")
	_check(mine.lmp12.lmpSideSpring == 1.0 and mine.pan.sideSpring == 0.8 and mine.punch == 9.0 and CarSetup.for_class(mine, "f1").lmp12.lmpSideSpring == 0.65, "its settings are its own")
	_check(CarSetup.suits(mine, "lmp12") and not CarSetup.suits(mine, "f1") and not CarSetup.suits({}, "lmp12"), "and saved for it alone")
	var wrong := CarFeel.FIELDS.filter(func(x: Dictionary) -> bool:
		var r := CarFeel.limits(x, "lmp12")
		return CarFeel.has_car(x, "lmp12") and (x.lmp12 < r[0] or x.lmp12 > r[1])).map(func(x: Dictionary) -> String: return x.key)
	_check(wrong.is_empty(), "every Test mode slider starts within its range %s" % [wrong])
	var pan := {"mass": l.feel.mass, "front_weight": 100.0 * l.b / l.L, "cg_height": l.h * 1000.0, "inertia_yaw": l.feel.inertia * 1000.0, "inertia_roll": l.feel.roll_inertia * 1000.0,
		"inertia_pitch": l.feel.pitch_inertia * 1000.0, "front_on": l.gripF.on * 100.0, "front_off": l.gripF.off * 100.0, "rear_on": l.gripR.on * 100.0, "rear_off": l.gripR.off * 100.0}
	_check(pan.keys().all(func(k: String) -> bool: return absf(float(CarFeel.field(k).lmp12) - pan[k]) < 0.001), "at the car's own numbers")

	print("its stand-in body")
	var car := CarVisual.new()
	car.livery = "scarlet"
	root.add_child(car)
	await process_frame
	var count := car.get_child_count()
	for hi: bool in [false, true]:
		car.set_detail(hi)
		car.set_car("lmp12")
		await process_frame
		_check(car.pivots.size() == 4 and absf(car.pivots[0].position.x - l.a) < 0.0005 and absf(car.pivots[2].position.x + l.b) < 0.0005 and absf(car.pivot_heights[0] - l.wheel) < 0.0005, "its wheels are where the physics has them")
		_check(car._chassis.size() == (8 if hi else 0) and (car._pod != null) == hi and (car._steer_link != null) == hi, "its own chassis is there, with a pod and track rods that move" if hi else "with no chassis under the game's body")
		for id: String in Liveries.STOCK:
			car.set_livery(id)
			_check(car.livery == id and car._body_material.albedo_texture != null and car._body_material.albedo_texture.resource_path.ends_with("lmp12_%s.jpg" % id), "it has %s paint" % id)
		car.set_livery("scarlet")
		car.set_car("tc")
		car.set_detail(false)
		await process_frame
		_check(car.get_child_count() == count, "back to the touring car, with nothing left over")
	car.queue_free()
	_check(OnlineRace.CAR_IDS.find("tc5") == 5 and OnlineRace.CAR_IDS.find("tour5") == 7 and OnlineRace.CAR_IDS.find("lmp12") == 8, "the older cars keep their places online")
	_check(not Liveries.fits("dart", "lmp12") and not Liveries.fits("custom:Mine.png", "lmp12") and Liveries.fits("blaze", "lmp12"), "it wears only the plain colours for now")
	var board := Leaderboard.new()
	_check(not board._classes.has("lmp12") and board._classes.has("f1"), "and its laps aren't on the leaderboards")
	board.free()
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)


func _drive(e: CarPhysics.State, s: CarSetup.Derived) -> void:
	for i in 1500:
		var on := i < 500
		CarPhysics.step_car(e, 1.0 if on else (0.4 if i < 1000 or i > 1200 else 0.0), 0.3 if i > 1100 and i < 1200 else 0.0, 0.0 if on else (0.7 if i < 1250 else -0.4), "lmp12", DT, open, s)

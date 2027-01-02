## The GT12, GT12 Evo, LMGT3 and Mini, 1:12 cars like the LMP12: their gearing, how they
## handle, their setup sheets and their stand-in bodies.
##   godot --headless --path . --script res://tools/gt12_test.gd
extends SceneTree

const Assets = preload("res://scripts/assets.gd")
const Liveries = preload("res://scripts/liveries.gd")
const OnlineRace = preload("res://scripts/online/online_race.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const CarFeel = preload("res://scripts/car_feel.gd")
const CarVisual = preload("res://scripts/car_visual.gd")
const SetupSheet = preload("res://scripts/setup_sheet.gd")
const TrackColliders = preload("res://scripts/track_colliders.gd")
const Leaderboard = preload("res://scripts/leaderboard_page.gd")
const DT := 1.0 / 500.0
const CARS := ["gt12", "gt12evo", "lmgt3", "mini"]

var failed := 0
var open := TrackColliders.new([], []) # nothing to hit


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _with(cls: String, changes: Dictionary) -> CarSetup.Derived:
	return CarSetup.derive(CarSetup.for_class({"car": cls, "lmp12": changes}, cls))


func _up_to(cls: String, speed: float, s: CarSetup.Derived) -> CarPhysics.State:
	var c := CarPhysics.create_state(0.0, 0.0, 0.0)
	for i in 10000:
		if c.forwardSpeed >= speed:
			break
		CarPhysics.step_car(c, 1.0, 0.0, 0.0, cls, DT, open, s)
	return c


## Square into a pipe at 2 m: how far back it comes, how fast, how deep it went and where it ended up.
func _square(wall: TrackColliders, cls: String, v: float, s: CarSetup.Derived) -> Dictionary:
	var c := CarPhysics.create_state(1.5, 0.0, 0.0)
	CarPhysics.fit_size(c, s.of(cls))
	var nose := 0.0
	for i in c.sph.size() / 4:
		nose = maxf(nose, c.sph[i * 4] + c.sph[i * 4 + 3])
	c.x = 1.967 - nose - 0.01
	c.vx = v
	var near := -INF
	var out := 0.0
	for i in 1500:
		CarPhysics.step_car(c, 0.0, 0.0, 0.0, cls, DT, wall, s)
		near = maxf(near, c.x)
		out = minf(out, c.vx)
	return {"back": near - c.x, "out": -out, "deep": near + nose - 1.967, "x": near}


## Into a pipe along y = 0 at that angle, and half a second on.
func _glance(pipe: TrackColliders, cls: String, degrees: float, v: float, throttle: float, s: CarSetup.Derived) -> CarPhysics.State:
	var c := CarPhysics.create_state(0.0, -0.14 - 0.17 * sin(deg_to_rad(degrees)), deg_to_rad(degrees))
	c.vx = v * cos(c.heading)
	c.vy = v * sin(c.heading)
	for i in 250:
		CarPhysics.step_car(c, throttle, 0.0, 0.0, cls, DT, pipe, s)
	return c


## Held at that speed in a bend, then the throttle and brake changed: [how much tighter
## (+) or wider (-) it goes, the biggest slide (degrees), and how hard it was cornering (g)].
func _bend(cls: String, speed: float, steer: float, throttle: float, brake: float, s: CarSetup.Derived) -> Array:
	var c := _up_to(cls, speed, s)
	var sum := 0.0
	var g := 0.0
	for i in 500:
		var e := speed - Vector2(c.vx, c.vy).length()
		sum += e * DT
		CarPhysics.step_car(c, clampf(e * 0.8 + sum * 2.0 + 0.2, 0.0, 1.0), 0.0, steer, cls, DT, open, s)
		if i >= 250: # (over half a second: it sways a little on its springs)
			g += absf(c.yawRate) * Vector2(c.vx, c.vy).length() / 9.81 / 250.0
	var v0 := Vector2(c.vx, c.vy).length()
	var before := c.yawRate / v0
	var after := 0.0
	var slide := 0.0
	for i in 400:
		CarPhysics.step_car(c, throttle, brake, steer, cls, DT, open, s)
		var v := Vector2(c.vx, c.vy)
		if i == 99:
			after = c.yawRate / v.length()
		if v.length() > 1.0:
			slide = maxf(slide, rad_to_deg(absf(angle_difference(v.angle(), c.heading))))
	return [after / before - 1.0, slide, g]


## Does it go over, thrown from one lock to the other, or held in a long corner?
func _rolls(cls: String, grip: String, its: Dictionary) -> bool:
	var setup := CarSetup.for_class({"car": cls, "trackGrip": grip, "lmp12": its}, cls)
	var s := CarSetup.derive(setup)
	for speed: float in [4.5, 5.0, 7.0, 9.0]:
		for lock: float in [0.6, 0.8, 1.0]:
			for held in [false, true]:
				var e := _up_to(cls, speed, s)
				var sum := 0.0
				for i in 700:
					var slow := speed - Vector2(e.vx, e.vy).length()
					sum += slow * DT
					CarPhysics.step_car(e, clampf(slow * 0.8 + sum * 2.0 + 0.2, 0.0, 1.0) if held else 0.35, 0.0, lock if held or i < 300 else -lock, cls, DT, open, s)
					if absf(e.roll) > 0.6:
						return true
	return false


func sizes_from_39(data: Dictionary) -> bool:
	for section: Dictionary in data.sections:
		for f: Dictionary in section.fields:
			if f.key in ["lmpFrontSize", "lmpRearSize"] and not (["lmp12"] + CARS).all(func(c: String) -> bool: return CarSetup.field_for(f, c).min == 39):
				return false
	return true


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var all := CarSetup.derive_all(CarSetup.baselines())
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/setup_fields.json"))
	var sheet := SetupSheet.new()
	root.add_child(sheet)
	await process_frame
	sheet.set_setups(CarSetup.baselines())
	sheet.show_class("miniclub")
	for f: Dictionary in data.sections[-1].fields:
		if f.key == "lmpPinion":
			sheet._step(f, CarSetup.parts(f)[0], -1)
	_check(sheet._rollout.text == "79.5" and sheet._rollout.get_theme_color("font_color") == SetupSheet.CHANGED, "a tooth less, and the rollout goes with it (%s mm)" % sheet._rollout.text)
	sheet.show_class("club")
	_check(not sheet._rollout.is_visible_in_tree(), "the touring cars have none to show")
	sheet.set_setups(CarSetup.baselines())
	var pull := {}
	var tops := {}
	var corner := {}
	for cls: String in ["lmp12", "gt12", "gt12evo", "lmgt3", "mini"]:
		var c := CarPhysics.create_state(0.0, 0.0, 0.0)
		for i in 5000:
			CarPhysics.step_car(c, 1.0, 0.0, 0.0, cls, DT, open, all[cls])
			if i == 499:
				pull[cls] = c.forwardSpeed
		tops[cls] = c.forwardSpeed
		corner[cls] = _bend(cls, 6.0, 0.8, 1.0, 0.0, all[cls])[2]
	_check(pull.values().min() > 7.0, "they take off hard: %.1f m/s or more after a second" % pull.values().min())
	print("      top %s m/s, after 1 s %s, cornering %s g" % [tops, pull, corner])
	_check(tops.gt12 / tops.lmp12 > 0.94 and tops.gt12 / tops.lmp12 < 0.99, "the LMP12 only pulls away from a GT12 a little on a straight")
	_check(pull.gt12 < pull.lmp12 and tops.gt12 < tops.lmp12, "17.5 turns on one cell is slower than the LMP12's 13.5")
	_check(tops.lmgt3 < tops.lmp12 and absf(pull.lmgt3 / pull.lmp12 - 1.0) < 0.1, "25.5 on two gets away like it, and isn't as fast")
	_check(corner.gt12 < corner.lmp12 and corner.lmgt3 < corner.lmp12, "and neither corners as hard")
	_check(absf(corner.gt12evo / corner.lmgt3 - 1.0) < 0.06 and absf(corner.gt12 / corner.lmgt3 - 1.0) < 0.06 and corner.mini < corner.lmp12, "the GT12, the Evo and the LMGT3 corner alike; the Mini not as hard as the LMP12")
	for cls: String in CARS:
		print(cls)
		var s: CarSetup.Derived = all[cls]
		var l := s.of(cls)
		var base: Dictionary = CarSetup.baseline(cls)
		var rollout := CarSetup.lmp12_rollout(base.lmp12)
		var info: Dictionary = CarPhysics.SPEED_CLASSES[cls]
		_check(absf(rollout - {"gt12": 65.2, "gt12evo": 83.3, "lmgt3": 69.3, "mini": 76.0}[cls]) < 0.05, "its rollout is %.1f mm" % rollout)
		_check(absf(info.maxSpeed - info.kv * info.volts / 60.0 * rollout / 1000.0) < 1e-6 and absf(l.maxSpeedFactor - 1.0) < 1e-9, "which its top speed is worked out from (%.0f km/h)" % (info.maxSpeed * 3.6))
		_check(absf(l.L - (0.175 if cls == "mini" else 0.2)) < 1e-6 and absf(l.tr + CarSetup.CARS[cls].get("tyre_back", CarSetup.CARS[cls].tyre) - {"mini": 0.161, "gt12": 0.165}.get(cls, 0.172)) < 1e-6 and l.pan and l.feel.mass == {"gt12": 0.96, "gt12evo": 0.8, "lmgt3": 0.9, "mini": 0.85}[cls], "%d mm wheelbase, %d mm wide, %d g" % [roundi(l.L * 1000.0), roundi((l.tr + CarSetup.CARS[cls].get("tyre_back", CarSetup.CARS[cls].tyre)) * 1000.0), roundi(l.feel.mass * 1000.0)])
		var c := CarPhysics.create_state(0.0, 0.0, 0.0)
		for i in 1500:
			CarPhysics.step_car(c, 0.0, 0.0, 0.0, cls, DT, open, s)
		_check(c.wheels_down == 4 and absf(c.z - l.h) < 0.0006 and absf(c.pitch) < 0.01, "it sits level at its ride height")
		for at: Array in [[3.0, 1.0], [4.5, 0.8], [6.0, 0.6], [8.0, 0.5]]:
			var on := _bend(cls, at[0], at[1], 1.0, 0.0, s)
			var off := _bend(cls, at[0], at[1], 0.0, 0.0, s)
			var brake := _bend(cls, at[0], at[1], 0.0, 0.5, s)
			_check(absf(on[0]) < 0.75 and off[0] > -0.15 and off[0] < (1.3 if cls == "lmgt3" else 1.0) and maxf(maxf(on[1], off[1]), brake[1]) < 25.0,
				"at %.1f m/s it holds its line on power (%d%%), off it (%d%%) and on the brakes" % [at[0], roundi(on[0] * 100), roundi(off[0] * 100)])
		var lean := 0.0
		for speed: float in [4.0, 6.0, 9.0]:
			c = _up_to(cls, speed, s)
			for i in 1000:
				CarPhysics.step_car(c, 0.4, 0.0, 1.0 if i % 300 < 150 else -1.0, cls, DT, open, s)
				lean = maxf(lean, absf(c.roll))
		_check(rad_to_deg(lean) < 12.0, "it doesn't roll over when thrown about (leans %.1f°)" % rad_to_deg(lean))
		var other := CarPhysics.create_state(0.0, 0.0, 0.0)
		CarPhysics.fit_remote(other, cls)
		_check(other.feel.mass == l.feel.mass, "someone else's weighs the same")

		_check((l.rearLock == 1.0) == (cls in ["lmgt3", "mini"]) and _with(cls, {"lmpAxleDiff": 1000000.0}).of(cls).rearLock == 1.0 and (_with(cls, {"lmpAxleDiff": 10000.0}).of(cls).rearLock < 0.9) == (cls != "mini"),
			"it starts with a %s%s" % ["solid axle" if l.rearLock == 1.0 else "diff", ", and its rules allow nothing else" if cls == "mini" else ""])
		# Its sheet: the LMP12's settings, less what its rules fix.
		sheet.show_class(cls)
		_check(sheet.changed_count(cls) == 0 and sheet._class.text == info.label, "its sheet starts at its own baseline")
		_check(sheet._rollout.is_visible_in_tree() and sheet._rollout.text == "%.1f" % CarSetup.lmp12_rollout(base.lmp12), "and says its rollout (%s mm)" % sheet._rollout.text)
		var fields: Array = []
		for section: Dictionary in data.sections:
			fields.append_array(section.fields.filter(func(x: Dictionary) -> bool: return x.get("lmp12", false) and sheet._has(x)))
		var fixed: Array = CarSetup.TWELFTHS[cls].fixed
		_check(fields.size() == CarSetup.DEFAULT_SETUP.lmp12.size() - fixed.size() and fields.all(func(x: Dictionary) -> bool: return not x.key in fixed), "with %d settings, and none its rules fix" % fields.size())
		_check(fields.all(func(x: Dictionary) -> bool:
			var own: Dictionary = sheet._own(x)
			return own.options.any(func(o) -> bool: return sheet._same(o.value, base.lmp12[x.key])) if own.has("options") else (base.lmp12[x.key] >= own.min and base.lmp12[x.key] <= own.max)), "which start within their ranges")
		var tried: Dictionary = CarSetup.for_class({"car": cls, "lmp12": {"lmpRearTyre": 28.0, "lmpFrontTyre": 28.0, "lmpTiming": 60.0, "lmpPinion": 20.0}}, cls)
		_check((tried.lmp12.lmpRearTyre == 38.0 and tried.lmp12.lmpFrontTyre == 38.0) == (cls in ["gt12evo", "lmgt3"]) and tried.lmp12.lmpPinion == 20.0 and (tried.lmp12.lmpTiming == 30.0) == (cls in ["lmgt3", "mini"]), "nor can a saved setup bring them back")
		_check(CarSetup.for_class(JSON.parse_string(JSON.stringify(tried)), cls).lmp12.lmpPinion == 20.0 and CarSetup.suits(tried, cls) and not CarSetup.suits(tried, "lmp12"), "it's saved for that class alone")
		_check(CarSetup.for_class(null, cls).lmp12 == base.lmp12 and CarSetup.baseline("lmp12").lmp12 == CarSetup.DEFAULT_SETUP.lmp12, "the baselines keep apart")
		sheet._show_help = true
		sheet._refresh_info()
		var advice: String = sheet._info.text
		_check(advice.contains("side springs") and advice.contains("foams") == (cls in ["gt12", "mini"]) and advice.contains("damper oil") == (cls != "mini"), "its advice keeps to what its rules allow")
		sheet._show_help = false
		var bad: Array[String] = []
		for x: Dictionary in fields:
			var own: Dictionary = sheet._own(x)
			for v in ([own.options[0].value, own.options[-1].value] if own.has("options") else [own.min, own.max]):
				var ds := _with(cls, {x.key: v})
				var e := CarPhysics.create_state(0.0, 0.0, 0.0)
				for i in 1000:
					CarPhysics.step_car(e, 1.0 if i < 500 else 0.4, 0.0, 0.0 if i < 500 else 0.7, cls, DT, open, ds)
				if (x.key in ["lmpFrontTyre", "lmpFrontSize", "lmpFrontGlue"] or x.key == "lmpRearTyre" and v == 50) and is_finite(e.x):
					continue # (these can roll it over, see below, and rears that hard let it spin)
				if not is_finite(e.x) or e.wheels_down < 2 or absf(e.roll) > 0.1 or absf(e.z - ds.of(cls).h) > 0.004 or e.forwardSpeed < 1.8:
					bad.append("%s %s" % [x.key, v])
		_check(bad.is_empty(), "each works at both ends of its range %s" % [bad])
		var now := {"mass": l.feel.mass, "cg_height": l.h * 1000.0, "front_weight": 100.0 * l.b / l.L, "inertia_yaw": l.feel.inertia * 1000.0, "inertia_roll": l.feel.roll_inertia * 1000.0,
			"inertia_pitch": l.feel.pitch_inertia * 1000.0, "front_on": l.gripF.on * 100.0, "front_off": l.gripF.off * 100.0, "rear_on": l.gripR.on * 100.0, "rear_off": l.gripR.off * 100.0}
		_check(now.keys().all(func(k: String) -> bool:
			var r := CarFeel.limits(CarFeel.field(k), cls)
			return absf(float(CarFeel.field(k)[cls]) - now[k]) < 0.001 and now[k] >= r[0] and now[k] <= r[1]), "Test mode starts from its own numbers")

		# Its body.
		var car := CarVisual.new()
		car.livery = "scarlet"
		root.add_child(car)
		await process_frame
		var count := car.get_child_count()
		for hi: bool in [false, true]:
			car.set_detail(hi)
			car.set_car(cls)
			await process_frame
			_check(car.pivots.size() == 4 and absf(car.pivots[0].position.x - l.a) < 0.0005 and absf(car.pivots[2].position.x + l.b) < 0.0005 and absf(car.pivot_heights[0] - l.wheel) < 0.0005, "its wheels are where the physics has them")
			if cls != "mini": # (which has none yet)
				_check(car._chassis.size() == (8 if hi else 0) and (car._pod != null) == hi and (car._steer_link != null) == hi, "its own chassis is there, with a pod and track rods that move" if hi else "with no chassis under the game's body")
			var painted := 0
			var high := 0.0
			for mi: MeshInstance3D in Assets.meshes(car._body):
				high = maxf(high, mi.mesh.get_aabb().end.y)
				for i in mi.mesh.get_surface_count():
					painted += int(mi.get_surface_override_material(i) == car._body_material)
			_check(painted == 1 and high > 0.08, "one painted part, and over the 80 mm it has to be (%.0f)" % (high * 1000.0))
			for id: String in Liveries.STOCK:
				car.set_livery(id)
				_check(car.livery == id and car._body_material.albedo_texture != null and car._body_material.albedo_texture.resource_path.ends_with("/%s_%s.jpg" % [cls, id]), "it has %s paint" % id)
			var extra := "hatch" if cls == "mini" else "coupe"
			var parts := Assets.meshes(car._body).size()
			for id: String in Liveries.EXTRA_BODIES[extra].liveries:
				car.set_livery(id)
				_check(car.livery == id and car._shell == cls + "_" + extra and Assets.meshes(car._body).size() == parts and car._body_material.albedo_texture.resource_path.ends_with("/%s_%s.jpg" % ["mini_hatch" if cls == "mini" else cls, Liveries.paint_of(id)]), "its %s in %s" % [Liveries.EXTRA_BODIES[extra].name, id])
			car.set_livery("scarlet")
			await process_frame
			car.set_car("tc")
			car.set_detail(false)
			await process_frame
			_check(car.get_child_count() == count, "back to the touring car, with nothing left over")
		car.queue_free()
	print("bodies")
	for c: String in ["gt12", "gt12evo", "lmgt3"]:
		_check(Liveries.body_for("scarlet", c) == c and Liveries.body_for("gc_scarlet", c) == c + "_coupe" and Liveries.on_body("scarlet", c + "_coupe") == "gc_scarlet" and Liveries.on_body("gc_scarlet", c) == "scarlet", "the livery says which body, and changing it keeps the colour")
		var others := Liveries.rivals(c, "scarlet")
		_check(others.size() == 9 and others[0].begins_with("gc_") and not others[1].begins_with("gc_") and not "scarlet" in others, "the other cars have both, and none has yours %s" % [others])
	_check(Liveries.SHELLS.mini.keys() == ["mini", "mini_hatch"] and Liveries.body_for("scarlet", "mini") == "mini" and Liveries.body_for("mh_scarlet", "mini") == "mini_hatch" and Liveries.on_body("venom", "mini_hatch") == "mh_venom" and Liveries.on_body("mh_venom", "mini") == "venom"
		and Liveries.rivals("mini", "scarlet").size() == 9 and not Liveries.fits("mh_blaze", "lmgt3"), "and the Minis have the Mad Mini Max and our own Hatch")
	_check(not Liveries.fits("gc_blaze", "tc") and not Liveries.fits("gc_blaze", "mini") and not Liveries.fits("gc_blaze", "lmp12") and Liveries.is_stock("gc_blaze") and Liveries.display_name("gc_blaze") == "Blue blaze", "and only they have it")
	sheet.queue_free()
	print("steering")
	_check((["lmp12"] + CARS).all(func(c: String) -> bool: return CarPhysics.slow_steer(c, 0.2, 9.0) < 0.11 * maxf(1.0, CarPhysics.FAST_STEER[c]) and CarPhysics.slow_steer(c, 0.2, 2.0) < CarPhysics.slow_steer(c, 0.2, 9.0) and CarPhysics.slow_steer(c, 1.0, 9.0) > 0.75 and CarPhysics.slow_steer(c, -0.5, 9.0) == -CarPhysics.slow_steer(c, 0.5, 9.0)) and CarPhysics.slow_steer("club", 0.2, 2.0) == 0.2, "gentle about the middle, all of it at the end, and less when it's slow")
	_check(CARS.all(func(c: String) -> bool: return all["lmp12"].of("lmp12").downF > 2.0 * all[c].of(c).downF and all["lmp12"].of("lmp12").downR > 2.0 * all[c].of(c).downR), "the LMP12's body presses down at least twice as hard as any of theirs")
	print("turning at a crawl, and touching a pipe")
	var pipe := TrackColliders.new(PackedFloat64Array([-10.0, 0.0, 30.0, 0.0, 0.033]), PackedFloat64Array())
	for cls: String in ["lmp12"] + CARS:
		var s: CarSetup.Derived = all[cls]
		var c := CarPhysics.create_state(0.0, 0.0, 0.0)
		var least := 99.0
		var most := -99.0
		for i in 7000:
			CarPhysics.step_car(c, clampf((0.6 - c.forwardSpeed) * 2.0 + 0.05, 0.0, 1.0), 0.0, CarPhysics.slow_steer(cls, 1.0, c.forwardSpeed), cls, DT, open, s)
			if i > 1500:
				least = minf(least, c.x)
				most = maxf(most, c.x)
		var across := s.of(cls).L / tan(absf(c.steer)) * 2.0
		_check(absf(most - least - across) < 0.08, "its circle at a crawl is what its wheels ask for (%.2f m)" % (most - least))
		c = CarPhysics.create_state(0.0, -0.36, deg_to_rad(25.0))
		c.vx = 9.0 * cos(c.heading)
		c.vy = 9.0 * sin(c.heading)
		var tips := 0.0
		for i in (80 if cls == "lmgt3" else 150): # (not long enough for its drag brake to slow it)
			CarPhysics.step_car(c, 0.0, 0.0, 0.0, cls, DT, pipe, s)
			tips = maxf(tips, absf(c.roll))
		_check(tips < 0.5 and Vector2(c.vx, c.vy).length() > (4.0 if cls in ["lmgt3", "mini"] else 5.5), "a glancing touch at 9 m/s neither tips it nor stops it (%.1f m/s, %.0f degrees over)" % [Vector2(c.vx, c.vy).length(), rad_to_deg(tips)])
	print("hitting things")
	var wall := TrackColliders.new(PackedFloat64Array([2.0, -20.0, 2.0, 20.0, 0.033]), PackedFloat64Array())
	var s3: CarSetup.Derived = all["lmgt3"]
	var hits := {}
	for v: float in [1.0, 3.0, 5.0, 8.0, 14.0]:
		hits[v] = _square(wall, "lmgt3", v, s3)
	_check(hits[5.0].back > 0.02 and hits[5.0].back < 0.08, "an LMGT3 comes about 5 cm back from a square hit at 5 m/s (%.0f cm)" % (hits[5.0].back * 100.0))
	_check(hits[1.0].deep < hits[3.0].deep and hits[3.0].deep < hits[5.0].deep and hits[5.0].deep < hits[8.0].deep and hits[1.0].deep > 0.005 and hits[8.0].deep < 0.035, "the faster, the further the shell, the bumper and the pipe give (%.0f, %.0f, %.0f and %.0f mm)" % [hits[1.0].deep * 1000.0, hits[3.0].deep * 1000.0, hits[5.0].deep * 1000.0, hits[8.0].deep * 1000.0])
	_check(hits[14.0].x < 1.967 and hits[14.0].deep < 0.05 and hits[14.0].out < 2.0, "and nothing's fast enough to get through (%.0f mm)" % (hits[14.0].deep * 1000.0))
	var feel: CarFeel.Feel = s3.of("lmgt3").feel
	var usual := feel.mass
	feel.mass = usual * 1.3
	var heavy := _square(wall, "lmgt3", 5.0, s3)
	feel.mass = usual
	_check(heavy.deep > hits[5.0].deep + 0.001, "a heavier car goes further in (%.1f mm, not %.1f)" % [heavy.deep * 1000.0, hits[5.0].deep * 1000.0])
	# The Mini's shell sits on its bumper, and that's hard: it goes in less, and stops shorter.
	var mini := {}
	for v: float in [1.0, 5.0]:
		mini[v] = _square(wall, "mini", v, all["mini"])
	_check(mini[1.0].deep > 0.001 and mini[1.0].deep < 0.004, "a Mini's shell only moves as far as the bumper lets it (%.1f mm at 1 m/s)" % (mini[1.0].deep * 1000.0))
	_check(mini[5.0].deep < hits[5.0].deep * 0.6 and mini[5.0].back < hits[5.0].back and mini[5.0].x < 1.967, "and a hard hit stops it shorter than an LMGT3 (%.0f mm in, %.1f cm back)" % [mini[5.0].deep * 1000.0, mini[5.0].back * 100.0])
	for cls: String in ["lmp12"] + CARS:
		for turn: float in [10.0, 20.0]:
			var c := _glance(pipe, cls, turn, 6.0, 0.3, all[cls])
			_check(absf(wrapf(c.heading, -PI, PI)) < deg_to_rad(6.0) and c.y < -0.1 and c.y > -0.16 and c.forwardSpeed > 4.0, "%s: meets a pipe at %d degrees and runs along it (%.0f degrees, %.1f m/s)" % [cls, turn, rad_to_deg(c.heading), c.forwardSpeed])
	# Into the corner of two pipes, and wedged in a gap narrower than it is: a lot pushes at once, and it's never thrown.
	var nook := TrackColliders.new(PackedFloat64Array([2.0, -3.0, 2.0, 0.3, 0.033, 2.0, 0.3, -3.0, 0.3, 0.033]), PackedFloat64Array())
	var slot := TrackColliders.new(PackedFloat64Array([2.0, -5.0, 2.0, 5.0, 0.033, -3.0, 0.12, 2.0, 0.12, 0.033, -3.0, -0.12, 2.0, -0.12, 0.033]), PackedFloat64Array())
	for cls: String in ["lmgt3", "mini", "lmp12"]:
		var most := 0.0
		var gone := 0
		for where: TrackColliders in [nook, slot]:
			for v: float in [3.3, 5.9, 8.0, 9.1, 13.6, 20.7]:
				for h: float in [0.0, 0.02, 0.1, 0.4]:
					var c := CarPhysics.create_state(0.9, 0.0, h)
					CarPhysics.fit_size(c, all[cls].of(cls))
					c.vx = v * cos(h)
					c.vy = v * sin(h)
					for i in 400:
						var was := Vector2(c.vx, c.vy).length()
						CarPhysics.step_car(c, 1.0, 0.0, 0.0, cls, DT, where, all[cls])
						if not CarPhysics.is_sane(c):
							break
						most = maxf(most, Vector2(c.vx, c.vy).length() - maxf(was, v))
					if not CarPhysics.is_sane(c) or Vector2(c.x - 0.9, c.y).length() > 4.0:
						gone += 1
		_check(gone == 0 and most < 3.0, "%s: in a corner or a gap it's never thrown, however fast it gets there (%d gone, %.1f m/s faster at most)" % [cls, gone, most])
	feel.scrape = 0.0
	var slippery := _glance(pipe, "lmgt3", 10.0, 6.0, 0.0, s3).forwardSpeed
	feel.scrape = 1.0
	_check(_glance(pipe, "lmgt3", 10.0, 6.0, 0.0, s3).forwardSpeed < slippery - 0.3, "and the plastics rubbing slows it")
	# Held flat out against a pipe, in a corner of two and against the end of one: it stays put, and the right side of them.
	var bend := TrackColliders.new(PackedFloat64Array([2.0, -3.0, 2.0, 0.1, 0.033, 2.0, 0.1, -3.0, 0.1, 0.033]), PackedFloat64Array())
	var end := TrackColliders.new(PackedFloat64Array([2.0, 0.0, 6.0, 0.0, 0.033]), PackedFloat64Array())
	for it: Array in [["a pipe", wall, 0.0, 0.0], ["a corner", bend, -0.06, 0.0], ["a corner, aslant", bend, -0.4, 0.3], ["the end of a pipe", end, 0.0, 0.0], ["a brick wall", TrackColliders.new(PackedFloat64Array([2.0, -20.0, 2.0, 20.0, 0.04]), PackedFloat64Array()), 0.0, 0.2]]:
		var c := CarPhysics.create_state(0.3, it[2], it[3])
		c.vx = 4.0
		var quickest := 0.0
		for i in 1500:
			CarPhysics.step_car(c, 1.0, 0.0, 0.0, "lmgt3", DT, it[1], s3)
			if i > 1000:
				quickest = maxf(quickest, Vector2(c.vx, c.vy).length())
		_check(c.x < 2.0 and absf(c.z) < 0.03 and absf(c.roll) < 0.3 and (quickest < 2.0 or absf(wrapf(c.heading, -PI, PI)) > 1.3), "flat out into %s: it's stopped by it, or turns along it (%.2f m/s, %.0f degrees)" % [it[0], quickest, rad_to_deg(c.heading)])
	print("traction roll")
	_check(not _rolls("lmp12", "high", {"lmpFrontSize": 43.0}), "never the LMP12 on 35s, however big or grippy")
	_check(_rolls("lmp12", "high", {"lmpFrontSize": 43.0, "lmpFrontTyre": 28.0}) and not _rolls("lmp12", "high", {"lmpFrontSize": 43.0, "lmpFrontTyre": 28.0, "lmpFrontGlue": "full"}), "it does on tall 28s, unless they're glued")
	_check(not _rolls("lmgt3", "high", {}), "nor the LMGT3 on its control tyres")
	for cls: String in ["lmp12", "gt12", "gt12evo", "lmgt3"]:
		var big := CarSetup.for_class({"car": cls, "lmp12": {"lmpFrontSize": 46.0, "lmpRearSize": 46.0}}, cls)
		_check(big.lmp12.lmpFrontSize == 43.0 and big.lmp12.lmpRearSize == 43.0, "%s: nothing over 43 mm" % cls)
	_check(CarSetup.baseline("mini").lmp12.lmpFrontSize == 44.0 and CarSetup.baseline("mini").lmp12.lmpRearSize == 44.0 and CarSetup.for_class({"car": "mini", "lmp12": {"lmpFrontSize": 46.0}}, "mini").lmp12.lmpFrontSize == 46.0, "but the Mini's start at 44, and can be bigger")
	for cls: String in ["lmp12"] + CARS:
		_check(not _rolls(cls, "medium", {}) and not _rolls(cls, "high", {"lmpFrontSize": 39.9, "lmpFrontGlue": "none", "lmpFrontTyre": 28.0}), "%s: not as it comes, nor on tyres under 40 mm" % cls)
	var sport := CarSetup.baseline("mini")
	var club := CarSetup.baseline("miniclub")
	sport.erase("car")
	club.erase("car")
	_check(club.lmp12.lmpPinion == 24.0 and absf(_with("miniclub", {}).of("mini").maxSpeedFactor - 1.0) < 1e-6 and absf(_with("miniclub", {"lmpPinion": 22.0}).of("mini").maxSpeedFactor - 22.0 / 24.0) < 1e-6, "the Clubman has 2 teeth more")
	club.lmp12.lmpPinion = sport.lmp12.lmpPinion
	_check(sport == club and CarPhysics.car_of("miniclub") == "mini" and CarSetup.steering_angle("miniclub") == CarSetup.steering_angle("mini"), "and is otherwise the Sport's car, set up the same")
	_check(CarPhysics.SPEED_CLASSES.miniclub.maxSpeed < CarPhysics.SPEED_CLASSES.mini.maxSpeed * 0.9 and is_equal_approx(CarPhysics.SPEED_CLASSES.mini.drive / CarPhysics.SPEED_CLASSES.miniclub.drive, CarPhysics.MINI_PUNCH), "with a little less punch, and less top speed")
	_check(CarPhysics.BENDS.miniclub == CarPhysics.BENDS.mini, "and it's the same in a bend")
	var straight := {} # seconds for 18 m from 5 m/s, flat out
	for c: String in ["lmp12", "lmgt3", "mini", "miniclub"]:
		var it := _up_to(c, 5.0, _with(c, {}))
		var from := it.x
		straight[c] = 0.0
		while it.x - from < 18.0 and straight[c] < 5.0:
			CarPhysics.step_car(it, 1.0, 0.0, 0.0, c, DT, open, _with(c, {}))
			straight[c] += DT
	_check(straight.lmp12 < straight.lmgt3 and straight.lmgt3 < straight.mini and straight.mini < straight.miniclub, "down a straight: the LMP12, the LMGT3, the Mini Sport, then the Clubman %s" % straight)
	_check(CarPhysics.SPEED_CLASSES.lmgt3.drive == CarPhysics.SPEED_CLASSES.mini.drive and CarPhysics.BENDS.lmgt3 == CarPhysics.BENDS.mini, "the LMGT3 has the Sport's motor, and pulls as it does")
	_check(all["mini"].of("mini").downF < all["gt12"].of("gt12").downF and all["mini"].of("mini").downR < all["gt12"].of("gt12").downR, "their body presses down less than a GT's")
	_check(CarSetup.for_class({"car": "miniclub", "lmp12": {"lmpTiming": 10.0, "lmpFrontSize": 46.0, "lmpPinion": 23.0}}, "miniclub").lmp12 == CarSetup.for_class({"car": "mini", "lmp12": {"lmpTiming": 10.0, "lmpFrontSize": 46.0, "lmpPinion": 23.0}}, "mini").lmp12, "and by the same rules")
	_check((["lmp12"] + CARS).all(func(c: String) -> bool:
		var full := _with(c, {}).of(c)
		var size: Dictionary = CarSetup.baseline(c).lmp12
		var cut := _with(c, {"lmpFrontSize": size.lmpFrontSize - 1.5, "lmpRearSize": size.lmpRearSize - 1.5}).of(c)
		return cut.gripF.mid > full.gripF.mid and cut.cornerF > full.cornerF and cut.gripR.mid > full.gripR.mid), "cut down, their tyres bite harder")
	for cls: String in ["gt12evo", "mini"]:
		var tall := 46.0 if cls == "mini" else 43.0
		var foam: float = 40.0 if cls == "mini" else CarSetup.baseline(cls).lmp12.lmpFrontTyre # (its own 45s hold it)
		_check(_rolls(cls, "high", {"lmpFrontSize": tall, "lmpFrontGlue": "none", "lmpFrontTyre": foam}) and not _rolls(cls, "high", {"lmpFrontSize": tall, "lmpFrontGlue": "full" if cls == "mini" else "half", "lmpFrontTyre": foam}), "%s: on high grip, %d mm fronts and %d shore without glue, but not with it" % [cls, tall, foam])
	# (a Mini driver's: at the Forest of Dean, where there's most grip, 43 mm is the biggest he goes to)
	_check(not _rolls("mini", "high", {"lmpFrontSize": 43.0, "lmpRearSize": 43.0, "lmpFrontGlue": "none", "lmpFrontTyre": 40.0}) and not _rolls("mini", "high", {}), "the Mini doesn't on 43 mm tyres, nor as it comes")
	var sheds := {}
	for c: String in ["lmgt3", "mini"]:
		var from := _with(c, {"lmpRearDrag": 0.0})
		var e := _up_to(c, 9.0, from)
		for i in 250:
			CarPhysics.step_car(e, 0.0, 0.0, 0.0, c, DT, open, from)
		sheds[c] = 9.0 - e.forwardSpeed
	_check(sheds.mini > 2.0 and absf(sheds.lmgt3 / sheds.mini - 1.0) < 0.15, "off the power the Mini slows a lot without any drag brake (%.1f m/s in half a second), and the LMGT3 nearly as much: they have the same motor, and the Mini more drag" % sheds.mini)
	# Catching the end of a board with its side: 3 cm of it is a nudge, square on stops it.
	for c: String in ["lmp12"] + CARS:
		var its := _with(c, {})
		var left := []
		for over: float in [0.03, 0.08]:
			var e := _up_to(c, 5.0, its)
			var half := 0.0
			for i in e.sph.size() / 4:
				half = maxf(half, e.sph[i * 4 + 1] + e.sph[i * 4 + 3])
			var y: float = e.y + half + 0.055 - over
			var board := TrackColliders.new(PackedFloat64Array([e.x + 0.4, y, e.x + 0.4, y + 3.0, 0.055]), PackedFloat64Array())
			for i in 100:
				CarPhysics.step_car(e, 0.3, 0.0, 0.0, c, DT, board, its)
			left.append(Vector2(e.vx, e.vy).length() / 5.0)
		_check(left[0] > 0.85 and left[1] < 0.5, "%s: clipping the end of a board leaves it %.0f%% of its speed, hitting it square %.0f%%" % [c, left[0] * 100.0, left[1] * 100.0])
	_check(sizes_from_39(data), "and any of them can go down to 39 mm")
	_check(OnlineRace.CAR_IDS.find("lmp12") == 8 and OnlineRace.CAR_IDS.find("gt12") == 9 and OnlineRace.CAR_IDS.find("gt12evo") == 10 and OnlineRace.CAR_IDS.find("mini") == 12, "the older cars keep their places online")
	var board := Leaderboard.new()
	_check(CARS.all(func(c: String) -> bool: return not board._classes.has(c)), "and their laps aren't on the leaderboards")
	board.free()
	await process_frame
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)

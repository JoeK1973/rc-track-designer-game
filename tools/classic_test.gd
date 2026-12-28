## The Formula Classic, an older kind of rear-wheel drive open-wheeler: how it handles, and its shell.
##   godot --headless --path . --script res://tools/classic_test.gd -- --liveries-dir=<somewhere>/classic_test_liveries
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


func classic_keys() -> Array:
	return CarSetup.DEFAULT_SETUP.classic.keys()


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var s := CarSetup.derive(CarSetup.default_setup())
	for at: Array in [[3.0, 1.0], [4.5, 0.8], [6.0, 0.5]]:
		var on := _bend("classic", at[0], at[1], 1.0, 0.0, s)
		var off := _bend("classic", at[0], at[1], 0.0, 0.0, s)
		var brake := _bend("classic", at[0], at[1], 0.0, 0.5, s)
		# (at walking pace it starts from a very tight circle, and is soon going too fast for it)
		_check(on[0] > -0.55 and on[0] < 0.35, "at %.1f m/s it follows its line on power (%d%%)" % [at[0], roundi(on[0] * 100)])
		_check(off[0] > -0.15 and off[0] < 0.5, "and off it (%d%%)" % roundi(off[0] * 100))
		_check(maxf(maxf(on[1], off[1]), brake[1]) < 25.0, "without spinning, half brake included (%d°, %d°, %d°)" % [roundi(on[1]), roundi(off[1]), roundi(brake[1])])
	# Only the back wheels brake: full brake locks them, and turning it spins round.
	var full := _bend("classic", 5.5, 0.6, 0.0, 1.0, s)
	_check(full[1] > 60.0, "full brake in a corner spins it (%d°)" % roundi(full[1]))
	var gentle := CarSetup.default_setup()
	gentle.classic.classicBrake = 30.0
	var weak := _bend("classic", 5.5, 0.6, 0.0, 1.0, CarSetup.derive(gentle))
	_check(weak[1] < 25.0, "but not with weak brakes on its setup sheet (%d°)" % roundi(weak[1]))
	# (in a straight line it takes strong brakes on its sheet)
	var strong := CarSetup.default_setup()
	strong.classic.classicBrake = 100.0
	var sb := CarSetup.derive(strong)
	var b := CarPhysics.create_state(0.0, 0.0, 0.0)
	while b.forwardSpeed < 8.0:
		CarPhysics.step_car(b, 1.0, 0.0, 0.0, "classic", DT, open, s)
	for i in 100:
		CarPhysics.step_car(b, 0.0, 0.5, 0.0, "classic", DT, open, sb)
	_check(b.lock == 0.0, "half brake in a straight line doesn't lock them")
	for i in 100:
		CarPhysics.step_car(b, 0.0, 1.0, 0.0, "classic", DT, open, sb)
	_check(b.lock == 1.0 and b.slip > 1.0, "full brake does")
	for i in 50:
		CarPhysics.step_car(b, 0.0, 0.3, 0.0, "classic", DT, open, sb)
	_check(b.lock == 0.0 and absf(b.heading) < 0.01, "easing off frees them")
	var f := s.classic
	_check(absf(f.a + f.b - 0.257) < 1e-6 and f.shift > 0.0 and f.a > f.b and f.feel.mass < s.feel.mass and f.tyre > s.tyre, "it's lighter than the touring car, with fat tyres and its weight at the back")
	var c := CarPhysics.create_state(0.0, 0.0, 0.0)
	for i in 1500:
		CarPhysics.step_car(c, 0.0, 0.0, 0.0, "classic", DT, open, s)
	_check(c.wheels_down == 4 and absf(c.z - f.h) < 0.0006 and absf(c.pitch) < 0.01, "it sits level on its wheels at its ride height (%.1f mm out)" % ((c.z - f.h) * 1000.0))
	var top := {}
	var pull := {}
	for cls: String in ["beginner", "mtc", "classic", "f1", "club"]:
		c = CarPhysics.create_state(0.0, 0.0, 0.0)
		for i in 5000:
			CarPhysics.step_car(c, 1.0, 0.0, 0.0, cls, DT, open, s)
			if i == 499:
				pull[cls] = c.forwardSpeed
		top[cls] = c.forwardSpeed
	print("      top %s, after 1 s %s" % [top, pull])
	_check(top.mtc < top.classic and top.classic < top.f1, "quicker than the MTC, slower than F1 Modern (%.0f, %.0f, %.0f km/h)" % [top.mtc * 3.6, top.classic * 3.6, top.f1 * 3.6])
	var most := 0.0
	for speed: float in [4.0, 6.0, 8.5]:
		for steer: float in [-1.0, 1.0]:
			c = CarPhysics.create_state(0.0, 0.0, 0.0)
			while c.forwardSpeed < speed:
				CarPhysics.step_car(c, 1.0, 0.0, 0.0, "classic", DT, open, s)
			for i in 1000:
				CarPhysics.step_car(c, 0.4, 0.0, steer * (1.0 if i % 300 < 150 else -1.0), "classic", DT, open, s)
				most = maxf(most, absf(c.roll))
	_check(rad_to_deg(most) < 25.0, "it doesn't roll over when thrown from side to side (leans %.0f°)" % rad_to_deg(most))
	_check(c.sph.size() == 11 * 4, "and it has its own bumpers and wheels to hit things with")
	# It isn't a touring car: a solid back axle on a centre spring and two side ones.
	_check(f.pan and f.kBarF == 0.0 and f.kBarR == 0.0 and f.toeDrag == 0.0 and f.rollCamberR == 0.0 and not s.pan and not s.mtc.pan, "no anti-roll bars, rear toe or rear camber")
	var loads: Array = CarPhysics._pan_axle(f, [0.0, 0.0, f.droopR, f.droopR], [0.0, 0.0, 0.0, 0.0], f.feel.mass)
	_check(absf(loads[0] + loads[1] - f.feel.mass * 9.81 * f.a / f.L) < 0.01 and loads[0] == loads[1], "its axle carries the back's weight at its ride height")
	loads = CarPhysics._pan_axle(f, [0.0, 0.0, f.droopR + 0.001, f.droopR - 0.001], [0.0, 0.0, 0.0, 0.0], f.feel.mass)
	var stiff := CarSetup.default_setup()
	stiff.classic.tPlate = "stiff"
	stiff.classic.rollScrew = 0.0
	var harder: Array = CarPhysics._pan_axle(CarSetup.derive(stiff).classic, [0.0, 0.0, f.droopR + 0.001, f.droopR - 0.001], [0.0, 0.0, 0.0, 0.0], f.feel.mass)
	_check(loads[0] > loads[1] and harder[0] - harder[1] > 2.0 * (loads[0] - loads[1]), "leaning on its T-plate")
	var still: Array = CarPhysics._pan_axle(f, [0.0, 0.0, f.droopR, f.droopR], [0.0, 0.0, 0.02, -0.02], f.feel.mass)
	var quick: Array = CarPhysics._pan_axle(f, [0.0, 0.0, f.droopR, f.droopR], [0.0, 0.0, 0.08, -0.08], f.feel.mass)
	_check(still[0] > still[1] and quick[0] - quick[1] < 3.0 * (still[0] - still[1]) and f.rub > 0.0 and s.f1.rub == 0.0, "and its rubbing discs hold it, much the same however fast it rolls")
	var touring := CarSetup.default_setup()
	touring.front.spring = 3.4
	touring.rear.antiRollBar = 1.6
	touring.brakeStrength = 30.0
	touring.rearDiffOil = 20000.0
	var same := CarSetup.derive(touring).classic
	_check(same.kWheelF == f.kWheelF and same.brakeDecel == f.brakeDecel and same.rearLock == f.rearLock and same.gripR.mid == f.gripR.mid, "a touring car's settings do nothing to it")
	touring.punch = 9.0
	var fitted := CarSetup.for_class(touring, "classic")
	_check(fitted.front.spring == 2.6 and fitted.punch == 9.0 and fitted.classic == CarSetup.DEFAULT_SETUP.classic and not CarSetup.suits(touring, "classic"), "an older setup loads with its own settings at their baseline")
	stiff.car = "classic"
	_check(CarSetup.for_class(JSON.parse_string(JSON.stringify(stiff)), "classic").classic.tPlate == "stiff" and CarSetup.suits(stiff, "classic") and CarSetup.for_class(stiff, "club").classic.tPlate == "standard", "its settings are saved, for it alone")
	# Every setting goes to the ends of its range without upsetting the car.
	var fields: Array = []
	for section: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/setup_fields.json")).sections:
		fields.append_array(section.fields.filter(func(x: Dictionary) -> bool: return x.get("classic", false)))
	_check(fields.size() == classic_keys().size() and fields.all(func(x: Dictionary) -> bool: return x.key in classic_keys()), "all %d are on its setup sheet" % fields.size())
	var bad: Array[String] = []
	for x: Dictionary in fields:
		for v in ([x.options[0].value, x.options[-1].value] if x.has("options") else [x.min, x.max]):
			var t := CarSetup.default_setup()
			t.classic[x.key] = v
			var ds := CarSetup.derive(t)
			var e := CarPhysics.create_state(0.0, 0.0, 0.0)
			for i in 1000:
				CarPhysics.step_car(e, 1.0 if i < 500 else 0.4, 0.0, 0.0 if i < 500 else 0.7, "classic", DT, open, ds)
			if not is_finite(e.x) or e.wheels_down < 2 or absf(e.roll) > 0.1 or absf(e.z - ds.classic.h) > 0.003 or e.forwardSpeed < 2.0:
				bad.append("%s %s" % [x.key, v])
	_check(bad.is_empty(), "each works at both ends of its range %s" % [bad])
	_check(CarFeel.field("mass").classic == f.feel.mass and f.feel.drive_front == 0.0, "test mode starts from its own numbers")

	var car := CarVisual.new()
	car.livery = "scarlet"
	root.add_child(car)
	await process_frame
	var count := car.get_child_count()
	for hi: bool in [false, true]:
		car.set_detail(hi)
		car.set_car("classic")
		await process_frame
		_check(car.pivots.size() == 4 and absf(car.pivots[0].position.x - f.a) < 0.0005 and absf(car.pivots[2].position.x + f.b) < 0.0005, "its wheels are where the physics has them")
		_check(absf(car.pivot_heights[0] - f.wheel) < 0.0015 and absf(car.pivot_heights[2] - f.wheel_back) < 0.0015, "on wheels of its own")
		var wide := []
		for i in [0, 2]:
			var tyre := AABB()
			for mi: MeshInstance3D in Assets.meshes(car.spinners[i]):
				tyre = tyre.merge(mi.mesh.get_aabb()) if tyre.size != Vector3.ZERO else mi.mesh.get_aabb()
			var drawn: float = Assets.meshes(car.spinners[i])[0].global_basis.get_scale().y
			_check(absf(tyre.size.y / 2.0 * drawn - car.pivot_heights[i]) < 0.0007, "which reach the ground")
			wide.append(tyre.size.z)
		_check(wide[1] > wide[0] + 0.002, "the back ones wider (%.0f and %.0f mm)" % [wide[0] * 1000.0, wide[1] * 1000.0])
		for part: Array in Liveries.stock_for("classic"):
			for id: String in part[1]:
				car.set_livery(id)
				_check(car.livery == id and car._body_material.albedo_texture != null and car._body_material.albedo_texture.resource_path.ends_with("classic_%s.jpg" % id), "it has %s paint" % id)
				_check(id in OnlineRace.LIVERY_IDS and CarVisual.LIVERY_BASES.has(id), "which goes online")
		var painted := 0
		for mi: MeshInstance3D in Assets.meshes(car._body):
			for i in mi.mesh.get_surface_count():
				painted += int(mi.get_surface_override_material(i) == car._body_material)
		_check(painted == 1, "one painted part (%d)" % painted)
		car.set_livery("ember")
		car.set_car("fwd")
		await process_frame
		_check(car.livery == "blaze", "the frontie can't wear the Formula Classic's own")
		car.set_car("classic")
		await process_frame
		_check(car.livery == "ember", "which it has back afterwards")
		car.set_livery("scarlet")
		car.pose_wheels(0.2, 1.0, [0.0, 0.0, 0.0, 0.0])
		_check(car._chassis.size() == (7 if hi else 0), "its own chassis is there" if hi else "with no chassis under the game's body")
		if hi:
			_check(absf(car._steer_link.position.z) > 0.003, "whose steering follows the wheels")
			# (its pod turns about its ball: each end of the axle must stay level with its wheel)
			var pod := car._pod
			var ends := [pod.transform.affine_inverse() * car.pivots[2].position, pod.transform.affine_inverse() * car.pivots[3].position]
			for travel: Array in [[0.0, 0.0, 0.002, 0.002], [0.0, 0.0, -0.001, 0.002]]:
				car.pose_wheels(0.0, 0.0, travel)
				var off := maxf(absf((pod.transform * ends[0]).y - car.pivots[2].position.y), absf((pod.transform * ends[1]).y - car.pivots[3].position.y))
				_check(off < 0.0003, "and whose motor and axle go up and down with the back wheels (%.2f mm out)" % (off * 1000.0))
			car.pose_wheels(0.0, 0.0, [0.0, 0.0, 0.0, 0.0])
		car.set_car("tc")
		car.set_detail(false)
		await process_frame
		_check(car.get_child_count() == count and car.livery == "scarlet", "back to the touring car, with nothing left over")
	car.set_car("classic")
	_check(OnlineRace.CAR_IDS.find("classic") == 4 and OnlineRace.LIVERY_IDS.find("speckle") == 27 and OnlineRace.LIVERY_IDS.find("ember") == 32, "the older cars and liveries keep their places online")
	_check(not Liveries.fits("ember", "tc") and not Liveries.fits("ember", "f1") and not Liveries.fits("dart", "classic") and not Liveries.fits("ember", "mtc") and Liveries.fits("ember", "classic") and not Liveries.fits("midas", "classic") and Liveries.is_stock("ember"), "its paint jobs are its own")

	_check(Liveries.folder().ends_with("classic_test_liveries"), "(run with -- --liveries-dir=<somewhere>/classic_test_liveries)")
	if Liveries.folder().ends_with("classic_test_liveries"):
		var to := Liveries.install_template("classic")
		_check(to.ends_with("Formula Classic/Template"), "the template goes in its folder")
		var psd := FileAccess.get_file_as_bytes(to.path_join("Formula Classic template.psd"))
		_check(psd.size() > 1000000 and psd.slice(0, 4).get_string_from_ascii() == "8BPS", "unpacked, a Photoshop file")
		_check(FileAccess.get_file_as_string(to.path_join("README.txt")).contains("Formula Classic"), "with its instructions")
		var id := "custom:Formula Classic/Template/Painted Formula Classic.png"
		_check(Liveries.fits(id, "classic") and not Liveries.fits(id, "fwd") and not Liveries.fits(id, "tc") and not Liveries.fits(id, "mtc"), "its designs fit only it")
		car.set_detail(true)
		car.set_livery(id)
		_check(car.livery == id and car._body_material.albedo_texture == Liveries.texture(id), "the car wears one")
		_check(Liveries.guide_texture("classic") != null, "the guide's there")
	car.queue_free()

	print("the Livery Viewer's body-off button")
	var viewer: Control = load("res://scripts/livery_viewer.gd").new()
	root.add_child(viewer)
	await process_frame
	for id: String in ["classic"]:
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
	await process_frame
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)

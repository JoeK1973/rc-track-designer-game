## The F1 car, rear-wheel drive with open wheels: how it handles, and its shell.
##   godot --headless --path . --script res://tools/f1_test.gd -- --liveries-dir=<somewhere>/f1_test_liveries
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


func _run() -> void:
	var s := CarSetup.derive(CarSetup.default_setup())
	for at: Array in [[3.0, 1.0], [4.5, 0.8], [6.0, 0.5]]:
		var on := _bend("f1", at[0], at[1], 1.0, 0.0, s)
		var off := _bend("f1", at[0], at[1], 0.0, 0.0, s)
		var brake := _bend("f1", at[0], at[1], 0.0, 0.6, s)
		_check(on[0] > -0.35 and on[0] < 0.35, "at %.1f m/s it follows its line on power (%d%%)" % [at[0], roundi(on[0] * 100)])
		_check(off[0] > -0.15 and off[0] < 0.5, "and off it (%d%%)" % roundi(off[0] * 100))
		_check(maxf(maxf(on[1], off[1]), brake[1]) < 25.0, "without spinning, brakes included (%d°, %d°, %d°)" % [roundi(on[1]), roundi(off[1]), roundi(brake[1])])
	var f := s.f1
	_check(absf(f.a + f.b - 0.26) < 1e-6 and f.shift > 0.0 and f.a > f.b and f.feel.mass < s.feel.mass and f.tyre > s.tyre, "it's longer and lighter than the touring car, with fat tyres and its weight at the back")
	var c := CarPhysics.create_state(0.0, 0.0, 0.0)
	for i in 1500:
		CarPhysics.step_car(c, 0.0, 0.0, 0.0, "f1", DT, open, s)
	_check(c.wheels_down == 4 and absf(c.z - f.h) < 0.0006 and absf(c.pitch) < 0.01, "it sits level on its wheels at its ride height (%.1f mm out)" % ((c.z - f.h) * 1000.0))
	var top := {}
	var pull := {}
	for cls: String in ["beginner", "mtc", "f1", "frontie", "club"]:
		c = CarPhysics.create_state(0.0, 0.0, 0.0)
		for i in 5000:
			CarPhysics.step_car(c, 1.0, 0.0, 0.0, cls, DT, open, s)
			if i == 499:
				pull[cls] = c.forwardSpeed
		top[cls] = c.forwardSpeed
	print("      top %s, after 1 s %s" % [top, pull])
	_check(top.mtc < top.f1 and top.f1 < top.club, "quicker than the MTC, slower than Club (%.0f, %.0f, %.0f km/h)" % [top.mtc * 3.6, top.f1 * 3.6, top.club * 3.6])
	var most := 0.0
	for speed: float in [4.0, 6.0, 8.5]:
		for steer: float in [-1.0, 1.0]:
			c = CarPhysics.create_state(0.0, 0.0, 0.0)
			while c.forwardSpeed < speed:
				CarPhysics.step_car(c, 1.0, 0.0, 0.0, "f1", DT, open, s)
			for i in 1000:
				CarPhysics.step_car(c, 0.4, 0.0, steer * (1.0 if i % 300 < 150 else -1.0), "f1", DT, open, s)
				most = maxf(most, absf(c.roll))
	_check(rad_to_deg(most) < 25.0, "it doesn't roll over when thrown from side to side (leans %.0f°)" % rad_to_deg(most))
	_check(c.sph.size() == 11 * 4, "and it has its own bumpers and wheels to hit things with")
	var spool := {"frontAxle": "spool", "frontDiffOil": 100000.0, "rearDiffOil": 5000.0}
	var fitted := CarSetup.for_class(spool, "f1")
	_check(fitted.frontAxle == "gearDiff" and fitted.frontDiffOil == 10000.0 and fitted.rearDiffOil == 5000.0 and not CarSetup.suits(spool, "f1"), "no front diff or spool, but a rear diff to set")
	_check(CarFeel.field("mass").f1 == f.feel.mass and f.feel.drive_front == 0.0, "test mode starts from its own numbers")

	var car := CarVisual.new()
	car.livery = "scarlet"
	root.add_child(car)
	await process_frame
	var count := car.get_child_count()
	for hi: bool in [false, true]:
		car.set_detail(hi)
		car.set_car("f1")
		await process_frame
		_check(car.pivots.size() == 4 and absf(car.pivots[0].position.x - f.a) < 0.0005 and absf(car.pivots[2].position.x + f.b) < 0.0005, "its wheels are where the physics has them")
		_check(absf(car.pivot_heights[0] - f.wheel) < 0.0015 and absf(car.pivot_heights[2] - f.wheel) < 0.0015, "on wheels of its own")
		var wide := []
		for i in [0, 2]:
			var tyre := AABB()
			for mi: MeshInstance3D in Assets.meshes(car.spinners[i]):
				tyre = tyre.merge(mi.mesh.get_aabb()) if tyre.size != Vector3.ZERO else mi.mesh.get_aabb()
			_check(absf(tyre.size.y / 2.0 - car.pivot_heights[i]) < 0.0007, "which reach the ground")
			wide.append(tyre.size.z)
		_check(wide[1] > wide[0] + 0.002, "the back ones wider (%.0f and %.0f mm)" % [wide[0] * 1000.0, wide[1] * 1000.0])
		for part: Array in Liveries.stock_for("f1"):
			for id: String in part[1]:
				car.set_livery(id)
				_check(car.livery == id and car._body_material.albedo_texture != null and car._body_material.albedo_texture.resource_path.ends_with("f1_%s.jpg" % id), "it has %s paint" % id)
				_check(id in OnlineRace.LIVERY_IDS and CarVisual.LIVERY_BASES.has(id), "which goes online")
		var painted := 0
		for mi: MeshInstance3D in Assets.meshes(car._body):
			for i in mi.mesh.get_surface_count():
				painted += int(mi.get_surface_override_material(i) == car._body_material)
		_check(painted == 1, "one painted part (%d)" % painted)
		car.set_livery("retro")
		car.set_car("fwd")
		await process_frame
		_check(car.livery == "blaze", "the frontie can't wear the F1 car's own")
		car.set_car("f1")
		await process_frame
		_check(car.livery == "retro", "which it has back afterwards")
		car.set_livery("scarlet")
		car.pose_wheels(0.2, 1.0, [0.0, 0.0, 0.0, 0.0])
		_check(car._chassis.size() == (6 if hi else 0), "its own chassis is there" if hi else "with no chassis under the game's body")
		if hi:
			_check(absf(car._steer_link.position.z) > 0.003, "whose steering follows the wheels")
		car.set_car("tc")
		car.set_detail(false)
		await process_frame
		_check(car.get_child_count() == count and car.livery == "scarlet", "back to the touring car, with nothing left over")
	car.set_car("f1")
	_check(OnlineRace.CAR_IDS.find("f1") == 3 and OnlineRace.LIVERY_IDS.find("penlines") == 26 and OnlineRace.LIVERY_IDS.find("speckle") == 27, "the older cars and liveries keep their places online")
	_check(not Liveries.fits("dart", "tc") and not Liveries.fits("dart", "mtc") and Liveries.fits("dart", "f1") and not Liveries.fits("midas", "f1") and Liveries.is_stock("dart"), "its paint jobs are its own")

	_check(Liveries.folder().ends_with("f1_test_liveries"), "(run with -- --liveries-dir=<somewhere>/f1_test_liveries)")
	if Liveries.folder().ends_with("f1_test_liveries"):
		var to := Liveries.install_template("f1")
		_check(to.ends_with("F1/Template"), "the template goes in its folder")
		var psd := FileAccess.get_file_as_bytes(to.path_join("F1 template.psd"))
		_check(psd.size() > 1000000 and psd.slice(0, 4).get_string_from_ascii() == "8BPS", "unpacked, a Photoshop file")
		_check(FileAccess.get_file_as_string(to.path_join("README.txt")).contains("F1 Modern"), "with its instructions")
		var id := "custom:F1/Template/Painted F1.png"
		_check(Liveries.fits(id, "f1") and not Liveries.fits(id, "fwd") and not Liveries.fits(id, "tc") and not Liveries.fits(id, "mtc"), "its designs fit only it")
		car.set_detail(true)
		car.set_livery(id)
		_check(car.livery == id and car._body_material.albedo_texture == Liveries.texture(id), "the car wears one")
		_check(Liveries.guide_texture("f1") != null, "the guide's there")
	car.queue_free()
	await process_frame
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)

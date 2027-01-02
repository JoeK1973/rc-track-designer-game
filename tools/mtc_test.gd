## The MTC, the small front-wheel drive car: how it handles, and its shell.
##   godot --headless --path . --script res://tools/mtc_test.gd
extends SceneTree

const Assets = preload("res://scripts/assets.gd")
const Liveries = preload("res://scripts/liveries.gd")
const OnlineRace = preload("res://scripts/online/online_race.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const CarVisual = preload("res://scripts/car_visual.gd")
const TrackColliders = preload("res://scripts/track_colliders.gd")
const DT := 1.0 / 500.0

var failed := 0
var open := TrackColliders.new([], []) # nothing to hit


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


## How much tighter (+) or wider (-) the bend gets 0.1 s after the throttle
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
		if i == 49:
			after = c.yawRate / v.length()
		if v.length() > 1.0:
			slide = maxf(slide, rad_to_deg(absf(angle_difference(v.angle(), c.heading))))
	return [after / before - 1.0, slide]


## Its two motors, each on its best gears and timing: the 17.5T is quicker out of a slow corner, the 21.5T down a long straight (Joe).
func _motors() -> void:
	var best := {"17.5T": [99.0, 99.0], "21.5T": [99.0, 99.0]}
	for motor: String in best:
		for fdr: float in [4.5, 4.9, 5.5, 6.2]:
			for timing: float in ([45.0] if motor == "17.5T" else [40.0, 50.0, 60.0]):
				var s := CarSetup.derive(CarSetup.for_class({"fdr": fdr, "motor": motor, "motorTiming": timing}, "mtc"))
				var c := CarPhysics.create_state(0.0, 0.0, 0.0)
				for i in 600:
					CarPhysics.step_car(c, 0.25, 0.0, 0.8, "mtc", DT, open, s)
				var gone := 0.0
				var i := 0
				var early := 0.0
				while gone < 40.0 and i < 5000:
					CarPhysics.step_car(c, 1.0, 0.0, 0.8 * maxf(0.0, 1.0 - i / 125.0), "mtc", DT, open, s)
					i += 1
					gone += Vector2(c.vx, c.vy).length() * DT
					if early == 0.0 and gone >= 10.0:
						early = i * DT
				best[motor] = [minf(best[motor][0], early), minf(best[motor][1], i * DT)]
	_check(best["17.5T"][0] < best["21.5T"][0] - 0.02, "the 17.5T is quicker over 10 m out of a corner (%.2f s, 21.5T %.2f)" % [best["17.5T"][0], best["21.5T"][0]])
	_check(best["21.5T"][1] < best["17.5T"][1] - 0.02, "and the 21.5T over 40 m (%.2f s, 17.5T %.2f)" % [best["21.5T"][1], best["17.5T"][1]])


## On the power out of a bend, in the front-wheel drive cars: the pull comes back steadily as the steering comes off.
func _out_of_a_bend() -> void:
	for cls: String in ["mtc", "frontie", "beginner", "club", "pro", "modified"]:
		var its := CarSetup.derive(CarSetup.baseline(cls))
		for speed: float in [5.0, 7.0]:
			var c := CarPhysics.create_state(0.0, 0.0, 0.0)
			CarPhysics.fit_size(c, its.of(CarPhysics.car_of(cls)))
			c.vx = speed
			for i in 400:
				CarPhysics.step_car(c, clampf((speed - Vector2(c.vx, c.vy).length()) * 2.0 + 0.2, 0.0, 1.0), 0.0, CarPhysics.slow_steer(cls, 0.8, c.forwardSpeed), cls, DT, open, its)
			var pulls: Array = []
			for i in 300: # (all of it let go over 0.4 s, and 0.2 s more)
				if i % 50 == 0:
					pulls.append(Vector2(c.vx, c.vy).length())
				CarPhysics.step_car(c, 1.0, 0.0, CarPhysics.slow_steer(cls, 0.8 * maxf(0.0, 1.0 - i / 200.0), c.forwardSpeed), cls, DT, open, its)
			var jump := 0.0
			for i in range(2, pulls.size()):
				jump = maxf(jump, (pulls[i] - 2.0 * pulls[i - 1] + pulls[i - 2]) / 0.1)
			_check(jump < 3.5, "the %s pulls away steadily out of a bend at %.0f m/s (%.1f m/s² more in a tenth of a second)" % [cls, speed, jump])


func _init() -> void:
	_motors()
	_run.call_deferred()


func _run() -> void:
	var s := CarSetup.derive(CarSetup.default_setup())
	for at: Array in [[4.5, 0.8], [6.0, 0.5]]:
		var on := _bend("mtc", at[0], at[1], 1.0, 0.0, s)
		var off := _bend("mtc", at[0], at[1], 0.0, 0.0, s)
		var brake := _bend("mtc", at[0], at[1], 0.0, 0.6, s)
		_check(on[0] < -0.2, "at %.0f m/s it pushes wide on power (%d%%)" % [at[0], roundi(on[0] * 100)])
		_check(off[0] > 0.2, "and tucks in off it (%d%%)" % roundi(off[0] * 100))
		_check(maxf(maxf(on[1], off[1]), brake[1]) < 20.0, "without spinning, brakes included (%d°)" % roundi(maxf(maxf(on[1], off[1]), brake[1])))
	var m := s.mtc
	_check(absf(m.a + m.b - 0.225) < 1e-6 and m.shift < 0.0 and m.wheel < s.wheel and m.tf < s.tf and m.feel.mass < s.feel.mass, "it's shorter, narrower and lighter than the others, with its weight in its nose")
	var c := CarPhysics.create_state(0.0, 0.0, 0.0)
	for i in 1500:
		CarPhysics.step_car(c, 0.0, 0.0, 0.0, "mtc", DT, open, s)
	_check(c.wheels_down == 4 and absf(c.z - m.h) < 0.0006 and absf(c.pitch) < 0.01, "it sits level on its wheels at its ride height (%.1f mm out)" % ((c.z - m.h) * 1000.0))
	var top := {}
	for cls: String in ["beginner", "mtc", "frontie", "club"]:
		c = CarPhysics.create_state(0.0, 0.0, 0.0)
		for i in 5000:
			CarPhysics.step_car(c, 1.0, 0.0, 0.0, cls, DT, open, s)
		top[cls] = c.forwardSpeed
	_out_of_a_bend()
	_check(top.beginner < top.mtc and top.mtc < top.frontie, "quicker than Beginner, slower than the Frontie (%.0f, %.0f, %.0f km/h)" % [top.beginner * 3.6, top.mtc * 3.6, top.frontie * 3.6])
	var most := 0.0
	for speed: float in [4.0, 6.0, 8.5]:
		for steer: float in [-1.0, 1.0]:
			c = CarPhysics.create_state(0.0, 0.0, 0.0)
			while c.forwardSpeed < speed:
				CarPhysics.step_car(c, 1.0, 0.0, 0.0, "mtc", DT, open, s)
			for i in 1000:
				CarPhysics.step_car(c, 0.4, 0.0, steer * (1.0 if i % 300 < 150 else -1.0), "mtc", DT, open, s)
				most = maxf(most, absf(c.roll))
	_check(rad_to_deg(most) < 25.0, "it doesn't roll over when thrown from side to side (leans %.0f°)" % rad_to_deg(most))
	_check(c.sph.size() == 11 * 4, "and it has its own bumpers and wheels to hit things with")

	var car := CarVisual.new()
	car.livery = "scarlet"
	root.add_child(car)
	await process_frame
	var count := car.get_child_count()
	for hi: bool in [false, true]:
		car.set_detail(hi)
		car.set_car("mtc")
		await process_frame
		_check(car.pivots.size() == 4 and absf(car.pivots[0].position.x - m.a) < 0.0005 and absf(car.pivots[2].position.x + m.b) < 0.0005, "its wheels are where the physics has them")
		_check(absf(car.pivot_heights[0] - m.wheel) < 0.0001, "on its own small wheels")
		var tyre := AABB()
		for mi: MeshInstance3D in Assets.meshes(car.spinners[0]):
			tyre = tyre.merge(mi.mesh.get_aabb()) if tyre.size != Vector3.ZERO else mi.mesh.get_aabb()
		_check(absf(tyre.size.y / 2.0 - m.wheel) < 0.0005, "which are the right size")
		for id: String in OnlineRace.LIVERY_IDS:
			if Liveries.FWD_OWN.has(id) or Liveries.F1_OWN.has(id) or Liveries.CLASSIC_OWN.has(id) or Liveries.TC5_OWN.has(id) or Liveries.HATCH5_OWN.has(id) or Liveries.tour5_body(id) != "" or Liveries.extra_body(id) != "":
				continue
			car.set_livery(id)
			var file := "mtc_%s.jpg" % id if not id.begins_with("b_") or id == "b_splash" else "frontie_%s.jpg" % id.substr(2)
			_check(car.livery == id and car._body_material.albedo_texture != null and car._body_material.albedo_texture.resource_path.ends_with(file), "it has %s paint" % id)
			_check(car._shell == ("mtc_b" if id.begins_with("b_") else "mtc"), "on the shell that's painted for")
		# its second shell, in place of the first
		await process_frame
		var kids := car.get_child_count()
		car.set_livery("b_splash")
		await process_frame
		var names := []
		var painted := 0
		for mi: MeshInstance3D in Assets.meshes(car._body):
			for i in mi.mesh.get_surface_count():
				names.append(Assets.surface_material(mi, i).resource_name)
				painted += int(mi.get_surface_override_material(i) == car._body_material)
		_check(painted == 1 and "ClearWing" in names and "Glass" in names and "Clip" in names, "the second shell has its clear wing, windows and clips, and one painted part")
		_check(car.pivots.size() == 4 and absf(car.pivots[0].position.x - m.a) < 0.0005 and absf(car.pivots[2].position.x + m.b) < 0.0005 and absf(car.pivot_heights[0] - m.wheel) < 0.0001, "on the same wheels")
		_check(car._chassis.size() == (6 if hi else 0), "and the same chassis" if hi else "with no chassis under the game's body")
		car.set_livery("b_silver")
		await process_frame
		_check(car.get_child_count() == kids, "nothing's left over from the first")
		car.set_livery("midas")
		car.set_car("fwd")
		await process_frame
		_check(car.livery == "blaze", "the frontie can't wear the MTC's own")
		car.set_car("mtc")
		await process_frame
		_check(car.livery == "midas", "which it has back afterwards")
		car.set_livery("scarlet")
		car.pose_wheels(0.2, 1.0, [0.0, 0.0, 0.0, 0.0])
		if hi:
			_check(car._chassis.size() == 6 and absf(car._steer_link.position.z) > 0.003, "it has its own chassis, whose steering follows the wheels")
		car.set_car("fwd")
		await process_frame
		_check(absf(car.pivots[0].position.x - s.fwd.a) < 0.003, "straight to the frontie")
		car.set_car("tc")
		car.set_detail(false)
		await process_frame
		_check(car.get_child_count() == count and car.livery == "scarlet", "back to the touring car, with nothing left over")
	car.set_car("mtc")
	var listed := []
	for body: String in Liveries.SHELLS.mtc:
		for part: Array in Liveries.stock_for(body):
			listed.append_array(part[1].keys())
	listed.append_array(Liveries.FWD_OWN.keys())
	listed.append_array(Liveries.F1_OWN.keys())
	listed.append_array(Liveries.CLASSIC_OWN.keys())
	listed.append_array(Liveries.TC5_OWN.keys())
	listed.append_array(Liveries.HATCH5_OWN.keys())
	for own: Dictionary in Liveries.TOUR5_OWN.values():
		listed.append_array(own.keys())
	for extra: Dictionary in Liveries.EXTRA_BODIES.values():
		listed.append_array(extra.liveries.keys())
	_check(listed.size() == OnlineRace.LIVERY_IDS.size() and listed.all(func(id: String) -> bool: return id in OnlineRace.LIVERY_IDS and CarVisual.LIVERY_BASES.has(id)), "all %d on the list go online too" % listed.size())
	_check(not Liveries.fits("riptide", "tc") and Liveries.fits("riptide", "mtc") and Liveries.is_stock("riptide"), "the paint jobs are the MTC's")
	_check(Liveries.fits("b_splash", "mtc") and not Liveries.fits("b_splash", "fwd") and not Liveries.fits("b_blaze", "tc"), "and so is the second shell")
	_check(OnlineRace.LIVERY_IDS.find("midas") == 19 and OnlineRace.LIVERY_IDS.find("b_splash") == 20 and OnlineRace.LIVERY_IDS.find("penlines") == 26, "the older ones keep their places online")

	_check(Liveries.folder().ends_with("mtc_test_liveries"), "(run with -- --liveries-dir=<somewhere>/mtc_test_liveries)")
	if Liveries.folder().ends_with("mtc_test_liveries"):
		var to := Liveries.install_template("mtc")
		_check(to.ends_with("MTC/Template"), "the template goes in its folder")
		var psd := FileAccess.get_file_as_bytes(to.path_join("MTC template.psd"))
		_check(psd.size() > 1000000 and psd.slice(0, 4).get_string_from_ascii() == "8BPS", "unpacked, a Photoshop file")
		var id := "custom:MTC/Template/Painted MTC.png"
		_check(Liveries.fits(id, "mtc") and not Liveries.fits(id, "fwd") and not Liveries.fits(id, "tc"), "its designs fit only it")
		car.set_detail(true)
		car.set_livery(id)
		_check(car.livery == id and car._body_material.albedo_texture == Liveries.texture(id), "the MTC wears one")
		_check(Liveries.guide_texture("mtc") != null, "the guide's there")
		to = Liveries.install_template("mtc_b")
		_check(to.ends_with("MTC 2/Template") and FileAccess.get_file_as_bytes(to.path_join("Frontie template.psd")).size() > 1000000 and FileAccess.get_file_as_string(to.path_join("README.txt")).contains("shell 2"), "the second shell's template goes in its own folder")
		var second := "custom:MTC 2/Template/Painted frontie.png"
		_check(Liveries.fits(second, "mtc") and not Liveries.fits(second, "fwd") and Liveries.body_for(second, "mtc") == "mtc_b" and Liveries.body_for(id, "mtc") == "mtc", "designs go on the shell whose folder they're in")
		car.set_livery(second)
		_check(car.livery == second and car._shell == "mtc_b" and car._body_material.albedo_texture == Liveries.texture(second), "the MTC changes shell for one")
		car.set_livery("custom:MTC 2/not there.png")
		_check(car.livery == "b_blaze" and car._shell == "mtc_b", "a missing design is blue on the shell it was for")
		car.set_livery(id)
		_check(car.livery == id and car._shell == "mtc", "and back")
		_check(Liveries.guide_texture("mtc_b") != null, "its guide's there")
	car.queue_free()
	await process_frame
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)

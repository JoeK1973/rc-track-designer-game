## The 1:5 four-wheel drive touring car: its belt, diffs and brakes, how it handles, and its body. (Its engine
## and sound are the 1:5 touring car's: tc5_test.gd.)
##   godot --headless --path . --script res://tools/tour5_test.gd -- --liveries-dir=<somewhere>/tour5_test_liveries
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


## Ground with one grip under the front wheels and another under the back.
class Slippery extends "res://scripts/outdoor_driver.gd".Flat:
	var front := 1.0
	var back := 1.0
	var at := 0.0
	func grip_at(x: float, _y: float) -> float:
		return 0.6 * (front if x > at else back)


func _init() -> void:
	_run.call_deferred()


## Up to a speed in a straight line.
func _at(speed: float, s: CarSetup.Derived) -> CarPhysics.State:
	var c := CarPhysics.create_state(0.0, 0.0, 0.0)
	while c.forwardSpeed < speed:
		CarPhysics.step_car(c, 1.0, 0.0, 0.0, "tour5", DT, open, s)
	return c


## The default setup with some of its settings changed.
func _with(changes: Dictionary) -> CarSetup.Derived:
	var s := CarSetup.default_setup()
	s.tour5.merge(changes, true)
	return CarSetup.derive(s)


## Metres to stop from 14 m/s, and the most each end locks.
func _stop(s: CarSetup.Derived, brake: float) -> Array:
	var c := _at(14.0, s)
	var from := c.x
	var lock := [0.0, 0.0]
	for i in 4000:
		CarPhysics.step_car(c, 0.0, brake, 0.0, "tour5", DT, open, s)
		lock = [maxf(lock[0], c.lockF), maxf(lock[1], c.lock)]
		if c.forwardSpeed < 0.1:
			break
	return [c.x - from, lock[0], lock[1]]


func _run() -> void:
	var s := CarSetup.derive(CarSetup.default_setup())
	var f := s.tour5
	for at: Array in [[6.0, 1.0], [9.0, 0.8], [13.0, 0.5]]:
		var on := _bend("tour5", at[0], at[1], 0.5, 0.0, s)
		var off := _bend("tour5", at[0], at[1], 0.0, 0.0, s)
		var brake := _bend("tour5", at[0], at[1], 0.0, 0.4, s)
		_check(maxf(maxf(on[1], off[1]), brake[1]) < 25.0, "at %.0f m/s it doesn't spin on part throttle, off it or braking gently (%d°, %d°, %d°)" % [at[0], roundi(on[1]), roundi(off[1]), roundi(brake[1])])
	# What its two test drivers cured (28 Dec 2026).
	var floored := _bend("tour5", 11.0, 0.5, 1.0, 0.0, s)
	_check(floored[1] < 15.0, "nor floored in the middle of a corner (%d°)" % roundi(floored[1]))
	_check(absf(f.a + f.b - 0.53) < 1e-6 and f.feel.mass > 10.0 and f.petrol and f.belt and not s.tc5.belt and not s.belt, "an 11 kg car, 530 mm between its axles")
	var longer := _with({"longBase": 510}).tour5
	_check(absf(longer.a + longer.b - 0.51) < 1e-6, "or 510")
	var c := CarPhysics.create_state(0.0, 0.0, 0.0)
	for i in 1500:
		CarPhysics.step_car(c, 0.0, 0.0, 0.0, "tour5", DT, open, s)
	_check(c.wheels_down == 4 and absf(c.z - f.h) < 0.001 and absf(c.pitch) < 0.01, "it sits level on its wheels at its ride height (%.1f mm out)" % ((c.z - f.h) * 1000.0))
	c = CarPhysics.create_state(0.0, 0.0, 0.0)
	for i in 10000:
		CarPhysics.step_car(c, 1.0, 0.0, 0.0, "tour5", DT, open, s)
	_check(c.forwardSpeed * 3.6 > 86.0 and c.forwardSpeed * 3.6 < 94.0, "flat out at %.0f km/h" % (c.forwardSpeed * 3.6))

	print("brakes")
	var usual := _stop(s, 1.0)
	_check(usual[1] < 0.5 and usual[2] < 0.5, "it stops from 50 km/h in %.1f m without locking" % usual[0])
	open.terrain = Slippery.new() # (tarmac)
	var tarmac := _stop(s, 1.0)
	_check(tarmac[1] < 0.5 and tarmac[2] < 0.5, "nor on tarmac (%.1f m)" % tarmac[0])
	var hard := _stop(_with({"discBrake": 100.0}), 1.0)
	_check(hard[1] > 0.9 and hard[2] > 0.9, "too much locks all four together (%.1f m)" % hard[0])
	var spin := _bend("tour5", 11.0, 0.5, 0.0, 1.0, _with({"discBrake": 100.0}))
	_check(spin[1] < 45.0, "and it slides on rather than spinning round (%d°)" % roundi(spin[1]))
	open.terrain = null

	print("belt")
	# With the front wheels on ice, the belt gives the back ones what the front can't hold.
	var slippery := Slippery.new()
	open.terrain = slippery
	var got := []
	for ends: Array in [[1.0, 1.0], [0.15, 1.0], [1.0, 0.15], [0.15, 0.15]]:
		slippery.front = ends[0]
		slippery.back = ends[1]
		c = CarPhysics.create_state(0.0, 0.0, 0.0)
		for i in 500:
			slippery.at = c.x
			CarPhysics.step_car(c, 1.0, 0.0, 0.0, "tour5", DT, open, s)
		got.append(c.forwardSpeed)
	open.terrain = null
	_check(got[1] > got[3] * 1.5 and got[2] > got[3] * 1.5 and got[0] >= maxf(got[1], got[2]), "one end on ice, the other still pulls it away (%.1f, %.1f, %.1f, %.1f m/s)" % got)

	print("clutch, gears and diff")
	var after := {}
	for spring: String in ["low", "medium", "high"]:
		c = CarPhysics.create_state(0.0, 0.0, 0.0)
		var d := _with({"clutchSpring": spring, "trackGrip": "high"})
		for i in 400:
			CarPhysics.step_car(c, 1.0, 0.0, 0.0, "tour5", DT, open, d)
		after[spring] = c.forwardSpeed
	_check(after["low"] < after["medium"] and after["medium"] < after["high"], "the clutch: harder launches from low to high %s" % after)
	c = CarPhysics.create_state(0.0, 0.0, 0.0)
	var least := 1.0
	var gained := []
	for i in 900:
		var was := c.forwardSpeed
		CarPhysics.step_car(c, 1.0, 0.0, 0.0, "tour5", DT, open, s)
		least = minf(least, c.bog)
		if i in [150, 800]:
			gained.append((c.forwardSpeed - was) / DT)
	_check(least < 0.75 and c.bog > 0.9 and gained[1] > gained[0] * 1.2, "it bogs as it pulls away, then picks up (revs down to %d%%; %.1f then %.1f m/s²)" % [roundi(least * 100.0), gained[0], gained[1]])
	for i in 300:
		CarPhysics.step_car(c, 0.0, 0.0, 0.0, "tour5", DT, open, s)
	_check(c.bog == 1.0 and c.dragged < 0.1, "ready to do it again after lifting off")
	var oneway := _with({"diffFront": -1.0})
	var on := [_bend("tour5", 9.0, 0.5, 1.0, 0.0, _with({"diffFront": 2000000.0})), _bend("tour5", 9.0, 0.5, 1.0, 0.0, oneway)]
	var off := [_bend("tour5", 9.0, 0.5, 0.0, 0.0, s), _bend("tour5", 9.0, 0.5, 0.0, 0.0, oneway)]
	_check(off[1][0] > off[0][0] + 0.01 and off[1][1] < 30.0, "a one-way front diff turns in more off the power (%+.1f%%, %+.1f%%; slides %d°)" % [off[0][0] * 100.0, off[1][0] * 100.0, roundi(off[1][1])])
	_check(absf(on[1][0] - on[0][0]) < 0.02, "and on it, pulls like the thickest oil (%+.1f%%, %+.1f%%)" % [on[0][0] * 100.0, on[1][0] * 100.0])
	_check(_with({"diffFront": 2000000.0}).tour5.frontLock > _with({"diffFront": 100000.0}).tour5.frontLock + 0.05 and f.rearLock == CarSetup.big_lock(5000.0), "front oil up to 2 million, and grease in the back")
	_check(_with({"firstGear": 25}).tour5.maxSpeedFactor > 1.03 and _with({"firstGear": 23}).tour5.maxSpeedFactor < 0.97, "more teeth, a higher top speed")
	for end: Array in [["diffFront", "frontLock"], ["diffRear", "rearLock"]]:
		var locks := []
		for oil: int in [1000, 5000, 20000, 100000]:
			locks.append(_with({end[0]: oil}).tour5.get(end[1]))
		_check(locks[0] < 0.2 and locks[0] < locks[1] and locks[1] < locks[2] and locks[2] < locks[3] and locks[3] > 0.7, "%s: thicker oil, tighter %s" % [end[0], locks])

	print("setup")
	var most := 0.0
	for speed: float in [8.0, 13.0, 18.0]:
		for steer: float in [-1.0, 1.0]:
			c = _at(speed, s)
			for i in 1000:
				CarPhysics.step_car(c, 0.4, 0.0, steer * (1.0 if i % 400 < 200 else -1.0), "tour5", DT, open, s)
				most = maxf(most, absf(c.roll))
	_check(rad_to_deg(most) < 25.0, "it doesn't roll over when thrown from side to side (leans %.0f°)" % rad_to_deg(most))
	_check(c.sph.size() == 16 * 4 and c.reach > 0.5, "and it has its own bumpers and wheels to hit things with")
	var touring := CarSetup.default_setup()
	touring.front.spring = 3.4
	touring.brakeStrength = 30.0
	touring.punch = 9.0
	var same := CarSetup.derive(touring).tour5
	_check(same.kWheelF == f.kWheelF and same.brakeDecel == f.brakeDecel and same.punchRate == f.punchRate, "a touring car's settings do nothing to it")
	var fitted := CarSetup.for_class(touring, "tour5")
	_check(fitted.punch == CarSetup.DEFAULT_SETUP.punch and fitted.tour5 == CarSetup.DEFAULT_SETUP.tour5 and not CarSetup.suits(touring, "tour5"), "an older setup loads with its own settings at their baseline")
	touring.car = "tour5"
	touring.tour5.diffRear = 1000.0
	_check(CarSetup.for_class(JSON.parse_string(JSON.stringify(touring)), "tour5").tour5.diffRear == 1000.0 and CarSetup.suits(touring, "tour5") and CarSetup.for_class(touring, "club").tour5.diffRear == 0.0, "its settings are saved, for it alone")
	# Every setting goes to the ends of its range without upsetting the car.
	var fields: Array = []
	for section: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/setup_fields.json")).sections:
		fields.append_array(section.fields.filter(func(x: Dictionary) -> bool: return x.get("tour5", false)))
	var keys: Array = CarSetup.DEFAULT_SETUP.tour5.keys().filter(func(k: String) -> bool: return not k.begins_with("tyre") and not k.ends_with("For")) # (those are for older versions)
	_check(fields.size() == keys.size() and fields.all(func(x: Dictionary) -> bool: return x.key in keys), "all %d are on its setup sheet" % fields.size())
	var bad: Array[String] = []
	for x: Dictionary in fields:
		for v in ([x.options[0].value, x.options[-1].value] if x.has("options") else [x.min, x.max]):
			var ds := _with({x.key: v})
			var e := CarPhysics.create_state(0.0, 0.0, 0.0)
			for i in 700:
				CarPhysics.step_car(e, 1.0 if i < 300 else 0.3, 0.0, 0.0 if i < 300 else 0.6, "tour5", DT, open, ds)
			if not is_finite(e.x) or e.wheels_down < 2 or absf(e.roll) > 0.12 or absf(e.z - ds.tour5.h) > 0.008 or e.forwardSpeed < 2.0:
				bad.append("%s %s" % [x.key, v])
	_check(bad.is_empty(), "each works at both ends of its range %s" % [bad])
	_check(CarFeel.field("mass").tour5 == f.feel.mass, "test mode starts from its own numbers")
	for x: Dictionary in CarFeel.FIELDS:
		var range := CarFeel.limits(x, "tour5")
		if CarFeel.has_car(x, "tour5") and (x.tour5 < range[0] or x.tour5 > range[1]):
			_check(false, "%s is outside its slider" % x.key)

	var car := CarVisual.new()
	car.livery = "scarlet"
	root.add_child(car)
	await process_frame
	var count := car.get_child_count()
	for hi: bool in [false, true]:
		car.set_detail(hi)
		car.set_car("tour5")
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
		_check(absf(wide[1] - wide[0]) < 0.0005, "the same all round (%.0f mm wide)" % (wide[0] * 1000.0))
		for body: String in Liveries.TOUR5_OWN:
			for id: String in Liveries.TOUR5_OWN[body]:
				car.set_livery(id)
				_check(car.livery == id and car._shell == body and car._body_material.albedo_texture != null and car._body_material.albedo_texture.resource_path.ends_with("tour5_%s.jpg" % id), "%s: it has %s paint" % [body, id])
				_check(id in OnlineRace.LIVERY_IDS and CarVisual.LIVERY_BASES.has(id) and Liveries.is_stock(id) and Liveries.display_name(id) != id, "which goes online")
			var painted := 0
			var size := AABB()
			for mi: MeshInstance3D in Assets.meshes(car._body):
				size = size.merge(mi.mesh.get_aabb()) if size.size != Vector3.ZERO else mi.mesh.get_aabb()
				for i in mi.mesh.get_surface_count():
					painted += int(mi.get_surface_override_material(i) == car._body_material)
			_check(painted == 1, "one painted part (%d)" % painted)
			_check(size.size.x > 0.86 and size.size.x < 1.0 and size.size.y < 0.32 and size.size.z < 0.44, "about the size of a 1:5 body %s" % size.size)
			_check(absf(car.pivots[0].position.x - f.a) < 0.0005 and absf(car.pivots[2].position.x + f.b) < 0.0005, "on the same wheelbase")
		car.set_livery("ss_glacier")
		car.set_car("fwd")
		await process_frame
		_check(car.livery == "blaze", "the frontie can't wear its paint")
		car.set_car("tour5")
		await process_frame
		_check(car.livery == "ss_glacier" and car._shell == "tour5_sport", "which it has back afterwards")
		car.set_livery("ss_copper")
		car.pose_wheels(0.2, 1.0, [0.0, 0.0, 0.0, 0.0])
		_check(car._chassis.size() == (6 if hi else 0), "its own chassis is there" if hi else "with no chassis under the game's body")
		if hi:
			_check(absf(car._steer_link.position.z) > 0.003, "whose steering follows the wheels")
		car.set_wheelbase(0.51)
		_check(absf(car.pivots[0].position.x - car.pivots[2].position.x - 0.51) < 1e-4, "its wheels move for a shorter wheelbase")
		car.set_wheelbase(0.53)
		car.set_car("tc")
		car.set_detail(false)
		await process_frame
		_check(car.get_child_count() == count and car.livery == "blaze", "back to the touring car, with nothing left over")
	car.set_car("tour5")
	car.set_livery("scarlet")
	_check(car.livery == "ss_wildfire" and car._shell == "tour5_sport", "another car's livery isn't for it: it has its plain one")
	_check(OnlineRace.CAR_IDS.find("tc5") == 5 and OnlineRace.CAR_IDS.find("hatch5") == 6 and OnlineRace.CAR_IDS.find("tour5") == 7 and OnlineRace.LIVERY_IDS.find("speckle") == 27 and OnlineRace.LIVERY_IDS.find("ember") == 32 and OnlineRace.LIVERY_IDS.find("apex") == 37 and OnlineRace.LIVERY_IDS.find("rally") == 42 and OnlineRace.LIVERY_IDS.find("ss_wildfire") == 47 and OnlineRace.LIVERY_IDS.find("vn_venom") == 53 and OnlineRace.LIVERY_IDS.find("gc_blaze") == 59, "the older cars and liveries keep their places online")
	for other: String in ["tc", "fwd", "mtc", "f1", "classic", "tc5", "hatch5"]:
		_check(not Liveries.fits("ss_glacier", other) and not Liveries.fits(Liveries.plain(other), "tour5"), "%s: neither wears the other's" % other)
	for mine: String in ["ss_wildfire", "ss_jade", "custom:nothing.png", ""]:
		var others := Liveries.rivals("tour5", mine)
		var had := {}
		for i in 5:
			had[others[i]] = true
		_check(had.size() == 5 and not mine in others and others.all(func(id) -> bool: return Liveries.fits(id, "tour5")), "five computer cars have five other liveries (%s)" % mine)
	_check(Liveries.rivals("tc5").is_empty(), "(only this car's)")

	_check(Liveries.folder().ends_with("tour5_test_liveries"), "(run with -- --liveries-dir=<somewhere>/tour5_test_liveries)")
	if Liveries.folder().ends_with("tour5_test_liveries"):
		car.set_detail(true)
		for body: String in Liveries.TOUR5_OWN:
			var to := Liveries.install_template(body)
			var named: String = Liveries.FOLDERS[body]
			_check(to.ends_with(named + "/Template"), "%s: the template goes in its folder" % body)
			var psd := FileAccess.get_file_as_bytes(to.path_join(Liveries.FILES[body][1].trim_suffix(".gz")))
			_check(psd.size() > 1000000 and psd.slice(0, 4).get_string_from_ascii() == "8BPS", "unpacked, a Photoshop file")
			_check(FileAccess.get_file_as_string(to.path_join("README.txt")).contains(named), "with its instructions")
			var id := "custom:%s/Template/%s" % [named, Liveries.FILES[body][0]]
			_check(Liveries.fits(id, "tour5") and Liveries.body_for(id, "tour5") == body and ["hatch5", "tc5", "tc", "mtc"].all(func(c) -> bool: return not Liveries.fits(id, c)), "its designs fit only it")
			car.set_livery(id)
			_check(car.livery == id and car._shell == body and car._body_material.albedo_texture == Liveries.texture(id), "the car wears one, on that body")
			_check(Liveries.guide_texture(body) != null, "the guide's there")
	car.queue_free()

	print("the Livery Viewer's body-off button")
	var viewer: Control = load("res://scripts/livery_viewer.gd").new()
	root.add_child(viewer)
	await process_frame
	for id: String in ["tour5"]:
		viewer.car = id
		viewer._car.set_car(id)
		viewer._body_button.pressed.emit()
		_check(viewer._car._body_off and viewer._body_button.text == "Put the body back on", "%s: it lifts the body off" % id)
		await create_timer(0.5).timeout
		var shown: Node3D = viewer._car
		_check(not shown._body.visible and shown._chassis.size() >= 6 and shown._chassis[0].visible and (shown._inside == null or not shown._inside.visible), "leaving the chassis")
		shown.set_livery("ss_jade")
		shown._rebuild()
		_check(not shown._body.visible, "which stays bare when the car's rebuilt")
		viewer._body_button.pressed.emit()
		await create_timer(0.5).timeout
		_check(shown._body.visible and shown._body.position.y == 0.0 and not shown._body_off, "and puts it back where it was")
	viewer._body_button.pressed.emit()
	viewer._list.item_selected.emit(viewer._ids.find("ss_solar"))
	_check(not viewer._car._body_off, "choosing a livery puts it back on")
	viewer.current = "ss_wildfire"
	viewer._body = "tour5_sport"
	viewer._show_shells()
	var buttons: Array = viewer._shells.get_children().filter(func(b) -> bool: return b is Button and not b.is_queued_for_deletion())
	_check(viewer._shells.visible and buttons.map(func(b) -> String: return b.text) == ["Sports saloon", "Sports coupé"], "there's a button for each body")
	buttons[1].pressed.emit()
	await process_frame
	_check(viewer._body == "tour5_vee" and viewer._ids.has("vn_venom") and not viewer._ids.has("ss_wildfire") and viewer._car._shell == "tour5_vee", "which shows that body and its liveries")
	viewer.queue_free()
	await _outdoors_only()
	await process_frame
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)


## Joe's rule: the petrol cars are only for eight of the outdoor tracks.
func _outdoors_only() -> void:
	var hall := {"name": "Hall", "trackLength": 20.0, "trackWidth": 10.0, "pieces": []}
	var circuit: Dictionary = load("res://scripts/track_loader.gd").outdoor_tracks().filter(func(t) -> bool: return t.outdoor.contains("/cotswold/"))[0]
	_check(CarPhysics.class_on("tour5", circuit) == "tour5" and CarPhysics.class_on("tour5", hall) == "club", "it races outdoors, and is Novice indoors")
	_check(CarPhysics.SPEED_CLASSES.keys().all(func(c) -> bool: return c in CarSetup.BIG or CarPhysics.suits_track(c, hall)), "every other class goes indoors")
	var all: Array = load("res://scripts/track_loader.gd").outdoor_tracks()
	var at: Array = all.filter(func(t) -> bool: return CarPhysics.suits_track("tour5", t)).map(func(t) -> String: return t.outdoor.get_base_dir().get_file())
	var once := {}
	for t in at:
		once[t] = true
	at = once.keys()
	at.sort()
	_check(at == ["brookland", "cotswold", "craigavon", "crystal_palace", "homestead", "mendip", "snetterton", "stannes", "wombwell"] and CarPhysics.SPEED_CLASSES.keys().all(func(c) -> bool: return c in CarSetup.BIG or all.all(func(t) -> bool: return CarPhysics.suits_track(c, t))), "it's for Joe's eight tracks (%s), and every other class goes to them all" % [at])
	_check(CarPhysics.class_on("tour5", {"outdoor": {"track": "tibshelf"}, "pieces": null}) == "club" and CarPhysics.class_on("tour5", {"outdoor": {"track": "cotswold"}, "pieces": null}) == "tour5", "online rooms and their meetings too")
	var page = load("res://scripts/single_player_page.gd").new()
	page.local_tracks = [circuit, hall]
	page.prefs.speed_class = "tour5"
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
	_check(asked == ["tour5", "club", "tour5"], "and that's what starts (%s)" % [asked])
	page.queue_free()
	var board = load("res://scripts/leaderboard_page.gd").new()
	root.add_child(board)
	await process_frame
	_check(not board._classes.has("tour5") and board._classes.has("classic") and board._class.item_count == board._classes.size(), "the lap record boards, all indoor tracks, leave it out")
	board.queue_free()

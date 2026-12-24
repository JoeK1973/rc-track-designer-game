## The front-wheel drive "frontie": how it handles, and its shell.
##   godot --headless --path . --script res://tools/frontie_test.gd
extends SceneTree

const Assets = preload("res://scripts/assets.gd")
const Liveries = preload("res://scripts/liveries.gd")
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


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var s := CarSetup.derive(CarSetup.default_setup())
	for at: Array in [[5.0, 0.8], [7.0, 0.5]]:
		var on := _bend("frontie", at[0], at[1], 1.0, 0.0, s)
		var off := _bend("frontie", at[0], at[1], 0.0, 0.0, s)
		var brake := _bend("frontie", at[0], at[1], 0.0, 0.6, s)
		_check(on[0] < -0.2, "at %.0f m/s it pushes wide on power (%d%%)" % [at[0], roundi(on[0] * 100)])
		_check(off[0] > 0.2, "and tucks in off it (%d%%)" % roundi(off[0] * 100))
		_check(maxf(maxf(on[1], off[1]), brake[1]) < 20.0, "without spinning, brakes included (%d°)" % roundi(maxf(maxf(on[1], off[1]), brake[1])))
	_check(is_equal_approx(s.a, CarSetup.NOMINAL_LENGTH / 2.0) and s.fwd.a < s.a and s.shift == 0.0, "the 4WD car's weight is where it was; the frontie's is in its nose")

	var car := CarVisual.new()
	car.livery = "scarlet"
	root.add_child(car)
	await process_frame
	var count := car.get_child_count()
	var front: float = car.pivots[0].position.x
	var tag := Label3D.new()
	car.add_child(tag)
	for hi: bool in [false, true]:
		car.set_detail(hi)
		car.set_car("fwd")
		await process_frame
		_check(car.pivots.size() == 4 and absf(car.pivots[0].position.x - front - s.fwd.shift) < 0.003, "its wheels have moved to its own axles")
		_check(absf(car.pivots[0].position.x - s.fwd.a) < 0.003, "which are where the physics has them")
		car.set_livery("custom:not there.png")
		_check(car._body_material.albedo_texture != null, "it has paint, even for a design made for the touring car")
		car.set_livery("scarlet")
		car.set_livery("penlines")
		_check(car.livery == "penlines" and car._body_material.albedo_texture.resource_path.ends_with("frontie_penlines.jpg"), "it has its own paint job")
		car.set_car("tc")
		await process_frame
		_check(car.livery == "blaze" and not Liveries.fits("penlines", "mtc") and Liveries.stock_for("fwd")[0][1].has("penlines"), "which only it can wear")
		car.set_car("fwd")
		await process_frame
		car.set_livery("scarlet")
		car.pose_wheels(0.2, 1.0, [0.0, 0.0, 0.0, 0.0])
		car.set_car("tc")
		car.set_detail(false)
		await process_frame
		_check(car.get_child_count() == count + 1 and is_instance_valid(tag) and car.livery == "scarlet", "back to the touring car, with nothing left over")
	car.set_car("fwd")
	car.set_detail(true)
	await process_frame
	_check(car._chassis.size() == 7 and car._steer_link != null, "it has its own chassis under the detailed body (%d parts)" % car._chassis.size())
	car.pose_wheels(0.3, 0.0)
	_check(absf(car._steer_link.position.z) > 0.003, "whose steering follows the wheels")

	# The posts and clips are plain black, not paint, on both bodies.
	for hi in [false, true]:
		var model := car._model(hi)
		var body := model.find_child("Body", true, false)
		var high := 0 # corners of black plastic above the bonnet, where only the posts are
		var painted := 0
		for mi: MeshInstance3D in Assets.meshes(body):
			for k in mi.mesh.get_surface_count():
				var plain: bool = Assets.surface_material(mi, k).resource_name == "Underside"
				for v: Vector3 in mi.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
					if absf(v.x - 0.151) < 0.008 and absf(absf(v.z) - 0.032) < 0.008 and v.y > 0.0735:
						if plain:
							high += 1
						else:
							painted += 1
		_check(high > 20 and painted == 0, "the front posts are black plastic (%d, %d painted)" % [high, painted])
		model.free()

	# Painted designs: each car's own.
	_check(Liveries.folder().ends_with("frontie_test_liveries"), "(run with -- --liveries-dir=<somewhere>/frontie_test_liveries)")
	if Liveries.folder().ends_with("frontie_test_liveries"):
		var to := Liveries.install_template("fwd")
		_check(to.ends_with("Frontie/Template"), "the template goes in its folder")
		var psd := FileAccess.get_file_as_bytes(to.path_join("Frontie template.psd"))
		_check(psd.size() > 1000000 and psd.slice(0, 4).get_string_from_ascii() == "8BPS", "unpacked, a Photoshop file (%d MB)" % (psd.size() / 1000000))
		var id := "custom:Frontie/Template/Painted frontie.png"
		_check(Liveries.list_custom().any(func(c) -> bool: return c.id == id), "the painted example is listed")
		_check(Liveries.fits(id, "fwd") and not Liveries.fits(id, "tc") and not Liveries.fits(id, "mtc") and Liveries.fits("custom:mine.png", "tc") and not Liveries.fits("custom:mine.png", "fwd"), "and fits only the frontie")
		car.set_livery(id)
		_check(car.livery == id and car._body_material.albedo_texture == Liveries.texture(id), "the frontie wears it")
		car.set_car("tc")
		await process_frame
		_check(car.livery == "blaze", "the touring car doesn't")
		_check(Liveries.guide_texture("fwd") != null and Liveries.guide_texture("fwd").get_width() == 4096, "the guide's there")
	car.queue_free()
	await process_frame
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)

## Cars stand on the ground as it's drawn on every outdoor track (scripts/drawn_ground.gd).
##   godot --headless --path . --script res://tools/ground_test.gd
extends SceneTree

const CarVisual = preload("res://scripts/car_visual.gd")
const DrawnGround = preload("res://scripts/drawn_ground.gd")

var failed := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	failed += 0 if ok else 1


func _run() -> void:
	for name in DirAccess.get_directories_at("res://tracks"):
		if not FileAccess.file_exists("res://tracks/%s/track.json" % name):
			continue
		var o: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tracks/%s/track.json" % name)).outdoor
		var g := DrawnGround.new("res://tracks/" + name)
		_check(g._map.size() == g._w * g._h and g._w == ceili(int(o.nx) * float(o.grid) / DrawnGround.CELL) and g._h == ceili(int(o.ny) * float(o.grid) / DrawnGround.CELL), "%s has a map of its size" % name)
		g.free()
	var none := DrawnGround.new()
	_check(none.lift(3.0, 3.0) == 0.0, "without a map nothing moves")
	none.free()

	# A 3 mm layer over the left half (z < 1).
	var g := DrawnGround.new()
	g._w = 40
	g._h = 40
	g._map.resize(1600)
	for k in 1600:
		g._map[k] = DrawnGround.ZERO + (30 if k < 800 else 0)
	root.add_child(g)
	var car := CarVisual.new()
	root.add_child(car)
	for turn: float in [0.0, 2.0]:
		car.transform = Transform3D(Basis(Vector3.UP, turn), Vector3(1.0, 0.02, 0.4))
		await process_frame
		await process_frame
		await process_frame
		_check(absf(car.position.y - 0.023) < 1e-5 and car.basis.y.y > 0.99999, "on the layer the car's up by it, once however many frames go by")
	car.transform = Transform3D(Basis.IDENTITY, Vector3(1.0, 0.02, 1.0))
	await process_frame
	await process_frame
	_check(absf(car.position.y - 0.0215) < 1e-4 and absf((car.transform * Vector3(0.0, 0.0, -0.08)).y - 0.023) < 1e-4 and absf((car.transform * Vector3(0.0, 0.0, 0.08)).y - 0.02) < 1e-4, "half on it, it tips to match")
	car.transform = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(1.0, 0.02, 1.0)) # (facing z)
	await process_frame
	await process_frame
	_check(absf((car.transform * Vector3(-0.128, 0.0, 0.0)).y - 0.023) < 1e-4, "nose to tail too")
	var over := Transform3D(Basis(Vector3.RIGHT, PI), Vector3(1.0, 0.05, 0.4))
	_check(g.settled(over, 0.128, 0.08) == over, "on its roof it's left alone")
	car.queue_free()
	g.queue_free()
	await process_frame
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)

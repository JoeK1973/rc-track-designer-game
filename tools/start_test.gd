## Cars wait on the ground for the start, on every outdoor track: yours in
## practice and on the grid, and the computer's.
##   godot --headless --xr-mode off --path . --script res://tools/start_test.gd -- --desktop --no-update
## (Runs the game itself: give config/name a test name first.)
extends SceneTree

const CarPhysics = preload("res://scripts/car_physics.gd")

var failed := 0


class Hill:
	const SLOPE := Vector2(0.12, -0.07)
	func height_at(x: float, y: float) -> float:
		return SLOPE.x * x + SLOPE.y * y


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	for track: Dictionary in main.outdoor_tracks:
		for mode: String in ["open", "race"]:
			main._start_session({"track": track, "mode": mode, "minutes": 5, "speed_class": "club", "ai": 3, "skill": "medium", "race_laps": 3})
			for i in 3:
				await process_frame
			var worst := 0.0
			var cars: Array = [[main.car, main.car_visual]]
			for d in main.ai_cars:
				cars.append([d.car, d.visual])
			for c in cars:
				worst = maxf(worst, absf(c[1].position.y - main._ground_height(c[0].x, c[0].y)))
			_check(main.session_state == "countdown" and cars.size() == (4 if mode == "race" else 1) and worst < 0.02,
				"%s, %s: %d waiting, at most %.1f cm off the ground" % [track.name, mode, cars.size(), worst * 100.0])
			# Let go, it stays down.
			if mode == "open":
				var was: Vector3 = CarPhysics.view_origin(main.car)
				var stood: Quaternion = CarPhysics.view_quat(main.car)
				var began: float = main.sim_time
				main.countdown = 0.0
				var moved := 0.0
				var tipped := 0.0
				for i in 60:
					await process_frame
					moved = maxf(moved, absf(CarPhysics.view_origin(main.car).y - was.y))
					tipped = maxf(tipped, rad_to_deg(CarPhysics.view_quat(main.car).angle_to(stood)))
				_check(main.sim_time > began + 0.3 and moved < 0.004 and tipped < 0.6, "let go, it stays as it was (%.1f mm, %.2f°)" % [moved * 1000.0, tipped])
	# On a hill, whichever way it faces, the physics leaves it as it was stood.
	var hill := Hill.new()
	var s = main.derived
	for facing in [0.0, 1.0, 2.5, -1.6]:
		var c := CarPhysics.create_state(0.3, -0.2, facing)
		CarPhysics.find_ground(c, hill)
		CarPhysics.place(c, s)
		var up := CarPhysics.view_quat(c) * Vector3.UP
		var off := rad_to_deg(up.angle_to(Vector3(-Hill.SLOPE.x, 1.0, -Hill.SLOPE.y).normalized()))
		_check(off < 0.1, "facing %.1f on a hill, it stands at the hill's slope (%.2f° out)" % [facing, off])
	print("FAILED %d" % failed if failed else "all passed")
	main._quit()
	await create_timer(3.0).timeout
	quit(1 if failed else 0)

## Checks the indoor tracks that come with the game: they load, the way round is found with its
## checkpoints, they're in the menu, a room gets them whole, and Forest's hall is the right way round.
##   godot --headless --fixed-fps 60 --path . --script res://tools/indoor_tracks_test.gd
extends SceneTree

const TrackLoader = preload("res://scripts/track_loader.gd")
const HallBuilder = preload("res://scripts/hall_builder.gd")

var failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	failed += int(not ok)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 5:
		await process_frame
	var all := TrackLoader.indoor_tracks()
	_check(all.size() == TrackLoader.BUILT_IN_INDOOR.size() and all.size() == 3 and all.filter(func(t) -> bool: return t.hall == "crewe").size() == 2, "all three are there, two of them at Crewe")
	for t: Dictionary in all:
		print(t.name)
		main._start_session({"track": t, "mode": "open", "minutes": 5, "speed_class": "club"})
		main._join_field_thread()
		main._take_gates()
		var length := 0.0
		for i in main.gates.points.size():
			length += main.gates.points[i].distance_to(main.gates.points[(i + 1) % main.gates.points.size()])
		_check(main.gates.ok and length > 70.0 and length < 130.0, "a lap of %.0f m, with %d checkpoints" % [length, main.gates.at.size()])
		var sent = TrackLoader.normalise(JSON.parse_string(JSON.stringify(main._room_track(t))))
		_check(sent.pieces.size() == t.pieces.size() and sent.hall == t.hall and sent.hallTurned == t.hallTurned, "a room gets all of it")
		if t.hall == "crewe":
			var floor_: MeshInstance3D = main.world.find_child("Hall", true, false).get_child(0)
			_check((floor_.mesh as PlaneMesh).size.distance_to(Vector2(34.05, 24.45)) < 0.02 and t.pitTables.size() == 20, "the hall at Crewe is its real size, with its pits behind the drivers")
		if t.hall == "fod":
			var sign_: Node3D = null
			for m: Node in main.world.find_children("*", "MeshInstance3D", true, false):
				var mat = m.material_override if m.material_override != null else (m.mesh.surface_get_material(0) if m.mesh != null and m.mesh.get_surface_count() > 0 else null)
				if mat is StandardMaterial3D and mat.albedo_texture != null and mat.albedo_texture.resource_path.contains("forest_oak"):
					sign_ = m
			_check(sign_ != null and (sign_.global_transform * sign_.get_aabb()).get_center().z < 0.0 and t.rostrum == "bottom", "the sign is across the track from the drivers")
	main._set_menu(true, "home")
	main.menu._go_single()
	var page = main.menu._single
	page._set_pref("source", "indoor")
	_check(page._shown.size() == 3 and page._selected_track() != null and not page._order._newest.visible, "and they're in the menu")
	page._set_pref("source", "local")
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)

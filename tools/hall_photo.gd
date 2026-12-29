## Development aid: pictures of an indoor track's hall from given places, to lay
## beside photos of the real one.
##   godot --path . --xr-mode off --script res://tools/hall_photo.gd -- --desktop --no-update \
##     --practice --track=<track.json> --cams=<cams.json> --out=<folder>
## cams.json: {"k1": lens, "cams": {name: [along the drivers' front, away from
## their wall, height, yaw, pitch, roll, focal length in pixels of a 2000 wide picture]},
## "size": [2000, 1128]} (left out: that)
extends SceneTree

var size := Vector2i(2000, 1128)


func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.get_slice("=", 1)
	return ""


func _initialize() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	_go.call_deferred(main)


func _go(main: Node) -> void:
	for i in 150: # (the soft shadows take a few dozen frames to bake)
		await process_frame
	var asked: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_arg("cams")))
	var cams: Dictionary = asked.cams
	if asked.has("size"):
		size = Vector2i(int(asked.size[0]), int(asked.size[1]))
	var hall: Node3D = main.world.find_child("Hall", true, false)
	var bounds := AABB()
	# (its floor: a balcony goes back beyond the walls)
	var floor_: MeshInstance3D = hall.get_child(0)
	var across: Vector2 = (floor_.mesh as PlaneMesh).size
	bounds = AABB(floor_.position - Vector3(across.x, 0, across.y) / 2.0, Vector3(across.x, 1, across.y))
	var f := Vector3(roundf(cos(main.placement.facing)), 0, roundf(sin(main.placement.facing)))
	var r := Vector3(-f.z, 0, f.x)
	var mid := bounds.get_center() * Vector3(1, 0, 1)
	# The corner between the drivers' wall and the one on their left.
	var corner := mid - f * absf(f.dot(bounds.size)) / 2.0 - r * absf(r.dot(bounds.size)) / 2.0
	var view := SubViewport.new()
	view.size = size
	view.world_3d = root.world_3d
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var cam := Camera3D.new()
	cam.near = 0.05
	view.add_child(cam)
	cam.current = true
	print("size across ", absf(r.dot(bounds.size)), " along ", absf(f.dot(bounds.size)))
	for key: String in cams:
		var c: Array = cams[key]
		var look := (f * cos(c[3]) + r * sin(c[3])) * cos(c[4]) + Vector3.DOWN * sin(c[4])
		cam.position = corner + r * c[0] + f * c[1] + Vector3.UP * c[2]
		cam.look_at(cam.position + look, Vector3.UP)
		cam.rotate_object_local(Vector3.BACK, -c[5])
		cam.fov = rad_to_deg(2.0 * atan(size.y / 2.0 / c[6]))
		for i in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png(_arg("out").path_join("view_%s.png" % key))
		var info := RenderingServer.viewport_get_render_info(view.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var tris := RenderingServer.viewport_get_render_info(view.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		print(key, " draws ", info, " triangles ", tris)
	main._quit()

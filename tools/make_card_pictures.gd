## The pictures on Single player's cards (scripts/cards.gd), in assets/cards. In a window, not headless:
##   godot --path . --xr-mode off --resolution 960x600 --script res://tools/make_card_pictures.gd -- --desktop --no-update cars [car ...]
##   ... tracks [track or track_layout ...]   (none named: all of them)
## Then open the project in the editor (or --import), so the new ones are imported.
extends SceneTree

const Cards = preload("res://scripts/cards.gd")


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	if a.has("cars"):
		await _cars(a.slice(a.find("cars") + 1))
	elif a.has("tracks"):
		await _tracks(a.slice(a.find("tracks") + 1))
	quit()


func _cars(only: Array) -> void:
	var CarVisual = load("res://scripts/car_visual.gd")
	var vp := SubViewport.new()
	vp.size = Vector2i(1440, 880)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.3, 0.31, 0.34)
	sm.sky_horizon_color = Color(0.45, 0.46, 0.5)
	sm.ground_horizon_color = Color(0.2, 0.2, 0.22)
	sm.ground_bottom_color = Color(0.04, 0.04, 0.05)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	for l in [[Vector3(-45, 50, 0), 2.4], [Vector3(-20, 130, 0), 0.9], [Vector3(-10, 200, 0), 1.2]]:
		var d := DirectionalLight3D.new()
		d.rotation_degrees = l[0]
		d.light_energy = l[1]
		vp.add_child(d)
	var cam := Camera3D.new()
	cam.fov = 24.0
	cam.near = 0.01
	vp.add_child(cam)
	for car: String in CarVisual.CHASSIS.keys() + ["mini"]:
		if not only.is_empty() and not only.has(car):
			continue
		var ids: Array = []
		for part: Array in Cards.liveries_of(car):
			ids.append_array(part[1].keys())
		var sheet := Image.create_empty(Cards.CAR.x * Cards.ACROSS, Cards.CAR.y * ceili(float(ids.size()) / Cards.ACROSS), false, Image.FORMAT_RGBA8)
		for i in ids.size():
			var v = CarVisual.new()
			v.car = car
			v.livery = ids[i]
			vp.add_child(v)
			var s: float = CarVisual.size_of(car)
			var t := Vector3(0, 0.05, 0) * s
			cam.position = t + Vector3(cos(0.42) * cos(0.75), sin(0.42), cos(0.42) * sin(0.75)) * 1.12 * s
			cam.look_at(t, Vector3.UP)
			for f in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image().get_region(Rect2i(330, 160, 870, 580))
			img.convert(Image.FORMAT_RGBA8)
			img.resize(Cards.CAR.x, Cards.CAR.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, Cards.CAR), Vector2i(i % Cards.ACROSS, i / Cards.ACROSS) * Cards.CAR)
			v.free()
		sheet.save_png(Cards.DIR + "cars/%s.png" % car)
		print("%s: %d liveries" % [car, ids.size()])


func _tracks(only: Array) -> void:
	var lengths := {}
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for k in 5:
		await process_frame
	var cam := Camera3D.new()
	root.add_child(cam)
	for t: Dictionary in main.outdoor_tracks:
		var key := Cards.key_of(t)
		if not only.is_empty() and not only.has(key):
			continue
		main._start_session({"track": t, "mode": "race", "minutes": 5, "speed_class": "club", "ai": 1, "skill": "medium", "race_laps": 3})
		main.countdown = 999.0
		var line = main.ai_line
		if line == null or not line.ok:
			print("NO LINE ", key)
			continue
		for c in root.find_children("*", "CanvasLayer", true, false):
			c.visible = false
		var box := Rect2(line.points[0], Vector2.ZERO)
		for p in line.points:
			box = box.expand(p)
		box = box.grow(5.0)
		if key == "wlrc":
			box = box.grow_side(SIDE_RIGHT, 9.0) # (tarmac the Club Track leaves out)
		var tall := box.size.y > box.size.x
		var view := Vector2(root.get_visible_rect().size)
		var mid := box.get_center()
		var ground: float = main._ground_height(mid.x, mid.y)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = maxf(minf(box.size.x, box.size.y), maxf(box.size.x, box.size.y) * view.y / view.x)
		cam.near = 0.1
		cam.far = 200.0
		cam.look_at_from_position(Vector3(mid.x, ground + 40.0, mid.y), Vector3(mid.x, ground, mid.y),
			(Vector3.LEFT if key.begins_with("cmcc") else Vector3.RIGHT) if tall else Vector3.FORWARD) # (Colchester's rostrum at the bottom)
		for k in 40:
			cam.current = true
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(480, 300, Image.INTERPOLATE_LANCZOS)
		img.save_jpg(Cards.DIR + "tracks/%s.jpg" % key, 0.88)
		lengths[key] = snappedf(line.length, 0.1)
		print("%s %.1f m" % [key, line.length])
	# (read again: another copy may have been doing the rest)
	var all = JSON.parse_string(FileAccess.get_file_as_string(Cards.LENGTHS)) if FileAccess.file_exists(Cards.LENGTHS) else null
	if all is Dictionary:
		lengths.merge(all)
	var f := FileAccess.open(Cards.LENGTHS, FileAccess.WRITE)
	f.store_string(JSON.stringify(lengths, "\t", true) + "\n")
	f.close()
	main._quit()

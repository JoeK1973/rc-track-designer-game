## What the layout editor needs to know of each outdoor track whose barriers
## can be moved (scripts/outdoor_layout.gd): the track without them.
##   godot --path . --script res://tools/make_layout_maps.gd [-- cmcc snetterton]
## (With a window, not --headless: it takes a picture.) Writes assets/layouts:
##   <track>.bin   distance to the driving surface's edge, int16 mm, zstd
##   <track>.json  {grid, nx, ny, outline, barriers (the track's own)}
##   <track>.png   the track from above
## Run it again if the track itself changes. Kept out of tracks/ so that
## players don't have to download tracks.pck again.
extends SceneTree

const OutdoorTrack = preload("res://scripts/outdoor_track.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const PX := 26.0 # per metre, in the picture
const CAP := 3.0
## Snetterton's two pipes pressed down so they don't hide the track.
const LOW_ONES := {"snetterton": [13, 14]}
## Not in the picture: they'd hide the track.
const HIDE := ["Tree_foliage", "Tree_trunks"]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OutdoorLayout.DIR))
	var only := OS.get_cmdline_user_args()
	for name in OutdoorLayout.TRACKS:
		if only.is_empty() or only.has(name):
			_maps(name)
			await _picture(name)
	quit()


func _maps(name: String) -> void:
	var t = OutdoorTrack.open(OutdoorLayout.path_of(name))
	var nx: int = t.terrain.nx
	var ny: int = t.terrain.ny
	var cell: float = t.terrain.cell
	var old: PackedFloat32Array = t._field_grid
	# The surface as it is, and the asphalt under the barriers.
	var on := PackedByteArray()
	on.resize(nx * ny)
	for k in nx * ny:
		on[k] = 1 if old[k] > 0.0 else 0
	var barriers: Array = []
	var line := PackedVector2Array()
	for c in t.meta.colliders + [[INF, 0, 0, 0, OutdoorLayout.RADIUS]]:
		if not OutdoorLayout.is_loose(c):
			continue
		var a := Vector2(c[0], c[1])
		if line.is_empty() or a.distance_to(line[-1]) > 0.002:
			if not line.is_empty():
				barriers.append(line)
			line = PackedVector2Array([a])
		line.append(Vector2(c[2], c[3]))
	for l in barriers:
		for s in l.size() - 1:
			var box := Rect2(l[s], Vector2.ZERO).expand(l[s + 1]).grow(0.2)
			for j in range(maxi(0, int(box.position.y / cell)), mini(ny, int(box.end.y / cell) + 1)):
				for i in range(maxi(0, int(box.position.x / cell)), mini(nx, int(box.end.x / cell) + 1)):
					var p := Vector2(i + 0.5, j + 0.5) * cell
					if t.terrain.surface[j * nx + i] == 1 and Geometry2D.get_closest_point_to_segment(p, l[s], l[s + 1]).distance_to(p) <= 0.13:
						on[j * nx + i] = 1
	var off := PackedByteArray()
	off.resize(nx * ny)
	for k in nx * ny:
		off[k] = 1 - on[k]
	var inner := _distance(on, nx, ny)
	var outer := _distance(off, nx, ny)
	var mm := PackedByteArray()
	mm.resize(nx * ny * 2)
	for k in nx * ny:
		# (Far from the barriers it's the track's own, to the millimetre.)
		var d := minf(inner[k] * cell - cell / 2.0, CAP) if on[k] == 1 else maxf(-CAP * 10.0, -maxf(outer[k] * cell - cell, 0.0))
		if absf(d - old[k]) < 0.03:
			d = old[k]
		mm.encode_s16(k * 2, roundi(d * 1000.0))
	var f := FileAccess.open("%s/%s.bin" % [OutdoorLayout.DIR, name], FileAccess.WRITE)
	f.store_buffer(mm.compress(FileAccess.COMPRESSION_ZSTD))
	f.close()
	var own: Array = []
	for i in barriers.size():
		var pts := OutdoorLayout.thin(barriers[i], 0.05)
		var b := {"pts": OutdoorLayout.flat(pts)}
		if LOW_ONES.get(name, []).has(i):
			b["low"] = true
		own.append(b)
	var out := {"grid": cell, "nx": nx, "ny": ny, "outline": _outline(on, off, nx, ny, cell), "barriers": own}
	f = FileAccess.open("%s/%s.json" % [OutdoorLayout.DIR, name], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	print("%s: %d barriers, %d outline loops, most points %d" % [name, own.size(), out.outline.size(), own.map(func(b) -> int: return b.pts.size() / 2).max()])


func _outline(on: PackedByteArray, off: PackedByteArray, nx: int, ny: int, cell: float) -> Array:
	var loops: Array = []
	for mask in [on, off]:
		var bits := BitMap.new()
		bits.create(Vector2i(nx, ny))
		for k in nx * ny:
			if mask[k] == 1:
				bits.set_bit(k % nx, k / nx, true)
		for poly: PackedVector2Array in bits.opaque_to_polygons(Rect2i(0, 0, nx, ny), 1.5):
			var box := Rect2(poly[0], Vector2.ZERO)
			for p in poly:
				box = box.expand(p)
			if minf(box.size.x, box.size.y) * cell < 0.6 or (mask == off and box.size.x > nx * 0.95):
				continue
			var pts: Array = []
			for p in poly:
				pts.append(snappedf(p.x * cell, 0.01))
				pts.append(snappedf(p.y * cell, 0.01))
			loops.append(pts)
	return loops


## Exact distance (in cells) from each marked cell to the nearest unmarked one.
static func _distance(mask: PackedByteArray, nx: int, ny: int) -> PackedFloat32Array:
	const FAR := 1e9
	var g := PackedFloat32Array()
	g.resize(nx * ny)
	for i in nx:
		var d := FAR
		for j in ny:
			d = 0.0 if mask[j * nx + i] == 0 else d + 1.0
			g[j * nx + i] = d
		d = FAR
		for j in range(ny - 1, -1, -1):
			d = 0.0 if mask[j * nx + i] == 0 else d + 1.0
			g[j * nx + i] = minf(g[j * nx + i], d)
	# Along each row: the lowest of the parabolas standing on those.
	var v := PackedInt32Array()
	v.resize(nx)
	var z := PackedFloat64Array()
	z.resize(nx + 1)
	for j in ny:
		var row := PackedFloat64Array()
		row.resize(nx)
		for i in nx:
			var q := minf(g[j * nx + i], 1e5)
			row[i] = q * q
		var k := 0
		v[0] = 0
		z[0] = -1e18
		z[1] = 1e18
		for q in range(1, nx):
			var s := ((row[q] + q * q) - (row[v[k]] + v[k] * v[k])) / (2.0 * (q - v[k]))
			while s <= z[k]:
				k -= 1
				s = ((row[q] + q * q) - (row[v[k]] + v[k] * v[k])) / (2.0 * (q - v[k]))
			k += 1
			v[k] = q
			z[k] = s
			z[k + 1] = 1e18
		k = 0
		for q in nx:
			while z[k + 1] < q:
				k += 1
			g[j * nx + q] = sqrt((q - v[k]) * (q - v[k]) + row[v[k]])
	return g


func _picture(name: String) -> void:
	var t = OutdoorTrack.open(OutdoorLayout.path_of(name))
	var size := Vector2(t.meta.trackLength, t.meta.trackWidth)
	var view := SubViewport.new()
	view.size = Vector2i(size * PX)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var scenery: Node3D = t.scene()
	view.add_child(scenery)
	for n in HIDE + OutdoorLayout.TRACKS[name].nodes:
		var own := scenery.find_child(n, true, false) as Node3D
		if own != null:
			own.visible = false
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.2, 0.3, 0.15)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.75
	view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-65), deg_to_rad(125), 0)
	sun.light_energy = 0.7
	view.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size.y
	cam.position = Vector3(size.x / 2.0, 40, size.y / 2.0)
	cam.rotation.x = -PI / 2.0
	cam.far = 80
	view.add_child(cam)
	for i in 12:
		await process_frame
	var img := view.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png("%s/%s.png" % [OutdoorLayout.DIR, name])
	print("%s: picture %s" % [name, img.get_size()])
	view.queue_free()

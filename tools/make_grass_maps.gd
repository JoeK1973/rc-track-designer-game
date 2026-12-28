## Where the grass tufts may grow on each outdoor track (scripts/grass_tufts.gd):
##   godot --path . --script res://tools/make_grass_maps.gd [-- ashby snetterton ...]
## (With a window, not --headless: the dummy renderer has no mesh data.)
##
## Lays every upward-facing triangle of the track's scenery onto a grid of
## CELL m squares over its terrain (track.json's outdoor grid) and keeps the
## squares whose top surface near the ground is a material named "...grass...":
## no tufts on asphalt, kerbs, carpet islands, gravel, paths or concrete laid
## over the grass, nor under a building's floor. Fences (the track's colliders)
## count as edges too. Writes assets/grass/<track>.png, one pixel per square:
##   red     0 not grass, else the distance to the grass's edge in cm (1..255)
##   green   high byte, blue low byte: the grass's height in mm + 32768
## and assets/grass/colours.json: each track's grass colour (sRGB, 0..1), the
## average of its grass texture.
## Run it again when a track's scenery changes. Kept out of tracks/ so a new
## map doesn't make every player download tracks.pck again.
extends SceneTree

const CELL := 0.1
## Only surfaces this close above the ground (height.bin) count: roofs, table
## tops and leaves higher up don't hide the grass under them.
const NEAR_GROUND := 0.35
const OUT := "res://assets/grass"

var _photo: Image
var _tint := Color.WHITE
## the colour of the grass on top of each square, and of the surface being laid
var _grass_col := PackedColorArray()
var _surface_col := Color.WHITE
var _uvs := PackedVector2Array()
var _photos := {}


func _init() -> void:
	var only := OS.get_cmdline_user_args()
	var colours := {}
	var old = JSON.parse_string(FileAccess.get_file_as_string(OUT.path_join("colours.json"))) if FileAccess.file_exists(OUT.path_join("colours.json")) else null
	if old is Dictionary:
		colours = old
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for name in DirAccess.get_directories_at("res://tracks"):
		if not only.is_empty() and not only.has(name):
			continue
		var path := "res://tracks/%s/track.json" % name
		if not FileAccess.file_exists(path):
			continue
		var t0 := Time.get_ticks_msec()
		var c = _map(name, path)
		if c != null:
			colours[name] = c
		else:
			colours.erase(name)
		print("%s: %d ms" % [name, Time.get_ticks_msec() - t0])
	var f := FileAccess.open(OUT.path_join("colours.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(colours, "\t", true) + "\n")
	f.close()
	quit()


func _map(name: String, path: String):
	var meta = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (meta is Dictionary) or not (meta.get("outdoor") is Dictionary):
		return null
	var o: Dictionary = meta.outdoor
	var dir := path.get_base_dir()
	var grid := float(o.grid)
	var tnx := int(o.nx)
	var tny := int(o.ny)
	var terrain := FileAccess.get_file_as_bytes(dir.path_join("height.bin")).to_float32_array()
	# (nothing wholly above this can count: leaves and roofs took most of the time)
	var too_high := -INF
	for y in terrain:
		too_high = maxf(too_high, y)
	too_high += NEAR_GROUND + 0.001
	var w := int(ceil(tnx * grid / CELL))
	var h := int(ceil(tny * grid / CELL))
	var ground := func(x: float, y: float) -> float:
		var i := clampi(int(round(x / grid)), 0, tnx - 1)
		var j := clampi(int(round(y / grid)), 0, tny - 1)
		return terrain[j * tnx + i]

	var scene: Node3D = load(dir.path_join(str(o.glb))).instantiate()
	var s := float(o.glb_scale)
	scene.scale = Vector3(s, s, s)
	scene.position = Vector3(float(o.glb_offset[0]), float(o.glb_offset[1]), float(o.glb_offset[2]))

	# Per square: the highest grass and the highest anything else, near the ground.
	var grass_top := PackedFloat32Array()
	var other_top := PackedFloat32Array()
	grass_top.resize(w * h)
	other_top.resize(w * h)
	grass_top.fill(-INF)
	other_top.fill(-INF)
	_grass_col.resize(w * h)
	_grass_col.fill(Color(0, 0, 0, 0))
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		# (not in the tree yet: put its transform together by hand)
		var xf := mi.transform
		var hidden := not mi.visible
		var up := mi.get_parent()
		while up != null:
			if up is Node3D:
				xf = up.transform * xf
				hidden = hidden or not up.visible
			up = up.get_parent()
		if hidden:
			continue
		for si in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(si)
			var mname := mat.resource_name.to_lower() if mat != null else ""
			var is_grass := mname.contains("grass")
			var arrays := mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				idx.resize(verts.size())
				for k in verts.size():
					idx[k] = k
			# A photo of the ground (Ashby's): grass wherever the photo is green.
			_photo = null
			_tint = mat.albedo_color if mat is BaseMaterial3D else Color.WHITE
			_surface_col = _average(mat) if is_grass else Color(0, 0, 0, 0)
			if not is_grass and mname.contains("ground") and mat is BaseMaterial3D and mat.albedo_texture != null and arrays[Mesh.ARRAY_TEX_UV] != null:
				_photo = _readable(mat.albedo_texture)
				_uvs = arrays[Mesh.ARRAY_TEX_UV]
			var world := PackedVector3Array()
			world.resize(verts.size())
			for k in verts.size():
				world[k] = xf * verts[k]
			for k in range(0, idx.size() - 2, 3):
				if minf(world[idx[k]].y, minf(world[idx[k + 1]].y, world[idx[k + 2]].y)) > too_high:
					continue
				_triangle(world, idx[k], idx[k + 1], idx[k + 2], grass_top if is_grass or _photo != null else other_top, other_top, w, h, ground, not is_grass and _photo == null)

	# Grass where it is on top; fences and walls (the colliders) are edges too.
	var edge := PackedByteArray()
	edge.resize(w * h)
	for k in w * h:
		var g := grass_top[k]
		edge[k] = 1 if g == -INF or other_top[k] >= g - 0.004 else 0
	for c in meta.get("colliders", []):
		var a := Vector2(float(c[0]), float(c[1]))
		var b := Vector2(float(c[2]), float(c[3]))
		var r := float(c[4])
		var n := int(ceil(a.distance_to(b) / (CELL * 0.5))) + 1
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			var reach := int(ceil(r / CELL))
			for dj in range(-reach, reach + 1):
				for di in range(-reach, reach + 1):
					var i := int(p.x / CELL) + di
					var j := int(p.y / CELL) + dj
					if i >= 0 and j >= 0 and i < w and j < h and Vector2((i + 0.5) * CELL, (j + 0.5) * CELL).distance_to(p) <= maxf(r, CELL * 0.75):
						edge[j * w + i] = 1

	# Distance to the nearest edge (two-pass chamfer, in tenths of a square).
	var dist := PackedInt32Array()
	dist.resize(w * h)
	for k in w * h:
		dist[k] = 0 if edge[k] == 1 else 1 << 20
	for j in h:
		for i in w:
			var k := j * w + i
			var d := dist[k]
			if i > 0: d = mini(d, dist[k - 1] + 10)
			if j > 0:
				d = mini(d, dist[k - w] + 10)
				if i > 0: d = mini(d, dist[k - w - 1] + 14)
				if i < w - 1: d = mini(d, dist[k - w + 1] + 14)
			dist[k] = d
	for j in range(h - 1, -1, -1):
		for i in range(w - 1, -1, -1):
			var k := j * w + i
			var d := dist[k]
			if i < w - 1: d = mini(d, dist[k + 1] + 10)
			if j < h - 1:
				d = mini(d, dist[k + w] + 10)
				if i < w - 1: d = mini(d, dist[k + w + 1] + 14)
				if i > 0: d = mini(d, dist[k + w - 1] + 14)
			dist[k] = d

	var img := Image.create_empty(w, h, false, Image.FORMAT_RGB8)
	var grass_cells := 0
	for j in h:
		for i in w:
			var k := j * w + i
			if edge[k] == 1:
				img.set_pixel(i, j, Color8(0, 0, 0))
				continue
			grass_cells += 1
			# distance to the square's middle from the edge: half a square more
			var cm := clampi(int(dist[k] * CELL * 10.0 - CELL * 50.0), 1, 255)
			var mm := clampi(int(round(grass_top[k] * 1000.0)) + 32768, 0, 65535)
			img.set_pixel(i, j, Color8(cm, mm >> 8, mm & 255))
	var png := OUT.path_join("%s.png" % name)
	if grass_cells == 0:
		# none near this track: no map, no tufts
		DirAccess.remove_absolute(ProjectSettings.globalize_path(png))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(png + ".import"))
		scene.free()
		print("%s: no grass" % name)
		return null
	img.save_png(png)
	print("%s: %d x %d squares, %.0f m2 of grass" % [name, w, h, grass_cells * CELL * CELL])

	# The colour of the grass, on average, within a metre of its edge (where
	# most tufts grow).
	var sum := Color(0, 0, 0)
	var count := 0
	for k in w * h:
		if edge[k] == 0 and dist[k] <= 100 and _grass_col[k].a > 0.0:
			sum += _grass_col[k]
			count += 1
	var colour = null
	if count > 0:
		colour = [snappedf(sum.r / count, 0.001), snappedf(sum.g / count, 0.001), snappedf(sum.b / count, 0.001)]
		print("%s: grass colour %s" % [name, str(colour)])
	scene.free()
	return colour


## Lays one triangle onto `top` (highest surface per square, near the ground).
## Returns its area if it faces up, else 0.
func _triangle(world: PackedVector3Array, ia: int, ib: int, ic: int, top: PackedFloat32Array, other: PackedFloat32Array, w: int, h: int, ground: Callable, fat: bool) -> float:
	var a := world[ia]
	var b := world[ib]
	var c := world[ic]
	var n := (b - a).cross(c - a)
	var len := n.length()
	if len < 1e-9 or absf(n.y) < 0.5 * len:
		return 0.0
	var x0 := int(floor(minf(a.x, minf(b.x, c.x)) / CELL))
	var x1 := int(floor(maxf(a.x, maxf(b.x, c.x)) / CELL))
	var y0 := int(floor(minf(a.z, minf(b.z, c.z)) / CELL))
	var y1 := int(floor(maxf(a.z, maxf(b.z, c.z)) / CELL))
	if x1 < 0 or y1 < 0 or x0 >= w or y0 >= h:
		return len * 0.5
	x0 = maxi(x0, 0)
	y0 = maxi(y0, 0)
	x1 = mini(x1, w - 1)
	y1 = mini(y1, h - 1)
	# barycentric in the ground plane
	var d := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
	if absf(d) < 1e-12:
		return 0.0
	# A square counts if the triangle covers its middle; for what covers the
	# grass (fat), any of its corners too, so no thin strip of grass shows
	# between two pieces of asphalt. A triangle smaller than a square still
	# marks the one its middle is in.
	var probes: Array = [Vector2(0.5, 0.5)]
	if fat:
		probes.append_array([Vector2(0.02, 0.02), Vector2(0.98, 0.02), Vector2(0.02, 0.98), Vector2(0.98, 0.98)])
	var hit := false
	for j in range(y0, y1 + 1):
		# only the squares the triangle reaches in this row (long thin ones
		# across the whole track took minutes)
		var lo := INF
		var hi := -INF
		for e: Array in [[a, b], [b, c], [c, a]]:
			var p: Vector3 = e[0]
			var r: Vector3 = e[1]
			if maxf(p.z, r.z) < j * CELL or minf(p.z, r.z) > (j + 1) * CELL:
				continue
			for z: float in [clampf(p.z, j * CELL, (j + 1) * CELL), clampf(r.z, j * CELL, (j + 1) * CELL)]:
				var x := lerpf(p.x, r.x, (z - p.z) / (r.z - p.z)) if absf(r.z - p.z) > 1e-6 else p.x
				lo = minf(lo, minf(x, x if absf(r.z - p.z) > 1e-6 else r.x))
				hi = maxf(hi, maxf(x, x if absf(r.z - p.z) > 1e-6 else r.x))
		for i: int in range(maxi(x0, int(floor(lo / CELL)) - 1), mini(x1, int(floor(hi / CELL)) + 1) + 1) if lo <= hi else []:
			for q: Vector2 in probes:
				var px := (i + q.x) * CELL
				var py := (j + q.y) * CELL
				var l1 := ((b.z - c.z) * (px - c.x) + (c.x - b.x) * (py - c.z)) / d
				var l2 := ((c.z - a.z) * (px - c.x) + (a.x - c.x) * (py - c.z)) / d
				var l3 := 1.0 - l1 - l2
				if l1 < -1e-4 or l2 < -1e-4 or l3 < -1e-4:
					continue
				hit = true
				var into := top
				var col := _surface_col
				if _photo != null:
					col = _pixel(_uvs[ia] * l1 + _uvs[ib] * l2 + _uvs[ic] * l3)
					into = top if _is_green(col) else other
					col = col * _tint
				_mark(into, j * w + i, l1 * a.y + l2 * b.y + l3 * c.y, (i + 0.5) * CELL, (j + 0.5) * CELL, ground, col if into != other else Color(0, 0, 0, 0))
				break
	if not hit:
		var m := (a + b + c) / 3.0
		var i := int(floor(m.x / CELL))
		var j := int(floor(m.z / CELL))
		if i >= 0 and j >= 0 and i < w and j < h:
			var into := top
			var col := _surface_col
			if _photo != null:
				col = _pixel((_uvs[ia] + _uvs[ib] + _uvs[ic]) / 3.0)
				into = top if _is_green(col) else other
				col = col * _tint
			_mark(into, j * w + i, m.y, m.x, m.z, ground, col if into != other else Color(0, 0, 0, 0))
	return len * 0.5


func _mark(top: PackedFloat32Array, k: int, y: float, x: float, z: float, ground: Callable, col: Color) -> void:
	if y <= float(ground.call(x, z)) + NEAR_GROUND and y > top[k]:
		top[k] = y
		if col.a > 0.0:
			_grass_col[k] = Color(col.r, col.g, col.b, 1.0)


## A texture's picture, uncompressed (kept: one photo covers many surfaces).
func _readable(tex: Texture2D) -> Image:
	if _photos.has(tex):
		return _photos[tex]
	var im := tex.get_image()
	if im != null:
		if im.is_compressed():
			im.decompress()
		im.clear_mipmaps()
		im.convert(Image.FORMAT_RGB8)
	_photos[tex] = im
	return im


func _pixel(uv: Vector2) -> Color:
	var x := posmod(int(uv.x * _photo.get_width()), _photo.get_width())
	var y := posmod(int(uv.y * _photo.get_height()), _photo.get_height())
	return _photo.get_pixel(x, y)


## Grass in a photo: clearly greener than it is red or blue (not the paths,
## the asphalt or bare earth).
static func _is_green(p: Color) -> bool:
	return p.g > 0.12 and p.g > p.r * 1.08 and p.g > p.b * 1.25


## A material's colour: its albedo times its texture's average.
func _average(mat: Material) -> Color:
	if not (mat is BaseMaterial3D):
		return Color(0.24, 0.38, 0.1)
	var c: Color = mat.albedo_color
	if mat.albedo_texture != null:
		var im: Image = _readable(mat.albedo_texture).duplicate()
		im.resize(1, 1, Image.INTERPOLATE_LANCZOS)
		var a: Color = im.get_pixel(0, 0)
		c = Color(c.r * a.r, c.g * a.g, c.b * a.b)
	return c

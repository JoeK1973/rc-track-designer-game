## How far each outdoor track's drawn ground is above the ground the cars drive on
## (scripts/drawn_ground.gd): assets/ground/<track>.png, a grey pixel per 5 cm square.
##   godot --headless --path . --script res://tools/make_ground_maps.gd [-- bedworth ...]
## The highest upward-facing surface within NEAR of the driven ground counts, wherever
## there is one. Thin painted lines are left out (a car would hop over them).
## Run it again when a track's scenery or height.bin changes.
extends SceneTree

const DrawnGround = preload("res://scripts/drawn_ground.gd")
const CELL := DrawnGround.CELL
const NEAR := 0.012
const OUT := "res://assets/ground"


func _init() -> void:
	var only := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for name in DirAccess.get_directories_at("res://tracks"):
		if (only.is_empty() or only.has(name)) and FileAccess.file_exists("res://tracks/%s/track.json" % name):
			_make(name)
	quit()


func _make(name: String) -> void:
	var dir := "res://tracks/" + name
	var o: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("track.json"))).outdoor
	var grid := float(o.grid)
	var nx := int(o.nx)
	var ny := int(o.ny)
	var terrain := FileAccess.get_file_as_bytes(dir.path_join("height.bin")).to_float32_array()
	var w := int(ceil(nx * grid / CELL))
	var h := int(ceil(ny * grid / CELL))
	# The driven ground at each square's middle, as Terrain.height_at has it.
	var ground := PackedFloat32Array()
	ground.resize(w * h)
	for j in h:
		var fy := minf((j + 0.5) * CELL / grid, ny - 1.001)
		var b := int(fy)
		for i in w:
			var fx := minf((i + 0.5) * CELL / grid, nx - 1.001)
			var a := int(fx)
			var k := b * nx + a
			ground[j * w + i] = lerpf(lerpf(terrain[k], terrain[k + 1], fx - a), lerpf(terrain[k + nx], terrain[k + nx + 1], fx - a), fy - b)
	var top := PackedFloat32Array()
	top.resize(w * h)
	top.fill(-INF)
	var scene: Node3D = load(dir.path_join(str(o.glb))).instantiate()
	var s := float(o.glb_scale)
	scene.scale = Vector3(s, s, s)
	scene.position = Vector3(float(o.glb_offset[0]), float(o.glb_offset[1]), float(o.glb_offset[2]))
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var xf := mi.transform
		var shown := mi.visible and mi.mesh != null
		var up := mi.get_parent()
		while up != null:
			if up is Node3D:
				xf = up.transform * xf
				shown = shown and up.visible
			up = up.get_parent()
		if not shown:
			continue
		for si in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = xf * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var idx := PackedInt32Array()
			if arrays[Mesh.ARRAY_INDEX] != null:
				idx = arrays[Mesh.ARRAY_INDEX]
			if idx.is_empty():
				idx = PackedInt32Array(range(v.size()))
			for t in range(0, idx.size() - 2, 3):
				_triangle(v[idx[t]] / CELL, v[idx[t + 1]] / CELL, v[idx[t + 2]] / CELL, w, h, ground, top)
	scene.free()
	var lift := PackedFloat32Array()
	lift.resize(w * h)
	for k in w * h:
		lift[k] = top[k] - ground[k] if top[k] > -INF else 0.0
	lift = _middle(lift, w, h)
	var out := PackedByteArray()
	out.resize(w * h)
	out.fill(DrawnGround.ZERO)
	for j in range(1, h - 1):
		for i in range(1, w - 1):
			var k := j * w + i
			var sum := 0.0
			for d: int in [-w - 1, -w, -w + 1, -1, 0, 1, w - 1, w, w + 1]:
				sum += lift[k + d]
			out[k] = clampi(roundi(sum / 9.0 / DrawnGround.STEP) + DrawnGround.ZERO, 0, 255)
	Image.create_from_data(w, h, false, Image.FORMAT_L8, out).save_png(OUT.path_join(name + ".png"))
	print("%s: %d x %d squares" % [name, w, h])


## The middle value of each square and its neighbours: takes out thin lines.
func _middle(from: PackedFloat32Array, w: int, h: int) -> PackedFloat32Array:
	var to := from.duplicate()
	for j in range(1, h - 1):
		for i in range(1, w - 1):
			var k := j * w + i
			var c := from[k]
			var near := PackedFloat32Array([from[k - w - 1], from[k - w], from[k - w + 1], from[k - 1], c, from[k + 1], from[k + w - 1], from[k + w], from[k + w + 1]])
			near.sort()
			to[k] = near[4]
	return to


## Lays one triangle (in squares) on the grid.
func _triangle(p: Vector3, q: Vector3, r: Vector3, w: int, h: int, ground: PackedFloat32Array, top: PackedFloat32Array) -> void:
	var d := (q.z - r.z) * (p.x - r.x) + (r.x - q.x) * (p.z - r.z)
	if absf(d) < 1e-9:
		return
	for j in range(maxi(0, ceili(minf(p.z, minf(q.z, r.z)) - 0.5)), mini(h - 1, floori(maxf(p.z, maxf(q.z, r.z)) - 0.5)) + 1):
		for i in range(maxi(0, ceili(minf(p.x, minf(q.x, r.x)) - 0.5)), mini(w - 1, floori(maxf(p.x, maxf(q.x, r.x)) - 0.5)) + 1):
			var a := ((q.z - r.z) * (i + 0.5 - r.x) + (r.x - q.x) * (j + 0.5 - r.z)) / d
			var b := ((r.z - p.z) * (i + 0.5 - r.x) + (p.x - r.x) * (j + 0.5 - r.z)) / d
			if a < 0.0 or b < 0.0 or a + b > 1.0:
				continue
			var y := (a * p.y + b * q.y + (1.0 - a - b) * r.y) * CELL
			var k := j * w + i
			if y > top[k] and absf(y - ground[k]) < NEAR:
				top[k] = y

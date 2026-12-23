## Treads for the tyres round the outdoor tracks that were built smooth (Joe):
## Snetterton's wall, Crystal Palace's chains, Cotswold's loose ones and the
## parked cars' wheels. Ashby's have the tread already, and theirs is used.
## The ones lying about that were solid drums are swapped for hollow tyres.
## It's here, not in tracks/, so nobody has to download the tracks again.
extends RefCounted

const TREAD := "res://tracks/ashby/ashby_tyre_tread.png"
const SHADER := preload("res://assets/shaders/tyre_tread.gdshader")
const BLOCKS := 6.0 # across the picture
const BLOCK := 0.05 # m, about, round the tyre
## Stacks of rings: how tall each tyre is, where its tread starts and stops up
## it, and blocks to each flat face (as snetterton.py made them).
const RINGS := {"Tyre_wall": [0.185, 0.045, 0.14, 2.0]}
## Cylinders that aren't a car wheel's size: [radius, width] in m.
const SIZES := {"Tyre_chains": [0.15, 0.12], "Caravans": [0.33, 0.11], "Race_control": [0.32, 0.23]}
const WHEEL := [0.31, 0.2]
## Solid ones to swap: [radius, width, the hole's radius] in m, and how many
## flat faces round it (few for the 66 little ones).
const SOLID := {"Tyre_chains": [0.15, 0.12, 0.085, 16], "Cones_and_bins": [0.31, 0.2, 0.19, 32]}
const RUBBER := Color(0.304, 0.304, 0.304) # (its brightest, the rib; the rest is DULL of that)
const DULL := 0.66


## Gives a track's scenery its treads.
static func apply(scenery: Node) -> void:
	for name: String in SOLID:
		var solid := scenery.find_child(name, true, false) as MeshInstance3D
		if solid != null and solid.mesh != null:
			_hollow(solid, SOLID[name])
	var made := {}
	for mi: MeshInstance3D in scenery.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var old := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if old == null or old.albedo_texture != null or not old.resource_name.begins_with("Tyre") or old.resource_name.contains("strap"):
				continue
			var key := "%s/%s" % [mi.name if RINGS.has(String(mi.name)) or SIZES.has(String(mi.name)) else "", old.resource_name]
			if not made.has(key):
				made[key] = _material(String(mi.name), old)
			mi.set_surface_override_material(i, made[key])


static func _material(name: String, old: BaseMaterial3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("tint", old.albedo_color)
	m.set_shader_parameter("rough", old.roughness)
	m.set_shader_parameter("tread", load(TREAD))
	if RINGS.has(name):
		var r: Array = RINGS[name]
		m.set_shader_parameter("stack", Vector3(r[0], r[1], r[2]))
		m.set_shader_parameter("around", r[3] / BLOCKS)
	else:
		var size: Array = SIZES.get(name, WHEEL)
		var circle: float = TAU * size[0]
		m.set_shader_parameter("width", size[1])
		m.set_shader_parameter("around", roundf(circle / BLOCK) / BLOCKS / circle)
	return m


## Takes the solid tyres out of a mesh and lays hollow ones where they were.
static func _hollow(solid: MeshInstance3D, size: Array) -> void:
	var rest := ArrayMesh.new()
	var spots: Array[Vector3] = []
	for i in solid.mesh.get_surface_count():
		var mat := solid.mesh.surface_get_material(i)
		var arrays := solid.mesh.surface_get_arrays(i)
		if mat != null and mat.resource_name.begins_with("Tyre") and not mat.resource_name.contains("strap"):
			spots.append_array(_spots(arrays, size[0]))
		else:
			rest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			rest.surface_set_material(rest.get_surface_count() - 1, mat)
	if spots.is_empty():
		return
	solid.mesh = rest
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _tyre(size[0], size[1], size[2], size[3])
	mm.instance_count = spots.size()
	for i in spots.size(): # (each turned its own way)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 2.4), spots[i]))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Hollow_tyres"
	mi.multimesh = mm
	solid.add_child(mi)


## The middles of the drums' bottoms, from the flat faces round their sides.
static func _spots(arrays: Array, radius: float) -> Array[Vector3]:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var out: Array[Vector3] = []
	var sums: Array[Vector3] = []
	var counts: Array[int] = []
	for t in range(0, index.size(), 3):
		var a := verts[index[t]]
		var b := verts[index[t + 1]]
		var c := verts[index[t + 2]]
		var n := (c - a).cross(b - a).normalized()
		if absf(n.y) > 0.5:
			continue
		var low := a.min(b).min(c)
		var mid := (low + a.max(b).max(c)) / 2.0
		var half := Vector2(mid.x - low.x, mid.z - low.z).length()
		var at := mid - Vector3(n.x, 0, n.z).normalized() * sqrt(maxf(radius * radius - half * half, 0.0))
		at.y = low.y
		var k := 0
		while k < out.size() and out[k].distance_to(at) > 0.04:
			k += 1
		if k == out.size():
			out.append(at)
			sums.append(Vector3.ZERO)
			counts.append(0)
		sums[k] += at
		counts[k] += 1
	for k in out.size():
		out[k] = sums[k] / counts[k]
	return out


## A tyre lying flat, its bottom at 0: tread, rounded shoulders, bulging sides
## with a raised rib, and beads round a hole that shows the inside.
static func _tyre(r: float, w: float, hole: float, sides: int) -> ArrayMesh:
	var side := r - hole # (how deep the sidewall is)
	# Half its outline, from the inside of the tread to the tread: [out, up, shade]
	var half := [
		[r - side * 0.16, 0.5, 0.45], [r - side * 0.2, 0.2, 0.45], [hole + side * 0.3, 0.13, 0.5], [hole + side * 0.05, 0.17, 0.6],
		[hole, 0.13, 0.9], [hole + side * 0.06, 0.07, 1.15], [hole + side * 0.2, 0.05, 0.95], [hole + side * 0.42, 0.015, 0.8],
		[hole + side * 0.46, 0.0, 1.5], [hole + side * 0.56, 0.0, 1.5], [hole + side * 0.6, 0.017, 0.8], [r - side * 0.14, 0.05, 0.95],
		[r - side * 0.03, 0.11, 1.0], [r, 0.18, 1.0],
	]
	var line: Array = half.duplicate()
	for i in range(half.size() - 1, 0, -1):
		line.append([half[i][0], 1.0 - half[i][1], half[i][2]])
	var normals: Array[Vector2] = []
	for i in line.size():
		var p: Array = line[i]
		var q: Array = line[(i + 1) % line.size()]
		normals.append(Vector2((q[1] - p[1]) * w, p[0] - q[0]).normalized())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size():
		var ends := [line[i], line[(i + 1) % line.size()]]
		var n := normals[i]
		var near := [normals[i - 1], normals[(i + 1) % line.size()]]
		var tread: bool = i == half.size() - 1
		for k in 2:
			near[k] = n if tread or n.dot(near[k]) < 0.6 else (n + near[k]).normalized()
		for s in sides:
			for c: Array in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]: # (clockwise from outside)
				var e: Array = ends[c[0]]
				var turn: float = TAU * (s + int(c[1])) / sides
				var out := Vector3(cos(turn), 0, sin(turn))
				var bend: Vector2 = near[c[0]]
				st.set_normal(out * bend.x + Vector3.UP * bend.y)
				st.set_color(Color.WHITE * float(e[2]) * DULL)
				st.set_uv(Vector2(turn * r, 1.0 - w * float(c[0])) if tread else Vector2(0.5, 0.5)) # (as the drums' were)
				st.add_vertex(out * float(e[0]) + Vector3.UP * float(e[1]) * w)
	st.index()
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var circle := TAU * r
	m.set_shader_parameter("tint", RUBBER)
	m.set_shader_parameter("rough", 0.85)
	m.set_shader_parameter("tread", load(TREAD))
	m.set_shader_parameter("width", w)
	m.set_shader_parameter("around", roundf(circle / BLOCK) / BLOCKS / circle)
	st.set_material(m)
	return st.commit()

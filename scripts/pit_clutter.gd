## The kit that sits on and around the pit tables at a meeting: spare wheels,
## transmitters, drinks, battery packs, setup sheets, parts boxes, and under
## the tables kit bags, cases, a power strip and now and then a bin. Bare
## tables (the ones put round a track one at a time, and outdoor ones) also
## get a pit mat, a toolbox and a charger.
##
## Each table's clear spots are found from its own model: the top is mapped
## in 2 cm cells, and anything standing on it (a toolbox, a laptop, a car
## already in the scenery) keeps that ground taken. Seeded by where the table
## is, so everyone sees the same.
##
## Everything is a handful of small shapes, one MultiMesh per kind of thing
## (a dozen draw calls in all), with no shadows: nothing for the headset.
##
## A few tables also show a touring car chassis on a stand (the Vibe TC,
## vibe_tc_table.glb, made by tools/vibe_tc/). Those are single models, so
## Godot simplifies them with distance and skips the ones out of view.
extends Node3D

const Assets = preload("res://scripts/assets.gd")

const CELL := 0.02
## Clear of the edge (m); and the most a spot's ground can vary for
## something to stand there (a pit mat's edge), times two.
const EDGE := 0.03
const FLAT := 0.012

## At most this many chassis at a track, and how far off they're drawn (m).
const MOST_CHASSIS := 3
const CHASSIS_RANGE := 25.0

var _chassis: Array[Transform3D] = []
var _material: StandardMaterial3D
var _meshes := {} # kind: ArrayMesh
var _xforms := {} # kind: Array[Transform3D]
var _colours := {} # kind: Array[Color]
var _maps := {} # a model's resource path or name: [cells, top, rect]


func _init() -> void:
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.roughness = 0.6


## Outdoor tracks: every table in the scenery (the flat tops of surfaces
## whose material is "Table top"), with the scenery's own kit on them kept
## clear of. `scenery` is placed (its transform set). How many were found.
func add_scenery_tables(scenery: Node3D) -> int:
	var found := 0
	for mi in scenery.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		var to := Transform3D()
		var n: Node = m
		while n != null and n != scenery.get_parent():
			to = (n as Node3D).transform * to
			n = n.get_parent()
		var tops := PackedVector3Array()
		for si in m.mesh.get_surface_count():
			var mat := m.get_active_material(si)
			if mat == null or not mat.resource_name.to_lower().contains("table top"):
				continue
			var arrays := m.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var count := index.size() if not index.is_empty() else verts.size()
			for t in range(0, count - 2, 3):
				var a := to * verts[index[t] if not index.is_empty() else t]
				var b := to * verts[index[t + 1] if not index.is_empty() else t + 1]
				var c := to * verts[index[t + 2] if not index.is_empty() else t + 2]
				if absf((b - a).cross(c - a).normalized().y) > 0.95:
					tops.append_array([a, b, c])
		if tops.is_empty():
			continue
		var faces := PackedVector3Array()
		for f in m.mesh.get_faces():
			faces.append(to * f)
		for table: Array in _tables(tops):
			var top: float = table[0]
			var size: Vector2 = table[2]
			# Its feet: the lowest of its own faces under it.
			var xform := Transform3D(Basis(Vector3.UP, table[3]), Vector3(table[1].x, top, table[1].y))
			var inv := xform.affine_inverse()
			var feet := 0.0
			for f in faces:
				var q := inv * f
				if absf(q.x) < size.x / 2.0 + 0.05 and absf(q.z) < size.y / 2.0 + 0.05 and q.y > -1.0:
					feet = minf(feet, q.y)
			if feet > -0.5:
				feet = -0.75
			xform.origin.y += feet
			inv = xform.affine_inverse()
			var near := PackedVector3Array()
			for t in range(0, faces.size() - 2, 3):
				var tri := [inv * faces[t], inv * faces[t + 1], inv * faces[t + 2]]
				var c: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
				if absf(c.x) < size.x / 2.0 + 0.1 and absf(c.z) < size.y / 2.0 + 0.1 and c.y > 0.4 and c.y < 2.0:
					near.append_array(PackedVector3Array(tri))
			if add_table(xform, near, true):
				found += 1
	return found


## The tables among the flat triangles of table tops: [height, middle (x, z),
## size (along, across), turn about y], one for each joined-up patch that's
## the size of a table.
static func _tables(tris: PackedVector3Array) -> Array:
	# Join triangles that share a corner.
	var parent := range(tris.size() / 3)
	var find := func(i: int, f: Callable) -> int:
		return i if parent[i] == i else f.call(parent[i], f)
	var corner := {}
	for t in tris.size() / 3:
		for k in 3:
			var key := Vector3i((tris[t * 3 + k] * 500.0).round())
			if corner.has(key):
				var a: int = find.call(corner[key], find)
				var b: int = find.call(t, find)
				if a != b:
					parent[b] = a
			else:
				corner[key] = t
	var groups := {}
	for t in tris.size() / 3:
		var r: int = find.call(t, find)
		if not groups.has(r):
			groups[r] = PackedVector3Array()
		groups[r].append_array([tris[t * 3], tris[t * 3 + 1], tris[t * 3 + 2]])
	var out := []
	for g: PackedVector3Array in groups.values():
		var height := -INF
		for v in g:
			height = maxf(height, v.y)
		# Turned to fit it most tightly, trying each edge's direction.
		var best := [INF, 0.0, Vector2.ZERO, Vector2.ZERO]
		for t in range(0, g.size(), 3):
			for k in 3:
				var e := g[t + (k + 1) % 3] - g[t + k]
				if Vector2(e.x, e.z).length() < 0.05:
					continue
				var turn := -atan2(e.z, e.x)
				var lo := Vector2(INF, INF)
				var hi := -lo
				var basis := Basis(Vector3.UP, turn).inverse()
				for v in g:
					var q := basis * v
					lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.z))
					hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.z))
				var sz := hi - lo
				if sz.x * sz.y < best[0] - 1e-6:
					if sz.y > sz.x:
						turn += PI / 2.0
						basis = Basis(Vector3.UP, turn).inverse()
						lo = Vector2(INF, INF)
						hi = -lo
						for v in g:
							var q := basis * v
							lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.z))
							hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.z))
						sz = hi - lo
					var mid3 := Basis(Vector3.UP, turn) * Vector3((lo.x + hi.x) / 2.0, 0.0, (lo.y + hi.y) / 2.0)
					best = [sz.x * sz.y, turn, Vector2(mid3.x, mid3.z), sz]
		var size: Vector2 = best[3]
		if size.x < 0.8 or size.x > 3.2 or size.y < 0.4 or size.y > 1.3:
			continue
		out.append([height, best[2], size, best[1]])
	# Only the top of each (not its underside, or a shelf under it).
	return out.filter(func(t: Array) -> bool:
		for u: Array in out:
			if u != t and float(u[0]) > float(t[0]) and float(u[0]) - float(t[0]) < 0.6 and (u[1] as Vector2).distance_to(t[1]) < 0.3:
				return false
		return true)


## A table model's top: [height, middle (x, z), size (x, z)], from its
## faces (in its own frame): the biggest flat area 0.5 to 1 m up.
static func find_top(faces: PackedVector3Array) -> Array:
	var area := {} # height in mm: area
	for t in range(0, faces.size() - 2, 3):
		var a := faces[t]
		var b := faces[t + 1]
		var c := faces[t + 2]
		var n := (b - a).cross(c - a)
		if absf(a.y - b.y) > 0.002 or absf(a.y - c.y) > 0.002 or a.y < 0.5 or a.y > 1.0 or n.length() < 1e-9:
			continue
		var mm := int(round(a.y * 1000.0))
		area[mm] = float(area.get(mm, 0.0)) + n.length() / 2.0
	if area.is_empty():
		return []
	var best: int = area.keys()[0]
	for mm: int in area:
		if area[mm] > area[best]:
			best = mm
	var lo := Vector2(INF, INF)
	var hi := -lo
	for t in range(0, faces.size() - 2, 3):
		for v in [faces[t], faces[t + 1], faces[t + 2]]:
			if absf(v.y * 1000.0 - best) <= 2.0:
				lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.z))
				hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.z))
	return [best / 1000.0, (lo + hi) / 2.0, hi - lo]


## One table: its transform (on the floor, its length along x, its back
## (the wall side) toward -z), the faces of the model and of what's on it in
## that frame (Mesh.get_faces(), joined), and whether it's bare (needs a mat,
## toolbox and charger). False if no table top was found.
func add_table(table_xform: Transform3D, faces: PackedVector3Array, bare: bool) -> bool:
	var found := find_top(faces)
	if found.is_empty():
		return false
	var top: float = found[0]
	var mid: Vector2 = found[1]
	var size: Vector2 = found[2]
	var xform := table_xform * Transform3D(Basis(), Vector3(mid.x, 0.0, mid.y))
	var local := PackedVector3Array()
	local.resize(faces.size())
	for i in faces.size():
		local[i] = faces[i] - Vector3(mid.x, 0.0, mid.y)
	var cells := _top_map(local, size, top)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(xform.origin * 100.0))
	var put := func(kind: String, foot: Vector2, colour: Color, tries := 30, turn_any := false) -> bool:
		for k in tries:
			var turn := rng.randf_range(-0.35, 0.35) + (PI / 2.0 if turn_any and rng.randf() < 0.5 else 0.0)
			var at := Vector2(rng.randf_range(-size.x / 2.0, size.x / 2.0), rng.randf_range(-size.y / 2.0, size.y / 2.0))
			var y = _fits(cells, size, top, at, foot, turn)
			if y == null:
				continue
			_take(cells, size, at, foot, turn)
			_add(kind, xform * Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, y, at.y)), colour)
			return true
		return false
	if bare:
		# A pit mat first (things go on it), then a toolbox and a charger.
		var mat_x := rng.randf_range(-0.1, 0.1) + size.x * 0.2 * (1.0 if rng.randf() < 0.5 else -1.0)
		_add("mat", xform * Transform3D(Basis(), Vector3(mat_x, top, 0.0)), Color(1, 1, 1))
		for j in cells.size() / int(ceil(size.x / CELL)):
			for i in int(ceil(size.x / CELL)):
				var cx := (i + 0.5) * CELL - size.x / 2.0
				var cz := (j + 0.5) * CELL - size.y / 2.0
				if absf(cx - mat_x) < 0.4 and absf(cz) < 0.23:
					cells[j * int(ceil(size.x / CELL)) + i] = top + 0.004
		put.call("toolbox", Vector2(0.44, 0.24), [Color8(200, 40, 40), Color8(40, 90, 190), Color8(60, 60, 64), Color8(230, 150, 30)][rng.randi() % 4], 40)
		put.call("charger", Vector2(0.17, 0.13), Color8(60, 140, 220), 40)
	# A chassis on its stand: on the first table with room for one, then on
	# about one in four.
	var dice := RandomNumberGenerator.new()
	dice.seed = rng.seed + 1
	if _chassis.size() < MOST_CHASSIS and (_chassis.is_empty() or dice.randf() < 0.25):
		# As near the front as there's room, where it can be seen.
		var foot := Vector2(0.4, 0.21)
		var best := []
		for k in 60:
			var turn := dice.randf_range(-0.3, 0.3)
			var at := Vector2(dice.randf_range(-size.x / 2.0, size.x / 2.0), dice.randf_range(-size.y / 2.0, size.y / 2.0))
			var y = _fits(cells, size, top, at, foot, turn)
			if y != null and (best.is_empty() or at.y > best[0].y):
				best = [at, turn, y]
		if not best.is_empty():
			_take(cells, size, best[0], foot, best[1])
			_chassis.append(xform * Transform3D(Basis(Vector3.UP, best[1] + (PI if dice.randf() < 0.5 else 0.0)), Vector3(best[0].x, best[2], best[0].y)))
	var tints := [Color8(220, 50, 40), Color8(40, 110, 220), Color8(240, 200, 40), Color8(60, 180, 90), Color8(230, 230, 230), Color8(240, 120, 30)]
	if rng.randf() < 0.8:
		put.call("wheels", Vector2(0.15, 0.15), tints[rng.randi() % tints.size()])
	if rng.randf() < 0.6:
		put.call("transmitter", Vector2(0.13, 0.21), tints[rng.randi() % tints.size()], 30, true)
	for k in rng.randi_range(1, 3):
		put.call("battery", Vector2(0.15, 0.06), [Color8(30, 30, 34), Color8(40, 90, 190), Color8(200, 40, 40)][rng.randi() % 3], 20, true)
	if rng.randf() < 0.7:
		put.call("sheet", Vector2(0.22, 0.31), Color(1, 1, 1), 20, true)
	if rng.randf() < 0.5:
		put.call("parts", Vector2(0.2, 0.12), tints[rng.randi() % tints.size()], 20, true)
	for k in rng.randi_range(0, 2):
		if rng.randf() < 0.5:
			put.call("bottle", Vector2(0.08, 0.08), [Color8(90, 160, 230), Color8(230, 60, 50), Color8(80, 190, 90), Color8(235, 235, 240)][rng.randi() % 4], 20)
		else:
			put.call("can", Vector2(0.07, 0.07), tints[rng.randi() % tints.size()], 20)
	# Under it, at the back: bags and cases; a power strip; sometimes a bin
	# at one end.
	var floor_at := func(x: float, z: float) -> Transform3D:
		return Transform3D(xform.basis, xform * Vector3(x, 0.0, z))
	var x := -size.x / 2.0 + 0.15
	while x < size.x / 2.0 - 0.3:
		var r := rng.randf()
		if r < 0.35:
			_add("bag", floor_at.call(x + 0.25, -size.y / 2.0 + 0.2) * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)), Vector3.ZERO),
				[Color8(30, 34, 50), Color8(25, 25, 28), Color8(120, 30, 30), Color8(40, 70, 120)][rng.randi() % 4])
			x += 0.55
		elif r < 0.55:
			_add("case", floor_at.call(x + 0.24, -size.y / 2.0 + 0.2) * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.2, 0.2)), Vector3.ZERO),
				[Color8(40, 40, 44), Color8(150, 150, 155)][rng.randi() % 2])
			x += 0.5
		else:
			x += 0.35
	if rng.randf() < 0.7:
		_add("strip", floor_at.call(rng.randf_range(-0.4, 0.4), -size.y / 2.0 + 0.06) * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.15, 0.15)), Vector3.ZERO), Color(1, 1, 1))
	if rng.randf() < 0.25:
		var end := 1.0 if rng.randf() < 0.5 else -1.0
		_add("bin", floor_at.call(end * (size.x / 2.0 + 0.25), rng.randf_range(-0.2, 0.1)), Color8(70, 70, 75))
	return true


## A table's top mapped in CELL squares: the height of whatever's highest
## there (the top itself where nothing's on it).
func _top_map(faces: PackedVector3Array, size: Vector2, top: float) -> PackedFloat32Array:
	var nx := int(ceil(size.x / CELL))
	var nz := int(ceil(size.y / CELL))
	var cells := PackedFloat32Array()
	cells.resize(nx * nz)
	cells.fill(top)
	for t in range(0, faces.size() - 2, 3):
		var a := faces[t]
		var b := faces[t + 1]
		var c := faces[t + 2]
		var hi := maxf(a.y, maxf(b.y, c.y))
		if hi <= top + 0.0005 or minf(a.y, minf(b.y, c.y)) > top + 1.5:
			continue
		var i0 := maxi(0, int(floor((minf(a.x, minf(b.x, c.x)) + size.x / 2.0) / CELL)))
		var i1 := mini(nx - 1, int(floor((maxf(a.x, maxf(b.x, c.x)) + size.x / 2.0) / CELL)))
		var j0 := maxi(0, int(floor((minf(a.z, minf(b.z, c.z)) + size.y / 2.0) / CELL)))
		var j1 := mini(nz - 1, int(floor((maxf(a.z, maxf(b.z, c.z)) + size.y / 2.0) / CELL)))
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				cells[j * nx + i] = maxf(cells[j * nx + i], hi)
	return cells


## The cells a footprint at `at` turned `turn` covers (null if any is off
## the table).
func _footprint(size: Vector2, at: Vector2, foot: Vector2, turn: float):
	var nx := int(ceil(size.x / CELL))
	var nz := int(ceil(size.y / CELL))
	var out := PackedInt32Array()
	var c := cos(turn)
	var s := sin(turn)
	var u := -foot.x / 2.0
	while u <= foot.x / 2.0 + 1e-6:
		var v := -foot.y / 2.0
		while v <= foot.y / 2.0 + 1e-6:
			var px := at.x + u * c + v * s
			var pz := at.y - u * s + v * c
			if absf(px) > size.x / 2.0 - EDGE or absf(pz) > size.y / 2.0 - EDGE:
				return null
			out.append(int((pz + size.y / 2.0) / CELL) * nx + int((px + size.x / 2.0) / CELL))
			v += CELL
		u += CELL
	return out


## Where it would sit (its bottom's height), or null where it doesn't fit:
## on the table or a mat, not on top of something else.
func _fits(cells: PackedFloat32Array, size: Vector2, top: float, at: Vector2, foot: Vector2, turn: float):
	var cover = _footprint(size, at, foot, turn)
	if cover == null:
		return null
	var lo := INF
	var hi := -INF
	for k: int in cover:
		lo = minf(lo, cells[k])
		hi = maxf(hi, cells[k])
	if hi - lo > FLAT * 0.5 or hi > top + FLAT:
		return null
	return hi


func _take(cells: PackedFloat32Array, size: Vector2, at: Vector2, foot: Vector2, turn: float) -> void:
	for k: int in _footprint(size, at, foot, turn):
		cells[k] = 10.0


func _add(kind: String, xform: Transform3D, colour: Color) -> void:
	if not _xforms.has(kind):
		_xforms[kind] = []
		_colours[kind] = []
	_xforms[kind].append(xform)
	_colours[kind].append(colour)


## Everything added, drawn.
func finish() -> void:
	for kind: String in _xforms:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _mesh(kind)
		mm.instance_count = _xforms[kind].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, _xforms[kind][i])
			mm.set_instance_color(i, _colours[kind][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_xforms.clear()
	_colours.clear()
	_show_chassis()


func _show_chassis() -> void:
	var model := Assets.scene("res://assets/models/vibe_tc_table.glb") if not _chassis.is_empty() else null
	if model != null:
		var mesh := (Assets.meshes(model)[0] as MeshInstance3D).mesh
		for x in _chassis:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.transform = x
			mi.material_override = _material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = CHASSIS_RANGE
			add_child(mi)
		model.free()
	_chassis.clear()


func count() -> int:
	var n := 0
	for mi in get_children():
		n += (mi as MultiMeshInstance3D).multimesh.instance_count if mi is MultiMeshInstance3D else 1
	return n


# --- The things -----------------------------------------------------------------
# Built from boxes and cylinders, origin at the bottom middle, x along. Vertex
# colours: white parts take the instance's colour, the rest keep their own
# (dark ones stay dark whatever the tint).

func _mesh(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := Color(1, 1, 1)
	var black := Color(0.05, 0.05, 0.055)
	var dark := Color(0.12, 0.12, 0.13)
	match kind:
		"mat":
			_box(st, Vector3(0, 0.002, 0), Vector3(0.8, 0.004, 0.46), Color(0.24, 0.26, 0.27))
		"toolbox":
			_box(st, Vector3(0, 0.07, 0), Vector3(0.42, 0.14, 0.22), black)
			_box(st, Vector3(0, 0.175, 0), Vector3(0.43, 0.07, 0.23), tint)
			_box(st, Vector3(0, 0.215, 0), Vector3(0.16, 0.012, 0.02), black)
		"charger":
			_box(st, Vector3(0, 0.035, 0), Vector3(0.16, 0.07, 0.12), dark)
			_box(st, Vector3(0, 0.04, 0.061), Vector3(0.08, 0.03, 0.002), tint)
		"wheels":
			for p in [Vector2(-0.035, -0.035), Vector2(0.035, -0.035), Vector2(-0.035, 0.035), Vector2(0.035, 0.035)]:
				_cylinder(st, Vector3(p.x, 0, p.y), 0.031, 0.026, 14, black)
				_cylinder(st, Vector3(p.x, 0.026, p.y), 0.02, 0.002, 12, tint)
		"transmitter":
			_box(st, Vector3(0, 0.012, 0), Vector3(0.11, 0.024, 0.08), dark)
			_box(st, Vector3(-0.02, 0.07, 0), Vector3(0.035, 0.1, 0.03), dark)
			_box(st, Vector3(0.01, 0.14, 0), Vector3(0.18, 0.06, 0.06), Color(0.2, 0.2, 0.22))
			_box(st, Vector3(0.01, 0.172, 0), Vector3(0.17, 0.004, 0.05), tint)
			_cylinder(st, Vector3(0.07, 0.035, 0.035), 0.045, 0.012, 16, black, Vector3.BACK)
			_cylinder(st, Vector3(-0.06, 0.17, 0), 0.004, 0.12, 6, dark)
		"battery":
			_box(st, Vector3(0, 0.0125, 0), Vector3(0.138, 0.025, 0.047), tint)
			_box(st, Vector3(0, 0.0255, 0), Vector3(0.09, 0.001, 0.035), Color(0.85, 0.85, 0.85))
			_box(st, Vector3(0.075, 0.012, 0.01), Vector3(0.02, 0.008, 0.01), Color(0.8, 0.1, 0.1))
			_box(st, Vector3(0.075, 0.012, -0.01), Vector3(0.02, 0.008, 0.01), black)
		"sheet":
			_box(st, Vector3(0, 0.0005, 0), Vector3(0.21, 0.001, 0.297), Color(0.93, 0.93, 0.9))
			for k in 6:
				_box(st, Vector3(-0.02, 0.0011, -0.11 + k * 0.04), Vector3(0.14, 0.0002, 0.004), Color(0.35, 0.35, 0.4))
		"parts":
			_box(st, Vector3(0, 0.02, 0), Vector3(0.19, 0.04, 0.11), Color(0.75, 0.78, 0.8))
			for k in 4:
				_box(st, Vector3(-0.07 + k * 0.047, 0.041, 0), Vector3(0.03, 0.002, 0.08), tint if k % 2 == 0 else Color(0.5, 0.5, 0.52))
		"bottle":
			_cylinder(st, Vector3.ZERO, 0.034, 0.19, 14, tint)
			_cylinder(st, Vector3(0, 0.19, 0), 0.015, 0.03, 10, Color(0.9, 0.9, 0.92))
		"can":
			_cylinder(st, Vector3.ZERO, 0.033, 0.115, 14, tint)
			_cylinder(st, Vector3(0, 0.115, 0), 0.029, 0.003, 14, Color(0.75, 0.75, 0.78))
		"bag":
			_box(st, Vector3(0, 0.14, 0), Vector3(0.5, 0.28, 0.3), tint)
			_box(st, Vector3(0, 0.285, 0), Vector3(0.3, 0.01, 0.03), black)
		"case":
			_box(st, Vector3(0, 0.07, 0), Vector3(0.46, 0.14, 0.34), tint)
			_box(st, Vector3(0, 0.07, 0.171), Vector3(0.1, 0.03, 0.006), black)
		"strip":
			_box(st, Vector3(0, 0.02, 0), Vector3(0.34, 0.04, 0.06), Color(0.92, 0.92, 0.9))
			_box(st, Vector3(-0.15, 0.041, 0), Vector3(0.025, 0.004, 0.02), Color(0.85, 0.15, 0.1))
			_box(st, Vector3(0.3, 0.004, 0), Vector3(0.28, 0.008, 0.008), black)
		"bin":
			_cylinder(st, Vector3.ZERO, 0.17, 0.45, 18, tint)
			_cylinder(st, Vector3(0, 0.45, 0), 0.175, 0.02, 18, Color(0.2, 0.2, 0.22))
	st.generate_normals()
	var mesh := st.commit()
	_meshes[kind] = mesh
	return mesh


static func _box(st: SurfaceTool, centre: Vector3, size: Vector3, colour: Color) -> void:
	var h := size / 2.0
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)],
		[Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var c := centre + n * h
		var du := u * h
		var dv := v * h
		var p := [c - du - dv, c + du - dv, c + du + dv, c - du + dv]
		st.set_color(colour)
		_tri(st, p[0], p[1], p[2], n)
		_tri(st, p[0], p[2], p[3], n)


## A triangle facing out along `out` (Godot's front faces wind clockwise).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	if (b - a).cross(c - a).dot(out) > 0.0:
		var t := b
		b = c
		c = t
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


## Upright (or along `axis`), standing on `base`.
static func _cylinder(st: SurfaceTool, base: Vector3, r: float, h: float, sides: int, colour: Color, axis := Vector3.UP) -> void:
	var b := Basis.IDENTITY if axis == Vector3.UP else Basis(Vector3.RIGHT, PI / 2.0 if axis == Vector3.BACK else -PI / 2.0)
	st.set_color(colour)
	for k in sides:
		var a0 := TAU * k / sides
		var a1 := TAU * (k + 1) / sides
		var p0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
		var up := Vector3(0, h, 0)
		var side := b * (p0 + p1)
		_tri(st, base + b * p0, base + b * (p1 + up), base + b * p1, side)
		_tri(st, base + b * p0, base + b * (p0 + up), base + b * (p1 + up), side)
		_tri(st, base + b * up, base + b * (p1 + up), base + b * (p0 + up), b * Vector3.UP)
		_tri(st, base, base + b * p0, base + b * p1, b * Vector3.DOWN)

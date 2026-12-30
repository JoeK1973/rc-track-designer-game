## Gaps in a track's own barrier that the scenery doesn't have: Snetterton's low rail along
## the straight, cut for the pit lane behind it, one way in and one way out (Joe).
## It's here, not in tracks/, so nobody has to download the tracks again.
##   node: the barrier in the scenery; rail: its colliders' radius
##   gaps: from and to (x, m); below: only that far down the map and further
extends RefCounted

const TRACKS := {
	"snetterton": {"node": "Straight_barrier", "rail": 0.05, "below": 33.4, "gaps": [[10.6, 15.2], [37.0, 40.8]]},
}
const POST := Vector3(0.09, 0.12, 0.09) # (what finishes off each cut end)


static func _in_gap(t: Dictionary, x: float) -> bool:
	return t.gaps.any(func(g: Array) -> bool: return x > g[0] and x < g[1])


## track.json's data, with the barrier cut for the cars.
static func apply(name: String, data: Dictionary) -> Dictionary:
	if not TRACKS.has(name):
		return data
	var t: Dictionary = TRACKS[name]
	var out := data.duplicate()
	out["colliders"] = data.get("colliders", []).filter(func(c: Array) -> bool:
		return absf(float(c[4]) - t.rail) > 1e-3 or float(c[1]) < t.below or not _in_gap(t, (float(c[0]) + float(c[2])) / 2.0))
	return out


## And cut to look at. Its own mesh is left as it is (it's shared): this one goes in its place.
static func cut(name: String, scenery: Node) -> void:
	if not TRACKS.has(name):
		return
	var t: Dictionary = TRACKS[name]
	var rail := scenery.find_child(t.node, true, false) as MeshInstance3D
	if rail == null:
		return
	var to := Transform3D.IDENTITY # (to the track's own metres, before it's in the tree)
	var up: Node = rail
	while up is Node3D:
		to = (up as Node3D).transform * to
		up = up.get_parent()
	var mesh := ArrayMesh.new()
	var ends := {} # each cut's x: the rail's corners there
	for s in rail.mesh.get_surface_count():
		var a := rail.mesh.surface_get_arrays(s)
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for i in range(0, ix.size(), 3):
			var mid := to * ((at[ix[i]] + at[ix[i + 1]] + at[ix[i + 2]]) / 3.0)
			if not _in_gap(t, mid.x):
				kept.append_array([ix[i], ix[i + 1], ix[i + 2]])
		for v in at:
			var p := to * v
			for g: Array in t.gaps:
				for x: float in g:
					if absf(p.x - x) < 0.15:
						ends[x] = ends.get(x, PackedVector3Array())
						ends[x].append(p)
		a[Mesh.ARRAY_INDEX] = kept
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(s, rail.get_active_material(s))
	rail.mesh = mesh
	for x: float in ends:
		var mid := Vector3.ZERO
		for p: Vector3 in ends[x]:
			mid += p / ends[x].size()
		var post := MeshInstance3D.new()
		var block := BoxMesh.new()
		block.size = POST
		block.material = mesh.surface_get_material(0)
		post.mesh = block
		rail.add_child(post)
		post.transform = to.affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(x, mid.y, mid.z))

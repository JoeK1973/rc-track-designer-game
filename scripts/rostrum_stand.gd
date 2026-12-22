## How high the indoor rostrum's deck is, and its staging at that height
## (lib/rostrumStand.ts on the website is the same thing). Saved with a track as
##   rostrumHeight: 1.4
## in metres. Tracks that don't say have the standard one. Only what's seen
## and where the drivers' eyes are: the staging and its steps take up the same
## floor at any height, so the barriers and everything round it stay put.
extends RefCounted

const STANDARD := 1.0
const LOWEST := 0.2
const HIGHEST := 2.0
const STEP := 0.1
## A step is about this high, and no deeper than this.
const RISE := 0.2
const DEEPEST := 0.3
const WIDE := 0.8


## A saved height tidied up.
static func normalise(value) -> float:
	if not (value is float or value is int) or not is_finite(value):
		return STANDARD
	return roundf(clampf(value, LOWEST, HIGHEST) * 100.0) / 100.0


## Where a point of the model (made for a 1 m deck) goes: the deck, rails and
## top braces move with the deck, the feet stay, and the legs between stretch.
static func height_at(y: float, height: float) -> float:
	return y + height - STANDARD if y > 0.5 else y * clampf((height - 0.2) / 0.4, 0.1, 1.0)


## The model's section of staging, at another height.
static func stretch(section: Node3D, height: float) -> void:
	var parts: Array = section.find_children("*", "MeshInstance3D", true, false)
	if section is MeshInstance3D:
		parts.append(section)
	for part: MeshInstance3D in parts:
		var out := ArrayMesh.new()
		for s in part.mesh.get_surface_count():
			var arrays := part.mesh.surface_get_arrays(s)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for i in points.size():
				points[i].y = height_at(points[i].y, height)
			arrays[Mesh.ARRAY_VERTEX] = points
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			out.surface_set_material(s, part.get_active_material(s))
		part.mesh = out


## The treads of the steps up to it, lowest first: {top, out, deep} (out: how
## far its middle is from the deck's end). run: the floor the steps have.
static func treads(height: float, run: float) -> Array:
	var count := clampi(roundi(height / RISE), 1, 10)
	var deep := minf(run / count, DEEPEST)
	return range(count).map(func(i: int) -> Dictionary:
		return {"top": height * (i + 1) / count, "out": deep * (count - i - 0.5), "deep": deep})


## Steps down from the deck's end, towards -z, as one mesh.
static func steps(height: float, run: float, deck: Material, metal: Material) -> ArrayMesh:
	var boards := SurfaceTool.new()
	var tubes := SurfaceTool.new()
	var all := treads(height, run)
	for t: Dictionary in all:
		_box(boards, Vector3(WIDE, 0.03, t.deep + 0.03), Vector3(0, t.top - 0.015, -t.out))
		_box(tubes, Vector3(WIDE + 0.01, 0.02, 0.02), Vector3(0, t.top - 0.01, -t.out - t.deep / 2.0 - 0.015))
	var foot: float = -all[0].out - all[0].deep / 2.0
	for x in [-WIDE / 2.0 - 0.02, WIDE / 2.0 + 0.02]:
		_tube(tubes, 0.02, Vector3(x, 0, foot), Vector3(x, height, 0))
		_tube(tubes, 0.022, Vector3(x, 0, foot), Vector3(x, 0.9, foot))
		_tube(tubes, 0.022, Vector3(x, 0.9, foot), Vector3(x, height + 0.9, 0))
	var out := ArrayMesh.new()
	boards.commit(out)
	tubes.commit(out)
	out.surface_set_material(0, deck)
	out.surface_set_material(1, metal)
	return out


static func _box(st: SurfaceTool, size: Vector3, at: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = size
	st.append_from(box, 0, Transform3D(Basis(), at))


static func _tube(st: SurfaceTool, radius: float, a: Vector3, b: Vector3) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = a.distance_to(b)
	tube.radial_segments = 12
	tube.rings = 0
	var up := (b - a).normalized()
	st.append_from(tube, 0, Transform3D(Basis(Vector3.RIGHT, up, Vector3.RIGHT.cross(up)), (a + b) / 2.0))

## godot --headless --path . --script res://tools/clutter_test.gd
## The pit clutter (scripts/pit_clutter.gd): it finds a table's top, puts
## kit on it without standing on what's already there, the same each time
## for the same place, and a table in the scenery is found and dressed.
extends SceneTree
const PitClutter = preload("res://scripts/pit_clutter.gd")
const HallBuilder = preload("res://scripts/hall_builder.gd")
const CarVisual = preload("res://scripts/car_visual.gd")
var fails := 0

func check(what: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", what])


## Where every item stands (before finish(): a headless run's MultiMeshes
## don't keep their transforms).
func items(c) -> Array:
	var out := []
	for kind in c._xforms:
		for x: Transform3D in c._xforms[kind]:
			out.append(x.origin)
	return out


func _init() -> void:
	var table: Node3D = load("res://assets/models/pit_table.glb").instantiate()
	var faces := HallBuilder.model_faces(table)
	var top := PitClutter.find_top(faces)
	check("a table's top found (%s)" % [top], not top.is_empty() and absf(top[0] - 0.74) < 0.02 and absf(top[2].x - 1.8) < 0.05)

	# A box already on it, at one end: nothing stands on it.
	var box := BoxMesh.new()
	box.size = Vector3(0.6, 0.3, 0.7)
	var with_box := faces.duplicate()
	for f in box.get_faces():
		with_box.append(f + Vector3(-0.55, 0.74 + 0.15, 0.0))
	var at := Transform3D(Basis(Vector3.UP, 0.4), Vector3(3.0, 0.0, 2.0))
	var c = PitClutter.new()
	check("a table dressed", c.add_table(at, with_box, true))
	var placed := items(c)
	c.finish()
	var on_top := 0
	var on_box := 0
	for p: Vector3 in placed:
		var q := at.affine_inverse() * p
		if q.y > 0.5:
			on_top += 1
			if q.x < -0.25 + 0.02 and q.y > 0.76:
				on_box += 1
	check("kit on it (%d things, %d on the table)" % [c.count(), on_top], on_top >= 4)
	check("nothing stood on the box (%d)" % on_box, on_box == 0)
	var c2 = PitClutter.new()
	c2.add_table(at, with_box, true)
	check("the same each time", placed == items(c2))

	# The chassis on show: one on the first table with room, never more than
	# MOST_CHASSIS, clear of the box and of the table's edges.
	check("a chassis on the first table", c2._chassis.size() == 1)
	for k in 30:
		c2.add_table(Transform3D(Basis(), Vector3(3.0 * k, 0.0, 9.0)), faces, k % 2 == 0)
	check("a few chassis at most (%d on 31 tables)" % c2._chassis.size(), c2._chassis.size() == PitClutter.MOST_CHASSIS)
	var first: Vector3 = at.affine_inverse() * c2._chassis[0].origin
	check("on the table, off the box (%s)" % first, first.x > -0.25 + 0.19 and first.x < 0.9 - 0.19 and absf(first.z) < 0.375 - 0.09 and absf(first.y - 0.74) < 0.01)
	var before: int = c2.get_child_count()
	c2.finish()
	check("the chassis drawn", c2.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and not n is MultiMeshInstance3D).size() == PitClutter.MOST_CHASSIS and before == 0)

	# Under the detailed car: on when it's detailed, gone when it isn't, and
	# the front hubs turn with the wheels.
	var car = CarVisual.new()
	car.hi_detail = true
	root.add_child(car)
	if not car.is_node_ready():
		car._ready()
	check("the chassis under the detailed car (%d parts)" % car._chassis.size(), car._chassis.size() == 7 and car._steer_link != null)
	car.pose_wheels(0.3, 0.0)
	check("its steering follows the wheels", absf(car._steer_link.position.z) > 0.003)
	car.set_detail(false)
	check("none under the game's body", car._chassis.is_empty() and car._steer_link == null)
	car.pose_wheels(0.3, 0.0)

	# In scenery: a table top called "Table top", turned and moved.
	var scenery := Node3D.new()
	var copy := table.duplicate() as Node3D
	for mi in copy.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		for s in m.mesh.get_surface_count():
			var mat := StandardMaterial3D.new()
			mat.resource_name = "Table top"
			m.set_surface_override_material(s, mat)
	copy.transform = Transform3D(Basis(Vector3.UP, 1.1), Vector3(-4.0, 0.2, 7.0))
	scenery.add_child(copy)
	root.add_child(scenery)
	var c3 = PitClutter.new()
	var found: int = c3.add_scenery_tables(scenery)
	var under := items(c3)
	c3.finish()
	check("a scenery table found (%d) and dressed (%d things)" % [found, c3.count()], found == 1 and c3.count() >= 5)
	var lowest := INF
	for p: Vector3 in under:
		lowest = minf(lowest, p.y)
	check("what's under it on its floor (%.2f)" % lowest, absf(lowest - 0.2) < 0.03)

	table.free()
	print("clutter_test: %d fails" % fails)
	quit(1 if fails > 0 else 0)

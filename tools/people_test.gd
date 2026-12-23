## godot --headless --path . --script res://tools/people_test.gd
extends SceneTree
const People = preload("res://scripts/people.gd")
var fails := 0

func check(what: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", what])

func _init() -> void:
	for count in range(1, 12):
		for mine in [null, 0.0, 1.1, -2.6, 2.6]:
			var at := People.places(count, mine, 2.6)
			var everyone := at.duplicate()
			if mine != null:
				everyone.append(mine)
			everyone.sort()
			var gap := INF
			for i in range(1, everyone.size()):
				gap = minf(gap, everyone[i] - everyone[i - 1])
			check("%d drivers, you at %s" % [count, mine], at.size() == count and everyone[0] >= -2.61 and everyone[-1] <= 2.61 and gap > (0.5 if count < 8 else 0.28))
	check("nobody else", People.places(0, 0.0, 2.6).is_empty())
	check("a tiny rostrum", People.places(5, 0.0, 0.1).size() == 5)
	# In the order of the room's cars, with the website's places.
	check("as in a room", absf(People.places(2, 0.0, 2.6)[0] + 0.715) < 1e-6 and absf(People.places(2, 0.0, 2.6)[1] - 0.715) < 1e-6)
	var people := People.new()
	root.add_child(people)
	people.setup({"x": -1.3, "y": 6.0, "facing": 0.0, "span": 6.0}, 1.0, false, [{"x": 5.0, "y": 13.0, "height": 0.0, "facing": -PI / 2}])
	var cars := []
	for i in 5:
		cars.append({"key": "ai%d" % i, "livery": ["venom", "custom:x", "silver"][i % 3], "at": Vector3(8, 0, i * 3)})
	var all := cars.map(func(c) -> Vector3: return c.at)
	people.update(0.016, cars, 0.0, 2.6, all, {})
	check("five drivers and a marshal", people.drivers.size() == 5 and people.marshals.size() == 1)
	var p = people.drivers["ai0"]
	var nose: Vector3 = p.head.global_transform.basis.x
	var to: Vector3 = (cars[0].at - p.head.global_position).normalized()
	check("looking at their car (%.2f)" % nose.dot(to), nose.dot(to) > 0.97)
	people.update(0.016, cars.slice(0, 2), 0.0, 2.6, all, {"x": 5.0, "y": 13.0})
	check("two left", people.drivers.size() == 2)
	check("the marshal you watch from is out of the way", not people.marshals[0].node.visible)
	people.update(0.016, [], null, 2.6, [], {})
	check("none left", people.drivers.is_empty() and people.marshals[0].node.visible)
	var sat := People.new()
	root.add_child(sat)
	sat.setup({}, 0.0, true, [{"x": 1.0, "y": 1.0, "height": 0.5, "facing": 0.0, "seated": true}, {"x": 3.0, "y": 1.0, "height": 0.5, "facing": 0.0}])
	check("one sits, on a chair", absf(sat.marshals[1].node.position.y - 0.5) < 1e-6 and sat.marshals[0].node.position.y < 0.12 and sat.get_child_count() == 3)
	print("%d failed" % fails)
	quit(1 if fails else 0)

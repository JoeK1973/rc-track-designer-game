## Where the 1:5 cars are refuelled: the pit lane of each track they race at (BIG_TRACKS in car_physics.gd) and the boxes to stop in,
## one for every car in a race. The mechanic lifts the car out over the pit wall and fills it
## there, so the lane's clear for the others.
## Kept here, not in tracks/, so nobody has to download the tracks again.
##   lane: down the middle of it, from where it leaves the track to where it's back on it
##   wide: how far either side of that is still the pit lane (m)
##   first: how far down the lane the middle of the first box you come to is (the highest number)
##   gap: from one box to the next (m)
##   out: from the lane's middle to where the car's filled (m; + is on the driver's right, - on the left)
##   rows: 2 to have them side by side
extends RefCounted

const UiStyle = preload("res://scripts/ui_style.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")

const TRACKS := {
	# The club's pit lane, behind the pit wall.
	"brookland": {
		"lane": [[47.0, 26.3], [48.5, 28.4], [48.4, 30.1], [47.0, 31.2], [44.5, 31.7], [22.5, 31.7], [19.0, 31.0], [15.5, 28.6]],
		"wide": 0.75, "first": 8.5, "gap": 1.6, "out": -1.5,
	},
	# Behind the wall on the straight, in past the last corner; the boxes are under the rostrum.
	"cotswold": {
		"lane": [[59.7, 39.35], [57.1, 40.3], [55.1, 41.1], [53.2, 42.5], [51.0, 44.0], [48.8, 44.8], [46.4, 44.97], [38.0, 44.38],
			[29.0, 43.7], [18.4, 42.86], [15.8, 42.55], [13.4, 41.6]],
		"wide": 0.75, "first": 17.0, "gap": 1.6, "out": -0.95,
	},
	# In at IN, along behind the tyre wall and out at OUT (Joe): two rows, as it isn't long. It's
	# filled over the wall, in the space painted PITS.
	"craigavon": {
		"lane": [[6.4, 32.5], [7.0, 30.6], [7.3, 29.3], [6.95, 28.0], [6.5, 27.0], [6.15, 26.0], [6.2, 25.2], [6.8, 24.45],
			[7.73, 23.85], [9.57, 22.8], [11.35, 22.32], [12.4, 22.2], [13.25, 22.35], [13.95, 22.95], [14.2, 23.8], [14.1, 24.8],
			[14.0, 25.8], [14.2, 26.8], [14.8, 28.0], [15.6, 29.4], [16.3, 31.2]],
		"wide": 0.95, "first": 9.4, "gap": 1.3, "out": 2.5, "rows": 2,
	},
	# The club's pit lane, along the wall behind the big crescent, from just inside its start (Joe).
	"crystal_palace": {
		"lane": [[21.5, 55.5], [22.1, 57.6], [22.6, 59.8], [22.45, 61.5], [22.2, 63.0], [21.85, 64.5], [21.3, 65.8], [20.5, 66.95],
			[19.3, 67.95], [17.7, 68.7], [16.0, 69.05], [14.4, 69.1], [12.5, 68.85], [10.0, 68.1], [7.6, 66.7], [5.5, 64.6], [4.5, 62.0], [4.2, 58.5], [4.4, 56.0]],
		"wide": 0.7, "first": 4.9, "gap": 1.5, "out": -1.7,
	},
	# The club's pit lane, between the boards in front of the stand.
	"homestead": {
		"lane": [[47.26, 29.17], [48.27, 31.11], [48.74, 32.97], [48.78, 34.66], [48.61, 36.35], [48.19, 37.79], [47.43, 39.23], [46.41, 40.54], [45.4, 41.68], [44.13, 42.69], [42.86, 43.37], [41.68, 43.75], [33.39, 43.83], [23.67, 43.87], [22.23, 43.66], [20.8, 42.78], [19.7, 41.59], [19.06, 40.16], [18.85, 38.46], [19.02, 36.77], [19.61, 35.17], [20.54, 33.98], [21.81, 33.35], [24.09, 33.35], [26.8, 33.9]],
		"wide": 0.7, "first": 19.3, "gap": 1.6, "out": -1.5,
	},
	# The club's pit lane, beside the start straight.
	"mendip": {
		"lane": [[14.8, 46.3], [12.2, 47.9], [10.0, 48.4], [8.4, 47.6], [8.0, 46.0], [8.1, 44.0], [8.55, 40.0], [9.8, 34.0],
			[11.8, 26.0], [12.5, 23.3], [13.2, 21.7], [14.3, 21.1], [16.0, 21.8], [18.0, 23.8], [20.0, 25.5]],
		"wide": 0.75, "first": 11.8, "gap": 1.55, "out": -1.0,
	},
	# Behind the rail on the straight, in and out through the gaps in it (fence_gaps.gd: Joe).
	"snetterton": {
		"lane": [[45.0, 27.5], [44.3, 30.0], [43.0, 31.9], [41.2, 33.2], [39.4, 34.1], [37.8, 34.7], [36.2, 34.95], [31.0, 34.98],
			[20.0, 34.94], [14.6, 34.86], [13.2, 34.5], [11.8, 33.9], [10.6, 33.0], [9.8, 31.8], [9.6, 30.5]],
		"wide": 0.5, "first": 12.8, "gap": 1.55, "out": -1.15,
	},
	# The club's pit lane.
	"stannes": {
		"lane": [[86.0, 58.6], [82.5, 62.1], [78.0, 63.4], [74.0, 63.6], [36.0, 63.6], [31.0, 62.9], [26.0, 60.6]],
		"wide": 0.9, "first": 21.0, "gap": 1.6, "out": -2.3,
	},
	# No pit lane there: round the outside of the last corner, well off the racing line, the first box
	# just before the kerb along the outside of the straight (Joe).
	"wombwell": {
		"lane": [[76.9, 34.5], [78.6, 37.0], [79.7, 39.5], [79.95, 42.0], [79.75, 44.5], [79.2, 47.0], [78.3, 49.2], [77.1, 51.0],
			[75.6, 52.3], [74.0, 53.1], [72.4, 53.35], [70.8, 53.3], [68.5, 52.7], [65.5, 51.4], [63.5, 50.7]],
		"wide": 0.7, "first": 9.7, "gap": 1.5, "out": -1.25,
	},
}
const BOXES := 10 # (a place on the grid each; a race meeting's heat has 8 at most)
const APART := 0.92 # m between two rows of them
const SPACE := 0.15 # m between one box and the next
const WIDE := 0.8
const LINE := 0.05
const LIFT := 0.006 # m above the ground as it's drawn
const STOPPED := 0.15 # m/s
const STAND := 0.42 # m, the top of the stand it's filled on
const BESIDE := 0.62 # m, the mechanic from the middle of that
const WAIT := 0.6 # s stopped in the box before the mechanic has it
const LIFT_TIME := 0.9 # s to lift it over the wall, and to put it back
const DOWN := 0.35 # how far down (of the lift) it's held until there's nobody in the way

var lane := PackedVector2Array()
var wide := 0.75
var gap := 1.6
var out := 1.0
var boxes: Array = [] # each: [middle, heading, the lane's middle beside it], number 1 first
var number := 1
var box := Vector2.ZERO # yours
var heading := 0.0
var stand := Vector2.ZERO # where your car's filled
var mechanic: Array = [] # where yours stands: [x, y, facing]
var long := 0.0 # m, the lane
var kits: MultiMesh # the stands and cans, a box's each
var paint: ShaderMaterial # the boxes': yours flashes red


## Null where there's nowhere to refuel, the lap goes the other way round, or a layout's
## barrier is across the lane.
static func open(outdoor):
	if outdoor == null:
		return null
	var called := str(outdoor.dir.get_file())
	if not TRACKS.has(called) or (outdoor._layout != null and _shut(called, outdoor._layout)):
		return null
	return (load("res://scripts/pits.gd") as GDScript).new(TRACKS[called])


## For a track in the menus.
static func has(track) -> bool:
	if not track is Dictionary or str(track.get("outdoor", "")) == "":
		return false
	var called := str(track.outdoor).get_base_dir().get_file()
	return TRACKS.has(called) and not (track.get("layout") is Dictionary and _shut(called, track.layout))


static func _shut(called: String, layout: Dictionary) -> bool:
	if layout.get("reverse", false):
		return true
	var way: Array = TRACKS[called].lane
	for b in layout.get("barriers", []):
		var pts = b.get("pts", []) if b is Dictionary else []
		for i in range(0, pts.size() - 3, 2):
			for k in way.size() - 1:
				var near := Geometry2D.get_closest_points_between_segments(Vector2(pts[i], pts[i + 1]), Vector2(pts[i + 2], pts[i + 3]),
					Vector2(way[k][0], way[k][1]), Vector2(way[k + 1][0], way[k + 1][1]))
				if near[0].distance_to(near[1]) < 0.3:
					return true
	return false


func _init(t: Dictionary) -> void:
	for p in t.lane:
		lane.append(Vector2(p[0], p[1]))
	wide = t.wide
	gap = t.gap
	out = t.out
	for i in BOXES:
		var rows: int = t.get("rows", 1)
		var nth := BOXES - 1 - i # (from the way in)
		var far: float = t.first + nth / rows * gap
		var way := (_down(far + 0.5) - _down(far - 0.5)).angle()
		var across := ((rows - 1) / 2.0 - nth % rows) * APART * -signf(out)
		boxes.append([_down(far) + Vector2.from_angle(way).orthogonal() * across, way, _down(far)]) # (and the lane's middle there)
	for i in lane.size() - 1:
		long += lane[i].distance_to(lane[i + 1])
	choose(1)


## Which box is yours: your car's number.
func choose(n: int) -> void:
	number = clampi(n, 1, BOXES)
	var p := place(number)
	box = p.box
	heading = p.heading
	stand = p.stand
	mechanic = p.mechanic


## Car n's: {box, heading, lane (its middle there), stand, mechanic}.
func place(n: int) -> Dictionary:
	var b: Array = boxes[clampi(n, 1, BOXES) - 1]
	var side := Vector2.from_angle(b[1]).orthogonal() * -signf(out) # (orthogonal() is to the left, with y down)
	var on: Vector2 = b[2] + side * absf(out)
	var at := on + side * BESIDE
	return {"box": b[0], "heading": b[1], "lane": b[2], "stand": on, "mechanic": [at.x, at.y, (-side).angle()]}


## A car in the mechanic's hands: lift 0 in the box (from: where it stopped, x, y, heading), 1 on the stand.
static func carry(car: CarPhysics.State, part, terrain, from: Vector3, to: Dictionary, lift: float) -> void:
	var t := smoothstep(0.0, 1.0, lift)
	car.x = lerpf(from.x, to.stand.x, t)
	car.y = lerpf(from.y, to.stand.y, t)
	car.heading = lerp_angle(from.z, to.heading, t)
	car.vx = 0.0
	car.vy = 0.0
	car.yawRate = 0.0
	car.forwardSpeed = 0.0
	car.throttle = 0.0
	car.steer = 0.0
	CarPhysics.place(car, part)
	car.z = part.h + lerpf(terrain.height_at(from.x, from.y), terrain.height_at(to.stand.x, to.stand.y) + STAND, t) + sin(t * PI) * 0.35


## Nobody in the way of this car being put down there. cars: everyone's (CarPhysics.State).
static func clear(me, from: Vector3, cars: Array, terrain) -> bool:
	for c in cars:
		if c == me:
			continue
		var off := Vector2(c.x - from.x, c.y - from.y)
		if off.length_squared() > 9.0 or c.z - terrain.height_at(c.x, c.y) > 0.3: # (that one's on a stand)
			continue
		off = off.rotated(-from.z)
		var speed := Vector2(c.vx, c.vy).length()
		if absf(off.y) < 0.6 and off.x < 1.1 and off.x > -1.1 - speed * 0.6:
			return false
	return true


## So many metres down the lane.
func _down(far: float) -> Vector2:
	for i in lane.size() - 1:
		var long := lane[i].distance_to(lane[i + 1])
		if far <= long or i == lane.size() - 2:
			return lane[i] + (lane[i + 1] - lane[i]) / long * far
		far -= long
	return lane[-1]


func on_lane(p: Vector2) -> bool:
	for i in lane.size() - 1:
		if Geometry2D.get_closest_point_to_segment(p, lane[i], lane[i + 1]).distance_to(p) <= wide:
			return true
	return false


## In among the boxes, not just by one end of the lane.
func among(p: Vector2) -> bool:
	return on_lane(p) and p.distance_to(lane[0]) > 2.5 and p.distance_to(lane[-1]) > 2.5


## The middle of the car in the box, and near enough straight.
func in_box(p: Vector2, facing: float) -> bool:
	return near_box(p, facing, {"box": box, "heading": heading})


## The same for anyone's (which: from place()).
func near_box(p: Vector2, facing: float, which: Dictionary) -> bool:
	var off: Vector2 = (p - which.box).rotated(-which.heading)
	return absf(off.x) <= (gap - SPACE) * 0.42 and absf(off.y) <= WIDE * 0.5 and absf(angle_difference(facing, which.heading)) < 0.6


## The boxes' paint, and a stand and fuel can for each that's in use (show_kits). drawn: DrawnGround.
func build(terrain, drawn) -> Node3D:
	var node := Node3D.new()
	node.name = "Pits"
	var up := func(v: Vector2) -> Vector3:
		return Vector3(v.x, terrain.height_at(v.x, v.y) + maxf(0.0, drawn.lift(v.x, v.y)) + LIFT, v.y)
	paint = ShaderMaterial.new()
	paint.shader = preload("res://assets/shaders/pit_paint.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var long := gap - SPACE
	var c := [Vector2(-long, -WIDE) / 2.0, Vector2(long, -WIDE) / 2.0, Vector2(long, WIDE) / 2.0, Vector2(-long, WIDE) / 2.0]
	for nth in boxes.size():
		var spot: Array = boxes[nth]
		st.set_uv(Vector2(nth + 1, 0.0)) # (whose it is, for the paint)
		for k in 4:
			var a: Vector2 = c[k]
			var b: Vector2 = c[(k + 1) % 4]
			var along := (b - a).normalized()
			a -= along * LINE / 2.0
			b += along * LINE / 2.0
			var side := along.orthogonal() * LINE / 2.0
			var n := ceili(a.distance_to(b) / 0.1)
			for i in n:
				var p := a.lerp(b, float(i) / n)
				var q := a.lerp(b, float(i + 1) / n)
				var quad: Array = [p - side, p + side, q + side, q - side].map(func(v: Vector2) -> Vector3: return up.call(spot[0] + v.rotated(spot[1])))
				for m in [0, 1, 2, 0, 2, 3]:
					st.set_normal(Vector3.UP)
					st.add_vertex(quad[m])
	# The numbers, to be read from the mechanics' side: laid on the ground point by point.
	for i in boxes.size():
		st.set_uv(Vector2(i + 1, 1.0))
		var word := TextMesh.new()
		word.text = str(i + 1)
		word.font = UiStyle.FONT_BOLD
		word.font_size = 40
		word.pixel_size = 0.0125
		word.depth = 0.0
		var faces := word.get_faces()
		var away := Vector2.from_angle(boxes[i][1]).orthogonal() * signf(out) # (up the number)
		var right := -away.orthogonal()
		for v in faces:
			st.set_normal(Vector3.UP)
			st.add_vertex(up.call(boxes[i][0] + right * v.x + away * v.y) + Vector3.UP * 0.003) # (over what fills yours)
	# What fills yours, in small squares to lie on the ground (only yours is drawn).
	for i in boxes.size():
		st.set_uv(Vector2(i + 1, 2.0))
		var size := Vector2(long, WIDE) - Vector2.ONE * LINE
		var many := Vector2i(ceili(size.x / 0.1), ceili(size.y / 0.1))
		for x in many.x:
			for y in many.y:
				var quad: Array = [Vector2(x, y), Vector2(x + 1, y), Vector2(x + 1, y + 1), Vector2(x, y + 1)].map(func(v: Vector2) -> Vector3:
					return up.call(boxes[i][0] + (v / Vector2(many) * size - size / 2.0).rotated(boxes[i][1])))
				for m in [0, 1, 2, 0, 2, 3]:
					st.set_normal(Vector3.UP)
					st.add_vertex(quad[m])
	st.set_material(paint)
	var lines := MeshInstance3D.new()
	lines.mesh = st.commit()
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(lines)
	# The stand the car's filled on, and the can by the mechanic's feet: one mesh for all of them.
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.72, 0.05, 0.04)
	red.roughness = 0.45
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.05, 0.05, 0.055)
	black.roughness = 0.6
	var can := Vector3(0.45, 0.0, signf(out) * BESIDE)
	var mesh := ArrayMesh.new()
	for of in [[red, [[Vector3(0.15, 0.34, 0.25), can + Vector3(0.0, 0.17, 0.0)], [Vector3(0.025, 0.025, 0.17), can + Vector3(0.0, 0.395, 0.0)],
				[Vector3(0.025, 0.05, 0.025), can + Vector3(0.0, 0.36, 0.07)], [Vector3(0.025, 0.05, 0.025), can + Vector3(0.0, 0.36, -0.07)]]],
			[black, [[Vector3(0.4, 0.03, 0.24), Vector3(0.0, STAND - 0.015, 0.0)], [Vector3(0.05, STAND - 0.03, 0.05), Vector3(0.0, STAND / 2.0, 0.0)],
				[Vector3(0.38, 0.025, 0.3), Vector3(0.0, 0.0125, 0.0)]]]]:
		var part := SurfaceTool.new()
		part.begin(Mesh.PRIMITIVE_TRIANGLES)
		for piece in of[1]:
			var block := BoxMesh.new()
			block.size = piece[0]
			part.append_from(block, 0, Transform3D(Basis.IDENTITY, piece[1]))
		part.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, of[0])
	kits = MultiMesh.new()
	kits.transform_format = MultiMesh.TRANSFORM_3D
	kits.mesh = mesh
	kits.instance_count = BOXES
	for i in BOXES:
		var at := place(i + 1)
		kits.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -at.heading), Vector3(at.stand.x, terrain.height_at(at.stand.x, at.stand.y), at.stand.y)))
	kits.visible_instance_count = 0
	var all := MultiMeshInstance3D.new()
	all.name = "Kits"
	all.multimesh = kits
	node.add_child(all)
	return node


## Your own box flashes red (0: nobody's does).
func show_mine(n: int) -> void:
	if paint != null:
		paint.set_shader_parameter("mine", float(n))


## Stands for the first so many boxes.
func show_kits(n: int) -> void:
	if kits != null:
		kits.visible_instance_count = clampi(n, 0, BOXES)

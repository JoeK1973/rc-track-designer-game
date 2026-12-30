## Where the 1:5 cars are refuelled: each outdoor track's pit lane and the boxes to stop in,
## one for every car in a race. The mechanic lifts the car out over the pit wall and fills it
## there, so the lane's clear for the others.
## Kept here, not in tracks/, so nobody has to download the tracks again.
##   lane: down the middle of it, from where it leaves the track to where it's back on it
##   wide: how far either side of that is still the pit lane (m)
##   first: how far down the lane the middle of the first box you come to is (the highest number)
##   gap: from one box to the next (m)
##   out: from the lane's middle to where the car's filled (m; + is on the driver's right, - on the left)
extends RefCounted

const UiStyle = preload("res://scripts/ui_style.gd")

const TRACKS := {
	# The club's pit lane, between the timbers in front of the rostrum.
	"adur": {
		"lane": [[63.4, 21.9], [64.3, 23.2], [63.9, 24.4], [62.2, 25.0], [50.5, 25.3], [48.0, 25.0], [46.0, 24.5], [43.5, 23.3]],
		"wide": 0.6, "first": 4.6, "gap": 1.35, "out": -1.1,
	},
	# In front of the pit wall, over the flat paint.
	"aldershot": {
		"lane": [[34.0, 30.8], [31.0, 31.7], [28.5, 32.8], [26.0, 33.2], [20.0, 33.7], [14.5, 33.9], [12.2, 33.3], [10.4, 31.7]],
		"wide": 0.7, "first": 7.5, "gap": 1.5, "out": -1.4,
	},
	# No pit lane there: along the infield side of the start straight.
	"ashby": {
		"lane": [[28.0, 12.2], [26.8, 14.2], [25.9, 16.2], [25.8, 18.0], [25.9, 30.0], [26.2, 32.0], [27.4, 34.8]],
		"wide": 0.6, "first": 6.0, "gap": 1.6, "out": 1.3,
	},
	# No pit lane there: the tarmac outside the top straight.
	"bedworth": {
		"lane": [[12.0, 10.3], [14.5, 8.7], [16.5, 7.9], [31.0, 8.2], [33.2, 9.2], [35.0, 11.0]],
		"wide": 0.6, "first": 5.5, "gap": 1.6, "out": -1.2,
	},
	# The club's pit lane, behind the pit wall.
	"brookland": {
		"lane": [[47.0, 26.3], [48.5, 28.4], [48.4, 30.1], [47.0, 31.2], [44.5, 31.7], [22.5, 31.7], [19.0, 31.0], [15.5, 28.6]],
		"wide": 0.75, "first": 8.5, "gap": 1.6, "out": -1.5,
	},
	# Its pit road's closed by pipes: the infield side of the back straight.
	"carlisle": {
		"lane": [[24.0, 4.8], [26.5, 6.6], [28.5, 7.55], [30.5, 7.7], [41.0, 7.6], [42.8, 6.9], [44.5, 6.2]],
		"wide": 0.6, "first": 6.3, "gap": 1.55, "out": 1.3,
	},
	# No pit lane there: along the wall on the infield side of the start straight.
	"cmcc": {
		"lane": [[28.6, 8.7], [28.4, 11.5], [28.15, 13.5], [28.1, 27.0], [28.4, 29.0], [29.4, 32.0]],
		"wide": 0.55, "first": 5.8, "gap": 1.6, "out": 1.35,
	},
	# No pit lane there: along the infield barrier on the straight.
	"coastal": {
		"lane": [[35.6, 24.7], [34.2, 25.9], [32.5, 26.0], [21.0, 25.95], [18.3, 25.95], [16.4, 25.6]],
		"wide": 0.5, "first": 6.0, "gap": 1.3, "out": 1.15,
	},
	# The Club layout's racing line comes past the bay: the infield side of the straight.
	"eastbourne/Club": {
		"lane": [[53.6, 24.6], [52.2, 25.0], [50.0, 25.05], [47.0, 25.1], [37.5, 24.95], [35.5, 25.2], [33.0, 26.0], [30.5, 26.9]],
		"wide": 0.55, "first": 5.0, "gap": 1.5, "out": 1.3,
	},
	# Behind the wall on the straight, in past the last corner; the boxes are under the rostrum.
	"cotswold": {
		"lane": [[59.7, 39.35], [57.1, 40.3], [55.1, 41.1], [53.2, 42.5], [51.0, 44.0], [48.8, 44.8], [46.4, 44.97], [38.0, 44.38],
			[29.0, 43.7], [18.4, 42.86], [15.8, 42.55], [13.4, 41.6]],
		"wide": 0.75, "first": 17.0, "gap": 1.6, "out": -0.95,
	},
	# No pit lane there: the spare tarmac inside the long straight.
	"craigavon": {
		"lane": [[58.0, 49.6], [55.5, 51.4], [53.0, 50.9], [50.5, 49.7], [31.0, 49.7], [28.5, 50.6], [25.0, 53.6]],
		"wide": 0.75, "first": 10.0, "gap": 1.6, "out": 1.5,
	},
	# The club's pit lane, along the wall behind the big crescent.
	"crystal_palace": {
		"lane": [[21.6, 55.8], [22.2, 60.0], [21.6, 64.5], [20.1, 67.2], [17.5, 68.7], [14.8, 69.05], [11.2, 68.6], [8.4, 67.2],
			[5.8, 65.3], [4.4, 62.8], [3.9, 60.0], [4.2, 56.0]],
		"wide": 0.7, "first": 17.0, "gap": 1.5, "out": -1.7,
	},
	# The bay beside the rostrum, just past the timing line.
	"eastbourne": {
		"lane": [[38.5, 26.2], [35.0, 26.8], [33.2, 27.3], [31.5, 27.6], [26.0, 27.6], [24.5, 27.0], [22.5, 25.6], [20.5, 22.9]],
		"wide": 0.6, "first": 5.6, "gap": 1.3, "out": -0.8,
	},
	# The club's pit lane, beside the start straight.
	"mendip": {
		"lane": [[14.8, 46.3], [12.2, 47.9], [10.0, 48.4], [8.4, 47.6], [8.0, 46.0], [8.1, 44.0], [8.55, 40.0], [9.8, 34.0],
			[11.8, 26.0], [12.5, 23.3], [13.2, 21.7], [14.3, 21.1], [16.0, 21.8], [18.0, 23.8], [20.0, 25.5]],
		"wide": 0.75, "first": 11.8, "gap": 1.55, "out": -1.0,
	},
	# No pit lane there: along the outside of the last corner, where nobody races.
	"snetterton": {
		"lane": [[45.9, 24.5], [46.5, 27.5], [45.4, 30.0], [43.7, 31.6], [41.6, 32.7], [38.8, 33.45], [36.0, 33.65], [31.0, 33.7],
			[28.0, 33.4], [26.0, 33.3]],
		"wide": 0.6, "first": 7.5, "gap": 1.5, "out": -1.45,
	},
	# No pit lane there: the infield side of the start straight.
	"stafford": {
		"lane": [[54.5, 27.0], [52.0, 26.3], [49.5, 26.2], [25.0, 26.3], [22.0, 27.0], [18.5, 28.9]],
		"wide": 0.6, "first": 7.0, "gap": 1.6, "out": 1.9,
	},
	# No pit lane there: the infield side of the straight, past the timing line.
	"stalbans": {
		"lane": [[9.6, 9.4], [12.0, 9.4], [14.0, 9.45], [26.0, 9.0], [28.0, 8.2], [30.0, 6.5]],
		"wide": 0.55, "first": 6.0, "gap": 1.45, "out": 0.9,
	},
	# The club's pit lane.
	"stannes": {
		"lane": [[86.0, 58.6], [82.5, 62.1], [78.0, 63.4], [74.0, 63.6], [36.0, 63.6], [31.0, 62.9], [26.0, 60.6]],
		"wide": 0.9, "first": 21.0, "gap": 1.6, "out": -2.3,
	},
	# No pit lane there: the outside of the straight, past the timing line.
	"stonehaven": {
		"lane": [[34.5, 36.1], [31.5, 36.8], [29.0, 37.15], [17.5, 37.1], [14.5, 36.2], [11.5, 33.9], [9.7, 30.0]],
		"wide": 0.55, "first": 7.5, "gap": 1.5, "out": -1.35,
	},
	# The tarmac in front of the rostrum.
	"tibshelf": {
		"lane": [[22.2, 50.7], [19.8, 52.1], [17.8, 52.0], [16.0, 50.6], [10.2, 43.4], [9.2, 41.6], [8.4, 38.8]],
		"wide": 0.7, "first": 6.0, "gap": 1.45, "out": -1.9,
	},
	# Its old pit lane's painted out: the infield side of the start straight.
	"ulster": {
		"lane": [[49.5, 26.4], [47.0, 26.1], [34.0, 26.1], [31.5, 26.6], [28.0, 27.8]],
		"wide": 0.55, "first": 4.5, "gap": 1.5, "out": 1.35,
	},
	# No pit lane there: the outside of the start straight, in round the small island.
	"wlrc": {
		"lane": [[57.4, 33.0], [58.9, 36.0], [59.7, 39.0], [59.6, 42.5], [58.4, 44.3], [56.0, 45.05], [44.0, 45.05], [40.0, 44.4],
			[36.5, 43.3]],
		"wide": 0.6, "first": 16.0, "gap": 1.45, "out": -1.5,
	},
	# No pit lane there: the infield side of the start straight.
	"wombwell": {
		"lane": [[65.0, 49.7], [60.0, 49.0], [54.0, 49.05], [39.0, 49.6], [36.0, 50.6], [32.0, 54.0]],
		"wide": 0.6, "first": 12.0, "gap": 1.6, "out": 1.4,
	},
}
const BOXES := 8 # (as many as a race meeting's heat: RaceEvent.MAX_HEAT)
const SPACE := 0.15 # m between one box and the next
const WIDE := 0.8
const LINE := 0.05
const LIFT := 0.006 # m above the ground as it's drawn
const STOPPED := 0.15 # m/s
const STAND := 0.42 # m, the top of the stand it's filled on
const BESIDE := 0.62 # m, the mechanic from the middle of that

var lane := PackedVector2Array()
var wide := 0.75
var gap := 1.6
var out := 1.0
var boxes: Array = [] # each: [middle, heading], number 1 first
var number := 1
var box := Vector2.ZERO # yours
var heading := 0.0
var stand := Vector2.ZERO # where your car's filled
var mechanic: Array = [] # where yours stands: [x, y, facing]


## Null where there's nowhere to refuel, the lap goes the other way round, or a layout's
## barrier is across the lane.
static func open(outdoor):
	if outdoor == null:
		return null
	var called := _entry(outdoor.dir.get_file(), outdoor._layout)
	if not TRACKS.has(called) or (outdoor._layout != null and _shut(called, outdoor._layout)):
		return null
	return (load("res://scripts/pits.gd") as GDScript).new(TRACKS[called])


## For a track in the menus.
static func has(track) -> bool:
	if not track is Dictionary or str(track.get("outdoor", "")) == "":
		return false
	var called := _entry(str(track.outdoor).get_base_dir().get_file(), track.get("layout"))
	return TRACKS.has(called) and not (track.get("layout") is Dictionary and _shut(called, track.layout))


## A layout can have a pit lane of its own.
static func _entry(called: String, layout) -> String:
	var own := "%s/%s" % [called, layout.get("name", "")] if layout is Dictionary else ""
	return own if TRACKS.has(own) else called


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
		var far: float = t.first + (BOXES - 1 - i) * gap
		boxes.append([_down(far), (_down(far + 0.5) - _down(far - 0.5)).angle()])
	choose(1)


## Which box is yours: your car's number.
func choose(n: int) -> void:
	number = clampi(n, 1, BOXES)
	box = boxes[number - 1][0]
	heading = boxes[number - 1][1]
	var side := Vector2.from_angle(heading).orthogonal() * -signf(out) # (orthogonal() is to the left, with y down)
	stand = box + side * absf(out)
	var at := stand + side * BESIDE
	mechanic = [at.x, at.y, (-side).angle()]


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


## The middle of the car in the box, and near enough straight.
func in_box(p: Vector2, facing: float) -> bool:
	var off := (p - box).rotated(-heading)
	return absf(off.x) <= (gap - SPACE) * 0.42 and absf(off.y) <= WIDE * 0.5 and absf(angle_difference(facing, heading)) < 0.6


## The boxes' paint, and your mechanic's stand and fuel can. drawn: DrawnGround.
func build(terrain, drawn) -> Node3D:
	var node := Node3D.new()
	node.name = "Pits"
	var up := func(v: Vector2) -> Vector3:
		return Vector3(v.x, terrain.height_at(v.x, v.y) + maxf(0.0, drawn.lift(v.x, v.y)) + LIFT, v.y)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.92, 0.7, 0.1)
	paint.roughness = 0.8
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var long := gap - SPACE
	var c := [Vector2(-long, -WIDE) / 2.0, Vector2(long, -WIDE) / 2.0, Vector2(long, WIDE) / 2.0, Vector2(-long, WIDE) / 2.0]
	for spot in boxes:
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
			st.add_vertex(up.call(boxes[i][0] + right * v.x + away * v.y))
	st.set_material(paint)
	var lines := MeshInstance3D.new()
	lines.mesh = st.commit()
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(lines)
	# The stand the car's filled on, and the can by the mechanic's feet.
	var kit := Node3D.new()
	kit.name = "Kit"
	node.add_child(kit)
	kit.position = Vector3(stand.x, terrain.height_at(stand.x, stand.y), stand.y)
	kit.rotation.y = -heading
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.72, 0.05, 0.04)
	red.roughness = 0.45
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.05, 0.05, 0.055)
	black.roughness = 0.6
	var can := Vector3(0.45, 0.0, -signf(out) * -BESIDE)
	for part in [[Vector3(0.15, 0.34, 0.25), can + Vector3(0.0, 0.17, 0.0), red], [Vector3(0.025, 0.025, 0.17), can + Vector3(0.0, 0.395, 0.0), red],
			[Vector3(0.025, 0.05, 0.025), can + Vector3(0.0, 0.36, 0.07), red], [Vector3(0.025, 0.05, 0.025), can + Vector3(0.0, 0.36, -0.07), red],
			[Vector3(0.4, 0.03, 0.24), Vector3(0.0, STAND - 0.015, 0.0), black], [Vector3(0.05, STAND - 0.03, 0.05), Vector3(0.0, STAND / 2.0, 0.0), black],
			[Vector3(0.38, 0.025, 0.3), Vector3(0.0, 0.0125, 0.0), black]]:
		var block := BoxMesh.new()
		block.size = part[0]
		block.material = part[2]
		var mi := MeshInstance3D.new()
		mi.mesh = block
		mi.position = part[1]
		kit.add_child(mi)
	return node

## The other drivers on the rostrum and the marshals round the track. One body
## (assets/people/people.glb, let out or taken in) and a head each, made by
## tools/people; the clothes are coloured here. Each is two meshes, the body and a
## head that turns to follow a car.
extends Node3D

const TrackGeometry = preload("res://scripts/track_geometry.gd")
const PitTables = preload("res://scripts/pit_tables.gd")
const CarVisual = preload("res://scripts/car_visual.gd")

# Who there is: the body, the head's pictures, the colour of their hands, their
# trousers (over the denim's own blue) and how tall they are.
const WHO := {
	"Cap": ["cap", "b67b64", "ffffff", 1.0],
	"Bob": ["bob", "c98b71", "ffffff", 0.95],
	"Specs": ["specs", "d09f88", "c8c8c8", 1.0],
	"Beard": ["beard", "ad7357", "e8d8b8", 1.0],
	"Crop": ["crop", "a7765e", "d0d0d0", 1.01],
	"Fringe": ["fringe", "bf9686", "ffffff", 1.0],
	"Grey": ["grey", "af7b65", "d8d0c0", 1.0],
	"Joe": ["joe", "a37e6a", "b0b0b0", 1.0],
}
const DRIVERS := ["Crop", "Bob", "Fringe", "Beard", "Joe", "Grey", "Specs", "Cap"]
const MARSHALS := ["Specs", "Grey", "Cap", "Bob"]
## (a car in a design of the player's own: one of these, always the same one)
const SHIRTS := ["7a3fa0", "e07a1f", "1f8a8a", "8c2f4a", "4b5563"]

## How far ahead of the middle of the rostrum the drivers' feet are.
const FEET_HALL := 0.14
const FEET_OUTDOOR := 0.18
## Room between people on the rostrum, and the least before they shuffle up.
const APART := 0.715
const TOO_CLOSE := 0.5
## How far outside the track's edge the marshals stand in the hall.
const MARSHAL_OUT := 0.48
## How far a seated person's hips come down (their height to their knees').
const HIPS_DOWN := 0.43
## Where they stand at the outdoor tracks (metres, as in track.json), and if
## they need them the way they face and whether they sit.
const OUTDOOR_MARSHALS := {
	"jordan_valley": [[31.78, 20.83, 3.126], [59.08, 37.48, -2.385], [6.88, 36.52, -0.57], [56.68, 10.38, 2.704], [8.08, 10.53, 0.571], [40.23, 37.52, -1.528], [23.58, 37.38, -1.571], [40.62, 7.28, 1.613], [23.62, 7.38, 1.112]],
	"tin_shui_wai": [[29.38, 15.83, -2.105], [5.62, 9.88, -0.108], [47.68, 10.83, 2.895], [16.32, 20.62, -0.248], [40.33, 19.78, -2.383], [37.02, 7.93, 1.611], [20.53, 11.83, -1.571]],
	"slovakia_arena": [[42.12, 21.98, -1.179], [80.38, 24.08, -2.999], [3.68, 24.48, -0.062], [60.49, 39.33, -1.644], [22.08, 9.18, 1.776], [25.03, 38.18, -1.512], [62.28, 10.62, 0.914], [43.8, 38.91, -1.464], [48.48, 9.17, 1.53], [61.34, 24.74, 0.927]],
	"aliso_viejo": [[37.73, 17.38, 1.712], [13.73, 11.33, -2.709], [54.98, 16.23, -0.153], [24.98, 22.23, 2.578], [26.78, 11.28, 0.871], [13.98, 22.48, 1.921], [34.08, 27.03, -1.571], [46.73, 22.33, 1.555]],
	"scor": [[22.68, 18.07, 0.122], [41.38, 11.28, -0.213], [8.12, 19.38, 1.562], [39.23, 22.48, 1.813], [14.73, 10.73, -1.404], [32.18, 15.08, 1.503], [15.83, 24.08, 0.347], [28.98, 21.53, 1.484]],
	"welkom": [[37.23, 22.53, 1.303], [75.28, 5.43, 2.414], [4.58, 5.28, 0.71], [67.12, 37.62, -1.999], [9.43, 35.68, -0.89], [52.03, 4.58, 1.571], [25.93, 4.58, 1.571], [27.38, 37.48, -1.571], [16.23, 19.33, 2.939], [75.23, 22.53, 3.142]],
	"huge_rc": [[45.33, 19.23, 2.475], [9.12, 32.88, -0.783], [68.78, 32.88, -2.398], [12.58, 6.08, 1.107], [68.67, 6.08, 2.39], [28.68, 29.93, 0.0], [59.53, 17.28, 0.41], [17.53, 22.73, -3.1], [36.88, 10.28, 2.396], [61.47, 26.62, 1.473]],
	"tunnel_approach": [[6.07, 11.23, 0.349], [11.65, 5.92, 1.222], [19.21, 6.62, 2.094], [23.87, 12.77, 2.967], [22.11, 20.58, -2.443], [7.65, 20.32, -0.698]],
	"hongyu": [[51.45, 31.75, -2.157], [10.5, 9.0, 0.785], [89.95, 9.7, 2.467], [10.85, 50.3, -0.767], [89.95, 48.9, -2.598], [35.35, 50.3, -0.872], [75.6, 29.3, 2.427], [19.95, 28.95, 1.19], [69.65, 50.3, -2.552], [41.65, 17.05, 2.034]],
	"trc_new": [[11.5, 22.58, 3.142], [12.6, 16.97, -0.961], [26.3, 12.82, 1.382], [34.0, 18.55, 1.11], [42.3, 27.46, -2.505], [50.6, 20.87, 3.023], [16.6, 26.24, -0.345]],
	"trc_old": [[37.4, 24.3, -2.35], [2.0, 11.7, 0.464], [61.1, 9.0, 2.551], [13.7, 34.5, -1.496], [60.8, 34.5, -2.514], [24.00, 23.00, -1.571], [43.1, 5.1, 1.651]],
	"homestead": [[4.48, 4.73, 0.369], [4.14, 23.84, -0.847], [4.82, 41.76, -0.858], [22.4, 24.68, 0.197], [35.76, 21.13, -0.395], [51.82, 22.15, -2.515], [58.84, 35.0, 1.765], [65.77, 41.09, -2.445], [64.5, 4.06, 2.423], [44.8, 10.48, -1.458], [15.47, 40.75, -2.637]],
	"takahashi": [[13.93, 8.98, -1.571], [18.81, 8.67, 0.785], [30.11, 7.15, -2.875], [13.62, 15.09, 0.322], [23.82, 11.73, 2.952], [28.58, 23.33, 3.142], [15.02, 37.07, 1.531], [14.23, 27.12, 0.989], [9.04, 43.18, -1.153]],
	# (behind the club's netting screens and the pit wall; the three on the infield, on chairs so the drivers see over them)
	"adur": [[88.15, 19.85, -2.939], [87.71, 7.73, 2.761], [52.15, 5.33, 1.145], [31.38, 8.12, 0.276], [58.5, 15.3, 2.96], [32.63, 26.47, -0.443], [43.8, 26.6, -0.616], [67.83, 26.12, -1.97], [58.83, 16.15, 0.203], [50.65, 27.02, -0.873]],
	"craigavon": [[63.6, 44.2, -3.111], [56.7, 16.75, 2.237], [34.3, 3.8, 1.513], [8.8, 20.9, 1.238], [2.45, 43.5, -0.076], [19.5, 57.6, -1.376]],
	"stalbans": [[17.0, 5.25, 1.571], [29.0, 5.0, 1.571], [38.0, 4.65, 2.002], [37.2, 12.7, -2.107], [32.35, 16.25, -2.371], [22.65, 25.8, -1.999], [15.4, 29.75, -1.502], [7.4, 22.4, -0.476], [5.65, 15.6, -0.072]],
	"bedold": [[22.9, 7.14, 1.283], [39.7, 13.31, 2.597], [53.5, 29.75, -2.615], [48.28, 22.89, -2.316], [26.73, 20.45, -1.987], [54.2, 19.35, 3.081], [32.6, 30.3, -1.711], [19.05, 30.62, -1.86], [3.25, 27.35, -0.708], [4.85, 11.7, 0.481]],
	"shmcc": [[5.17, 24.21, -0.786], [7.65, 10.23, 1.766], [13.94, 4.24, 1.729], [22.1, 10.9, 1.295], [28.82, 4.28, 1.869], [40.21, 4.91, 2.331], [43.28, 15.73, 2.789], [41.76, 26.36, -2.136]],
	"southend": [[31.42, 29.44, -2.275], [41.05, 21.6, -2.881], [40.3, 9.04, 2.811], [32.1, 2.42, 2.299], [19.8, 2.43, 1.556], [6.53, 5.29, 0.672], [2.43, 15.97, 0.002], [8.8, 28.16, -0.826]],
	"stonehaven": [[28.0, 39.0, -1.571], [12.8, 21.0, 2.996], [23.5, 4.78, 1.502], [37.6, 23.6, 2.476], [56.6, 4.88, 1.669], [60.0, 11.45, 1.985], [72.6, 21.6, -2.005], [43.4, 39.4, -1.46]],
	"coastal": [[39.75, 26.3, -2.563], [38.0, 12.35, 2.552], [39.8, 19.3, -3.115], [31.1, 9.5, 2.063], [25.5, 7.65, 1.675], [9.32, 21.35, -0.228], [12.1, 27.2, -0.745], [16.9, 6.7, 1.197]],
	"stannes": [[10.6, 50.5, -0.053], [21.4, 35.6, 0.272], [28.4, 22.0, 0.205], [55.8, 20.5, 2.865], [56.2, 35.4, 1.821], [76.0, 38.2, 2.601], [86.6, 45.8, 2.393], [93.4, 57.6, 3.035]],
	"wombwell": [[75.2, 56.1, -2.09], [84.1, 39.0, -3.142], [24.6, 32.65, 1.383], [32.4, 19.65, 0.832], [47.1, 19.0, 0.917], [66.0, 21.4, 1.571], [11.4, 47.4, 0.294], [36.3, 57.55, -1.219]],
	"brookland": [[2.19, 25.29, -0.278], [6.66, 4.12, 0.471], [28.3, 2.9, 1.571], [52.6, 2.79, 1.571], [81.1, 2.66, 1.571], [71.09, 31.47, -2.096]],
	"carlisle": [[14.0, 30.2, -1.883], [4.3, 7.1, 0.527], [45.0, 3.0, 2.279], [35.3, 28.7, -1.616], [26.8, 2.95, 1.821], [28.4, 29.7, -1.751]],
	"bedworth": [[5.45, 26.95, 0.265], [40.0, 34.75, -2.193], [20.05, 20.8, -0.294], [22.15, 6.25, 1.474], [40.35, 8.05, 2.378], [6.35, 7.25, 0.972], [25.15, 34.55, -0.759], [22.15, 34.5, -2.091], [6.1, 24.55, -0.627], [5.38, 23.35, -0.942]],
	"ulster": [[6.58, 21.6, -0.166], [15.0, 8.28, 0.894], [38.2, 6.8, 1.791], [58.5, 24.3, -2.852], [32.9, 29.95, -1.602]],
	"eastbourne": [[22.0, 28.05, -0.601], [4.95, 14.95, -0.046], [16.15, 6.38, 0.924], [29.05, 6.85, 1.208], [39.0, 6.95, 1.707], [49.0, 7.75, 2.334], [56.75, 15.8, 2.965], [58.2, 24.3, -2.89], [50.9, 29.6, -2.237], [43.6, 29.6, -1.941]],
	"stafford": [[62.95, 20.3, 2.993], [7.84, 32.72, -0.749], [33.03, 4.94, 1.536], [47.87, 6.44, 2.527], [62.95, 9.3, 2.832], [6.45, 5.42, 0.61], [56.4, 32.8, -2.354]],
	"wlrc": [[64.64, 41.5, -2.797], [64.64, 27.9, 2.989], [60.4, 17.31, 2.465], [46.8, 17.31, 1.957], [33.2, 17.31, 1.184], [19.6, 17.31, 0.693], [15.36, 27.9, 0.156], [15.36, 41.5, -0.395], [34.0, 38.55, 0.0, true]],
	"mendip": [[11.8, 13.97, 0.144], [27.08, 1.4, 1.562], [47.29, 8.21, 2.036], [65.63, 19.35, 2.315], [56.84, 34.09, -1.054], [41.44, 43.95, -3.086], [40.1, 65.18, 2.956], [22.99, 75.26, -1.498], [9.5, 59.06, -0.419], [17.6, 34.48, -0.733, true]],
	"aldershot": [[48.02, 32.15, -1.36], [65.81, 21.03, -3.035], [49.71, 7.47, 1.339], [26.19, 14.84, 1.269], [6.92, 26.59, -0.043], [26.2, 36.98, -1.582], [26.0, 23.2, -1.842, true], [25.9, 25.4, 2.133, true], [51.0, 21.5, -1.494, true], [50.4, 22.6, 1.786, true]],
	# (ten round the outside, evenly spaced behind the fences, none in front of the rostrum: Joe)
	"ashby": [[5.04, 20.53, 0.58], [11.16, 8.54, 0.64], [25.57, 0.92, 1.93], [32.32, 14.36, 3.11], [32.91, 27.59, 3.13], [32.94, 40.81, 3.13], [29.31, 55.18, -2.2], [14.16, 57.98, -1.23], [6.32, 45.43, -0.47], [1.42, 33.07, 0.12]],
	"cmcc": [[31.8, 29.45, 3.14], [31.0, 42.6, -1.8], [17.9, 42.51, -1.56], [4.57, 42.51, -1.56], [2.22, 30.45, -0.0], [2.19, 17.12, -0.0], [2.2, 3.79, -0.0], [14.04, 1.45, 1.57], [27.37, 1.45, 1.57], [31.8, 10.6, 3.14]],
	# (points 1 to 10: behind their fencing, 4, 5, 6 and 8 on chairs so the drivers see over them)
	"cotswold": [[4.5, 36.6, 0.0], [68.27, 9.21, 2.281], [7.83, 7.86, 0.94], [43.44, 34.93, 2.131, true], [25.73, 30.13, 1.008, true], [27.68, 30.13, 0.698, true], [39.75, 5.61, 1.66], [48.13, 26.93, 2.119, true], [70.1, 30.25, 2.697], [26.38, 45.46, -1.726]],
	"crystal_palace": [[3.32, 28.45, 0.06], [3.64, 12.89, 0.06], [14.05, 1.48, 1.46], [24.14, 12.63, 3.13], [23.39, 28.19, 3.13], [24.5, 43.74, 3.13], [24.15, 59.35, -3.09], [14.85, 70.7, -1.55], [2.22, 62.11, -0.2], [2.3, 46.42, 0.06]],
	# (at the ten drums with a white band in Joe's photos, as in track_drums.gd: the first two
	# are on the islands, on chairs, and the rest stand behind the tyres)
	"snetterton": [[28.2, 20.5, -1.57, true], [39.85, 27.0, -0.9, true], [5.2, 33.0, -0.6], [3.15, 18.95, 0.0], [3.15, 15.65, 0.0], [9.65, 2.95, 1.57], [26.55, 3.0, 1.57], [41.45, 3.6, 1.7], [49.2, 15.45, 3.14], [46.1, 32.3, -2.3]],
	# (points 1 to 8, at the club's numbered boards; 4 and 5 on chairs)
	"tibshelf": [[4.0, 40.75, 0.3], [2.15, 19.6, 0.0], [21.2, 5.5, 2.2], [15.88, 31.1, 2.3, true], [16.98, 31.4, 0.8, true], [32.3, 10.35, 2.3], [33.52, 31.2, 3.4], [27.5, 47.7, 3.6]],
}

static var _scene: PackedScene
static var _shadow_mat: StandardMaterial3D
static var _chair: ArrayMesh

class Person:
	var node: Node3D
	var head: Node3D
	var key := ""
	var livery := ""
	var yaw := 0.0
	var pitch := 0.0
	var phase := 0.0
	var along := 0.0 # (a driver) where on the rostrum, and
	var to := 0.0 # where they're going
	var fresh := true

	## Turns the head (not the feet) towards a place, about as fast as people do.
	func watch(target: Vector3, dt: float, time: float) -> void:
		var at := node.global_transform.affine_inverse() * target - head.position
		var want_yaw := clampf(atan2(-at.z, at.x), -1.15, 1.15)
		# (behind them: not round the back of the neck)
		var want_pitch := clampf(atan2(at.y, Vector2(at.x, at.z).length()) * 0.6, -0.32, 0.2) # (the eyes do the rest)
		var rate := 1.0 - exp(-7.0 * dt)
		yaw += (want_yaw - yaw) * rate
		pitch += (want_pitch - pitch) * rate
		head.rotation = Vector3(0, yaw, pitch)
		# Nobody stands quite still.
		node.rotation.x = sin(time * 0.7 + phase) * 0.006
		node.rotation.z = sin(time * 0.43 + phase * 2.0) * 0.005


var marshals: Array[Person] = []
var marshal_spots: Array = [] # {x, y} of each
var drivers := {} # key -> Person
var mechanics: Array[Person] = [] # the 1:5 cars', one a car: yours is the first
var time := 0.0
var outdoors := false
var _placement := {}
var _deck := 0.0
var _layout := "" # who was on the rostrum when it was last shared out


## placement and deck: the rostrum's. spots: marshals' {x, y, facing, height}.
func setup(placement: Dictionary, deck: float, outside: bool, spots: Array) -> void:
	_placement = placement
	_deck = deck
	outdoors = outside
	for i in spots.size():
		var s: Dictionary = spots[i]
		var p := _person(MARSHALS[i % MARSHALS.size()], i + 7, Color.WHITE, outside, true)
		if p == null:
			return
		p.node.position = Vector3(s.x, s.height, s.y)
		p.node.rotation.y = -float(s.facing)
		if s.get("seated", false):
			_sit(p, s)
		marshals.append(p)
		marshal_spots.append(s)


## The ones who refuel the 1:5 cars, each beside their car's box: [[x, y, facing], ...], yours first.
## always: all of them stand there the whole time; if not, the others only while a car's by (a person costs a VR
## headset more than most things do).
func set_mechanics(spots: Array, terrain, always: bool) -> void:
	_always = always
	if spots == _mechanic_spots:
		return
	_mechanic_spots = spots.duplicate(true)
	for m in mechanics:
		m.node.queue_free()
	mechanics.clear()
	for i in spots.size():
		var at: Array = spots[i]
		var m := _person(MARSHALS[(2 + i) % MARSHALS.size()], 23 + i, Color.WHITE, outdoors, true)
		if m == null:
			return
		m.node.position = Vector3(at[0], terrain.height_at(at[0], at[1]) - 0.01, at[1])
		m.node.rotation.y = -float(at[2])
		mechanics.append(m)


var _mechanic_spots: Array = []
var _always := true
const COMES := 7.0 # m from a car, for a mechanic who isn't there all the time


static func _nearest(at: Vector3, targets: Array) -> Vector3:
	var nearest := Vector3.INF
	for t: Vector3 in targets:
		if t.distance_squared_to(at) < nearest.distance_squared_to(at) or not nearest.is_finite():
			nearest = t
	return nearest


## cars: whose drivers are on the rostrum, as {key, livery, at: Vector3}.
## mine: where along it you stand, or null when nobody's watching from it.
## targets: every car on the track. spot: the marshal point being watched from.
func update(dt: float, cars: Array, mine, limit: float, targets: Array, spot: Dictionary) -> void:
	time += dt
	var keys: Array = cars.map(func(c) -> String: return c.key)
	for key in drivers.keys():
		if not keys.has(key):
			drivers[key].node.queue_free()
			drivers.erase(key)
	for i in cars.size():
		var c: Dictionary = cars[i]
		var p: Person = drivers.get(c.key)
		if p != null and p.livery != c.livery:
			p.node.queue_free()
			p = null
		if p == null:
			p = _person(DRIVERS[i % DRIVERS.size()], i, shirt(c.livery), false, false)
			if p == null:
				return
			p.livery = c.livery
			p.key = c.key
			drivers[c.key] = p
	_share_out(keys, mine, limit)
	var f: float = _placement.facing if not _placement.is_empty() else 0.0
	var ahead := FEET_OUTDOOR if outdoors else FEET_HALL
	for c in cars:
		var p: Person = drivers[c.key]
		p.along = p.to if p.fresh else move_toward(p.along, p.to, dt * 1.6)
		p.node.position = Vector3(_placement.x + cos(f) * ahead - sin(f) * p.along, _deck, _placement.y + sin(f) * ahead + cos(f) * p.along)
		p.node.rotation.y = -f
		p.watch(c.at, 10.0 if p.fresh else dt, time)
		p.fresh = false
	for i in mechanics.size() if not targets.is_empty() else 0:
		var m := mechanics[i]
		var car: Vector3 = targets[-1] if i == 0 else _nearest(m.node.position, targets) # (yours)
		m.node.visible = i == 0 or _always or car.distance_to(m.node.position) < COMES
		if m.node.visible:
			m.watch(car, dt, time)
	for i in marshals.size():
		var p := marshals[i]
		p.node.visible = spot.is_empty() or Vector2(spot.x - marshal_spots[i].x, spot.y - marshal_spots[i].y).length() > 0.8
		var nearest := Vector3(0, 0, 0)
		var best := INF
		for t: Vector3 in targets:
			var d := t.distance_squared_to(p.node.position)
			if d < best:
				best = d
				nearest = t
		if best < INF and p.node.visible:
			p.watch(nearest, dt, time)


## Everyone side by side, nearest the middle first, clear of where you are.
func _share_out(keys: Array, mine, limit: float) -> void:
	var layout := "%s %s %.2f" % [",".join(keys), mine != null, limit]
	if layout == _layout:
		if mine == null:
			return
		if not keys.any(func(k) -> bool: return absf(drivers[k].to - float(mine)) < TOO_CLOSE):
			return
	_layout = layout
	var at := places(keys.size(), mine, limit)
	for i in keys.size():
		drivers[keys[i]].to = at[i]


static func places(count: int, mine, limit: float) -> Array:
	if count == 0:
		return []
	var gap := APART
	var out: Array = []
	if mine == null:
		gap = minf(gap, 2.0 * limit / maxf(1.0, count - 1.0))
		for i in count:
			out.append((i - (count - 1) / 2.0) * gap)
		return out
	var s := float(mine)
	for attempt in 40:
		out = []
		for side: float in [-1.0, 1.0]:
			var k := 1
			while absf(s + side * k * gap) <= limit + 1e-6:
				out.append(s + side * k * gap)
				k += 1
		if out.size() >= count:
			break
		gap *= 0.95
	out.sort_custom(func(a: float, b: float) -> bool: return absf(a) < absf(b))
	while out.size() < count: # (a tiny rostrum)
		out.append(limit)
	out = out.slice(0, count)
	out.sort()
	return out


## Sits someone on a folding chair: the body's shader bends the legs, so all
## of them comes down by as much as their hips do.
func _sit(p: Person, s: Dictionary) -> void:
	var tall := p.node.scale.x
	p.node.position.y -= HIPS_DOWN * tall
	var body := p.node.get_child(0) as MeshInstance3D
	(body.material_override as ShaderMaterial).set_shader_parameter("seated", true)
	body.extra_cull_margin = 0.6
	if _chair == null:
		_chair = _make_chair()
	var chair := MeshInstance3D.new()
	chair.mesh = _chair
	chair.scale = Vector3.ONE * tall
	chair.position = Vector3(s.x, s.height, s.y)
	chair.rotation.y = -float(s.facing)
	add_child(chair)


## One mesh: a canvas seat and back on a black steel frame, facing +X.
static func _make_chair() -> ArrayMesh:
	var canvas := StandardMaterial3D.new()
	canvas.albedo_color = Color(0.035, 0.07, 0.16)
	canvas.roughness = 0.9
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.03, 0.03, 0.035)
	steel.roughness = 0.5
	var mesh := ArrayMesh.new()
	# each: size, middle, tilt
	for part in [[canvas, [[Vector3(0.44, 0.025, 0.46), Vector3(0.05, 0.37, 0), 0.0], [Vector3(0.025, 0.34, 0.46), Vector3(-0.215, 0.7, 0), 0.12]]],
			[steel, [[Vector3(0.025, 0.9, 0.025), Vector3(-0.19, 0.445, 0.24), 0.12], [Vector3(0.025, 0.9, 0.025), Vector3(-0.19, 0.445, -0.24), 0.12],
				[Vector3(0.025, 0.37, 0.025), Vector3(0.25, 0.185, 0.24), 0.0], [Vector3(0.025, 0.37, 0.025), Vector3(0.25, 0.185, -0.24), 0.0],
				[Vector3(0.46, 0.022, 0.022), Vector3(0.04, 0.35, 0.24), 0.0], [Vector3(0.46, 0.022, 0.022), Vector3(0.04, 0.35, -0.24), 0.0]]]]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for b in part[1]:
			var box := BoxMesh.new()
			box.size = b[0]
			st.append_from(box, 0, Transform3D(Basis(Vector3(0, 0, 1), b[2]), b[1]))
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, part[0])
	return mesh


## The colour a car's driver wears.
static func shirt(livery: String) -> Color:
	if CarVisual.LIVERY_BASES.has(livery):
		var c: Color = CarVisual.LIVERY_BASES[livery]
		return Color.from_hsv(c.h, c.s * 0.82, c.v * 0.68) # (cotton, not paint)
	return Color(SHIRTS[posmod(hash(livery), SHIRTS.size())])


func _person(who: String, seed_at: int, colour: Color, shadows: bool, marshal: bool) -> Person:
	if _scene == null:
		_scene = load("res://assets/people/people.glb") as PackedScene
	if _scene == null:
		return null
	var all := _scene.instantiate()
	var body := all.find_child(who + ("M" if marshal else ""), true, false).duplicate() as MeshInstance3D
	all.free()
	var about: Array = WHO[who]
	var p := Person.new()
	p.node = Node3D.new()
	p.node.scale = Vector3.ONE * float(about[3])
	body.transform = Transform3D.IDENTITY
	p.node.add_child(body)
	p.head = body.get_child(0)
	p.phase = seed_at * 1.7
	# The Christmas jumper comes out in December.
	var festive := who == "Joe" and not marshal and int(Time.get_date_dict_from_system().month) == 12
	var lift := 0.0 if outdoors else 0.07
	var clothes := ShaderMaterial.new()
	clothes.shader = load("res://assets/shaders/person_body.gdshader")
	clothes.set_shader_parameter("albedo", _picture("body_vest" if marshal else ("body_xmas" if festive else "body_albedo")))
	clothes.set_shader_parameter("bumps", _picture("body_normal"))
	clothes.set_shader_parameter("marks", _picture("body_orm"))
	clothes.set_shader_parameter("jumper", Color.WHITE if marshal or festive else colour)
	clothes.set_shader_parameter("trousers", Color(about[2]))
	clothes.set_shader_parameter("skin", Color(about[1]))
	clothes.set_shader_parameter("lift", lift)
	var face := ShaderMaterial.new()
	face.shader = load("res://assets/shaders/person_head.gdshader")
	face.set_shader_parameter("albedo", _picture("head_%s_albedo" % about[0]))
	face.set_shader_parameter("bumps", _picture("head_%s_normal" % about[0]))
	face.set_shader_parameter("lift", lift)
	body.material_override = clothes
	(p.head as MeshInstance3D).material_override = face
	for mi: MeshInstance3D in [body, p.head]:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not shadows:
		p.node.add_child(_soft_shadow())
	add_child(p.node)
	return p


static func _picture(called: String) -> Texture2D:
	return load("res://assets/people/%s.jpg" % called)


## The dark patch under someone's feet (the hall's lamps are all round, so
## that's all the shadow anyone has there).
static func _soft_shadow() -> MeshInstance3D:
	if _shadow_mat == null:
		var fade := Gradient.new()
		fade.offsets = [0.0, 0.35, 0.7, 1.0]
		fade.colors = [Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.42), Color(0, 0, 0, 0.12), Color(0, 0, 0, 0)]
		var tex := GradientTexture2D.new()
		tex.gradient = fade
		tex.width = 64
		tex.height = 64
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.albedo_texture = tex
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.75, 0.95)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = _shadow_mat
	mi.position = Vector3(0.02, 0.006, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- Where the marshals stand ---------------------------------------------------------

## builder: the HallBuilder.
## The track's own marshal points (ViewPoints.fit), or without any two along
## the far side from the rostrum and one at each end, where there's room.
static func hall_spots(points: Array, hall: Dictionary, rostrum: Dictionary, builder, length: float, width: float) -> Array:
	var own: Array = points.filter(func(p) -> bool: return p.kind == "marshal")
	if not own.is_empty():
		return own.map(func(p) -> Dictionary:
			var to := Vector2(clampf(p.x, length * 0.25, length * 0.75) - p.x, clampf(p.y, width * 0.25, width * 0.75) - p.y)
			return {"x": p.x, "y": p.y, "height": 0.0, "facing": to.angle() if to.length() > 0.01 else 0.0})
	var out: Array = []
	var ahead := Vector2(roundf(cos(rostrum.facing)), roundf(sin(rostrum.facing)))
	var right := Vector2(-ahead.y, ahead.x)
	var middle := Vector2(length, width) / 2.0
	# each: which way out from the middle, and how far along that side (0 to 1)
	for side in [[ahead, 0.27], [ahead, 0.73], [right, 0.5], [-right, 0.5]]:
		var away: Vector2 = side[0]
		var along := Vector2(absf(away.y), absf(away.x))
		var edge := middle + away * (middle.dot(away.abs()) + MARSHAL_OUT)
		for nudge: float in [0.0, 0.06, -0.06, 0.12, -0.12, 0.18, -0.18]:
			var at: Vector2 = edge + along * (float(side[1]) + nudge - 0.5) * Vector2(length, width).dot(along)
			if _room(at, hall, rostrum, builder):
				out.append({"x": at.x, "y": at.y, "height": 0.0, "facing": (-away).angle()})
				break
	return out


static func _room(at: Vector2, hall: Dictionary, rostrum: Dictionary, builder) -> bool:
	if at.x < hall.minX + 0.65 or at.x > hall.maxX - 0.65 or at.y < hall.minZ + 0.65 or at.y > hall.maxZ - 0.65:
		return false
	for pit: Transform3D in builder.pit_spots:
		var near := pit.affine_inverse() * Vector3(at.x, 0, at.y)
		if absf(near.x) < 1.3 and absf(near.z) < 0.75:
			return false
	for t in builder.placed_tables:
		var h := PitTables.half(t)
		if absf(at.x - t.x) < h.x + 0.32 and absf(at.y - t.y) < h.y + 0.32:
			return false
	var d := at - Vector2(rostrum.x, rostrum.y)
	var f := Vector2(cos(rostrum.facing), sin(rostrum.facing))
	return absf(d.dot(f)) > 1.1 or absf(d.dot(f.orthogonal())) > float(rostrum.span) / 2.0 + TrackGeometry.STEPS_RUN + 0.4


## Where they stand at an outdoor track (dir: its folder), facing the track.
static func outdoor_spots(dir: String, field, terrain) -> Array:
	return OUTDOOR_MARSHALS.get(dir.get_file(), []).map(func(p) -> Dictionary:
		var uphill := Vector2(field.at(p[0] + 0.5, p[1]) - field.at(p[0] - 0.5, p[1]), field.at(p[0], p[1] + 0.5) - field.at(p[0], p[1] - 0.5))
		return {"x": p[0], "y": p[1], "height": terrain.height_at(p[0], p[1]) - 0.01, "facing": float(p[2]) if p.size() > 2 else uphill.angle(), "seated": p.size() > 3 and bool(p[3])})

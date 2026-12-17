## The other drivers on the rostrum and the marshals round the track. Nobody
## real: tools/make_people.py made the figures (assets/models/people.glb), and
## who wears what is worked out here. Each is two meshes, the body and a head
## that turns to follow a car, so a full rostrum costs very little.
extends Node3D

const TrackGeometry = preload("res://scripts/track_geometry.gd")
const PitTables = preload("res://scripts/pit_tables.gd")
const CarVisual = preload("res://scripts/car_visual.gd")

const DRIVERS := ["Driver1", "Driver2", "Driver3", "Driver4"]
const MARSHALS := ["Marshal1", "Marshal2", "Marshal3"]

# What a figure can be made of: skin, lips and hair that go together...
const LOOKS := [["c98f70", "a8604f", "3a2a1e"], ["d9ab90", "b86a5e", "6b4a2c"], ["8a5a3e", "7a4638", "1c1612"],
	["d2a184", "b06a58", "7d5330"], ["b07a55", "94543f", "2a1d14"], ["5f3d2a", "54302a", "14100d"]]
## (which of them each figure can have)
const SUITS := {"Driver1": [0, 2, 4], "Driver2": [3, 1, 4], "Driver3": [1, 4, 5], "Driver4": [0, 4, 3],
	"Marshal1": [2, 0, 5], "Marshal2": [3, 1, 0], "Marshal3": [4, 0, 1]}
# ...and clothes.
const TROUSERS := ["2b3546", "3d4148", "22262e", "5a5244"]
const SHOES := ["d8d8d8", "3a3a3a", "2a2420"]
const EYES := ["3b2a1c", "3c5a70", "4a5a3a"]
const CAPS := ["15181d", "6e1a1a", "1c3350", "3a3d42"]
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
## Where they stand at the outdoor tracks (metres, as in track.json).
const OUTDOOR_MARSHALS := {
	"ashby": [[24.2, 14.5], [17.3, 22.0], [15.0, 42.2], [21.0, 50.8]],
	"cmcc": [[10.0, 8.7], [24.0, 9.0], [8.5, 24.5], [9.0, 33.5]],
	"crystal_palace": [[16.0, 9.5], [13.9, 34.0], [17.5, 41.0], [9.0, 58.0]],
	"snetterton": [[29.0, 20.0], [11.0, 9.0], [42.0, 26.0], [16.0, 24.0]],
	"tibshelf": [[14.5, 10.0], [15.0, 27.5], [26.5, 24.0], [21.0, 45.0]],
}

static var _scene: PackedScene
static var _shadow_mat: StandardMaterial3D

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
		var p := _person(MARSHALS[i % MARSHALS.size()], i + 1, Color(CAPS[(i + 2) % CAPS.size()]).lightened(0.12), outside)
		if p == null:
			return
		p.node.position = Vector3(s.x, s.height, s.y)
		p.node.rotation.y = -float(s.facing)
		marshals.append(p)
		marshal_spots.append(s)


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
			p = _person(DRIVERS[i % DRIVERS.size()], i, shirt(c.livery), false)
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


## The colour a car's driver wears.
static func shirt(livery: String) -> Color:
	if CarVisual.LIVERY_BASES.has(livery):
		var c: Color = CarVisual.LIVERY_BASES[livery]
		return Color.from_hsv(c.h, c.s * 0.82, c.v * 0.68) # (cotton, not paint)
	return Color(SHIRTS[posmod(hash(livery), SHIRTS.size())])


func _person(figure: String, seed_at: int, colour: Color, shadows: bool) -> Person:
	if _scene == null:
		_scene = load("res://assets/models/people.glb") as PackedScene
	if _scene == null:
		return null
	var all := _scene.instantiate()
	var source := all.find_child(figure, true, false) as MeshInstance3D
	var p := Person.new()
	p.node = Node3D.new()
	var body := source.duplicate() as MeshInstance3D
	all.free()
	body.transform = Transform3D.IDENTITY
	p.node.add_child(body)
	p.head = body.get_child(0)
	p.phase = seed_at * 1.7
	var marshal := MARSHALS.has(figure)
	var look: Array = LOOKS[SUITS[figure][(seed_at / 4) % 3]]
	var hair: String = look[2] if figure != "Driver4" else "8d8a86"
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/person.gdshader")
	var top := Color(["30343a", "50555c", "d8d8d2"][seed_at % 3]) if marshal else colour
	mat.set_shader_parameter("colours", [Color(look[0]), Color(hair), top, Color(TROUSERS[seed_at % TROUSERS.size()]), Color(SHOES[seed_at % SHOES.size()]),
		Color("c9f20a") if seed_at % 4 != 2 else Color("ff6a12"), Color("d8dcdc"), Color("1b1c1e"), Color("111111"),
		colour if marshal else Color(CAPS[seed_at % CAPS.size()]), Color(EYES[seed_at % EYES.size()]), Color(look[1])])
	mat.set_shader_parameter("lift", 0.0 if outdoors else 0.07)
	for mi: MeshInstance3D in [body, p.head]:
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not shadows:
		p.node.add_child(_soft_shadow())
	add_child(p.node)
	return p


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
		return {"x": p[0], "y": p[1], "height": terrain.height_at(p[0], p[1]) - 0.01, "facing": float(p[2]) if p.size() > 2 else uphill.angle()})

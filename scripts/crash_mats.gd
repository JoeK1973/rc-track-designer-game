## The Frome club's two crash mats (no other hall has them): side by side against the wall at the end of the
## straight, behind the perimeter (lib/crashMats.ts on the website is the same
## thing, but for the mesh).
extends RefCounted

const HallKind = preload("res://scripts/hall_kind.gd")
const HallMargins = preload("res://scripts/hall_margins.gd")
const PitTables = preload("res://scripts/pit_tables.gd")

const LONG := 2.0
const HIGH := 1.2
const THICK := 0.2
const SPARE := 0.04 # between them
## They lean back on the wall this much (radians).
const LEAN := 0.12
## How far they come out from where the gap ends (the steel columns).
const DEEP := 0.35


## The wall at the end of the straight: the one cars head for over the start
## line (dir), or the one opposite the rostrum when that's the rostrum's own
## or there's no start line. "" in a hall that has no mats.
static func side(rostrum: String, dir: Vector2, hall := "") -> String:
	if hall != HallKind.CLUB:
		return ""
	var ahead := ""
	if dir.length() > 0.001:
		if absf(dir.x) >= absf(dir.y):
			ahead = "right" if dir.x > 0.0 else "left"
		else:
			ahead = "bottom" if dir.y > 0.0 else "top"
	return HallMargins.OPPOSITE[rostrum] if ahead in ["", rostrum] else ahead


## Where they stand: {side, at (their middle along the wall, as the track's x
## or y), count}: level with the start line's middle, or as near as they go
## in the hall and clear of pit tables and the rostrum. One mat where there's
## no room for two, and none ({}) without room for that. margins: with room
## for the mats (HallMargins.with_mats); stand: the rostrum's placement;
## steps: how far its steps run.
static func spot(wall: String, centre, margins, rostrum: String, length: float, width: float, stand: Dictionary, tables: Array, steps: float) -> Dictionary:
	if wall == "":
		return {}
	var m := HallMargins.effective(margins, rostrum)
	var level := wall in ["top", "bottom"]
	var lo: float = -(m.left.gap if level else m.top.gap)
	var hi: float = length + m.right.gap if level else width + m.bottom.gap
	var face: float = {"top": -m.top.gap, "bottom": width + m.bottom.gap, "left": -m.left.gap, "right": length + m.right.gap}[wall]
	# What's in the way: [from, to] along the wall.
	var taken: Array = []
	for t in PitTables.placed(tables, margins, rostrum, length, width):
		var h := PitTables.half(t)
		if not PitTables.under_rostrum(t, stand, steps):
			_block(taken, level, face, Vector2(t.x, t.y), h)
	var along := stand.span / 2.0 + steps + 0.1 as float
	_block(taken, level, face, Vector2(stand.x, stand.y), Vector2(PitTables.ROSTRUM_HALF, along) if rostrum in ["left", "right"] else Vector2(along, PitTables.ROSTRUM_HALF))
	var want: float = (length if level else width) / 2.0
	if centre != null:
		want = centre.x if level else centre.y
	for count: int in [2, 1]:
		var half := (count * LONG + (count - 1) * SPARE) / 2.0
		if hi - lo < half * 2.0:
			continue
		var from := clampf(want, lo + half, hi - half)
		for i in int((hi - lo) / 0.05) + 1:
			for at: float in [from - i * 0.05, from + i * 0.05]:
				if at < lo + half - 1e-6 or at > hi - half + 1e-6:
					continue
				if not taken.any(func(t) -> bool: return at + half > t[0] + 1e-4 and at - half < t[1] - 1e-4):
					return {"side": wall, "at": at, "count": count}
	return {}


static func _block(taken: Array, level: bool, face: float, at: Vector2, half: Vector2) -> void:
	var out := absf((at.y if level else at.x) - face) - (half.y if level else half.x)
	if out < DEEP:
		var mid := at.x if level else at.y
		var h := half.x if level else half.y
		taken.append([mid - h, mid + h])


## Their outside, for the colliders: the ends of three walls (front and both
## ends) round the spot they stand, with walls r either side of them.
static func outline(where: Dictionary, margins, rostrum: String, length: float, width: float, r: float) -> Array:
	if where.is_empty():
		return []
	var m := HallMargins.effective(margins, rostrum)
	var wall: String = where.side
	var half: float = (where.count * LONG + (where.count - 1) * SPARE) / 2.0 - r
	var face: float = {"top": -m.top.gap, "bottom": width + m.bottom.gap, "left": -m.left.gap, "right": length + m.right.gap}[wall]
	var front := face + (DEEP - r) * (1.0 if wall in ["top", "left"] else -1.0)
	var p := [Vector2(where.at - half, face), Vector2(where.at - half, front), Vector2(where.at + half, front), Vector2(where.at + half, face)]
	if wall in ["left", "right"]:
		p = p.map(func(v: Vector2) -> Vector2: return Vector2(v.y, v.x))
	return [[p[0], p[1]], [p[1], p[2]], [p[2], p[3]]]


## One mat, its middle at the origin, LONG along x: a foam block in a vinyl
## cover, round at the edges, slightly plump and a bit creased.
static func mesh() -> ArrayMesh:
	var h := Vector3(LONG, HIGH, THICK) / 2.0
	var r := 0.035
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for axis in 3:
		for way: float in [1.0, -1.0]:
			var us := _steps(h[(axis + 1) % 3], r)
			var vs := _steps(h[(axis + 2) % 3], r)
			var point := func(i: int, j: int) -> Vector3:
				var p := Vector3.ZERO
				p[axis] = h[axis] * way
				p[(axis + 1) % 3] = us[i]
				p[(axis + 2) % 3] = vs[j]
				var core := p.clamp(-(h - Vector3.ONE * r), h - Vector3.ONE * r)
				p = core + (p - core).normalized() * r
				var fx := 1.0 - pow(p.x / h.x, 2.0)
				var fy := 1.0 - pow(p.y / h.y, 2.0)
				var crease := sin(p.x * 9.0 + p.y * 5.0 + sin(p.y * 7.0) * 1.3) + 0.6 * sin(p.x * 4.0 - p.y * 11.0 + 1.0)
				p.z += p.z / h.z * maxf(0.0, fx * fy) * (0.012 + 0.008 * crease)
				return p
			for i in us.size() - 1:
				for j in vs.size() - 1:
					var q := [point.call(i, j), point.call(i + 1, j), point.call(i + 1, j + 1), point.call(i, j + 1)]
					for k: int in ([0, 2, 1, 0, 3, 2] if way > 0.0 else [0, 1, 2, 0, 2, 3]):
						st.add_vertex(q[k])
	st.generate_normals()
	return st.commit()


static func _steps(half: float, r: float) -> Array:
	var out: Array = []
	for f: float in [0.0, 0.3, 0.65]:
		out.append(-half + r * f)
	var flat := half - r
	var n := maxi(2, int(flat / 0.04))
	for i in n + 1:
		out.append(-flat + 2.0 * flat * i / n)
	for f: float in [0.65, 0.3, 0.0]:
		out.append(half - r * f)
	return out

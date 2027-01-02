## Mini-sectors, so that a lap has to go all the way round. Gates stand across the
## lane every few metres along the racing line, and a lap only counts once the car has
## driven through every one of them in order. Miss one and the lap's cut, until the car
## goes back for it: the marshal puts it on the racing line at the last gate it did pass.
##
## A gate reaches out to the barriers either side. Where there's nothing to stop it (an
## outdoor track's grass, or open carpet) it goes a little way past the racing surface: only
## just on the inside of a bend, where that's a short cut, and well over on the outside, where
## it's only a slow way round. It never reaches into another part of the lap.
##
## build() is slow enough to want a thread (with the racing line's). The rest is for the
## physics steps.
extends RefCounted

## How far apart they are, about (m): indoors, and on the outdoor tracks' longer laps.
const EVERY := 2.5
const EVERY_OUTDOORS := 4.0
const START_CLEAR := 1.2 # none closer than this to the start line, which is the last gate
const STEP := 0.05
## The furthest a gate goes either side of the line (m): well past the widest tarmac there is, so
## that running wide on it is never a cut (at West London there's 10.5 m of it beside the line).
const REACH := 11.0
## Past the edge of the racing surface: on the inside of a bend, on a straight, and outside.
const INSIDE := 0.7 # (a kerb and a bit)
const STRAIGHT := 1.0
const OUTSIDE := 2.5
const INDOORS := 0.4 # indoors it's a flexible barrier there, which cars ride over: that much of those
const BEND := 0.08 # 1/m: straighter than this is a straight
const BEHIND := 1.0 # m: a car put down no further back than this from the last gate is still at it
const MOST_STEP := 0.5 # m: a car that's moved further than this in a step was put there

var ok := false
var points := PackedVector2Array() # the racing line
var start := 0 # its first point past the start line
var at := PackedInt32Array() # each gate's point on the line
var ends := PackedVector2Array() # each gate's two ends, left then right
var ways := PackedVector2Array() # the way the race goes through it
var thirds := PackedInt32Array() # the gates that end sectors 1 and 2 (the start line ends 3)

## The lap so far: how many gates the car's been through, and whether it's gone through a
## later one without the next.
var done := 0
var cut := false

## Gates across a pit lane too, for the part of the lap it goes past: gate: [end, end, way].
var pit := {}

var _along := PackedFloat32Array() # how far round the lap each point is from the start line (m)
var _length := 0.0
var _outdoors := false
var _walls := PackedVector2Array() # what stops a car: both ends of each barrier


## line: the racing line (AiDriver.RacingLine); field: the distance to the barriers, or to the
## edge of an outdoor track's surface (LaneLine); b: the built track, for its start line.
func build(line, field, b, outdoors: bool) -> void:
	ok = false
	at.clear()
	ends.clear()
	ways.clear()
	thirds.clear()
	points = line.points
	_outdoors = outdoors
	_walls.clear()
	for k in range(0, b.segments.size(), 5):
		_walls.append(Vector2(b.segments[k], b.segments[k + 1]))
		_walls.append(Vector2(b.segments[k + 2], b.segments[k + 3]))
	var n := points.size()
	if not line.ok or n < 20 or not b.has_start_line:
		return
	start = _start_point(b)
	_along.resize(n)
	var gone := 0.0
	for k in n:
		var i := (start + k) % n
		_along[i] = gone
		gone += points[i].distance_to(points[(i + 1) % n])
	_length = gone
	# (in threes, so that there's one exactly a third and two thirds of the way round)
	var count := 3 * maxi(2, roundi(_length / (EVERY_OUTDOORS if outdoors else EVERY) / 3.0))
	var apart := _length / count
	var next := 1
	for k in n:
		var i := (start + k) % n
		if next >= count:
			break
		if _along[i] < next * apart:
			continue
		if next == count / 3 or next == count * 2 / 3:
			thirds.append(at.size())
		next += 1
		if _along[i] < START_CLEAR or _length - _along[i] < START_CLEAR:
			continue
		var way := _way(i)
		var left := Vector2(way.y, -way.x)
		var bend := _bend(i)
		at.append(i)
		ways.append(way)
		ends.append(points[i] + left * _reach(field, i, left, bend < -BEND, bend > BEND))
		ends.append(points[i] - left * _reach(field, i, -left, bend > BEND, bend < -BEND))
	ok = at.size() >= 3


## A pit lane (pits.gd): going down it instead does those gates too, so refuelling isn't a cut.
## b: the built track, as the start line may be on the way.
func add_pit_lane(pits, b) -> void:
	pit.clear()
	if not ok or pits == null:
		return
	var lane: PackedVector2Array = pits.lane
	var enter := _along[_nearest(lane[0])]
	var span := fposmod(_along[_nearest(lane[-1])] - enter, _length)
	# How far down the lane each point is, and where it passes the start line.
	var far := PackedFloat32Array([0.0])
	var c := Vector2(b.line_cx, b.line_cy)
	var d := Vector2(b.line_dx, b.line_dy)
	var line_at := -1.0
	for i in range(1, lane.size()):
		var was := (lane[i - 1] - c).dot(d)
		var now := (lane[i] - c).dot(d)
		var step := lane[i - 1].distance_to(lane[i])
		if was < 0.0 and now >= 0.0:
			line_at = far[-1] + step * was / (was - now)
		far.append(far[-1] + step)
	var to_line := fposmod(-enter, _length) # (the lap's own way to the line)
	for k in at.size():
		var gone := fposmod(_along[at[k]] - enter, _length)
		if gone > span:
			continue
		var want := gone / span * far[-1]
		if line_at >= 0.0 and to_line < span:
			want = gone / to_line * line_at if gone < to_line else line_at + (gone - to_line) / (span - to_line) * (far[-1] - line_at)
		var i := 0
		while i < lane.size() - 2 and far[i + 1] < want:
			i += 1
		var way := (lane[i + 1] - lane[i]).normalized()
		var p := lane[i] + way * (want - far[i])
		var side: Vector2 = way.orthogonal() * pits.wide
		pit[k] = [p + side, p - side, way]


## The line's first point past the start line, where it goes through it.
func _start_point(b) -> int:
	var n := points.size()
	var c := Vector2(b.line_cx, b.line_cy)
	var d := Vector2(b.line_dx, b.line_dy)
	var best := 0
	var nearest := INF
	for i in n:
		var was := points[(i - 1 + n) % n]
		if (points[i] - c).dot(d) >= 0.0 and (was - c).dot(d) < 0.0:
			var off := points[i].distance_squared_to(c)
			if off < nearest:
				nearest = off
				best = i
	return best


func _way(i: int) -> Vector2:
	var n := points.size()
	return (points[(i + 2) % n] - points[(i - 2 + n) % n]).normalized()


## How tightly the line bends about there (1/m): right (+) or left (-).
func _bend(i: int) -> float:
	var n := points.size()
	var k := 1
	var span := 0.0
	while span < 0.6 and k < n / 8:
		span += points[(i + k - 1) % n].distance_to(points[(i + k) % n])
		k += 1
	return angle_difference(_way((i - k + n) % n).angle(), _way((i + k) % n).angle()) / maxf(0.1, 2.0 * span)


## How far a gate goes from the line that way.
func _reach(field, i: int, dir: Vector2, inside: bool, outside: bool) -> float:
	var spare := (INSIDE if inside else (OUTSIDE if outside else STRAIGHT)) * (1.0 if _outdoors else INDOORS)
	var from := points[i]
	var near := _walls_near(from)
	var wall := _wall_at(from, dir, near)
	var r := STEP
	var over := 0.0 # how far it's gone past the racing surface
	while r < REACH:
		var p := from + dir * r
		var on: bool = field.at(p.x, p.y) > 0.0
		if r >= wall and (on or not _outdoors):
			break
		if not on or (over > 0.0 and not _outdoors):
			over += STEP
			if over > spare:
				break
		elif over > 0.0:
			break # (track again: another lane)
		if not _ours(field, i, p, r, near):
			break
		r += STEP
	return maxf(r, 0.15)


## Whether this part of the lap is still the nearest one to p, r from the line. Another lane
## doesn't matter, however near it is, if there's a barrier or (from the tarmac) a kerb or grass
## before it: near is the barriers about there.
func _ours(field, i: int, p: Vector2, r: float, near: PackedVector2Array) -> bool:
	var n := points.size()
	var closer := r * r * 0.98
	var here := _along[i]
	for k in range(0, n, 3):
		if points[k].distance_squared_to(p) < closer:
			var gap := absf(_along[k] - here)
			if minf(gap, _length - gap) > r * 1.7 + 0.5 and not _between(field, p, points[k], near):
				return false
	return true


## The barriers a gate from there could have anything to do with.
func _walls_near(from: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(0, _walls.size(), 2):
		if Geometry2D.get_closest_point_to_segment(from, _walls[k], _walls[k + 1]).distance_to(from) < REACH * 2.0:
			out.append(_walls[k])
			out.append(_walls[k + 1])
	return out


func _between(field, a: Vector2, b: Vector2, near: PackedVector2Array) -> bool:
	if field.at(a.x, a.y) > 0.0:
		var steps := ceili(a.distance_to(b) / 0.1)
		for s in range(1, steps):
			var p := a.lerp(b, float(s) / steps)
			if field.at(p.x, p.y) <= 0.0:
				return true
	for k in range(0, near.size(), 2):
		if Geometry2D.segment_intersects_segment(a, b, near[k], near[k + 1]) != null:
			return true
	return false


## How far it is to the first barrier that way.
func _wall_at(from: Vector2, dir: Vector2, near: PackedVector2Array) -> float:
	var out := INF
	for k in range(0, near.size(), 2):
		var hit = Geometry2D.segment_intersects_segment(from, from + dir * REACH, near[k], near[k + 1])
		if hit != null:
			out = minf(out, from.distance_to(hit))
	return out


# --- The lap --------------------------------------------------------------------

## A lap begins at the start line.
func begin() -> void:
	done = 0
	cut = false


## Or somewhere past it (a grid's front rows, or a lap already under way): the gates behind
## the car are taken as done.
func begin_at(p: Vector2) -> void:
	cut = false
	done = _behind(_along[_nearest(p)]) if ok else 0


## The car's moved from one place to another. True when that's just cut the lap.
func moved(from: Vector2, to: Vector2) -> bool:
	if not ok or from == to or from.distance_squared_to(to) > MOST_STEP * MOST_STEP:
		return false
	var count := at.size()
	while done < count and _through(done, from, to):
		done += 1
		cut = false
	if cut:
		return false
	# Through a later one? (Not one from the end of the lap: that's just behind the line.)
	for k in range(done + 1, mini(count, done + 1 + maxi(2, count * 2 / 3))):
		if _through(k, from, to):
			cut = true
			return true
	return false


## How many of the lap's three sectors the car's finished, but for the last.
func sectors() -> int:
	var n := 0
	for k in thirds:
		if done > k:
			n += 1
	return n


## Whether the car's been all the way round.
func round() -> bool:
	return not ok or done >= at.size()


## Where the marshal puts a car that would otherwise go back to p: null if that's in the
## mini-sector it's in (or just behind), else the last gate it passed: {x, y, heading}. However it got somewhere
## else, forwards or back, that's as far round as it's really driven. field: what's track (LaneLine), as
## the nearest part of the line may be another lane's, over a kerb or a barrier from it.
func back_to(p: Vector2, field = null):
	if not ok:
		return null
	if not cut:
		var from := 0.0 if done == 0 else _along[at[done - 1]]
		var to := _length if done >= at.size() else _along[at[done]]
		var by: int = _nearest(p) if field == null else field.line_by(points, p)
		var gone := fposmod(_along[by] - from, _length) if by >= 0 else _length / 2.0
		if gone <= to - from + 0.2 or gone > _length - BEHIND:
			return null
	# (just past it, so it isn't there to do again)
	var i := start if done == 0 else at[done - 1]
	i = (i + 2) % points.size()
	return {"x": points[i].x, "y": points[i].y,
		"heading": _way(i).angle() if field == null else field.facing(points, points[i], i, field.FAR_OUTDOORS if _outdoors else field.FAR)}


## The marshal's put the car down at p. If that's just past the next gate, it's been through it
## (or it'd be one it had missed).
func put_at(p: Vector2) -> void:
	if not ok or cut or done >= at.size():
		return
	var i := at[done]
	if (p - points[i]).dot(ways[done]) > -0.02 and p.distance_to(points[i]) < 0.6:
		done += 1


func _through(k: int, from: Vector2, to: Vector2) -> bool:
	if _crossed(ends[k * 2], ends[k * 2 + 1], ways[k], from, to):
		return true
	return pit.has(k) and _crossed(pit[k][0], pit[k][1], pit[k][2], from, to)


static func _crossed(a: Vector2, b: Vector2, way: Vector2, from: Vector2, to: Vector2) -> bool:
	var before := (from - a).dot(way)
	var after := (to - a).dot(way)
	if before > 0.0 or after <= 0.0: # (it has to start behind the gate and finish past it)
		return false
	var p := from.lerp(to, before / (before - after))
	var across := (p - a).dot(b - a) / (b - a).length_squared()
	return across >= 0.0 and across <= 1.0


func _nearest(p: Vector2) -> int:
	var best := 0
	var off := INF
	for i in points.size():
		var d := points[i].distance_squared_to(p)
		if d < off:
			off = d
			best = i
	return best


func _behind(gone: float) -> int:
	var n := 0
	while n < at.size() and _along[at[n]] <= gone:
		n += 1
	return n

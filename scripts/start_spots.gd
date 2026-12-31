## Where cars start, as at a real club meeting (the same rules as the
## website's startSpots.ts):
##   - Qualifying (and seeding), open practice and timed sessions: a heat
##     (up to 8) lines up in rows of three behind the start line the track's
##     designer drew (or, on older tracks with only an arrow, a release line
##     at the exit of the corner before the timing line): the front row
##     10 cm behind it, the next 10 cm behind them. Cars are sent
##     off one at a time; each car's own run starts when it first crosses
##     the timing line.
##   - Finals (and every other race): the track's own grid, placed in the
##     designer or painted on it (its grid_marks). Without one, a grid past
##     the timing line, each car 1.5 m behind the one ahead, alternating
##     sides, the back of the grid just past the line and pole furthest
##     forward.
## Both follow the lane the timing line sits in, by walking along the middle
## of it in the barrier distance field, so they work on any track.
extends RefCounted

const STEP := 0.05 # m, the lane walk's step
const CAR_LENGTH := 0.41
const BIG_LENGTH := 0.95 # the 1:5 car, nose to wing
const ROW_SIZE := 3 # qualifying cars side by side
const FRONT_ROW_GAP := 0.1 # m from the release line to the front row's noses
const ROW_GAP := 0.1 # m between qualifying rows
const GRID_GAP := 1.5 # m between grid slots along the straight
const GRID_MIN_GAP := 0.6
const GRID_BACK := 0.9 # m past the timing line for the last grid slot
const RELEASE_SECONDS := 1.0 # between cars leaving the queue


## The middle of the lane from start along dir: up to length metres, or until
## it gets too tight. An Array of [Vector2 position, Vector2 direction],
## one every STEP.
static func lane_path(field, start: Vector2, dir: Vector2, length: float) -> Array:
	var p := start
	var d := dir.normalized()
	var out: Array = [[p, d]]
	var e := 0.04
	var travelled := 0.0
	while travelled < length:
		var q := p + d * STEP
		# Drift toward the middle of the lane (up the distance field's slope,
		# across the way we're going), which also turns the walk round bends.
		var g := Vector2(field.at(q.x + e, q.y) - field.at(q.x - e, q.y), field.at(q.x, q.y + e) - field.at(q.x, q.y - e)) / (2.0 * e)
		var n := Vector2(-d.y, d.x)
		q += n * clampf(g.dot(n) * 0.02, -0.02, 0.02)
		if field.at(q.x, q.y) < 0.12:
			break
		d = (q - p).normalized()
		p = q
		travelled += STEP
		out.append([p, d])
	return out


## How far along path before it has turned more than max_turn (radians) from
## its first direction.
static func _straight_length(path: Array, max_turn: float) -> float:
	var d0: Vector2 = path[0][1]
	for i in path.size():
		if absf(d0.angle_to(path[i][1])) > max_turn:
			return i * STEP
	return (path.size() - 1) * STEP


static func _at(path: Array, s: float) -> Array:
	return path[clampi(roundi(s / STEP), 0, path.size() - 1)]


static func _line_centre(built) -> Vector2:
	return Vector2((built.line_ax + built.line_bx) / 2.0, (built.line_ay + built.line_by) / 2.0)


## Qualifying: count poses ({x, y, heading}) in rows of three, in the order
## they're sent off (front row first). big: 1:5 cars, in pairs, or one behind
## another where the lane's too narrow for that.
static func queue_poses(field, built, count: int, big := false, abreast := 2) -> Array:
	var fwd := Vector2(built.line_dx, built.line_dy)
	var size := abreast if big else ROW_SIZE
	var car_length := BIG_LENGTH if big else CAR_LENGTH
	var rows := ceili(count / float(size))
	var own: float = built.release_back
	var from := _line_centre(built)
	if not built.release_line.is_empty(): # (a line off the lap: back from there)
		from = Vector2(built.release_line[0], built.release_line[1])
		fwd = Vector2.from_angle(built.release_line[2])
		own = 0.0
	var back := lane_path(field, from, -fwd, maxf(own, 2.0) + 1.0 + rows * (car_length + ROW_GAP))
	var length := (back.size() - 1) * STEP
	# The release line: the track's own (a painted line), or where the lane
	# comes out of the corner before the timing line, 1 to 2.5 m back.
	var release := clampf(_straight_length(back, deg_to_rad(25.0)) - 0.3, minf(1.0, length), 2.5)
	if own >= 0.0:
		release = minf(own, length)
	var out: Array = []
	for i in count:
		var row := i / size
		var s := release + FRONT_ROW_GAP + car_length / 2.0 + row * (car_length + ROW_GAP)
		var step: Array = _at(back, s)
		var p: Vector2 = step[0]
		var d: Vector2 = -(step[1] as Vector2)
		var n := Vector2(-d.y, d.x)
		var across: float = [1.0, 0.0, -1.0][i % ROW_SIZE] if not big else ([1.0, -1.0][i % 2] if abreast == 2 else 0.0)
		var pose = null
		for spacing in ([0.3, 0.25] if big else [0.26, 0.22]):
			var q: Vector2 = p + n * across * spacing
			if field.at(q.x, q.y) > (0.22 if big else 0.11):
				pose = {"x": q.x, "y": q.y, "heading": d.angle()}
				break
		if pose == null and big and abreast == 2:
			return queue_poses(field, built, count, true, 1)
		if pose == null:
			# Too tight for three abreast here: as close as the barriers allow.
			pose = field.marshal_pose(p.x, p.y, d.angle(), [d.x, d.y])
		out.append(pose)
	return out


## Straight on from start along dir, turning only where a barrier is coming up
## (lane_path heads for the middle of the lane, which a grid off to one side
## shouldn't). As lane_path's: up to length metres, or until it's too tight.
static func _path_back(field, start: Vector2, dir: Vector2, length: float) -> Array:
	var p := start
	var d := dir.normalized()
	var out: Array = [[p, d]]
	for i in floori(length / STEP):
		var look := p + d * 0.5
		if field.at(look.x, look.y) < 0.3:
			var l := p + d.rotated(-0.4) * 0.5
			var r := p + d.rotated(0.4) * 0.5
			d = d.rotated(0.1 if field.at(r.x, r.y) > field.at(l.x, l.y) else -0.1)
		p += d * STEP
		if field.at(p.x, p.y) < 0.12:
			break
		out.append([p, d])
	return out


## The designer's grid positions, pole first. With more cars than positions
## the rest line up behind the last one, as far apart as the last two are;
## fewer poses than count if there's no room for that.
static func _placed_poses(field, marks: Array, count: int) -> Array:
	var out: Array = []
	for i in mini(count, marks.size()):
		var g: Array = marks[i]
		var h := float(g[2])
		if field.at(g[0], g[1]) > 0.09:
			out.append({"x": float(g[0]), "y": float(g[1]), "heading": h})
		else: # on top of a barrier
			out.append(field.marshal_pose(float(g[0]), float(g[1]), h, [cos(h), sin(h)]))
	if count <= marks.size():
		return out
	var last: Dictionary = out[-1]
	var at := Vector2(last.x, last.y)
	var gap := GRID_GAP
	if out.size() > 1:
		gap = clampf(at.distance_to(Vector2(out[-2].x, out[-2].y)), GRID_MIN_GAP, GRID_GAP)
	var back := _path_back(field, at, -Vector2(cos(last.heading), sin(last.heading)), (count - out.size()) * gap + STEP)
	for k in range(1, count - marks.size() + 1):
		if k * gap > (back.size() - 1) * STEP:
			break
		var step: Array = _at(back, k * gap)
		out.append({"x": step[0].x, "y": step[0].y, "heading": (-(step[1] as Vector2)).angle()})
	return out


## A finals grid for count cars just past the timing line; empty if the
## straight is too short for one (the caller then grids behind the line).
static func grid_poses(field, built, count: int) -> Array:
	if built.own_grid:
		var placed := _placed_poses(field, built.grid_marks, count)
		if placed.size() == count:
			return placed
	if not built.own_grid and built.grid_marks.size() >= count:
		# The track's own painted grid.
		# (a layout's barrier may be on one)
		return _placed_poses(field, built.grid_marks, count)
	var fwd := Vector2(built.line_dx, built.line_dy)
	var path := lane_path(field, _line_centre(built), fwd, 10.0)
	var usable := _straight_length(path, deg_to_rad(20.0)) - 0.5
	if usable < 1.2:
		return []
	var pole := minf(usable, GRID_BACK + (count - 1) * GRID_GAP)
	var gap := 0.0 if count < 2 else minf(GRID_GAP, (pole - GRID_BACK) / (count - 1))
	if count > 1 and gap < GRID_MIN_GAP:
		return []
	var out: Array = []
	for i in count:
		var step: Array = _at(path, pole - i * gap)
		var p: Vector2 = step[0]
		var d: Vector2 = step[1]
		var n := Vector2(-d.y, d.x)
		var side := 1.0 if i % 2 == 0 else -1.0
		var pose = null
		for lateral in [0.3, 0.2, 0.12]:
			var q: Vector2 = p + n * side * lateral
			if field.at(q.x, q.y) > 0.13:
				pose = {"x": q.x, "y": q.y, "heading": d.angle()}
				break
		if pose == null:
			pose = {"x": p.x, "y": p.y, "heading": d.angle()} if field.at(p.x, p.y) > 0.11 else field.marshal_pose(p.x, p.y, d.angle(), [d.x, d.y])
		out.append(pose)
	return out

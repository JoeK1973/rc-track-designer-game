## Port of components/drive/trackGeometry.ts.
##
## Converts a Track Designer layout into 2D collision shapes and start/finish
## information. Track coordinates are metres: x 0 → trackLength (left → right),
## y 0 → trackWidth (top → bottom). The 3D scene maps x → world X and
## y → world Z (Y up), the same as the web sim.
##
## Colliders are kept as flat 64-bit float arrays (Godot's Vector2 is 32-bit;
## the web sim works in doubles):
##   segments: [ax, ay, bx, by, r, ...]   circles: [cx, cy, r, ...]
extends RefCounted

const StartSpots = preload("res://scripts/start_spots.gd")

const HallMargins = preload("res://scripts/hall_margins.gd")
const PitTables = preload("res://scripts/pit_tables.gd")
const HallKind = preload("res://scripts/hall_kind.gd")
const CrashMats = preload("res://scripts/crash_mats.gd")
const ArcPiece = preload("res://scripts/arc_piece.gd")
const FlexPiece = preload("res://scripts/flex_piece.gd")
const FloorPiece = preload("res://scripts/floor_piece.gd")
const HallBoards = preload("res://scripts/hall_boards.gd")

const PIPE_RADIUS := 0.033
const OVAL_LOOP_RADIUS := 0.075
const MARKER_RADIUS := 0.15
## Each foot of the timing board's tripod, where it stands on the track.
const FOOT_RADIUS := 0.035
## The perimeter is 100 mm square downpipe, its outside along the track's edges.
const FENCE_RADIUS := 0.05
## The hall's walls: solid for cars that get over the perimeter. (This radius
## is how CarPhysics knows something's too tall to climb.)
const WALL_RADIUS := 0.04
## The steps at each end of the rostrum: how far they run, and the room they need.
const STEPS_RUN := 1.0
## From the middle of the rostrum to its front, banner and all (and its back).
const ROSTRUM_FRONT := 0.685
const STEPS_ROOM := 1.05
## Which side of the track is on the right of drivers on a rostrum there.
const RIGHT_OF := {"top": "left", "bottom": "right", "left": "bottom", "right": "top"}


class Built:
	var segments := PackedFloat64Array()
	var circles := PackedFloat64Array()
	## Rendering: Array of {a: Vector2, b: Vector2, oval: bool, length: float};
	## a curve is several, one after another, with the same `curve` number,
	## and a flexible barrier the same with a `flex` one.
	var pipes: Array = []
	## Tape on the floor (rendering only), masking and orange: a PackedVector2Array each.
	var tapes: Array = []
	var orange_tapes: Array = []
	## Low white straights, [from, to] (Vector2), and bot dots, a curve's among them:
	## {c: Vector2, r, colour: "orange"|"green"}. Cars don't feel either.
	var lows: Array = []
	var dots: Array = []
	## Corner markers (rendering, and bumps for the physics): Array of
	## {c: Vector2, colour: "yellow"|"red"}
	var markers: Array = []

	## The flexible barriers, which cars ride over: x1, y1, x2, y2 for each short
	## piece of them (TrackColliders' strips).
	var strips := PackedFloat64Array()

	## What a careful driver keeps off: the barriers, the flexible ones, and the low
	## straights and dots that mark the track's edge.
	func edges() -> PackedFloat64Array:
		var out := segments.duplicate()
		for k in range(0, strips.size(), 4):
			out.append_array([strips[k], strips[k + 1], strips[k + 2], strips[k + 3], FlexPiece.FLEX_WIDE / 2.0])
		for l in lows:
			out.append_array([l[0].x, l[0].y, l[1].x, l[1].y, FloorPiece.LOW_WIDE / 2.0])
		for d in dots:
			out.append_array([d.c.x, d.c.y, d.c.x, d.c.y, d.r])
		return out

	## The markers' centres as x, y pairs (TrackColliders' bumps).
	func bumps() -> PackedFloat64Array:
		var out := PackedFloat64Array()
		for m in markers:
			out.append_array([m.c.x, m.c.y])
		return out
	var start_x := 0.0
	var start_y := 0.0
	var start_heading := 0.0
	## Where qualifying cars line up, in metres back along the lane from the
	## start line (a track's own release line); negative: found by StartSpots.
	var release_back := -1.0
	## The middle of that line and the way cars face at it, [x, y, heading], where it isn't
	## on the lap itself (South Hants: behind the small island). Empty: it is.
	var release_line: Array = []
	## A track's own painted finals grid, pole first: [x, y, heading] each.
	var grid_marks: Array = []
	## That grid is past the start line, too far round for the side of the line to tell.
	var grid_ahead := false
	## Or it's before the line, though on its far side as the crow flies.
	var grid_behind := false
	## The wall the crash mats are at, and where (CrashMats.spot; {}: no room).
	var mats_side := ""
	var mats := {}
	## The grid was placed in the designer (GRID positions), not part of the scenery.
	var own_grid := false
	var has_start_line := false
	## Start line ends, race direction (unit) and centre.
	var line_ax := 0.0
	var line_ay := 0.0
	var line_bx := 0.0
	var line_by := 0.0
	var line_dx := 0.0
	var line_dy := 0.0
	var line_cx := 0.0
	var line_cy := 0.0

	func segment_count() -> int:
		return segments.size() / 5

	func circle_count() -> int:
		return circles.size() / 3


## A track's own start / timing line, as saved ({a: {x, y}, b: {x, y}} in
## metres), or null if it isn't a usable one. Cars cross it heading to the
## left of a -> b (on the designer's plan, with y down).
static func clean_start_line(v):
	if not (v is Dictionary) or not (v.get("a") is Dictionary) or not (v.get("b") is Dictionary):
		return null
	var a := Vector2(float(v.a.get("x", NAN)), float(v.a.get("y", NAN)))
	var b := Vector2(float(v.b.get("x", NAN)), float(v.b.get("y", NAN)))
	if not a.is_finite() or not b.is_finite() or a.distance_to(b) < 0.2:
		return null
	return {"a": {"x": a.x, "y": a.y}, "b": {"x": b.x, "y": b.y}}


## A track's own finals grid, as saved (gridPositions): {x, y, rotation} each,
## pole first; x and y (metres) are the middle of the car, rotation (degrees)
## the way it faces. Anything unusable is left out.
const MAX_GRID := 12
static func clean_grid(v) -> Array:
	var out: Array = []
	for g in (v if v is Array else []):
		if not (g is Dictionary) or out.size() >= MAX_GRID:
			continue
		var p := {"x": float(g.get("x", NAN)), "y": float(g.get("y", NAN)), "rotation": float(g.get("rotation", 0.0))}
		if is_finite(p.x) and is_finite(p.y) and is_finite(p.rotation):
			out.append(p)
	return grid_order(out).map(func(i) -> Dictionary: return out[i])


## The order a grid's positions count in, as indices into it: whichever is
## furthest forward is pole, then the next one back, however they were placed.
## Ones level with each other (within 5 cm) keep the order they were in, and so
## does a grid that doesn't all face roughly one way: it has no one "forward".
static func grid_order(grid: Array) -> Array:
	var order := range(grid.size())
	var fx := 0.0
	var fy := 0.0
	for g in grid:
		fx += cos(deg_to_rad(g.rotation))
		fy += sin(deg_to_rad(g.rotation))
	var size := sqrt(fx * fx + fy * fy)
	if size < 0.001:
		return order
	for g in grid:
		if (cos(deg_to_rad(g.rotation)) * fx + sin(deg_to_rad(g.rotation)) * fy) / size < 0.5:
			return order
	var ahead: Array = grid.map(func(g) -> int: return roundi((g.x * fx + g.y * fy) / size * 1000.0))
	order.sort_custom(func(a, b) -> bool: return ahead[a] > ahead[b] if ahead[a] != ahead[b] else a < b)
	var out: Array = []
	var level: Array = []
	for i in order:
		if not level.is_empty() and ahead[level[0]] - ahead[i] > 50:
			level.sort()
			out.append_array(level)
			level = []
		level.append(i)
	level.sort()
	out.append_array(level)
	return out


## The marking painted for a grid position: a 30 cm bar just ahead of the
## car's nose, with a short leg back down each side. Three rectangles of
## [x0, x1, y0, y1], metres from the middle of the car, x the way it faces.
const GRID_MARK := [[0.215, 0.241, -0.15, 0.15], [0.186, 0.215, -0.15, -0.11], [0.186, 0.215, 0.11, 0.15]]


## The way cars cross a start line from clean_start_line (a unit vector).
static func start_line_direction(line: Dictionary) -> Vector2:
	var u := Vector2(line.b.x - line.a.x, line.b.y - line.a.y).normalized()
	return Vector2(-u.y, u.x)


static func deg(d: float) -> float:
	return d * PI / 180.0


## Distance from p to segment ab minus nothing (pure distance).
static func segment_distance(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> float:
	var abx := bx - ax
	var aby := by - ay
	var len_sq := abx * abx + aby * aby
	var qx := ax
	var qy := ay
	if len_sq >= 1e-12:
		var t := ((px - ax) * abx + (py - ay) * aby) / len_sq
		t = clampf(t, 0.0, 1.0)
		qx = ax + abx * t
		qy = ay + aby * t
	return sqrt((px - qx) * (px - qx) + (py - qy) * (py - qy))


static func clearance_at(px: float, py: float, segments: PackedFloat64Array, circles: PackedFloat64Array) -> float:
	var best := INF
	var i := 0
	while i < segments.size():
		var d := segment_distance(px, py, segments[i], segments[i + 1], segments[i + 2], segments[i + 3]) - segments[i + 4]
		if d < best:
			best = d
		i += 5
	i = 0
	while i < circles.size():
		var dx := px - circles[i]
		var dy := py - circles[i + 1]
		var d := sqrt(dx * dx + dy * dy) - circles[i + 2]
		if d < best:
			best = d
		i += 3
	return best


## Distance along a ray to the first collider, marching in 2 cm steps exactly
## as the web sim does. Clearance is 1-Lipschitz, so steps that cannot reach a
## collider are skipped without evaluating it (same result, much faster).
static func raycast(ox: float, oy: float, dx: float, dy: float, max_distance: float,
		segments: PackedFloat64Array, circles: PackedFloat64Array) -> float:
	var step := 0.02
	var d := 0.0
	var next_check := 0.0
	while d <= max_distance:
		if d >= next_check:
			var c := clearance_at(ox + dx * d, oy + dy * d, segments, circles)
			if c <= 0.0:
				return d
			next_check = d + c * 0.999
		d += step
	return max_distance


static func _add_ring(segments: PackedFloat64Array, x0: float, y0: float, x1: float, y1: float, r: float) -> void:
	segments.append_array(PackedFloat64Array([x0, y0, x1, y0, r, x1, y0, x1, y1, r, x1, y1, x0, y1, r, x0, y1, x0, y0, r]))


## margins: the track's hallMargins (see hall_margins.gd), or null. hall: which
## one it's in (HallKind): only the club's has crash mats. boards: the
## track's hallBoards: a timing board that stands on the track can be hit.
static func build_track(pieces: Array, track_length: float, track_width: float, direction_arrow, margins = null, rostrum := "bottom", start_line = null, grid = null, pit_tables: Array = [], hall := "", boards = null) -> Built:
	var built := Built.new()
	var start := race_start(start_line, direction_arrow, track_length, track_width)
	built.mats_side = CrashMats.side(rostrum, start[1], hall)
	margins = HallMargins.with_mats(margins, built.mats_side)
	var segments := PackedFloat64Array()
	var circles := PackedFloat64Array()
	var curves := 0

	for piece in pieces:
		var type: String = str(piece.get("type", "straight"))
		var cx := float(piece.get("x", 0.0)) / 100.0 * track_length
		var cy := float(piece.get("y", 0.0)) / 100.0 * track_width

		if type == "yellow-marker" or type == "red-marker":
			# Rubber dishes on the carpet that cars drive over (bumps, not barriers).
			built.markers.append({"c": Vector2(cx, cy), "colour": "yellow" if type == "yellow-marker" else "red"})
			continue

		if FloorPiece.is_dot(type):
			built.dots.append({"c": Vector2(cx, cy), "r": FloorPiece.dot_size(piece.get("length")) / 2.0, "colour": FloorPiece.colour_of(type)})
			continue
		if FloorPiece.is_dots(type):
			var at := FlexPiece.dots(piece, track_length, track_width)
			for i in range(0, at.size(), 2):
				built.dots.append({"c": Vector2(at[i], at[i + 1]), "r": FloorPiece.CURVE_DOT / 2.0, "colour": FloorPiece.colour_of(type)})
			continue

		if FlexPiece.has(type):
			# (both lie on the floor: nothing to hit, though cars feel the barrier)
			var line := FlexPiece.path(piece, track_length, track_width)
			curves += 1
			if FlexPiece.is_tape(type):
				var strip := PackedVector2Array()
				for i in range(0, line.size(), 2):
					strip.append(Vector2(line[i], line[i + 1]))
				if strip.size() > 1:
					(built.tapes if type == "tape" else built.orange_tapes).append(strip)
				continue
			for i in range(0, line.size() - 2, 2):
				built.strips.append_array(PackedFloat64Array([line[i], line[i + 1], line[i + 2], line[i + 3]]))
				var from := Vector2(line[i], line[i + 1])
				var to := Vector2(line[i + 2], line[i + 3])
				built.pipes.append({"a": from, "b": to, "oval": false, "length": from.distance_to(to), "flex": curves})
			continue

		var angle := deg(float(piece.get("rotation", 0.0)))
		var length := float(piece.get("length", 0.0))
		var half := length / 2.0
		var dx := cos(angle) * half
		var dy := sin(angle) * half
		var ax := cx - dx
		var ay := cy - dy
		var bx := cx + dx
		var by := cy + dy

		if type == FloorPiece.LOW:
			built.lows.append([Vector2(ax, ay), Vector2(bx, by)])
			continue

		if type == "arc":
			var pts := ArcPiece.points(ax, ay, bx, by, ArcPiece.clean_bend(piece.get("bend"), length))
			curves += 1
			for i in range(0, pts.size() - 2, 2):
				segments.append_array(PackedFloat64Array([pts[i], pts[i + 1], pts[i + 2], pts[i + 3], PIPE_RADIUS]))
				var from := Vector2(pts[i], pts[i + 1])
				var to := Vector2(pts[i + 2], pts[i + 3])
				built.pipes.append({"a": from, "b": to, "oval": false, "length": from.distance_to(to), "curve": curves})
			continue

		segments.append_array(PackedFloat64Array([ax, ay, bx, by, PIPE_RADIUS]))
		built.pipes.append({"a": Vector2(ax, ay), "b": Vector2(bx, by), "oval": type == "oval", "length": length})

		if type == "oval":
			# The oval/hairpin loop sits around the "end" endpoint.
			circles.append_array(PackedFloat64Array([bx, by, OVAL_LOOP_RADIUS + PIPE_RADIUS]))

	if hall == HallKind.RUG:
		var stand := rostrum_placement(rostrum, track_length, track_width, margins, pit_tables, hall)
		var board := HallBoards.corner_spot(boards, rostrum, HallBoards.corner_bounds(hall, {}, track_length, track_width), Vector2(stand.x, stand.y))
		if not board.is_empty():
			for foot in HallBoards.feet(board):
				circles.append_array(PackedFloat64Array([foot[0], foot[1], FOOT_RADIUS]))

	# The downpipe perimeter along the edges, and the walls round it.
	var m := HallMargins.effective(margins, rostrum)
	var r := FENCE_RADIUS
	_add_ring(segments, r, r, track_length - r, track_width - r, r)
	r = WALL_RADIUS
	_add_ring(segments, -m.left.gap - r, -m.top.gap - r, track_length + m.right.gap + r, track_width + m.bottom.gap + r, r)

	for g in clean_grid(grid):
		built.grid_marks.append([g.x, g.y, deg(g.rotation)])
		built.own_grid = true
	start_line = clean_start_line(start_line)
	if start_line != null:
		# The track's own line, as drawn: across the lane its middle is in,
		# up to the barriers (a short way past its ends at most).
		var a := Vector2(start_line.a.x, start_line.a.y)
		var b := Vector2(start_line.b.x, start_line.b.y)
		var mid := (a + b) / 2.0
		var u := (b - a).normalized()
		var half := a.distance_to(b) / 2.0 + 0.15
		var dir := start_line_direction(start_line)
		var to_a := raycast(mid.x, mid.y, -u.x, -u.y, half, segments, circles)
		var to_b := raycast(mid.x, mid.y, u.x, u.y, half, segments, circles)
		var end_a := mid - u * to_a
		var end_b := mid + u * to_b
		var centre := (end_a + end_b) / 2.0
		built.has_start_line = true
		built.line_ax = end_a.x
		built.line_ay = end_a.y
		built.line_bx = end_b.x
		built.line_by = end_b.y
		built.line_dx = dir.x
		built.line_dy = dir.y
		built.line_cx = centre.x
		built.line_cy = centre.y
		# Practice starts in the middle of the front row, which is 10 cm
		# behind the line, and qualifying lines up from the line itself.
		var room := raycast(centre.x, centre.y, -dir.x, -dir.y, 1.0, segments, circles) - 0.25
		var back := minf(StartSpots.FRONT_ROW_GAP + StartSpots.CAR_LENGTH / 2.0, maxf(0.0, room))
		built.start_x = centre.x - dir.x * back
		built.start_y = centre.y - dir.y * back
		built.start_heading = dir.angle()
		built.release_back = 0.0
	elif direction_arrow != null and direction_arrow is Dictionary:
		var centre_x := float(direction_arrow.get("x", 50.0)) / 100.0 * track_length
		var centre_y := float(direction_arrow.get("y", 50.0)) / 100.0 * track_width
		var heading := deg(float(direction_arrow.get("rotation", 0.0)))
		var dir_x := cos(heading)
		var dir_y := sin(heading)
		var nx := -dir_y
		var ny := dir_x

		var left := raycast(centre_x, centre_y, -nx, -ny, 6.0, segments, circles)
		var right := raycast(centre_x, centre_y, nx, ny, 6.0, segments, circles)

		built.has_start_line = true
		built.line_ax = centre_x - nx * left
		built.line_ay = centre_y - ny * left
		built.line_bx = centre_x + nx * right
		built.line_by = centre_y + ny * right
		built.line_dx = dir_x
		built.line_dy = dir_y
		built.line_cx = centre_x
		built.line_cy = centre_y

		# Grid the car up just behind the start/finish line so the first
		# crossing starts the clock.
		var back := minf(0.7, raycast(centre_x, centre_y, -dir_x, -dir_y, 1.0, segments, circles) - 0.25)
		built.start_x = centre_x - dir_x * maxf(0.0, back)
		built.start_y = centre_y - dir_y * maxf(0.0, back)
		built.start_heading = heading
	else:
		# No race-direction arrow: find the most open spot and point the car
		# down the longest clear direction.
		var best_x := track_length / 2.0
		var best_y := track_width / 2.0
		var best_clearance := -INF
		var steps_x := maxi(4, roundi(track_length / 0.25))
		var steps_y := maxi(4, roundi(track_width / 0.25))
		for i in range(1, steps_x):
			for j in range(1, steps_y):
				var px := float(i) / steps_x * track_length
				var py := float(j) / steps_y * track_width
				var c := clearance_at(px, py, segments, circles)
				if c > best_clearance:
					best_clearance = c
					best_x = px
					best_y = py
		var best_heading := 0.0
		var best_run := -1.0
		for k in 16:
			var h := float(k) / 16.0 * PI * 2.0
			var run := raycast(best_x, best_y, cos(h), sin(h), 20.0, segments, circles)
			if run > best_run:
				best_run = run
				best_heading = h
		built.start_x = best_x
		built.start_y = best_y
		built.start_heading = best_heading

	# The crash mats, as solid as the walls.
	built.mats = CrashMats.spot(built.mats_side, start[0], margins, rostrum, track_length, track_width,
		rostrum_placement(rostrum, track_length, track_width, margins, pit_tables, hall), pit_tables, STEPS_RUN)
	for wall in CrashMats.outline(built.mats, margins, rostrum, track_length, track_width, WALL_RADIUS):
		segments.append_array(PackedFloat64Array([wall[0].x, wall[0].y, wall[1].x, wall[1].y, WALL_RADIUS]))

	built.segments = segments
	built.circles = circles
	return built


## Where the race starts and which way it goes, as [centre (null: the track
## doesn't say), direction (zero: likewise)].
static func race_start(start_line, direction_arrow, track_length: float, track_width: float) -> Array:
	var line = clean_start_line(start_line)
	if line != null:
		return [Vector2(line.a.x + line.b.x, line.a.y + line.b.y) / 2.0, start_line_direction(line)]
	if direction_arrow is Dictionary:
		return [Vector2(float(direction_arrow.get("x", 50.0)) / 100.0 * track_length, float(direction_arrow.get("y", 50.0)) / 100.0 * track_width),
			Vector2.from_angle(deg(float(direction_arrow.get("rotation", 0.0))))]
	return [null, Vector2.ZERO]


## Where the rostrum (driver stand) sits, in track metres.
## With little room behind it, it moves up to the track; and it moves along,
## or gets shorter, to leave a way off it past any pit tables.
static func rostrum_placement(side: String, track_length: float, track_width: float, margins = null, tables: Array = [], hall := "") -> Dictionary:
	var m := HallMargins.effective(margins, side)
	var offset := HallKind.rostrum_out(hall, minf(1.3, m[side].gap - ROSTRUM_FRONT), m[side].gap)
	var across := track_width if side in ["left", "right"] else track_length
	var span := minf(6.0, across * 0.6)
	var shift := 0.0
	var right: float = across / 2.0 + m[RIGHT_OF[side]].gap
	var left: float = across / 2.0 + m[HallMargins.OPPOSITE[RIGHT_OF[side]]].gap
	if margins != null:
		# There are steps at both ends. Where the walls leave no room for them
		# the rostrum moves over, then gets shorter.
		var narrow := maxf(0.0, HallMargins.MIN_HALL - left - right) / 2.0
		left += narrow
		right += narrow
		span = maxf(0.9, minf(span, left + right - 2.0 * STEPS_ROOM))
		shift = maxf(0.0, span / 2.0 + STEPS_ROOM - right) - maxf(0.0, span / 2.0 + STEPS_ROOM - left)
	var own := HallKind.rostrum_spot(hall, shift, span, right, left, STEPS_ROOM)
	shift = own[0]
	span = own[1]
	var taken: Array = []
	for t in PitTables.placed(tables, margins, side, track_length, track_width):
		var h := PitTables.half(t)
		# How far out from the track it is, and how far to the drivers' right.
		var out: float = {"top": -t.y, "bottom": t.y - track_width, "left": -t.x, "right": t.x - track_length}[side]
		var along: float = {"top": t.x - across / 2.0, "bottom": across / 2.0 - t.x, "left": across / 2.0 - t.y, "right": t.y - across / 2.0}[side]
		var h_out := h.x if side in ["left", "right"] else h.y
		var h_along := h.y if side in ["left", "right"] else h.x
		if absf(out - offset) < h_out + PitTables.ROSTRUM_HALF - 1e-6:
			taken.append([along - h_along, along + h_along])
	if not taken.is_empty():
		var moved := PitTables.make_room(shift, span, left, right, taken, STEPS_ROOM)
		shift = moved.shift
		span = moved.span
	match side:
		"top":
			return {"x": track_length / 2.0 + shift, "y": -offset, "facing": PI / 2.0, "span": span}
		"left":
			return {"x": -offset, "y": track_width / 2.0 - shift, "facing": 0.0, "span": span}
		"right":
			return {"x": track_length + offset, "y": track_width / 2.0 + shift, "facing": PI, "span": span}
		_:
			return {"x": track_length / 2.0 - shift, "y": track_width + offset, "facing": -PI / 2.0, "span": span}

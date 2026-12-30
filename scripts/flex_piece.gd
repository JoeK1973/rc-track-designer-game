## Pieces drawn through as many points as wanted: the flexible red and white
## strip ("flex"), a smooth curve through its points and a low bump to cars, and
## tape stuck to the floor: masking tape ("tape"), straight between them, and
## orange tape ("orange-tape"), which curves like the barrier. Curves of bot dots
## ("orange-dots", "green-dots": FloorPiece) are drawn the same way. Port of the
## website's lib/flexPiece.ts: keep the two the same.
##
## Saved like any piece (x, y: % of the track; rotation: degrees) plus `pts`: its
## points as x1, y1, x2, y2, ... in metres from (x, y), before it's turned.
## `length` is how long it is, along the curve.
extends RefCounted

const FloorPiece = preload("res://scripts/floor_piece.gd")

const TYPES := ["flex", "tape", "orange-tape", "orange-dots", "green-dots"]
const MOST_POINTS := 60
## Points nearer than this to the one before are left out (m).
const NEAREST := 0.02
## No point is further than this from the middle (m).
const FURTHEST := 60.0
const FLEX_WIDE := 0.085
const TAPE_WIDE := 0.05
const ORANGE_WIDE := 0.045 # (as the Rug Racers' round the edge)
## The curve is made of short straight barriers: each turns about this much at
## most (degrees), and is this long at most (m).
const STEP_ANGLE := 8.0
const STEP_LENGTH := 0.5


static func has(type) -> bool:
	return type is String and type in TYPES


## Tape, of either kind: only seen, never felt.
static func is_tape(type) -> bool:
	return type is String and (type == "tape" or type == "orange-tape")


## The points as they may be used: numbers only, in range, none on top of the
## last. Fewer than two: there's no piece.
static func clean(value) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	if not (value is Array or value is PackedFloat64Array):
		return out
	for i in range(0, value.size() - 1, 2):
		var x = value[i]
		var y = value[i + 1]
		if not ((x is float or x is int) and (y is float or y is int)) or not is_finite(x) or not is_finite(y):
			continue
		x = clampf(x, -FURTHEST, FURTHEST)
		y = clampf(y, -FURTHEST, FURTHEST)
		var n := out.size()
		if n > 0 and _long(x - out[n - 2], y - out[n - 1]) < NEAREST:
			continue
		out.append(x)
		out.append(y)
		if out.size() >= MOST_POINTS * 2:
			break
	return out if out.size() >= 4 else PackedFloat64Array()


static func _long(x: float, y: float) -> float:
	return sqrt(x * x + y * y)


## The line through these points [x, y, ...]: the points themselves for masking
## tape, a smooth curve for the others. At each point it runs the way from the point
## before to the one after; evenly spaced points on a circle make that circle.
static func run(type: String, pts: PackedFloat64Array) -> PackedFloat64Array:
	var n := pts.size() / 2
	if type == "tape" or n < 3:
		return pts
	# The way along at each point (the ends are worked out below).
	var ux := PackedFloat64Array()
	var uy := PackedFloat64Array()
	for i in n:
		var x := 0.0
		var y := 0.0
		if i > 0 and i < n - 1:
			x = pts[i * 2 + 2] - pts[i * 2 - 2]
			y = pts[i * 2 + 3] - pts[i * 2 - 1]
			var far := _long(x, y)
			if far < 1e-6: # there and straight back: round the end of it
				x = -(pts[i * 2 + 1] - pts[i * 2 - 1])
				y = pts[i * 2] - pts[i * 2 - 2]
				far = _long(x, y)
			x /= far
			y /= far
		ux.append(x)
		uy.append(y)
	var out := PackedFloat64Array([pts[0], pts[1]])
	for i in n - 1:
		var ax := pts[i * 2]
		var ay := pts[i * 2 + 1]
		var bx := pts[i * 2 + 2]
		var by := pts[i * 2 + 3]
		var dx := bx - ax
		var dy := by - ay
		var chord := _long(dx, dy)
		# How fast it goes at each end: what makes a circle's arc of it.
		var pull_a := chord / maxf((1.0 + (ux[i] * dx + uy[i] * dy) / chord) / 2.0, 0.25)
		var pull_b := chord / maxf((1.0 + (ux[i + 1] * dx + uy[i + 1] * dy) / chord) / 2.0, 0.25)
		var max_ := ux[i] * pull_a
		var may := uy[i] * pull_a
		var mbx := ux[i + 1] * pull_b
		var mby := uy[i + 1] * pull_b
		if i == 0: # a loose end lies as it likes
			max_ = (3.0 * dx - mbx) / 2.0
			may = (3.0 * dy - mby) / 2.0
		elif i == n - 2:
			mbx = (3.0 * dx - max_) / 2.0
			mby = (3.0 * dy - may) / 2.0
		var turn := absf(atan2(max_ * dy - may * dx, max_ * dx + may * dy)) + absf(atan2(dx * mby - dy * mbx, dx * mbx + dy * mby))
		var steps := maxi(1, maxi(ceili(turn * 180.0 / PI / STEP_ANGLE - 1e-6), ceili(chord / STEP_LENGTH - 1e-6)))
		for k in range(1, steps):
			var t := float(k) / steps
			var h1 := t * t * (3.0 - 2.0 * t)
			var g0 := t * (1.0 - t) * (1.0 - t)
			var g1 := t * t * (t - 1.0)
			out.append(ax + dx * h1 + max_ * g0 + mbx * g1)
			out.append(ay + dy * h1 + may * g0 + mby * g1)
		out.append(bx)
		out.append(by)
	return out


## How long a line of points is, to the nearest cm.
static func length_of(line: PackedFloat64Array) -> float:
	var total := 0.0
	for i in range(2, line.size() - 1, 2):
		total += _long(line[i] - line[i - 2], line[i + 1] - line[i - 1])
	return floorf(total * 100.0 + 0.5) / 100.0


## A piece's own points, in metres on the track: [x, y, ...].
static func points(piece: Dictionary, track_length: float, track_width: float) -> PackedFloat64Array:
	var angle := float(piece.get("rotation", 0.0)) * PI / 180.0
	var c := cos(angle)
	var s := sin(angle)
	var cx := float(piece.get("x", 0.0)) / 100.0 * track_length
	var cy := float(piece.get("y", 0.0)) / 100.0 * track_width
	var own := clean(piece.get("pts"))
	var out := PackedFloat64Array()
	for i in range(0, own.size(), 2):
		out.append(cx + own[i] * c - own[i + 1] * s)
		out.append(cy + own[i] * s + own[i + 1] * c)
	return out


## Its line, in metres on the track (empty: it has too few points to be one).
static func path(piece: Dictionary, track_length: float, track_width: float) -> PackedFloat64Array:
	return run(str(piece.get("type", "")), points(piece, track_length, track_width))


## What a piece through these points (metres on the track) is saved as: its middle,
## its points about it and its length. Empty: too few points.
static func saved(type: String, at: PackedFloat64Array, track_length: float, track_width: float) -> Dictionary:
	at = clean(at)
	if at.is_empty():
		return {}
	var low := [INF, INF]
	var high := [-INF, -INF]
	for i in at.size():
		low[i % 2] = minf(low[i % 2], at[i])
		high[i % 2] = maxf(high[i % 2], at[i])
	var cx := floorf((low[0] + high[0]) / 2.0 * 1000.0 + 0.5) / 1000.0
	var cy := floorf((low[1] + high[1]) / 2.0 * 1000.0 + 0.5) / 1000.0
	var pts: Array = []
	for i in range(0, at.size(), 2):
		pts.append(floorf((at[i] - cx) * 1000.0 + 0.5) / 1000.0)
		pts.append(floorf((at[i + 1] - cy) * 1000.0 + 0.5) / 1000.0)
	return {"x": cx / track_length * 100.0, "y": cy / track_width * 100.0, "rotation": 0.0, "pts": pts,
		"length": length_of(run(type, clean(pts)))}


## Halfway along the line between each point and the next (metres), where a new
## point can be pulled out: the one after point i goes in at i + 1.
static func middles(type: String, pts: PackedFloat64Array) -> PackedVector2Array:
	var line := run(type, pts)
	var out := PackedVector2Array()
	var from := 0
	for i in range(2, line.size(), 2):
		var next := out.size() * 2 + 2
		if line[i] != pts[next] or line[i + 1] != pts[next + 1]:
			continue
		var a := floori((from + i) / 4.0) * 2
		var b := ceili((from + i) / 4.0) * 2
		out.append(Vector2((line[a] + line[b]) / 2.0, (line[a + 1] + line[b + 1]) / 2.0))
		from = i
		if next + 2 >= pts.size():
			break
	return out


## Only what's saved of it.
static func plain(piece: Dictionary) -> Dictionary:
	var out := {"type": piece.type, "length": float(piece.get("length", 0.0)), "x": float(piece.x), "y": float(piece.y),
		"rotation": float(piece.get("rotation", 0.0))}
	if has(piece.type):
		out["pts"] = Array(clean(piece.get("pts")))
	return out


## Whether a piece goes in a room's `laid` list: anything that isn't solid, but for the
## corner markers.
static func is_laid(type) -> bool:
	return has(type) or FloorPiece.is_flat(type)


## Where a curve's dots are, in metres on the track: [x, y, ...].
static func dots(piece: Dictionary, track_length: float, track_width: float) -> PackedFloat64Array:
	return FloorPiece.along(path(piece, track_length, track_width))


## The flexible barriers, tape, low straights and dots on a track, for a room's own `laid` list. Older
## versions ignore it: cars ride over them all, so nothing they'd hit is missing.
static func laid_for_room(pieces: Array) -> Array:
	var out: Array = []
	for p in pieces:
		if FloorPiece.is_flat(p.type) and not has(p.type) or has(p.type) and not clean(p.get("pts")).is_empty():
			out.append(plain(p))
	return out

## The curved barrier piece ("arc"): a straight line between two points, bent
## by a third. Port of the website's lib/arcPiece.ts: keep the two the same.
##
## Saved like a straight (x, y: the middle of the line between its ends;
## rotation: that line's angle; length: that line's length) plus `bend`: how
## far the curve's middle, its apex, stands off the line, in metres. Positive
## is to the right of the way from its start to its end (on the plan, y down).
## The most it can bend is a half circle.
extends RefCounted

const FlexPiece = preload("res://scripts/flex_piece.gd")

const MIN_LENGTH := 0.3
## A bend smaller than this is a straight line.
const FLAT := 0.001
## The curve is made of short straight barriers: each turns this much at most
## (degrees), and is this long at most (m).
const STEP_ANGLE := 6.0
const STEP_LENGTH := 0.5
## How near the smooth bend (in line with the piece it joins) snaps to it (m).
const SMOOTH_SNAP := 0.06


static func clean_bend(bend, length: float) -> float:
	var b := float(bend) if bend is float or bend is int else 0.0
	if not is_finite(b):
		return 0.0
	return clampf(b, -absf(length) / 2.0, absf(length) / 2.0)


## Half the angle the curve turns through (radians).
static func half_turn(length: float, bend: float) -> float:
	return 2.0 * atan(absf(bend) / (length / 2.0)) if length > 0.0 else 0.0


## Its length along the curve.
static func true_length(length: float, bend: float) -> float:
	bend = clean_bend(bend, length)
	if absf(bend) < FLAT:
		return length
	var h := length / 2.0
	var s := absf(bend)
	return 2.0 * half_turn(length, bend) * (h * h + s * s) / (2.0 * s)


## Points along the curve from a to b (metres): [x, y, ...].
static func points(ax: float, ay: float, bx: float, by: float, bend: float) -> PackedFloat64Array:
	var dx := bx - ax
	var dy := by - ay
	var length := sqrt(dx * dx + dy * dy)
	bend = clean_bend(bend, length)
	if length <= 0.0 or absf(bend) < FLAT:
		return PackedFloat64Array([ax, ay, bx, by])
	var ux := dx / length
	var uy := dy / length
	var h := length / 2.0
	var s := absf(bend)
	var side := 1.0 if bend > 0.0 else -1.0
	var radius := (h * h + s * s) / (2.0 * s)
	var half := half_turn(length, bend)
	var steps := maxi(2, maxi(ceili(half * 2.0 * 180.0 / PI / STEP_ANGLE - 1e-6), ceili(2.0 * half * radius / STEP_LENGTH - 1e-6)))
	var cx := (ax + bx) / 2.0
	var cy := (ay + by) / 2.0
	var out := PackedFloat64Array([ax, ay])
	for i in range(1, steps):
		var t := -half + 2.0 * half * i / steps
		var along := radius * sin(t)
		var across := side * (radius * cos(t) - (radius - s))
		out.append(cx + ux * along - uy * across)
		out.append(cy + uy * along + ux * across)
	out.append(bx)
	out.append(by)
	return out


## The same, as Vector2s (for drawing).
static func path(a: Vector2, b: Vector2, bend: float) -> PackedVector2Array:
	var flat := points(a.x, a.y, b.x, b.y, bend)
	var out := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		out.append(Vector2(flat[i], flat[i + 1]))
	return out


## Which way the curve leaves its start (or its end), into the curve.
static func inward(a: Vector2, b: Vector2, bend: float, at_end: bool) -> Vector2:
	var u := (b - a).normalized()
	var n := Vector2(-u.y, u.x)
	var length := a.distance_to(b)
	var turn := half_turn(length, clean_bend(bend, length)) * signf(bend)
	return u * (-cos(turn) if at_end else cos(turn)) + n * sin(turn)


## The bend that takes the curve from a to b through p.
static func bend_through(a: Vector2, b: Vector2, p: Vector2) -> float:
	var length := a.distance_to(b)
	var v := a - p
	var w := b - p
	var angle := atan2(absf(v.cross(w)), v.dot(w))
	var side := 1.0 if (b - a).cross(p - a) >= 0.0 else -1.0
	return clean_bend(side * length / 2.0 * tan(minf((PI - angle) / 2.0, PI / 4.0)), length)


## The bend that makes the curve carry straight on from the piece it joins at
## its start (or its end); `into` is the way that piece leaves the join. NAN:
## it would take more than a half circle.
static func smooth_bend(a: Vector2, b: Vector2, into: Vector2, at_end: bool) -> float:
	var u := (b - a).normalized()
	var n := Vector2(-u.y, u.x)
	var turn := atan2(-into.dot(n), into.dot(u) if at_end else -into.dot(u))
	if absf(turn) > PI / 2.0 + 1e-4:
		return NAN
	return clean_bend(a.distance_to(b) / 2.0 * tan(turn / 2.0), a.distance_to(b))


## A track's pieces as an online room carries them. A curve goes as the short
## straights it's made of, so versions from before curves have the same
## barriers; the first of them also carries the curve itself.
static func for_room(pieces: Array, track_length: float, track_width: float) -> Array:
	var out: Array = []
	for p in pieces:
		if p.type == "tape": # (sent by itself: FlexPiece.tape_for_room)
			continue
		if p.type == "flex":
			out.append_array(FlexPiece.for_room(p, track_length, track_width))
			continue
		var plain := {"type": p.type, "length": float(p.length), "x": float(p.x), "y": float(p.y), "rotation": float(p.rotation)}
		if p.type != "arc":
			out.append(plain)
			continue
		plain["bend"] = float(p.get("bend", 0.0))
		var angle: float = plain.rotation * PI / 180.0
		var cx := float(p.x) / 100.0 * track_length
		var cy := float(p.y) / 100.0 * track_width
		var dx: float = cos(angle) * plain.length / 2.0
		var dy: float = sin(angle) * plain.length / 2.0
		var pts := points(cx - dx, cy - dy, cx + dx, cy + dy, plain.bend)
		for i in range(0, pts.size() - 2, 2):
			var ex := pts[i + 2] - pts[i]
			var ey := pts[i + 3] - pts[i + 1]
			out.append({"type": "straight", "length": sqrt(ex * ex + ey * ey),
				"x": (pts[i] + pts[i + 2]) / 2.0 / track_length * 100.0, "y": (pts[i + 1] + pts[i + 3]) / 2.0 / track_width * 100.0,
				"rotation": atan2(ey, ex) * 180.0 / PI, "arc": plain if i == 0 else true})
	return out


## Undoes for_room. tape: the room's own list of it, if it has one.
static func from_room(pieces: Array, tape = null) -> Array:
	var out: Array = []
	for p in pieces:
		var whole = null
		if p is Dictionary:
			whole = p.get("arc") if p.has("arc") else p.get("flex")
		if whole is Dictionary:
			out.append(whole)
		elif not (whole is bool and whole):
			out.append(p)
	if tape is Array and not out.any(func(p) -> bool: return p is Dictionary and str(p.get("type")) == "tape"):
		out.append_array(tape.filter(func(p) -> bool: return p is Dictionary and str(p.get("type")) == "tape"))
	return out

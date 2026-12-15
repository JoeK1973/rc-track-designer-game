## Folding pit tables put round an indoor track one at a time, besides the
## rows of them hallMargins has along a wall (lib/pitTables.ts on the website
## is the same thing). Saved with a track as
##   pitTables: [{x: -1.0, y: 2.5, turn: 90}, ...]
## x, y: the table's middle in metres from the track's top left corner; turn:
## 0 for along the track's length, 90 for along its width.
extends RefCounted

const HallMargins = preload("res://scripts/hall_margins.gd")

const LONG := 1.8
const DEEP := 0.75
const MOST := 40
## Clear floor kept past the rostrum's steps, to get off them.
const LANDING := 0.7
## The rostrum's depth, either side of its middle.
const ROSTRUM_HALF := 0.665


## A saved value tidied up.
static func normalise(value) -> Array:
	var out: Array = []
	if value is Array:
		for v in value:
			if v is Dictionary and _number(v.get("x")) and _number(v.get("y")) and out.size() < MOST:
				out.append({"x": float(v.x), "y": float(v.y), "turn": 90 if _number(v.get("turn")) and int(v.turn) == 90 else 0})
	return out


static func _number(v) -> bool:
	return (v is float or v is int) and is_finite(v)


## Half a table's size along x and y.
static func half(table: Dictionary) -> Vector2:
	return Vector2(DEEP, LONG) / 2.0 if table.turn == 90 else Vector2(LONG, DEEP) / 2.0


## Where a table really goes: the nearest place to its own inside the hall and
## off the track; null when it fits nowhere. margins: the track's, or null.
static func fit(table: Dictionary, margins, rostrum: String, length: float, width: float):
	var m := HallMargins.effective(margins, rostrum)
	var h := half(table)
	var lo := Vector2(-m.left.gap, -m.top.gap) + h
	var hi := Vector2(length + m.right.gap, width + m.bottom.gap) - h
	if hi.x < lo.x or hi.y < lo.y:
		return null
	var x := clampf(table.x, lo.x, hi.x)
	var y := clampf(table.y, lo.y, hi.y)
	if x + h.x > 1e-6 and x - h.x < length - 1e-6 and y + h.y > 1e-6 and y - h.y < width - 1e-6:
		var best := INF
		var at := Vector2.ZERO
		for p: Vector2 in [Vector2(-h.x, y), Vector2(length + h.x, y), Vector2(x, -h.y), Vector2(x, width + h.y)]:
			if p.x < lo.x - 1e-6 or p.x > hi.x + 1e-6 or p.y < lo.y - 1e-6 or p.y > hi.y + 1e-6:
				continue
			var far := absf(p.x - x) + absf(p.y - y)
			if far < best - 1e-9:
				best = far
				at = p
		if best == INF:
			return null
		x = at.x
		y = at.y
	return {"x": x, "y": y, "turn": table.turn}


## Every table that fits, where it goes.
static func placed(tables: Array, margins, rostrum: String, length: float, width: float) -> Array:
	return tables.map(func(t): return fit(t, margins, rostrum, length, width)).filter(func(t) -> bool: return t != null)


## Is the table where the rostrum is? (It moves out of the way if it can.)
## steps: how far those at its ends run.
static func under_rostrum(table: Dictionary, placement: Dictionary, steps: float) -> bool:
	var h := half(table)
	var reach: float = placement.span / 2.0 + steps
	var upright: bool = absf(cos(placement.facing)) > 0.5
	var keep := Vector2(ROSTRUM_HALF, reach) if upright else Vector2(reach, ROSTRUM_HALF)
	return absf(table.x - placement.x) < h.x + keep.x - 1e-6 and absf(table.y - placement.y) < h.y + keep.y - 1e-6


## Where the rostrum goes along its side so there's a clear landing past the
## steps at both ends: {shift, span}. shift: towards the drivers' right;
## taken: [[from, to]], the stretches with tables; right and left: how far the
## walls are from the middle. It moves over rather than get shorter, as little
## as will do. With no room for it anywhere it stays put.
static func make_room(shift: float, span: float, left: float, right: float, taken: Array, steps: float) -> Dictionary:
	var zones := taken.duplicate()
	zones.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	zones.append([right + LANDING, right + LANDING])
	var best := {"shift": shift, "span": span}
	var cost := INF
	var from := -left
	for z in zones:
		var to: float = z[0] - LANDING
		var size := minf(span, to - from - 2.0 * steps)
		if size >= minf(span, 1.2) - 1e-9:
			var reach := size / 2.0 + steps
			var at := clampf(shift, from + reach, maxf(from + reach, to - reach))
			var c := absf(at - shift) + (span - size)
			if c < cost - 1e-9:
				cost = c
				best = {"shift": at, "span": size}
		from = maxf(from, z[1] + LANDING)
	return best

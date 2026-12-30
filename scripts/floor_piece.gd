## Pieces that lie flat on the carpet, which cars drive over without feeling them: the
## low white straight ("low-straight": 100 mm wide, 1 mm high, any length) and bot dots
## ("orange-dot", "green-dot": discs whose `length` is how wide they are, 0.25 or 0.3 m).
## A curve of 250 mm dots ("orange-dots", "green-dots") is drawn through points like a
## flexible barrier (FlexPiece), with its dots 10 mm apart. Port of the website's
## lib/floorPiece.ts: keep the two the same.
##
## They mark the edge of the track: computer drivers keep off them, and a lap that goes
## the wrong side of them is cut, as with a flexible barrier.
extends RefCounted

const LOW := "low-straight"
const DOTS := ["orange-dot", "green-dot"]
const DOT_CURVES := ["orange-dots", "green-dots"]
const LOW_WIDE := 0.1
const LOW_HIGH := 0.001
const DOT_HIGH := 0.002
const DOT_SIZES := [0.25, 0.3]
## The dots a curve is made of, and the gap between their edges (m).
const CURVE_DOT := 0.25
const DOT_GAP := 0.01
const MOST_DOTS := 1000


static func is_low(type) -> bool:
	return type is String and type == LOW


## A single dot.
static func is_dot(type) -> bool:
	return type is String and type in DOTS


## A curve of them.
static func is_dots(type) -> bool:
	return type is String and type in DOT_CURVES


static func is_flat(type) -> bool:
	return is_low(type) or is_dot(type) or is_dots(type)


static func colour_of(type: String) -> String:
	return "green" if type.begins_with("green") else "orange"


static func dot_size(length) -> float:
	return 0.3 if (length is float or length is int) and float(length) > 0.275 else 0.25


## Where the dots of a curve go along its line [x, y, ...]: the first at its start, then
## each just DOT_GAP from the one before. One that would lie on another is left out
## (where the curve crosses itself, or comes back round to its start).
static func along(line: PackedFloat64Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	if line.size() < 2:
		return out
	var apart := CURVE_DOT + DOT_GAP
	var lx := line[0]
	var ly := line[1]
	out.append_array([lx, ly])
	var i := 0
	while i + 3 < line.size() and out.size() < MOST_DOTS * 2:
		var ax := line[i] - lx
		var ay := line[i + 1] - ly
		var dx := line[i + 2] - line[i]
		var dy := line[i + 3] - line[i + 1]
		# Where this bit of the line leaves the circle that far round the last one.
		var a := dx * dx + dy * dy
		var b := ax * dx + ay * dy
		var c := ax * ax + ay * ay - apart * apart
		var t := (-b + sqrt(maxf(0.0, b * b - a * c))) / a if a > 1e-12 else 2.0
		if t > 1.0:
			i += 2
			continue
		lx = line[i] + dx * t
		ly = line[i + 1] + dy * t
		var free := true
		for k in range(0, out.size(), 2):
			var ox := out[k] - lx
			var oy := out[k + 1] - ly
			if ox * ox + oy * oy < CURVE_DOT * CURVE_DOT:
				free = false
				break
		if free:
			out.append_array([lx, ly])
	return out

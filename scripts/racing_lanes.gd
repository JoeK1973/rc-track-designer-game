## The room either side of the racing line, and a lane down each side of it, for the
## computer drivers to pass, defend and give way on. A driver's place across the track
## is a share q of the way from the line (0) to a lane (1: the side + steer turns
## towards, -1: the other), so a move always fits the track and closes up by itself
## where there's only room for the line.
extends RefCounted

const Ai = preload("res://scripts/ai_driver.gd")
const OutdoorDriver = preload("res://scripts/outdoor_driver.gd")
## How far to the side of the line a lane is, at most (m), how near a barrier or the edge
## the middle of the car may go, and how quickly a lane may move across (m a m).
const WIDEST := 0.75
const EDGE := 0.21
const ACROSS := 0.2

var line # Ai.RacingLine
var n := 0
var length := 0.0
var along := PackedFloat32Array() # m from the line's first point
var side := PackedVector2Array() # towards +
var room := [PackedFloat32Array(), PackedFloat32Array()] # m free: [towards -, towards +]
var reach := [PackedFloat32Array(), PackedFloat32Array()] # m to the lane: [-, +]
var lanes := [null, null] # Ai.RacingLine, point for point with the line
var on := [null, null] # OutdoorDriver.Ground, outdoors
var bend := PackedFloat32Array() # the line's, signed


## big: the 1:5 car's.
func _init(racing_line, field, terrain = null, big := false) -> void:
	line = racing_line
	var pts: PackedVector2Array = line.points
	n = pts.size()
	var widest := WIDEST * (1.7 if big else 1.0)
	var edge := EDGE * (1.75 if big else 1.0) + (0.04 if terrain != null else 0.0)
	var step := 0.05 if terrain == null else 0.075
	along.resize(n)
	side.resize(n)
	bend.resize(n)
	for i in n:
		along[i] = length
		length += pts[i].distance_to(pts[(i + 1) % n])
		var way := (pts[(i + 2) % n] - pts[(i - 2 + n) % n]).normalized()
		side[i] = Vector2(-way.y, way.x)
		bend[i] = signed_bend(pts, i)
	for w in 2:
		var to := -1.0 if w == 0 else 1.0
		var free := PackedFloat32Array()
		free.resize(n)
		for i in n:
			# (inside a bend, not so far that the lane folds up)
			var most := minf(widest, 0.6 / maxf(1e-3, bend[i] * to))
			var d := 0.0
			while d + step <= most:
				var p := pts[i] + side[i] * (to * (d + step))
				if field.at(p.x, p.y) < edge:
					break
				d += step
			free[i] = d
		room[w] = free
		var r := free.duplicate()
		var gap := length / n
		for turn in 2:
			for i in n:
				r[(i + 1) % n] = minf(r[(i + 1) % n], r[i] + ACROSS * gap)
			for k in n:
				var i := n - 1 - k
				r[i] = minf(r[i], r[(i + 1) % n] + ACROSS * gap)
		for it in 3:
			var was := r.duplicate()
			for i in n:
				r[i] = minf(free[i], (was[(i - 4 + n) % n] + was[(i - 2 + n) % n] + was[i] + was[(i + 2) % n] + was[(i + 4) % n]) / 5.0)
		reach[w] = r
		var lane := Ai.RacingLine.new()
		var out := PackedVector2Array()
		out.resize(n)
		for i in n:
			out[i] = pts[i] + side[i] * (to * r[i])
		lane.points = out
		lane._measure()
		lane.ok = true
		if terrain != null:
			on[w] = OutdoorDriver.Ground.new(out, terrain)
		lanes[w] = lane


static func signed_bend(pts: PackedVector2Array, i: int) -> float:
	var m := pts.size()
	var a := pts[(i - 3 + m) % m]
	var b := pts[i]
	var c := pts[(i + 3) % m]
	return 2.0 * (b - a).cross(c - b) / maxf(1e-9, a.distance_to(b) * b.distance_to(c) * c.distance_to(a))


## m to the side of the line (+ or -) at point i for a driver at q.
func across(i: int, q: float) -> float:
	return q * (reach[1][i] if q > 0.0 else reach[0][i])


## The share that puts a car y m to the side at point i (1 at most either way; only a
## little of the way where there's hardly a lane at all).
func share(i: int, y: float) -> float:
	var r: float = reach[1][i] if y > 0.0 else reach[0][i]
	return clampf(y / maxf(r, 0.25), -1.0, 1.0)


## m from point a on to point b, forwards.
func ahead(a: int, b: int) -> float:
	return fposmod(along[b] - along[a], length)

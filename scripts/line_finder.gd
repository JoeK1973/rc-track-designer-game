## Finds the quickest line round a track, starting from any way round it
## (RacingLine.build's). It pushes stretches of the line sideways, long ones first
## and then shorter and shorter, and keeps whatever makes the lap quicker: a corner
## is taken wide and straight even where that's further round. Speeds are worked out
## as OutdoorDriver.plan does, more simply: cornering, banking, the motor and the
## brakes, for an ordinary club car. Outdoors that's on asphalt, and with a terrain;
## indoors on carpet, flat, among barriers and hairpins.
extends RefCounted

const Outdoor = preload("res://scripts/outdoor_track.gd")

const G := 9.81
## step: m between the points it moves. The car: grip (g), braking and pulling (m/s²) and top
## speed (m/s). margin: how near its middle may go to the edge, or to a barrier (m).
## reach: half the length of the stretches moved, in points.
const ASPHALT := {"step": 0.4, "grip": 1.75, "brake": 6.8, "drive": 14.0, "top": 18.5, "margin": 0.2, "reach": [30, 18, 11, 7, 4, 2]}
const CARPET := {"step": 0.3, "grip": 2.0, "brake": 9.0, "drive": 16.0, "top": 14.9, "margin": 0.23, "reach": [24, 14, 9, 5, 3, 2]}
const AIR := 0.0092
const ROLLING := 0.27
## What cornering itself costs: the tyres run at a slip angle (rad).
const SCRUB := 0.09
## Kerbs shake a car about: worse than their grip says.
const KERB_CARE := 0.7
## A step this high (m) beside the car, up to BESIDE from its middle, throws it if a
## wheel clips it: passing one counts as so many seconds.
const STEP_UP := 0.008
const BESIDE := 0.24
const RISK := 0.03
## The same two for the 1:5 car, twice the size.
const WIDE_MARGIN := 0.36
const WIDE_BESIDE := 0.4
const SWEEPS := 9

var n := 0
var _p := PackedVector2Array()
var _k := PackedFloat32Array() # bend, signed
var _d := PackedFloat32Array() # to the next point
var _g := PackedFloat32Array() # grip × G there
var _b := PackedFloat32Array() # what banking adds, towards + bend
var _r := PackedFloat32Array() # steps beside it (1: there is one)
var _v := PackedFloat32Array()
var _asphalt := 0.8
var _beside := BESIDE
var _step := 0.4
var _grip := 1.75
var _brake := 6.8
var _drive := 14.0
var _top := 18.5


## The line's points, 10 cm apart. terrain: the ground outdoors, null on a flat carpet.
static func find(points: PackedVector2Array, field, terrain, wide := false) -> PackedVector2Array:
	var f := new()
	f._beside = WIDE_BESIDE if wide else BESIDE
	var on: Dictionary = CARPET if terrain == null else ASPHALT
	f._step = on.step
	f._grip = on.grip
	f._brake = on.brake
	f._drive = on.drive
	f._top = on.top
	return f._run(points, field, terrain, WIDE_MARGIN if wide else float(on.margin), on.reach)


func _run(points: PackedVector2Array, field, terrain, margin: float, reaches: Array) -> PackedVector2Array:
	_asphalt = Outdoor.ASPHALT_GRIP
	_p = even(points, _step)
	for round_ in 2:
		_measure(terrain)
		var best := _time()
		for reach: int in reaches:
			var every := maxi(1, reach / 2)
			var count := n / every
			var moves := PackedFloat32Array()
			moves.resize(count)
			moves.fill(minf(0.3, 0.03 * reach) * (1.0 if round_ == 0 else 0.4))
			for sweep in SWEEPS:
				var gained := 0.0
				for c in count:
					if absf(moves[c]) < 0.004:
						continue
					var t := _try(c * every, reach, moves[c], field, terrain, margin, best)
					if t < best - 1e-5:
						gained += best - t
						best = t
						moves[c] *= 1.5
					else:
						moves[c] *= -0.5
				if gained < 0.002 and sweep > 3:
					break
		_p = even(_p, _step)
	return even(_p, 0.1)


## The lap time with the stretch round point c moved over by `by` (m, + to the
## right as the line goes); the move is undone unless it's better than `best`.
func _try(c: int, reach: int, by: float, field, terrain, margin: float, best: float) -> float:
	var was := PackedVector2Array()
	var to := PackedVector2Array()
	for j in range(-reach + 1, reach):
		var i := (c + j + n) % n
		var t := _p[(i + 1) % n] - _p[(i - 1 + n) % n]
		var q := _p[i] + Vector2(-t.y, t.x).normalized() * by * (0.5 + 0.5 * cos(PI * j / reach))
		var room: float = field.at(q.x, q.y)
		if room < margin and room < field.at(_p[i].x, _p[i].y):
			return INF
		was.append(_p[i])
		to.append(q)
	for j in to.size():
		_p[(c - reach + 1 + j + n) % n] = to[j]
	var many := to.size() + 2
	var from := c - reach
	var k := PackedFloat32Array()
	var d := PackedFloat32Array()
	var g := PackedFloat32Array()
	var b := PackedFloat32Array()
	var risk := PackedFloat32Array()
	for j in many:
		var i := (from + j + n) % n
		k.append(_k[i])
		d.append(_d[i])
		g.append(_g[i])
		b.append(_b[i])
		risk.append(_r[i])
		_measure_at(i, terrain)
	var time := _time()
	if time < best - 1e-5:
		return time
	for j in to.size():
		_p[(c - reach + 1 + j + n) % n] = was[j]
	for j in many:
		var i := (from + j + n) % n
		_k[i] = k[j]
		_d[i] = d[j]
		_g[i] = g[j]
		_b[i] = b[j]
		_r[i] = risk[j]
	return time


func _measure(terrain) -> void:
	n = _p.size()
	_k.resize(n)
	_d.resize(n)
	_g.resize(n)
	_b.resize(n)
	_r.resize(n)
	_v.resize(n)
	for i in n:
		_measure_at(i, terrain)


func _measure_at(i: int, terrain) -> void:
	var a := _p[(i - 1 + n) % n]
	var p := _p[i]
	var c := _p[(i + 1) % n]
	var ab := p - a
	var bc := c - p
	var lb := bc.length()
	_d[i] = lb
	_k[i] = 2.0 * ab.cross(bc) / maxf(1e-9, ab.length() * lb * a.distance_to(c))
	if terrain == null:
		_g[i] = _grip * G
		return # (nothing banks it or shakes it)
	var t := (c - a).normalized()
	var side := Vector2(-t.y, t.x) * 0.1
	var l := p - side
	var r := p + side
	var grip: float = (terrain.grip_at(l.x, l.y) + terrain.grip_at(r.x, r.y)) * 0.5 / _asphalt
	_g[i] = _grip * G * (grip if grip > 0.995 else grip * KERB_CARE)
	_b[i] = G * (terrain.height_at(l.x, l.y) - terrain.height_at(r.x, r.y)) / 0.2
	_r[i] = 0.0
	var here: float = terrain.height_at(p.x, p.y)
	for part: float in [0.6, 1.0]:
		var o := side * (part * _beside / 0.1)
		if absf(terrain.height_at(p.x + o.x, p.y + o.y) + terrain.height_at(p.x - o.x, p.y - o.y) - 2.0 * here) > STEP_UP:
			_r[i] = 1.0


## The lap (s), and a little more for a line that wriggles.
func _time() -> float:
	var v := _v
	var slow := 0
	var least := INF
	var wriggle := 0.0
	var risks := 0.0
	var last := _k[n - 1]
	for i in n:
		var k := _k[i]
		wriggle += (k - last) * (k - last)
		last = k
		risks += _r[i]
		var most := (_g[i] + (_b[i] if k > 0.0 else -_b[i])) / maxf(absf(k), 1e-3)
		var s := minf(_top * _top, maxf(1.0, most)) # (v², here)
		v[i] = s
		if s < least:
			least = s
			slow = i
	# Pulling away from the slowest point, all the way round...
	var i := slow
	for j in n:
		var to := i + 1 if i + 1 < n else 0
		var s := v[i]
		var side := s * _k[i] - _b[i]
		var used := side / _g[i]
		var left := sqrt(maxf(0.02, 1.0 - used * used))
		var a := _drive * minf(left, 1.0 - sqrt(s) / _top) - AIR * s - ROLLING - SCRUB * absf(side)
		s += 2.0 * a * _d[i]
		if s < v[to]:
			v[to] = maxf(1.0, s)
		i = to
	# ...then stopping for each corner, backwards.
	i = slow
	var time := 0.0
	for j in n:
		var to := i
		i = i - 1 if i > 0 else n - 1
		var s := v[to]
		var used := (s * _k[to] - _b[to]) / _g[to]
		var a := _brake * sqrt(maxf(0.02, 1.0 - used * used)) + AIR * s + ROLLING
		s += 2.0 * a * _d[i]
		if s < v[i]:
			v[i] = s
		time += 2.0 * _d[i] / (sqrt(v[i]) + sqrt(v[to]))
	return time + 0.01 * wriggle + RISK * risks


## The same closed line with its points evenly spaced, about `gap` m apart, on a smooth curve through them.
static func even(points: PackedVector2Array, gap: float) -> PackedVector2Array:
	var m := points.size()
	var length := 0.0
	var fine := PackedVector2Array()
	for i in m:
		var a := points[(i - 1 + m) % m]
		var b := points[i]
		var c := points[(i + 1) % m]
		var d := points[(i + 2) % m]
		var parts := maxi(1, ceili(b.distance_to(c) / 0.05))
		for j in parts:
			fine.append(b.cubic_interpolate(c, a, d, float(j) / parts))
	m = fine.size()
	for i in m:
		length += fine[i].distance_to(fine[(i + 1) % m])
	var count := maxi(8, roundi(length / gap))
	var each := length / count
	var out := PackedVector2Array()
	var gone := 0.0
	var next := 0.0
	for i in m:
		var a := fine[i]
		var b := fine[(i + 1) % m]
		var s := a.distance_to(b)
		while out.size() < count and next <= gone + s and s > 0.0:
			out.append(a.lerp(b, (next - gone) / s))
			next += each
		gone += s
	return out

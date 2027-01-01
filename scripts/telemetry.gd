## What a replay says about the driving, for the traces (trace_view.gd): each lap's
## speed, controls and so on, laid along the track so that two laps can be
## compared corner by corner. It works with any replay: older ones, and
## other people's cars in a room, only have where the car was, so what follows from
## that (speed, g, turning) is worked out and the rest is missing.
##
## A run is a car from one moment to another:
##   {from, to, t (seconds into it), x, y, ch: {name: numbers}}, all PackedFloat32Array.
## A path is the way round that laps are laid along: {pts: PackedVector2Array, at: how
##   far round each is, length}.
## A trace is a run laid out in even steps, of metres round the path or of seconds:
##   {n, step, length, by_time, seconds, t, x, y, ch}.
extends RefCounted

const Replay = preload("res://scripts/replay.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")

const G := 9.81
const POINT := 0.1 # m between a path's points
const CELL_VOLTS := 7.7 # what SPEED_PER_KV has the battery at
## A stretch that isn't a timed lap is shown in pieces no longer than this.
const PIECE := 60.0
## A corner turns at least this far, on a line at least this tight (1/m).
const LEAST_TURN := deg_to_rad(32.0)
const LEAST_BEND := 0.1


# --- Recording ---------------------------------------------------------------------------

## A row of Replay.FINE for a car as it's drawn. ctl: [throttle, brake, steering].
static func row(car: CarPhysics.State, visual: Node3D, ctl: Array, speed_class: String, s: CarSetup.Derived, setup: Dictionary) -> PackedFloat32Array:
	var p := visual.position
	var q := visual.quaternion
	var fx := cos(car.heading)
	var fy := sin(car.heading)
	var u := car.vx * fx + car.vy * fy
	var v := -car.vx * fy + car.vy * fx
	var slip_f := 0.0
	var slip_r := 0.0
	if absf(u) > 0.5: # (going slower than this, it says nothing)
		slip_f = atan2(v + car.yawRate * s.a, absf(u)) - car.steer * signf(u)
		slip_r = atan2(v - car.yawRate * s.b, absf(u))
	return PackedFloat32Array([p.x, p.y, p.z, q.x, q.y, q.z, q.w, clampf(ctl[0], 0.0, 1.0), clampf(ctl[1], 0.0, 1.0), clampf(ctl[2], -1.0, 1.0),
		car.steer, Vector2(u, v).length(), car.yawRate, car.ax, car.ay, car.travel[0], car.travel[1], car.travel[2], car.travel[3],
		motor_rpm(car, speed_class, s, setup), slip_f, slip_r])


## The motor's turns a minute: at the car's top speed it's going as fast as its
## battery can spin it. (The petrol engine has its own.)
static func motor_rpm(car: CarPhysics.State, speed_class: String, s: CarSetup.Derived, setup: Dictionary) -> float:
	var cls: Dictionary = CarPhysics.SPEED_CLASSES[speed_class]
	var top := maxf(0.1, float(cls.maxSpeed) * s.maxSpeedFactor)
	if s.petrol:
		return CarPhysics.engine_revs(car.forwardSpeed, car.throttle, top, s.engage, car.spin, car.bog)
	var revs: float = CarSetup.motor_of(setup)[0] if speed_class in ["mtc", "modified"] else 1.0
	return absf(car.forwardSpeed) / top * float(cls.kv) * float(cls.get("volts", CELL_VOLTS)) * revs * (1.0 - car.lock)


# --- Laps ----------------------------------------------------------------------------------

## The start line a replay was recorded with (null: an older one doesn't say).
static func line_of(replay: Dictionary):
	var l = replay.get("line")
	return {"c": Vector2(l[0], l[1]), "d": Vector2(l[2], l[3])} if l is Array and l.size() == 4 else null


## The moment the drawn car crosses the start line, near t (line: {c, d}, its middle and
## the way over it; null: there isn't one). t itself if it doesn't.
static func crossing(replay: Dictionary, car: int, t: float, line, within: float) -> float:
	if line == null:
		return t
	var side := func(at: float) -> float:
		var p := Replay.smooth_pose(replay, car, at)
		return (Vector2(p[0], p[2]) - line.c).dot(line.d)
	var step := 0.01
	var best := INF
	var before: float = side.call(t - within)
	var at := t - within + step
	while at <= t + within:
		var now: float = side.call(at)
		if before < 0.0 and now >= 0.0 and now - before < 1.0:
			var found := at - step * now / (now - before)
			if absf(found - t) < absf(best - t):
				best = found
		before = now
		at += step
	return clampf(best, 0.0, replay.seconds) if is_finite(best) else t


## A car's session, cut into its timed laps and what's between them:
## [{from, to, timed, lap (its number), time}], in order.
static func laps(replay: Dictionary, car: int, line) -> Array:
	var out: Array = []
	var within := 0.2 if Replay.fine_place(replay, car) >= 0 else 0.8 # (a room's news of the others comes late)
	var done := 0.0
	for e in replay.events:
		if e.car != car or e.time <= 0.0 or e.t - e.time < -0.05:
			continue
		var to := crossing(replay, car, e.t, line, within)
		var from := crossing(replay, car, to - e.time, line, within)
		if from < done: # (the last lap's end)
			from = done
		if to - from < 1.0:
			continue
		_pieces(out, done, from)
		out.append({"from": from, "to": to, "timed": true, "lap": int(e.laps), "time": float(e.time)})
		done = to
	_pieces(out, done, replay.seconds)
	return out


static func _pieces(out: Array, from: float, to: float) -> void:
	if to - from < 1.0:
		return
	var n := ceili((to - from) / PIECE)
	for i in n:
		var a := from + (to - from) * i / n
		var b := from + (to - from) * (i + 1) / n
		out.append({"from": a, "to": b, "timed": false, "lap": 0, "time": b - a})


## The quickest of some laps (null: none are timed).
static func quickest(some: Array):
	var best = null
	for l in some:
		if l.timed and (best == null or l.time < best.time):
			best = l
	return best


# --- Runs ----------------------------------------------------------------------------------

static func run(replay: Dictionary, car: int, from: float, to: float) -> Dictionary:
	var fine := Replay.fine_place(replay, car) >= 0
	var hz: float = replay.fine.hz if fine else float(Replay.HZ)
	var t := PackedFloat32Array([from])
	for i in range(floori(from * hz) + 1, ceili(to * hz)):
		if i / hz - from > 1e-3 and to - i / hz > 1e-3:
			t.append(i / hz)
	t.append(to)
	var out := {"from": from, "to": to, "ch": {}}
	if fine:
		_recorded(replay, car, t, out)
	else:
		_worked_out(replay, car, t, out)
	for i in t.size():
		t[i] -= from
	out.t = t
	return out


static func _recorded(replay: Dictionary, car: int, t: PackedFloat32Array, out: Dictionary) -> void:
	var names := Replay.FINE
	var columns: Array = []
	for k in names.size():
		var c := PackedFloat32Array()
		c.resize(t.size())
		columns.append(c)
	for i in t.size():
		var r := Replay.fine_row(replay, car, t[i])
		for k in names.size():
			columns[k][i] = r[k]
	for k in range(7, names.size()):
		out.ch[names[k]] = columns[k]
	out.x = columns[0]
	out.y = columns[2]


## What follows from where the car was.
static func _worked_out(replay: Dictionary, car: int, t: PackedFloat32Array, out: Dictionary) -> void:
	var n := t.size()
	var x := PackedFloat32Array()
	var y := PackedFloat32Array()
	var steer := PackedFloat32Array()
	var speed := PackedFloat32Array()
	var yaw := PackedFloat32Array()
	var step := 1.0 / Replay.HZ
	for i in n:
		var p := Replay.pose(replay, car, t[i])
		x.append(p[0])
		y.append(p[2])
		steer.append(p[7])
		speed.append(Replay.speed(replay, car, t[i]))
		var a := Replay.pose(replay, car, t[i] - step)
		var b := Replay.pose(replay, car, t[i] + step)
		var span := minf(replay.seconds, t[i] + step) - maxf(0.0, t[i] - step)
		yaw.append(angle_difference(_heading(a), _heading(b)) / maxf(span, 1e-3))
	speed = _smooth(speed, 1)
	yaw = _smooth(yaw, 1)
	var ax := PackedFloat32Array()
	var ay := PackedFloat32Array()
	for i in n:
		var a := maxi(0, i - 1)
		var b := mini(n - 1, i + 1)
		ax.append(clampf((speed[b] - speed[a]) / maxf(t[b] - t[a], 1e-3), -40.0, 40.0))
		ay.append(clampf(speed[i] * yaw[i], -60.0, 60.0))
	out.x = x
	out.y = y
	out.ch = {"steer": steer, "speed": speed, "yaw": yaw, "ax": _smooth(ax, 1), "ay": ay}


static func _heading(p: PackedFloat32Array) -> float:
	var nose := Quaternion(p[3], p[4], p[5], p[6]).normalized() * Vector3.RIGHT
	return atan2(nose.z, nose.x)


## Each number the mean of itself and so many either side.
static func _smooth(v: PackedFloat32Array, wide: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(v.size())
	for i in v.size():
		var sum := 0.0
		var a := maxi(0, i - wide)
		var b := mini(v.size() - 1, i + wide)
		for k in range(a, b + 1):
			sum += v[k]
		out[i] = sum / (b - a + 1)
	return out


# --- Along the track --------------------------------------------------------------------------

## The way round, from the lap that the others are laid along.
static func path(lap: Dictionary) -> Dictionary:
	var pts := PackedVector2Array()
	var last := Vector2(lap.x[0], lap.y[0])
	pts.append(last)
	for i in range(1, lap.x.size()):
		var p := Vector2(lap.x[i], lap.y[i])
		var far := last.distance_to(p)
		# (even steps, in a straight line between where it was seen)
		while far >= POINT:
			last = last.move_toward(p, POINT)
			pts.append(last)
			far = last.distance_to(p)
	var end := Vector2(lap.x[-1], lap.y[-1])
	if pts[-1].distance_to(end) > 1e-3 or pts.size() < 2:
		pts.append(end)
	var at := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		at.append(at[-1] + pts[i].distance_to(pts[i - 1]))
	return {"pts": pts, "at": at, "length": maxf(at[-1], POINT)}


## How far round the path a run is at each moment. It never goes back: a car that
## spins or is put back waits until it's past where it had got to.
static func along(lap: Dictionary, way: Dictionary) -> PackedFloat32Array:
	var pts: PackedVector2Array = way.pts
	var at: PackedFloat32Array = way.at
	var n := pts.size()
	var out := PackedFloat32Array([0.0])
	var i := 0 # the bit of the path it's beside
	var far := 0.0
	var last := Vector2(lap.x[0], lap.y[0])
	for k in range(1, lap.x.size() - 1):
		var p := Vector2(lap.x[k], lap.y[k])
		var moved := p.distance_to(last)
		last = p
		var got := _beside(pts, p, maxi(0, i - 20), mini(n - 2, i + ceili(moved / POINT * 2.0) + 10))
		if got.y > 2.5: # lost (it went across, or was put back): anywhere further on, but the nearer the better
			var wide := _beside(pts, p, i, mini(n - 2, i + n / 3))
			if wide.y < 1.5:
				got = wide
		i = mini(int(got.x), n - 2) # (it can round up to the end)
		var f: float = got.x - i
		far = maxf(far, lerpf(at[i], at[i + 1], f))
		out.append(far)
	out.append(way.length)
	return out


## The nearest place on the path to p from its bit a to its bit b: (which, how far off).
static func _beside(pts: PackedVector2Array, p: Vector2, a: int, b: int) -> Vector2:
	var best := Vector2(a, INF)
	for i in range(a, b + 1):
		var from := pts[i]
		var run_on := pts[i + 1] - from
		var f := clampf((p - from).dot(run_on) / maxf(run_on.length_squared(), 1e-9), 0.0, 0.9999)
		var off := p.distance_squared_to(from + run_on * f)
		if off < best.y:
			best = Vector2(i + f, off)
	return Vector2(best.x, sqrt(best.y))


## way null: laid out by time instead.
static func trace(lap: Dictionary, way) -> Dictionary:
	var by_time: bool = way == null
	var at: PackedFloat32Array = lap.t if by_time else along(lap, way)
	var length: float = maxf(0.1, at[-1])
	var n := clampi(ceili(length / (0.02 if by_time else 0.05)), 100, 8000) + 1
	var out := {"n": n, "step": length / (n - 1), "length": length, "by_time": by_time, "seconds": lap.t[-1], "ch": {}}
	# Which two moments each step is between, once for everything.
	var which := PackedInt32Array()
	var part := PackedFloat32Array()
	which.resize(n)
	part.resize(n)
	var i := 0
	for k in n:
		var x: float = minf(length, k * out.step)
		while i < at.size() - 2 and at[i + 1] < x:
			i += 1
		which[k] = i
		part[k] = clampf((x - at[i]) / maxf(at[i + 1] - at[i], 1e-9), 0.0, 1.0)
	var lay := func(v: PackedFloat32Array) -> PackedFloat32Array:
		var o := PackedFloat32Array()
		o.resize(n)
		for k in n:
			var a := which[k]
			o[k] = v[a] + (v[a + 1] - v[a]) * part[k]
		return o
	out.t = lay.call(lap.t)
	out.x = lay.call(lap.x)
	out.y = lay.call(lap.y)
	for name in lap.ch:
		out.ch[name] = lay.call(lap.ch[name])
	return out


## A trace's number at a place along it.
static func value(tr: Dictionary, numbers: PackedFloat32Array, x: float) -> float:
	var at := clampf(x / tr.step, 0.0, tr.n - 1)
	var i := mini(floori(at), tr.n - 2)
	return lerpf(numbers[i], numbers[i + 1], at - i)


## Where along it a trace is so many seconds in.
static func place_at(tr: Dictionary, seconds: float) -> float:
	var t: PackedFloat32Array = tr.t
	var i := clampi(t.bsearch(seconds), 1, tr.n - 1)
	return (i - 1 + clampf((seconds - t[i - 1]) / maxf(t[i] - t[i - 1], 1e-6), 0.0, 1.0)) * tr.step


## How far behind b lap a is at each step (seconds; below 0: ahead).
static func gap(a: Dictionary, b: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(a.n)
	for i in a.n:
		out[i] = a.t[i] - b.t[i]
	return out


# --- Corners ----------------------------------------------------------------------------------

## The path's corners: [{n, right, from, to, apex (m round), start, end (its share of
## the lap: from half way down the straight before to half way down the next)}].
## racing: the track's racing line, all the way round from the start, if it's known. The
## corners are found on that, so that they've the same numbers whoever's lap it is.
static func corners(way: Dictionary, racing := PackedVector2Array()) -> Array:
	var on := way
	if racing.size() > 2:
		var x := PackedFloat32Array()
		var y := PackedFloat32Array()
		for p in racing:
			x.append(p.x)
			y.append(p.y)
		on = path({"x": x, "y": y})
	var pts: PackedVector2Array = on.pts
	var n := pts.size()
	# (so far either way: small corrections aren't corners, least of all on a big track)
	var reach := clampi(roundi(on.length * 0.04), 5, 10)
	if n < reach * 6:
		return []
	var bend := PackedFloat32Array()
	bend.resize(n)
	for i in n:
		var a := maxi(0, i - reach)
		var b := mini(n - 1, i + reach)
		if i - a < 2 or b - i < 2:
			continue
		bend[i] = angle_difference((pts[i] - pts[a]).angle(), (pts[b] - pts[i]).angle()) / ((b - a) / 2.0 * POINT)
	bend = _smooth(bend, 4)
	# Stretches bending the same way...
	var found: Array = []
	var from := -1
	for i in n + 1:
		var way_now := 0.0 if i == n or absf(bend[i]) < LEAST_BEND else signf(bend[i])
		if from >= 0 and way_now != signf(bend[from]):
			found.append([from, i - 1])
			from = -1
		if from < 0 and way_now != 0.0:
			from = i
	# ... joined where the line only straightens for a moment.
	var joined: Array = []
	var gap_most: float = 1.2 + on.length * 0.01 # (drivers call it one corner; more so on a bigger track)
	for f in found:
		if not joined.is_empty() and signf(bend[f[0]]) == signf(bend[joined[-1][0]]) and (f[0] - joined[-1][1]) * POINT < gap_most:
			joined[-1][1] = f[1]
		else:
			joined.append(f)
	# Where each place on it is on the way round.
	var at: PackedFloat32Array = on.at
	if racing.size() > 2:
		var x := PackedFloat32Array()
		var y := PackedFloat32Array()
		for p in pts:
			x.append(p.x)
			y.append(p.y)
		at = along({"x": x, "y": y}, way)
	var out: Array = []
	for f in joined:
		var turn := 0.0
		var apex: int = f[0]
		var half := 0.0
		for i in range(f[0], f[1] + 1):
			turn += bend[i] * POINT
		for i in range(f[0], f[1] + 1): # (half way round it)
			half += bend[i] * POINT
			if absf(half) >= absf(turn) / 2.0:
				apex = i
				break
		if absf(turn) >= LEAST_TURN:
			out.append({"n": out.size() + 1, "right": turn > 0.0, "from": at[f[0]], "to": at[f[1]], "apex": at[apex]})
	for i in out.size():
		out[i].start = 0.0 if i == 0 else (out[i - 1].to + out[i].from) / 2.0
		out[i].end = way.length if i == out.size() - 1 else (out[i].to + out[i + 1].from) / 2.0
	return out


## What was different in each corner, lap a against lap b: [{corner, lost (seconds; below
## 0: gained), why: [a few words each]}].
static func report(a: Dictionary, b: Dictionary, turns: Array) -> Array:
	var out: Array = []
	var behind := gap(a, b)
	for c in turns:
		var why: Array = []
		var one := _corner(a, c)
		var two := _corner(b, c)
		var came: float = (one.came - two.came) * 3.6
		if absf(came) >= 1.5:
			why.append("came in %.0f km/h %s" % [absf(came), "faster" if came > 0.0 else "slower"])
		# Where it slowed down for it: the brakes, or only off the throttle.
		var pedals: bool = one.has("lift") and two.has("lift")
		if pedals and one.brake >= 0.0 and two.brake >= 0.0:
			_say(why, one.brake - two.brake, "braked %.1f m later", "braked %.1f m earlier")
		elif pedals and one.brake >= 0.0:
			why.append("braked, where the other lap didn't")
		elif pedals and two.brake >= 0.0:
			why.append("didn't brake, where the other lap did")
		elif pedals and one.lift >= 0.0 and two.lift >= 0.0:
			_say(why, one.lift - two.lift, "lifted off %.1f m later", "lifted off %.1f m earlier")
		var kmh: float = (one.slowest - two.slowest) * 3.6
		if absf(kmh) >= 0.8:
			why.append("%.0f km/h %s in the middle" % [maxf(1.0, absf(kmh)), "faster" if kmh > 0.0 else "slower"])
		if pedals and one.power >= 0.0 and two.power >= 0.0:
			_say(why, two.power - one.power, "on the power %.1f m sooner", "on the power %.1f m later")
		out.append({"corner": c, "lost": value(a, behind, c.end) - value(a, behind, c.start), "why": why})
	return out


static func _say(why: Array, more: float, positive: String, negative: String) -> void:
	if absf(more) >= 0.3:
		why.append((positive if more > 0.0 else negative) % absf(more))


## How a lap took a corner: its slowest speed, and (m round, -1: it didn't) where the brakes went
## on, the throttle came off and the power went on again.
static func _corner(tr: Dictionary, c: Dictionary) -> Dictionary:
	var a := clampi(roundi(c.start / tr.step), 0, tr.n - 1)
	var b := clampi(roundi(c.end / tr.step), a, tr.n - 1)
	var speed: PackedFloat32Array = tr.ch.speed
	# (the slowest near the corner itself: the first lap may begin from a standstill)
	var slow := clampi(roundi((c.from - 1.0) / tr.step), a, b)
	for i in range(slow, clampi(roundi((c.to + 1.0) / tr.step), a, b) + 1):
		if speed[i] < speed[slow]:
			slow = i
	var out := {"slowest": speed[slow], "came": speed[a]}
	if not tr.ch.has("throttle"):
		return out
	var throttle: PackedFloat32Array = tr.ch.throttle
	var brake: PackedFloat32Array = tr.ch.brake
	out.brake = -1.0
	out.lift = -1.0
	out.power = -1.0
	for i in range(a, slow + 1):
		if out.brake < 0.0 and brake[i] > 0.1:
			out.brake = i * tr.step
		if out.lift < 0.0 and throttle[i] < 0.5 and i > a and throttle[i - 1] >= 0.5:
			out.lift = i * tr.step
	for i in range(slow, b + 1):
		if throttle[i] > 0.5:
			out.power = i * tr.step
			break
	return out

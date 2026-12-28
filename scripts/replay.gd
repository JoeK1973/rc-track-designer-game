## Recording a session and playing it back: where every car was, 20 times a
## second, and their laps (components/drive/replay.ts on the website does the
## same). A replay is a Dictionary:
##   {id, at (ms), what, track (a track as main.gd drives it), speedClass,
##    start: seconds into it of the start signal, minutes, laps: a race's
##    length (0: neither), seconds, cars: [{id, car, name, livery, you}],
##    events: [{t, car, laps, cross, time, best}] as cars cross the line,
##    frames: PackedFloat32Array, STRIDE numbers for each car in each frame}
## The game's own also have, from December 2026 (the website's don't, and nothing needs it):
##   fine: {hz, names, cars: [the ones it has], rows: PackedFloat32Array}: where the
##    cars this computer was driving were, more often, and what their controls,
##    motor and suspension were doing (FINE; scripts/telemetry.gd reads it),
##   line: [x, y, dx, dy], the start line's middle and the way over it,
##   setup: your car's setup, version: the game's, test: driven in Test mode
extends RefCounted

const RaceEnd = preload("res://scripts/race_end.gd")

const HZ := 20
## position x y z, quaternion x y z w, steering, wheel spin, 1 if it's there
const STRIDE := 10
## How long before the start signal it begins (the wait on the grid is left out).
const LEAD := 5.0
## Open practice goes on for as long as you like: this much of the end is kept.
const LONGEST := 30.0 * 60.0
## Less driving than this (metres) isn't worth keeping.
const LEAST_DRIVING := 5.0
const CHUNK := HZ * 60
const FINE_HZ := 50
## What's in each row of `fine`: where the car's drawn, the controls (throttle and brake 0 to 1,
## stick -1 to 1, right positive), the front wheels' angle (rad), m/s, rad/s, m/s² forwards
## and to the right, each wheel's suspension travel (m, up), rpm, and how far each end's
## tyres are pointing from the way they're going (rad).
const FINE := ["x", "y", "z", "qx", "qy", "qz", "qw", "throttle", "brake", "stick", "steer", "speed", "yaw", "ax", "ay",
	"fl", "fr", "rl", "rr", "rpm", "slip_f", "slip_r"]
const FINE_CHUNK := FINE_HZ * 60

var info := {} # empty: not recording
var _chunks: Array = []
var _count := 0 # frames ever taken
var _dropped := 0
var _longest := 0.0
var _from := 0.0 # the clock at the first frame
var _start_at := 0.0
var _events: Array = []
var _last_t := -1.0
var _last := PackedFloat32Array()
var _driven := 0.0
var _fine_chunks: Array = []
var _fine_count := 0
var _fine_dropped := 0
var _last_fine := PackedFloat32Array()


## One car between two moments dt seconds apart (f: 0 to 1). A car put back
## on the track jumps there.
static func _mix(a: PackedFloat32Array, ai: int, b: PackedFloat32Array, bi: int, f: float, dt: float) -> PackedFloat32Array:
	var far := Vector3(b[bi] - a[ai], b[bi + 1] - a[ai + 1], b[bi + 2] - a[ai + 2]).length()
	if far > 0.1 + dt * 40.0 or a[ai + 9] != b[bi + 9]:
		return a.slice(ai, ai + STRIDE) if f < 0.5 else b.slice(bi, bi + STRIDE)
	var out := a.slice(ai, ai + STRIDE)
	for k in [0, 1, 2, 7, 8]:
		out[k] += (b[bi + k] - out[k]) * f
	var p := Vector4(a[ai + 3], a[ai + 4], a[ai + 5], a[ai + 6])
	var q := Vector4(b[bi + 3], b[bi + 4], b[bi + 5], b[bi + 6])
	var r := p.lerp(q if p.dot(q) >= 0.0 else -q, f).normalized()
	out[3] = r.x
	out[4] = r.y
	out[5] = r.z
	out[6] = r.w
	return out


func on() -> bool:
	return not info.is_empty()


## Enough to be worth watching?
func worth_it() -> bool:
	return on() and _driven >= LEAST_DRIVING


## what: {what, track, speedClass, minutes, laps, cars}, and fine_cars if some of
## them have more to say (see sample). longest: only the last
## so many seconds are kept (0: all of it).
func begin(what: Dictionary, longest := 0.0) -> void:
	info = what.duplicate()
	info.at = int(Time.get_unix_time_from_system() * 1000.0)
	info.id = "%d-%d" % [info.at, randi() % 1000000]
	_chunks = []
	_count = 0
	_dropped = 0
	_driven = 0.0
	_longest = longest
	_events = []
	_last_t = -1.0
	_last = PackedFloat32Array()
	_fine_chunks = []
	_fine_count = 0
	_fine_dropped = 0
	_last_fine = PackedFloat32Array()
	_start_at = 0.0


## The clock at the start signal.
func set_start(clock: float) -> void:
	_start_at = clock


## Every frame: the clock (seconds) and every car, in the order of info.cars.
## fine: a row of FINE for each of info.fine_cars.
func sample(clock: float, poses: PackedFloat32Array, fine := PackedFloat32Array()) -> void:
	if not on():
		return
	if _last.is_empty():
		_from = clock
		_put(poses)
		_put_fine(fine)
	else:
		if clock <= _last_t:
			return
		var dt := clock - _last_t
		var next := _from + float(_count) / HZ
		while next <= clock:
			var frame := PackedFloat32Array()
			for i in range(0, poses.size(), STRIDE):
				frame.append_array(_mix(_last, i, poses, i, (next - _last_t) / dt, dt))
			_put(frame)
			next = _from + float(_count) / HZ
		next = _from + float(_fine_count) / FINE_HZ
		while next <= clock and fine.size() == _last_fine.size() and not fine.is_empty():
			_put_fine(_mix_fine(_last_fine, fine, (next - _last_t) / dt, dt))
			next = _from + float(_fine_count) / FINE_HZ
		var most := 0.0
		for i in range(0, poses.size(), STRIDE):
			var far := Vector2(poses[i] - _last[i], poses[i + 2] - _last[i + 2]).length()
			if far <= 0.1 + dt * 40.0:
				most = maxf(most, far)
		_driven += most
	_last_t = clock
	_last = poses
	_last_fine = fine


func _put(frame: PackedFloat32Array) -> void:
	if _count % CHUNK == 0:
		_chunks.append(PackedFloat32Array())
		if _longest > 0.0 and (_chunks.size() - 2) * 60.0 >= _longest:
			_chunks.pop_front()
			_dropped += CHUNK
	_chunks[-1].append_array(frame)
	_count += 1


## Every car's row between two moments dt seconds apart (one put back on the track jumps).
static func _mix_fine(a: PackedFloat32Array, b: PackedFloat32Array, f: float, dt: float) -> PackedFloat32Array:
	var out := a.duplicate()
	var wide := FINE.size()
	for o in range(0, a.size(), wide):
		if Vector3(b[o] - a[o], b[o + 1] - a[o + 1], b[o + 2] - a[o + 2]).length() > 0.1 + dt * 40.0:
			if f >= 0.5:
				for k in wide:
					out[o + k] = b[o + k]
			continue
		var turn := 1.0 if a[o + 3] * b[o + 3] + a[o + 4] * b[o + 4] + a[o + 5] * b[o + 5] + a[o + 6] * b[o + 6] >= 0.0 else -1.0
		for k in wide:
			out[o + k] += (b[o + k] * (turn if k > 2 and k < 7 else 1.0) - out[o + k]) * f
	return out


func _put_fine(rows: PackedFloat32Array) -> void:
	if rows.is_empty():
		return
	if _fine_count % FINE_CHUNK == 0:
		_fine_chunks.append(PackedFloat32Array())
		if _longest > 0.0 and (_fine_chunks.size() - 2) * 60.0 >= _longest:
			_fine_chunks.pop_front()
			_fine_dropped += FINE_CHUNK
	_fine_chunks[-1].append_array(rows)
	_fine_count += 1


## A car crossed the line (cross: on the race clock; time: the lap just done,
## best: its best so far; -1 for none or not known).
func lap(clock: float, car: int, laps: int, cross: float, time: float, best: float) -> void:
	if on():
		_events.append({"t": clock, "car": car, "laps": laps, "cross": cross, "time": time, "best": best})


## What there is so far (empty: nothing worth watching). It carries on recording.
func so_far() -> Dictionary:
	if not worth_it():
		return {}
	var frames := PackedFloat32Array()
	for chunk: PackedFloat32Array in _chunks:
		frames.append_array(chunk)
	var from := _from + float(_dropped) / HZ
	var out := info.duplicate()
	out.start = _start_at - from
	out.seconds = float(_count - _dropped - 1) / HZ
	out.events = _events.map(func(e: Dictionary) -> Dictionary:
		var moved := e.duplicate()
		moved.t = minf(e.t - from, out.seconds) # (the last lap ends it, just after the last frame)
		return moved)
	out.frames = frames
	out.erase("fine_cars")
	if _fine_count > 0:
		var rows := PackedFloat32Array()
		for chunk: PackedFloat32Array in _fine_chunks:
			rows.append_array(chunk)
		# (both begin at the same moment: the same whole minutes have been dropped)
		if _fine_dropped / FINE_CHUNK == _dropped / CHUNK:
			out.fine = {"hz": FINE_HZ, "names": FINE.duplicate(), "cars": info.fine_cars.duplicate(), "rows": rows}
	return out


func finish() -> Dictionary:
	var out := so_far()
	info = {}
	_chunks = []
	_fine_chunks = []
	_last = PackedFloat32Array()
	return out


# --- Playing one back --------------------------------------------------------------

## Where a car is at t seconds (see STRIDE).
static func pose(replay: Dictionary, car: int, t: float) -> PackedFloat32Array:
	var frames: PackedFloat32Array = replay.frames
	var size: int = replay.cars.size() * STRIDE
	var last := frames.size() / size - 1
	var at := clampf(t * HZ, 0.0, last)
	var i := mini(floori(at), maxi(0, last - 1))
	var j := mini(i + 1, last)
	return _mix(frames, i * size + car * STRIDE, frames, j * size + car * STRIDE, at - i, 1.0 / HZ)


## Which of the rows in `fine` are this car's (-1: none).
static func fine_place(replay: Dictionary, car: int) -> int:
	var fine = replay.get("fine")
	# (a later version's, with other things in it, is left alone)
	return fine.cars.find(car) if fine is Dictionary and fine.get("names") == FINE else -1


## One car's row of FINE at t seconds; empty: it has none.
static func fine_row(replay: Dictionary, car: int, t: float) -> PackedFloat32Array:
	var place := fine_place(replay, car)
	if place < 0:
		return PackedFloat32Array()
	var rows: PackedFloat32Array = replay.fine.rows
	var hz: float = replay.fine.hz
	var wide := FINE.size()
	var size: int = replay.fine.cars.size() * wide
	var last := rows.size() / size - 1
	if last < 0:
		return PackedFloat32Array()
	var at := clampf(t * hz, 0.0, last)
	var i := mini(floori(at), maxi(0, last - 1))
	var j := mini(i + 1, last)
	return _mix_fine(rows.slice(i * size + place * wide, i * size + (place + 1) * wide),
		rows.slice(j * size + place * wide, j * size + (place + 1) * wide), at - i, 1.0 / hz)


## Where to draw a car at t seconds (as pose has it), on a smooth curve through what was
## recorded: in slow motion, straight lines from one to the next look like jerks.
static func smooth_pose(replay: Dictionary, car: int, t: float) -> PackedFloat32Array:
	var out := pose(replay, car, t)
	var place := fine_place(replay, car)
	var rows: PackedFloat32Array = replay.fine.rows if place >= 0 else replay.frames
	var hz: float = replay.fine.hz if place >= 0 else float(HZ)
	var wide := FINE.size() if place >= 0 else STRIDE
	var size: int = (replay.fine.cars.size() if place >= 0 else replay.cars.size()) * wide
	var first := (place if place >= 0 else car) * wide
	var last := rows.size() / size - 1
	if last < 1 or out[9] < 0.5:
		return out
	var at := clampf(t * hz, 0.0, last)
	var i := mini(floori(at), last - 1)
	var f := at - i
	var spots: Array = [] # the one before, the two it's between, and the one after
	var turns: Array = []
	for k in 4:
		var o := clampi(i - 1 + k, 0, last) * size + first
		spots.append(Vector3(rows[o], rows[o + 1], rows[o + 2]))
		turns.append(Vector4(rows[o + 3], rows[o + 4], rows[o + 5], rows[o + 6]))
	var most := 0.1 + 40.0 / hz
	if spots[1].distance_to(spots[2]) > most: # put back on the track
		var o: int = 1 if f < 0.5 else 2
		spots = [spots[o], spots[o], spots[o], spots[o]]
		turns = [turns[o], turns[o], turns[o], turns[o]]
	if spots[0].distance_to(spots[1]) > most:
		spots[0] = spots[1]
		turns[0] = turns[1]
	if spots[3].distance_to(spots[2]) > most:
		spots[3] = spots[2]
		turns[3] = turns[2]
	for k in 4:
		if turns[1].dot(turns[k]) < 0.0:
			turns[k] = -turns[k]
	var p: Vector3 = spots[1].cubic_interpolate(spots[2], spots[0], spots[3], f)
	var q: Vector4 = turns[1].cubic_interpolate(turns[2], turns[0], turns[3], f).normalized()
	out[0] = p.x
	out[1] = p.y
	out[2] = p.z
	out[3] = q.x
	out[4] = q.y
	out[5] = q.z
	out[6] = q.w
	return out


## A replay of just one car, between two moments (a lap to keep). offset in it: how much
## less every time in it is.
static func cut(replay: Dictionary, car: int, from: float, to: float) -> Dictionary:
	# (every 0.1 s is a moment in both recordings)
	var a := maxi(0, floori(from * 10.0) - 2)
	var b := mini(floori(replay.seconds * 10.0), ceili(to * 10.0) + 2)
	var out := {"cars": [replay.cars[car]], "offset": a / 10.0, "seconds": (b - a) / 10.0, "speedClass": replay.speedClass,
		"frames": _cut(replay.frames, STRIDE, replay.cars.size(), car, a * HZ / 10, b * HZ / 10)}
	var place := fine_place(replay, car)
	if place >= 0:
		var hz: int = replay.fine.hz
		out.fine = {"hz": hz, "names": replay.fine.names, "cars": [0],
			"rows": _cut(replay.fine.rows, FINE.size(), replay.fine.cars.size(), place, a * hz / 10, b * hz / 10)}
	return out


static func _cut(rows: PackedFloat32Array, wide: int, cars: int, which: int, a: int, b: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in range(a, b + 1):
		var o := (i * cars + which) * wide
		if o + wide <= rows.size():
			out.append_array(rows.slice(o, o + wide))
	return out


## How fast a car is going at t, in m/s.
static func speed(replay: Dictionary, car: int, t: float) -> float:
	var from := maxf(0.0, t - 0.05)
	var to := minf(replay.seconds, t + 0.05)
	if to <= from:
		return 0.0
	var a := pose(replay, car, from)
	var b := pose(replay, car, to)
	var v := Vector2(b[0] - a[0], b[2] - a[2]).length() / (to - from)
	return 0.0 if v > 45.0 else v # (put back on the track)


## The cars in race order at t seconds: [{index (in cars), laps, cross, best,
## finished, last (the lap before), lapFrom (when this one began)}]; -1: not known.
static func places(replay: Dictionary, t: float) -> Array:
	var out: Array = []
	for i in replay.cars.size():
		out.append({"index": i, "laps": 0, "cross": -1.0, "best": -1.0, "finished": false, "last": -1.0, "lapFrom": -1.0})
	var flag := -1.0 # the winner's time: the others finish at their next crossing
	if replay.laps > 0:
		for e in replay.events:
			if e.laps >= replay.laps and (flag < 0.0 or e.cross < flag):
				flag = e.cross
	for e in replay.events:
		if e.t > t or e.car >= out.size() or out[e.car].finished:
			continue
		var p: Dictionary = out[e.car]
		p.laps = int(e.laps)
		p.cross = e.cross
		p.best = e.best
		p.lapFrom = e.t
		if e.time > 0.0:
			p.last = e.time
		p.finished = RaceEnd.finishes(p.laps, e.cross, replay.laps, flag) if replay.laps > 0 else replay.minutes > 0 and e.cross >= replay.minutes * 60.0
	out.sort_custom(func(a, b) -> bool:
		if a.laps != b.laps:
			return a.laps > b.laps
		if a.laps > 0 and a.cross != b.cross:
			return a.cross < b.cross
		return a.index < b.index)
	return out

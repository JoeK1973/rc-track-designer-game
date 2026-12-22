## Recording a session and playing it back: where every car was, 20 times a
## second, and their laps (components/drive/replay.ts on the website does the
## same). A replay is a Dictionary:
##   {id, at (ms), what, track (a track as main.gd drives it), speedClass,
##    start: seconds into it of the start signal, minutes, laps: a race's
##    length (0: neither), seconds, cars: [{id, car, name, livery, you}],
##    events: [{t, car, laps, cross, time, best}] as cars cross the line,
##    frames: PackedFloat32Array, STRIDE numbers for each car in each frame}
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


## what: {what, track, speedClass, minutes, laps, cars}. longest: only the last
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
	_start_at = 0.0


## The clock at the start signal.
func set_start(clock: float) -> void:
	_start_at = clock


## Every frame: the clock (seconds) and every car, in the order of info.cars.
func sample(clock: float, poses: PackedFloat32Array) -> void:
	if not on():
		return
	if _last.is_empty():
		_from = clock
		_put(poses)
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
		var most := 0.0
		for i in range(0, poses.size(), STRIDE):
			var far := Vector2(poses[i] - _last[i], poses[i + 2] - _last[i + 2]).length()
			if far <= 0.1 + dt * 40.0:
				most = maxf(most, far)
		_driven += most
	_last_t = clock
	_last = poses


func _put(frame: PackedFloat32Array) -> void:
	if _count % CHUNK == 0:
		_chunks.append(PackedFloat32Array())
		if _longest > 0.0 and (_chunks.size() - 2) * 60.0 >= _longest:
			_chunks.pop_front()
			_dropped += CHUNK
	_chunks[-1].append_array(frame)
	_count += 1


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
	return out


func finish() -> Dictionary:
	var out := so_far()
	info = {}
	_chunks = []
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

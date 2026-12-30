## Another player's car, drawn smoothly from the packets their game sends (the
## website's components/drive/carStream.ts is the same: change both together).
##
## Each packet says when it was sent, by the sender's own clock, so cars move as
## they really did however unevenly the packets arrive: held up together, out
## of order, or read a frame late. They're drawn a little in the past, so there's
## a packet either side: as little as the connection allows (LEAST to MOST). When
## packets stop coming a car carries on as it was going for a moment, and is
## eased back to its place when they return.
extends RefCounted

const INTERVAL := 1000.0 / 30.0 # ms between packets
const LEAST := 75.0 # ms drawn in the past, more than the quickest packets take
const MOST := 260.0
const KEEP := 40 # packets
const WINDOW := 60 # packets whose lateness counts (2 s)
const GUESS := 250.0 # ms a car carries on for without packets
const EASE := 90.0 # ms to be eased back
const TURN := ["heading", "roll"]
const STRAIGHT := ["vx", "vy", "yawRate", "steer", "wheelSpin", "z", "pitch"]

var heard := -INF # our clock, when the last packet came
var delay := LEAST

var _list: Array = [] # in the order they were sent; "at": the sender's clock (ms)
var _quickest := INF # our clock less the sender's, for the packets that come quickest
var _late := PackedFloat32Array() # how much longer than that each of the last ones took
var _play := NAN # the sender's clock at what's drawn
var _seen := NAN # our clock then
var _guessed = null # the packet we carried on from, last frame
var _off := Vector3.ZERO # what's left to ease back: x, y, heading


## Its newest packet ({} when there's none).
func latest() -> Dictionary:
	return _list[-1] if not _list.is_empty() else {}


## sent: the sender's clock in ms (below 0: an older version, which doesn't say).
func add(s: Dictionary, sent: float, now: float) -> void:
	heard = now
	var newest: float = _list[-1].at if not _list.is_empty() else NAN
	if sent < 0.0:
		# About evenly apart, following when they come.
		sent = now
		if not is_nan(newest) and absf(now - newest - INTERVAL) < 150.0:
			sent = newest + INTERVAL + (now - newest - INTERVAL) * 0.2
	elif not is_nan(newest) and absf(sent - newest) > 10000.0:
		forget() # (their clock's started again)
	s["at"] = sent
	var i := _list.size()
	while i > 0 and _list[i - 1].at > sent:
		i -= 1
	if i > 0 and _list[i - 1].at == sent:
		return
	_list.insert(i, s)
	if _list.size() > KEEP:
		_list.pop_front()
	var took := now - sent
	# (creeping up, for clocks that don't quite agree and routes that change)
	_quickest = took if took < _quickest else _quickest + minf((took - _quickest) * 0.01, 0.5)
	_late.append(took - _quickest)
	if _late.size() > WINDOW:
		_late.remove_at(0)
	var order := _late.duplicate()
	order.sort()
	# (all but the odd one: those are carried over)
	delay = clampf(order[int((order.size() - 1) * 0.96)] + INTERVAL * 1.5, LEAST, MOST)


func forget() -> void:
	_list.clear()
	_late.clear()
	_quickest = INF
	_play = NAN
	_guessed = null
	_off = Vector3.ZERO


## The car as it should be drawn at `now` (null: nothing's come yet). A pose with
## "from" has been carried on past its last packet, which was there.
func pose(now: float):
	if _list.is_empty():
		return null
	var due := now - _quickest - delay
	var dt := now - _seen
	if is_nan(_play) or dt < 0.0 or absf(due - _play - dt) > 500.0:
		_play = due
		_guessed = null
		_off = Vector3.ZERO
		dt = 0.0
	else:
		# Time runs evenly, up to a tenth fast or slow to get to where it should be.
		_play += dt + clampf(due - _play - dt, -0.1 * dt, 0.1 * dt)
	_seen = now
	var out := _at(_play)
	if _guessed != null and not is_same(_list[-1], _guessed):
		var was := _carry_on(_guessed, _play)
		_off += Vector3(was.x - out.x, was.y - out.y, angle_difference(out.heading, was.heading))
		if Vector2(_off.x, _off.y).length() > 1.0: # (it's been put somewhere else)
			_off = Vector3.ZERO
	_guessed = _list[-1] if out.has("from") else null
	_off *= exp(-dt / EASE)
	out.x += _off.x
	out.y += _off.y
	out.heading += _off.z
	return out


func _at(t: float) -> Dictionary:
	var last: Dictionary = _list[-1]
	if t >= last.at:
		return _carry_on(last, t)
	var i := _list.size() - 1
	while i > 0 and _list[i - 1].at > t:
		i -= 1
	if i == 0:
		return _list[0].duplicate()
	return between(_list[i - 1], _list[i], t)


## From a to b, leaving and arriving at the speeds they say.
static func between(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var ms: float = b.at - a.at
	var u: float = (t - a.at) / ms
	var secs := ms / 1000.0
	var pa := Vector2(a.x, a.y)
	var pb := Vector2(b.x, b.y)
	var va := Vector2(a.vx, a.vy)
	var vb := Vector2(b.vx, b.vy)
	if pa.distance_to(pb) > maxf(va.length(), vb.length()) * secs * 1.5 + 0.25:
		return a.duplicate() # (picked up and put down: no sliding across)
	var out := a.duplicate()
	var p := pa.lerp(pb, u) if ms > 400.0 else _curve(pa, pb, va * secs, vb * secs, u)
	out.x = p.x
	out.y = p.y
	for k in TURN:
		out[k] = a[k] + angle_difference(a[k], b[k]) * u
	for k in STRAIGHT:
		out[k] = lerpf(a[k], b[k], u)
	return out


static func _curve(a: Vector2, b: Vector2, ta: Vector2, tb: Vector2, u: float) -> Vector2:
	# (any faster than this and it would back up first: a car let go just before b)
	var most := 3.0 * a.distance_to(b)
	ta = ta.limit_length(most)
	tb = tb.limit_length(most)
	var u2 := u * u
	var u3 := u2 * u
	return a * (2.0 * u3 - 3.0 * u2 + 1.0) + ta * (u3 - 2.0 * u2 + u) + b * (3.0 * u2 - 2.0 * u3) + tb * (u3 - u2)


## Past a packet: on as it was going, still gaining or losing speed as it was.
func _carry_on(s: Dictionary, t: float) -> Dictionary:
	var secs := clampf(t - s.at, 0.0, GUESS) / 1000.0
	var out := s.duplicate()
	out["from"] = Vector2(s.x, s.y)
	var a := Vector2.ZERO
	var i := _list.find(s)
	if i > 0:
		var before: Dictionary = _list[i - 1]
		if s.at - before.at < 150.0:
			a = (Vector2(s.vx, s.vy) - Vector2(before.vx, before.vy)) / ((s.at - before.at) / 1000.0)
			a = a.limit_length(12.0) # (a knock isn't)
	var v := Vector2(s.vx, s.vy)
	if a.dot(v) < 0.0: # (slowing down: never backwards)
		secs = minf(secs, maxf(0.0, -v.length_squared() / a.dot(v)))
	var p := Vector2(s.x, s.y) + v * secs + a * (0.5 * secs * secs)
	out.x = p.x
	out.y = p.y
	out.heading = s.heading + s.yawRate * secs
	return out

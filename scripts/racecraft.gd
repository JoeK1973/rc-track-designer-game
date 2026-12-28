## How a computer driver races the cars round it. Twenty times a second it decides
## where across the track to be (q, see racing_lanes.gd), the fastest it may go because
## of a car ahead (cap) and how hard to press on (pace); the driver does the rest.
##  - It sees others only as far as its vision goes, and a reaction time late.
##  - Passing is up to the car behind: it goes only if it should be alongside by the
##    turn-in, and backs out if it isn't.
##  - A car that's alongside is left its room. A defender moves once, before that.
##  - Being lapped, it always gives way.
extends RefCounted

const TICK := 0.05 # s between decisions

var driver # Ai.AiDriver
var id
var lanes # RacingLanes
var who # DriverCharacter
var rng: RandomNumberGenerator
var long := 0.43 # m, the car
var wide := 0.19
var stopping := 4.5 # m/s² it counts on when following
# What it has decided.
var q := 0.0
var cap := INF
var pace := 1.0
var doing := "" # "pass", "yield", "defend" or nothing
# How it's getting on.
var _target = null # who it's passing or giving way to
var _to := 0.0 # the side it does it on
var _since := 0.0 # s doing it
var _stopped := 0.0 # s the car ahead has been in trouble
var _round := false # it's going round one that's stopped or in trouble
var _held := 0.0 # s stuck behind someone
var _behind := 0.0 # s in all behind the same one
var _behind_who = null
var _wait := 0.0 # s before it tries to pass again
var _running := 0.0 # s since the start
var _noticed := {} # id -> s in view
var _form := {} # id -> their speed against what this driver would do there, lately
var _still := 0.0 # s it's been standing
var _patience := 1.0 # how long before it creeps out of a jam
var _press := 1.0 # how hard it goes when it's after someone (speed)
var _ahead := {} # id -> laps they're ahead by (whole), and how long that's been so
var _defended := -1 # the corner it last thought about defending
var pressed := false # someone's right behind
var nearby: Array = [] # where everyone is
# Counted, for tuning.
var tried := 0
var made := 0
var gave_way := 0


func _init(for_driver, racing_lanes, character, car_id) -> void:
	driver = for_driver
	lanes = racing_lanes
	who = character
	id = car_id
	rng = driver.rng
	long = 0.43 * float(driver.size.long)
	wide = 0.19 * float(driver.size.wide)
	if driver.size.has("brake"):
		stopping = 3.0
	_patience = rng.randf_range(0.3, 1.0)
	_press = 1.0 + (driver.reserve() - 1.0) * lerpf(0.35, 1.0, who.of("aggression"))


func think(traffic) -> void:
	_running += TICK
	_wait -= TICK
	_since += TICK
	cap = INF
	pace = 1.0
	pressed = false
	nearby = traffic.now
	var me = null
	for c in traffic.now:
		if c.id == id:
			me = c
	if me == null:
		return
	var v: float = maxf(me.v, 0.0)
	var late := lerpf(0.4, 0.1, who.of("reactions"))
	var others := _look_round(traffic, me, v, late)
	var corner := _next_corner(me.i)
	var aggression: float = who.of("aggression")
	var want := 0.0 # the q it would like
	# --- Giving way to a car that's lapping it: always ---
	var lapper = null
	for o in others:
		if o.up >= 1 and o.gap < long * 1.2 and o.gap > -(1.0 + v * 0.45) and (lapper == null or o.gap > lapper.gap):
			lapper = o
	if lapper != null:
		if doing != "yield":
			gave_way += 1
			_begin("yield", lapper.id, _side_to_yield(me, lapper, v))
		want = _to
		var tight: bool = lanes.reach[1 if _to > 0.0 else 0][me.i] < wide + 0.06
		pace = 0.8 if tight else 0.88
		if _since > 6.0: # (they aren't coming past: nearly stop hiding, but stay out of the way)
			pace = 0.7
	elif doing == "yield":
		doing = ""
	# --- Passing ---
	var rival = null # the next car ahead that's in the way
	for o in others:
		if o.gap > 0.0 and o.gap < 1.2 + v * 0.5 and (rival == null or o.gap < rival.gap):
			rival = o
	if doing == "pass":
		var t = null
		for o in others:
			if o.id == _target:
				t = o
		if t == null or t.gap < -long * 1.25:
			if t != null:
				made += 1
			doing = ""
			_held = 0.0
		elif _since > 8.0 or (corner.turned and _since > 0.3 and not _round and t.gap - maxf(0.0, v - t.v) * 0.3 > long * (lerpf(0.5, 1.0, aggression) + 0.4 * _impatience())):
			# Not alongside at the turn-in: it's the other car's corner.
			doing = ""
			_wait = lerpf(5.0, 1.2, aggression)
		else:
			if _round and t.v > driver.free_speed(t.i) * 0.7: # (it's going again: a pass like any other)
				_round = false
			# (over far enough to be clear, then all the way as it gets alongside)
			want = _to if t.gap < long * 1.1 or corner.away < 0.5 else _to * clampf(absf(lanes.share(me.i, t.y + _to * (wide * 1.35 + 0.05))), 0.3, 1.0)
			pace = 1.0 # (it's on its lunge speeds)
	if doing == "" and rival != null and lapper == null:
		_stopped = _stopped + TICK if rival.v < maxf(0.8, driver.free_speed(rival.i) * 0.45) else 0.0
		var slow: bool = _running > 3.0 and _stopped > 0.2
		if rival.up == 0 and _running > 3.0 and rival.gap < 1.0 + v * 0.3: # (going after them)
			pace = lerpf(1.0, _press, 0.6)
		if driver.free_speed(me.i) > rival.v * 1.01 and rival.gap < long * 1.5 + v * 0.13:
			_held += TICK
			_behind = _behind + TICK if rival.id == _behind_who else 0.0
			_behind_who = rival.id
		else:
			_held = maxf(0.0, _held - TICK * 0.5)
		if slow or (_wait <= 0.0 and _running > 2.0 and _held > (0.15 if rival.up <= -1 else lerpf(0.9, 0.05, aggression))):
			var to := _way_past(me, rival, others, v, corner, aggression, slow)
			if to != 0.0:
				tried += 1
				_begin("pass", rival.id, to)
				_round = slow
				want = to
	elif doing == "":
		_held = 0.0
	# --- Defending: one move, before the braking, and not once they're alongside ---
	var chaser = null
	for o in others:
		if o.gap < 0.0 and o.up == 0 and (chaser == null or o.gap > chaser.gap):
			chaser = o
	if chaser != null and chaser.gap > -(long + 0.3 + v * 0.12):
		pressed = true
	if doing == "defend":
		if corner.index != _defended or (chaser == null and not corner.turned): # (held to the apex: no cutting back)
			doing = ""
		else:
			want = _to * lerpf(0.3, 0.7, who.of("defending"))
	elif doing == "" and pressed and not corner.turned and corner.index != _defended and corner.away < v * 1.1 and corner.away > v * 0.3 \
			and chaser.gap < -long * 1.05 and chaser.v > v * 0.98 and _running > 3.0:
		_defended = corner.index
		if rng.randf() < who.of("defending") * 0.9 and lanes.reach[1 if corner.way > 0.0 else 0][me.i] > wide * 0.7:
			_begin("defend", chaser.id, corner.way)
			want = _to * 0.5
	# Off the line on the grid (or anywhere) with cars about: hold that side for now.
	if _running < 4.0 and doing == "":
		for o in others:
			if absf(o.gap) < long * 2.5:
				want = q
	# --- Room for whoever's alongside ---
	var i: int = me.i
	var y: float = lanes.across(i, want)
	var low := -INF
	var high := INF
	var room: float = wide + lerpf(0.12, 0.06, aggression) * wide / 0.19
	for o in others:
		var near: float = long * 1.12 + (maxf(0.0, (o.v - v) * 0.35) if o.gap < 0.0 else maxf(0.0, (v - o.v) * 0.2))
		if absf(o.gap) > near:
			continue
		if o.gap > long * 0.95 and absf(o.dy) < wide * 0.8: # (straight behind it: followed, not alongside)
			continue
		if o.gap < -long * 0.95 and absf(o.dy) < wide * 0.8:
			continue
		if o.dy > 0.0:
			high = minf(high, o.y - room)
		else:
			low = maxf(low, o.y + room)
		# No room for both: the one with its nose behind gives it up.
		if absf(o.dy) < room * 0.95 and o.gap > 0.05:
			cap = minf(cap, o.v - 0.4)
	if low > high:
		y = (low + high) * 0.5
		cap = minf(cap, v * 0.96)
	else:
		y = clampf(y, low, high)
	if low > -INF or high < INF:
		want = lanes.share(i, y)
	# --- Not into the back of anyone ---
	for o in others:
		if o.gap <= 0.0:
			continue
		var there: float = lanes.across(o.i, want)
		var across_now := absf(o.dy)
		var clear := wide + 0.05
		if across_now > clear and absf(o.y - there) > clear * 0.9:
			continue
		if across_now > clear and o.gap < long: # (alongside: dealt with above)
			continue
		var least := long * 1.06 + (0.02 if doing == "pass" else lerpf(0.2, 0.03, aggression)) + v * 0.01
		var spare: float = o.gap - least
		# How slow it may soon be: braking on, or on its way to a corner on a slower line than this one.
		var theirs := lerpf(o.least, o.v, aggression * 0.6)
		var off_line: float = lanes.share(o.i, o.y)
		if absf(off_line) > 0.2:
			var gap: float = lanes.length / lanes.n
			for part in [0.1, 0.2, 0.35, 0.5]:
				var on: float = o.v * part
				var at: int = (o.i + int(on / gap)) % lanes.n
				var slowest: float = driver.speed_across(at, off_line) * 0.97
				cap = minf(cap, sqrt(slowest * slowest + 2.0 * stopping * maxf(0.0, spare + on)))
		cap = minf(cap, sqrt(theirs * theirs + 2.0 * stopping * spare) if spare > 0.0 else maxf(0.0, theirs + spare * 5.0))
	# Everyone waiting for everyone else in a heap: after a moment it creeps out.
	_still = _still + TICK if v < 0.3 and _running > 3.0 else maxf(0.0, _still - TICK * 0.5)
	if _still > _patience:
		cap = maxf(cap, 1.2)
	q = want


## The others it knows about: {id, i, y, v, least (v, if it brakes on), gap (m ahead, + in front), dy (m to the side
## of it), up (whole laps ahead of it)}.
func _look_round(traffic, me: Dictionary, v: float, late: float) -> Array:
	var out: Array = []
	var ago := roundi(late / TICK)
	var sight: float = who.of("vision")
	var front := 1.2 + v * lerpf(0.4, 1.2, sight)
	var back := 0.7 + v * lerpf(0.12, 0.6, sight)
	for o in traffic.seen(ago):
		if o.id == id:
			continue
		# (it knows how fast they're going and whether they're braking, so where they'll have got to)
		var since := ago * TICK
		var speed: float = maxf(0.0, o.v + o.a * since)
		var least := speed
		if o.a < 0.0: # (braking for a corner, not to a stop)
			speed = maxf(speed, minf(o.v, driver.free_speed(o.i) * 0.9))
		var gap := fposmod(o.s + (o.v + speed) * 0.5 * since - me.s, lanes.length)
		if gap > lanes.length * 0.5:
			gap -= lanes.length
		var up := roundi(o.laps - me.laps - gap / lanes.length)
		var held: Array = _ahead.get(o.id, [0, 0, 0.0])
		if up == held[1]:
			held[2] += TICK
			if held[2] > 0.6: # (at the line the counts can differ for a moment)
				held[0] = up
		else:
			held[1] = up
			held[2] = 0.0
		_ahead[o.id] = held
		if gap > front or gap < -back or absf(o.y - me.y) > 3.0:
			_noticed.erase(o.id)
			continue
		var watched: float = _noticed.get(o.id, 0.0) + TICK
		_noticed[o.id] = watched
		_form[o.id] = lerpf(_form.get(o.id, 1.0), clampf(speed / maxf(1.0, driver.free_speed(o.i)), 0.3, 1.1), TICK / 0.6)
		if watched < (1.0 - sight) * 0.45:
			continue
		var i: int = o.i
		out.append({"id": o.id, "i": i, "y": o.y, "v": speed, "least": least, "gap": gap, "dy": o.y - me.y, "up": held[0]})
	return out


## How fed up it is with sitting behind the same car, 0 to 1: it takes smaller chances then.
func _impatience() -> float:
	return clampf(_behind / lerpf(25.0, 8.0, who.of("aggression")), 0.0, 1.0)


func _begin(what: String, target, to: float) -> void:
	doing = what
	_target = target
	_to = to
	_since = 0.0


## The next corner: {index, away (m to the turn-in), turned (it's past that, before the
## apex), way (the side its inside is on)}.
func _next_corner(i: int) -> Dictionary:
	var best := {"index": -1, "away": INF, "turned": false, "way": 0.0, "turn": i}
	var nearest := INF
	for k in driver.corners.size():
		var c: Dictionary = driver.corners[k]
		var apex: float = lanes.ahead(i, c.apex)
		if apex < nearest:
			nearest = apex
			var turn: float = lanes.ahead(i, c.turn)
			var turned := turn > apex
			best = {"index": k, "away": 0.0 if turned else turn, "turned": turned, "way": c.way, "turn": c.turn}
	return best


## Which side to let a lapping car by on: away from where it is, else where there's most room.
func _side_to_yield(me: Dictionary, o: Dictionary, v: float) -> float:
	if absf(o.dy) > wide * 0.7:
		return -signf(o.dy)
	if absf(me.y) > wide * 0.8:
		return signf(me.y)
	var sums := [0.0, 0.0]
	var gap: float = lanes.length / lanes.n
	for k in range(0, int(maxf(1.5, v * 0.9) / gap), 4):
		for w in 2:
			sums[w] += lanes.reach[w][(me.i + k) % lanes.n]
	return 1.0 if sums[1] > sums[0] else -1.0


## A way past the car ahead: the side to go (1 or -1), or 0 if there's nothing on.
func _way_past(me: Dictionary, o: Dictionary, others: Array, v: float, corner: Dictionary, aggression: float, slow: bool) -> float:
	if corner.turned and not slow: # (wait for the way out)
		return 0.0
	var best := 0.0
	var best_by := 0.0
	var gap: float = lanes.length / lanes.n
	var steps := int(maxf(1.0, corner.away) / gap)
	for to: float in [1.0, -1.0]:
		var w := 1 if to > 0.0 else 0
		# Room for the two of them, where they'd be side by side.
		var fits := true
		var need: float = wide + 0.07
		var over := int(minf(corner.away, 1.0 + v * 0.35) / gap) if not slow else int(0.8 / gap)
		for k in range(0, maxi(over, 3), 3):
			var there: float = to * lanes.reach[w][(o.i + k) % lanes.n]
			if (there - o.y) * to < need:
				fits = false
				break
		if not fits:
			continue
		# Someone else already there?
		for other in others:
			if other.id != o.id and absf(other.gap) < long * 1.3 and other.dy * to > 0.05 and absf(other.dy) < wide * 2.5:
				fits = false
		if not fits:
			continue
		if slow:
			var spare: float = lanes.reach[w][o.i]
			if spare > best_by:
				best_by = spare
				best = to
			continue
		# How much it makes up by the turn-in, if they go on as they are.
		var theirs: float = o.v
		var mine := v
		var left: float = o.gap
		var usual: float = _form.get(o.id, 1.0)
		var ds := 3.0 * gap
		for k in range(0, steps, 3):
			var at: int = (me.i + k) % lanes.n
			var moved := minf(1.0, k * gap / 3.0) # (it takes a few metres to get there)
			mine = minf(lerpf(minf(driver.free_speed(at), driver.lunge_speed(at, to)), driver.lunge_speed(at, to), moved), sqrt(mine * mine + 2.0 * maxf(0.0, driver.pull_at(mine)) * ds))
			var there: int = (o.i + k) % lanes.n
			theirs = minf(driver.free_speed(there) * usual, sqrt(theirs * theirs + 2.0 * maxf(0.0, driver.pull_at(theirs)) * ds))
			left -= (mine - theirs) * ds / maxf(0.5, mine)
		var most := long * (lerpf(0.5, 1.0, aggression) + 0.5 * _impatience() if to == corner.way else -0.7)
		if o.up <= -1: # (hit a slower car and it's your fault: only when it's easy)
			most = minf(most, long * 0.3)
		var by := most - left
		if by > best_by:
			best_by = by
			best = to
	return best


## Whether a marshal could put this car down at a point on the line without it landing on someone.
func clear_at(i: int) -> bool:
	for o in nearby:
		if o.id != id and absf(o.y) < wide * 1.5:
			var gap: float = lanes.ahead(i, o.i)
			if minf(gap, lanes.length - gap) < long * 1.4:
				return false
	return true

## A computer driver's fuel, and their stops for it: when to come in, the drive down the pit
## lane into their own box (pits.gd), the mechanic, and back out onto the track. The rest of
## the time they drive as they always do (outdoor_driver.gd).
## Used by the single player race (main.gd) and a race meeting's (room_drivers.gd, which runs it
## beside the game: so nothing here touches anything that's drawn).
extends RefCounted

const CarPhysics = preload("res://scripts/car_physics.gd")
const Fuel = preload("res://scripts/fuel.gd")
const Pits = preload("res://scripts/pits.gd")

const LANE_SPEED := 4.2 # m/s, the fastest down the lane
const LANE_GRIP := 5.0 # m/s², cornering in it
const SLOWING := 4.5 # m/s², braking for the lane
const STOPPING := 2.2 # m/s², for the box
const PULLING := 3.0 # m/s², away again
const THINK := 70.0 # m before the lane that they make their minds up
const STEP := 0.1 # m between the points of the way through
const LEAVE := 3.0 # m before the lane's nearest point on the line: there they turn off
const CARRY := 15.0 # s stood empty before it's brought in
const TOO_LONG := 25.0 # s getting nowhere in the lane

var fuel: Fuel
var d # Ai.AiDriver
var stops := 0
var state := "" # "" racing, "coming" (this time round), "in", "stopped", "up", "filling", "down", "landing", "out"
var lift := 0.0
var need := INF # s of fuel to the end of the race, about

var _pits
var _place: Dictionary
var _part # CarSetup.Derived
var _terrain
var _top := 20.0
var _way := PackedVector2Array() # through the lane, line to line
var _speeds := PackedFloat32Array()
var _box_at := 0 # the point of it that's in the box
var _i := 0
var _from_line := 0 # where on the racing line it leaves
var _to_line := 0 # and is back
var _early := 0.3 # comes in with this much of a tank left, if it costs no extra stop
var _spare := 1.4 # laps in hand it never goes below
var _thought := false
var _fill_to := 0.0
var _from := Vector3.ZERO
var _t := 0.0 # s in this state
var _dry := 0.0


## number: which box is theirs. Their driver has their line, character and random numbers already.
func _init(driver, pits, number: int, minutes: int, part, terrain, top: float) -> void:
	d = driver
	_pits = pits
	_place = pits.place(number)
	fuel = Fuel.new(minutes, [])
	_part = part
	_terrain = terrain
	_top = top
	_choose_when()
	_plan_way()


func _choose_when() -> void:
	_early = d.rng.randf_range(0.08, 0.4)
	_spare = d.rng.randf_range(1.25, 1.9)


func lifted() -> bool:
	return lift > 0.0


## In the lane, so not in the way of anyone racing.
func in_lane() -> bool:
	return state in ["stopped", "up", "filling", "down", "landing"] or (state in ["in", "out"] and _pits.among(Vector2(d.car.x, d.car.y)))


## The way through: off the racing line, down the lane by way of their box, and back onto it.
func _plan_way() -> void:
	var line: PackedVector2Array = d.line.points
	var n := line.size()
	var each: float = d.lanes.length / n
	var first: int = d.line.nearest(_pits.lane[0])
	var last: int = d.line.nearest(_pits.lane[-1])
	_from_line = (first - roundi(LEAVE / each) + n) % n
	_to_line = (last + roundi(LEAVE / each)) % n
	var rough := PackedVector2Array()
	for k in 8: # (a little of the line, to be going its way)
		rough.append(line[(_from_line + k) % n])
	var here := 0.0 # how far down the lane its box is
	var best := INF
	var far := 0.0
	while far < _pits.long:
		var off: float = _pits._down(far).distance_to(_place.lane)
		if off < best:
			best = off
			here = far
		far += 0.05
	far = 0.5
	while far < _pits.long - 0.4:
		# (two rows of boxes: over to its own)
		var near := clampf(1.6 - absf(far - here) / 1.0, 0.0, 1.0)
		rough.append(_pits._down(far) + (_place.box - _place.lane) * near)
		far += 0.25
	for k in range(-6, 24):
		rough.append(line[(_to_line + k + n) % n])
	_way = _even(rough)
	for pass_ in 3:
		var was := _way.duplicate()
		var m := was.size()
		for i in range(1, m - 1):
			var w := mini(mini(5, i), m - 1 - i)
			var sum := Vector2.ZERO
			for k in range(-w, w + 1):
				sum += was[i + k]
			_way[i] = sum / (2.0 * w + 1.0)
	_way = _even(_way)
	best = INF
	for i in _way.size():
		if _way[i].distance_to(_place.box) < best:
			best = _way[i].distance_to(_place.box)
			_box_at = i
	_speeds.resize(_way.size())
	for i in _way.size():
		var a := _way[maxi(0, i - 4)]
		var b := _way[i]
		var c := _way[mini(_way.size() - 1, i + 4)]
		var bend := absf(2.0 * (b - a).cross(c - b)) / maxf(1e-6, a.distance_to(b) * b.distance_to(c) * c.distance_to(a))
		_speeds[i] = minf(LANE_SPEED, sqrt(LANE_GRIP / maxf(0.02, bend)))
	for i in range(_way.size() - 2, -1, -1):
		_speeds[i] = minf(_speeds[i], sqrt(_speeds[i + 1] * _speeds[i + 1] + 2.0 * STOPPING * STEP))


static func _even(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([pts[0]])
	var left := STEP
	for i in pts.size() - 1:
		var a := pts[i]
		var gap := a.distance_to(pts[i + 1])
		var done := 0.0
		while gap - done >= left:
			done += left
			out.append(a.lerp(pts[i + 1], done / gap))
			left = STEP
		left -= gap - done
	return out


## Every so often while racing. to_go: laps to the end of the race, about (less than 0: it's over for them).
func think(to_go: float) -> void:
	if state != "" and state != "coming":
		return
	var n: int = d.line.points.size()
	var each: float = d.lanes.length / n
	var ahead: float = ((_from_line - d.index + n) % n) * each
	if ahead > THINK:
		if ahead > THINK + 5.0:
			_thought = false
		return
	if _thought:
		return
	_thought = true
	fuel.lap(true)
	if to_go <= 0.0 or fuel.lap_uses.is_empty():
		# (not a whole lap yet: by what it's used so far, which is most of one)
		if to_go > 0.0 and (fuel.part() < 0.2 or fuel.left < (fuel.tank - fuel.left) * _spare):
			_come_in(INF)
		return
	var lap: float = fuel.lap_uses.reduce(func(a, x): return a + x, 0.0) / fuel.lap_uses.size()
	need = to_go * lap
	if fuel.left > need + lap * 0.15:
		return
	var no_extra := ceilf(need / fuel.tank) <= ceilf((need - fuel.left) / fuel.tank)
	if fuel.left < lap * _spare or (no_extra and fuel.part() < _early):
		_come_in(need * 1.08 + lap * 0.5)


func _come_in(enough: float) -> void:
	state = "coming"
	_t = 0.0
	_fill_to = minf(fuel.tank, maxf(enough, fuel.left + 1.0))


## Before their driver's own control(): what it may not go faster than, on the way to the lane.
func most() -> float:
	if state != "coming":
		return INF
	var n: int = d.line.points.size()
	var ahead: float = ((_from_line - d.index + n) % n) * d.lanes.length / n
	if ahead > THINK + 10.0: # (gone past it)
		return LANE_SPEED
	return sqrt(LANE_SPEED * LANE_SPEED + 2.0 * SLOWING * ahead)


## Throttle, brake and steering. cars: everyone else's (CarPhysics.State).
func control(dt: float, cars: Array) -> Array:
	if state == "coming":
		var n: int = d.line.points.size()
		var past: int = (maxi(d.index, 0) - _from_line + n) % n
		if past < 60:
			state = "in"
			_i = 0
			_t = 0.0
	if state == "" or state == "coming":
		d.most = most()
		var c: Array = d.control(dt)
		return [fuel.feed(c[0], dt), c[1], c[2]]
	if state == "stopped" or lifted():
		return [0.0, 1.0, 0.0]
	return _drive(dt, cars)


func _drive(dt: float, cars: Array) -> Array:
	var car = d.car
	var p := Vector2(car.x, car.y)
	var best := INF
	var was := _i
	for k in range(maxi(0, was - 5), mini(_way.size(), was + 25)):
		var off := p.distance_squared_to(_way[k])
		if off < best:
			best = off
			_i = k
	# How far round that is: it doesn't go by the line, which may be a long way off.
	var n: int = d.line.points.size()
	d.index = (_from_line + roundi(float(_i) / (_way.size() - 24) * ((_to_line - _from_line + n) % n))) % n
	var v: float = car.forwardSpeed
	var last := _box_at if state == "in" else _way.size() - 1
	var want := _speeds[mini(_way.size() - 1, _i + maxi(1, int(v * 0.06 / STEP)))]
	if state == "in":
		var left := (_way[_box_at] - p).dot(Vector2.from_angle(_place.heading)) if _i > _box_at - 15 else (_box_at - _i) * STEP
		want = minf(want, sqrt(2.0 * STOPPING * maxf(0.0, left - 0.03)) + (0.12 if left > 0.04 else -0.5))
	# Not into the back of anyone in the lane.
	for c in cars:
		if c.z - _terrain.height_at(c.x, c.y) > 0.3: # (lifted out)
			continue
		var off := Vector2(c.x - p.x, c.y - p.y).rotated(-car.heading)
		if off.x < 0.3 or off.x > 5.0 or absf(off.y) > 0.55:
			continue
		var theirs := maxf(0.0, Vector2(c.vx, c.vy).dot(Vector2.from_angle(car.heading)))
		want = minf(want, sqrt(theirs * theirs + 2.0 * STOPPING * maxf(0.0, off.x - 1.15)) if off.x > 1.15 else 0.0)
	var to := _way[mini(last + (6 if state == "in" else 0), _i + int((0.55 + 0.16 * v) / STEP))] - p
	var angle := angle_difference(car.heading, to.angle())
	var steer := atan(2.0 * float(_part.L) * sin(angle) / maxf(0.4, to.length())) / maxf(0.1, car.steer_most)
	var gas := clampf((want - v) * 0.45, 0.0, 0.45) if want > v else 0.0
	return [fuel.feed(gas, dt), clampf((v - want - 0.1) * 0.35, 0.0, 0.6) if v > want else 0.0, clampf(steer, -1.0, 1.0)]


## Every physics step, instead of the physics while it's lifted out: true if it is.
func step(dt: float, cars: Array) -> bool:
	_t += dt
	match state:
		"stopped":
			if _t > Pits.WAIT:
				_lift_from(Vector3(d.car.x, d.car.y, d.car.heading))
		"up":
			lift = minf(1.0, lift + dt / Pits.LIFT_TIME)
			if lift >= 1.0:
				state = "filling"
		"filling":
			fuel.fill(dt)
			if fuel.full() or fuel.left >= _fill_to:
				state = "down"
		"down":
			lift = maxf(Pits.DOWN, lift - dt / Pits.LIFT_TIME)
			if lift <= Pits.DOWN and Pits.clear(d.car, _from, cars, _terrain):
				state = "landing"
		"landing":
			lift -= dt / Pits.LIFT_TIME
			if lift <= 0.0:
				lift = 0.0
				state = "out"
				_i = _box_at
				_t = 0.0
				stops += 1
				_choose_when()
				d.car = CarPhysics.create_state(_from.x, _from.y, _from.z)
				CarPhysics.find_ground(d.car, _terrain, _part)
				CarPhysics.place(d.car, _part)
				return true
	if not lifted():
		return false
	Pits.carry(d.car, _part, _terrain, _from, _place, lift)
	return true


## After a physics step: burning it, stopping in the box, and being back on the track.
func drove(dt: float) -> void:
	var car = d.car
	if not d.finished: # (once it has, there's enough to get back on)
		fuel.burn(car.throttle, CarPhysics.engine_revs(car.forwardSpeed, car.throttle, _top, _part.engage, car.spin, car.bog), dt)
	var speed := Vector2(car.vx, car.vy).length()
	if state == "in":
		if speed < Pits.STOPPED and _pits.near_box(Vector2(car.x, car.y), car.heading, _place):
			state = "stopped"
			_t = 0.0
		elif _t > TOO_LONG:
			_carry_in()
	elif state == "out":
		if _i >= _way.size() - 26 or _t > TOO_LONG:
			if _t > TOO_LONG:
				d.index = _to_line
				d.back_on_line()
			_race_on()
	elif state == "stopped" and not _pits.near_box(Vector2(car.x, car.y), car.heading, _place): # (knocked out of it)
		state = "in"
		_t = 0.0
	if fuel.out() and state != "stopped":
		_dry = _dry + dt if speed < 0.3 else 0.0
		if _dry > CARRY:
			_carry_in()
	else:
		_dry = 0.0


func _race_on() -> void:
	state = ""
	d.most = INF
	d.index = _to_line
	d.stuck = 0.0


func _lift_from(from: Vector3) -> void:
	_from = from
	state = "up"
	lift = 0.001


## Run dry, or stuck: it's carried to its stand.
func _carry_in() -> void:
	_lift_from(Vector3(_place.box.x, _place.box.y, _place.heading))
	lift = 1.0
	state = "filling"
	_dry = 0.0
	_fill_to = maxf(_fill_to, minf(fuel.tank, need))
	var n: int = d.line.points.size()
	d.index = (_from_line + roundi(float(_box_at) / _way.size() * ((_to_line - _from_line + n) % n))) % n


## It's been put back on the racing line by a marshal.
func put_back() -> void:
	if not lifted():
		state = ""
		d.most = INF


## It's off the racing line, or standing still, because it means to be: not one for the marshals.
func busy() -> bool:
	return not state in ["", "coming"] or fuel.out()


## Laps left for a driver who's done so many and is that far round the next (0 to 1).
## total: the race's laps (0: it's over time), time: s left of it, flag: the winner's in.
static func laps_to_go(done: int, part: float, total: int, time: float, flag: bool, lap: float) -> float:
	if flag:
		return 1.0 - part
	return total - done - part if total > 0 else ceilf(part + maxf(0.0, time) / maxf(5.0, lap)) - part

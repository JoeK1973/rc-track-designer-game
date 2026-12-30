## Computer drivers in a race meeting: the host's game drives them. To
## everyone (the host's own boards and results as well) they're cars like any
## other player's: their packets go out 30 times a second (online_race.gd,
## send_computer), and they're timed and finish as the players do.
##
## They race as the computer's cars do in single player (ai_driver.gd,
## racecraft.gd), each at its own level, on their class's baseline setup held to
## the meeting's limits. They have the same character all meeting.
##
## Driving them takes about half of one processor core, so it's done beside the
## game (WorkerThreadPool), not in its frames: VR on the host's PC has no time to
## spare. Each frame takes what the last piece of work came to and starts the
## next. While one's going it has `cars` and everything in it to itself, and sees
## the rest of the game only through `_seen`, copied before it starts.
extends RefCounted

const Ai = preload("res://scripts/ai_driver.gd")
const OutdoorDriver = preload("res://scripts/outdoor_driver.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const DriverCharacter = preload("res://scripts/driver_character.gd")
const RacingLanes = preload("res://scripts/racing_lanes.gd")
const Traffic = preload("res://scripts/traffic.gd")
const Racecraft = preload("res://scripts/racecraft.gd")
const PitStop = preload("res://scripts/pit_stop.gd")
const RoomConnection = preload("res://scripts/online/room_connection.gd")

const DT := 1.0 / 500.0
const SEND_MS := 1000.0 / 30.0
const MOST_LEFT := 0.25 # s they catch up after a hitch

var cars: Array = [] # [{id, d (Ai.AiDriver), from (ms: when its clock starts), go}]

var _game # main.gd
var _online # OnlineRace
var _cls := ""
var _derived # CarSetup.Derived, with every car's part
var _traffic
var _left := 0.0 # s not stepped yet
var _alpha := 1.0 # how far on from their last step the frame was
var _tick := 0
var _sent := -1.0e9
var _colliders # TrackColliders
var _task := -1
var _seen: Array = [] # everyone else: [{id, car (a copy), laps, started}]
var _minutes := 0
var _rolling := false
var _fuel := 0 # minutes a tank lasts (0: no refuelling)
var _pits # Pits
var _finishes: Array = [] # [id, seconds, laps] since the last frame
var cost := 0.0 # ms the last frame spent on them, and
var missed := 0 # frames they weren't ready for
var beside := 0.0 # ms the work beside it took (for the tests)


## Puts the race's computer drivers in their places. False if the cars can't
## find their way round this track.
func begin(game, online, spots: Dictionary, start_at: float) -> bool:
	stop()
	_game = game
	_online = online
	_cls = game.speed_class
	_colliders = game.colliders
	_minutes = online.minutes
	_rolling = online.rolling
	_fuel = online.race_fuel if game.pits != null and CarPhysics.car_of(_cls) in CarSetup.BIG else 0
	_pits = game.pits
	var who: Array = online.computers()
	if who.is_empty():
		return true
	var line = game._line_for_class()
	if line == null or not line.ok:
		return false
	var which := CarPhysics.car_of(_cls)
	_derived = CarSetup.derive(CarSetup.held_to(CarSetup.baseline(_cls), _cls, online.limits(_cls)))
	var terrain = game.outdoor.terrain if game.outdoor != null else null
	var start_index: int = line.nearest(Vector2(game.built.line_cx, game.built.line_cy))
	var lanes := RacingLanes.new(line, game.field, terrain, which in CarSetup.BIG)
	_traffic = Traffic.new(lanes, start_index)
	var can = null
	var ground = null
	if terrain != null:
		can = OutdoorDriver.car_for(_derived, _cls)
		ground = OutdoorDriver.Ground.new(line.points, terrain)
	var top: float = float(CarPhysics.SPEED_CLASSES[_cls].maxSpeed) * _derived.of(CarPhysics.feel_of(_cls)).maxSpeedFactor * 0.92
	for bot in who:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%s %s" % [online.event.get("id", ""), bot.id])
		var character = DriverCharacter.make(bot.level, rng.randf(), rng)
		var d: Ai.AiDriver
		if terrain != null:
			d = OutdoorDriver.new(line, Ai.SKILLS[bot.level], character.ability, can, ground, CarSetup.CARS[which])
		else:
			d = Ai.AiDriver.new(line, Ai.SKILLS[bot.level], character.ability, top, CarSetup.CARS[which])
		d.name = bot.name
		d.start_index = start_index
		d.race(character, lanes)
		d.craft = Racecraft.new(d, lanes, d.who, bot.id)
		if _fuel > 0:
			d.pit = PitStop.new(d, game.pits, online._car_number(bot.id), _fuel, _derived.of(CarPhysics.feel_of(_cls)), terrain, top / 0.92)
		var pose: Dictionary = spots.poses[bot.slot]
		d.grid_ahead = spots.ahead[bot.slot]
		d.car = game._new_car(pose.x, pose.y, pose.heading)
		_remember(d)
		d.previous_side = game._line_side(d.car.x, d.car.y)
		var from: float = start_at + (bot.slot * online.RELEASE_MS if online.rolling else 0.0)
		cars.append({"id": bot.id, "d": d, "from": from, "go": false})
	_send(RoomConnection.now_ms(), 1.0)
	return true


func stop() -> void:
	_settle()
	_finishes.clear()
	_seen.clear()
	cars.clear()
	_traffic = null
	_left = 0.0
	if _online != null and is_instance_valid(_online):
		_online.live.clear()


func _settle() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Every frame: others is [[id, CarPhysics.State]], the other players' cars.
func step(dt: float, others: Array) -> void:
	if cars.is_empty():
		return
	if not is_instance_valid(_online) or not _online.phase in ["countdown", "racing"]:
		stop()
		return
	var began := Time.get_ticks_usec()
	_left = minf(_left + dt, MOST_LEFT)
	# (Still at it: a slow computer, or a short frame. They wait where they are.)
	if _task >= 0 and not WorkerThreadPool.is_task_completed(_task):
		missed += 1
		return
	_settle()
	for f in _finishes:
		_online.computer_finish(f[0], f[1], f[2])
	_finishes.clear()
	if not _online.phase in ["countdown", "racing"]: # (that was the last of them)
		stop()
		return
	var now := RoomConnection.now_ms()
	_send(now, _alpha)
	_look_round(others)
	# After a hitch they catch up over a few frames. (All at once would take
	# longer than a frame, so the next would be missed, and so on for ever.)
	var steps := mini(floori(_left / DT), ceili(dt * 1.25 / DT))
	_left -= steps * DT
	_alpha = minf(_left / DT, 1.0)
	_task = WorkerThreadPool.add_task(_work.bind(steps, now - _left * 1000.0), true, "computer drivers")
	cost = (Time.get_ticks_usec() - began) / 1000.0


## (Beside the game.) `to`: when the last of the steps is, on the room's clock.
func _work(steps: int, to: float) -> void:
	var began := Time.get_ticks_usec()
	for i in steps:
		_one_step(to - (steps - 1 - i) * DT * 1000.0)
	beside = (Time.get_ticks_usec() - began) / 1000.0


func _remember(d) -> void:
	d.prev = Vector3(d.car.x, d.car.y, d.car.heading)
	d.prev_o = Vector3(d.car.z, d.car.roll, d.car.pitch)


func _one_step(at: float) -> void:
	_tick += 1
	if _tick % 25 == 1:
		_look(at)
	var others: Array = (cars.map(func(c) -> Variant: return c.d.car) + _seen.map(func(o) -> Variant: return o.car)) if _fuel > 0 else []
	for c in cars:
		var d = c.d
		if not c.go and at >= c.from:
			c.go = true
			if d.grid_ahead and not _rolling:
				d.lap_start = at
		if not c.go:
			d.ctl = [0.0, 1.0, 0.0]
		elif _tick % 5 == 0:
			d.ctl = d.control(DT * 5.0) if d.pit == null else d.pit.control(DT * 5.0, others)
		_remember(d)
		if d.pit != null and c.go and d.pit.step(DT, others):
			continue
		CarPhysics.step_car(d.car, d.ctl[0], d.ctl[1], d.ctl[2], _cls, DT, _colliders, _derived)
		if d.pit != null and c.go and _tick % 5 == 0:
			d.pit.drove(DT * 5.0)
		var put_back := false
		if CarPhysics.update_tipped(d.car, DT):
			d.back_on_line()
			put_back = true
		elif c.go and (d.pit == null or not d.pit.busy()):
			put_back = d.check_stuck(DT)
		if put_back:
			if d.pit != null:
				d.pit.put_back()
			_remember(d)
			d.previous_side = _game._line_side(d.car.x, d.car.y)
		if c.go:
			_laps(c, at)
	# (Two cars both waiting to go can't touch: at a heat's start that's most of
	# them, closely packed, and working it out took longer than a frame.)
	for i in cars.size():
		if cars[i].d.pit != null and cars[i].d.pit.lifted(): # (over the pit wall)
			continue
		var one = cars[i].d.car
		var waits: bool = not cars[i].go
		for k in range(i + 1, cars.size()):
			if not (waits and not cars[k].go) and not (cars[k].d.pit != null and cars[k].d.pit.lifted()):
				CarPhysics.collide_cars(one, cars[k].d.car)
		# (everyone else's car is moved by their own game)
		for o in _seen:
			if not (waits and absf(o.car.vx) + absf(o.car.vy) < 0.05):
				CarPhysics.collide_cars(one, o.car, false)


## Copies where everyone else is.
func _look_round(others: Array) -> void:
	_seen.clear()
	if not _game.race.watching:
		_seen.append({"id": _online.self_id, "car": _copy(_game.car), "laps": _game.laps, "started": _game.lap_start != null})
	for o in others:
		var done := 0
		for row in _online.standings:
			if row.id == o[0]:
				done = int(row.laps)
		_seen.append({"id": o[0], "car": _copy(o[1]), "laps": done, "started": done > 0 or _online.phase == "racing"})


## What bumping into a car, or racing it, needs to know of it.
static func _copy(car: CarPhysics.State) -> CarPhysics.State:
	var c := CarPhysics.State.new(car.x, car.y, car.heading)
	c.z = car.z
	c.vx = car.vx
	c.vy = car.vy
	c.vz = car.vz
	c.yawRate = car.yawRate
	c.wx = car.wx
	c.wy = car.wy
	c.qw = car.qw
	c.qx = car.qx
	c.qy = car.qy
	c.qz = car.qz
	c.roll = car.roll
	c.pitch = car.pitch
	c.upright = car.upright
	c.tipped = car.tipped
	c.forwardSpeed = car.forwardSpeed
	c.sph = car.sph
	c.reach = car.reach
	c.feel = car.feel
	return c


## Where everyone is, for the drivers to race by.
func _look(at: float) -> void:
	# (one that's refuelling isn't in anybody's way)
	_traffic.update(cars.filter(func(c) -> bool: return c.d.pit == null or not c.d.pit.in_lane()).map(func(c) -> Dictionary: return {"id": c.id, "car": c.d.car, "laps": c.d.laps, "started": c.d.lap_start != null})
		+ _seen.filter(func(o) -> bool: return _fuel <= 0 or absf(o.car.vx) + absf(o.car.vy) > 6.0 or not _pits.among(Vector2(o.car.x, o.car.y))))
	for c in cars:
		c.d.craft.think(_traffic)
		if c.d.pit != null and c.go:
			var so_far: float = (at - c.from) / 1000.0
			c.d.pit.think(0.0 if c.d.finished else PitStop.laps_to_go(c.d.laps, c.d.last_part, 0, _minutes * 60.0 - so_far, so_far >= _minutes * 60.0,
				c.d.last_cross / c.d.laps if c.d.laps > 0 else 20.0))


## The same as _ai_laps in main.gd, on this car's own clock.
func _laps(c: Dictionary, at: float) -> void:
	var d = c.d
	var side: float = _game._line_side(d.car.x, d.car.y)
	var within: bool = _game._within_line(d.car.x, d.car.y)
	var crossed: bool = within and d.previous_side < 0.0 and side >= 0.0
	var n: int = d.line.points.size()
	var part: float = float((maxi(d.index, 0) - d.start_index + n) % n) / n
	if part > 0.3 and part < 0.7:
		d.been_round = true
	if d.last_part > 0.8 and part < 0.2 and (d.been_round or d.lap_start == null) and not (within and absf(side) < 1.5):
		crossed = true
	d.last_part = part
	d.previous_side = side
	if not crossed:
		return
	if d.lap_start == null:
		d.lap_start = at
	elif d.been_round and not d.finished:
		d.been_round = false
		d.laps += 1
		d.last_cross = (at - c.from) / 1000.0
		d.lap_start = at
		if _minutes > 0 and d.last_cross >= _minutes * 60.0:
			d.finished = true
			_finishes.append([c.id, d.last_cross, d.laps])


func _send(now: float, alpha: float) -> void:
	var due := now - _sent >= SEND_MS
	if due:
		_sent = now
	var ahead := CarPhysics.ahead_of(_cls, _derived) if _derived != null else 0.0
	for c in cars:
		var d = c.d
		var car = d.car
		var p := {"x": car.x, "y": car.y, "heading": car.heading, "vx": car.vx, "vy": car.vy, "yawRate": car.yawRate,
			"steer": car.steer, "wheelSpin": car.wheelSpin, "z": car.z, "roll": car.roll, "pitch": car.pitch}
		p.x += cos(p.heading) * ahead
		p.y += sin(p.heading) * ahead
		if due:
			_online.send_computer(c.id, p, {"laps": d.laps, "lastCross": d.last_cross})
		# Drawn between its last two steps, as the other cars are.
		var was: Vector3 = d.prev
		if Vector2(car.x - was.x, car.y - was.y).length() < 0.1:
			p.heading = lerp_angle(was.z, car.heading, alpha)
			p.x = lerpf(was.x, car.x, alpha) + cos(p.heading) * ahead
			p.y = lerpf(was.y, car.y, alpha) + sin(p.heading) * ahead
			p.z = lerpf(d.prev_o.x, car.z, alpha)
			p.roll = lerp_angle(d.prev_o.y, car.roll, alpha)
			p.pitch = lerpf(d.prev_o.z, car.pitch, alpha)
		_online.live[c.id] = p

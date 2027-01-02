## The computer drivers outdoors, where the tracks are wide, fast and not flat.
## Car knows what this car can do (from the same numbers its physics uses, so any
## class and any setup). Plan works out how fast it can go at each point of a line:
## cornering, power and braking share the tyres' grip, and banking, crests, hills
## and kerbs count. The driver steers by the front tyres' slip, so it goes to their
## limit and no further, and catches a slide.
## Indoors the drivers are AiDriver itself.
extends "res://scripts/ai_driver.gd".AiDriver

const Physics = preload("res://scripts/car_physics.gd")
const Outdoor = preload("res://scripts/outdoor_track.gd")
const LineFinder = preload("res://scripts/line_finder.gd")
const TrackColliders = preload("res://scripts/track_colliders.gd")
const ASPHALT := Outdoor.ASPHALT_GRIP

## How tightly it comes back to the line (rad/s) and how settled (1: without
## overshooting), and how far ahead (s) it steers: the servo and the car take a moment.
const HOLD := 6.0
const SETTLE := 0.9
const AHEAD := 0.055
## However far off it is, no more than this angle to the line (rad).
const REJOIN := 0.35

## What cornering costs in speed: its tyres run at a slip angle (rad).
const SCRUB := 0.09


## Where a track's (or its layout's) line is kept, worked out beforehand.
## wide: the 1:5 car's.
static func line_file(track, wide := false) -> String:
	var name: String = track.dir.get_file()
	if track._layout != null:
		name += "_" + str(track._layout.name).to_lower().validate_filename() + ("_reverse" if track._layout.reverse else "")
	return "res://assets/lines/%s%s.json" % [name, "_wide" if wide else ""]


## Finds the way round and then the quickest line (some seconds; a little quicker
## still each more time it's gone over).
static func build_line(line, field, built, terrain, times := 1, wide := false) -> void:
	if line.build(field, built, true):
		for i in times:
			line.points = LineFinder.find(line.points, field, terrain, wide)
		line._measure()

## The 1:5 car's discs: no harder than this share of its tyres' grip, or they lock.
const PRESS := 0.55


## What a car can do on flat tarmac.
class Car:
	var grip := 1.5 # g, the hardest it corners
	var brake := 9.0 # m/s², the hardest it stops
	var pedal := 12.0 # m/s² with the brake all the way on, if its tyres can take it
	var lift := 0.0 # m/s², its drag brake: just off the power
	var pulling := 1.0 # its cornering grip while it's on the power, against without
	var top := 15.0 # m/s, where its motor stops pulling
	var drive := 16.0 # m/s² from a standstill
	var traction := 14.0 # m/s², the most its driven tyres can push
	var air := 0.0 # drag: m/s² a (m/s)²
	var rolling := 0.3 # m/s²
	var petrol := false
	var part # CarSetup.Derived
	var limits := {} # its class (CarPhysics.SPEED_CLASSES), for the most its motor may rev
	var steep := 20.0 # how quickly its front tyres' grip builds with slip (1/rad)
	var shape := 1.3

	func pull(v: float) -> float:
		var left := maxf(0.0, 1.0 - v / top)
		if petrol:
			var turning := v / top * Physics.TOP_REVS
			left = Physics.torque_at(turning) if turning > part.engage else Physics.torque_at(part.engage) * part.grab
		elif limits.has("most_revs"):
			left *= Physics.under_limit(limits, v / top)
		return minf(drive * left, traction)

	func drag(v: float) -> float:
		return air * v * v + rolling


## Endless flat tarmac, to try a car on.
class Flat:
	var thick := false
	func height_at(_x: float, _y: float) -> float:
		return 0.0
	func ground(_x: float, _y: float, _vx: float, _vy: float) -> PackedFloat64Array:
		return PackedFloat64Array([0.0, 0.0, 0.0, 0.0])
	func grip_at(_x: float, _y: float) -> float:
		return ASPHALT
	func spin_grip_at(_x: float, _y: float) -> float:
		return 0.75
	func front_grip_at(_x: float, _y: float) -> float:
		return Outdoor.ASPHALT_FRONT
	func drag_at(_x: float, _y: float) -> float:
		return 0.0


## indoors: on carpet, not tarmac.
static func car_for(derived, speed_class: String, indoors := false) -> Car:
	var cls: Dictionary = Physics.SPEED_CLASSES[speed_class]
	var part = derived.of(Physics.feel_of(speed_class))
	var feel = part.feel
	var out := Car.new()
	out.part = part
	out.petrol = part.petrol
	out.limits = cls
	out.top = float(cls.maxSpeed) * part.maxSpeedFactor
	out.drive = float(cls.drive) * part.driveFactor
	out.air = (feel.drag + (part.wingDrag * 2.0 if part.petrol else 0.0)) / feel.mass
	out.rolling = feel.rolling / feel.mass
	out.grip = _try_corner(derived, part, speed_class, indoors)
	var most := out.grip * Physics.G
	var driven := 1.0
	if cls.get("fwd", false):
		driven = part.b / part.L * 0.8
	elif cls.get("rwd", false):
		driven = part.a / part.L * 0.95
	out.traction = most * driven
	out.pulling = 1.0 + minf(0.0, part.gripF.on)
	out.pedal = part.brakeF + part.brakeR if part.petrol else part.brakeDecel
	out.lift = 0.0 if part.petrol else part.dragDecel
	out.brake = minf(out.pedal, most * 0.9)
	if cls.get("fwd", false):
		out.brake = minf(out.brake, most * 0.6)
	elif part.petrol: # (its discs can lock the wheels)
		out.brake = minf(out.brake, most * PRESS)
	elif cls.get("rwd", false):
		out.brake = minf(out.brake, most * 0.4)
	# The front tyres, leaning on the outside one as they do at the limit.
	var load: float = feel.mass * Physics.G * part.b / part.L
	var front := Physics.axle_grip(load, load * 0.3, part.mu * ASPHALT, part.cornerF, Outdoor.ASPHALT_FRONT, feel)
	out.shape = feel.shape
	out.steep = front.stiffness / (feel.shape * front.peak)
	return out


## The hardest (g) it corners: turned in harder and harder at a middling speed.
static func _try_corner(derived, part, speed_class: String, indoors: bool) -> float:
	const DT := 1.0 / 500.0
	var speed := 5.0 if indoors else 8.0 # m/s
	var ground := TrackColliders.new(PackedFloat64Array(), PackedFloat64Array(), PackedFloat64Array())
	var car := Physics.create_state(0.0, 0.0, 0.0)
	if not indoors:
		ground.terrain = Flat.new()
		Physics.find_ground(car, ground.terrain, part)
	car.vx = speed
	car.warm = 1.0 # (a 1:5's tyres, up to heat)
	var best := 0.0
	var now := 0.0
	for i in 500:
		Physics.step_car(car, clampf((speed - car.forwardSpeed) * 0.8 + 0.25, 0.0, 0.7), 0.0, minf(1.0, i * DT / 0.7), speed_class, DT, ground, derived)
		now += (absf(car.ay) - now) * 0.04
		best = maxf(best, now)
	return best / Physics.G


## A line and the ground under it, every STEP m or so.
class Ground:
	var ds := PackedFloat32Array()
	var bend := PackedFloat32Array() # signed: + turns the way + steer does
	var grip := PackedFloat32Array() # against asphalt
	var bank := PackedFloat32Array() # how far the ground tips towards + steer's side
	var climb := PackedFloat32Array() # uphill +
	var rough := 0.0 # mm: how uneven the tarmac is from one 5 cm to the next, on average
	var dip := PackedFloat32Array() # 1/m: + a hollow (presses down), - a crest

	## terrain: null on a flat carpet.
	func _init(pts: PackedVector2Array, terrain) -> void:
		var n := pts.size()
		ds.resize(n)
		bend.resize(n)
		grip.resize(n)
		bank.resize(n)
		climb.resize(n)
		dip.resize(n)
		var h := PackedFloat32Array()
		h.resize(n)
		for i in n:
			var p := pts[i]
			ds[i] = p.distance_to(pts[(i + 1) % n])
			var a := pts[(i - 3 + n) % n]
			var c := pts[(i + 3) % n]
			bend[i] = 2.0 * (p - a).cross(c - p) / maxf(1e-9, p.distance_to(a) * c.distance_to(p) * c.distance_to(a))
			if terrain == null:
				grip[i] = 1.0
				continue
			var side := -(c - a).normalized().orthogonal() # towards + steer
			var l := p - side * 0.09
			var r := p + side * 0.09
			grip[i] = (terrain.grip_at(p.x, p.y) * 0.5 + terrain.grip_at(l.x, l.y) * 0.25 + terrain.grip_at(r.x, r.y) * 0.25) / ASPHALT
			var hl: float = terrain.height_at(l.x, l.y)
			var hr: float = terrain.height_at(r.x, r.y)
			bank[i] = (hl - hr) / 0.18
			h[i] = (hl + hr) * 0.5
			var ahead := (c - a).normalized() * 0.05
			rough += absf(terrain.height_at(p.x + ahead.x, p.y + ahead.y) + terrain.height_at(p.x - ahead.x, p.y - ahead.y) - 2.0 * terrain.height_at(p.x, p.y)) * 1000.0 / n
		if terrain == null:
			return
		# Cars hop on uneven tarmac (Ashby's): it holds them less.
		for i in n:
			grip[i] *= 1.0 - clampf(rough * 0.2, 0.0, 0.15)
		bank = _smooth(bank)
		h = _smooth(h)
		for i in n:
			var d := maxf(0.02, ds[i])
			climb[i] = (h[(i + 3) % n] - h[(i - 3 + n) % n]) / (6.0 * d)
			dip[i] = clampf((h[(i + 5) % n] - 2.0 * h[i] + h[(i - 5 + n) % n]) / (25.0 * d * d), -0.3, 0.3)

	static func _smooth(f: PackedFloat32Array) -> PackedFloat32Array:
		var n := f.size()
		for it in 3:
			var was := f.duplicate()
			for i in n:
				f[i] = (was[(i - 2 + n) % n] + was[(i - 1 + n) % n] + was[i] + was[(i + 1) % n] + was[(i + 2) % n]) / 5.0
		return f


## The fastest speed (m/s) at each point, for a driver who uses these shares of
## the car's cornering grip, brakes and top speed.
static func plan(on: Ground, c: Car, grip_part := 1.0, brake_part := 1.0, top_part := 1.0) -> PackedFloat32Array:
	const G := Physics.G
	var n := on.ds.size()
	var top := c.top * top_part
	var hold := c.grip * grip_part
	var v := PackedFloat32Array()
	v.resize(n)
	var slow := 0
	for i in n:
		# v² bend = grip (weight + v² dip) + what the banking gives
		var k := absf(on.bend[i])
		var mu := hold * on.grip[i]
		var help := on.bank[i] * signf(on.bend[i])
		var under := k - mu * on.dip[i]
		v[i] = top if under < 1e-4 else minf(top, sqrt(G * maxf(0.1, mu + help) / under))
		if v[i] < v[slow]:
			slow = i
	# From the slowest point round: no faster than it can pull away...
	for j in n:
		var i := (slow + j) % n
		var to := (i + 1) % n
		var side := absf(v[i] * v[i] * on.bend[i] - G * on.bank[i])
		var a := minf(c.pull(v[i]) * top_part, c.traction * _left(on, i, v[i], hold * c.pulling)) - c.drag(v[i]) - G * on.climb[i] - SCRUB * side
		v[to] = minf(v[to], sqrt(maxf(1.0, v[i] * v[i] + 2.0 * a * on.ds[i])))
	# ...or, backwards, than it can stop from.
	for j in n:
		var to := (slow - j + n) % n
		var i := (to - 1 + n) % n
		var a := c.brake * brake_part * on.grip[to] * _left(on, to, v[to], hold) + c.drag(v[to]) + G * on.climb[i]
		v[i] = minf(v[i], sqrt(v[to] * v[to] + 2.0 * maxf(0.5, a) * on.ds[i]))
	return v


## How much of the tyres' grip cornering leaves for pulling and stopping (0 to 1).
static func _left(on: Ground, i: int, v: float, hold: float) -> float:
	var most := hold * on.grip[i] * maxf(2.0, Physics.G + v * v * on.dip[i])
	var used := absf(v * v * on.bend[i] - Physics.G * on.bank[i]) / most
	return sqrt(maxf(0.02, 1.0 - used * used))


static func time_of(on: Ground, v: PackedFloat32Array) -> float:
	var t := 0.0
	var n := v.size()
	for i in n:
		t += 2.0 * on.ds[i] / maxf(0.5, v[i] + v[(i + 1) % n])
	return t


var thing: Car
var on: Ground


## can: what its car can do (car_for).
func _init(racing_line, skill_level: Dictionary, driver_ability: float, can: Car, ground: Ground, car_size: Dictionary) -> void:
	super(racing_line, skill_level, driver_ability, can.top, car_size)
	thing = can
	on = ground
	speeds = plan(on, thing, _level("corner"), _level("stop"), _level("fast"))
	pace_cap = 1.02
	_find_corners()


func _plan_lane(w: int, harder := 0.0) -> PackedFloat32Array:
	return plan(lanes.on[w], thing, maxf(_level("corner"), minf(0.95, _level("corner") * (1.0 + 0.12 * harder))),
		minf(1.0, _level("stop") * (1.0 + 0.45 * harder)), lerpf(_level("fast"), 1.0, harder))


func pull_at(u: float) -> float:
	return minf(thing.pull(u), thing.traction) - thing.drag(u)


func reserve() -> float:
	return clampf(sqrt(0.95 / _level("corner")), 1.0, 1.12)


func control(dt: float) -> Array:
	if wait > 0.0: # (hasn't reacted to the start yet)
		wait -= dt
		return [0.0, 0.0, 0.0]
	_look(dt)
	var n := line.points.size()
	var pts := line.points
	var u: float = maxf(0.0, car.forwardSpeed)
	var fast := maxf(u, 1.0)
	var here := Vector2(car.x, car.y)
	var along := (pts[(index + 1) % n] - pts[(index - 1 + n) % n]).normalized()
	# How far off the line (+ to the side + steer turns towards), and which way
	# it's travelling against the line a moment ahead.
	var off := (here - pts[index]).dot(Vector2(-along.y, along.x)) - line_offset
	var i := (index + roundi(u * AHEAD / 0.1)) % n
	var way := pts[(i + 2) % n] - pts[(i - 2 + n) % n]
	var course: float = Vector2(car.vx, car.vy).angle() if u > 0.5 else float(car.heading)
	# (by then it will have turned as much as it's turning now)
	var astray := wrapf(course + car.ay / fast * AHEAD - way.angle(), -PI, PI)
	var line_bend := on.bend[i]
	if q != 0.0: # (to one side of the line, on the way down a lane)
		line_bend = lerpf(line_bend, lanes.on[1 if q > 0.0 else 0].bend[i], absf(q))
		off -= lanes.across(index, q)
		astray = wrapf(astray - atan(_slant(i)), -PI, PI)
	# The bend to drive: the line's, and what brings it back.
	var most_off := 2.0 * SETTLE * fast * REJOIN / HOLD
	var hold := HOLD * minf(1.0, fast / 4.0)
	var bend := line_bend - hold * hold * clampf(off, -most_off, most_off) / (fast * fast) - 2.0 * SETTLE * hold * astray / fast
	# The push that takes from the front tyres, and the slip that gives it.
	var heavy: float = maxf(2.0, Physics.G + u * u * on.dip[index])
	var push: float = u * u * bend + 0.9 * (u * bend - car.yawRate)
	var share := clampf(push / (thing.grip * on.grip[index] * heavy), -0.97, 0.97)
	var slip := tan(asin(share) / thing.shape) / thing.steep
	var hx := cos(car.heading)
	var hy := sin(car.heading)
	var across: float = -car.vx * hy + car.vy * hx
	var front := atan2(across + thing.part.a * car.yawRate, maxf(u, 0.6))
	var wheels := front + slip
	if u < 1.5:
		wheels = lerpf(atan(wheelbase * bend), wheels, clampf(u - 0.5, 0.0, 1.0))
	var steer := clampf(wheels / maxf(0.02, car.steer_most), -1.0, 1.0)
	# Speed: the plan's a moment ahead, and what it takes to keep to it.
	var j := (index + int(u * 0.03 / 0.1)) % n
	var to := (j + 2) % n
	var plain := _speed_at(j) * corner_pace
	var aim := _held_to(plain)
	if hesitate > 0.0:
		hesitate -= dt
		aim = minf(aim, u * 0.97)
	var next := _speed_at(to)
	var change := (next * next - _speed_at(j) * _speed_at(j)) / (2.0 * (on.ds[j] + on.ds[(j + 1) % n]))
	if aim < plain - 0.05: # (behind someone: not pulling away with the plan)
		change = minf(change, 0.0)
	# Running wide, or the back stepping out: ease off.
	var slide := absf(atan2(across - thing.part.b * car.yawRate, maxf(u, 1.0)))
	aim -= maxf(0.0, absf(off) - 0.25) * 1.5
	var want := change + 6.0 * (aim - u) + thing.drag(u) + Physics.G * on.climb[index]
	var throttle := clampf(want / maxf(0.5, thing.pull(u)), 0.0, 1.0) if want > 0.0 else 0.0
	var brake := clampf(-want / thing.part.brakeDecel, 0.0, 1.0) if want < -0.5 and not thing.petrol else 0.0
	if thing.petrol:
		var full: float = maxf(1.0, thing.part.brakeF + thing.part.brakeR)
		var hardest := thing.grip * heavy * (PRESS + 0.07) * sqrt(maxf(0.05, 1.0 - share * share))
		brake = minf(-want, hardest) / full if want < -0.5 else 0.0
	if maxf(car.lock, car.lockF) > 0.3: # a locked wheel can't steer: let it turn
		brake *= 0.2
	var ease := clampf(1.6 - slide / 0.12, 0.1, 1.0)
	return [throttle * ease * _pull_away(dt), brake * ease, steer]

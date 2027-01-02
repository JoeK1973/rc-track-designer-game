## Checks what the battery display says a car uses (battery.gd) against what Jon's use racing:
##   godot --headless --path . --script res://tools/battery_test.gd
extends SceneTree

const Battery = preload("res://scripts/battery.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")

## class: [minutes, how much of the time it's flat out, the least and most mAh]
## Real packs, run at 35 A (RC Discharger's leaderboard, Dec 2026): [cells, mAh, milliohms a cell, volts after 240 s].
const BENCH := [[2, 5600.0, 1.2, 7.583], [2, 5600.0, 1.38, 7.555], [2, 5700.0, 1.43, 7.523], [2, 6400.0, 1.69, 7.522], [2, 4800.0, 1.19, 7.501],
	[2, 7200.0, 1.77, 7.544], [2, 7700.0, 2.37, 7.507], [1, 9200.0, 0.87, 3.911], [1, 8000.0, 0.86, 3.9], [1, 8800.0, 1.19, 3.857], [1, 8000.0, 1.5, 3.806], [1, 8400.0, 2.51, 3.733]]
const RACES := {"lmgt3": [4.0, 0.95, 600.0, 800.0], "lmp12": [8.0, 0.65, 2500.0, 3500.0], "gt12": [8.0, 0.65, 2500.0, 3500.0],
	"gt12evo": [8.0, 0.8, 1800.0, 2500.0], "club": [5.0, 0.75, 1500.0, 2500.0], "pro": [5.0, 0.65, 1800.0, 2500.0]}

var fails := 0


func _init() -> void:
	for cls: String in RACES:
		var race: Array = RACES[cls]
		var b := Battery.new(cls)
		var lowest := 99.0
		for i in int(race[0] * 600.0): # tenths of a second, at half the most speed it could do
			b.use(1.0 if (i % 100) < race[1] * 100.0 else 0.0, 0.5, 0.1)
			lowest = minf(lowest, b.volts)
		_check(b.used > race[2] and b.used < race[3], "%s: %d mAh in %d minutes, down to %.2f V" % [cls, roundi(b.used), roundi(race[0]), lowest])
		_check(lowest > 3.2 * int(Battery.PACKS[cls].pack.cells) and b.part() > 0.4, "and there's plenty left")
	for size: Array in [[6000.0, 2, ["club", "frontie", "mtc"]], [8000.0, 1, ["lmp12", "gt12", "gt12evo"]], [4400.0, 2, ["lmgt3", "mini", "miniclub"]]]:
		_check(size[2].all(func(c: String) -> bool: return Battery.PACKS[c].pack.mah == size[0] and Battery.PACKS[c].pack.cells == size[1]), "%s have a %d mAh %dS" % [size[2], size[0], size[1]])
	for cls: String in Battery.PACKS:
		_check(CarPhysics.SPEED_CLASSES.has(cls) or cls == "modified" or cls == "frontie", "%s is a class" % cls)
	for b: Array in BENCH:
		var gives: float = b[0] * (Battery.cell_at(1.0 - 35.0 * 240.0 / 3.6 / b[1]) - 35.0 * Battery.loaded(b[2]))
		_check(absf(gives - b[3]) < 0.045 * b[0], "a %dS %d at 35 A for 4 minutes: %.3f V, and really %.3f" % [b[0], b[1], gives, b[3]])
	# A 4400 is thinner and lighter than a 6000, and the difference is ballast on the chassis (Jon's, 31 Dec 2026).
	var by := Battery.carried("pro", 4400.0, 1.3, 0.01925)
	_check(by[0] == 0.0 and absf(by[1] * 1000.0 + 0.97) < 0.05, "a Pro on a 4400 weighs the same as on a 6000, %.2f mm lower down" % (-by[1] * 1000.0))
	_fade()
	print("%d failed" % fails)
	quit(1 if fails else 0)


func _check(ok: bool, what: String) -> void:
	fails += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)


## With battery usage on: what its volts do to the car.
func _fade() -> void:
	var CarSetup = load("res://scripts/car_setup.gd")
	for cls: String in Battery.PACKS:
		if not Battery.fades(cls):
			_check(cls in ["f1", "classic"] and Battery.new(cls).share(1.0, 0.0) == 1.0 and not CarSetup.shared(cls).has("battery"), "%s only has the display" % cls)
			continue
		var race: float = Battery.PACKS[cls].race
		var at := func(used: float, throttle := 1.0, turning := 0.3, size := 0.0, ir := 0.0) -> float:
			var b := Battery.new(cls, size, ir)
			b.used = minf(used, b.mah)
			return b.share(throttle, turning)
		var most: float = Battery.PACKS[cls].pack.sizes.keys()[-1]
		_check(absf(at.call(race / 2.0) - 1.0) < 1e-6, "%s: half way through a race it's as it is without it" % cls)
		_check(at.call(0.0) > 1.005 and at.call(0.0) < 1.07 and at.call(race) < 0.995 and at.call(race) > 0.93, "%s: it starts %.1f%% up and ends %.1f%% down" % [cls, at.call(0.0) * 100.0 - 100.0, 100.0 - at.call(race) * 100.0])
		_check(at.call(race, 1.0, 0.3, most) > at.call(race), "a bigger pack fades less")
		_check(at.call(0.0, 1.0, 0.0, 0.0, 10.0) < at.call(0.0, 1.0, 0.9, 0.0, 10.0), "a tired one loses most off the line")
		_check(at.call(Battery.PACKS[cls].pack.mah * 0.95) < at.call(Battery.PACKS[cls].pack.mah * 0.8) - 0.03 and at.call(1e9) < 0.4, "and flat, it dumps")
		var stock: Dictionary = CarSetup.baseline(cls)
		var big: Dictionary = CarSetup.for_class(stock.merged({"battery": most}, true), cls)
		var small: Dictionary = CarSetup.for_class(stock.merged({"battery": 1.0}, true), cls)
		var part := func(setup: Dictionary): return CarSetup.derive(setup).of(CarPhysics.feel_of(cls))
		var grams: float = (part.call(big).feel.mass - part.call(stock).feel.mass) * 1000.0
		var lower: float = (part.call(stock).h - part.call(small).h) * 1000.0
		_check(grams > 2.0 and is_equal_approx(part.call(big).driveFactor * part.call(big).feel.mass, part.call(stock).driveFactor * part.call(stock).feel.mass), "the biggest makes it %d g heavier" % roundi(grams))
		_check(part.call(small).feel.mass == part.call(stock).feel.mass and lower > 0.0, "the smallest is made up to its weight, which is %.2f mm lower down" % lower)
		if cls == "lmgt3" or cls == "lmp12":
			var wide := [stock, big].map(func(setup: Dictionary) -> float: return _hairpin(cls, CarSetup.derive(setup)))
			_check(wide[0] < wide[1], "heavier, it goes wider round a hairpin (%.2f m, and %.2f)" % wide)


## How wide it goes (m): in at 8 m/s, then full lock on a steady throttle. (Off it, weight higher up turns it in more.)
func _hairpin(cls: String, setup) -> float:
	var open = load("res://scripts/track_colliders.gd").new([], [])
	var c := CarPhysics.create_state(0.0, 0.0, 0.0)
	while c.forwardSpeed < 8.0:
		CarPhysics.step_car(c, 1.0, 0.0, 0.0, cls, 0.002, open, setup)
	var from := c.y
	var wide := 0.0
	for i in 1000:
		if absf(c.heading) > PI:
			break
		CarPhysics.step_car(c, 0.6, 0.0, CarPhysics.slow_steer(cls, 1.0, c.forwardSpeed), cls, 0.002, open, setup)
		wide = maxf(wide, absf(c.y - from))
	return wide

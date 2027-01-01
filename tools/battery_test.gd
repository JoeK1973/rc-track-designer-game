## Checks what the battery display says a car uses (battery.gd) against what Jon's use racing:
##   godot --headless --path . --script res://tools/battery_test.gd
extends SceneTree

const Battery = preload("res://scripts/battery.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")

## class: [minutes, how much of the time it's flat out, the least and most mAh]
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
	print("%d failed" % fails)
	quit(1 if fails else 0)


func _check(ok: bool, what: String) -> void:
	fails += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what)

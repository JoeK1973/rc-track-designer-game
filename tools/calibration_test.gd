## Setting up a transmitter (controller_config.gd), with pretend readings: one
## that only sends a small part of the range, a normal one, and knocks.
## The website's tools/calibrationCheck.mjs goes through the same.
##   godot --path . --headless -s res://tools/calibration_test.gd
extends SceneTree

const Config = preload("res://scripts/controller_config.gd")
const FRAME := 1.0 / 60.0

var failures := 0


func _init() -> void:
	for travel in [0.1, 0.17, 0.35, 1.0]:
		_transmitter(travel)
	_knock()
	_swing_past()
	_wrong_first()
	_widen()
	_deadband()
	print("ALL PASSED" if failures == 0 else "%d FAILED" % failures)
	quit(0 if failures == 0 else 1)


func check(what: String, ok: bool, detail = "") -> void:
	print("%s  %s%s" % ["ok  " if ok else "FAIL", what, "" if ok else "   " + str(detail)])
	if not ok:
		failures += 1


## Channel readings: steering, throttle and a third, still one, each a bit noisy.
func _ch(steer: float, trigger: float, i := 0) -> PackedFloat64Array:
	var n := 0.008 * sin(i * 2.1)
	return PackedFloat64Array([0.05 + steer + n, -0.02 + trigger - n, n, 0.0])


func _detector(step: String, draft: Dictionary):
	return Config.MovementDetector.new(draft.rest, func(c: int, o: float) -> bool: return Config.listens(step, draft, c, o))


## Moves out to each place in turn (half a second each way, held a moment) and
## then rests; the first answer, or null. The places are for steering or the trigger.
func _play(detector, places: Array, on_trigger: bool, rest_seconds := 1.5):
	var i := 0
	var at := 0.0
	for place: float in places + [0.0]:
		for k in 30:
			at = lerpf(at, place, (k + 1) / 30.0)
			i += 1
			var got = detector.update(_ch(0.0 if on_trigger else at, at if on_trigger else 0.0, i), FRAME)
			if got != null:
				return got
	for k in int(rest_seconds / FRAME):
		i += 1
		var got = detector.update(_ch(0.0, 0.0, i), FRAME)
		if got != null:
			return got
	return null


func _transmitter(travel: float) -> void:
	var name := "%d%% of the range" % roundi(travel * 100)
	var draft := {"rest": _ch(0.0, 0.0)}
	for part in [["left", -travel, false], ["right", travel, false], ["throttle", travel, true], ["brake", -travel, true]]:
		var got = _play(_detector(part[0], draft), [part[1]], part[2])
		check("%s: %s is taken" % [name, part[0]], got != null)
		if got == null:
			return
		check("%s: %s ends where it did" % [name, part[0]], absf(got.full - got.rest - part[1]) < 0.02, got)
		draft[part[0]] = got
	var steer := {"channel": draft.left.channel, "centre": draft.left.rest, "left": draft.left.full, "right": draft.right.full}
	check("%s: full lock drives full lock" % name, Config.steer_value(_ch(travel, 0), steer, 0.03, false) > 0.88
		and Config.steer_value(_ch(-travel, 0), steer, 0.03, false) < -0.88)
	check("%s: half is half" % name, absf(Config.steer_value(_ch(travel / 2, 0), steer, 0.0, false) - 0.5) < 0.06)
	check("%s: full throttle and full brake" % name, Config.one_way_value(_ch(0, travel), draft.throttle) > 0.88
		and Config.one_way_value(_ch(0, -travel), draft.brake) > 0.88)


func _knock() -> void:
	var draft := {"rest": _ch(0.0, 0.0)}
	check("jitter alone is never taken", _play(_detector("left", draft), [], false, 10.0) == null)
	var d = _detector("left", draft)
	check("a knock waits a moment", _play(d, [0.1], true, 0.3) == null)
	var got = _play(d, [-0.9], false)
	check("and the real movement after it wins", got != null and got.channel == 0 and got.full < -0.8, got)
	d = _detector("left", draft)
	for i in 300:
		if d.update(_ch(-0.17, 0.0, i), FRAME) != null:
			check("held over isn't let go", false)
			return
	check("held over isn't let go", true)
	check("the bar is full at the most it's seen", d.progress > 0.9, d.progress)


func _swing_past() -> void:
	var draft := {"rest": _ch(0.0, 0.0)}
	draft["left"] = _play(_detector("left", draft), [-1.0, 0.15], false)
	check("swinging past the middle doesn't change left", draft.left != null and draft.left.full < -0.9, draft.left)
	check("nor count as right", _play(_detector("right", draft), [0.15], false) == null)
	draft["throttle"] = _play(_detector("throttle", draft), [1.0], true)
	check("nor the trigger's as brake", _play(_detector("brake", draft), [-0.15], true) == null)
	check("a brake set to 40% is still taken", _play(_detector("brake", draft), [-0.4], true) != null)


func _wrong_first() -> void:
	var draft := {"rest": _ch(0.0, 0.0)}
	var got = _play(_detector("left", draft), [-0.17, 0.18], false)
	check("both ways on the left step keeps the first", got != null and got.full < 0.0, got)


## The test page moves the ends out, never in.
func _widen() -> void:
	var steer := {"channel": 0, "centre": 0.0, "left": -0.1, "right": 0.1}
	var row := func(v: float) -> PackedFloat64Array: return PackedFloat64Array([v])
	for v in [0.17, 0.05, -0.2, 0.0]:
		Config.widen_steer(row.call(v), steer)
	check("steering's ends move out only", steer.right == 0.17 and steer.left == -0.2, steer)
	var pull := {"channel": 0, "rest": 0.0, "full": -0.3}
	for v in [-0.5, 0.9, -0.2]:
		Config.widen_one_way(row.call(v), pull)
	check("throttle's end moves out, its own way only", pull.full == -0.5, pull)
	Config.widen_one_way(row.call(1.0), null)


## The throttle's own deadband: nothing until it's past it, and still all of it at the end.
func _deadband() -> void:
	var cal := {"channel": 1, "rest": 0.0, "full": 1.0}
	var at := func(v: float, dz: float) -> float: return Config.one_way_value(PackedFloat64Array([0.0, v]), cal, dz)
	check("a knock inside the throttle's deadband does nothing", at.call(0.14, 0.15) == 0.0 and at.call(0.14, 0.04) > 0.0)
	check("past it the throttle starts from nothing", at.call(0.16, 0.15) > 0.0 and at.call(0.16, 0.15) < 0.05, at.call(0.16, 0.15))
	check("and full is still full", is_equal_approx(at.call(1.0, 0.15), 1.0))

## Other players' cars over a poor connection (scripts/online/car_stream.gd): a
## car waits on the grid, then accelerates away into a corner. What's drawn is
## compared with what it did, next to how it was drawn before packets said when
## they were sent.
##   godot --headless --path . --script res://tools/netcode_test.gd [-- <file>]
## (a file name writes the cases the website's tools/netcodeCheck.mjs goes through)
extends SceneTree

const CarStream = preload("res://scripts/online/car_stream.gd")

const NETS := {
	# ms: the quickest, what's usually added, how often packets are held up together and for how long, lost
	"good": [15.0, 4.0, 0.0, 0.0, 0.0],
	"home wi-fi": [25.0, 12.0, 0.6, 70.0, 0.01],
	"relay": [70.0, 25.0, 1.0, 110.0, 0.03],
}

var failures := 0


func check(what: String, ok: bool, detail = "") -> void:
	print(("ok    " if ok else "FAIL  ") + what + "   " + str(detail))
	if not ok:
		failures += 1


## The car itself, t seconds in: held for 2 s, then 9 m/s2 to 12 m/s, and round a bend.
static func truth(t: float) -> Dictionary:
	var go := maxf(0.0, t - 2.0)
	var top := 12.0
	var a := 9.0
	var s := 0.5 * a * go * go if go < top / a else top * top / (2.0 * a) + (go - top / a) * top
	var v := minf(top, a * go)
	var bend := 14.0
	var r := 5.0
	var turn := clampf((s - bend) / r, 0.0, PI)
	var p := Vector2(minf(s, bend), 0.0) + Vector2(sin(turn), 1.0 - cos(turn)) * r
	if s > bend + PI * r:
		p.x -= s - bend - PI * r
	return {"x": p.x, "y": p.y, "heading": turn, "vx": cos(turn) * v, "vy": sin(turn) * v, "yawRate": v / r if turn > 0.0 and turn < PI else 0.0,
		"steer": 0.0, "wheelSpin": s / 0.032, "z": 0.03, "roll": 0.0, "pitch": 0.0, "laps": 0.0, "lastCross": -1.0, "finishTime": -1.0}


## [[arrives, sent, sample]...] in the order they arrive.
static func packets(net: Array, rng: RandomNumberGenerator, seconds := 6.0) -> Array:
	var out: Array = []
	var held := -1.0
	var t := 0.0
	var last := -100.0
	while t < seconds * 1000.0:
		t += rng.randf_range(15.5, 17.8) # the sender's frames
		if t - last < 1000.0 / 30.0:
			continue
		last = t
		if rng.randf() < net[4]:
			continue
		var at: float = t + net[0] + absf(rng.randfn(0.0, net[1]))
		if t > held and rng.randf() < net[2] / 30.0:
			held = t + net[3]
		if t <= held:
			at = maxf(at, held + net[0])
		out.append([at, t, truth(t / 1000.0)])
	out.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	return out


## How it was drawn before: 100 ms behind, by when packets arrived.
class Before:
	var list: Array = []

	func add(s: Dictionary, _sent: float, now: float) -> void:
		s["at"] = now
		list.append(s)
		if list.size() > 12:
			list.pop_front()

	func pose(now: float):
		if list.is_empty():
			return null
		var at := now - 100.0
		var after := -1
		for i in list.size():
			if list[i].at >= at:
				after = i
				break
		if after > 0:
			var a: Dictionary = list[after - 1]
			var b: Dictionary = list[after]
			var u: float = (at - a.at) / maxf(1.0, b.at - a.at)
			return {"x": lerpf(a.x, b.x, u), "y": lerpf(a.y, b.y, u)}
		var last: Dictionary = list[-1]
		var on := clampf((at - last.at) / 1000.0, 0.0, 0.25)
		return {"x": last.x + last.vx * on, "y": last.y + last.vy * on}


## Runs it frame by frame. worst, typical: how far a frame's movement was from what a
## smooth car's would have been (cm); back: frames it went backwards.
static func watch(stream, list: Array, stamped := true, frames = null) -> Dictionary:
	var i := 0
	var now := 1500.0
	var steps: Array = []
	var was = null
	var lag := 0.0
	var back := 0
	while now < 6000.0:
		now += 1000.0 / 60.0
		while i < list.size() and list[i][0] <= now:
			stream.add(list[i][2].duplicate(), list[i][1] if stamped else -1.0, now)
			i += 1
		var p = stream.pose(now)
		if p == null:
			continue
		if frames != null:
			frames.append([snappedf(now, 0.001), p.x, p.y, p.heading])
		var here := Vector2(p.x, p.y)
		if was != null:
			steps.append(here - was)
		was = here
		if now > 5000.0: # (how far behind it is, going steadily)
			var s := truth(now / 1000.0)
			lag = maxf(lag, here.distance_to(Vector2(s.x, s.y)) / 12.0 * 1000.0)
	var off: Array = []
	for k in range(1, steps.size()):
		off.append((steps[k] - steps[k - 1]).length() * 100.0)
		if steps[k].dot(steps[k - 1]) < -1e-7:
			back += 1
	off.sort()
	return {"worst": snappedf(off[-1], 0.1), "often": snappedf(off[int(off.size() * 0.95)], 0.1), "back": back, "lag": roundi(lag)}


func _init() -> void:
	var cases: Array = []
	for called in NETS:
		var sum := {"before": [0.0, 0.0, 0, 0], "now": [0.0, 0.0, 0, 0], "older": [0.0, 0.0, 0, 0]}
		for run in 20:
			var rng := RandomNumberGenerator.new()
			rng.seed = run + 1
			var list := packets(NETS[called], rng)
			var frames: Array = []
			for which in sum:
				var got := watch(Before.new() if which == "before" else CarStream.new(), list, which == "now", frames if which == "now" else null)
				sum[which][0] = maxf(sum[which][0], got.worst)
				sum[which][1] += got.often / 20.0
				sum[which][2] += got.back
				sum[which][3] = maxi(sum[which][3], got.lag)
			if run == 0:
				cases.append({"net": called, "packets": list, "frames": frames})
		for which in sum:
			print("      %-11s %-7s worst jump %5.1f cm, 1 frame in 20 over %4.1f cm, backwards %3d frames, %3d ms behind" % ([called, which] + sum[which]))
		check(called + ": smoother than before", sum.now[0] < sum.before[0] * 0.5 and sum.now[1] < sum.before[1] * 0.5)
		check(called + ": never backwards", sum.now[2] == 0)
		check(called + ": an older version's cars no worse", sum.older[1] <= sum.before[1])
	_picked_up()
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and not args[0].begins_with("--"):
		var f := FileAccess.open(args[0], FileAccess.WRITE)
		f.store_string(JSON.stringify(cases, "", true, true))
		print("wrote ", args[0])
	print("FAILED: %d" % failures if failures > 0 else "all passed")
	quit(1 if failures > 0 else 0)


## Put on the grid (or by a marshal): there at once, not slid across.
func _picked_up() -> void:
	var s = CarStream.new()
	var seen: Array = []
	for k in 60:
		var car := truth(0.0)
		car.x = 0.0 if k < 30 else 8.0
		s.add(car, k * 33.0, k * 33.0 + 30.0)
		for part in 2:
			seen.append(s.pose(k * 33.0 + 30.0 + part * 16.5).x)
	check("a car put somewhere else is there at once", seen.all(func(x) -> bool: return absf(x) < 0.01 or absf(x - 8.0) < 0.01) and is_equal_approx(seen[-1], 8.0))
	var gone = s.pose(60 * 33.0 + 2000.0)
	check("with no packets it stays put", is_equal_approx(gone.x, 8.0))

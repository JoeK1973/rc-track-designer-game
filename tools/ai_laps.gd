## Practice laps by the computer drivers, by themselves, with no picture (many times
## faster than real life): each level's weakest and best driver.
##   godot --headless --quit-after 2 --xr-mode off --path . --script res://tools/ai_laps.gd -- cotswold mendip --class=club --levels=easy,medium,hard --laps=3
## --reverse: the other way round. Prints each lap from the second on, how often a
## marshal was needed, time spent on grass, and how far off the line it was (m, on average).
extends SceneTree

const Ai = preload("res://scripts/ai_driver.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const OutdoorDriver = preload("res://scripts/outdoor_driver.gd")
const OutdoorTrack = preload("res://scripts/outdoor_track.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const TrackColliders = preload("res://scripts/track_colliders.gd")
const Fuel = preload("res://scripts/fuel.gd")
const DT := 1.0 / 500.0

var classes: PackedStringArray = ["club"]
var levels: PackedStringArray = ["easy", "medium", "hard"]
var laps := 3
var reverse := false


func _init() -> void:
	var names: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--class="):
			classes = a.trim_prefix("--class=").split(",")
		elif a.begins_with("--levels="):
			levels = a.trim_prefix("--levels=").split(",")
		elif a.begins_with("--laps="):
			laps = int(a.trim_prefix("--laps="))
		elif a == "--reverse":
			reverse = true
		else:
			names.append(a)
	for name: String in names:
		var t = OutdoorTrack.open("res://tracks/%s/track.json" % name)
		if t == null:
			continue
		if not reverse:
			_track(t, name)
		for l in OutdoorLayout.BUILT_IN.get(name, []):
			_track(t.with_layout({"track": name, "name": l.name, "barriers": l.barriers, "reverse": reverse}), "%s (%s)" % [name, l.name])
	quit()


func _track(t, label: String) -> void:
	var b = t.built()
	var field = t.lane_field()
	var line := Ai.RacingLine.new()
	if not line.load_ready(OutdoorDriver.line_file(t), field, b):
		OutdoorDriver.build_line(line, field, b, t.terrain)
	if not line.ok:
		print(label, ": no line")
		return
	line.set_terrain(t.terrain)
	var ground := TrackColliders.new(b.segments, b.circles, PackedFloat64Array())
	ground.terrain = t.terrain
	var derived := CarSetup.derive_all(CarSetup.baselines())
	for cls in classes:
		var id := CarPhysics.car_of(cls)
		var ln = line
		if id in ["tc5", "hatch5", "tour5"]:
			ln = Ai.RacingLine.new()
			if not ln.load_ready(OutdoorDriver.line_file(t, true), field, b):
				ln = line.widened(field, 0.36, t.terrain)
		var can := OutdoorDriver.car_for(derived[cls], cls)
		var on := OutdoorDriver.Ground.new(ln.points, t.terrain)
		var out: PackedStringArray = []
		for level in levels:
			for ability: float in [0.0, 1.0]:
				var d := OutdoorDriver.new(ln, Ai.SKILLS[level], ability, can, on, CarSetup.CARS[id])
				d.rng.seed = 7
				out.append("%s%d %s" % [level, ability, _drive(d, t, b, ground, derived[cls], cls)])
		print("%-26s %-9s rough %.2f %s" % [label, cls, on.rough, " | ".join(out)])


func _drive(d, t, b, ground, derived, cls: String) -> String:
	var pts: PackedVector2Array = d.line.points
	var n := pts.size()
	var from: int = d.line.nearest(Vector2(b.line_cx, b.line_cy))
	d.car = CarPhysics.create_state(pts[from].x, pts[from].y, (pts[(from + 3) % n] - pts[from]).angle())
	CarPhysics.find_ground(d.car, t.terrain, derived.of(CarPhysics.feel_of(cls)))
	var times: PackedStringArray = []
	var marshals := 0
	var grass := 0
	var off := 0.0
	var looks := 0
	var last := 0.0
	var part_before := 0.0
	var fuel := 0.0 # a petrol car's, against what Fuel.RACING says it burns racing
	var own = derived.of(CarPhysics.feel_of(cls))
	var half := false
	var first := 0.0
	var done := -1
	var time := 0.0
	var tick := 0
	while done < laps and time < 60.0 * (laps + 1):
		if tick % 5 == 0:
			d.ctl = d.control(DT * 5.0)
			looks += 1
			grass += int(t.terrain._grass(d.car.x, d.car.y))
			off += Vector2(d.car.x, d.car.y).distance_to(pts[d.index])
		CarPhysics.step_car(d.car, d.ctl[0], d.ctl[1], d.ctl[2], cls, DT, ground, derived)
		if CarPhysics.update_tipped(d.car, DT):
			d.back_on_line()
			marshals += 1
		elif d.check_stuck(DT):
			marshals += 1
		if own.petrol and done >= 1:
			fuel += Fuel.burn_rate(d.car.throttle, CarPhysics.engine_revs(d.car.forwardSpeed, d.car.throttle, float(CarPhysics.SPEED_CLASSES[cls].maxSpeed) * own.maxSpeedFactor, own.engage, d.car.spin, d.car.bog)) * DT
		tick += 1
		time += DT
		var part := float((d.index - from + n) % n) / n
		half = half or (part > 0.4 and part < 0.6)
		if done < 0 or (half and part_before > 0.9 and part < 0.1):
			if done > 0:
				times.append("%.2f" % (time - last))
			done += 1
			if done == 1:
				first = time
			last = time
			half = false
		part_before = part
	return "%s%s%s%s off %.2f" % [" ".join(times), " fuel x%.2f" % (fuel / (last - float(first))) if own.petrol else "", " MARSHAL %d" % marshals if marshals > 0 else "", " GRASS %.1f%%" % (100.0 * grass / looks) if grass > 0 else "", off / looks]

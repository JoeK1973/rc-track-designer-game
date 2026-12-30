## Races between the computer drivers, with no picture (many times faster than real
## life), to see how they get on: passes, contact, marshals and the spread of lap times.
##   godot --headless --quit-after 2 --xr-mode off --path . --script res://tools/ai_races.gd -- cotswold --class=club --level=hard --cars=6 --laps=6 --races=2
## A track is a folder in tracks/ (mendip:Standard for a layout) or an indoor track's .json.
## --mixed: every other driver is an easy one, to be lapped. --alone: they ignore each
## other (as before 28 Dec 2026). --who: says what each driver is like. --log: each contact.
extends SceneTree

const Ai = preload("res://scripts/ai_driver.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const OutdoorDriver = preload("res://scripts/outdoor_driver.gd")
const OutdoorTrack = preload("res://scripts/outdoor_track.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const TrackColliders = preload("res://scripts/track_colliders.gd")
const TrackGeometry = preload("res://scripts/track_geometry.gd")
const LaneLine = preload("res://scripts/lane_line.gd")
const RacingLanes = preload("res://scripts/racing_lanes.gd")
const Traffic = preload("res://scripts/traffic.gd")
const Racecraft = preload("res://scripts/racecraft.gd")
const Character = preload("res://scripts/driver_character.gd")
const DT := 1.0 / 500.0

var opt := {"class": "club", "level": "hard", "cars": "6", "laps": "6", "races": "2", "seed": "1"}
var flags := {}


func _init() -> void:
	var names: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			opt[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
		elif a.begins_with("--"):
			flags[a.trim_prefix("--")] = true
		else:
			names.append(a)
	for name: String in names:
		_track(name)
	quit()


func _track(name: String) -> Dictionary:
	var t = null
	var b
	var field
	var ground
	var cls: String = opt["class"]
	var car_id := CarPhysics.car_of(cls)
	var big := car_id in ["tc5", "hatch5", "tour5"]
	var line = Ai.RacingLine.new()
	if name.ends_with(".json"):
		var tr: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(name))
		b = TrackGeometry.build_track(tr.pieces, tr.trackLength, tr.trackWidth, tr.directionArrow, tr.get("hallMargins"), tr.rostrum, tr.get("startLine"), tr.get("gridPositions"), tr.get("pitTables", []), str(tr.get("hall", "")))
		field = LaneLine.new()
		field.build(b.edges(), b.circles, tr.trackLength, tr.trackWidth)
		ground = TrackColliders.new(b.segments, b.circles, b.bumps(), b.strips)
		line.build(field, b)
	else:
		var folder := name.get_slice(":", 0)
		t = OutdoorTrack.open("res://tracks/%s/track.json" % folder)
		if name.contains(":"):
			for l in OutdoorLayout.BUILT_IN[folder]:
				if l.name.begins_with(name.get_slice(":", 1)):
					t = t.with_layout({"track": folder, "name": l.name, "barriers": l.barriers})
		b = t.built()
		field = t.lane_field()
		ground = TrackColliders.new(b.segments, b.circles, PackedFloat64Array())
		ground.terrain = t.terrain
		if not line.load_ready(OutdoorDriver.line_file(t, big), field, b):
			line.build(field, b)
		line.set_terrain(t.terrain)
	var derived = CarSetup.derive_all(CarSetup.baselines())[cls]
	var began := Time.get_ticks_msec()
	var lanes := RacingLanes.new(line, field, t.terrain if t != null else null, big)
	var can = OutdoorDriver.car_for(derived, cls) if t != null else null
	var on = OutdoorDriver.Ground.new(line.points, t.terrain) if t != null else null
	var made := Time.get_ticks_msec() - began
	var total := {"passes": 0, "light": 0, "hard": 0, "marshals": 0, "time": 0.0, "tried": 0, "made": 0, "gave": 0, "lapped": 0, "cars": 0}
	var spread: Array = []
	var best: Array = []
	var cost := 0.0
	for race in int(opt.races):
		var r := _race(name, b, t, line, lanes, can, on, ground, derived, cls, int(opt.seed) + race)
		for k in total:
			total[k] += r[k]
		spread.append_array(r.spread)
		best.append_array(r.best)
		cost = maxf(cost, r.cost)
	best.sort()
	var minutes: float = total.time * int(opt.cars) / 60.0
	print("%-18s %-8s %-6s lanes %d ms | per car a minute: passes %.2f (tried %.2f, made %.2f) rubs %.2f HITS %.2f marshals %.2f | lapped cars let by %d of %d | laps best %.2f to %.2f, spread %.2f s | %.0f us a car a look" % [name.get_file().substr(0, 18), cls, opt.level, made,
		total.passes / minutes, total.tried / minutes, total.made / minutes, total.light / minutes, total.hard / minutes, total.marshals / minutes, total.gave, total.lapped,
		best[0] if not best.is_empty() else 0.0, best[-1] if not best.is_empty() else 0.0,
		spread.reduce(func(a, x): return a + x, 0.0) / maxf(1.0, spread.size()), cost])
	total["minutes"] = minutes
	return total


func _race(name: String, b, t, line, lanes, can, on, ground, derived, cls: String, seed_: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var count := int(opt.cars)
	var size: Dictionary = CarSetup.CARS[CarPhysics.car_of(cls)]
	var start: int = line.nearest(Vector2(b.line_cx, b.line_cy))
	var n: int = line.points.size()
	var top: float = float(CarPhysics.SPEED_CLASSES[cls].maxSpeed) * derived.of(CarPhysics.feel_of(cls)).maxSpeedFactor * 0.92
	var traffic := Traffic.new(lanes, start)
	var cars: Array = []
	var abilities: Array = []
	for i in count:
		abilities.append((i + rng.randf()) / count)
	for i in range(count - 1, 0, -1): # (shuffled, the same each time for a seed)
		var j := rng.randi() % (i + 1)
		var was = abilities[i]
		abilities[i] = abilities[j]
		abilities[j] = was
	for i in count:
		var level: String = "easy" if flags.has("mixed") and i % 2 == 1 else opt.level
		var d
		if t != null:
			d = OutdoorDriver.new(line, Ai.SKILLS[level], abilities[i], can, on, size)
		else:
			d = Ai.AiDriver.new(line, Ai.SKILLS[level], abilities[i], top, size)
		d.rng.seed = seed_ * 100 + i
		d.start_index = start
		d.race(Character.make(level, abilities[i], d.rng), lanes)
		if not flags.has("alone"):
			d.craft = Racecraft.new(d, lanes, d.who, i)
		if flags.has("who") and seed_ == int(opt.seed):
			print("   ", i, " ", level, ": ", d.who.words(), "  ", d.who.scores)
		var at: int = (start - int((1.2 + i * 0.9 * size.long) / 0.1) + n) % n
		var p: Vector2 = line.points[at] + lanes.side[at] * lanes.across(at, 0.5 if i % 2 == 0 else -0.5)
		d.car = CarPhysics.create_state(p.x, p.y, (line.points[(at + 3) % n] - line.points[at]).angle())
		if t != null:
			CarPhysics.find_ground(d.car, t.terrain, derived.of(CarPhysics.feel_of(cls)))
		cars.append(d)
	var out := {"passes": 0, "light": 0, "hard": 0, "marshals": 0, "time": 0.0, "tried": 0, "made": 0, "gave": 0, "lapped": 0, "cars": count, "spread": [], "best": [], "cost": 0.0}
	var times: Array = cars.map(func(_d) -> Array: return [])
	var touched := {}
	var order: Array = range(count)
	var swapped := {}
	var time := 0.0
	var tick := 0
	var spent := 0
	var looks := 0
	var last_up := {}
	while time < 400.0 and not cars.any(func(d) -> bool: return d.laps >= int(opt.laps)):
		if tick % 25 == 0:
			var a := Time.get_ticks_usec()
			var all: Array = []
			for i in count:
				all.append({"id": i, "car": cars[i].car, "laps": cars[i].laps, "started": cars[i].lap_start != null})
			traffic.update(all)
			for d in cars:
				if d.craft != null:
					d.craft.think(traffic)
			spent += Time.get_ticks_usec() - a
			looks += count
			# The order, once it's held for a second.
			var now: Array = range(count)
			now.sort_custom(func(x, y) -> bool: return traffic.now[x].laps > traffic.now[y].laps)
			for x in count:
				for y in range(x + 1, count):
					var before: bool = order.find(x) < order.find(y)
					var is_now: bool = now.find(x) < now.find(y)
					var key := x * 10 + y
					if before != is_now:
						swapped[key] = swapped.get(key, 0) + 1
						if swapped[key] == 20:
							order = now.duplicate()
							swapped.clear()
							if time > 6.0:
								out.passes += 1
							break
					else:
						swapped.erase(key)
					var up := floori(absf(traffic.now[x].laps - traffic.now[y].laps))
					var had: Array = last_up.get(key, [0, 0])
					had[1] = had[1] + 1 if up > had[0] else 0
					if had[1] > 15:
						had = [up, 0]
						out.lapped += 1
					last_up[key] = had
		for d in cars:
			if tick % 5 == 0:
				d.ctl = d.control(DT * 5.0)
			CarPhysics.step_car(d.car, d.ctl[0], d.ctl[1], d.ctl[2], cls, DT, ground, derived)
			if CarPhysics.update_tipped(d.car, DT):
				d.back_on_line()
				out.marshals += 1
				if flags.has("log"):
					print("      marshal (tipped) car %d at %.1f s, point %d" % [cars.find(d), time, d.index])
			elif d.check_stuck(DT):
				out.marshals += 1
				if flags.has("log"):
					print("      marshal (stuck) car %d at %.1f s, point %d" % [cars.find(d), time, d.index])
			var part := float((maxi(d.index, 0) - start + n) % n) / n
			if part > 0.3 and part < 0.7:
				d.been_round = true
			if d.last_part > 0.8 and part < 0.2:
				if d.lap_start == null:
					d.lap_start = time
				elif d.been_round:
					d.laps += 1
					times[cars.find(d)].append(time - d.lap_start)
					d.lap_start = time
					d.been_round = false
			d.last_part = part
		for i in count:
			for k in range(i + 1, count):
				var x = cars[i].car
				var y = cars[k].car
				if absf(x.x - y.x) + absf(x.y - y.y) > 2.0:
					continue
				var vx: float = x.vx
				var vy: float = x.vy
				CarPhysics.collide_cars(x, y)
				var hit := Vector2(x.vx - vx, x.vy - vy).length()
				if hit > 0.03:
					var key := i * 10 + k
					var was: Dictionary = touched.get(key, {"t": -9.0, "hard": false})
					if time - was.t > 0.7:
						was = {"t": time, "hard": false}
						out.light += 1
					if hit > 0.6 and not was.hard:
						was.hard = true
						out.hard += 1
						out.light -= 1
						if flags.has("log") and cars[i].craft != null:
							var ti = traffic.now[i]
							var tk = traffic.now[k]
							print("      hit %.1f m/s: %d (%s q%.2f y%.2f v%.1f s%.2f cap%.1f) and %d (%s q%.2f y%.2f v%.1f s%.2f cap%.1f) at %.1f s, corner %s" % [hit, i, cars[i].craft.doing, cars[i].q, ti.y, ti.v, ti.s, minf(cars[i].craft.cap, 99), k, cars[k].craft.doing, cars[k].q, tk.y, tk.v, tk.s, minf(cars[k].craft.cap, 99), time, cars[i].craft._next_corner(maxi(cars[i].index, 0))])
					was.t = time
					touched[key] = was
		tick += 1
		time += DT
	out.time = time
	out.cost = float(spent) / maxi(1, looks)
	for i in count:
		var l: Array = times[i].slice(1)
		if l.size() > 1:
			out.spread.append(l.max() - l.min())
		if not times[i].is_empty():
			out.best.append(times[i].min())
		if cars[i].craft != null:
			out.tried += cars[i].craft.tried
			out.made += cars[i].craft.made
			out.gave += cars[i].craft.gave_way
	return out

## Computer drivers for single player races. RacingLine finds the way round
## the track once (a route search over the marshal's distance field), then
## pulls it tight inside the lane and shapes it for the quickest lap (wide
## entries, late apexes). Each AiDriver steers along it (the line's bend plus
## corrections for being off it) and brakes for the speed ahead, driving the
## same car physics as the player. Drivers have an ability within their
## level: the best are quicker and make fewer, smaller mistakes.
extends RefCounted

const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const OutdoorTrackGrip = preload("res://scripts/outdoor_track.gd")

const GRID := 0.1 # m, the route search's grid
const MIN_CLEAR := 0.14 # m from a barrier: room for half the car
## The car the line is optimised for: a quick club car (cornering g,
## braking m/s², standing pull m/s², top speed m/s) and how close to a
## barrier the line may go (half the car's width plus a little).
const OPT_GRIP := 2.0
const OPT_BRAKE := 9.0
const OPT_DRIVE := 16.0
const OPT_TOP := 14.9
const OPT_MARGIN := 0.23
## Steering: how much of the line's bend to steer for up front, then per
## metre off the line and per radian of travel across it (at a standstill;
## gentler as the speed rises).
const STEER_FEED := 0.5
const STEER_OFF := 8.0
const STEER_COURSE := 3.5
## However far off the line, come back at no more than this angle to it (rad): any
## more and a car that turns tightly goes round and round instead of rejoining.
const STEER_REJOIN := 1.0
const SNAPPY_STEER := 0.7
const SNAPPY_CATCH := 0.17 # how far its tail's out (rad) before they steer into it
## Cornering (g) past which the car starts to run wide or spin.
const LIMIT_G := 1.92

## How each level drives. Pairs are [the weakest driver, the best]: every
## computer driver gets an ability between the two, so a field has a spread.
## grip: cornering the speed plan uses (g; the car manages about 2.1);
## brake: m/s² the plan brakes at; line_noise: m they wander off the line;
## pace_noise: how much each corner's speed varies; mistake: chance of a
## proper mistake at a corner (in too hot, an apex missed, a lift) and
## mistake_size: how big. On Frome Track 4 (club cars) the levels lap at
## about 12-13 s, 10.5 s and 9-9.5 s; an expert human does 8.7.
## Planned grip (g) on sloping ground, the most (see RacingLine.set_terrain).
const SLOPE_GRIP := 1.3
## m from the line: further than this for a while and the driver is marshalled.
const LOST_DISTANCE := 3.0

## corner, stop, fast (outdoors, OutdoorDriver): the shares of the car's cornering grip,
## brakes and motor they use.
const SKILLS := {
	"easy": {"label": "Easy", "grip": [0.8, 0.92], "brake": [3.5, 4.5], "line_noise": [0.09, 0.06],
		"pace_noise": [0.06, 0.045], "mistake": [0.22, 0.14], "mistake_size": [0.3, 0.22],
		"corner": [0.4, 0.5], "stop": [0.45, 0.55], "fast": [0.7, 0.76]},
	"medium": {"label": "Medium", "grip": [1.2, 1.36], "brake": [5.5, 6.5], "line_noise": [0.055, 0.04],
		"pace_noise": [0.04, 0.03], "mistake": [0.12, 0.07], "mistake_size": [0.22, 0.15],
		"corner": [0.56, 0.68], "stop": [0.6, 0.72], "fast": [0.82, 0.88]},
	"hard": {"label": "Hard", "grip": [1.66, 1.82], "brake": [8.0, 9.0], "line_noise": [0.035, 0.012],
		"pace_noise": [0.022, 0.008], "mistake": [0.06, 0.015], "mistake_size": [0.1, 0.05],
		"corner": [0.72, 0.86], "stop": [0.72, 0.86], "fast": [0.92, 0.97]},
}


## A binary min-heap of (key, value) for the route search.
class MinHeap:
	var keys := PackedFloat32Array()
	var values := PackedInt32Array()

	func is_empty() -> bool:
		return keys.is_empty()

	func top_key() -> float:
		return keys[0]

	func push(key: float, value: int) -> void:
		keys.append(key)
		values.append(value)
		var i := keys.size() - 1
		while i > 0:
			var parent := (i - 1) / 2
			if keys[parent] <= keys[i]:
				break
			_swap(i, parent)
			i = parent

	func pop() -> int:
		var top := values[0]
		var last := keys.size() - 1
		_swap(0, last)
		keys.resize(last)
		values.resize(last)
		var i := 0
		while true:
			var l := i * 2 + 1
			var r := l + 1
			var m := i
			if l < last and keys[l] < keys[m]:
				m = l
			if r < last and keys[r] < keys[m]:
				m = r
			if m == i:
				break
			_swap(i, m)
			i = m
		return top

	func _swap(a: int, b: int) -> void:
		var k := keys[a]
		keys[a] = keys[b]
		keys[b] = k
		var v := values[a]
		values[a] = values[b]
		values[b] = v


class RacingLine:
	var points := PackedVector2Array()
	var curvature := PackedFloat32Array()
	var length := 0.0
	var ok := false
	## Outdoor tracks: the most grip (g) a driver should count on at each
	## point, lower on banking and hills (set_terrain); empty indoors.
	var grip_cap := PackedFloat32Array()

	## Outdoors: caps the grip the drivers plan for where the ground slopes
	## (the car is lighter over crests and twitchy onto banking).
	func set_terrain(terrain) -> void:
		grip_cap.resize(points.size())
		for i in points.size():
			var p := points[i]
			var steep := 0.0
			for o in [Vector2(0, 0), Vector2(0.4, 0), Vector2(-0.4, 0), Vector2(0, 0.4), Vector2(0, -0.4)]:
				var g: PackedFloat64Array = terrain.ground(p.x + o.x, p.y + o.y, 0.0, 0.0)
				steep = maxf(steep, sqrt(g[2] * g[2] + g[3] * g[3]))
			# Flat asphalt: a little under its limit (the carpet's, scaled).
			var flat: float = LIMIT_G * terrain.grip_at(p.x, p.y) * 0.95
			grip_cap[i] = minf(flat, lerpf(flat, SLOPE_GRIP * OutdoorTrackGrip.ASPHALT_GRIP, clampf(steep / 0.12, 0.0, 1.0)))

	## Finds the way round: the cheapest route on a 10 cm grid from just past
	## the start line back to just before it (the line itself is blocked, so
	## the route has to go the whole way round in the race direction). Cells
	## too close to a barrier for the car are closed, and the cost rises near
	## barriers, so the route keeps to the middle of narrow lanes. False if
	## there is no way round.
	## quick: the way round only, not the fastest line (the layout editor).
	func build(field, b, quick := false) -> bool:
		ok = false
		if not b.has_start_line:
			return false
		var g := GRID
		var gx0: float = field.x0
		var gy0: float = field.y0
		var w := int((field.nx - 1) * field.CELL / g)
		var h := int((field.ny - 1) * field.CELL / g)
		var clear := PackedFloat32Array()
		clear.resize(w * h)
		for j in h:
			for i in w:
				clear[j * w + i] = field.at(gx0 + i * g, gy0 + j * g)
		# Close the start line (a little past its ends).
		var la := Vector2(b.line_ax, b.line_ay)
		var lb := Vector2(b.line_bx, b.line_by)
		var along := (lb - la).normalized()
		la -= along * 0.15
		lb += along * 0.15
		var nrm := Vector2(b.line_dx, b.line_dy).normalized() # towards "after the line"
		for j in h:
			for i in w:
				var p := Vector2(gx0 + i * g, gy0 + j * g)
				if Geometry2D.get_closest_point_to_segment(p, la, lb).distance_to(p) < 0.09:
					clear[j * w + i] = -1.0
		var centre := (la + lb) * 0.5
		var source := _cell(centre + nrm * 0.3, gx0, gy0, w, h)
		var goal := _cell(centre - nrm * 0.3, gx0, gy0, w, h)
		if source < 0 or goal < 0 or clear[source] < MIN_CLEAR or clear[goal] < MIN_CLEAR:
			return false
		# Dijkstra.
		var dist := PackedFloat32Array()
		dist.resize(w * h)
		dist.fill(INF)
		var from := PackedInt32Array()
		from.resize(w * h)
		from.fill(-1)
		var done := PackedByteArray()
		done.resize(w * h)
		var heap := MinHeap.new()
		dist[source] = 0.0
		heap.push(0.0, source)
		var steps := [[1, 0, 1.0], [-1, 0, 1.0], [0, 1, 1.0], [0, -1, 1.0],
			[1, 1, 1.4142], [1, -1, 1.4142], [-1, 1, 1.4142], [-1, -1, 1.4142]]
		while not heap.is_empty():
			var d0 := heap.top_key()
			var cell := heap.pop()
			# (Once each: a tie rounded up is queued again and again, for ever in wide-open places.)
			if d0 > dist[cell] or done[cell] == 1:
				continue
			done[cell] = 1
			if cell == goal:
				break
			var ci := cell % w
			var cj := cell / w
			for st in steps:
				var ni: int = ci + st[0]
				var nj: int = cj + st[1]
				if ni < 0 or nj < 0 or ni >= w or nj >= h:
					continue
				var n := nj * w + ni
				var c := clear[n]
				if c < MIN_CLEAR:
					continue
				var nd: float = d0 + float(st[2]) * g * (1.0 + 0.25 / maxf(c - 0.1, 0.03))
				if nd < dist[n]:
					dist[n] = nd
					from[n] = cell
					heap.push(nd, n)
		if from[goal] < 0:
			return false
		var path := PackedVector2Array()
		var k := goal
		while k >= 0:
			path.append(Vector2(gx0 + (k % w) * g, gy0 + (k / w) * g))
			k = from[k]
		path.reverse()
		if path.size() < 30:
			return false
		# Close the loop across the line, then smooth.
		path.append(path[0])
		points = _resample(path, 0.1)
		points.remove_at(points.size() - 1)
		_tighten(field)
		if not quick:
			_optimise(field)
		_measure()
		ok = points.size() > 20
		return ok

	## The line worked out beforehand (tools/make_racing_lines.gd): a long lap
	## takes this 15 s or more. False if there's none, or if it was made for
	## another field or start line than these.
	func load_ready(file: String, field, b) -> bool:
		ok = false
		if not b.has_start_line or not FileAccess.file_exists(file):
			return false
		var data = JSON.parse_string(FileAccess.get_file_as_string(file))
		if not (data is Dictionary) or int(data.get("made_for", 0)) != made_for(field, b):
			return false
		points = PackedVector2Array()
		for p in data.points:
			points.append(Vector2(p[0], p[1]))
		_measure()
		ok = points.size() > 20
		return ok

	## Keeps the line for load_ready.
	func save(file: String, field, b) -> void:
		var f := FileAccess.open(file, FileAccess.WRITE)
		if f == null:
			return
		var out := []
		for p in points:
			out.append([snappedf(p.x, 0.0001), snappedf(p.y, 0.0001)])
		f.store_string(JSON.stringify({"made_for": made_for(field, b), "points": out}))
		f.close()

	static func made_for(field, b) -> int:
		return hash([hash(field.grid), "%.3f %.3f %.3f %.3f %.3f %.3f" % [b.line_ax, b.line_ay, b.line_bx, b.line_by, b.line_dx, b.line_dy]])

	## Lap time (s) round a closed line of points for a car that corners at
	## grip_g, brakes at BRAKE and pulls like a club car: the speed plan's
	## forward (power) and backward (braking) passes.
	static func lap_time(pts: PackedVector2Array, curv: PackedFloat32Array) -> float:
		var n := pts.size()
		var ds := PackedFloat32Array()
		ds.resize(n)
		var v := PackedFloat32Array()
		v.resize(n)
		for i in n:
			ds[i] = pts[i].distance_to(pts[(i + 1) % n])
			v[i] = minf(OPT_TOP, sqrt(OPT_GRIP * CarPhysics.G / maxf(curv[i], 1e-3)))
		var lim := v.duplicate()
		# Start the passes from the slowest point so one lap closes the loop.
		var slow := 0
		for i in n:
			if lim[i] < lim[slow]:
				slow = i
		for k in n:
			var j := (slow + k) % n
			var i := (j + 1) % n
			var a := OPT_DRIVE * maxf(0.0, 1.0 - v[j] / OPT_TOP)
			v[i] = minf(lim[i], sqrt(v[j] * v[j] + 2.0 * a * ds[j]))
		for k in n:
			var i := (slow - k + n) % n
			var j := (i + 1) % n
			v[i] = minf(v[i], sqrt(v[j] * v[j] + 2.0 * OPT_BRAKE * ds[i]))
		var t := 0.0
		for i in n:
			t += ds[i] / maxf(0.3, v[i])
		return t

	static func curvatures(pts: PackedVector2Array, span: int) -> PackedFloat32Array:
		var n := pts.size()
		var out := PackedFloat32Array()
		out.resize(n)
		for i in n:
			out[i] = _menger(pts[(i - span + n) % n], pts[i], pts[(i + span) % n])
		return out

	static func _menger(a: Vector2, b: Vector2, c: Vector2) -> float:
		var ab := a.distance_to(b)
		var bc := b.distance_to(c)
		var ca := c.distance_to(a)
		var area2 := absf((b - a).cross(c - a))
		return 0.0 if ab * bc * ca < 1e-9 else 2.0 * area2 / (ab * bc * ca)

	## Moves the line sideways, a bump at a time, wherever that makes the lap
	## quicker: wide entries, late apexes and straighter exits, the way a
	## fast driver goes round, rather than the shortest way. Works on a
	## coarse copy (30 cm) and resamples back to 10 cm.
	func _optimise(field) -> void:
		var coarse := PackedVector2Array()
		for i in range(0, points.size(), 3):
			coarse.append(points[i])
		var n := coarse.size()
		if n < 20:
			return
		var curv := curvatures(coarse, 1)
		var best := lap_time(coarse, curv)
		var weights := [1.0, 0.8, 0.45, 0.15]
		var step := 0.06
		for sweep in 40:
			var improved := false
			for c in n:
				var p0 := coarse[(c - 1 + n) % n]
				var p1 := coarse[(c + 1) % n]
				var t := (p1 - p0).normalized()
				var nrm := Vector2(-t.y, t.x)
				for dir in [1.0, -1.0]:
					var trial := coarse.duplicate()
					var clear := true
					for k in range(-3, 4):
						var i := (c + k + n) % n
						var q: Vector2 = trial[i] + nrm * (step * dir * float(weights[absi(k)]))
						if field.at(q.x, q.y) < OPT_MARGIN:
							clear = false
							break
						trial[i] = q
					if not clear:
						continue
					var tc := curv.duplicate()
					for k in range(-4, 5):
						var i := (c + k + n) % n
						tc[i] = _menger(trial[(i - 1 + n) % n], trial[i], trial[(i + 1) % n])
					var lt := lap_time(trial, tc)
					if lt < best - 1e-5:
						best = lt
						coarse = trial
						curv = tc
						improved = true
						break
			if not improved:
				if step < 0.02:
					break
				step *= 0.5
		coarse.append(coarse[0])
		var fine := _resample(coarse, 0.1)
		fine.remove_at(fine.size() - 1)
		# Smooth out the coarse corners for the curvature estimate.
		var m := fine.size()
		for it in 6:
			var next := fine.duplicate()
			for i in m:
				var q := (fine[(i - 1 + m) % m] + fine[i] * 2.0 + fine[(i + 1) % m]) * 0.25
				if field.at(q.x, q.y) >= OPT_MARGIN - 0.02:
					next[i] = q
			fine = next
		points = fine

	static func _cell(p: Vector2, gx0: float, gy0: float, w: int, h: int) -> int:
		var i := roundi((p.x - gx0) / GRID)
		var j := roundi((p.y - gy0) / GRID)
		if i < 0 or j < 0 or i >= w or j >= h:
			return -1
		return j * w + i

	static func _resample(pts: PackedVector2Array, spacing: float) -> PackedVector2Array:
		var out := PackedVector2Array([pts[0]])
		var carry := 0.0
		for i in range(1, pts.size()):
			var a := pts[i - 1]
			var b := pts[i]
			var seg := a.distance_to(b)
			var d := spacing - carry
			while d <= seg:
				out.append(a.lerp(b, d / seg))
				d += spacing
			carry = seg - (d - spacing)
		return out

	## Pulls the line tight (shorter, straighter) while keeping the car's
	## half width plus a margin away from the barriers.
	func _tighten(field) -> void:
		var n := points.size()
		var room := PackedFloat32Array()
		room.resize(n)
		var centre := points.duplicate()
		for i in n:
			room[i] = maxf(0.0, field.at(centre[i].x, centre[i].y) - 0.26)
		for it in 120:
			var next := points.duplicate()
			for i in n:
				var mid := (points[(i - 1 + n) % n] + points[(i + 1) % n]) * 0.5
				var q := points[i].lerp(mid, 0.5)
				var off := q - centre[i]
				if off.length() > room[i]:
					q = centre[i] + off.normalized() * room[i]
				next[i] = q
			points = next
		# A little smoothing for the curvature estimate.
		for it in 4:
			var next := points.duplicate()
			for i in n:
				next[i] = (points[(i - 1 + n) % n] + points[i] * 2.0 + points[(i + 1) % n]) * 0.25
			points = next

	func _measure() -> void:
		var n := points.size()
		curvature.resize(n)
		length = 0.0
		for i in n:
			var a := points[(i - 3 + n) % n]
			var b := points[i]
			var c := points[(i + 3) % n]
			# Menger curvature of three points.
			var ab := a.distance_to(b)
			var bc := b.distance_to(c)
			var ca := c.distance_to(a)
			var area2 := absf((b - a).cross(c - a))
			curvature[i] = 0.0 if ab * bc * ca < 1e-9 else 2.0 * area2 / (ab * bc * ca)
			length += points[i].distance_to(points[(i + 1) % n])

	## The same line for a wider car: moved over wherever it's closer than margin (m)
	## to a barrier, as far as the lane has room. Point for point the same way round.
	func widened(field, margin: float, terrain = null) -> RacingLine:
		var out := RacingLine.new()
		out.ok = ok
		var n := points.size()
		var pts := points.duplicate()
		const E := 0.04
		for it in 90:
			var next := pts.duplicate()
			for i in n:
				var a := pts[(i - 2 + n) % n]
				var b := pts[(i + 2) % n]
				var side := (b - a).orthogonal().normalized()
				var p := pts[i]
				if it < 80 or it % 2 == 0: # (straightened out, evenly)
					p = (pts[(i - 1 + n) % n] + p * 2.0 + pts[(i + 1) % n]) * 0.25
					p += (points[i] - p) * 0.02
				var room: float = field.at(p.x, p.y)
				if room < margin:
					# To whichever side there's more room on.
					var up: float = field.at(p.x + side.x * E, p.y + side.y * E) - field.at(p.x - side.x * E, p.y - side.y * E)
					p += side * clampf(up / (2.0 * E), -1.0, 1.0) * minf(margin - room, 0.03)
				next[i] = p
			pts = next
		out.points = pts
		out._measure()
		if terrain != null:
			out.set_terrain(terrain)
		return out

	## The nearest line point to p, searching around a previous index.
	func nearest(p: Vector2, around := -1) -> int:
		var n := points.size()
		var best := 0
		var best_d := INF
		if around < 0:
			for i in n:
				var d := points[i].distance_squared_to(p)
				if d < best_d:
					best_d = d
					best = i
			return best
		for k in range(-30, 60):
			var i := (around + k + n) % n
			var d := points[i].distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = i
		return best


## One computer driver and its car.
class AiDriver:
	var name := ""
	var livery := "venom"
	var skill: Dictionary
	var ability := 0.5 # 0 the weakest driver at this level, 1 the best
	var car # CarPhysics.State
	var line: RacingLine
	var speeds := PackedFloat32Array()
	var index := -1
	var stuck := 0.0
	var visual: Node3D
	var tag: Label3D
	# Lap counting (as the player's).
	var laps := 0
	var lap_start = null
	var grid_ahead := false # it started the race past the line
	var best_lap = null
	var previous_side := 0.0
	var about = null # the words over it on the grid (main.gd)
	var finished := false
	var last_cross := -1.0 # race time at its last line crossing
	var prev := Vector3.ZERO # x, y, heading before the last step
	var prev_o := Vector3.ZERO # the model's origin and orientation before the last step
	var prev_q := Quaternion.IDENTITY
	var ctl := [0.0, 0.0, 0.0] # the last control()
	var start_index := 0 # the line point at the start line
	var been_round := false # past the far side of the track since its last lap
	var last_part := 0.0 # how far round the lap it was (0 to 1)
	var line_offset := 0.0 # m to the side of the line it's aiming for (+ as steer)
	# How this driver drives (from the level and their ability).
	var line_noise := 0.0 # m: how far they wander off the line
	var pace_noise := 0.0 # how much each corner's speed varies
	var mistake_rate := 0.0 # chance of a proper mistake at each corner
	var mistake_size := 0.0 # how big those are
	# Corners (where braking starts) and what this driver does at the next.
	var corner_starts := PackedInt32Array()
	var next_corner := 0
	var corner_pace := 1.0 # speed through this corner (1 = the plan)
	var wander := 0.0 # the slow drift off the line
	var miss := 0.0 # a missed apex: m to the side, fading
	var hesitate := 0.0 # s left of a lift
	var rng := RandomNumberGenerator.new()
	var wheelbase := 0.257
	var big := false # the 1:5 car
	var snappy := false # a 1:12 car: more lock, and quicker to turn and to slide
	var pedal := 1.0 # the hardest it presses the brake (less in a corner)
	var feather := false # it slows a lot off the power (a 1:12 Mini)
	var pace_cap := 1.0 # the fastest an ordinary corner gets (speed factor)
	var size: Dictionary # its car (CarSetup.CARS)
	var top := 12.0
	# Who they are, and racing other cars (race()).
	var who = null # DriverCharacter
	var craft = null # Racecraft
	var lanes = null # RacingLanes
	var lane_speeds := [PackedFloat32Array(), PackedFloat32Array()] # down the lane on the - side, and the +
	var lunge_speeds := [PackedFloat32Array(), PackedFloat32Array()] # the same, passing someone: later on the brakes
	var corners: Array = [] # {turn, apex (line points), way (the side its inside is on)}
	var q := 0.0 # where across the track it is (see RacingLanes)
	var _q_going := 0.0
	var form := 0.0 # how this lap is going (speed, + quicker)
	var _drift_to := 0.0
	var _drift_for := 0.0
	var wait := 0.0 # s before it reacts to the start
	var _away := 1.0 # how well it pulls away
	var pit = null # PitStop: its fuel, when there's refuelling
	var most := INF # m/s, no faster than this (on the way to the pits)

	## top_speed: the fastest the car gets on a straight (m/s). driver_ability:
	## 0 to 1, the weakest to the best at this level. car_size: its car (CarSetup.CARS).
	func _init(racing_line: RacingLine, skill_level: Dictionary, driver_ability := 0.5, top_speed := 12.0, car_size: Dictionary = CarSetup.CARS.tc) -> void:
		line = racing_line
		skill = skill_level
		ability = clampf(driver_ability, 0.0, 1.0)
		rng.randomize()
		var grip: float = _level("grip")
		pace_cap = sqrt(LIMIT_G / grip)
		grip *= float(car_size.get("indoors", car_size.grip))
		size = car_size
		top = top_speed
		wheelbase = car_size.length
		big = wheelbase > 0.4
		snappy = wheelbase <= 0.2
		pedal = car_size.get("pedal", 1.0)
		feather = car_size.get("feather", false)
		var brake: float = minf(_level("brake"), car_size.get("brake", INF))
		line_noise = _level("line_noise")
		pace_noise = _level("pace_noise")
		mistake_rate = _level("mistake")
		mistake_size = _level("mistake_size")
		# Speed for every point: corner limit, then braking distance backwards.
		_plan_grip = CarPhysics.G * grip
		_plan_brake = brake
		speeds = _plan(line)
		_find_corners()

	var _plan_grip := 15.0
	var _plan_brake := 6.0

	func _plan(on_line: RacingLine, harder := 0.0) -> PackedFloat32Array:
		var brake := _plan_brake * (1.0 + 0.45 * harder)
		var grip := minf(_plan_grip * (1.0 + 0.12 * harder), maxf(_plan_grip, CarPhysics.G * LIMIT_G * float(size.get("indoors", size.grip))))
		var n := on_line.points.size()
		var out := PackedFloat32Array()
		out.resize(n)
		var capped := on_line.grip_cap.size() == n
		for i in n:
			var a := minf(grip, CarPhysics.G * on_line.grip_cap[i]) if capped else grip
			out[i] = minf(top, sqrt(a / maxf(on_line.curvature[i], 1e-3)))
		for lap in 2:
			for k in n:
				var i := n - 1 - k
				var j := (i + 1) % n
				var ds := on_line.points[i].distance_to(on_line.points[j])
				out[i] = minf(out[i], sqrt(out[j] * out[j] + 2.0 * brake * ds))
		return out

	## The speeds down one of the lanes (0: the - side, 1: the +).
	## harder: 0 as usual, 1 as hard as anyone dares.
	func _plan_lane(w: int, harder := 0.0) -> PackedFloat32Array:
		return _plan(lanes.lanes[w], harder)

	## Gives them a character, and other cars to race: craft is their Racecraft (make it
	## after this), racing_lanes the track's.
	func race(character, racing_lanes) -> void:
		who = character
		lanes = racing_lanes
		var steady: float = who.of("steady")
		line_noise = lerpf(0.105, 0.01, who.of("line"))
		pace_noise = lerpf(0.1, 0.012, steady)
		mistake_rate = 0.3 * pow(1.0 - steady, 1.25)
		mistake_size = lerpf(0.38, 0.06, steady)
		wait = lerpf(0.42, 0.1, (who.of("reactions") + who.of("starts")) * 0.5) + rng.randf_range(0.0, 0.08)
		_away = lerpf(0.82, 1.0, who.of("starts"))
		for w in 2:
			lane_speeds[w] = _plan_lane(w)
			lunge_speeds[w] = _plan_lane(w, lerpf(0.3, 1.0, who.of("aggression")))
		_new_lap()
		_find_apexes()

	## The corners to race over: every slow point, which way it goes and where it's turned into.
	func _find_apexes() -> void:
		corners.clear()
		var n := speeds.size()
		var w := roundi((2.0 if size.length > 0.4 else 1.2) * n / lanes.length)
		for i in n:
			var bend: float = lanes.bend[i]
			var slowest := speeds[i] < top * 0.93 and absf(bend) > 0.04
			for k in range(1, w + 1):
				if not slowest:
					break
				slowest = speeds[(i + k) % n] >= speeds[i] and speeds[(i - k + n) % n] > speeds[i]
			if not slowest:
				continue
			for k in range(-w, w + 1): # (the sharpest just there)
				var b: float = lanes.bend[(i + k + n) % n]
				if absf(b) > absf(bend):
					bend = b
			var turn := i
			while i - turn < 12 * w and lanes.bend[(turn - 1 + n) % n] * signf(bend) > absf(bend) * 0.55:
				turn -= 1
			corners.append({"turn": (turn + n) % n, "apex": i, "way": signf(bend)})

	## m/s² it gains flat out at u m/s (roughly).
	func pull_at(u: float) -> float:
		return 15.0 * maxf(0.0, 1.0 - u * 0.92 / top)

	## How much harder than usual it can press without falling off (speed).
	func reserve() -> float:
		return clampf(sqrt(LIMIT_G * 0.98 / (_plan_grip / CarPhysics.G / float(size.get("indoors", size.grip)))), 1.0, 1.12)

	## A new lap, a new mood: some laps go better than others.
	func _new_lap() -> void:
		if who != null:
			form = clampf(rng.randfn(0.0, lerpf(0.034, 0.004, who.of("steady"))), -0.08, 0.02)

	## How fast it would like to be going at a point of the line, with nobody about.
	func free_speed(i: int) -> float:
		return speeds[i]

	## The same for a car a share across of the way to a lane.
	func speed_across(i: int, share: float) -> float:
		return lerpf(speeds[i], lane_speeds[1 if share > 0.0 else 0][i], absf(share))

	func lunge_speed(i: int, to: float) -> float:
		return lunge_speeds[1 if to > 0.0 else 0][i]

	## Where it's aiming to be across the track, moving over smoothly.
	func _cross(dt: float) -> void:
		if lanes == null or index < 0:
			return
		var want: float = craft.q if craft != null else 0.0
		var r := maxf(0.25, lanes.reach[1 if (want if absf(want) > 0.05 else q) > 0.0 else 0][index])
		var most := clampf(0.2 * absf(car.forwardSpeed), 0.15, 1.8) * dt / r
		_q_going = move_toward(_q_going, want, most)
		q += (_q_going - q) * minf(1.0, dt / 0.1)

	## The speed to aim for at point i, for where it is across the track, and its bend there.
	func _speed_at(i: int) -> float:
		if q == 0.0 or lanes == null:
			return speeds[i]
		var lane: Array = lunge_speeds if craft != null and craft.doing == "pass" else lane_speeds
		return lerpf(speeds[i], lane[1 if q > 0.0 else 0][i], absf(q))

	## How fast its way across is changing (m a m) at point i.
	func _slant(i: int) -> float:
		var n := speeds.size()
		return (lanes.across((i + 2) % n, q) - lanes.across((i - 2 + n) % n, q)) / (4.0 * lanes.length / n)

	## The most it may do because of a car ahead, and how hard it's pressing on.
	func _held_to(v: float) -> float:
		return minf(minf(v * craft.pace, craft.cap) if craft != null else v, most)

	## Corners: where the plan starts to slow by a useful amount.
	func _find_corners() -> void:
		corner_starts.clear()
		var n := speeds.size()
		var i := 0
		while i < n:
			if speeds[(i + 1) % n] < speeds[i] - 1e-3 and speeds[i] >= speeds[(i - 1 + n) % n] - 1e-4:
				var lo := speeds[i]
				var k := i
				while speeds[(k + 1) % n] <= speeds[k % n] + 1e-4 and k < i + n:
					k += 1
					lo = minf(lo, speeds[k % n])
				if speeds[i] - lo > 0.5:
					corner_starts.append(i)
				i = maxi(k, i + 1)
			else:
				i += 1

	## A skill value for this driver: levels give [weakest, best] or one value.
	func _level(key: String) -> float:
		var v = skill.get(key, 0.0)
		if v is Array:
			return lerpf(float(v[0]), float(v[1]), ability)
		return float(v)

	## Rolls what this driver does at the corner just reached: a little
	## quicker or slower than the plan, and now and then a proper mistake
	## (too fast in, an apex missed, a lift on the way there).
	func _new_corner() -> void:
		# Ordinary variation stays within what the car can do; only a
		# mistake takes it past.
		corner_pace = minf(1.0 + form + rng.randfn(0.0, pace_noise), pace_cap)
		var chance := mistake_rate
		var size := mistake_size
		if craft != null and craft.pressed: # (someone on their tail: even the best crack now and then)
			var nerves: float = 1.0 - who.of("composure")
			chance *= 1.0 + nerves * 1.6
			if rng.randf() < 0.02 + nerves * 0.08:
				chance = 1.0
				size = maxf(size, 0.3)
		if rng.randf() < chance:
			size *= rng.randf_range(0.5, 1.0) if chance < 1.0 else rng.randf_range(0.75, 1.0)
			match rng.randi() % 3:
				0: # in too hot
					corner_pace += size
				1: # turns in early or late and misses the apex
					miss = size * (1.0 if rng.randf() < 0.5 else -1.0)
				_: # lifts: unsure of the braking point
					hesitate = 0.15 + size * 1.5
					corner_pace -= size * 0.5

	## Where it is on the line, the corner it has reached, and how far it's wandering.
	func _look(dt: float) -> void:
		var p := Vector2(car.x, car.y)
		var was := index
		index = line.nearest(p, index)
		var n := line.points.size()
		# Reached the next corner?
		if not corner_starts.is_empty():
			if was < 0:
				next_corner = 0
				while next_corner < corner_starts.size() and corner_starts[next_corner] < index:
					next_corner += 1
				next_corner %= corner_starts.size()
			else:
				var c := corner_starts[next_corner]
				if (index - c + n) % n < n / 4 and (was - c + n) % n >= n / 4:
					_new_corner()
					next_corner = (next_corner + 1) % corner_starts.size()
		# The slow wander off the line, and any missed apex fading away.
		if who != null: # (drifting, not twitching)
			_drift_for -= dt
			if _drift_for <= 0.0:
				_drift_for = rng.randf_range(0.6, 1.5)
				_drift_to = clampf(rng.randfn(0.0, line_noise * 1.3), -line_noise * 2.5, line_noise * 2.5)
			wander += (_drift_to - wander) * dt * 2.2
			var y: float = lanes.across(index, q)
			wander = clampf(wander, minf(0.0, -lanes.room[0][index] - 0.06 - y), maxf(0.0, lanes.room[1][index] + 0.06 - y))
			if (index - start_index + n) % n < n / 4 and (was - start_index + n) % n > n / 2:
				_new_lap()
			_cross(dt)
		else:
			wander += -wander / 0.8 * dt + line_noise * sqrt(2.0 / 0.8) * sqrt(dt) * rng.randfn(0.0, 1.0)
		miss = move_toward(miss, 0.0, dt * 0.25)
		line_offset = wander + miss

	## Throttle, brake and steering for this moment: [throttle, brake, steer].
	func control(dt: float) -> Array:
		if wait > 0.0: # (hasn't reacted to the start yet)
			wait -= dt
			return [0.0, 0.0, 0.0]
		_look(dt)
		var p := Vector2(car.x, car.y)
		var n := line.points.size()
		var u: float = car.forwardSpeed
		var pts := line.points
		# Where the line goes a moment ahead (the servo and the car take a
		# moment to respond), and how sharply it turns there (signed: + turns
		# towards increasing heading, as + steer does).
		var lead := clampi(int(absf(u) * 0.06 / 0.1), 1, 8)
		var i := (index + lead) % n
		var t_ahead := (pts[(i + 1) % n] - pts[(i - 1 + n) % n]).normalized()
		var bend := (pts[i] - pts[(i - 3 + n) % n]).cross(pts[(i + 3) % n] - pts[i])
		var k: float = line.curvature[i] * (1.0 if bend >= 0.0 else -1.0)
		# How far off the line the car is (+ to the side + steer turns
		# towards), and which way it's travelling compared with the line.
		var t_here := (pts[(index + 1) % n] - pts[(index - 1 + n) % n]).normalized()
		var off := (p - pts[index]).dot(Vector2(-t_here.y, t_here.x)) - line_offset
		var vel := Vector2(car.vx, car.vy)
		var course: float = atan2(vel.y, vel.x) if vel.length() > 0.5 else float(car.heading)
		var course_err := wrapf(course - atan2(t_ahead.y, t_ahead.x), -PI, PI)
		if q != 0.0: # (to one side of the line, on the way down a lane)
			var lane = lanes.lanes[1 if q > 0.0 else 0]
			k = lerpf(k, signed_bend(lane.points, i), absf(q))
			off -= lanes.across(index, q)
			course_err = wrapf(course_err - atan(_slant(i)), -PI, PI)
		# Steering: the line's bend, plus corrections for being off it and
		# travelling across it (gentler the faster the car goes).
		var au := absf(u)
		var feed := atan(wheelbase * k) / CarPhysics.MAX_STEER
		var g_off := STEER_OFF / (1.0 + au * 0.25) * (0.6 if big else 1.0)
		var g_course := STEER_COURSE / (1.0 + au * 0.15)
		var back := clampf(g_off * off, -g_course * STEER_REJOIN, g_course * STEER_REJOIN)
		var steer := clampf(STEER_FEED * feed - back - g_course * course_err, -1.0, 1.0)
		if snappy: # (its wheels go further than the rest's for the same stick)
			var held := clampf(SNAPPY_STEER * CarPhysics.MAX_STEER / maxf(0.02, car.steer_most), 0.45, 1.0)
			steer *= lerpf(held, 1.0, clampf(absf(course_err) - 0.5, 0.0, 1.0)) # (all of it, to turn round)
			if u > 1.0: # caught as its tail comes out
				var tail := wrapf(float(car.heading) - course, -PI, PI)
				steer = clampf(steer - signf(tail) * maxf(0.0, absf(tail) - SNAPPY_CATCH) * 4.0, -1.0, 1.0)
		# Speed: what the line allows a little ahead (time to react), at this
		# corner's pace.
		var v_target: float = _held_to(_speed_at((index + int(maxf(2.0, au * 0.8))) % n) * corner_pace)
		if hesitate > 0.0:
			hesitate -= dt
			v_target = minf(v_target, au * 0.97)
		var err := v_target - u
		var throttle := clampf(err * 0.9 + 0.15, 0.0, 1.0) if err > 0.0 else 0.0
		if feather and err <= 0.0 and err > -0.25: # (off the power altogether it slows a lot: enough to hold it)
			throttle = 0.05
		var brake := clampf(-err * 0.8, 0.0, 1.0) if err < -0.25 else 0.0
		if pedal < 1.0: # (its brakes can lock: gently, and gentler still while turning)
			var used: float = car.ay / (1.8 * CarPhysics.G)
			brake = minf(brake, pedal * sqrt(maxf(0.04, 1.0 - used * used)))
		if big: # (a lot of engine for two tyres: feed it in, and catch a slide before anything else)
			var used: float = absf(car.ay) / (1.45 * CarPhysics.G)
			var sliding := absf(wrapf(course - float(car.heading), -PI, PI)) if au > 2.0 else 0.0
			throttle = minf(throttle, clampf(1.15 - used * used - sliding * 3.0, 0.12, 1.0))
			brake = minf(brake, clampf(1.0 - used * 0.9 - sliding * 3.0, 0.1, 1.0))
		if snappy:
			var loose := absf(wrapf(course - float(car.heading), -PI, PI)) if au > 2.0 else 0.0
			throttle = minf(throttle, clampf(1.3 - loose * 4.0, 0.15, 1.0))
		return [throttle * _pull_away(dt), brake, steer]

	## A poor starter is slow off the mark.
	func _pull_away(dt: float) -> float:
		_away = minf(1.0, _away + dt * 0.12)
		return _away

	static func signed_bend(pts: PackedVector2Array, i: int) -> float:
		var m := pts.size()
		var a := pts[(i - 3 + m) % m]
		var b := pts[i]
		var c := pts[(i + 3) % m]
		return 2.0 * (b - a).cross(c - b) / maxf(1e-9, a.distance_to(b) * b.distance_to(c) * c.distance_to(a))

	## Back onto the line if the car has been stuck against something.
	func check_stuck(dt: float) -> bool:
		# On its side or roof the marshal (CarPhysics.update_tipped) deals with it.
		# Also when it has ended up well away from the line (off on the grass
		# of an outdoor track): a marshal puts it back.
		var lost := index >= 0 and Vector2(car.x, car.y).distance_to(line.points[index]) > LOST_DISTANCE
		if (absf(car.forwardSpeed) < 0.25 or lost) and car.upright >= CarPhysics.UPRIGHT_LIMIT:
			stuck += dt
		else:
			stuck = 0.0
		if stuck < 1.5:
			return false
		back_on_line()
		return true

	## A marshal puts the car on the line, facing along it.
	func back_on_line() -> void:
		stuck = 0.0
		var n := line.points.size()
		var i := (line.nearest(Vector2(car.x, car.y), index) + 4) % n
		if craft != null: # (not on top of anyone)
			for k in 40:
				if craft.clear_at(i):
					break
				i = (i + 2) % n
		var d := line.points[(i + 1) % n] - line.points[i]
		car = CarPhysics.create_state(line.points[i].x, line.points[i].y, atan2(d.y, d.x))
		index = i
		q = 0.0
		_q_going = 0.0

## godot --headless --path . --script res://tools/dust_test.gd
## The dust and clippings (scripts/car_dust.gd): thrown up on the grass, only
## a little dust from a slide on the tarmac, nothing from a car in the air or
## jumping (a reset, a replay skipping), held still while a replay is paused,
## and few enough to be cheap.
extends SceneTree
const CarDust = preload("res://scripts/car_dust.gd")
const OutdoorTrack = preload("res://scripts/outdoor_track.gd")
var fails := 0
var dust
var terrain
var field

func check(what: String, ok: bool) -> void:
	if not ok:
		fails += 1
	print("%s  %s" % ["ok  " if ok else "FAIL", what])


func clips() -> int:
	return dust._clips.size() / CarDust.CLIP_STRIDE


func puffs() -> int:
	return dust._puffs.size() / CarDust.PUFF_STRIDE


## A car at x, y (track frame) heading along +x, moved by `vel` (m/s, track
## frame) for `seconds` at 60 frames a second, `lift` m off the ground.
func drive(car: Node3D, x: float, y: float, vel: Vector2, seconds: float, lift := 0.0) -> void:
	var p := Vector2(x, y)
	for f in int(seconds * 60.0):
		car.position = Vector3(p.x, terrain.height_at(p.x, p.y) + lift, p.y)
		dust.update([car], 1.0 / 60.0)
		p += vel / 60.0


## A spot of open grass away from the track, and one in the middle of it.
func spots(map: Image) -> Array:
	var grass = null
	var track = null
	for j in range(0, map.get_height(), 7):
		for i in range(0, map.get_width(), 7):
			var x := (i + 0.5) * 0.1
			var y := (j + 0.5) * 0.1
			if grass == null and map.get_pixel(i, j).r8 > 60 and map.get_pixel(i + 20, j).r8 > 60 and field.at(x, y) < -0.5:
				grass = Vector2(x, y)
			if track == null and field.at(x, y) > 0.6 and field.at(x + 2.0, y) > 0.6:
				track = Vector2(x, y)
	return [grass, track]


func _init() -> void:
	var t = OutdoorTrack.open("res://tracks/tibshelf/track.json")
	terrain = t.terrain
	field = t.lane_field()
	dust = CarDust.new()
	root.add_child(dust)
	dust.setup("res://tracks/tibshelf", terrain, field)
	dust.set_level("high", false)
	var map: Image = load("res://assets/grass/tibshelf.png").get_image()
	map.convert(Image.FORMAT_RGB8)
	var at := spots(map)
	check("found grass and track to drive on", at[0] != null and at[1] != null)
	if at[0] == null or at[1] == null:
		quit(1)
		return
	var car := Node3D.new()
	root.add_child(car)

	# Across the grass at 5 m/s.
	drive(car, at[0].x, at[0].y, Vector2(5.0, 0.0), 1.0)
	check("grass: clippings (%d)" % clips(), clips() > 20)
	check("grass: dust (%d)" % puffs(), puffs() > 5)

	# Paused: everything stays where it is.
	var before: PackedFloat32Array = dust._clips.duplicate()
	for f in 30:
		dust.update([car], 0.0)
	check("paused: held still", dust._clips == before)

	# Everything settles and fades.
	dust.clear()
	check("cleared", clips() == 0 and puffs() == 0)

	# Straight down the track: nothing.
	drive(car, at[1].x, at[1].y, Vector2(6.0, 0.0), 0.3)
	check("tarmac, straight: nothing (%d, %d)" % [clips(), puffs()], clips() == 0 and puffs() == 0)
	# Sliding sideways: a little dust, no clippings.
	dust.clear()
	drive(car, at[1].x, at[1].y, Vector2(4.0, 2.5), 0.5)
	check("tarmac, sliding: dust (%d), no clippings" % puffs(), puffs() > 2 and clips() == 0)

	# In the air over the grass: nothing.
	dust.clear()
	drive(car, at[0].x, at[0].y, Vector2(5.0, 0.0), 0.5, 0.1)
	check("in the air: nothing", clips() == 0 and puffs() == 0)

	# Jumping 10 m a frame (a reset, a replay skipping): nothing.
	dust.clear()
	for f in 20:
		var x: float = at[0].x + (f % 2) * 10.0
		car.position = Vector3(x, terrain.height_at(x, at[0].y), at[0].y)
		dust.update([car], 1.0 / 60.0)
	check("jumps: nothing", clips() == 0 and puffs() == 0)

	# Six cars on the grass for a while: never more than the level allows,
	# and how long a frame takes.
	dust.clear()
	dust.set_level("ultra", false)
	var cars := []
	for k in 6:
		var c := Node3D.new()
		root.add_child(c)
		cars.append(c)
	var most := 0
	var took := 0
	var frames := 0
	for f in 180:
		for k in 6:
			var x: float = at[0].x + f * 6.0 / 60.0
			var y: float = at[0].y + k * 0.3
			cars[k].position = Vector3(x, terrain.height_at(x, y), y)
		var t0 := Time.get_ticks_usec()
		dust.update(cars, 1.0 / 60.0)
		if f >= 60:
			took += Time.get_ticks_usec() - t0
			frames += 1
		most = maxi(most, clips() + puffs())
	var l: Array = CarDust.LEVELS.ultra
	check("six cars: at most %d (%d)" % [l[0] + l[1], most], most <= l[0] + l[1] and most > l[0] / 2)
	print("      a frame with six cars on the grass: %.3f ms" % (took / 1000.0 / frames))
	check("six cars: under 1 ms a frame", took / 1000.0 / frames < 1.0)

	# VR is a step lighter.
	dust.set_level("high", true)
	check("VR at High has Medium's limit", dust._max_clips == CarDust.LEVELS.medium[0] and clips() <= dust._max_clips)

	print("dust_test: %d fails" % fails)
	quit(1 if fails > 0 else 0)

## Thick grass (St Anne's Park's, left of the rostrum: Joe): a car with one side's
## wheels in it is drawn in, a driver who steers away gets out, and ordinary
## grass and every other track are as they were.
##   godot --headless --path . --script res://tools/thick_grass_test.gd [-- table]
extends SceneTree

const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const OutdoorTrack = preload("res://scripts/outdoor_track.gd")
const TrackColliders = preload("res://scripts/track_colliders.gd")

const DT := 1.0 / 500.0
const CELL := 0.05
const WIDE := 400 # cells: 20 m of tarmac with the grass's edge along the middle
const LONG := 1200

var failures := 0


func _init() -> void:
	_run.call_deferred()


func check(what: String, ok: bool, got = "") -> void:
	print("%s  %s   %s" % ["ok  " if ok else "FAIL", what, got])
	if not ok:
		failures += 1


## Tarmac for y under 10 m, `code` beyond it.
func _ground(code: int):
	var t = OutdoorTrack.Terrain.new()
	t.cell = CELL
	t.nx = LONG
	t.ny = WIDE
	t.kerb_bumps = false
	t.height.resize(LONG * WIDE)
	t.surface.resize(LONG * WIDE)
	t.surface.fill(1)
	for j in range(WIDE / 2, WIDE):
		for i in LONG:
			t.surface[j * LONG + i] = code
	t.thick = code == OutdoorTrack.THICK
	var c = TrackColliders.new([], [])
	c.terrain = t
	return c


## A car along the edge at v m/s, its right wheels' middles `deep` m past it, steered by
## `steer` (0 for a tenth of a second first, as a driver takes to notice). Returns
## [how far towards the grass after 0.4 s (m), after 0.8 s, how far it's turned (deg), speed lost].
func _along(ground, cls: String, v: float, deep: float, steer: float, throttle := 0.35, side := 1.0, pull := 100.0) -> Array:
	var s: CarSetup.Derived = CarSetup.derive(CarSetup.baseline(cls), {} if pull == 100.0 else {CarPhysics.feel_of(cls): {"grass_pull": pull}})
	var half: float = s.of(CarPhysics.SPEED_CLASSES[cls].get("car", "tc")).tf / 2.0
	var car = CarPhysics.create_state(5.0, 9.975 - half + deep if side > 0.0 else 9.975 - half + deep, 0.0 if side > 0.0 else PI)
	if side < 0.0:
		car.x = 50.0
	car.vx = v * side
	var y0: float = car.y
	var at := []
	for k in 400:
		CarPhysics.step_car(car, throttle, 0.0, 0.0 if k < 100 else steer, cls, DT, ground, s)
		if k == 199 or k == 399:
			at.append(car.y - y0)
	return at + [rad_to_deg(wrapf(car.heading - (0.0 if side > 0.0 else PI), -PI, PI)), v - Vector2(car.vx, car.vy).length()]


func _run() -> void:
	var thick = _ground(OutdoorTrack.THICK)
	var plain = _ground(0)
	if OS.get_cmdline_user_args().has("table"):
		for cls in ["beginner", "club", "pro", "modified", "frontie", "mtc", "f1", "classic", "tc5", "hatch5", "tour5"]:
			for v in [4.0, 8.0, 12.0]:
				var out := "%-9s %4.0f m/s " % [cls, v]
				for steer in [0.0, -0.25, -0.5, -1.0]:
					var r := _along(thick, cls, v, 0.02, steer)
					out += " | steer %5.2f: %5.2f %5.2f m %4.0f deg -%.1f" % [steer, r[0], r[1], r[2], r[3]]
				print(out)
			print("%-9s plain grass, hands off: %s" % [cls, _along(plain, cls, 8.0, 0.02, 0.0)])
		quit()
		return
	for cls in ["club", "pro", "modified", "frontie", "mtc", "f1", "classic", "tc5", "hatch5", "tour5"]:
		var off := _along(thick, cls, 8.0, 0.02, 0.0)
		var was := _along(plain, cls, 8.0, 0.02, 0.0)
		check("%s: hands off, it's drawn in" % cls, off[1] > 0.25 and off[1] > was[1] + 0.2, off)
		var away := _along(thick, cls, 8.0, 0.02, -0.6)
		check("%s: steered away, it gets out" % cls, away[1] < 0.0, away)
		var left := _along(thick, cls, 8.0, 0.02, 0.0, 0.35, -1.0)
		check("%s: the same on its left side" % cls, absf(left[1] - off[1]) < 0.05, left)
		var none := _along(thick, cls, 8.0, 0.02, 0.0, 0.35, 1.0, 0.0)
		check("%s: the slider at nothing is ordinary grass" % cls, is_equal_approx(none[1], was[1]), none)
		var clear := _along(thick, cls, 8.0, -0.08, 0.0)
		check("%s: beside it, nothing" % cls, absf(clear[1]) < 0.01, clear)
	print("%d failure%s" % [failures, "" if failures == 1 else "s"])
	quit(1 if failures > 0 else 0)

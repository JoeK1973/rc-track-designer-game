## The racing line indoors: it uses the whole lane to open up the corners, keeps clear of the
## barriers, and its colours suit the car and how it's set up.
##   godot --headless --xr-mode off --path . --script res://tools/racing_line_test.gd
extends SceneTree

const Ai = preload("res://scripts/ai_driver.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const LaneLine = preload("res://scripts/lane_line.gd")
const OutdoorDriver = preload("res://scripts/outdoor_driver.gd")
const RacingLineView = preload("res://scripts/racing_line_view.gd")
const TrackGeometry = preload("res://scripts/track_geometry.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")

var failed := 0


func _init() -> void:
	_go.call_deferred() # (the class tables aren't ready any sooner)


func _go() -> void:
	var track = TrackLoader.load_file("res://tracks/sample.json")[0]
	var b := TrackGeometry.build_track(track.pieces, track.trackLength, track.trackWidth, track.directionArrow,
		track.get("hallMargins"), track.rostrum, track.get("startLine"), track.get("gridPositions"), track.get("pitTables", []), str(track.get("hall", "")))
	var field := LaneLine.new()
	field.build(b.edges(), b.circles, track.trackLength, track.trackWidth)
	_shape(field, b)
	_colours(field, b)
	print("All passed" if failed == 0 else "%d FAILED" % failed)
	quit(0 if failed == 0 else 1)


func _shape(field: LaneLine, b) -> void:
	var around := Ai.RacingLine.new()
	var line := Ai.RacingLine.new()
	_check("there's a way round", around.build(field, b, true) and line.build(field, b))
	var closest := INF
	var nearer := 0 # points of it that use more of the lane than the plain way round
	for p in line.points:
		var room: float = field.at(p.x, p.y)
		closest = minf(closest, room)
		if room < 0.35:
			nearer += 1
	_check("it keeps clear of the barriers (%.2f m)" % closest, closest > 0.2)
	_check("it goes out to the barriers and in to the corners (%d of %d points)" % [nearer, line.points.size()],
		nearer > line.points.size() * 0.15)
	var car := _car("club", CarSetup.baseline("club"))
	var plain := _lap(around, car)
	var quick := _lap(line, car)
	_check("it's a lot quicker than the plain way round (%.2f s, %.2f s)" % [plain, quick], quick < plain * 0.88)


func _colours(field: LaneLine, b) -> void:
	var line := Ai.RacingLine.new()
	line.build(field, b)
	var novice := _shares(line, _car("club", CarSetup.baseline("club")))
	var lmgt3 := _shares(line, _car("lmgt3", CarSetup.baseline("lmgt3")))
	print("  Novice %s, LMGT3 %s" % [novice, lmgt3])
	_check("a touring car brakes hard somewhere, and lightly somewhere", novice.hardest > 0.9 and novice.lightest < 0.4)
	_check("an LMGT3 slows mostly by lifting off", lmgt3.coast > lmgt3.brake)
	_check("and brakes for less of the lap than a touring car", lmgt3.brake < novice.brake)
	var weak := CarSetup.baseline("club")
	weak.brakeStrength = float(weak.brakeStrength) * 0.6
	_check("weaker brakes: it brakes for longer", _shares(line, _car("club", weak)).brake > novice.brake)
	var dragging := CarSetup.baseline("club")
	dragging.dragBrake = 40.0
	_check("with drag brake set: some of it's done by lifting off", _shares(line, _car("club", dragging)).coast > novice.coast)
	for what: float in [0.05, 0.5, 1.0]:
		_check("brake %.2f isn't the colour of anything else" % what,
			not RacingLineView.colour_of(what) in [RacingLineView.COAST_COLOUR, RacingLineView.POWER_COLOUR])


func _car(cls: String, setup: Dictionary) -> OutdoorDriver.Car:
	return OutdoorDriver.car_for(CarSetup.derive(setup), cls, true)


func _lap(line: Ai.RacingLine, car: OutdoorDriver.Car) -> float:
	var on := OutdoorDriver.Ground.new(line.points, null)
	return OutdoorDriver.time_of(on, OutdoorDriver.plan(on, car, RacingLineView.GRIP_SHARE))


## How much of the line is for each, and the hardest and lightest of its braking.
func _shares(line: Ai.RacingLine, car: OutdoorDriver.Car) -> Dictionary:
	var out := {"power": 0.0, "coast": 0.0, "brake": 0.0, "hardest": 0.0, "lightest": 1.0}
	var what := RacingLineView.to_do(car, OutdoorDriver.Ground.new(line.points, null))
	for w in what:
		out["power" if w == RacingLineView.POWER else "coast" if w == RacingLineView.COAST else "brake"] += 1.0 / what.size()
		if w > 0.0:
			out.hardest = maxf(out.hardest, w)
			out.lightest = minf(out.lightest, w)
	return out


func _check(what: String, ok: bool) -> void:
	print("%s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failed += 1

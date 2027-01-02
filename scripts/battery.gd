## An electric car's battery: its voltage as it's driven, and what's been used. With Battery usage on, its volts
## are what the motor has: share() is how they compare with what the class's own pack has half way through a race,
## which is what its speeds are for (CarPhysics.SPEED_CLASSES). So a race averages out as it is without it: a car starts a
## little stronger and ends a little weaker (Joe's and Jon's, 31 Dec 2026).
extends RefCounted

## The packs: shorties for every two cell car, and the 1S pan car size, all one shape (Jon's, 31 Dec 2026). mah: what a class
## comes with; ir: its internal resistance (IRS). The sizes that can be fitted, with what they weigh (g) and how thick they are (mm), are in even steps, as an
## average of the makes most used in the UK (Jon's: Gens Ace, Cayote, Intellect, Team EAM and Exalt, and ABM), from the makers'
## figures and the packs people have weighed for RC Discharger's leaderboard.
const SHORTIES := {4000.0: [145.0, 18.0], 4400.0: [160.0, 18.5], 4800.0: [172.0, 20.0], 5200.0: [195.0, 21.0], 5600.0: [222.0, 25.0], 6000.0: [225.0, 25.0], 6400.0: [228.0, 25.0]}
const PANS := {7600.0: [145.0, 18.5], 8000.0: [148.0, 18.5], 8400.0: [158.0, 18.5], 8800.0: [162.0, 18.5], 9200.0: [169.0, 18.5]}
## A car's made up to its class's weight, which is what it weighs on its own pack, with ballast on the chassis: so a lighter
## pack doesn't make it lighter, but it has its weight lower down (Jon's, 31 Dec 2026).
const FLOOR := 7.0 # mm: how high the top of the chassis is, that they sit on
const BALLAST := 1.0 # mm above that: the middle of the lead
const SHORTY := {"cells": 2, "ir": 1.6, "mah": 6000.0, "sizes": SHORTIES}
const PAN := {"cells": 1, "ir": 1.3, "mah": 8000.0, "sizes": PANS}
const LOW_SHORTY := {"cells": 2, "ir": 1.6, "mah": 4400.0, "sizes": SHORTIES}
## A cell's internal resistance (milliohms), as a charger reads it. Makers say 0.9 to 1.3; on the leaderboard the best are 0.8 to 1.2,
## the middling 1.4 (1S) and 1.7 (2S), and the worst 4.
const IRS := [0.8, 1.0, 1.3, 1.6, 2.0, 2.5, 3.0, 4.0, 5.0]
## Held under load it sags by twice that and a bit: fitted to 71 of the leaderboard's packs, all run at 35 A, whose volts after four
## minutes this gives to about 0.02 a cell (tools/battery_test.gd has some).
const UNDER_LOAD := [2.0, 0.2]
## The car's own leads, plugs and speed controller, which are on top of what the leaderboard measures (an estimate).
const LEADS := 0.003 # ohms
const PEAK := 2.0 # what it takes off the line, against flat_out: that's what drags its volts down
## Nearly flat it "dumps": what's left of its volts (CELL) goes, each cell resists more, and then the speed controller cuts it back.
const DUMPS := 0.1 # of a full one
const DUMP_IR := 3.0 # times what it resists, by the end
const CUT := 0.03
const LIMP := 0.4
const EMPTY := 3.1 # volts a cell: as low as they should go
## flat_out: what the motor takes flat out from a
## standstill (A), falling to half that at the most speed it could do. They come out at what Jon's cars use racing (31 Dec
## 2026: LMGT3 700 mAh in 4 minutes; LMP12 and GT12 2500 to 3500 and Evo 1800 to 2500 in 8; touring cars 1800 to 2500 in
## 5), with the throttle used as he uses it: in his own laps of Crewe an LMGT3 is flat out nearly all the way round, an
## LMP12 or a GT12 about two thirds of it. The rest are worked out from their motors. (The computer's drivers are far
## gentler: don't set them by those.)
## race: mAh in a race. Those without it (the formula cars) only have the display: their motors aren't these ones.
const PACKS := {
	"beginner": {"pack": SHORTY, "flat_out": 19.0, "race": 900.0},
	"club": {"pack": SHORTY, "flat_out": 35.0, "race": 1670.0},
	"pro": {"pack": SHORTY, "flat_out": 53.0, "race": 2180.0},
	"modified": {"pack": SHORTY, "flat_out": 100.0, "race": 2500.0},
	"frontie": {"pack": SHORTY, "flat_out": 47.0, "race": 1900.0},
	"mtc": {"pack": SHORTY, "flat_out": 28.0, "race": 1300.0},
	"f1": {"pack": SHORTY, "flat_out": 30.0},
	"classic": {"pack": SHORTY, "flat_out": 27.0}, # (a guess: nobody's measured a brushed one)
	"lmp12": {"pack": PAN, "flat_out": 46.0, "race": 3000.0},
	"gt12": {"pack": PAN, "flat_out": 46.0, "race": 3000.0},
	"gt12evo": {"pack": PAN, "flat_out": 27.0, "race": 2200.0},
	"lmgt3": {"pack": LOW_SHORTY, "flat_out": 14.0, "race": 700.0},
	"mini": {"pack": LOW_SHORTY, "flat_out": 14.0, "race": 700.0},
	"miniclub": {"pack": LOW_SHORTY, "flat_out": 11.5, "race": 570.0},
}
## A LiPo cell's volts at rest, by how much is left in it.
const CELL := [[0.0, 3.3], [0.05, 3.61], [0.1, 3.69], [0.2, 3.73], [0.3, 3.77], [0.4, 3.8], [0.5, 3.84], [0.6, 3.87],
	[0.7, 3.93], [0.8, 4.02], [0.9, 4.11], [0.95, 4.15], [1.0, 4.2]]
const IDLE := 0.3 # A, the speed controller, receiver and servo
const SMOOTH := 0.3 # s: the volts shown don't jump about faster than can be read
const LOW := 0.1 # of a full one: time to stop

var speed_class := ""
var used := 0.0 # mAh
var volts := 8.4

var _pack: Dictionary
var _its: Dictionary


static func has(cls: String) -> bool:
	return PACKS.has(cls)


## Whether its volts change how the car goes, and what pack it has is on the setup sheet.
static func fades(cls: String) -> bool:
	return PACKS.has(cls) and PACKS[cls].has("race")


## A setup's pack, as that class can have it: [mAh, milliohms a cell].
static func fitted(cls: String, mah, ir) -> Array:
	if not fades(cls):
		return [0.0, 0.0]
	return [_nearest(mah, PACKS[cls].pack.sizes.keys(), PACKS[cls].pack.mah), _nearest(ir, IRS, PACKS[cls].pack.ir)]


static func _nearest(v, of: Array, usual: float) -> float:
	if not (v is float or v is int) or not is_finite(float(v)) or float(v) <= 0.0:
		return usual
	var best: float = of[0]
	for o: float in of:
		if absf(o - float(v)) < absf(best - float(v)):
			best = o
	return best


## What its pack does to a car of that weight (kg) whose centre of mass is that high (m), against the one its class comes
## with: [how much heavier it is (kg), how much higher that is (m)].
static func carried(cls: String, mah: float, weight: float, height: float) -> Array:
	if not fades(cls):
		return [0.0, 0.0]
	var pack: Dictionary = PACKS[cls].pack
	var its: Array = pack.sizes[fitted(cls, mah, 0.0)[0]]
	var usual: Array = pack.sizes[pack.mah]
	var lead := maxf(0.0, usual[0] - its[0])
	var more: float = its[0] + lead - usual[0]
	var moved: float = its[0] * (FLOOR + its[1] / 2.0) + lead * (FLOOR + BALLAST) - usual[0] * (FLOOR + usual[1] / 2.0)
	return [more / 1000.0, (weight * height + moved / 1e6) / (weight + more / 1000.0) - height]


var mah := 0.0
var ir := 0.0
var _usual := 0.0 # volts at rest, half way through a race on the class's own pack


## size, resists: the pack's (0: the class's own, new).
func _init(cls: String, size := 0.0, resists := 0.0) -> void:
	speed_class = cls
	_its = PACKS[cls]
	_pack = _its.pack
	var fit := fitted(cls, size, resists)
	mah = fit[0] if fit[0] > 0.0 else float(_pack.mah)
	ir = fit[1] if fit[1] > 0.0 else float(_pack.ir)
	if fades(cls):
		_usual = _cells_at(1.0 - float(_its.race) / 2.0 / float(_pack.mah))
	volts = resting()


## What a cell of that internal resistance comes to under load (ohms).
static func loaded(cell: float) -> float:
	return (cell * UNDER_LOAD[0] + UNDER_LOAD[1]) / 1000.0


## Ohms, all told.
func _ohms(cell: float, left: float) -> float:
	return int(_pack.cells) * loaded(cell) * lerpf(DUMP_IR, 1.0, clampf(left / DUMPS, 0.0, 1.0)) + LEADS


## What it's dragged down by (A): most off the line.
func _load(throttle: float, turning: float) -> float:
	return IDLE + float(_its.flat_out) * throttle * lerpf(PEAK, 0.5, clampf(turning, 0.0, 1.0))


## Its volts against the class's own pack's, doing the same, half way through a race: what the motor's pull and its top speed go by.
func share(throttle: float, turning: float) -> float:
	if _usual == 0.0:
		return 1.0
	var takes := _load(throttle, turning)
	var now := maxf(EMPTY * int(_pack.cells) * 0.8, resting() - takes * _ohms(ir, part()))
	return now / (_usual - takes * _ohms(_pack.ir, 1.0)) * lerpf(LIMP, 1.0, clampf(part() / CUT, 0.0, 1.0))


## What the motor takes (A). turning: its speed, against the most it could do.
func amps(throttle: float, turning: float) -> float:
	return IDLE + float(_its.flat_out) * throttle * (1.0 - 0.5 * clampf(turning, 0.0, 1.0))


func use(throttle: float, turning: float, dt: float) -> void:
	var now := amps(throttle, turning)
	used = minf(mah, used + now * dt / 3.6)
	volts += (maxf(EMPTY * int(_pack.cells), resting() - _load(throttle, turning) * _ohms(ir, part())) - volts) * (1.0 - exp(-dt / SMOOTH))


func part() -> float:
	return 1.0 - used / mah


## Its volts with nothing taken from it.
func resting() -> float:
	return _cells_at(part())


func _cells_at(left: float) -> float:
	return int(_pack.cells) * cell_at(left)


static func cell_at(left: float) -> float:
	for i in range(1, CELL.size()):
		if left <= CELL[i][0]:
			return lerpf(CELL[i - 1][1], CELL[i][1], (left - CELL[i - 1][0]) / (CELL[i][0] - CELL[i - 1][0]))
	return 4.2


## For the display (race_hud.gd).
func state() -> Dictionary:
	return {"volts": volts, "used": used, "part": part(), "low": part() <= LOW}

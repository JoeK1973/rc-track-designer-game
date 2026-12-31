## An electric car's battery: its voltage as it's driven, and what's been used. With Battery usage on, its volts
## are what the motor has: share() is how they compare with what the class's own pack has half way through a race,
## which is what its speeds are for (CarPhysics.SPEED_CLASSES). So a race averages out as it is without it: a car starts a
## little stronger and ends a little weaker (Joe's and Jon's, 31 Dec 2026).
extends RefCounted

## The packs (ABM's, from their makers' figures: Jon's, 31 Dec 2026). cells; mah: what a class comes with; sizes: what can be
## fitted, and its grams. ABM give the 4400 LCG, 4800 LCG, 6000, 8000 and 8800. The rest are worked out from those.
const SHORTY := {"cells": 2, "mah": 6000.0, "sizes": {4400.0: 154.0, 4800.0: 180.0, 5600.0: 210.0, 6000.0: 225.0, 8000.0: 300.0, 10000.0: 375.0}}
const PAN := {"cells": 1, "mah": 8000.0, "sizes": {6000.0: 109.0, 8000.0: 145.0, 8800.0: 154.0, 10000.0: 178.0}}
const LOW_SHORTY := {"cells": 2, "mah": 4400.0, "sizes": {4400.0: 154.0, 4800.0: 180.0, 6000.0: 225.0}}
## What each cell resists (milliohms): all of those say 0.9 to 1.3 new, and it climbs with age. The leads and plugs are 3 more (an estimate).
const NEW_IR := 1.1
const IRS := [0.9, 1.1, 1.3, 2.0, 3.0, 5.0, 7.0, 10.0]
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
	[0.7, 3.95], [0.8, 4.02], [0.9, 4.11], [0.95, 4.15], [1.0, 4.2]]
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
	return [_nearest(mah, PACKS[cls].pack.sizes.keys(), PACKS[cls].pack.mah), _nearest(ir, IRS, NEW_IR)]


static func _nearest(v, of: Array, usual: float) -> float:
	if not (v is float or v is int) or not is_finite(float(v)) or float(v) <= 0.0:
		return usual
	var best: float = of[0]
	for o: float in of:
		if absf(o - float(v)) < absf(best - float(v)):
			best = o
	return best


## How much heavier a car is for a bigger pack (kg). A smaller one saves nothing: it's made up to its class's weight.
static func extra(cls: String, mah: float) -> float:
	if not fades(cls):
		return 0.0
	var pack: Dictionary = PACKS[cls].pack
	return maxf(0.0, pack.sizes[fitted(cls, mah, 0.0)[0]] - pack.sizes[pack.mah]) / 1000.0


var mah := 0.0
var ir := NEW_IR
var _usual := 0.0 # volts at rest, half way through a race on the class's own pack


## size, resists: the pack's (0: the class's own, new).
func _init(cls: String, size := 0.0, resists := 0.0) -> void:
	speed_class = cls
	_its = PACKS[cls]
	_pack = _its.pack
	var fit := fitted(cls, size, resists)
	mah = fit[0] if fit[0] > 0.0 else float(_pack.mah)
	ir = fit[1] if fit[1] > 0.0 else NEW_IR
	if fades(cls):
		_usual = _cells_at(1.0 - float(_its.race) / 2.0 / float(_pack.mah))
	volts = resting()


## Ohms, all told.
func _ohms(cell: float, left: float) -> float:
	return int(_pack.cells) * cell / 1000.0 * lerpf(DUMP_IR, 1.0, clampf(left / DUMPS, 0.0, 1.0)) + LEADS


## What it's dragged down by (A): most off the line.
func _load(throttle: float, turning: float) -> float:
	return IDLE + float(_its.flat_out) * throttle * lerpf(PEAK, 0.5, clampf(turning, 0.0, 1.0))


## Its volts against the class's own pack's, doing the same, half way through a race: what the motor's pull and its top speed go by.
func share(throttle: float, turning: float) -> float:
	if _usual == 0.0:
		return 1.0
	var takes := _load(throttle, turning)
	var now := maxf(EMPTY * int(_pack.cells) * 0.8, resting() - takes * _ohms(ir, part()))
	return now / (_usual - takes * _ohms(NEW_IR, 1.0)) * lerpf(LIMP, 1.0, clampf(part() / CUT, 0.0, 1.0))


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
	for i in range(1, CELL.size()):
		if left <= CELL[i][0]:
			return int(_pack.cells) * lerpf(CELL[i - 1][1], CELL[i][1], (left - CELL[i - 1][0]) / (CELL[i][0] - CELL[i - 1][0]))
	return int(_pack.cells) * 4.2


## For the display (race_hud.gd).
func state() -> Dictionary:
	return {"volts": volts, "used": used, "part": part(), "low": part() <= LOW}

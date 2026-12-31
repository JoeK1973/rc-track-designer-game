## An electric car's battery, for the display: its voltage as it's driven, and what's been
## used. It's only shown: it doesn't slow the car, whose class has the volts a battery
## averages over a race (CarPhysics.SPEED_CLASSES).
extends RefCounted

## The packs (Jon's, from their makers' figures, 31 Dec 2026). mah: what it holds; ohms: 1.1 milliohms a cell, and 3 more
## for the leads and plugs (an estimate). Their weights are in the cars' already.
const SHORTY := {"cells": 2, "mah": 6000.0, "ohms": 0.0052}
const PAN := {"cells": 1, "mah": 8000.0, "ohms": 0.0041}
const LOW_SHORTY := {"cells": 2, "mah": 4400.0, "ohms": 0.0052}
const EMPTY := 3.1 # volts a cell: as low as they should go
## flat_out: what the motor takes flat out from a
## standstill (A), falling to half that at the most speed it could do. They come out at what Jon's cars use racing (31 Dec
## 2026: LMGT3 700 mAh in 4 minutes; LMP12 and GT12 2500 to 3500 and Evo 1800 to 2500 in 8; touring cars 1800 to 2500 in
## 5), with the throttle used as he uses it: in his own laps of Crewe an LMGT3 is flat out nearly all the way round, an
## LMP12 or a GT12 about two thirds of it. The rest are worked out from their motors. (The computer's drivers are far
## gentler: don't set them by those.)
const PACKS := {
	"beginner": {"pack": SHORTY, "flat_out": 19.0},
	"club": {"pack": SHORTY, "flat_out": 35.0},
	"pro": {"pack": SHORTY, "flat_out": 53.0},
	"modified": {"pack": SHORTY, "flat_out": 100.0},
	"frontie": {"pack": SHORTY, "flat_out": 47.0},
	"mtc": {"pack": SHORTY, "flat_out": 28.0},
	"f1": {"pack": SHORTY, "flat_out": 30.0},
	"classic": {"pack": SHORTY, "flat_out": 27.0}, # (a guess: nobody's measured a brushed one)
	"lmp12": {"pack": PAN, "flat_out": 46.0},
	"gt12": {"pack": PAN, "flat_out": 46.0},
	"gt12evo": {"pack": PAN, "flat_out": 27.0},
	"lmgt3": {"pack": LOW_SHORTY, "flat_out": 14.0},
	"mini": {"pack": LOW_SHORTY, "flat_out": 14.0},
	"miniclub": {"pack": LOW_SHORTY, "flat_out": 11.5},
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


func _init(cls: String) -> void:
	speed_class = cls
	_its = PACKS[cls]
	_pack = _its.pack
	volts = resting()


## What the motor takes (A). turning: its speed, against the most it could do.
func amps(throttle: float, turning: float) -> float:
	return IDLE + float(_its.flat_out) * throttle * (1.0 - 0.5 * clampf(turning, 0.0, 1.0))


func use(throttle: float, turning: float, dt: float) -> void:
	var now := amps(throttle, turning)
	used = minf(float(_pack.mah), used + now * dt / 3.6)
	volts += (maxf(EMPTY * int(_pack.cells), resting() - now * float(_pack.ohms)) - volts) * (1.0 - exp(-dt / SMOOTH))


func part() -> float:
	return 1.0 - used / float(_pack.mah)


## Its volts with nothing taken from it.
func resting() -> float:
	var left := part()
	for i in range(1, CELL.size()):
		if left <= CELL[i][0]:
			return int(_pack.cells) * lerpf(CELL[i - 1][1], CELL[i][1], (left - CELL[i - 1][0]) / (CELL[i][0] - CELL[i - 1][0]))
	return int(_pack.cells) * 4.2


## For the display (race_hud.gd).
func state() -> Dictionary:
	return {"volts": volts, "used": used, "part": part(), "low": part() <= LOW}

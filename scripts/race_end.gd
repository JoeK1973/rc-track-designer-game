## How a race ends (the website: lib/raceEnd.ts). When the winner has done the
## laps the flag's out: everyone else finishes the next time they cross the
## line, however many laps they've done, and the result is laps, then time. A
## race over minutes is the same once the time is up. The race is over when the
## last driver has finished, or has run out of time to.
extends RefCounted

## Seconds the others have after the flag (a timed race: after the time is up).
const WINDOW := 45.0


## Does the lap just done (cross: the race time at its end) end this driver's
## race? flag: the winner's time, or below 0 while nobody's finished.
static func finishes(laps: int, cross: float, total: int, flag: float) -> bool:
	return laps >= total or (flag >= 0.0 and cross > flag)


## What to sort cars by, highest first, while some are still racing: laps and
## the way round this one. A finished car is at the line, the first there ahead.
static func place(laps: int, cross: float, finished: bool, progress: float) -> float:
	return laps + 1.0e-3 * (1.0 - cross / 1.0e6) if finished else progress


## The note under the race clock once the flag's out. to_come: cars still
## racing, left: seconds they have.
static func note(finished: bool, to_come: int, left: float) -> String:
	var s := maxi(0, ceili(left))
	var clock := "%d:%02d" % [s / 60, s % 60]
	if not finished:
		return "Finish this lap · " + clock
	return "Finished · %d to come · %s" % [to_come, clock] if to_come > 0 else "Finished"

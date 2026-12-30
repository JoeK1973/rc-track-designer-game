## Sector times: the lap in three equal parts, as Formula 1 times them (LapGates says when the
## car's reached the end of each). They're coloured by how they compare:
##   purple  your quickest through that sector this session
##   green   quicker than your best lap was there, though you've been quicker still on another lap
##   yellow  no quicker
## The ideal lap is your three best sectors added up. Only laps that count go towards that, or
## are compared with. As with the best lap, a new session starts them all again.
extends RefCounted

const COUNT := 3
const SPLIT_SHOWN := 2.2 # s a split stays up under the clock
const COLOURS := {"purple": Color(0.76, 0.45, 1.0), "green": Color(0.27, 0.86, 0.42), "yellow": Color(1.0, 0.82, 0.2)}

var best := [null, null, null] # your quickest in each
var best_lap := [] # your best lap's
var best_time := INF
## What's on show for each: null, or {time, gap (to your best lap's, or null), kind (a colour)}.
var shown := [null, null, null]
var done := 0 # how many of this lap's are over
## How far you were up (-) or down on your best lap at the last line crossed: null, or {sector
## (1 to 3), gap, kind, at (the clock then)}.
var split = null

var _times := [null, null, null] # this lap's
var _from = 0.0 # when the sector the car's in began, in the lap (null: not seen)
var _whole := true
var _began := -INF


## A new session: nothing to compare with.
func forget() -> void:
	best = [null, null, null]
	best_lap = []
	best_time = INF
	shown = [null, null, null]
	begin(-INF)


## A lap starts, the clock at now. Not whole: from a grid past the line, so sector 1 isn't all there.
func begin(now: float, whole := true) -> void:
	_times = [null, null, null]
	_from = 0.0 if whole else null
	_whole = whole
	_began = now
	done = 0
	if not is_finite(now):
		split = null


## Timing starts part way round a lap, with this many sectors behind it.
func join(sectors: int) -> void:
	done = sectors
	_from = null


## The end of the next sector, this far into the lap (s).
func reached(elapsed: float, now: float) -> void:
	if done >= COUNT:
		return
	var time = elapsed - _from if _from != null else null
	var k := done
	_from = elapsed
	_times[k] = time
	done += 1
	if k == 0:
		shown = [null, null, null]
	split = null
	if time == null:
		shown[k] = null
		return
	var was = null if best_lap.is_empty() else best_lap[k]
	var kind := "yellow"
	if best[k] == null or time < best[k]:
		kind = "purple"
	elif was != null and time < was:
		kind = "green"
	shown[k] = {"time": time, "gap": time - was if was != null else null, "kind": kind}
	if _whole and not best_lap.is_empty():
		var then := 0.0
		for i in done:
			then += best_lap[i]
		split = {"sector": done, "gap": elapsed - then, "kind": kind, "at": now}


## The lap's over: its sector times (null for any that weren't timed). Not all_round: it was cut,
## so the last sector wasn't finished.
func finish(elapsed: float, now: float, counted: bool, all_round := true) -> Array:
	if done == COUNT - 1 and all_round:
		reached(elapsed, now)
	elif not all_round:
		for k in range(done, COUNT):
			shown[k] = null
		split = null
	var out := _times.duplicate()
	if counted:
		for k in COUNT:
			if out[k] != null and (best[k] == null or out[k] < best[k]):
				best[k] = out[k]
		if not out.has(null) and elapsed < best_time:
			best_time = elapsed
			best_lap = out.duplicate()
	return out


## Your best sectors as one lap, or null until there's a time for each.
func ideal() -> Variant:
	return null if best.has(null) else best[0] + best[1] + best[2]


## For the display: {rows: [{time, gap, kind, old (from the lap before)}, ...], ideal, split (the
## latest, or null), flash (whether it's just happened)}.
func state(now: float) -> Dictionary:
	var rows := []
	for k in COUNT:
		var s = shown[k]
		rows.append(null if s == null else {"time": s.time, "gap": s.gap, "kind": s.kind, "old": k >= done and now - _began > SPLIT_SHOWN})
	return {"rows": rows, "ideal": ideal(), "split": split, "flash": split != null and now - split.at < SPLIT_SHOWN}


## "-0.025": up on your best; "+0.110": down on it.
static func gap_text(gap) -> String:
	if gap == null:
		return ""
	var g := snappedf(gap, 0.001)
	return ("−" if g < 0.0 else ("+" if g > 0.0 else "±")) + "%.3f" % absf(g)

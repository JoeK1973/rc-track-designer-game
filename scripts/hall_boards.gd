## The race information board and the TV on an indoor track's walls: whether
## the track has them and where (lib/hallBoards.ts on the website is the same
## thing). Saved with a track as
##   hallBoards: {info: {on: true, side: "right", at: 0.7}, tv: {...}}
## side: the wall, as hallMargins; at: how far along it (0 to 1, along the
## track's x or y). Tracks that don't say have both, on the drivers' right.
extends RefCounted

const HallMargins = preload("res://scripts/hall_margins.gd")

const KEYS := ["info", "tv"]
const LABELS := {"info": "Race information board", "tv": "TV"}
## Width and height (m). The TV is a 75 inch one.
const SIZES := {"info": Vector2(0.95, 1.0), "tv": Vector2(1.7, 0.98)}
## Height of their centres: about head height.
const CENTRE := 1.8
## Kept clear either side of them.
const SPARE := 0.08
const RIGHT_OF := {"top": "left", "bottom": "right", "left": "bottom", "right": "top"}


## Where they go unless the track says: beside each other on the drivers'
## right, the board the nearer of the two to the drivers. bounds: as place().
static func standard(rostrum: String, bounds: Dictionary) -> Dictionary:
	var side: String = RIGHT_OF[rostrum]
	var long: float = bounds.maxX - bounds.minX if side in ["top", "bottom"] else bounds.maxZ - bounds.minZ
	var near := rostrum in ["bottom", "right"] # the drivers are at the far end of the wall
	var info := 0.7 if near else 0.3
	var apart := ((SIZES.info.x + SIZES.tv.x) / 2.0 + 0.3) / long
	return {"info": {"on": true, "side": side, "at": info},
		"tv": {"on": true, "side": side, "at": clampf(snappedf(info - apart if near else info + apart, 0.001), 0.0, 1.0)}}


## A saved value tidied up, or null when there isn't one.
static func normalise(value):
	if not (value is Dictionary):
		return null
	var out := {}
	for key in KEYS:
		var v = value.get(key)
		if not (v is Dictionary):
			v = {}
		var at = v.get("at")
		out[key] = {"on": v.get("on") == true,
			"side": v.get("side") if v.get("side") is String and v.get("side") in HallMargins.SIDES else "right",
			"at": clampf(at, 0.0, 1.0) if (at is float or at is int) and is_finite(at) else 0.5}
	return out


## Where each one really hangs: {key: {side, along, x, y, facing}} (facing:
## radians, into the room), without the ones that are off or don't fit.
## bounds: the hall's {minX, maxX, minZ, maxZ}. clear: {side: [[from, to]]},
## stretches of wall to keep off (doors) along x or y; each board moves to
## the nearest place that's free.
static func place(boards, rostrum: String, bounds: Dictionary, clear: Dictionary) -> Dictionary:
	var b: Dictionary = boards if boards is Dictionary else standard(rostrum, bounds)
	var out := {}
	var taken := {"top": [], "right": [], "bottom": [], "left": []}
	for key in KEYS:
		if not b[key].on:
			continue
		var side: String = b[key].side
		var level := side in ["top", "bottom"]
		var lo: float = bounds.minX if level else bounds.minZ
		var hi: float = bounds.maxX if level else bounds.maxZ
		var half: float = SIZES[key].x / 2.0 + SPARE
		if hi - lo < half * 2.0:
			continue
		var wanted := clampf(lo + (hi - lo) * float(b[key].at), lo + half, hi - half)
		var along = _nearest(wanted, half, lo, hi, taken[side] + clear.get(side, []))
		if along == null: # all doors: better over one than nowhere
			along = _nearest(wanted, half, lo, hi, taken[side])
		if along == null:
			continue
		taken[side].append([along - half, along + half])
		out[key] = {"side": side, "along": along,
			"x": along if level else (bounds.minX if side == "left" else bounds.maxX),
			"y": (bounds.minZ if side == "top" else bounds.maxZ) if level else along,
			"facing": {"top": PI / 2.0, "bottom": -PI / 2.0, "left": 0.0, "right": PI}[side]}
	return out


static func _nearest(wanted: float, half: float, lo: float, hi: float, zones: Array):
	var tries: Array = [wanted]
	for z in zones:
		tries.append(z[0] - half)
		tries.append(z[1] + half)
	var best = null
	for c: float in tries:
		if c < lo + half - 1e-6 or c > hi - half + 1e-6:
			continue
		if zones.any(func(z) -> bool: return c + half > z[0] + 1e-6 and c - half < z[1] - 1e-6):
			continue
		if best == null or absf(c - wanted) < absf(best - wanted) - 1e-9:
			best = c
	return best

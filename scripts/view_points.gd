## Where marshals and spectators stand round a track, put there in the
## designer: places to watch from when not racing, and for replays
## (lib/viewPoints.ts on the website is the same thing). Saved with a track as
##   viewPoints: [{x: 3.0, y: -0.8, kind: "marshal"}, ...]
## x, y: metres from the track's top left corner (it may be off the track).
extends RefCounted

const PitTables = preload("res://scripts/pit_tables.gd")

const KINDS := ["marshal", "spectator"]
const MOST := 20
## Eye height of someone standing there, in metres.
const EYE := 1.65
const COLOURS := {"marshal": Color("ff8a1f"), "spectator": Color("2f9bff")}

## Room kept from the walls (and their thickness), and round the rostrum.
const FROM_WALL := 0.4
const FROM_STAND := 0.25


## A saved value tidied up.
static func normalise(value) -> Array:
	var out: Array = []
	if value is Array:
		for v in value:
			if v is Dictionary and _number(v.get("x")) and _number(v.get("y")) and out.size() < MOST:
				out.append({"x": float(v.x), "y": float(v.y), "kind": "spectator" if str(v.get("kind", "")) == "spectator" else "marshal"})
	return out


static func _number(v) -> bool:
	return (v is float or v is int) and is_finite(v)


## "Marshal 1", "Spectator 1", "Marshal 2"... in the order they were added.
static func labels(points: Array) -> Array:
	var count := {"marshal": 0, "spectator": 0}
	var out: Array = []
	for p in points:
		count[p.kind] += 1
		out.append("%s %d" % [str(p.kind).capitalize(), count[p.kind]])
	return out


## Where a point really is: the nearest place inside the hall ({minX, maxX,
## minZ, maxZ}, see DesignModel.hall_bounds) and off the rostrum (its
## placement). steps: how far the rostrum's steps run at its ends.
static func fit(point: Dictionary, hall: Dictionary, stand: Dictionary, steps: float) -> Dictionary:
	var lo := [hall.minX + FROM_WALL, hall.minZ + FROM_WALL]
	var hi := [maxf(lo[0], hall.maxX - FROM_WALL), maxf(lo[1], hall.maxZ - FROM_WALL)]
	var x := clampf(point.x, lo[0], hi[0])
	var y := clampf(point.y, lo[1], hi[1])
	var reach: float = stand.span / 2.0 + steps + FROM_STAND
	var deep := PitTables.ROSTRUM_HALF + FROM_STAND
	var upright: bool = absf(cos(stand.facing)) > 0.5
	var kx := deep if upright else reach
	var ky := reach if upright else deep
	if absf(x - stand.x) < kx - 1e-6 and absf(y - stand.y) < ky - 1e-6:
		var best := INF
		var at := [x, y]
		for p in [[stand.x - kx, y], [stand.x + kx, y], [x, stand.y - ky], [x, stand.y + ky]]:
			if p[0] < lo[0] - 1e-6 or p[0] > hi[0] + 1e-6 or p[1] < lo[1] - 1e-6 or p[1] > hi[1] + 1e-6:
				continue
			var far := absf(p[0] - x) + absf(p[1] - y)
			if far < best - 1e-9:
				best = far
				at = p
		x = at[0]
		y = at[1]
	return {"x": x, "y": y, "kind": point.kind}

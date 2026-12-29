## Which hall an indoor track stands in (lib/hallKind.ts on the website is the
## same thing). Saved with a track as `hall: "fod"` or "holbeach"; without one it's the
## standard club hall, as it always was. Only what's seen and the walls' doors
## differ: the hall's size is still the track's and its gaps (HallMargins).
extends RefCounted

const HallMargins = preload("res://scripts/hall_margins.gd")

const CLUB := ""
const FOD := "fod"
const HOLBEACH := "holbeach"
const KINDS := [CLUB, FOD, HOLBEACH]
const LABELS := {CLUB: "Frome RCCC", FOD: "Forest of Dean", HOLBEACH: "Holbeach"}
## The Forest of Dean hall between the gaps' ends (m): stage to far wall, and
## across. Measured from photos, with the club's 22 m track for the scale.
const FOD_ROOM := Vector2(29.2, 25.6)
## How the club sets its track out there: this far from the stage's wall, and
## this far off the middle towards the drivers' right.
const FOD_STAGE_GAP := 3.4
const FOD_RIGHT := 0.35
const FOD_ROSTRUM := 0.8
## The Holbeach hall between the gaps' ends (m): rostrum wall to far wall, and
## across, measured from photos. The club's track is 24.5 x 12 m.
const HOLBEACH_ROOM := Vector2(14.3, 25.77)
## Its track is hard up to the rostrum, and to the plain end on the drivers' left.
const HOLBEACH_LEFT := 0.1
const HOLBEACH_ROSTRUM := 0.8
const ROSTRUM_HEIGHT := {FOD: FOD_ROSTRUM, HOLBEACH: HOLBEACH_ROSTRUM}
const LEFT_OF := {"top": "right", "bottom": "left", "left": "top", "right": "bottom"}


static func normalise(value) -> String:
	return value if value is String and value in KINDS else CLUB


## The gaps that make the hall round this track the real Forest of Dean one's
## size, with the track where the club puts it and the pits at the far end.
static func fod_margins(rostrum: String, track_length: float, track_width: float) -> Dictionary:
	var level := rostrum in ["top", "bottom"]
	var free := FOD_ROOM - (Vector2(track_width, track_length) if level else Vector2(track_length, track_width))
	var out := HallMargins.none()
	var stage := clampf(minf(FOD_STAGE_GAP, free.x * 0.6), HallMargins.ROSTRUM_ROOM, HallMargins.MAX_GAP)
	var left: String = LEFT_OF[rostrum]
	var off := clampf(minf(free.y / 2.0 + FOD_RIGHT, free.y), 0.0, HallMargins.MAX_GAP)
	out[rostrum].gap = snappedf(stage, 0.01)
	out[HallMargins.OPPOSITE[rostrum]] = {"gap": snappedf(clampf(free.x - stage, 0.0, HallMargins.MAX_GAP), 0.01), "pitTables": true}
	out[left].gap = snappedf(off, 0.01)
	out[HallMargins.OPPOSITE[left]].gap = snappedf(clampf(free.y - off, 0.0, HallMargins.MAX_GAP), 0.01)
	return out


## The same for the Holbeach hall. There's no room for pits round a full size
## track there.
static func holbeach_margins(rostrum: String, track_length: float, track_width: float) -> Dictionary:
	var level := rostrum in ["top", "bottom"]
	var free := HOLBEACH_ROOM - (Vector2(track_width, track_length) if level else Vector2(track_length, track_width))
	var out := HallMargins.none()
	var left: String = LEFT_OF[rostrum]
	var off := clampf(minf(HOLBEACH_LEFT, free.y), 0.0, HallMargins.MAX_GAP)
	out[rostrum].gap = HallMargins.ROSTRUM_ROOM
	out[HallMargins.OPPOSITE[rostrum]].gap = snappedf(clampf(free.x - HallMargins.ROSTRUM_ROOM, 0.0, HallMargins.MAX_GAP), 0.01)
	out[left].gap = snappedf(off, 0.01)
	out[HallMargins.OPPOSITE[left]].gap = snappedf(clampf(free.y - off, 0.0, HallMargins.MAX_GAP), 0.01)
	return out


## The gaps for whichever real hall this is (not the club's: that has its own).
static func margins_for(kind: String, rostrum: String, track_length: float, track_width: float) -> Dictionary:
	return holbeach_margins(rostrum, track_length, track_width) if kind == HOLBEACH else fod_margins(rostrum, track_length, track_width)


## Holbeach's heaters behind the drivers: how far along that wall their middles
## are from the drivers' right, as shares of it, and how wide one is (m).
const HOLBEACH_HEATERS := [0.0997, 0.3313, 0.5842, 0.809]
const HEATER_WIDE := 1.66


## Where a club stands its rostrum along the wall: [how far to the drivers'
## left of the track's middle, how long it is], from what it would be. Holbeach's
## goes between two of the heaters. right, left: from the track's middle to the
## gaps' ends; steps: the room its steps need.
static func rostrum_spot(kind: String, shift: float, span: float, right: float, left: float, steps: float) -> Array:
	if kind != HOLBEACH:
		return [shift, span]
	var whole := left + right + 2.0 * HallMargins.WALL_DEPTH
	var from: float = HOLBEACH_HEATERS[1] * whole
	var to: float = HOLBEACH_HEATERS[2] * whole
	span = minf(span, maxf(2.5, to - from - HEATER_WIDE - 0.2))
	var lowest := span / 2.0 + steps - right
	var highest := left - span / 2.0 - steps
	if lowest <= highest:
		shift = clampf((from + to) / 2.0 - right - HallMargins.WALL_DEPTH, lowest, highest)
	return [shift, span]

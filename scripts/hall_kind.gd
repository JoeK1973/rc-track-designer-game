## Which hall an indoor track stands in (lib/hallKind.ts on the website is the
## same thing). Saved with a track as `hall: "fod"`; without one it's the
## standard club hall, as it always was. Only what's seen and the walls' doors
## differ: the hall's size is still the track's and its gaps (HallMargins).
extends RefCounted

const HallMargins = preload("res://scripts/hall_margins.gd")

const CLUB := ""
const FOD := "fod"
const KINDS := [CLUB, FOD]
const LABELS := {CLUB: "Frome RCCC", FOD: "Forest of Dean"}
## The Forest of Dean hall between the gaps' ends (m): stage to far wall, and
## across. Measured from photos, with the club's 22 m track for the scale.
const FOD_ROOM := Vector2(29.2, 25.6)
## How the club sets its track out there: this far from the stage's wall, and
## this far off the middle towards the drivers' right.
const FOD_STAGE_GAP := 3.4
const FOD_RIGHT := 0.35
const FOD_ROSTRUM := 0.8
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

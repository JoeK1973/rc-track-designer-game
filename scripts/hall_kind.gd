## Which hall an indoor track stands in (lib/hallKind.ts on the website is the
## same thing). Saved with a track as `hall: "fod"`, "holbeach", "rugracers", "ews", "kettering", "umcc", "crewe", "stoke" or "staustell"; without one it's the
## standard club hall, as it always was. Only what's seen and the walls' doors
## differ: the hall's size is still the track's and its gaps (HallMargins).
extends RefCounted

const HallMargins = preload("res://scripts/hall_margins.gd")

const CLUB := ""
const FOD := "fod"
const HOLBEACH := "holbeach"
const RUG := "rugracers"
const EWS := "ews"
const KETTERING := "kettering"
const UMCC := "umcc"
const CREWE := "crewe"
const STOKE := "stoke"
const ST_AUSTELL := "staustell"
const KINDS := [CLUB, FOD, HOLBEACH, RUG, EWS, KETTERING, UMCC, CREWE, STOKE, ST_AUSTELL]
const LABELS := {CLUB: "Frome RCCC", FOD: "Forest of Dean", HOLBEACH: "Holbeach", RUG: "Rug Racers", EWS: "Essex Winter Series", KETTERING: "Kettering", UMCC: "UMCC Belfast", CREWE: "Crewe", STOKE: "Stoke", ST_AUSTELL: "St Austell"}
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
## The Rug Racers' hall between the gaps' ends (m): balcony wall to far wall, and
## across, measured from photos. The track (about 28 x 18 m) is hard up to the far wall and the
## end on the drivers' right, with the pits under the balcony and at the other end.
const RUG_ROOM := Vector2(25.44, 32.01)
const RUG_FAR := 0.4
const RUG_RIGHT := 0.25
const RUG_ROSTRUM := 1.5
const RUG_SPAN := 8.0
## The Essex Winter Series' hall between the gaps' ends (m): gym wall to far wall, and
## across, worked out from photos and the club's 34 x 24 m carpet (it may be a metre or two deeper).
## The drivers stand on a balcony over the gym wall, so there's no rostrum on the floor.
const EWS_ROOM := Vector2(47.14, 35.89)
const EWS_BEHIND := 3.14
const EWS_RIGHT := 0.375 # (off the middle, towards the drivers' right)
const EWS_DECK := 3.08
const EWS_SPAN := 10.0
## Older versions, which draw the club hall instead, have a rostrum this high.
const EWS_ROSTRUM := 2.0
## The Kettering club's hall between the gaps' ends (m): the plain wall behind the drivers to
## the windows, and across to the front of the store on their right, measured from photos.
## The track (20 x 12 m) is hard up to the store. The rostrum is a row of low boxes.
const KETTERING_ROOM := Vector2(14.45, 20.88)
const KETTERING_BEHIND := 2.0
const KETTERING_RIGHT := 0.0
const KETTERING_ROSTRUM := 0.3
## The Ulster Model Car Club's hall in Belfast between the gaps' ends (m): the wall behind the
## drivers to the windows, and across, measured from photos. The track (about 27 x 14.3 m) all but
## fills it. The stage is to the drivers' right of the middle: this share of the way from that end.
const UMCC_ROOM := Vector2(16.33, 27.58)
const UMCC_FAR := 0.2
const UMCC_LEFT := 0.1 # (off the middle, towards the drivers' right)
const UMCC_STAGE := 0.444
const UMCC_ROSTRUM := 1.0
## The sports hall at Crewe between the gaps' ends (m): the drivers' wall to the far one, and
## across, measured from Jon's photos against the 30 x 14 m track. The pits are behind the
## drivers, whose rostrum stands well back from the track.
const CREWE_ROOM := Vector2(24.15, 33.75)
const CREWE_FAR := 2.0
const CREWE_LEFT := 2.65
const CREWE_ROSTRUM := 1.0
const CREWE_OUT := 2.55
const CREWE_SPAN := 8.5
const CREWE_SHIFT := 1.7
## The Stoke club's hall between the gaps' ends (m): the drivers' wall to the far one, and across,
## from the club's own sizes (40 x 18 m) and photos. The track (25 x 16 m) all but fills it from
## front to back, with the pits at the end on the drivers' left.
const STOKE_ROOM := Vector2(17.87, 39.7)
const STOKE_FAR := 0.1
const STOKE_RIGHT := 3.4
const STOKE_ROSTRUM := 1.0
const STOKE_SPAN := 6.0
const STOKE_SHIFT := -0.4 # (towards the drivers' right)
## The St Austell club's hall between the gaps' ends (m), from its own sizes (16.6 m square) and
## photos. The track (16 x 12 m) fills it from side to side, with the pits facing the drivers.
const ST_AUSTELL_ROOM := Vector2(16.3, 16.3)
const ST_AUSTELL_BEHIND := 2.25
const ST_AUSTELL_ROSTRUM := 0.75
const ST_AUSTELL_SPAN := 4.1
const ST_AUSTELL_SHIFT := -0.45 # (towards the drivers' right)
const ROSTRUM_HEIGHT := {FOD: FOD_ROSTRUM, HOLBEACH: HOLBEACH_ROSTRUM, RUG: RUG_ROSTRUM, EWS: EWS_ROSTRUM, KETTERING: KETTERING_ROSTRUM, UMCC: UMCC_ROSTRUM, CREWE: CREWE_ROSTRUM, STOKE: STOKE_ROSTRUM, ST_AUSTELL: ST_AUSTELL_ROSTRUM}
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


## The same for the Rug Racers' hall, with pit tables where the club has its pits.
static func rug_margins(rostrum: String, track_length: float, track_width: float) -> Dictionary:
	var level := rostrum in ["top", "bottom"]
	var free := RUG_ROOM - (Vector2(track_width, track_length) if level else Vector2(track_length, track_width))
	var out := HallMargins.none()
	var left: String = LEFT_OF[rostrum]
	var behind := clampf(free.x - RUG_FAR, HallMargins.ROSTRUM_ROOM, HallMargins.MAX_GAP)
	var pits := clampf(free.y - RUG_RIGHT, 0.0, HallMargins.MAX_GAP)
	out[rostrum] = {"gap": snappedf(behind, 0.01), "pitTables": behind >= HallMargins.ROSTRUM_ROOM + HallMargins.TABLE_ROOM}
	out[HallMargins.OPPOSITE[rostrum]].gap = snappedf(clampf(free.x - behind, 0.0, HallMargins.MAX_GAP), 0.01)
	out[left] = {"gap": snappedf(pits, 0.01), "pitTables": pits >= HallMargins.TABLE_ROOM}
	out[HallMargins.OPPOSITE[left]].gap = snappedf(clampf(free.y - pits, 0.0, HallMargins.MAX_GAP), 0.01)
	return out


## The same for the Essex Winter Series' hall, with its pits beyond the far side.
static func ews_margins(rostrum: String, track_length: float, track_width: float) -> Dictionary:
	var level := rostrum in ["top", "bottom"]
	var free := EWS_ROOM - (Vector2(track_width, track_length) if level else Vector2(track_length, track_width))
	var out := HallMargins.none()
	var left: String = LEFT_OF[rostrum]
	var off := clampf(minf(free.y / 2.0 + EWS_RIGHT, free.y), 0.0, HallMargins.MAX_GAP)
	out[rostrum].gap = EWS_BEHIND
	out[HallMargins.OPPOSITE[rostrum]].gap = snappedf(clampf(free.x - EWS_BEHIND, 0.0, HallMargins.MAX_GAP), 0.01)
	out[left].gap = snappedf(off, 0.01)
	out[HallMargins.OPPOSITE[left]].gap = snappedf(clampf(free.y - off, 0.0, HallMargins.MAX_GAP), 0.01)
	return out


## The same for the Kettering club's hall. There's no room for pits round a full size track.
static func kettering_margins(rostrum: String, track_length: float, track_width: float) -> Dictionary:
	var level := rostrum in ["top", "bottom"]
	var free := KETTERING_ROOM - (Vector2(track_width, track_length) if level else Vector2(track_length, track_width))
	var out := HallMargins.none()
	var left: String = LEFT_OF[rostrum]
	var off := clampf(free.y - KETTERING_RIGHT, 0.0, HallMargins.MAX_GAP)
	out[rostrum].gap = KETTERING_BEHIND
	out[HallMargins.OPPOSITE[rostrum]].gap = snappedf(clampf(free.x - KETTERING_BEHIND, 0.0, HallMargins.MAX_GAP), 0.01)
	out[left].gap = snappedf(off, 0.01)
	out[HallMargins.OPPOSITE[left]].gap = snappedf(clampf(free.y - off, 0.0, HallMargins.MAX_GAP), 0.01)
	return out


## The same for the hall at Crewe, with its pits behind the drivers.
static func crewe_margins(rostrum: String, track_length: float, track_width: float) -> Dictionary:
	var level := rostrum in ["top", "bottom"]
	var free := CREWE_ROOM - (Vector2(track_width, track_length) if level else Vector2(track_length, track_width))
	var out := HallMargins.none()
	var left: String = LEFT_OF[rostrum]
	var behind := clampf(free.x - CREWE_FAR, HallMargins.ROSTRUM_ROOM, HallMargins.MAX_GAP)
	var off := clampf(minf(CREWE_LEFT, free.y), 0.0, HallMargins.MAX_GAP)
	out[rostrum] = {"gap": snappedf(behind, 0.01), "pitTables": behind >= HallMargins.ROSTRUM_ROOM + HallMargins.TABLE_ROOM}
	out[HallMargins.OPPOSITE[rostrum]].gap = snappedf(clampf(free.x - behind, 0.0, HallMargins.MAX_GAP), 0.01)
	out[left].gap = snappedf(off, 0.01)
	out[HallMargins.OPPOSITE[left]].gap = snappedf(clampf(free.y - off, 0.0, HallMargins.MAX_GAP), 0.01)
	return out


## The same for the Ulster Model Car Club's hall. There's no room for pits round a full size track.
static func umcc_margins(rostrum: String, track_length: float, track_width: float) -> Dictionary:
	var level := rostrum in ["top", "bottom"]
	var free := UMCC_ROOM - (Vector2(track_width, track_length) if level else Vector2(track_length, track_width))
	var out := HallMargins.none()
	var left: String = LEFT_OF[rostrum]
	var behind := clampf(free.x - UMCC_FAR, HallMargins.ROSTRUM_ROOM, HallMargins.MAX_GAP)
	var off := clampf(minf(free.y / 2.0 + UMCC_LEFT, free.y), 0.0, HallMargins.MAX_GAP)
	out[rostrum].gap = snappedf(behind, 0.01)
	out[HallMargins.OPPOSITE[rostrum]].gap = snappedf(clampf(free.x - behind, 0.0, HallMargins.MAX_GAP), 0.01)
	out[left].gap = snappedf(off, 0.01)
	out[HallMargins.OPPOSITE[left]].gap = snappedf(clampf(free.y - off, 0.0, HallMargins.MAX_GAP), 0.01)
	return out


## The same for the Stoke club's hall, with its pits at the end on the drivers' left.
static func stoke_margins(rostrum: String, track_length: float, track_width: float) -> Dictionary:
	var level := rostrum in ["top", "bottom"]
	var free := STOKE_ROOM - (Vector2(track_width, track_length) if level else Vector2(track_length, track_width))
	var out := HallMargins.none()
	var left: String = LEFT_OF[rostrum]
	var behind := clampf(free.x - STOKE_FAR, HallMargins.ROSTRUM_ROOM, HallMargins.MAX_GAP)
	var pits := clampf(free.y - minf(STOKE_RIGHT, maxf(0.0, free.y / 2.0)), 0.0, HallMargins.MAX_GAP)
	out[rostrum].gap = snappedf(behind, 0.01)
	out[HallMargins.OPPOSITE[rostrum]].gap = snappedf(clampf(free.x - behind, 0.0, HallMargins.MAX_GAP), 0.01)
	out[left] = {"gap": snappedf(pits, 0.01), "pitTables": pits >= HallMargins.TABLE_ROOM}
	out[HallMargins.OPPOSITE[left]].gap = snappedf(clampf(free.y - pits, 0.0, HallMargins.MAX_GAP), 0.01)
	return out


## The same for the St Austell club's hall.
static func st_austell_margins(rostrum: String, track_length: float, track_width: float) -> Dictionary:
	var level := rostrum in ["top", "bottom"]
	var free := ST_AUSTELL_ROOM - (Vector2(track_width, track_length) if level else Vector2(track_length, track_width))
	var out := HallMargins.none()
	var left: String = LEFT_OF[rostrum]
	var behind := clampf(minf(ST_AUSTELL_BEHIND, free.x), HallMargins.ROSTRUM_ROOM, HallMargins.MAX_GAP)
	var pits := clampf(free.x - behind, 0.0, HallMargins.MAX_GAP)
	out[rostrum].gap = snappedf(behind, 0.01)
	out[HallMargins.OPPOSITE[rostrum]] = {"gap": snappedf(pits, 0.01), "pitTables": pits >= HallMargins.TABLE_ROOM}
	for side: String in [left, HallMargins.OPPOSITE[left]]:
		out[side].gap = snappedf(clampf(free.y / 2.0, 0.0, HallMargins.MAX_GAP), 0.01)
	return out


## How high the drivers stand: the track's own rostrum, but on the balcony at the
## Essex Winter Series.
static func deck(kind: String, rostrum_height: float) -> float:
	return EWS_DECK if kind == EWS else rostrum_height


## How far out from the track's edge the middle of the rostrum is, from what it would
## be: on the balcony, behind the wall, at the Essex Winter Series; further back at Crewe, if
## there's room. gap: behind the drivers.
static func rostrum_out(kind: String, usual: float, gap: float) -> float:
	if kind == CREWE:
		return maxf(usual, minf(CREWE_OUT, gap - 0.685)) # TrackGeometry.ROSTRUM_FRONT
	return gap + HallMargins.WALL_DEPTH + 0.6 if kind == EWS else usual


## The gaps for whichever real hall this is (not the club's: that has its own).
static func margins_for(kind: String, rostrum: String, track_length: float, track_width: float) -> Dictionary:
	if kind == ST_AUSTELL:
		return st_austell_margins(rostrum, track_length, track_width)
	if kind == STOKE:
		return stoke_margins(rostrum, track_length, track_width)
	if kind == CREWE:
		return crewe_margins(rostrum, track_length, track_width)
	if kind == UMCC:
		return umcc_margins(rostrum, track_length, track_width)
	if kind == KETTERING:
		return kettering_margins(rostrum, track_length, track_width)
	if kind == EWS:
		return ews_margins(rostrum, track_length, track_width)
	if kind == RUG:
		return rug_margins(rostrum, track_length, track_width)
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
	if kind == RUG: # (longer than the others', where the track is)
		var most := left + right - 2.0 * steps
		span = maxf(0.9, minf(minf(RUG_SPAN, (left + right) * 0.5), most))
		return [maxf(0.0, span / 2.0 + steps - right) - maxf(0.0, span / 2.0 + steps - left), span]
	if kind == EWS:
		span = maxf(0.9, minf(EWS_SPAN, (left + right) * 0.5))
		return [0.0, span]
	if kind == CREWE: # (longer, and towards the balcony; as much of each as there's room for)
		span = maxf(0.9, minf(minf(CREWE_SPAN, (left + right) * 0.5), left + right - 2.0 * steps))
		return [clampf(CREWE_SHIFT * minf(1.0, (left + right) / CREWE_ROOM.y), span / 2.0 + steps - right, left - span / 2.0 - steps), span]
	if kind == STOKE: # (beside the green net)
		span = maxf(0.9, minf(minf(STOKE_SPAN, (left + right) * 0.5), left + right - 2.0 * steps))
		return [clampf(STOKE_SHIFT, span / 2.0 + steps - right, left - span / 2.0 - steps), span]
	if kind == ST_AUSTELL: # (in front of the screen)
		span = maxf(0.9, minf(minf(ST_AUSTELL_SPAN, (left + right) * 0.5), left + right - 2.0 * steps))
		return [clampf(ST_AUSTELL_SHIFT, span / 2.0 + steps - right, left - span / 2.0 - steps), span]
	if kind == UMCC:
		var least := span / 2.0 + steps - right
		var most := left - span / 2.0 - steps
		if least <= most:
			shift = clampf(UMCC_STAGE * (left + right + 2.0 * HallMargins.WALL_DEPTH) - right - HallMargins.WALL_DEPTH, least, most)
		return [shift, span]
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

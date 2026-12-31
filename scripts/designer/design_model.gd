## A track design and everything the website's designer works out from it
## (port of rc-track-sim components/TrackDesigner.tsx): piece endpoints,
## snapping, connections and the connectors they need, the picking list,
## overlaps, disconnected ends, boundary and inventory checks, editing
## (rotate, length, duplicate, lock, delete) and undo/redo.
## Pieces are stored exactly as the website stores them (placedPieces):
## {instanceId, id, type, length, x, y, rotation, bend? (curves), pts? (flexible barriers and tape: FlexPiece), locked?} with x and y in
## percent of the track area and rotation in degrees.
extends RefCounted

signal changed

const HallKind = preload("res://scripts/hall_kind.gd")
const HallMargins = preload("res://scripts/hall_margins.gd")
const CrashMats = preload("res://scripts/crash_mats.gd")
const HallBoards = preload("res://scripts/hall_boards.gd")
const RostrumStand = preload("res://scripts/rostrum_stand.gd")
const PitTables = preload("res://scripts/pit_tables.gd")
const ViewPoints = preload("res://scripts/view_points.gd")
const TrackGeometry = preload("res://scripts/track_geometry.gd")
const ArcPiece = preload("res://scripts/arc_piece.gd")
const FlexPiece = preload("res://scripts/flex_piece.gd")
const FloorPiece = preload("res://scripts/floor_piece.gd")

const MARKER_DIAMETER := 0.3
const MARKER_RADIUS := MARKER_DIAMETER / 2.0
const CONNECTION_TOLERANCE := 0.35
const SNAP_DISTANCE := 0.35
const FLEX_SNAP := 0.12
const COLLISION_WIDTH := 0.2
const TRACK_HALF_WIDTH := 0.1
const PIECE_TYPES := ["straight", "oval", "arc", "flex", "tape", "orange-tape", "orange-dots", "green-dots", "low-straight", "orange-dot", "green-dot", "yellow-marker", "red-marker"]
const CONNECTOR_TYPES := ["forty-five", "ninety-degree-join", "t-piece", "straight-join"]

var name := ""
var track_length := 12.0
var track_width := 8.0
var rostrum := "bottom"
## How high its deck is (m).
var rostrum_height := RostrumStand.STANDARD
## Which hall it stands in (HallKind).
var hall := HallKind.CLUB
## The drivers stand across it from where the club has them (HallBuilder.build): kept as it was saved, until the hall's changed.
var hall_turned := false
var _club_gaps: Array = [] # its gaps and rostrum height before set_hall
## The gaps between the track and the hall's walls (see HallMargins), or null
## for a track that has never had any set.
var hall_margins = null
## The race information board and the TV (see HallBoards; null: where they
## usually go).
var hall_boards = null
## Pit tables placed one at a time (see pit_tables.gd).
var pit_tables: Array = []
## Where marshals and spectators stand: places to watch from.
var view_points: Array = []
var direction_arrow = null # {x, y, rotation} or null
## The start / timing line: {a: Vector2 m, b: Vector2 m} or null. Cars cross
## it to the left of a -> b (TrackGeometry.clean_start_line).
var start_line = null
## The finals grid, pole first: {x, y (m, the middle of the car), rotation}.
var grid: Array = []
var pieces: Array = []
var measurements: Array = [] # {start: Vector2 m, end: Vector2 m, distance}
var track_set_id := ""
var local_id := "" # file name on this computer once saved
var website_id := "" # when opened from the website

var undo_stack: Array = []
var redo_stack: Array = []

var _cache := {}


# --- Basics ------------------------------------------------------------------------------

func safe_length() -> float:
	return clampf(track_length if is_finite(track_length) else 1.0, 1.0, 50.0)


func safe_width() -> float:
	return clampf(track_width if is_finite(track_width) else 1.0, 1.0, 50.0)


static func normalise_rotation(r: float) -> float:
	return fposmod(r, 360.0)


## The round ones: corner markers and single bot dots.
static func is_marker(type: String) -> bool:
	return type == "yellow-marker" or type == "red-marker" or FloorPiece.is_dot(type)


static func marker_radius(p: Dictionary) -> float:
	return FloorPiece.dot_size(p.get("length")) / 2.0 if FloorPiece.is_dot(p.type) else MARKER_RADIUS


## Whether nothing's joined to a piece's ends: tape and bot dots.
static func has_no_ends(type: String) -> bool:
	return FlexPiece.is_tape(type) or FloorPiece.is_dot(type) or FloorPiece.is_dots(type)


## What lies flat on the carpet, under everything else.
static func is_under(type: String) -> bool:
	return FlexPiece.is_tape(type) or FloorPiece.is_flat(type)


static func format_length(metres: float) -> String:
	if metres < 1.0:
		var cm := roundf(metres * 1000.0) / 10.0
		return _trim(cm, 1) + "cm"
	return _trim(metres, 3) + "m"


static func _trim(v: float, decimals: int) -> String:
	var s := String.num(v, decimals)
	if s.contains("."):
		s = s.rstrip("0").rstrip(".")
	return s


static func new_instance_id(prefix := "") -> String:
	var rnd := ""
	for i in 6:
		rnd += "abcdefghijklmnopqrstuvwxyz0123456789"[randi() % 36]
	return "%s%d-%s" % [prefix + "-" if prefix != "" else "", int(Time.get_unix_time_from_system() * 1000.0), rnd]


## Call after any change to pieces, measurements or settings.
func touch() -> void:
	_cache.clear()
	changed.emit()


func centre(p: Dictionary) -> Vector2:
	return Vector2(p.x / 100.0 * safe_length(), p.y / 100.0 * safe_width())


func to_percent(m: Vector2) -> Vector2:
	return Vector2(m.x / safe_length() * 100.0, m.y / safe_width() * 100.0)


func find(instance_id: String):
	for p in pieces:
		if p.instanceId == instance_id:
			return p
	return null


# --- Geometry ----------------------------------------------------------------------------

## [start, end] in metres; a marker's centre twice.
func endpoints(p: Dictionary) -> Array:
	var c := centre(p)
	if is_marker(p.type):
		return [c, c]
	if FlexPiece.has(p.type):
		var line := path(p)
		return [line[0], line[-1]]
	var a := deg_to_rad(float(p.rotation))
	var half := float(p.length) / 2.0
	var d := Vector2(cos(a), sin(a)) * half
	return [c - d, c + d]


## A piece's centre line in metres: two points, or those along a curve.
func path(p: Dictionary) -> PackedVector2Array:
	if FlexPiece.has(p.type):
		return _pairs(FlexPiece.path(p, safe_length(), safe_width()))
	var e := endpoints(p)
	if p.type == "arc":
		return ArcPiece.path(e[0], e[1], float(p.get("bend", 0.0)))
	return PackedVector2Array(e)


static func _pairs(flat: PackedFloat64Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, flat.size(), 2):
		out.append(Vector2(flat[i], flat[i + 1]))
	return out


## The points a flexible barrier or a strip of tape was drawn through (metres).
func flex_points(p: Dictionary) -> PackedVector2Array:
	return _pairs(FlexPiece.points(p, safe_length(), safe_width()))


## Where the dots of a curve of bot dots go (metres).
func dots(p: Dictionary) -> PackedVector2Array:
	return _pairs(FlexPiece.dots(p, safe_length(), safe_width()))


## What's written beside a piece drawn through points.
func flex_note(p: Dictionary) -> String:
	if not FloorPiece.is_dots(p.type):
		return format_length(float(p.length))
	var n := dots(p).size()
	return "%d dot%s" % [n, "" if n == 1 else "s"]


## The places halfway between them, where another can be pulled out.
func flex_middles(p: Dictionary) -> PackedVector2Array:
	return FlexPiece.middles(p.type, FlexPiece.points(p, safe_length(), safe_width()))


## How long a piece is: along the curve, to the nearest cm, for a curve.
static func piece_length(p: Dictionary) -> float:
	if p.type == "arc":
		return roundf(ArcPiece.true_length(float(p.length), float(p.get("bend", 0.0))) * 100.0) / 100.0
	return float(p.length)


## The way a piece leaves one of its ends, towards the rest of it.
func inward(p: Dictionary, end: Vector2) -> Vector2:
	if FlexPiece.has(p.type):
		var line := path(p)
		return (line[1] - line[0] if end.distance_to(line[0]) <= end.distance_to(line[-1]) else line[-2] - line[-1]).normalized()
	if p.type == "arc":
		var e := endpoints(p)
		return ArcPiece.inward(e[0], e[1], float(p.get("bend", 0.0)), end.distance_to(e[1]) < end.distance_to(e[0]))
	return (centre(p) - end).normalized()


## The middle of a curve.
func apex(p: Dictionary) -> Vector2:
	var a := deg_to_rad(float(p.rotation))
	return centre(p) + Vector2(-sin(a), cos(a)) * float(p.get("bend", 0.0))


## Where a curve's length is written: `gap` metres outside its apex.
func arc_label(p: Dictionary, gap: float) -> Vector2:
	var a := deg_to_rad(float(p.rotation))
	return apex(p) + Vector2(-sin(a), cos(a)) * gap * (1.0 if float(p.get("bend", 0.0)) >= 0.0 else -1.0)


## Where a flexible barrier's or tape's length is written: beside its middle.
func flex_label(p: Dictionary, gap: float) -> Vector2:
	var line := path(p)
	var i := floori((line.size() - 1) / 2.0)
	var u := (line[i + 1] - line[i]).normalized()
	var out := Vector2(u.y, -u.x)
	return (line[i] + line[i + 1]) / 2.0 + (out if out.y < 0.0 or (out.y == 0.0 and out.x > 0.0) else -out) * gap


## The ends that must connect: both ends of a straight or curve, the open end of an
## oval. A flexible barrier, or anything flat, can lie anywhere.
func required_endpoints(p: Dictionary) -> Array:
	if is_marker(p.type) or FlexPiece.has(p.type) or FloorPiece.is_low(p.type):
		return []
	var e := endpoints(p)
	return [e[0]] if p.type == "oval" else e


## Groups of connected ends: [{endpoints: [{id, piece, point}], point}] with 2+ pieces.
func connection_nodes(list: Array = pieces) -> Array:
	var nodes: Array = []
	for p in list:
		for e in required_endpoints(p):
			var ce := {"id": p.instanceId, "piece": p, "point": e}
			var found = null
			for n in nodes:
				for other in n.endpoints:
					if other.id != ce.id and other.point.distance_to(e) <= CONNECTION_TOLERANCE:
						found = n
						break
				if found != null:
					break
			if found == null:
				nodes.append({"endpoints": [ce], "point": e})
				continue
			found.endpoints.append(ce)
			var total := Vector2.ZERO
			for item in found.endpoints:
				total += item.point
			found.point = total / found.endpoints.size()
	return nodes.filter(func(n) -> bool:
		var ids := {}
		for item in n.endpoints:
			ids[item.id] = true
		return ids.size() >= 2)


## {t_piece, forty_five, straight_join, ninety_degree_join}
func connector_requirements(list: Array = pieces) -> Dictionary:
	var req := {"t_piece": 0, "forty_five": 0, "straight_join": 0, "ninety_degree_join": 0}
	for n in connection_nodes(list):
		var unique := {}
		for item in n.endpoints:
			unique[item.id] = item
		var items: Array = unique.values()
		if items.size() == 3:
			req.t_piece += 1
			continue
		if items.size() != 2:
			continue
		var d1: Vector2 = inward(items[0].piece, items[0].point)
		var d2: Vector2 = inward(items[1].piece, items[1].point)
		var angle := 0.0
		if d1 != Vector2.ZERO and d2 != Vector2.ZERO:
			angle = rad_to_deg(acos(clampf(d1.dot(d2), -1.0, 1.0)))
		if absf(angle - 180.0) <= 10.0:
			req.straight_join += 1
		elif absf(angle - 135.0) <= 10.0:
			req.forty_five += 1
		elif absf(angle - 90.0) <= 10.0:
			req.ninety_degree_join += 1
	return req


## [{key, label, quantity, section}] in the website's order.
## connector_types: the connector types the track set has.
func picking_list(connector_types: Array = []) -> Array:
	var straights := {}
	var ovals := {}
	var curves := {}
	var flexible := {}
	var low := {}
	var bot_dots := {}
	var tape := 0.0
	var orange := 0.0
	var yellow := 0
	var red := 0
	for p in pieces:
		var l := float(p.length)
		match p.type:
			"straight":
				if is_finite(l) and l > 0.0:
					straights[l] = straights.get(l, 0) + 1
			"oval":
				if is_finite(l) and l > 0.0:
					ovals[l] = ovals.get(l, 0) + 1
			"arc":
				l = piece_length(p)
				curves[l] = curves.get(l, 0) + 1
			"flex":
				flexible[l] = flexible.get(l, 0) + 1
			"low-straight":
				if is_finite(l) and l > 0.0:
					low[l] = low.get(l, 0) + 1
			"orange-dot", "green-dot", "orange-dots", "green-dots":
				for d in dot_counts(p):
					bot_dots[d] = bot_dots.get(d, 0) + dot_counts(p)[d]
			"tape":
				tape += l
			"orange-tape":
				orange += l
			"yellow-marker":
				yellow += 1
			"red-marker":
				red += 1
	var req := connector_requirements()
	var rows: Array = []
	var desc := func(a, b) -> bool: return a > b
	var keys := straights.keys()
	keys.sort_custom(desc)
	for l in keys:
		rows.append({"key": "straight-%s" % l, "label": format_length(l) + " Straight", "quantity": straights[l], "section": "Track Pieces"})
	keys = low.keys()
	keys.sort_custom(desc)
	for l in keys:
		rows.append({"key": "low-straight-%s" % l, "label": format_length(l) + " White straight (low)", "quantity": low[l], "section": "Track Pieces"})
	keys = ovals.keys()
	keys.sort_custom(desc)
	for l in keys:
		rows.append({"key": "oval-%s" % l, "label": format_length(l) + " (W)", "quantity": ovals[l], "section": "Track Pieces"})
	keys = curves.keys()
	keys.sort_custom(desc)
	for l in keys:
		rows.append({"key": "arc-%s" % l, "label": format_length(l) + " Curve", "quantity": curves[l], "section": "Track Pieces"})
	keys = flexible.keys()
	keys.sort_custom(desc)
	for l in keys:
		rows.append({"key": "flex-%s" % l, "label": format_length(l) + " Flexible", "quantity": flexible[l], "section": "Track Pieces"})
	if tape > 0.0:
		rows.append({"key": "tape", "label": format_length(roundf(tape * 10.0) / 10.0) + " Masking tape", "quantity": 1, "section": "Track Pieces"})
	if orange > 0.0:
		rows.append({"key": "orange-tape", "label": format_length(roundf(orange * 10.0) / 10.0) + " Orange tape", "quantity": 1, "section": "Track Pieces"})
	for type in FloorPiece.DOTS:
		for size in [0.3, 0.25]:
			var key := _inventory_key(type, size)
			if bot_dots.get(key, 0) > 0:
				rows.append({"key": key, "label": dot_label(type, size), "quantity": bot_dots[key], "section": "Markers"})
	if yellow > 0:
		rows.append({"key": "yellow-marker", "label": "Yellow Marker", "quantity": yellow, "section": "Markers"})
	if red > 0:
		rows.append({"key": "red-marker", "label": "Red Marker", "quantity": red, "section": "Markers"})
	if req.t_piece > 0:
		rows.append({"key": "t-piece", "label": "T-Piece", "quantity": req.t_piece, "section": "Connectors"})
	if req.forty_five > 0:
		rows.append({"key": "forty-five", "label": "45°", "quantity": req.forty_five, "section": "Connectors"})
	if req.ninety_degree_join > 0 and connector_types.has("ninety-degree-join"):
		rows.append({"key": "ninety-degree-join", "label": "90° Join", "quantity": req.ninety_degree_join, "section": "Connectors"})
	if req.straight_join > 0:
		rows.append({"key": "straight-join", "label": "Straight Join", "quantity": req.straight_join, "section": "Connectors"})
	return rows


## "250mm Orange dot"
static func dot_label(type: String, size: float) -> String:
	return "%dmm %s dot" % [roundi(size * 1000.0), FloorPiece.colour_of(type).capitalize()]


## The dots a piece is made of, as a track set counts them: {key: how many}.
func dot_counts(p: Dictionary) -> Dictionary:
	if FloorPiece.is_dots(p.type):
		return {_inventory_key(FloorPiece.colour_of(p.type) + "-dot", FloorPiece.CURVE_DOT): dots(p).size()}
	return {_inventory_key(p.type, FloorPiece.dot_size(p.get("length"))): 1}


static func _orientation(a: Vector2, b: Vector2, c: Vector2) -> int:
	var v := (b.y - a.y) * (c.x - b.x) - (b.x - a.x) * (c.y - b.y)
	if absf(v) < 0.000001:
		return 0
	return 1 if v > 0.0 else 2


static func _on_segment(a: Vector2, b: Vector2, c: Vector2) -> bool:
	return b.x <= maxf(a.x, c.x) and b.x >= minf(a.x, c.x) and b.y <= maxf(a.y, c.y) and b.y >= minf(a.y, c.y)


static func segments_intersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var o1 := _orientation(a, b, c)
	var o2 := _orientation(a, b, d)
	var o3 := _orientation(c, d, a)
	var o4 := _orientation(c, d, b)
	if o1 != o2 and o3 != o4:
		return true
	return (o1 == 0 and _on_segment(a, c, b)) or (o2 == 0 and _on_segment(a, d, b)) \
		or (o3 == 0 and _on_segment(c, a, d)) or (o4 == 0 and _on_segment(c, b, d))


static func nearest_on_segment(p: Vector2, a: Vector2, b: Vector2) -> Vector2:
	var d := b - a
	if d == Vector2.ZERO:
		return a
	var t := clampf((p - a).dot(d) / d.length_squared(), 0.0, 1.0)
	return a + d * t


static func segment_distance(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	if segments_intersect(a, b, c, d):
		return 0.0
	return minf(minf(a.distance_to(nearest_on_segment(a, c, d)), b.distance_to(nearest_on_segment(b, c, d))),
		minf(c.distance_to(nearest_on_segment(c, a, b)), d.distance_to(nearest_on_segment(d, a, b))))


func pieces_collide(p: Dictionary, q: Dictionary) -> bool:
	if is_marker(p.type) or is_marker(q.type) or FlexPiece.has(p.type) or FlexPiece.has(q.type) or FloorPiece.is_low(p.type) or FloorPiece.is_low(q.type):
		return false # (a flexible barrier is often laid against another)
	var a := endpoints(p)
	var b := endpoints(q)
	var pa := path(p)
	var pb := path(q)
	var near := false
	for i in pa.size() - 1:
		for j in pb.size() - 1:
			if segment_distance(pa[i], pa[i + 1], pb[j], pb[j + 1]) <= COLLISION_WIDTH:
				near = true
				break
		if near:
			break
	if not near:
		return false
	for x in a:
		for y in b:
			if x.distance_to(y) <= 0.02:
				return false # touching at an end is a connection
	return true


## instanceIds of overlapping pieces.
func collisions() -> Array:
	if _cache.has("collisions"):
		return _cache.collisions
	var hit := {}
	for i in pieces.size():
		for j in range(i + 1, pieces.size()):
			if pieces_collide(pieces[i], pieces[j]):
				hit[pieces[i].instanceId] = true
				hit[pieces[j].instanceId] = true
	_cache.collisions = hit.keys()
	return _cache.collisions


## [{id, point}] for track ends that connect to nothing.
func disconnected_endpoints() -> Array:
	if _cache.has("disconnected"):
		return _cache.disconnected
	var L := safe_length()
	var W := safe_width()
	var required: Array = []
	for p in pieces:
		for e in required_endpoints(p):
			required.append({"id": p.instanceId, "point": e, "piece": p})
	var out: Array = []
	for r in required:
		var e: Vector2 = r.point
		if e.x <= CONNECTION_TOLERANCE or e.x >= L - CONNECTION_TOLERANCE or e.y <= CONNECTION_TOLERANCE or e.y >= W - CONNECTION_TOLERANCE:
			continue
		var connected := false
		for o in required:
			if o.id != r.id and e.distance_to(o.point) <= CONNECTION_TOLERANCE:
				connected = true
				break
		if connected or _yellow_marker_at(r.piece, e) or _flexible_at(e):
			continue
		out.append({"id": r.id, "point": e})
	_cache.disconnected = out
	return out


## Whether the edge of the track carries on there without a barrier.
func _flexible_at(e: Vector2) -> bool:
	for p in pieces:
		if p.type != "flex" and not FloorPiece.is_flat(p.type):
			continue
		var line := path(p)
		for i in line.size() - 1:
			if e.distance_to(nearest_on_segment(e, line[i], line[i + 1])) <= CONNECTION_TOLERANCE:
				return true
	return false


func _yellow_marker_at(p: Dictionary, e: Vector2) -> bool:
	if p.type != "straight" and p.type != "arc":
		return false
	var d := inward(p, e) * MARKER_RADIUS
	for m in pieces:
		if m.type != "yellow-marker":
			continue
		var c := centre(m)
		if c.distance_to(e - d) <= CONNECTION_TOLERANCE or c.distance_to(e + d) <= CONNECTION_TOLERANCE:
			return true
	return false


## [{id, amount}] for pieces sticking out of the track area.
func boundary_violations() -> Array:
	if _cache.has("boundary"):
		return _cache.boundary
	var L := safe_length()
	var W := safe_width()
	var out: Array = []
	for p in pieces:
		var amount := 0.0
		if is_marker(p.type):
			var c := centre(p)
			var r := marker_radius(p)
			amount = maxf(maxf(-(c.x - r), c.x + r - L), maxf(-(c.y - r), c.y + r - W))
			amount = maxf(amount, 0.0)
		else:
			var e := path(p)
			for i in e.size() - 1:
				var d: Vector2 = e[i + 1] - e[i]
				if d.length() == 0.0:
					continue
				var perp := Vector2(-d.y, d.x) / d.length() * (FloorPiece.LOW_WIDE / 2.0 if FloorPiece.is_low(p.type) else TRACK_HALF_WIDTH if p.type != "arc" and not FlexPiece.has(p.type) else 0.0) # (a curve may end at the edge, at a slant)
				for corner in [e[i] + perp, e[i] - perp, e[i + 1] + perp, e[i + 1] - perp]:
					amount = maxf(amount, maxf(maxf(-corner.x, corner.x - L), maxf(-corner.y, corner.y - W)))
		if amount > 0.000001:
			out.append({"id": p.instanceId, "amount": amount})
	_cache.boundary = out
	return out


# --- Track set inventory -----------------------------------------------------------------

static func _inventory_key(type: String, length) -> String:
	if (is_marker(type) and not FloorPiece.is_dot(type)) or type in CONNECTOR_TYPES:
		return type
	return "%s-%s" % [type, roundf(float(length) * 1000.0) / 1000.0]


## Messages for pieces and connectors the track set doesn't have enough of.
func inventory_issues(track_set) -> Array:
	if not (track_set is Dictionary):
		return []
	var available := {}
	for p in track_set.get("pieces", []):
		var key := _inventory_key(str(p.get("type", "")), p.get("length", 0))
		var q = p.get("quantity")
		var qty := 1.0 if q == null else float(q)
		if qty == 0.0:
			available[key] = INF
		elif is_finite(qty) and qty > 0.0 and available.get(key, 0.0) != INF:
			available[key] = available.get(key, 0.0) + floorf(qty)
	var used := {}
	var used_order: Array = []
	for p in pieces:
		if FloorPiece.is_dot(p.type) or FloorPiece.is_dots(p.type): # (a curve's dots are the set's own)
			var counts := dot_counts(p)
			for key in counts:
				if not used.has(key):
					used_order.append(key)
				used[key] = used.get(key, 0) + counts[key]
			continue
		if p.type == "arc" or FlexPiece.has(p.type): # made to measure: not in track sets
			continue
		var key := _inventory_key(p.type, p.length)
		if not used.has(key):
			used_order.append(key)
		used[key] = used.get(key, 0) + 1
	var issues: Array = []
	for key in used_order:
		var n: int = used[key]
		var have: float = available.get(key, 0.0)
		if have >= n:
			continue
		var sep: int = key.rfind("-") if not (is_marker(key)) else -1
		var type: String = key if sep == -1 else key.substr(0, sep)
		var label := dot_label(type, float(key.substr(sep + 1))) if FloorPiece.is_dot(type) else "Yellow Marker" if type == "yellow-marker" else "Red Marker" if type == "red-marker" \
			else "%s %s" % [format_length(float(key.substr(sep + 1))), "Straight" if type == "straight" else "White straight (low)" if type == FloorPiece.LOW else "Oval end"]
		issues.append("%s: uses %d, but your track set has %s" % [label, n, "none" if have == 0.0 else str(int(have))])
	var req := connector_requirements()
	for c in [["t-piece", req.t_piece, "T-Piece"], ["forty-five", req.forty_five, "45° Join"],
			["ninety-degree-join", req.ninety_degree_join, "90° Join"], ["straight-join", req.straight_join, "Straight Join"]]:
		if c[1] <= 0:
			continue
		var have: float = available.get(c[0], 0.0)
		if have >= c[1]:
			continue
		issues.append("%s: requires %d, but your track set inventory has %s" % [c[2], c[1], "none" if have == 0.0 else str(int(have))])
	return issues


# --- Snapping ----------------------------------------------------------------------------

func _snap_yellow(p: Dictionary, others: Array) -> Dictionary:
	var c := centre(p)
	var best = null
	for o in others:
		if o.type != "straight" and o.type != "arc":
			continue
		var e := endpoints(o)
		for cand in [[e[0], e[0] - inward(o, e[0]) * MARKER_RADIUS], [e[1], e[1] - inward(o, e[1]) * MARKER_RADIUS]]:
			var dist: float = c.distance_to(cand[1])
			if dist <= SNAP_DISTANCE and (best == null or dist < best.distance):
				best = {"distance": dist, "at": cand[1], "target": cand[0]}
	if best == null:
		return {"x": p.x, "y": p.y, "target": null}
	var pc := to_percent(best.at)
	return {"x": pc.x, "y": pc.y, "target": best.target}


func _snap_red(p: Dictionary, others: Array) -> Dictionary:
	var c := centre(p)
	var best = null
	for o in others:
		if o.type != "oval":
			continue
		var end: Vector2 = endpoints(o)[1]
		var a := deg_to_rad(float(o.rotation))
		var at := end + Vector2(cos(a), sin(a)) * MARKER_RADIUS
		var dist := c.distance_to(at)
		if dist <= SNAP_DISTANCE and (best == null or dist < best.distance):
			best = {"distance": dist, "at": at, "target": end}
	if best == null:
		return {"x": p.x, "y": p.y, "target": null}
	var pc := to_percent(best.at)
	return {"x": pc.x, "y": pc.y, "target": best.target}


## A bot dot lies just off the end of a piece, or DOT_GAP from another dot.
func _snap_dot(p: Dictionary, others: Array) -> Dictionary:
	var c := centre(p)
	var r := marker_radius(p)
	var best = null
	for o in others:
		var spots: Array = []
		if FloorPiece.is_dot(o.type):
			var away := c - centre(o)
			if away.length() > 0.001:
				spots.append([centre(o) + away.normalized() * (r + marker_radius(o) + FloorPiece.DOT_GAP), centre(o)])
		elif o.type in ["straight", "arc", "flex", "low-straight", "oval"]:
			var e := endpoints(o)
			for end in [e[0]] if o.type == "oval" else e:
				spots.append([end - inward(o, end) * (r + FloorPiece.DOT_GAP), end])
		for s in spots:
			var dist: float = c.distance_to(s[0])
			if dist <= FLEX_SNAP and (best == null or dist < best.distance):
				best = {"distance": dist, "at": s[0], "target": s[1]}
	if best == null:
		return {"x": p.x, "y": p.y, "target": null}
	var pc := to_percent(best.at)
	return {"x": pc.x, "y": pc.y, "target": best.target}


func _snap_boundary(p: Dictionary) -> Dictionary:
	var L := safe_length()
	var W := safe_width()
	var c := centre(p)
	if is_marker(p.type):
		var options := [
			[absf(c.y - MARKER_RADIUS), Vector2(c.x, MARKER_RADIUS), Vector2(c.x, 0.0)],
			[absf(W - c.y - MARKER_RADIUS), Vector2(c.x, W - MARKER_RADIUS), Vector2(c.x, W)],
			[absf(c.x - MARKER_RADIUS), Vector2(MARKER_RADIUS, c.y), Vector2(0.0, c.y)],
			[absf(L - c.x - MARKER_RADIUS), Vector2(L - MARKER_RADIUS, c.y), Vector2(L, c.y)],
		]
		var best = null
		for o in options:
			if o[0] <= SNAP_DISTANCE and (best == null or o[0] < best[0]):
				best = o
		if best == null:
			return {"x": p.x, "y": p.y, "target": null}
		var pc := to_percent(best[1])
		return {"x": pc.x, "y": pc.y, "target": best[2]}
	var closest = null
	for e in endpoints(p):
		for o in [[absf(e.y), Vector2(e.x, 0.0)], [absf(W - e.y), Vector2(e.x, W)],
				[absf(e.x), Vector2(0.0, e.y)], [absf(L - e.x), Vector2(L, e.y)]]:
			if o[0] <= SNAP_DISTANCE and (closest == null or o[0] < closest.distance):
				closest = {"distance": o[0], "endpoint": e, "target": o[1]}
	if closest == null:
		return {"x": p.x, "y": p.y, "target": null}
	var pc := to_percent(c + closest.target - closest.endpoint)
	return {"x": pc.x, "y": pc.y, "target": closest.target}


## Where a piece at p's position snaps to among `others` ({x, y} in percent).
func snap_position(p: Dictionary, others: Array) -> Vector2:
	if p.type == "yellow-marker":
		var s := _snap_yellow(p, others)
		if s.target != null:
			return Vector2(s.x, s.y)
		var b := _snap_boundary(p)
		return Vector2(b.x, b.y)
	if p.type == "red-marker":
		var s := _snap_red(p, others)
		return Vector2(s.x, s.y)
	if FloorPiece.is_dot(p.type):
		var s := _snap_dot(p, others)
		return Vector2(s.x, s.y)
	if FlexPiece.has(p.type): # (it goes just where it's put: only its ends snap, as they're drawn)
		return Vector2(p.x, p.y)
	var b := _snap_boundary(p)
	if b.target != null:
		return Vector2(b.x, b.y)
	var mine := endpoints(p)
	var closest = null
	for o in others:
		if has_no_ends(o.type):
			continue
		var theirs := endpoints(o)
		for m in mine:
			for t in theirs:
				var dist: float = m.distance_to(t)
				if dist <= SNAP_DISTANCE and (closest == null or dist < closest.distance):
					closest = {"distance": dist, "moving": m, "target": t}
	if closest == null:
		return Vector2(p.x, p.y)
	return to_percent(centre(p) + closest.target - closest.moving)


## The point a piece is snapping to (metres), for the snap indicator, or null.
func snap_target(p: Dictionary, others: Array):
	if p.type == "yellow-marker":
		return _snap_yellow(p, others).target
	if p.type == "red-marker":
		return _snap_red(p, others).target
	if FloorPiece.is_dot(p.type):
		return _snap_dot(p, others).target
	if FlexPiece.has(p.type):
		return null
	var mine := endpoints(p)
	var closest = null
	for o in others:
		if has_no_ends(o.type):
			continue
		for t in endpoints(o):
			for m in mine:
				var dist: float = m.distance_to(t)
				if dist <= SNAP_DISTANCE and (closest == null or dist < closest.distance):
					closest = {"distance": dist, "target": t}
	if closest != null:
		return closest.target
	return _snap_boundary(p).target


# --- Editing (each records an undo step) -------------------------------------------------

func snapshot() -> Dictionary:
	return {"pieces": pieces.duplicate(true), "measurements": measurements.duplicate(true), "start_line": start_line.duplicate() if start_line is Dictionary else null, "grid": grid.duplicate(true)}


func record_history(state = null) -> void:
	undo_stack.append(state if state != null else snapshot())
	if undo_stack.size() > 200:
		undo_stack.pop_front()
	redo_stack.clear()


func undo() -> bool:
	if undo_stack.is_empty():
		return false
	redo_stack.append(snapshot())
	_restore(undo_stack.pop_back())
	return true


func redo() -> bool:
	if redo_stack.is_empty():
		return false
	undo_stack.append(snapshot())
	_restore(redo_stack.pop_back())
	return true


func _restore(s: Dictionary) -> void:
	pieces = s.pieces.duplicate(true)
	measurements = s.measurements.duplicate(true)
	start_line = s.start_line.duplicate() if s.get("start_line") is Dictionary else null
	grid = s.get("grid", []).duplicate(true)
	touch()


## Adds a piece from the palette at a point (percent), snapped. Returns its id.
func add_piece(source: Dictionary, at: Vector2) -> String:
	var p := {"id": str(source.get("id", "")), "type": str(source.type), "length": float(source.get("length", 0.0)),
		"instanceId": new_instance_id(), "x": at.x, "y": at.y, "rotation": 0.0}
	var s := snap_position(p, pieces)
	p.x = s.x
	p.y = s.y
	record_history()
	pieces.append(p)
	touch()
	return p.instanceId


## Sets a curve's ends (metres) and bend.
func place_arc(p: Dictionary, a: Vector2, b: Vector2, bend: float) -> void:
	var mid := to_percent((a + b) / 2.0)
	p.x = mid.x
	p.y = mid.y
	p.length = a.distance_to(b)
	p.rotation = normalise_rotation(rad_to_deg((b - a).angle()))
	p.bend = ArcPiece.clean_bend(roundf(bend * 1000.0) / 1000.0, p.length)


## Adds a curve between two points (metres). Returns its id ("": too short).
func add_arc(a: Vector2, b: Vector2, bend: float) -> String:
	if a.distance_to(b) < ArcPiece.MIN_LENGTH:
		return ""
	var p := {"id": "arc", "type": "arc", "instanceId": new_instance_id()}
	place_arc(p, a, b, bend)
	record_history()
	pieces.append(p)
	touch()
	return p.instanceId


## Where the end of a curve snaps to: the end of another piece, or the edge of
## the track (metres), or null. `but` is the curve itself.
func snap_end(at: Vector2, but := ""):
	var best = null
	for p in pieces:
		if p.instanceId == but or is_marker(p.type) or has_no_ends(p.type):
			continue
		for e in endpoints(p):
			if at.distance_to(e) <= SNAP_DISTANCE and (best == null or at.distance_to(e) < at.distance_to(best)):
				best = e
	if best != null:
		return best
	for e in [Vector2(at.x, 0.0), Vector2(at.x, safe_width()), Vector2(0.0, at.y), Vector2(safe_length(), at.y)]:
		if at.distance_to(e) <= SNAP_DISTANCE and (best == null or at.distance_to(e) < at.distance_to(best)):
			best = e
	return best


## The bend for a curve from a to b pulled to a point: through the point, or
## the one near it that carries straight on from a piece it joins.
## {bend, smooth}
func arc_bend(a: Vector2, b: Vector2, at: Vector2, but := "") -> Dictionary:
	var bend := ArcPiece.bend_through(a, b, at)
	var best := {"bend": bend, "smooth": false}
	var gap := ArcPiece.SMOOTH_SNAP
	for p in pieces:
		if p.instanceId == but or is_marker(p.type) or has_no_ends(p.type):
			continue
		for e in endpoints(p):
			for at_end in [false, true]:
				if e.distance_to(b if at_end else a) > 0.02:
					continue
				var smooth := ArcPiece.smooth_bend(a, b, inward(p, e), at_end)
				if is_finite(smooth) and absf(smooth - bend) <= gap:
					gap = absf(smooth - bend)
					best = {"bend": smooth, "smooth": true}
	return best


## Puts a flexible barrier or tape through these points (metres). False, and it's
## left as it was, when two are on top of each other or there are too few.
func place_flex(p: Dictionary, at: PackedVector2Array) -> bool:
	var flat := PackedFloat64Array()
	for v in at:
		flat.append_array([v.x, v.y])
	var saved := FlexPiece.saved(p.type, flat, safe_length(), safe_width())
	if saved.is_empty() or saved.pts.size() != at.size() * 2:
		return false
	p.merge(saved, true)
	return true


## Adds one through these points (metres). Returns its id ("": too few points).
func add_flex(type: String, at: PackedVector2Array) -> String:
	var p := {"id": type, "type": type, "instanceId": new_instance_id()}
	if not place_flex(p, at):
		return ""
	record_history()
	pieces.append(p)
	touch()
	return p.instanceId


## Takes out one of its points; the last but one takes the whole piece.
func delete_flex_point(id: String, i: int) -> void:
	var p = find(id)
	if p == null or p.get("locked", false) or not FlexPiece.has(p.type):
		return
	var at := flex_points(p)
	if i < 0 or i >= at.size():
		return
	if at.size() <= 2:
		delete_pieces([id])
		return
	at.remove_at(i)
	var before := snapshot()
	if place_flex(p, at):
		record_history(before)
		touch()


## Where a point of one snaps to (metres), or null: the end of a barrier close by.
## Masking tape lies level, upright or at 45 degrees when it's nearly so from `from`.
func snap_flex(type: String, at: Vector2, from = null, but := ""):
	if type == "tape":
		if from == null or at.distance_to(from) < 0.1:
			return null
		var way: Vector2 = at - from
		var straight := snappedf(way.angle(), PI / 4.0)
		return from + Vector2.from_angle(straight) * way.length() if absf(angle_difference(way.angle(), straight)) <= deg_to_rad(3.0) else null
	var best = null
	for p in pieces:
		if p.instanceId == but or is_marker(p.type) or has_no_ends(p.type):
			continue
		for e in endpoints(p):
			if at.distance_to(e) <= FLEX_SNAP and (best == null or at.distance_to(e) < at.distance_to(best)):
				best = e
	return best


func rotate(ids: Array, direction: int, step: float) -> void:
	var sel := pieces.filter(func(p) -> bool: return ids.has(p.instanceId) and not p.get("locked", false))
	if sel.is_empty():
		return
	record_history()
	if sel.size() == 1:
		sel[0].rotation = normalise_rotation(float(sel[0].rotation) + direction * step)
		touch()
		return
	# Rotate the group about its centre, in metres (the area isn't square).
	var mid := Vector2.ZERO
	for p in sel:
		mid += centre(p)
	mid /= sel.size()
	var a := deg_to_rad(direction * step)
	for p in sel:
		var r := mid + (centre(p) - mid).rotated(a)
		var pc := to_percent(r)
		p.x = pc.x
		p.y = pc.y
		p.rotation = normalise_rotation(float(p.rotation) + direction * step)
	touch()


func set_rotation(id: String, rotation: float) -> void:
	var p = find(id)
	if p == null or p.get("locked", false):
		return
	var next := normalise_rotation(rotation)
	if absf(float(p.rotation) - next) < 0.000001:
		return
	record_history()
	p.rotation = next
	touch()


## Lengths the track set has for this piece's type (ascending).
static func available_lengths(p, track_set) -> Array:
	if p == null or not (track_set is Dictionary):
		return []
	var seen := {}
	for q in track_set.get("pieces", []):
		if str(q.get("type", "")) == p.type:
			var l := float(q.get("length", 0.0))
			if is_finite(l) and l > 0.0:
				seen[l] = true
	var out := seen.keys()
	out.sort()
	return out


func change_length(id: String, direction: int, lengths: Array) -> void:
	var p = find(id)
	if p == null or p.get("locked", false) or (is_marker(p.type) and not FloorPiece.is_dot(p.type)) or FlexPiece.has(p.type) or lengths.is_empty():
		return
	var i := -1
	for k in lengths.size():
		if absf(lengths[k] - float(p.length)) < 0.000001:
			i = k
	var next := clampi(maxi(i, 0) + direction, 0, lengths.size() - 1)
	record_history()
	p.length = lengths[next]
	touch()


## Returns the new pieces' ids.
func duplicate_pieces(ids: Array) -> Array:
	var sel := pieces.filter(func(p) -> bool: return ids.has(p.instanceId) and not p.get("locked", false))
	if sel.is_empty():
		return []
	record_history() # (the website forgets this one)
	var out: Array = []
	for p in sel:
		var q: Dictionary = p.duplicate(true)
		q.instanceId = new_instance_id(p.type)
		q.x = clampf(p.x + 2.0 / safe_length() * 100.0, 0.0, 100.0)
		q.y = clampf(p.y + 2.0 / safe_width() * 100.0, 0.0, 100.0)
		pieces.append(q)
		out.append(q.instanceId)
	touch()
	return out


func toggle_lock(ids: Array) -> void:
	var sel := pieces.filter(func(p) -> bool: return ids.has(p.instanceId))
	if sel.is_empty():
		return
	var unlock := sel.all(func(p) -> bool: return p.get("locked", false))
	record_history()
	for p in sel:
		p.locked = not unlock
	touch()


func delete_pieces(ids: Array) -> bool:
	var gone := pieces.filter(func(p) -> bool: return ids.has(p.instanceId) and not p.get("locked", false))
	if gone.is_empty():
		return false
	record_history()
	pieces = pieces.filter(func(p) -> bool: return not gone.has(p))
	touch()
	return true


## Moves the pieces in `ids` so the anchor piece sits at `at` (percent), then
## snaps the group by the anchor against the other pieces (as the website does).
func move_group(anchor_id: String, ids: Array, at: Vector2) -> void:
	var anchor = find(anchor_id)
	if anchor == null:
		return
	var delta := at - Vector2(anchor.x, anchor.y)
	for p in pieces:
		if ids.has(p.instanceId):
			p.x = clampf(p.x + delta.x, 0.0, 100.0)
			p.y = clampf(p.y + delta.y, 0.0, 100.0)
	var others := pieces.filter(func(p) -> bool: return not ids.has(p.instanceId))
	var s := snap_position(anchor, others)
	var snap_delta := s - Vector2(anchor.x, anchor.y)
	for p in pieces:
		if ids.has(p.instanceId):
			p.x = clampf(p.x + snap_delta.x, 0.0, 100.0)
			p.y = clampf(p.y + snap_delta.y, 0.0, 100.0)
	touch()


func add_measurement(a: Vector2, b: Vector2) -> void:
	record_history()
	measurements.append({"start": a, "end": b, "distance": a.distance_to(b)})
	touch()


func delete_measurement(i: int) -> void:
	if i < 0 or i >= measurements.size():
		return
	record_history()
	measurements.remove_at(i)
	touch()


## Draws the start line from a to b (metres), the way round that agrees with
## the race direction arrow if there is one.
func set_start_line(a: Vector2, b: Vector2) -> void:
	if a.distance_to(b) < 0.2:
		return
	record_history()
	var u := (b - a).normalized()
	if direction_arrow is Dictionary:
		var h := deg_to_rad(float(direction_arrow.rotation))
		if Vector2(-u.y, u.x).dot(Vector2(cos(h), sin(h))) < 0.0:
			var t := a
			a = b
			b = t
	start_line = {"a": a, "b": b}
	touch()


## Cars cross the start line the other way.
func flip_start_line() -> void:
	if start_line == null:
		return
	record_history()
	start_line = {"a": start_line.b, "b": start_line.a}
	touch()


func delete_start_line() -> void:
	if start_line == null:
		return
	record_history()
	start_line = null
	touch()


# The finals grid. Positions are known by their index in it; place 1 is pole.

## The way new grid positions face (degrees): as the cars cross the start
## line, or along the race direction arrow.
func grid_rotation() -> float:
	if start_line != null:
		# A line drawn by hand is rarely quite straight: the grid should be.
		var r := rad_to_deg(start_direction().angle())
		var straight := snappedf(r, 22.5)
		return normalise_rotation(straight if absf(r - straight) <= 4.0 else r)
	return float(direction_arrow.rotation) if direction_arrow is Dictionary else 0.0


func _in_track(p: Vector2) -> bool:
	return p.x >= 0.0 and p.y >= 0.0 and p.x <= safe_length() and p.y <= safe_width()


## Where count positions would go: the first at a point, the rest behind it,
## spacing metres apart. Only those on the track, and 12 in all at most.
func grid_row(at: Vector2, count: int, spacing: float) -> Array:
	var r := grid_rotation()
	var back := -Vector2.from_angle(deg_to_rad(r))
	var out: Array = []
	for i in mini(count, TrackGeometry.MAX_GRID - grid.size()):
		var p := at + back * spacing * i
		if not _in_track(p):
			break
		out.append({"x": p.x, "y": p.y, "rotation": r})
	return out


## Puts the grid back in order (TrackGeometry.grid_order) after a change;
## returns where the positions at these indices are now.
func sort_grid(ids: Array) -> Array:
	var order := TrackGeometry.grid_order(grid)
	var now: Array = order.map(func(i) -> Dictionary: return grid[i])
	grid = now
	touch()
	return ids.map(func(i) -> int: return order.find(i))


## Adds them to the ones already there; returns the new ones' indices.
func place_grid(at: Vector2, count: int, spacing: float) -> Array:
	var row := grid_row(at, count, spacing)
	if row.is_empty():
		return []
	record_history()
	var first := grid.size()
	grid.append_array(row)
	return sort_grid(range(first, grid.size()))


## Moves positions together, as far as the track's edges let all of them.
## No history: the canvas records a drag as one step.
func move_grid(ids: Array, delta: Vector2) -> void:
	for i in ids:
		delta.x = clampf(delta.x, -grid[i].x, safe_length() - grid[i].x)
		delta.y = clampf(delta.y, -grid[i].y, safe_width() - grid[i].y)
	for i in ids:
		grid[i].x += delta.x
		grid[i].y += delta.y
	touch()


## Turns positions as one block about their middle; returns their indices now.
func rotate_grid(ids: Array, degrees: float) -> Array:
	if ids.is_empty():
		return []
	record_history()
	var mid := Vector2.ZERO
	for i in ids:
		mid += Vector2(grid[i].x, grid[i].y) / ids.size()
	for i in ids:
		var p := mid + (Vector2(grid[i].x, grid[i].y) - mid).rotated(deg_to_rad(degrees))
		grid[i] = {"x": p.x, "y": p.y, "rotation": normalise_rotation(grid[i].rotation + degrees)}
	move_grid(ids, Vector2.ZERO)
	for i in ids: # a long row near an edge
		grid[i].x = clampf(grid[i].x, 0.0, safe_length())
		grid[i].y = clampf(grid[i].y, 0.0, safe_width())
	return sort_grid(ids)


## For racing the other way: every position turns round where it is, and
## the order reverses, so pole is at the front again. Returns their indices now.
func flip_grid(ids: Array) -> Array:
	if ids.is_empty():
		return []
	record_history()
	var order := ids.duplicate()
	order.sort()
	var turned := order.map(func(i) -> Dictionary: return {"x": grid[i].x, "y": grid[i].y, "rotation": normalise_rotation(grid[i].rotation + 180.0)})
	turned.reverse()
	for k in order.size():
		grid[order[k]] = turned[k]
	return sort_grid(ids)


func delete_grid(ids: Array) -> void:
	if ids.is_empty():
		return
	record_history()
	var kept: Array = []
	for i in grid.size():
		if not ids.has(i):
			kept.append(grid[i])
	grid = kept
	sort_grid([])


## The way cars cross the start line (a unit vector), or zero without one.
func start_direction() -> Vector2:
	if start_line == null:
		return Vector2.ZERO
	var u: Vector2 = (start_line.b - start_line.a).normalized()
	return Vector2(-u.y, u.x)


## Sets a side's gap (metres, 0 for none) and whether it has pit tables.
func set_margin(side: String, gap: float, pit_tables: bool) -> void:
	if hall_margins == null:
		hall_margins = HallMargins.standard(rostrum)
	hall_margins[side] = {"gap": clampf(gap, 0.0, HallMargins.MAX_GAP), "pitTables": pit_tables}
	touch()


## The wall the crash mats stand at: the end of the straight ("": no mats).
func mats_side() -> String:
	var dir := start_direction()
	if start_line == null and direction_arrow is Dictionary:
		dir = Vector2.from_angle(deg_to_rad(float(direction_arrow.get("rotation", 0.0))))
	return CrashMats.side(rostrum, dir, hall)


## hall_margins, with room for the crash mats.
func real_margins():
	return HallMargins.with_mats(hall_margins, mats_side())


## Moves the track into another hall. The clubs' real ones come at their real
## size, with the track and rostrum where that club has them; changing back gives
## the gaps there were before.
func set_hall(kind: String) -> void:
	if kind != HallKind.CLUB:
		if hall == HallKind.CLUB: # (picked again: made to fit the track as it is now)
			_club_gaps = [hall_margins, rostrum_height]
		hall_margins = HallKind.margins_for(kind, rostrum, safe_length(), safe_width())
		rostrum_height = HallKind.ROSTRUM_HEIGHT[kind]
	elif hall == kind:
		return
	elif not _club_gaps.is_empty():
		hall_margins = _club_gaps[0]
		rostrum_height = _club_gaps[1]
	else:
		hall_margins = HallMargins.standard(rostrum)
		rostrum_height = RostrumStand.STANDARD
	hall = kind
	hall_turned = false
	touch()


## The hall's extents, for HallBoards.
func hall_bounds() -> Dictionary:
	var m := HallMargins.effective(real_margins(), rostrum)
	var deep := HallMargins.WALL_DEPTH
	return {"minX": -m.left.gap - deep, "maxX": safe_length() + m.right.gap + deep, "minZ": -m.top.gap - deep, "maxZ": safe_width() + m.bottom.gap + deep}


## Changes one of the boards on the walls ("info" or "tv"): its "on", "side" or "at".
## Or the timing board in a corner ("timing"): its "on" or "corner".
func set_board(key: String, what: String, value) -> void:
	if hall_boards == null:
		hall_boards = HallBoards.standard(rostrum, hall_bounds())
	hall_boards[key][what] = value
	touch()


## Adds a pit table in the first free place against a wall (the rostrum's
## last): its number, or -1 when there's no room for one.
func add_pit_table() -> int:
	if pit_tables.size() >= PitTables.MOST:
		return -1
	var m := HallMargins.effective(real_margins(), rostrum)
	var others := HallMargins.SIDES.filter(func(s: String) -> bool: return s != rostrum)
	for want: bool in [false, true]: # (best away from a whole row of them)
		for side: String in others:
			if m[side].pitTables == want and _add_on(side, m[side].gap, true):
				return pit_tables.size() - 1
	# By the rostrum, which makes room if it has to.
	for clear: bool in [true, false]:
		if _add_on(rostrum, m[rostrum].gap, clear):
			return pit_tables.size() - 1
	return -1


func _add_on(side: String, gap: float, clear_of_rostrum: bool) -> bool:
	if gap < PitTables.DEEP:
		return false
	var stand := TrackGeometry.rostrum_placement(rostrum, safe_length(), safe_width(), real_margins(), pit_tables, hall)
	var now := PitTables.placed(pit_tables, real_margins(), rostrum, safe_length(), safe_width())
	var level: bool = side in ["top", "bottom"]
	var long := safe_length() if level else safe_width()
	var out: float = gap - PitTables.DEEP / 2.0
	var across := snappedf(-out if side in ["top", "left"] else (safe_width() if level else safe_length()) + out, 0.001)
	for i in int(maxf(0.0, long - PitTables.LONG) / 0.1 + 1e-6) + 1:
		var along := snappedf(PitTables.LONG / 2.0 + i * 0.1, 0.001)
		var t := {"x": along if level else across, "y": across if level else along, "turn": 0 if level else 90}
		if clear_of_rostrum and PitTables.under_rostrum(t, stand, TrackGeometry.STEPS_RUN + PitTables.LANDING):
			continue
		var h := PitTables.half(t)
		if now.any(func(o) -> bool: return absf(o.x - t.x) < h.x + PitTables.half(o).x + 0.049 and absf(o.y - t.y) < h.y + PitTables.half(o).y + 0.05):
			continue
		pit_tables.append(t)
		var moved := TrackGeometry.rostrum_placement(rostrum, safe_length(), safe_width(), real_margins(), pit_tables, hall)
		if pit_tables.any(func(o) -> bool: return PitTables.under_rostrum(o, moved, TrackGeometry.STEPS_RUN)):
			pit_tables.pop_back()
			continue
		touch()
		return true
	return false


## Moves a pit table to the nearest place to there that it fits, to 5 cm.
func move_pit_table(i: int, to: Vector2, turn: int) -> void:
	var t = PitTables.fit({"x": snappedf(to.x, 0.05), "y": snappedf(to.y, 0.05), "turn": turn}, real_margins(), rostrum, safe_length(), safe_width())
	if t != null:
		pit_tables[i] = {"x": snappedf(t.x, 0.001), "y": snappedf(t.y, 0.001), "turn": turn}
		touch()


func remove_pit_table(i: int) -> void:
	pit_tables.remove_at(i)
	touch()


## Where a marshal or spectator point really goes.
func fit_view_point(p: Dictionary) -> Dictionary:
	var stand := TrackGeometry.rostrum_placement(rostrum, safe_length(), safe_width(), real_margins(), pit_tables, hall)
	return ViewPoints.fit(p, hall_bounds(), stand, TrackGeometry.STEPS_RUN)


## Adds one ("marshal" or "spectator"): beside the last of its kind, or by a
## corner of the track away from the rostrum (spectators off it). Its number, or -1: too many.
func add_view_point(kind: String) -> int:
	if view_points.size() >= ViewPoints.MOST:
		return -1
	var first := kind == "marshal"
	var at := Vector2(0.6 if rostrum == "right" or (rostrum != "left" and first) else safe_length() - 0.6,
		(0.6 if first else -0.8) if rostrum == "bottom" or (rostrum != "top" and first) else safe_width() + (-0.6 if first else 0.8))
	for p in view_points:
		if p.kind == kind:
			at = Vector2(p.x + (-1.5 if p.x + 1.5 > safe_length() else 1.5), p.y)
	view_points.append({"x": 0.0, "y": 0.0, "kind": kind})
	move_view_point(view_points.size() - 1, at)
	return view_points.size() - 1


func move_view_point(i: int, to: Vector2) -> void:
	var p := fit_view_point({"x": to.x, "y": to.y, "kind": view_points[i].kind})
	view_points[i] = {"x": snappedf(p.x, 0.01), "y": snappedf(p.y, 0.01), "kind": p.kind}
	touch()


func remove_view_point(i: int) -> void:
	view_points.remove_at(i)
	touch()


# --- Saving ------------------------------------------------------------------------------

## The website's trackDesigns shape (also what the drive and track files read).
func to_dict() -> Dictionary:
	var ms: Array = []
	for m in measurements:
		ms.append({"start": {"x": m.start.x, "y": m.start.y}, "end": {"x": m.end.x, "y": m.end.y}, "distance": m.distance})
	var out := {
		"name": name.strip_edges(),
		"trackLength": safe_length(),
		"trackWidth": safe_width(),
		"rostrum": rostrum,
		"rostrumHeight": rostrum_height,
		"trackSetId": track_set_id,
		"placedPieces": pieces.duplicate(true),
		"measurements": ms,
		"directionArrow": direction_arrow.duplicate() if direction_arrow is Dictionary else null,
		"startLine": {"a": {"x": start_line.a.x, "y": start_line.a.y}, "b": {"x": start_line.b.x, "y": start_line.b.y}} if start_line is Dictionary else null,
		"gridPositions": grid.map(func(g) -> Dictionary: return {"x": snappedf(g.x, 0.001), "y": snappedf(g.y, 0.001), "rotation": g.rotation}),
	}
	if hall != HallKind.CLUB:
		out["hall"] = hall
		if hall_turned:
			out["hallTurned"] = true
	if hall_margins != null:
		out["hallMargins"] = hall_margins.duplicate(true)
	if hall_boards != null:
		out["hallBoards"] = hall_boards.duplicate(true)
	out["pitTables"] = pit_tables.duplicate(true)
	out["viewPoints"] = view_points.duplicate(true)
	if website_id != "":
		out["copiedFrom"] = website_id
	return out


## Loads the website's shape (placedPieces or pieces). Clears history.
func load_dict(d: Dictionary) -> void:
	name = str(d.get("name", "")) if d.get("name") != null else ""
	track_length = float(d.get("trackLength", 12.0)) if d.get("trackLength") != null else 12.0
	track_width = float(d.get("trackWidth", 8.0)) if d.get("trackWidth") != null else 8.0
	rostrum = str(d.get("rostrum", "bottom"))
	if rostrum not in ["top", "bottom", "left", "right"]:
		rostrum = "bottom"
	rostrum_height = RostrumStand.normalise(d.get("rostrumHeight"))
	hall = HallKind.normalise(d.get("hall"))
	hall_turned = hall != HallKind.CLUB and d.get("hallTurned") == true
	_club_gaps = []
	hall_margins = HallMargins.normalise(d.get("hallMargins"))
	hall_boards = HallBoards.normalise(d.get("hallBoards"))
	pit_tables = PitTables.normalise(d.get("pitTables"))
	view_points = ViewPoints.normalise(d.get("viewPoints"))
	track_set_id = str(d.get("trackSetId", "")) if d.get("trackSetId") != null else ""
	var arrow = d.get("directionArrow")
	direction_arrow = null
	if arrow is Dictionary and is_finite(float(arrow.get("x", NAN))) and is_finite(float(arrow.get("y", NAN))):
		direction_arrow = {"x": float(arrow.x), "y": float(arrow.y), "rotation": float(arrow.get("rotation", 0.0))}
	grid = TrackGeometry.clean_grid(d.get("gridPositions"))
	start_line = null
	var line = TrackGeometry.clean_start_line(d.get("startLine"))
	if line != null:
		start_line = {"a": Vector2(line.a.x, line.a.y), "b": Vector2(line.b.x, line.b.y)}
	pieces = []
	var source = d.get("placedPieces", d.get("pieces", []))
	for p in (source if source is Array else []):
		if not (p is Dictionary) or str(p.get("type", "")) not in PIECE_TYPES:
			continue
		var q := {"id": str(p.get("id", "")), "type": str(p.type), "length": float(p.get("length", 0.0)),
			"x": float(p.get("x", 50.0)), "y": float(p.get("y", 50.0)), "rotation": float(p.get("rotation", 0.0)),
			"instanceId": str(p.get("instanceId", "")) if str(p.get("instanceId", "")) != "" else new_instance_id()}
		if FlexPiece.has(q.type):
			q.pts = Array(FlexPiece.clean(p.get("pts")))
			if q.pts.is_empty():
				continue
		if q.type == "arc":
			q.bend = ArcPiece.clean_bend(p.get("bend"), q.length)
		if p.get("locked", false) == true:
			q.locked = true
		pieces.append(q)
	measurements = []
	var ms = d.get("measurements", [])
	for m in (ms if ms is Array else []):
		if not (m is Dictionary) or not (m.get("start") is Dictionary) or not (m.get("end") is Dictionary):
			continue
		var a := Vector2(float(m.start.get("x", NAN)), float(m.start.get("y", NAN)))
		var b := Vector2(float(m.end.get("x", NAN)), float(m.end.get("y", NAN)))
		var dist := float(m.get("distance", NAN))
		if a.is_finite() and b.is_finite() and is_finite(dist):
			measurements.append({"start": a, "end": b, "distance": dist})
	undo_stack.clear()
	redo_stack.clear()
	touch()

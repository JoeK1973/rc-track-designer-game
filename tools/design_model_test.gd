## Checks the designer's model against hand-worked layouts: snapping,
## connectors, picking list, validation, inventory, undo and save/load.
##   godot --path . --headless -s res://tools/design_model_test.gd
extends SceneTree

const DesignModel = preload("res://scripts/designer/design_model.gd")
const HallKind = preload("res://scripts/hall_kind.gd")
const HallMargins = preload("res://scripts/hall_margins.gd")
const TrackGeometry = preload("res://scripts/track_geometry.gd")
const RostrumStand = preload("res://scripts/rostrum_stand.gd")
const ArcPiece = preload("res://scripts/arc_piece.gd")
const FlexPiece = preload("res://scripts/flex_piece.gd")
const FloorPiece = preload("res://scripts/floor_piece.gd")
const PdfExport = preload("res://scripts/designer/pdf_export.gd")
const SharedReplay = preload("res://scripts/shared_replay.gd")
const HallBoards = preload("res://scripts/hall_boards.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const LaneLine = preload("res://scripts/lane_line.gd")
const StartSpots = preload("res://scripts/start_spots.gd")
const TrackColliders = preload("res://scripts/track_colliders.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")

var failures := 0


func _init() -> void:
	_run.call_deferred()


func check(what: String, ok: bool, detail = "") -> void:
	print(("ok    " if ok else "FAIL  ") + what + ("" if ok else "   " + str(detail)))
	if not ok:
		failures += 1


func _run() -> void:
	var m := DesignModel.new()
	m.track_length = 10.0
	m.track_width = 10.0
	# A 2 m straight at the centre, horizontal: ends at x 4 and 6 m.
	var a := m.add_piece({"type": "straight", "length": 2.0}, Vector2(50, 50))
	var ea := m.endpoints(m.find(a))
	check("endpoints", ea[0].is_equal_approx(Vector2(4, 5)) and ea[1].is_equal_approx(Vector2(6, 5)), ea)
	# Drop another 2 m straight 0.2 m past the right end: it snaps end to end.
	var b := m.add_piece({"type": "straight", "length": 2.0}, Vector2(72, 50))
	var pb = m.find(b)
	check("snaps to the end", is_equal_approx(pb.x, 70.0) and is_equal_approx(pb.y, 50.0), [pb.x, pb.y])
	check("straight join", m.connector_requirements().straight_join == 1, m.connector_requirements())
	check("no overlap when touching", m.collisions().is_empty(), m.collisions())
	check("two open ends", m.disconnected_endpoints().size() == 2, m.disconnected_endpoints())
	# Turn b 90° about... set it vertical, hanging down from (6,5): centre (6,6).
	pb.rotation = 90.0
	pb.x = 60.0
	pb.y = 60.0
	m.touch()
	var req := m.connector_requirements()
	check("90° join", req.ninety_degree_join == 1 and req.straight_join == 0, req)
	check("90° only listed when the set has them", not m.picking_list([]).any(func(r) -> bool: return r.key == "ninety-degree-join")
		and m.picking_list(["ninety-degree-join"]).any(func(r) -> bool: return r.key == "ninety-degree-join"))
	pb.rotation = 45.0
	var d := Vector2(cos(deg_to_rad(45.0)), sin(deg_to_rad(45.0)))
	var c := Vector2(6, 5) + d
	pb.x = c.x * 10.0
	pb.y = c.y * 10.0
	m.touch()
	check("45° join", m.connector_requirements().forty_five == 1, m.connector_requirements())
	# Overlap: a straight across the middle of a.
	var x := m.add_piece({"type": "straight", "length": 2.0}, Vector2(45, 40))
	m.find(x).rotation = 90.0
	m.find(x).x = 45.0
	m.find(x).y = 50.0
	m.touch()
	check("crossing pieces collide", m.collisions().has(x) and m.collisions().has(a), m.collisions())
	m.undo()
	check("undo removes it", m.find(x) == null and m.pieces.size() == 2)
	m.redo()
	check("redo brings it back", m.find(x) != null)
	m.delete_pieces([x])
	# Boundary: a straight poking out of the left edge.
	var out := m.add_piece({"type": "straight", "length": 2.0}, Vector2(50, 90))
	var po = m.find(out)
	po.x = 5.0 # centre 0.5 m: start at -0.5 m
	m.touch()
	check("boundary violation", m.boundary_violations().size() == 1 and is_equal_approx(m.boundary_violations()[0].amount, 0.5), m.boundary_violations())
	# Snap to the boundary: drop near the left wall.
	m.delete_pieces([out])
	var w := m.add_piece({"type": "straight", "length": 2.0}, Vector2(12, 90))
	check("snaps to the wall", is_equal_approx(m.find(w).x, 10.0), m.find(w).x)
	check("an end on the wall needs no connection", not m.disconnected_endpoints().any(func(e) -> bool: return e.id == w and e.point.x < 0.5))
	# Yellow marker caps a straight end.
	var before := m.disconnected_endpoints().filter(func(e) -> bool: return e.id == w).size()
	var y := m.add_piece({"type": "yellow-marker", "length": 0.3}, Vector2(22, 90))
	var py = m.find(y)
	check("yellow marker snaps beyond the end", is_equal_approx(py.x, 21.5), [py.x, py.y])
	check("and connects it", m.disconnected_endpoints().filter(func(e) -> bool: return e.id == w).size() == before - 1)
	# Oval with a red marker at its round end.
	var o := m.add_piece({"type": "oval", "length": 1.0}, Vector2(50, 20))
	var r := m.add_piece({"type": "red-marker", "length": 0.3}, Vector2(56, 20))
	check("red marker snaps past the oval end", is_equal_approx(m.find(r).x, 56.5), m.find(r).x)
	check("an oval needs only its open end", m.required_endpoints(m.find(o)).size() == 1)
	# Inventory.
	var set := {"pieces": [{"type": "straight", "length": 2.0, "quantity": 2}, {"type": "oval", "length": 1.0, "quantity": 0},
		{"type": "yellow-marker", "length": 0.3}, {"type": "straight-join", "quantity": 5}]}
	var issues := m.inventory_issues(set)
	check("inventory: 3 straights, 2 in the set; red marker missing; no 45s", issues.size() == 3, issues)
	print("   ", issues)
	var rows := m.picking_list()
	print("   picking: ", rows.map(func(row) -> String: return "%s %d" % [row.label, row.quantity]))
	check("picking list", rows[0].label == "2m Straight" and rows[0].quantity == 3)
	# Group rotation keeps the joint.
	m.load_dict({"trackLength": 12, "trackWidth": 8, "placedPieces": []})
	var g1 := m.add_piece({"type": "straight", "length": 2.0}, Vector2(50, 50))
	var g2 := m.add_piece({"type": "straight", "length": 2.0}, Vector2(68, 50))
	m.rotate([g1, g2], 1, 45.0)
	var e1 := m.endpoints(m.find(g1))
	var e2 := m.endpoints(m.find(g2))
	check("group rotation keeps the joint", e1[1].distance_to(e2[0]) < 0.001, [e1, e2])
	# Save and load round trip.
	m.name = "Test"
	m.add_measurement(Vector2(1, 1), Vector2(4, 5))
	m.direction_arrow = {"x": 50.0, "y": 20.0, "rotation": 45.0}
	var data := m.to_dict()
	var n := DesignModel.new()
	n.load_dict(JSON.parse_string(JSON.stringify(data)))
	check("round trip", n.pieces.size() == 2 and n.measurements.size() == 1 and is_equal_approx(n.measurements[0].distance, 5.0)
		and n.direction_arrow.rotation == 45.0 and n.track_length == 12.0 and n.name == "Test")
	# Margins: kept only once set, and what the hall makes of them.
	# The boards: the same.
	check("no boards until set", not data.has("hallBoards") and n.hall_boards == null)
	m.set_board("tv", "side", "left")
	m.set_board("tv", "at", 0.25)
	m.set_board("info", "on", false)
	m.set_board("timing", "on", true)
	m.set_board("timing", "corner", "bottom left")
	n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	check("boards round trip", n.hall_boards == m.hall_boards and n.hall_boards.tv.side == "left" and not n.hall_boards.info.on, n.hall_boards)
	check("boards reach the sim", TrackLoader.normalise(JSON.parse_string(JSON.stringify(m.to_dict()))).hallBoards.tv.at == 0.25)
	check("so does the timing board", TrackLoader.normalise(JSON.parse_string(JSON.stringify(m.to_dict()))).hallBoards.timing == {"on": true, "corner": "bottom left"})
	# How high the rostrum is.
	check("a rostrum is 1 m high unless it says", TrackLoader.normalise({"pieces": []}).rostrumHeight == 1.0 and data.rostrumHeight == 1.0)
	m.rostrum_height = 1.4
	n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	check("rostrum height round trip", n.rostrum_height == 1.4 and TrackLoader.normalise(JSON.parse_string(JSON.stringify(m.to_dict()))).rostrumHeight == 1.4, n.rostrum_height)
	for bad in [["9", 1.0], [null, 1.0], [NAN, 1.0], [-3, 0.2], [50.0, 2.0], [{}, 1.0], [2, 2.0]]:
		check("tidies a rostrum height of %s" % [bad[0]], is_equal_approx(RostrumStand.normalise(bad[0]), bad[1]), RostrumStand.normalise(bad[0]))
	for h in [0.2, 0.3, 0.5, 1.0, 1.5, 2.0]:
		var all := RostrumStand.treads(h, TrackGeometry.STEPS_RUN)
		check("steps up to %s m: even, on their own floor and level with the deck" % h, is_equal_approx(all[-1].top, h) and all[0].out + all[0].deep / 2.0 <= TrackGeometry.STEPS_RUN + 1e-6
			and h / all.size() <= 0.3 and is_equal_approx(all[-1].out, all[-1].deep / 2.0), all)
		check("staging at %s m keeps its order" % h, RostrumStand.height_at(0.0, h) == 0.0 and RostrumStand.height_at(0.23, h) < RostrumStand.height_at(0.85, h)
			and is_equal_approx(RostrumStand.height_at(1.0, h), h) and is_equal_approx(RostrumStand.height_at(2.0, h), h + 1.0))
	# Which hall it's in.
	check("the club hall unless it says", not data.has("hall") and TrackLoader.normalise({"pieces": []}).hall == "" and TrackLoader.normalise({"pieces": [], "hall": "barn"}).hall == "")
	var was_height: float = m.rostrum_height
	for side in HallMargins.SIDES:
		m.rostrum = side
		m.set_hall(HallKind.FOD)
		n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
		check("hall round trip", n.hall == "fod" and TrackLoader.normalise(JSON.parse_string(JSON.stringify(m.to_dict()))).hall == "fod", n.hall)
		var room := n.hall_bounds()
		var ends := Vector2(room.maxX - room.minX, room.maxZ - room.minZ)
		check("the Forest of Dean hall is its real size with the rostrum at the %s" % side, ends.distance_to(Vector2(25.9, 29.5) if side in ["top", "bottom"] else Vector2(29.5, 25.9)) < 0.02, ends)
		check("no crash mats at the Forest of Dean", m.mats_side() == "" and TrackGeometry.build_track([], m.track_length, m.track_width, null, m.hall_margins, side, null, null, [], m.hall).mats.is_empty())
		# Straight on to the Holbeach one, with that club's own track in it.
		var had := [m.track_length, m.track_width]
		m.track_length = 24.5 if side in ["top", "bottom"] else 12.0
		m.track_width = 12.0 if side in ["top", "bottom"] else 24.5
		m.set_hall(HallKind.HOLBEACH)
		n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
		check("Holbeach round trip", n.hall == "holbeach" and TrackLoader.normalise(JSON.parse_string(JSON.stringify(m.to_dict()))).hall == "holbeach", n.hall)
		room = n.hall_bounds()
		ends = Vector2(room.maxX - room.minX, room.maxZ - room.minZ)
		check("the Holbeach hall is its real size with the rostrum at the %s" % side, ends.distance_to(Vector2(26.07, 14.6) if side in ["top", "bottom"] else Vector2(14.6, 26.07)) < 0.02, ends)
		check("no crash mats at Holbeach", m.mats_side() == "")
		# Its rostrum is between the second and third heaters from the drivers' right.
		var spot := TrackGeometry.rostrum_placement(side, m.track_length, m.track_width, m.real_margins(), [], m.hall)
		var off: float = {"bottom": room.maxX - spot.x, "top": spot.x - room.minX, "left": room.maxZ - spot.y, "right": spot.y - room.minZ}[side]
		check("between the heaters with the rostrum at the %s" % side, off - spot.span / 2.0 > 0.3313 * 26.07 + 0.83 and off + spot.span / 2.0 < 0.5842 * 26.07 - 0.83, [off, spot.span])
		# And the Rug Racers' one.
		m.track_length = 28.0 if side in ["top", "bottom"] else 18.0
		m.track_width = 18.0 if side in ["top", "bottom"] else 28.0
		m.set_hall(HallKind.RUG)
		n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
		check("Rug Racers round trip", n.hall == "rugracers" and TrackLoader.normalise(JSON.parse_string(JSON.stringify(m.to_dict()))).hall == "rugracers", n.hall)
		room = n.hall_bounds()
		ends = Vector2(room.maxX - room.minX, room.maxZ - room.minZ)
		check("the Rug Racers hall is its real size with the rostrum at the %s" % side, ends.distance_to(Vector2(32.31, 25.74) if side in ["top", "bottom"] else Vector2(25.74, 32.31)) < 0.02, ends)
		check("no crash mats at the Rug Racers", m.mats_side() == "")
		check("its rostrum is 8 m long and 1.5 m high", is_equal_approx(TrackGeometry.rostrum_placement(side, m.track_length, m.track_width, m.real_margins(), [], m.hall).span, 8.0) and m.rostrum_height == 1.5)
		# And the Essex Winter Series', where the drivers stand on a balcony.
		m.track_length = 34.0 if side in ["top", "bottom"] else 24.0
		m.track_width = 24.0 if side in ["top", "bottom"] else 34.0
		m.set_hall(HallKind.EWS)
		n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
		check("Essex round trip", n.hall == "ews" and TrackLoader.normalise(JSON.parse_string(JSON.stringify(m.to_dict()))).hall == "ews", n.hall)
		room = n.hall_bounds()
		ends = Vector2(room.maxX - room.minX, room.maxZ - room.minZ)
		check("the Essex hall is its real size with the rostrum at the %s" % side, ends.distance_to(Vector2(36.19, 47.44) if side in ["top", "bottom"] else Vector2(47.44, 36.19)) < 0.02, ends)
		check("no crash mats at Essex", m.mats_side() == "")
		spot = TrackGeometry.rostrum_placement(side, m.track_length, m.track_width, m.real_margins(), [], m.hall)
		off = {"bottom": spot.y - room.maxZ, "top": room.minZ - spot.y, "left": room.minX - spot.x, "right": spot.x - room.maxX}[side]
		check("its drivers stand on the balcony, over the wall", absf(off - 0.6) < 0.01 and is_equal_approx(spot.span, 10.0) and HallKind.deck(m.hall, m.rostrum_height) == 3.08 and HallKind.deck("", 1.2) == 1.2, [off, spot.span])
		# And the Kettering club's, where they stand on low boxes.
		m.track_length = 20.0 if side in ["top", "bottom"] else 12.0
		m.track_width = 12.0 if side in ["top", "bottom"] else 20.0
		m.set_hall(HallKind.KETTERING)
		n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
		check("Kettering round trip", n.hall == "kettering" and TrackLoader.normalise(JSON.parse_string(JSON.stringify(m.to_dict()))).hall == "kettering", n.hall)
		room = n.hall_bounds()
		ends = Vector2(room.maxX - room.minX, room.maxZ - room.minZ)
		check("the Kettering hall is its real size with the rostrum at the %s" % side, ends.distance_to(Vector2(21.18, 14.75) if side in ["top", "bottom"] else Vector2(14.75, 21.18)) < 0.02, ends)
		check("no crash mats at Kettering", m.mats_side() == "")
		check("its rostrum is 6 m long and 30 cm high", is_equal_approx(TrackGeometry.rostrum_placement(side, m.track_length, m.track_width, m.real_margins(), [], m.hall).span, 6.0) and is_equal_approx(m.rostrum_height, 0.3) and is_equal_approx(n.rostrum_height, 0.3), [m.rostrum_height, n.rostrum_height])
		# And the sports hall at Crewe, with the pits behind the drivers.
		m.track_length = 30.0 if side in ["top", "bottom"] else 14.0
		m.track_width = 14.0 if side in ["top", "bottom"] else 30.0
		m.set_hall(HallKind.CREWE)
		n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
		check("Crewe round trip", n.hall == "crewe" and TrackLoader.normalise(JSON.parse_string(JSON.stringify(m.to_dict()))).hall == "crewe", n.hall)
		m.hall_turned = true
		n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
		check("which way round the drivers stand is kept", n.hall_turned and n.to_dict().get("hallTurned") == true)
		m.set_hall(HallKind.CREWE)
		check("and put back when the hall is changed", not m.hall_turned and not m.to_dict().has("hallTurned"))
		room = n.hall_bounds()
		ends = Vector2(room.maxX - room.minX, room.maxZ - room.minZ)
		check("the hall at Crewe is its real size with the rostrum at the %s" % side, ends.distance_to(Vector2(34.05, 24.45) if side in ["top", "bottom"] else Vector2(24.45, 34.05)) < 0.02, ends)
		check("no crash mats at Crewe", m.mats_side() == "")
		spot = TrackGeometry.rostrum_placement(side, m.track_length, m.track_width, m.real_margins(), [], m.hall)
		check("its rostrum is 8.5 m long, with room behind it for the pits", is_equal_approx(spot.span, 8.5) and m.real_margins()[side].gap > 8.0 and m.real_margins()[side].pitTables, spot)
		# And the Stoke club's, with the pits at the end on the drivers' left.
		m.track_length = 25.0 if side in ["top", "bottom"] else 16.0
		m.track_width = 16.0 if side in ["top", "bottom"] else 25.0
		m.set_hall(HallKind.STOKE)
		n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
		check("Stoke round trip", n.hall == "stoke" and TrackLoader.normalise(JSON.parse_string(JSON.stringify(m.to_dict()))).hall == "stoke", n.hall)
		room = n.hall_bounds()
		ends = Vector2(room.maxX - room.minX, room.maxZ - room.minZ)
		check("the Stoke hall is its real size with the rostrum at the %s" % side, ends.distance_to(Vector2(40.0, 18.17) if side in ["top", "bottom"] else Vector2(18.17, 40.0)) < 0.02, ends)
		check("no crash mats at Stoke", m.mats_side() == "")
		spot = TrackGeometry.rostrum_placement(side, m.track_length, m.track_width, m.real_margins(), [], m.hall)
		var pits: Dictionary = m.real_margins()[HallKind.LEFT_OF[side]]
		check("its rostrum is 6 m long, with the pits on the drivers' left", is_equal_approx(spot.span, 6.0) and pits.gap > 11.0 and pits.pitTables, [spot, pits])
		# And the St Austell club's, with the pits facing the drivers.
		m.track_length = 16.0 if side in ["top", "bottom"] else 12.0
		m.track_width = 12.0 if side in ["top", "bottom"] else 16.0
		m.set_hall(HallKind.ST_AUSTELL)
		n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
		check("St Austell round trip", n.hall == "staustell" and TrackLoader.normalise(JSON.parse_string(JSON.stringify(m.to_dict()))).hall == "staustell", n.hall)
		room = n.hall_bounds()
		ends = Vector2(room.maxX - room.minX, room.maxZ - room.minZ)
		check("the St Austell hall is its real size with the rostrum at the %s" % side, ends.distance_to(Vector2(16.6, 16.6)) < 0.02, ends)
		check("no crash mats at St Austell", m.mats_side() == "")
		spot = TrackGeometry.rostrum_placement(side, m.track_length, m.track_width, m.real_margins(), [], m.hall)
		pits = m.real_margins()[HallMargins.OPPOSITE[side]]
		check("its rostrum is 4.1 m long and 75 cm high, with the pits facing it", is_equal_approx(spot.span, 4.1) and is_equal_approx(m.rostrum_height, 0.75) and pits.gap > 2.0 and pits.pitTables, [spot, pits])
		# And the Ulster Model Car Club's, whose track all but fills it.
		m.track_length = 27.0 if side in ["top", "bottom"] else 14.3
		m.track_width = 14.3 if side in ["top", "bottom"] else 27.0
		m.set_hall(HallKind.UMCC)
		n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
		check("UMCC round trip", n.hall == "umcc" and TrackLoader.normalise(JSON.parse_string(JSON.stringify(m.to_dict()))).hall == "umcc", n.hall)
		room = n.hall_bounds()
		ends = Vector2(room.maxX - room.minX, room.maxZ - room.minZ)
		check("the UMCC hall is its real size with the rostrum at the %s" % side, ends.distance_to(Vector2(27.88, 16.63) if side in ["top", "bottom"] else Vector2(16.63, 27.88)) < 0.02, ends)
		check("no crash mats at UMCC", m.mats_side() == "")
		spot = TrackGeometry.rostrum_placement(side, m.track_length, m.track_width, m.real_margins(), [], m.hall)
		off = {"bottom": room.maxX - spot.x, "top": spot.x - room.minX, "left": room.maxZ - spot.y, "right": spot.y - room.minZ}[side]
		check("its stage is where the club's is, 1 m high", absf(off - 27.88 * 0.444) < 0.02 and is_equal_approx(m.rostrum_height, 1.0), [off, m.rostrum_height, spot.span])
		m.track_length = had[0]
		m.track_width = had[1]
		m.set_hall(HallKind.CLUB)
		check("the mats are still at Frome", m.mats_side() != "")
		check("and back to the gaps it had", m.hall_margins == null and m.rostrum_height == was_height and not m.to_dict().has("hall"))
	var small := HallKind.fod_margins("bottom", 60.0, 40.0)
	check("a track too big for it still has a hall", small.bottom.gap >= HallMargins.ROSTRUM_ROOM and small.left.gap == 0.0 and small.top.gap == 0.0, small)
	n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	check("no margins until set", not data.has("hallMargins") and n.hall_margins == null)
	m.hall_margins = HallMargins.none()
	m.rostrum = "left"
	m.set_margin("top", 1.0, true)
	m.set_margin("right", 2.0, true)
	n.load_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	check("margins round trip", n.hall_margins == m.hall_margins, n.hall_margins)
	var loaded: Dictionary = TrackLoader.normalise(JSON.parse_string(JSON.stringify(m.to_dict())))
	var real := HallMargins.effective(loaded.hallMargins, "left")
	check("a 0 m rostrum side still fits the rostrum", real.left.gap == HallMargins.ROSTRUM_ROOM and real.bottom.gap == 0.0, real)
	check("40 cm between the track and the rostrum", absf(-TrackGeometry.rostrum_placement("left", 12.0, 8.0, HallMargins.none()).x - TrackGeometry.ROSTRUM_FRONT - 0.4) < 1e-6)
	check("tables only where they fit", real.right.pitTables and not real.top.pitTables and not real.left.pitTables, real)
	for side in HallMargins.SIDES:
		for size in [Vector2(12, 8), Vector2(3, 2), Vector2(1, 1), Vector2(50, 10)]:
			var stand: Dictionary = TrackGeometry.rostrum_placement(side, size.x, size.y, HallMargins.none())
			var front := Vector2(stand.x, stand.y) + Vector2(cos(stand.facing), sin(stand.facing)) * 0.665
			check("rostrum at the %s of %s is off the track" % [side, size], not Rect2(Vector2.ZERO, size).has_point(front), front)
			var along: float = stand.x if side in ["top", "bottom"] else stand.y
			var across: float = size.x if side in ["top", "bottom"] else size.y
			var half: float = stand.span / 2.0 + TrackGeometry.STEPS_RUN
			var spare := maxf(0.0, HallMargins.MIN_HALL - across) / 2.0
			check("both sets of steps fit at the %s of %s" % [side, size], along - half >= -spare and along + half <= across + spare, [along, half])
	var tight := TrackGeometry.build_track([], 12.0, 8.0, null, HallMargins.none(), "left")
	check("the fence is the wall where there's no gap", TrackGeometry.clearance_at(6.0, 0.1, tight.segments, tight.circles) < 0.101)
	# The start line: drawn across a 1.5 m lane between two 6 m straights.
	var sl := DesignModel.new()
	sl.track_length = 10.0
	sl.track_width = 10.0
	sl.add_piece({"type": "straight", "length": 6.0}, Vector2(50, 40))
	sl.add_piece({"type": "straight", "length": 6.0}, Vector2(50, 55))
	sl.direction_arrow = {"x": 50.0, "y": 47.5, "rotation": 0.0}
	sl.set_start_line(Vector2(6, 4), Vector2(6, 5.5))
	check("the start line agrees with the arrow", sl.start_direction().is_equal_approx(Vector2(1, 0)), sl.start_direction())
	sl.flip_start_line()
	check("flip", sl.start_direction().is_equal_approx(Vector2(-1, 0)), sl.start_direction())
	sl.undo()
	check("undo the flip", sl.start_direction().is_equal_approx(Vector2(1, 0)), sl.start_direction())
	var saved: Dictionary = JSON.parse_string(JSON.stringify(sl.to_dict()))
	var back := DesignModel.new()
	back.load_dict(saved)
	check("start line round trip", back.start_line != null and back.start_line.a == sl.start_line.a and back.start_line.b == sl.start_line.b, saved.get("startLine"))
	var t: Dictionary = TrackLoader.normalise(saved)
	var lb := TrackGeometry.build_track(t.pieces, 10.0, 10.0, t.directionArrow, null, "bottom", t.startLine)
	check("timing line from pipe to pipe", lb.has_start_line and absf(lb.line_ax - 6.0) < 0.01 and absf(minf(lb.line_ay, lb.line_by) - 4.0) < 0.15 and absf(maxf(lb.line_ay, lb.line_by) - 5.5) < 0.15 and lb.line_dx > 0.99,
		[lb.line_ax, lb.line_ay, lb.line_bx, lb.line_by, lb.line_dx])
	check("practice starts in the front row", absf(lb.start_x - (6.0 - 0.1 - StartSpots.CAR_LENGTH / 2.0)) < 0.01 and absf(lb.start_y - 4.75) < 0.05 and absf(lb.start_heading) < 0.01,
		[lb.start_x, lb.start_y, lb.start_heading])
	var lane := LaneLine.new()
	lane.build(lb.segments, lb.circles, 10.0, 10.0)
	var spots: Array = StartSpots.queue_poses(lane, lb, 6)
	var noses: Array = []
	var ok_rows := true
	for i in 6:
		var p: Dictionary = spots[i]
		var nose: float = p.x + StartSpots.CAR_LENGTH / 2.0
		noses.append(snappedf(nose, 0.01))
		var want: float = 6.0 - 0.1 - (0.0 if i < 3 else StartSpots.CAR_LENGTH + 0.1)
		ok_rows = ok_rows and absf(nose - want) < 0.03 and absf(p.heading) < 0.05 and p.y > 4.1 and p.y < 5.4
	check("two rows of three: 10 cm behind the line, then 10 cm behind them", ok_rows, [noses, spots])
	var ys := [spots[0].y, spots[1].y, spots[2].y]
	ys.sort()
	check("side by side, 20 cm cars clear of each other", ys[1] - ys[0] > 0.2 and ys[2] - ys[1] > 0.2, ys)
	var no_line := TrackGeometry.build_track(t.pieces, 10.0, 10.0, null, null, "bottom", null)
	check("no line, no timing", not no_line.has_start_line)
	# The finals grid: in the same lane, racing towards +x.
	check("a row of four", sl.place_grid(Vector2(5, 4.75), 4, 1.1) == [0, 1, 2, 3] and is_equal_approx(sl.grid[3].x, 1.7) and sl.grid[3].rotation == 0.0, sl.grid)
	var placed_grid: Array = sl.grid.duplicate(true)
	sl.flip_grid(range(4))
	check("flipped: same places, turned round, pole at the other end", is_equal_approx(sl.grid[0].x, 1.7) and is_equal_approx(sl.grid[3].x, 5.0) and sl.grid[0].rotation == 180.0, sl.grid)
	sl.undo()
	check("undo the grid flip", sl.grid == placed_grid, sl.grid)
	sl.rotate_grid([0, 1], 90.0)
	check("two turn as one block", is_equal_approx(sl.grid[0].x, 4.45) and is_equal_approx(sl.grid[0].y, 5.3) and is_equal_approx(sl.grid[1].y, 4.2) and sl.grid[0].rotation == 90.0, sl.grid)
	sl.undo()
	sl.move_grid([0, 3], Vector2(-5, 0))
	check("a move stops at the edge, together", is_equal_approx(sl.grid[3].x, 0.0) and is_equal_approx(sl.grid[0].x, 3.3), sl.grid)
	sl.grid = placed_grid.duplicate(true)
	sl.delete_grid([1])
	check("delete renumbers", sl.grid.size() == 3 and is_equal_approx(sl.grid[1].x, 2.8), sl.grid)
	sl.undo()
	# A second row alongside, half a space back: the two take turns.
	sl.grid = []
	sl.place_grid(Vector2(7, 4.4), 3, 2.5)
	var second := sl.place_grid(Vector2(5.75, 5.1), 3, 2.5)
	check("two staggered rows number front to back", second == [1, 3, 5] and sl.grid.map(func(p): return snappedf(p.x, 0.01)) == [7.0, 5.75, 4.5, 3.25, 2.0, 0.75], [second, sl.grid])
	check("flipping both rows keeps that", sl.flip_grid([1, 3, 5]).size() == 3 and sl.flip_grid(range(6)).size() == 6)
	sl.undo()
	sl.undo()
	sl.flip_grid(range(6))
	check("flipped, the back one is pole", is_equal_approx(sl.grid[0].x, 0.75) and is_equal_approx(sl.grid[5].x, 7.0), sl.grid)
	check("level ones keep their order", TrackGeometry.grid_order([{"x": 5.0, "y": 1.0, "rotation": 0.0}, {"x": 3.0, "y": 1.0, "rotation": 0.0}, {"x": 5.02, "y": 2.0, "rotation": 0.0}, {"x": 2.97, "y": 2.0, "rotation": 0.0}]) == [0, 2, 1, 3])
	sl.grid = placed_grid.duplicate(true)
	sl.place_grid(Vector2(9.9, 9), 12, 0.5)
	check("twelve at most", sl.grid.size() == 12, sl.grid.size())
	sl.undo()
	check("only on the track", sl.place_grid(Vector2(1, 9), 5, 0.8).size() == 2)
	sl.undo()
	var gsaved: Dictionary = JSON.parse_string(JSON.stringify(sl.to_dict()))
	back.load_dict(gsaved)
	check("grid round trip", back.grid.size() == 4 and is_equal_approx(back.grid[3].x, sl.grid[3].x) and is_equal_approx(back.grid[1].y, 4.75), back.grid)
	var gt: Dictionary = TrackLoader.normalise(gsaved)
	var gb := TrackGeometry.build_track(gt.pieces, 10.0, 10.0, gt.directionArrow, null, "bottom", gt.startLine, gt.gridPositions)
	var glane := LaneLine.new()
	glane.build(gb.segments, gb.circles, 10.0, 10.0)
	var finals: Array = StartSpots.grid_poses(glane, gb, 3)
	check("finals start from the grid, pole first", finals.size() == 3 and is_equal_approx(finals[0].x, 5.0) and is_equal_approx(finals[2].x, 2.8) and is_equal_approx(finals[0].y, 4.75), finals)
	finals = StartSpots.grid_poses(glane, gb, 5)
	check("one car too many lines up behind the last", finals.size() == 5 and absf(finals[4].x - 0.6) < 0.06, finals)
	finals = StartSpots.grid_poses(glane, gb, 10)
	var clear := finals.size() in [0, 10]
	for i in finals.size():
		for j in i:
			clear = clear and Vector2(finals[i].x, finals[i].y).distance_to(Vector2(finals[j].x, finals[j].y)) > 0.4
	check("never two cars in one place", clear, finals)
	check("a bad grid is ignored", TrackGeometry.clean_grid([{"x": 1}, 5, {"x": 1, "y": 2}]).size() == 1 and TrackGeometry.clean_grid("no").is_empty())
	check("format_length", DesignModel.format_length(0.3) == "30cm" and DesignModel.format_length(2.5) == "2.5m" and DesignModel.format_length(1.0) == "1m",
		[DesignModel.format_length(0.3), DesignModel.format_length(2.5), DesignModel.format_length(1.0)])
	_curve_checks()
	_flex_checks()
	print("%d failure%s" % [failures, "" if failures == 1 else "s"])
	quit(1 if failures > 0 else 0)


## Curves: a line between two points, bent by a third.
func _curve_checks() -> void:
	var m := DesignModel.new()
	m.track_length = 20.0
	m.track_width = 10.0
	# Two 4 m straights at right angles, their near ends at (8, 3) and (10, 5).
	var one := m.find(m.add_piece({"type": "straight", "length": 4.0}, Vector2(30, 30))) as Dictionary
	var two := m.find(m.add_piece({"type": "straight", "length": 4.0}, Vector2(50, 60))) as Dictionary
	two.rotation = 90.0
	two.x = 50.0
	two.y = 70.0
	m.touch()
	check("curve end snaps to a piece", m.snap_end(Vector2(8.2, 3.1)) == Vector2(8, 3), m.snap_end(Vector2(8.2, 3.1)))
	check("curve end snaps to the edge", m.snap_end(Vector2(14, 0.2)) == Vector2(14, 0) and m.snap_end(Vector2(14, 4)) == null)
	var a := Vector2(8, 3)
	var b := Vector2(10, 5)
	var through := Vector2(9.3, 3.5)
	var free := ArcPiece.bend_through(a, b, through)
	var off := INF
	var path := ArcPiece.path(a, b, free)
	for i in path.size() - 1:
		off = minf(off, through.distance_to(DesignModel.nearest_on_segment(through, path[i], path[i + 1])))
	check("goes through the third point", off < 0.004, off)
	# The quarter circle from one to the other: 2 m radius.
	var quarter := 2.0 - sqrt(2.0)
	var pulled := m.arc_bend(a, b, Vector2(9.0, 4.0) + Vector2(1, -1).normalized() * (quarter + 0.03))
	check("snaps to a smooth join", pulled.smooth and absf(absf(pulled.bend) - quarter) < 0.001, pulled)
	check("bent away from it, it doesn't", not m.arc_bend(a, b, Vector2(9.2, 3.8)).smooth)
	var before := m.pieces.size()
	var id := m.add_arc(a, b, pulled.bend)
	var c := m.find(id) as Dictionary
	check("true length", is_equal_approx(DesignModel.piece_length(c), 3.14), DesignModel.piece_length(c))
	check("ends stay put", m.endpoints(c)[0].distance_to(a) < 1e-4 and m.endpoints(c)[1].distance_to(b) < 1e-4, m.endpoints(c))
	check("two straight joins", m.connector_requirements().straight_join == 2, m.connector_requirements())
	check("joined, clear of the others", m.collisions().is_empty() and m.disconnected_endpoints().size() == 2, [m.collisions(), m.disconnected_endpoints()])
	check("in the picking list, not the inventory", m.picking_list().any(func(r) -> bool: return r.label == "3.14m Curve" and r.quantity == 1)
		and not m.inventory_issues({"pieces": []}).any(func(t) -> bool: return t.contains("Curve") or t.contains("Oval")), m.inventory_issues({"pieces": []}))
	check("too short is refused", m.add_arc(a, a + Vector2(0.1, 0), 0.0) == "")
	m.undo()
	check("undo", m.pieces.size() == before)
	m.redo()
	c = m.find(id)
	# A straight across the bow of the curve, but clear of the line between its ends.
	var bow := m.find(m.add_piece({"type": "straight", "length": 0.5}, Vector2(47, 35))) as Dictionary
	bow.x = 9.414 / 20.0 * 100.0
	bow.y = 35.86
	m.touch()
	check("overlap is with the curve", m.collisions().has(id), m.collisions())
	m.delete_pieces([bow.instanceId])
	# Saving, the physics, and the way through an online room.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(m.to_dict()))
	var back := DesignModel.new()
	back.load_dict(saved)
	check("round trip", is_equal_approx(back.find(id).bend, c.bend) and is_equal_approx(back.find(id).length, c.length))
	var t: Dictionary = TrackLoader.normalise(saved)
	var built := TrackGeometry.build_track(t.pieces, 20.0, 10.0, null)
	check("a quarter turn is about 15 short barriers", built.pipes.size() in [17, 18] and built.segment_count() > built.pipes.size(), [built.pipes.size(), built.segment_count()])
	check("the middle of the curve is solid", TrackGeometry.clearance_at(9.4142, 3.5858, built.segments, built.circles) < 0.0
		and TrackGeometry.clearance_at(9.0, 4.0, built.segments, built.circles) > 0.3)
	var sent: Array = JSON.parse_string(JSON.stringify(ArcPiece.for_room(t.pieces, 20.0, 10.0)))
	var old := TrackGeometry.build_track(sent, 20.0, 10.0, null) # an older version: just straights
	var worst := 0.0
	for i in built.segments.size():
		worst = maxf(worst, absf(built.segments[i] - old.segments[i]))
	check("older versions get the same barriers", old.segments.size() == built.segments.size() and worst < 1e-9 and sent.all(func(p) -> bool: return p.type == "straight"), worst)
	var got: Dictionary = TrackLoader.normalise({"pieces": sent, "trackLength": 20.0, "trackWidth": 10.0})
	check("newer ones get the curve", got.pieces.size() == 3 and got.pieces[2].type == "arc" and got.pieces[2].bend == t.pieces[2].bend, got.pieces)
	check("a bad bend is harmless", ArcPiece.clean_bend("x", 2.0) == 0.0 and ArcPiece.clean_bend(NAN, 2.0) == 0.0 and ArcPiece.clean_bend(9.0, 2.0) == 1.0)


## Every class rides over a flexible barrier, slowly and quickly, and stays on its wheels.
func _ride_checks() -> void:
	var strip := TrackColliders.new(PackedFloat64Array(), PackedFloat64Array(), PackedFloat64Array(), PackedFloat64Array([5.0, -9.0, 5.0, 0.0, 5.0, 0.0, 5.0, 9.0]))
	for cls: String in CarPhysics.SPEED_CLASSES:
		if CarPhysics.car_of(cls) in CarSetup.BIG:
			continue
		var setup = CarSetup.derive(CarSetup.baseline(cls))
		for way in [0.0, PI / 4.0, PI * 0.39]:
			for speed in [0.5, 5.0, 9.5]: # (from 10 or so a front-wheel drive car can land on its roof, by luck)
				var c := CarPhysics.create_state(5.0 - 0.5 * cos(way), -0.5 * sin(way), way)
				CarPhysics.step_car(c, 0.2, 0.0, 0.0, cls, 0.002, strip, setup)
				c.vx = cos(way) * speed
				c.vy = sin(way) * speed
				c.wheelSpin = speed
				var least := 1.0
				var over := 0.0 # how far across it got: a car that spins once it's over can come back
				for i in 750:
					CarPhysics.step_car(c, 0.35, 0.0, 0.0, cls, 0.002, strip, setup)
					least = minf(least, c.upright)
					over = maxf(over, c.x)
				check("%s rides over at %s m/s, %d degrees" % [cls, speed, roundi(rad_to_deg(way))], over > 5.2 and least > 0.6 and c.upright > 0.98, [over, least, c.upright])


## Low white straights, bot dots, and curves of them.
func _flat_checks(out: Dictionary) -> void:
	var ring := PackedFloat64Array()
	for i in 9:
		ring.append_array([5.0 + 2.0 * cos(i * PI / 4.0), 5.0 + 2.0 * sin(i * PI / 4.0)])
	var shapes := [PackedFloat64Array([1, 1, 4, 1]), ring, ring.slice(0, 10), PackedFloat64Array([1, 1, 6, 1.2, 6.6, 1.5, 6.8, 2.2, 6.4, 3, 2, 3.1]),
		PackedFloat64Array([1, 1, 5, 5, 5, 1, 1, 5]), PackedFloat64Array([1, 1, 1.1, 1]), PackedFloat64Array([2, 2, 2.3, 2, 2.3, 2.1, 2, 2.1])]
	for s: PackedFloat64Array in shapes:
		var line := FlexPiece.run("orange-dots", s)
		var at := FloorPiece.along(line)
		out.dots.append({"pts": Array(s), "dots": Array(at)})
		var nearest := INF
		var furthest := 0.0
		for i in range(0, at.size(), 2):
			for k in range(0, i, 2):
				nearest = minf(nearest, Vector2(at[i] - at[k], at[i + 1] - at[k + 1]).length())
			if i > 0:
				furthest = maxf(furthest, absf(Vector2(at[i] - at[i - 2], at[i + 1] - at[i - 1]).length() - 0.26))
		check("no dot lies on another", nearest > 0.2499, nearest)
		if s != shapes[4] and s != shapes[6]: # (those cross, or come back beside themselves)
			check("10 mm between each and the next", furthest < 1e-5, furthest)
	check("a 3 m line takes 12", FloorPiece.along(PackedFloat64Array([1, 1, 4, 1])).size() / 2 == 12)
	check("a ring isn't closed with one on top of the first", FloorPiece.along(FlexPiece.run("orange-dots", ring)).size() / 2 == 48, FloorPiece.along(FlexPiece.run("orange-dots", ring)).size() / 2)
	# In the designer.
	var m := DesignModel.new()
	m.track_length = 20.0
	m.track_width = 10.0
	m.add_piece({"type": "low-straight", "length": 2.0}, Vector2(50, 50))
	var low: Dictionary = m.pieces[-1]
	var big := m.find(m.add_piece({"type": "orange-dot", "length": 0.3}, Vector2(56.2, 50.3))) as Dictionary
	check("a dot goes just off the end of a low straight", m.centre(big).distance_to(Vector2(11.16, 5.0)) < 1e-6, m.centre(big))
	var small := m.find(m.add_piece({"type": "green-dot", "length": 0.25}, Vector2(57.4, 50.1))) as Dictionary
	check("and 10 mm from another", absf(m.centre(small).distance_to(m.centre(big)) - 0.285) < 1e-6, m.centre(small).distance_to(m.centre(big)))
	var alone := m.find(m.add_piece({"type": "green-dot", "length": 0.25}, Vector2(30, 30))) as Dictionary
	check("elsewhere it stays where it's put", m.centre(alone).distance_to(Vector2(6, 3)) < 1e-6)
	var curve := m.add_flex("orange-dots", PackedVector2Array([Vector2(3, 7), Vector2(4.5, 6), Vector2(6, 7)]))
	var many := m.dots(m.find(curve)).size()
	check("a curve has its dots", many > 12 and m.flex_note(m.find(curve)) == "%d dots" % many, many)
	check("nothing to join, no overlaps, all on the track", m.disconnected_endpoints().is_empty() and m.collisions().is_empty() and m.boundary_violations().is_empty() and m.connection_nodes().is_empty())
	var count := func(label: String) -> int:
		for r in m.picking_list():
			if r.label == label:
				return r.quantity
		return 0
	check("in the picking list, a curve as its dots", count.call("2m White straight (low)") == 1 and count.call("300mm Orange dot") == 1 and count.call("250mm Orange dot") == many and count.call("250mm Green dot") == 2, m.picking_list())
	var set := {"pieces": [{"type": "low-straight", "length": 2.0, "quantity": 1}, {"type": "orange-dot", "length": 0.3, "quantity": 0}, {"type": "orange-dot", "length": 0.25, "quantity": many}, {"type": "green-dot", "length": 0.25, "quantity": 2}]}
	check("a set with enough has nothing to say", m.inventory_issues(set).is_empty(), m.inventory_issues(set))
	set.pieces[2].quantity = many - 1
	set.pieces.remove_at(0)
	check("one without says so", m.inventory_issues(set) == ["2m White straight (low): uses 1, but your track set has none", "250mm Orange dot: uses %d, but your track set has %d" % [many, many - 1]], m.inventory_issues(set))
	m.change_length(alone.instanceId, 1, DesignModel.available_lengths(alone, {"pieces": [{"type": "green-dot", "length": 0.25}, {"type": "green-dot", "length": 0.3}]}))
	check("a dot can be made the bigger size", is_equal_approx(m.find(alone.instanceId).length, 0.3))
	m.find(alone.instanceId).x = 0.5
	m.touch()
	check("a dot over the edge is noticed", m.boundary_violations().size() == 1 and absf(m.boundary_violations()[0].amount - 0.05) < 1e-6, m.boundary_violations())
	alone = m.find(alone.instanceId)
	alone.x = 30.0
	m.add_piece({"type": "straight", "length": 2.0}, Vector2(45.5, 60))
	var barrier: Dictionary = m.pieces[-1]
	barrier.x = 40.0
	barrier.y = 50.0
	m.touch()
	check("a barrier's end that a low straight carries on from is joined", m.disconnected_endpoints().size() == 1, m.disconnected_endpoints())
	# Saving, the physics, and the way through an online room.
	var t: Dictionary = TrackLoader.normalise(JSON.parse_string(JSON.stringify(m.to_dict())))
	check("saved and read", t.pieces.size() == m.pieces.size(), t.pieces)
	var built := TrackGeometry.build_track(t.pieces, 20.0, 10.0, null)
	var plain := TrackGeometry.build_track([t.pieces[-1]], 20.0, 10.0, null)
	check("cars hit none of them, nor feel them", built.segments == plain.segments and built.circles == plain.circles and built.strips.is_empty() and built.bumps().is_empty())
	check("they're all there to draw", built.lows.size() == 1 and built.dots.size() == many + 3, [built.lows.size(), built.dots.size()])
	check("computer drivers keep off them", TrackGeometry.clearance_at(10.2, 5.04, built.edges(), built.circles) < 0.0 and TrackGeometry.clearance_at(10.2, 5.06, built.edges(), built.circles) > 0.0
		and built.dots.all(func(d) -> bool: return absf(TrackGeometry.clearance_at(d.c.x, d.c.y, built.edges(), built.circles) + d.r) < 1e-6))
	var sent: Array = JSON.parse_string(JSON.stringify(ArcPiece.for_room(t.pieces, 20.0, 10.0)))
	var laid: Array = JSON.parse_string(JSON.stringify(FlexPiece.laid_for_room(t.pieces)))
	check("a room carries them apart, for older versions", sent.size() == 1 and sent[0].type == "straight" and laid.size() == t.pieces.size() - 1, [sent, laid])
	var got: Dictionary = TrackLoader.normalise({"pieces": sent, "laid": laid, "trackLength": 20.0, "trackWidth": 10.0})
	var there := TrackGeometry.build_track(got.pieces, 20.0, 10.0, null)
	check("and everyone in it gets the same", there.edges() == built.edges(), got.pieces)
	out.flat.append({"pieces": t.pieces, "length": 20.0, "width": 10.0, "laid": laid, "edges": Array(built.edges()), "segments": built.segment_count(),
		"dots": built.dots.map(func(d) -> Array: return [d.c.x, d.c.y, d.r, d.colour])})
	var pdf := PdfExport.build(m, m.picking_list())
	check("the PDF takes them", pdf.size() > 1000)


## Flexible barriers and masking tape: through as many points as wanted. With a file
## name after --, writes the cases the website's tools/flexCheck.mjs compares with.
func _flex_checks() -> void:
	var out := {"runs": [], "saved": [], "rooms": [], "boards": [], "dots": [], "flat": []}
	# Points round a circle make the circle; a free end runs on naturally.
	var ring := PackedFloat64Array()
	for i in 9:
		ring.append_array([5.0 + 2.0 * cos(i * PI / 8.0), 5.0 + 2.0 * sin(i * PI / 8.0)])
	var line := FlexPiece.run("flex", ring)
	var off := 0.0
	var step := 0.0
	for i in range(0, line.size(), 2):
		off = maxf(off, absf(Vector2(line[i] - 5.0, line[i + 1] - 5.0).length() - 2.0))
		if i > 0:
			step = maxf(step, Vector2(line[i] - line[i - 2], line[i + 1] - line[i - 1]).length())
	check("points round a circle make it", off < 0.02 and step < 0.51, [off, step])
	check("and it goes through them all", range(0, ring.size(), 2).all(func(i: int) -> bool:
		return range(0, line.size(), 2).any(func(k: int) -> bool: return line[k] == ring[i] and line[k + 1] == ring[i + 1])))
	check("two points are a straight line, and tape is always straight between them", FlexPiece.run("flex", ring.slice(0, 4)).size() == 4 and FlexPiece.run("tape", ring) == ring)
	check("odd points are left out", FlexPiece.clean([0, 0, "x", 1, 1, 0, 1.001, 0, NAN, 2, 2, 0, 9]).size() == 6 and FlexPiece.clean([0, 0, 0.001, 0]).is_empty() and FlexPiece.clean("no").is_empty())
	var many: Array = []
	for i in 200:
		many.append_array([i * 0.1, 0])
	check("and too many", FlexPiece.clean(many).size() == FlexPiece.MOST_POINTS * 2)
	var shapes := [ring, PackedFloat64Array([1, 1, 4, 1]), PackedFloat64Array([1, 1, 4, 1, 1, 1.0, 1, 4]), PackedFloat64Array([1, 1, 6, 1.2, 6.6, 1.5, 6.8, 2.2, 6.4, 3, 2, 3.1]),
		PackedFloat64Array([1, 1, 3, 1, 3, 1.3, 1, 1.3, 1, 1.6]), PackedFloat64Array([2.123, 7.7, 2.9, 7.1, 9.95, 0.2])]
	for s: PackedFloat64Array in shapes:
		for type in FlexPiece.TYPES:
			out.runs.append({"type": type, "pts": Array(s), "line": Array(FlexPiece.run(type, s)), "middles": Array(FlexPiece.middles(type, s)).map(func(v: Vector2) -> Array: return [v.x, v.y])})
			check("one place between each two points", FlexPiece.middles(type, s).size() == s.size() / 2 - 1, FlexPiece.middles(type, s))
			out.saved.append({"type": type, "pts": Array(s), "length": 20.0, "width": 10.0, "saved": FlexPiece.saved(type, s, 20.0, 10.0)})
	# In the designer.
	var m := DesignModel.new()
	m.track_length = 20.0
	m.track_width = 10.0
	var at := PackedVector2Array([Vector2(5, 5), Vector2(7, 4), Vector2(9, 5), Vector2(9, 7)])
	var id := m.add_flex("flex", at)
	var hose := m.find(id) as Dictionary
	var near := func(a: PackedVector2Array, b: PackedVector2Array, by: float) -> bool:
		return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return a[i].distance_to(b[i]) < by)
	check("drawn through its points", near.call(m.flex_points(hose), at, 0.002), m.flex_points(hose))
	m.rotate([id], 1, 90.0)
	m.rotate([id], -1, 90.0)
	check("turned and back", near.call(m.flex_points(hose), at, 0.002))
	at.insert(2, Vector2(8, 4))
	m.record_history()
	check("a point added", m.place_flex(hose, at) and m.flex_points(hose).size() == 5)
	m.delete_flex_point(id, 0)
	hose = m.find(id)
	check("and one taken out", m.flex_points(hose).size() == 4 and m.flex_points(hose)[0].distance_to(at[1]) < 0.002, m.flex_points(hose))
	m.undo()
	m.undo()
	hose = m.find(id)
	check("undone", m.flex_points(hose).size() == 4 and m.flex_points(hose)[0].distance_to(at[0]) < 0.002, m.flex_points(hose))
	check("two points in one place are refused", not m.place_flex(hose, PackedVector2Array([Vector2(1, 1), Vector2(1, 1), Vector2(2, 2)])))
	var tape := m.add_flex("tape", PackedVector2Array([Vector2(5, 5), Vector2(7, 5), Vector2(7, 6)]))
	check("tape's as long as it's drawn", is_equal_approx(m.find(tape).length, 3.0), m.find(tape))
	var bent := PackedVector2Array([Vector2(11, 5), Vector2(12, 6), Vector2(13, 5)])
	var orange := m.add_flex("orange-tape", bent)
	check("orange tape curves through its points", m.path(m.find(orange)).size() > 8 and Array(bent).all(func(v: Vector2) -> bool: return Array(m.path(m.find(orange))).any(func(w: Vector2) -> bool: return w.distance_to(v) < 0.002)), m.path(m.find(orange)))
	check("and it's in the picking list", m.picking_list().any(func(r) -> bool: return r.label.ends_with("Orange tape")))
	check("tape goes straight when it's nearly so", m.snap_flex("tape", Vector2(7, 5.05), Vector2(5, 5)).distance_to(Vector2(7.0006, 5)) < 0.001 and m.snap_flex("tape", Vector2(7, 5.4), Vector2(5, 5)) == null)
	m.add_piece({"type": "straight", "length": 2.0}, Vector2(35, 80))
	var straight: Dictionary = m.pieces[-1]
	check("a barrier's end snaps to a straight's", m.snap_flex("flex", Vector2(6.05, 8.05)) == m.endpoints(straight)[0], m.endpoints(straight))
	check("no overlaps, loose ends or missing pieces from them", m.collisions().is_empty() and m.disconnected_endpoints().size() == 2 and m.boundary_violations().is_empty()
		and not m.inventory_issues({"pieces": []}).any(func(t: String) -> bool: return not t.contains("Straight")), [m.disconnected_endpoints(), m.inventory_issues({"pieces": []})])
	straight.x = 9.95 / 20.0 * 100.0 + 0.5
	straight.y = 70.0
	m.touch()
	check("a straight's end by a flexible barrier is joined", m.disconnected_endpoints().size() == 1, m.disconnected_endpoints())
	check("in the picking list", m.picking_list().any(func(r) -> bool: return r.label.ends_with("Flexible")) and m.picking_list().any(func(r) -> bool: return r.label == "3m Masking tape"), m.picking_list())
	# Saving, the physics, and the way through an online room.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(m.to_dict()))
	var back := DesignModel.new()
	back.load_dict(saved)
	check("round trip", near.call(back.path(back.find(id)), m.path(hose), 1e-4) and back.find(tape).pts == m.find(tape).pts)
	var t: Dictionary = TrackLoader.normalise(saved)
	var built := TrackGeometry.build_track(t.pieces, 20.0, 10.0, null)
	var middle: PackedVector2Array = m.path(hose)
	check("neither the barrier nor the tape is solid", Array(middle).all(func(v: Vector2) -> bool: return TrackGeometry.clearance_at(v.x, v.y, built.segments, built.circles) > 0.1 or v.distance_to(m.endpoints(straight)[0]) < 0.3)
		and TrackGeometry.clearance_at(7.0, 5.5, built.segments, built.circles) > 0.3 and built.tapes.size() == 1 and built.tapes[0].size() == 3 and built.orange_tapes.size() == 1 and TrackGeometry.clearance_at(12.0, 6.0, built.edges(), built.circles) > 0.3)
	check("computer drivers keep off the barrier", Array(middle).all(func(v: Vector2) -> bool: return TrackGeometry.clearance_at(v.x, v.y, built.edges(), built.circles) < 0.0))
	var floor_ := TrackColliders.new(built.segments, built.circles, built.bumps(), built.strips)
	var on := CarPhysics.State.new()
	var highest := Array(middle).map(func(v: Vector2) -> float:
		on.x = v.x
		on.y = v.y
		return CarPhysics.ground_at(CarPhysics._near_bumps(on, floor_), v.x, v.y, 0.0, 0.0)[0])
	check("it's a bump all along", highest.min() > CarPhysics.STRIP_HEIGHT * 0.999 and highest.max() <= CarPhysics.STRIP_HEIGHT, highest)
	_ride_checks()
	var sent: Array = JSON.parse_string(JSON.stringify(ArcPiece.for_room(t.pieces, 20.0, 10.0)))
	var strips: Array = JSON.parse_string(JSON.stringify(FlexPiece.laid_for_room(t.pieces)))
	var old := TrackGeometry.build_track(sent, 20.0, 10.0, null) # an older version: just straights
	var worst := 0.0
	for i in mini(built.segments.size(), old.segments.size()):
		worst = maxf(worst, absf(built.segments[i] - old.segments[i]))
	check("older versions have the same things to hit", old.segments.size() == built.segments.size() and worst < 1e-9 and old.strips.is_empty() and sent.all(func(p) -> bool: return p.type == "straight"), worst)
	var room := {"pieces": sent, "laid": strips, "trackLength": 20.0, "trackWidth": 10.0}
	var got: Dictionary = TrackLoader.normalise(room)
	check("newer ones get the pieces themselves", got.pieces.map(func(p) -> String: return p.type) == ["straight", "flex", "tape", "orange-tape"] and Array(got.pieces[1].pts) == Array(t.pieces[0].pts), got.pieces)
	check("read twice, there's still one of each", TrackLoader.normalise({"pieces": got.pieces, "laid": strips, "trackLength": 20.0, "trackWidth": 10.0}).pieces.size() == 4)
	out.rooms.append({"pieces": t.pieces, "length": 20.0, "width": 10.0, "sent": sent, "laid": strips, "strips": Array(built.strips)})
	var bare := t.duplicate(true)
	bare.pieces = bare.pieces.filter(func(p) -> bool: return not FlexPiece.is_tape(p.type))
	check("tape doesn't make it another course for shared laps", SharedReplay.course_of(bare) == SharedReplay.course_of(t))
	bare.pieces = bare.pieces.filter(func(p) -> bool: return p.type != "flex")
	check("a flexible barrier does", SharedReplay.course_of(bare) != SharedReplay.course_of(t))
	# The Rug Racers' timing board: on the track, and its feet can be hit.
	for hall in ["", "rugracers"]:
		for corner in HallBoards.CORNERS:
			for side in ["top", "bottom", "left", "right"]:
				var boards = HallBoards.normalise({"timing": {"on": true, "corner": corner}})
				var b := TrackGeometry.build_track([], 28.0, 18.0, null, HallKind.margins_for("rugracers", side, 28.0, 18.0), side, null, null, [], hall, boards)
				var feet := b.circles.size() / 3
				check("its feet stand on the track only there (%s, %s, %s)" % [hall, corner, side], feet == (3 if hall == "rugracers" else 0) and range(feet).all(func(i: int) -> bool:
					return Rect2(0.1, 0.1, 27.8, 17.8).has_point(Vector2(b.circles[i * 3], b.circles[i * 3 + 1]))), b.circles)
				out.boards.append({"hall": hall, "corner": corner, "rostrum": side, "circles": Array(b.circles)})
	_flat_checks(out)
	if not OS.get_cmdline_user_args().is_empty():
		var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
		file.store_string(JSON.stringify(out, "", true, true))
		print("flexible barrier cases written")

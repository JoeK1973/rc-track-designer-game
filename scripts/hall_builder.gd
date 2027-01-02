## Port of buildEnvironment() in components/drive/hallScene.ts: the sports
## hall, race carpet, barrier beams, markers, start line, rostrum and pits. The
## walls and roof are ClubHall's, modelled on the club's real hall.
##
## The web version draws several textures procedurally on canvases as a
## stand-in until the photo textures load; here the photo textures (same
## files, CC0) are used directly and the procedural extras are simplified.
extends RefCounted

const Assets = preload("res://scripts/assets.gd")
const TrackGeometry = preload("res://scripts/track_geometry.gd")
const FlexPiece = preload("res://scripts/flex_piece.gd")
const FloorPiece = preload("res://scripts/floor_piece.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const ClubHall = preload("res://scripts/club_hall.gd")
const FodHall = preload("res://scripts/fod_hall.gd")
const HolbeachHall = preload("res://scripts/holbeach_hall.gd")
const RugHall = preload("res://scripts/rug_hall.gd")
const EwsHall = preload("res://scripts/ews_hall.gd")
const KetteringHall = preload("res://scripts/kettering_hall.gd")
const CreweHall = preload("res://scripts/crewe_hall.gd")
const StokeHall = preload("res://scripts/stoke_hall.gd")
const StAustellHall = preload("res://scripts/st_austell_hall.gd")
const UmccHall = preload("res://scripts/umcc_hall.gd")
const HallKind = preload("res://scripts/hall_kind.gd")
const HallMargins = preload("res://scripts/hall_margins.gd")
const RostrumStand = preload("res://scripts/rostrum_stand.gd")
const PitTables = preload("res://scripts/pit_tables.gd")
const CrashMats = preload("res://scripts/crash_mats.gd")
const PitClutter = preload("res://scripts/pit_clutter.gd")

## Height of the rostrum handrail above the deck (metres).
const ROSTRUM_RAIL_HEIGHT := 1.0
const FLOOR_TILE := 1.7
const CARPET_TILE := 2.0
## Metres covered by one tile of the carpet's fibre detail.
const FIBRE_TILE := 0.25
## Scales the carpet photo's colour: race carpet is a very dark grey.
const CARPET_BRIGHTNESS := 1.0
## Barrier beam cross-section (m): square foam wrapped in tape.
## The Ulster Model Car Club's floor, and how far the front of its stage is from the drivers' feet.
const UMCC_FLOOR := Vector3(0.150, 0.205, 0.250)
const STAGE_FRONT := 0.6
const BEAM_W := 0.064
const BEAM_H := 0.05
const BEAM_CORNER := 0.008
## The perimeter: 100 mm square white downpipe in 4 m lengths, joined at the
## corners by wooden L-pieces that push into it.
const PIPE := 0.1
const PIPE_LENGTH := 4.0
const PIPE_CORNER := 0.011
const PIPE_WOOD := 0.092
## The tape texture covers once round the beam and 0.3 m along it.
const TAPE_TILE := 0.3
## A curve: two flat strips of flexible PVC on edge, one each side of a wooden
## dowel at each end, which slides into the next piece and is taped there.
const STRIP_OUT := 0.03 # from the middle to a strip's outside
const STRIP_THICK := 0.003
const STRIP_H := 0.047
const DOWEL_H := 0.044
const DOWEL_LONG := 0.07
const CURVE_TAPE := 0.045 # how far the tape reaches, each way from the join
## A flexible barrier's strip, and its bands (15 cm each: half of TAPE_TILE).
const HOSE_W := FlexPiece.FLEX_WIDE
const HOSE_H := CarPhysics.STRIP_HEIGHT
const HOSE_RED := Color8(0xc4, 0x1f, 0x22)
const HOSE_WHITE := Color8(0xee, 0xec, 0xe6)
const TAPE_COLOUR := Color8(0xe6, 0xc8, 0x6a)
const ORANGE_TAPE := Color8(0xdc, 0x38, 0x10)
const LOW_WHITE := Color8(0xee, 0xee, 0xea)
const DOT_COLOURS := {"orange": Color8(0xcc, 0x26, 0x00), "green": Color8(0x00, 0x7e, 0x22)}

const TEX := "res://assets/textures/"
## Render layer for the roof, lamps and basketball hoops, which the top-down
## camera hides (it sits above the roof).
const ROOF_LAYER := 2

var hall: Node3D
var bounds := {}
var rostrum := {}
## Height of its deck above the floor (metres).
var deck_height := RostrumStand.STANDARD
## The gap on each side of the track and whether it has pit tables, as built
## (see HallMargins).
var margins := {}
## It's the Forest of Dean club's hall (see HallKind).
var fod := false
## It's the Holbeach club's.
var holbeach := false
## It's the Rug Racers'.
var rug := false
## It's the Essex Winter Series'.
var ews := false
## It's the Kettering club's.
var kettering := false
## It's the sports hall at Crewe.
var crewe := false
## It's the Stoke club's.
var stoke := false
## It's the St Austell club's.
var st_austell := false
## It's the Ulster Model Car Club's.
var umcc := false
## The tables placed one at a time, as they stand (PitTables.placed).
var placed_tables: Array = []
## The club's own tables along the walls: x along each, z out from the wall.
var pit_spots: Array[Transform3D] = []
## The kit on and around them (PitClutter).
var clutter: Node3D
## Stretches of each side's wall with doors and so on: {side: [[from, to]]}
## along the track's x or y (see HallBoards.place).
var wall_clear := {}
## The stretch of wall behind the crash mats, by wall (no pit tables there).
var mats_zone := {}
## The hall floor and the race carpet (they get the baked ground occlusion).
var ground: Array[MeshInstance3D] = []
## The race carpet's shader material and the area it covers (x, z), for the
## racing-line rubber.
var carpet_material: ShaderMaterial
var carpet_rect := Rect2()


## track_margins: the track's hallMargins, or null for the standard hall;
## pit_tables: its pitTables; turned: the rostrum is across the hall from where the club has it.
func build(parent: Node3D, track, track_length: float, track_width: float, rostrum_side: String, track_margins = null, pit_tables: Array = [], rostrum_height := RostrumStand.STANDARD, hall_kind := HallKind.CLUB, turned := false) -> Node3D:
	deck_height = rostrum_height
	fod = hall_kind == HallKind.FOD
	holbeach = hall_kind == HallKind.HOLBEACH
	rug = hall_kind == HallKind.RUG
	ews = hall_kind == HallKind.EWS
	kettering = hall_kind == HallKind.KETTERING
	umcc = hall_kind == HallKind.UMCC
	crewe = hall_kind == HallKind.CREWE
	stoke = hall_kind == HallKind.STOKE
	st_austell = hall_kind == HallKind.ST_AUSTELL
	var club: ClubHall = FodHall.new() if fod else (HolbeachHall.new() if holbeach else (RugHall.new() if rug else (EwsHall.new() if ews else (KetteringHall.new() if kettering else (UmccHall.new() if umcc else (CreweHall.new() if crewe else (StokeHall.new() if stoke else (StAustellHall.new() if st_austell else ClubHall.new()))))))))
	hall = Node3D.new()
	hall.name = "Hall"
	parent.add_child(hall)
	track_margins = HallMargins.with_mats(track_margins, track.mats_side)
	var placement := TrackGeometry.rostrum_placement(rostrum_side, track_length, track_width, track_margins, pit_tables, hall_kind)
	rostrum = placement
	placed_tables = PitTables.placed(pit_tables, track_margins, rostrum_side, track_length, track_width).filter(func(t) -> bool:
		return not PitTables.under_rostrum(t, placement, TrackGeometry.STEPS_RUN))

	# Hall size: the track plus the gap on each side. A track with no gaps of
	# its own gets a hall with room for all of the club's doors and so on.
	margins = HallMargins.effective(track_margins, rostrum_side)
	var deep := HallMargins.WALL_DEPTH
	var area := Rect2(0, 0, track_length, track_width).grow_individual(margins.left.gap + deep, margins.top.gap + deep, margins.right.gap + deep, margins.bottom.gap + deep)
	var least := Vector2(ClubHall.MIN_LENGTH, ClubHall.MIN_WIDTH) if track_margins == null else Vector2.ONE * (HallMargins.MIN_HALL + 2 * deep)
	# Extra length goes on the far side from the rostrum, extra width on both.
	var ahead := Vector2(roundf(cos(placement.facing)), roundf(sin(placement.facing)))
	var across := Vector2(absf(ahead.y), absf(ahead.x))
	var short := maxf(0.0, least.x - absf(ahead.dot(area.size)))
	area = area.grow_individual(maxf(0.0, -ahead.x) * short, maxf(0.0, -ahead.y) * short, maxf(0.0, ahead.x) * short, maxf(0.0, ahead.y) * short)
	var narrow := across * maxf(0.0, least.y - across.dot(area.size)) / 2.0
	area = area.grow_individual(narrow.x, narrow.y, narrow.x, narrow.y)
	bounds = {
		"minX": area.position.x,
		"maxX": area.end.x,
		"minZ": area.position.y,
		"maxZ": area.end.y,
		"height": club.ridge_for(across.dot(area.size), absf(ahead.dot(area.size))),
	}
	var hall_w: float = bounds.maxX - bounds.minX
	var hall_d: float = bounds.maxZ - bounds.minZ
	var cx: float = (bounds.minX + bounds.maxX) / 2.0
	var cz: float = (bounds.minZ + bounds.maxZ) / 2.0

	# Wooden sports floor (Poly Haven "Wood Floor", CC0), or green carpet.
	var floor_mat := ShaderMaterial.new()
	if fod or ews or crewe:
		floor_mat.shader = load("res://assets/shaders/barn_floor.gdshader")
		floor_mat.set_shader_parameter("fibre_tex", Assets.texture(TEX + "carpet/carpet_fibre.png"))
		floor_mat.set_shader_parameter("macro_noise", _macro_noise())
		if ews: # painted green, with grey carpet down in the pits
			floor_mat.set_shader_parameter("green", Color8(0x35, 0x70, 0x2a))
			floor_mat.set_shader_parameter("concrete", Color8(0x6c, 0x6b, 0x67))
			floor_mat.set_shader_parameter("matt", 1.0)
		if crewe: # smooth blue vinyl
			floor_mat.set_shader_parameter("green", Color8(0x46, 0x9f, 0xd2))
			floor_mat.set_shader_parameter("vinyl", 1.0)
	elif umcc: # blue-grey vinyl, all one colour
		floor_mat.shader = load("res://assets/shaders/hall_floor.gdshader")
		floor_mat.set_shader_parameter("saturation", 1.0)
		floor_mat.set_shader_parameter("tint", UMCC_FLOOR)
	else:
		floor_mat.shader = load("res://assets/shaders/hall_floor.gdshader")
		floor_mat.set_shader_parameter("albedo_tex", Assets.texture(TEX + "wood_floor/wood_floor_diff_2k.jpg"))
		floor_mat.set_shader_parameter("normal_tex", Assets.texture(TEX + "wood_floor/wood_floor_nor_gl_2k.jpg"))
		floor_mat.set_shader_parameter("arm_tex", Assets.texture(TEX + "wood_floor/wood_floor_arm_2k.jpg"))
		floor_mat.set_shader_parameter("tile", FLOOR_TILE)
		if rug: # paler and greyer, in short strips
			floor_mat.set_shader_parameter("tile", 1.15)
			floor_mat.set_shader_parameter("saturation", 0.7)
			floor_mat.set_shader_parameter("tint", Vector3(1.17, 1.36, 1.22))
		if holbeach: # golden, not pale
			floor_mat.set_shader_parameter("tint", Vector3(1.22, 1.08, 0.54))
		if stoke: # pale maple, in narrow strips
			floor_mat.set_shader_parameter("tile", 1.25)
			floor_mat.set_shader_parameter("saturation", 0.75)
			floor_mat.set_shader_parameter("tint", Vector3(1.55, 1.62, 1.42))
		if st_austell: # tan, in small squares
			floor_mat.set_shader_parameter("tile", 1.1)
			floor_mat.set_shader_parameter("saturation", 0.85)
			floor_mat.set_shader_parameter("tint", Vector3(1.3, 1.22, 0.92))
		if kettering: # golden maple, in narrow strips
			floor_mat.set_shader_parameter("tile", 1.25)
			floor_mat.set_shader_parameter("tint", Vector3(1.36, 1.28, 0.80))
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(hall_w, hall_d)
	ground.append(_mesh(hall, floor_mesh, floor_mat, Vector3(cx, -0.003, cz)))

	# Court markings on the wood (only the parts outside the carpet show).
	var line_cols := [Color8(0xf5, 0xf5, 0xf0), Color8(0x25, 0x63, 0xeb), Color8(0xdc, 0x26, 0x26)]
	var insets := [0.9, 1.6, 2.2]
	for n in (0 if fod or rug or ews or kettering or umcc or crewe or stoke or st_austell else (1 if holbeach else 3)):
		var mat := _plain(line_cols[n], 0.4)
		var x0: float = bounds.minX + insets[n]
		var x1: float = bounds.maxX - insets[n]
		var z0: float = bounds.minZ + insets[n]
		var z1: float = bounds.maxZ - insets[n]
		var w := 0.05
		var y := -0.002 - 0.0001 * n
		_flat(hall, Vector2(x1 - x0, w), mat, Vector3((x0 + x1) / 2, y, z0))
		_flat(hall, Vector2(x1 - x0, w), mat, Vector3((x0 + x1) / 2, y, z1))
		_flat(hall, Vector2(w, z1 - z0), mat, Vector3(x0, y, (z0 + z1) / 2))
		_flat(hall, Vector2(w, z1 - z0), mat, Vector3(x1, y, (z0 + z1) / 2))

	if rug:
		_build_court(ahead)
	if kettering:
		_mark_courts(ahead)
		_floor_past_store(floor_mat, ahead)
	if umcc:
		_mark_sports(ahead)

	if crewe:
		_mark_sports_floor(ahead)
	if stoke:
		_mark_stoke_floor(ahead)
	if st_austell:
		_mark_st_austell_floor(ahead)

	# The club's hall round it: walls, roof and everything on them.
	# Too close behind the drivers, the hoop is folded up out of their way.
	var behind: float = margins[rostrum_side].gap + deep - 0.665 - minf(1.3, margins[rostrum_side].gap - 0.685)
	club.hoop_folded = behind < 1.3
	# (the side the hall itself faces from)
	var from_side: String = HallMargins.OPPOSITE[rostrum_side] if turned else rostrum_side
	if fod or holbeach or rug or ews or kettering or umcc or crewe or stoke or st_austell:
		var right: String = TrackGeometry.RIGHT_OF[from_side]
		club.gaps = {"a": margins[HallMargins.OPPOSITE[from_side]].gap, "b": margins[right].gap, "c": margins[from_side].gap, "d": margins[HallMargins.OPPOSITE[right]].gap}
	if ews:
		for t in placed_tables:
			(club as EwsHall).tables.append(Vector3(t.x, 0.0, t.y))
	if holbeach:
		(club as HolbeachHall).stage = Vector2(placement.x, placement.y)
		(club as HolbeachHall).stage_long = placement.span
	if umcc:
		(club as UmccHall).stage = Vector2(placement.x, placement.y)
		(club as UmccHall).stage_long = placement.span
		(club as UmccHall).stage_front = _behind(margins[rostrum_side].gap + HallMargins.WALL_DEPTH) + STAGE_FRONT
		(club as UmccHall).stage_high = deck_height
	club.build(hall, bounds, placement.facing + (PI if turned else 0.0), _macro_noise(), ROOF_LAYER, track, track_length, track_width)
	var hall_rect := Vector4(bounds.minX, bounds.minZ, hall_w, hall_d)
	floor_mat.set_shader_parameter("ao_rect", hall_rect)
	floor_mat.set_shader_parameter("lamp_tex", club.floor_light)
	if fod:
		for i in mini(2, (club as FodHall).bare.size()):
			var r: Rect2 = (club as FodHall).bare[i]
			floor_mat.set_shader_parameter(["bare_a", "bare_b"][i], Vector4(r.position.x, r.position.y, r.end.x, r.end.y))

	if ews:
		_lay_pit_carpet(floor_mat, rostrum_side, track_length, track_width)

	var sides := {} # each wall's side of the track
	sides[club.wall_c] = from_side
	sides[club.wall_a] = HallMargins.OPPOSITE[from_side]
	sides[club.wall_b] = TrackGeometry.RIGHT_OF[from_side]
	sides[club.wall_d] = HallMargins.OPPOSITE[sides[club.wall_b]]
	# The two crash mats, at the end of the straight.
	if not track.mats.is_empty():
		var wall: Transform3D = sides.find_key(track.mats.side)
		var at: float = track.mats.at
		_build_mats(club, wall, (wall.affine_inverse() * (Vector3(at, 0, 0) if track.mats.side in ["top", "bottom"] else Vector3(0, 0, at))).x, track.mats.count)

	for wall: Transform3D in sides:
		var zones: Array = club.keep_clear[wall].duplicate()
		if wall == club.wall_d and club.whiteboard != Vector2.ZERO:
			zones.append(club.whiteboard)
		zones.append_array(club.no_boards.get(wall, []))
		var level: bool = sides[wall] in ["top", "bottom"]
		wall_clear[sides[wall]] = zones.map(func(z: Vector2) -> Array:
			var ends: Array = [z.x, z.y].map(func(u: float) -> float:
				var p := wall * Vector3(u, 0, 0)
				return p.x if level else p.z)
			ends.sort()
			return ends)

	# Pit tables along the walls that have them (Blender models), clear of the
	# doors, the rostrum and each other.
	var back: float = placement.span / 2.0
	var with_tables := HallMargins.SIDES.filter(func(side: String) -> bool: return margins[side].pitTables).size()
	for wall: Transform3D in sides:
		if not margins[sides[wall]].pitTables:
			continue
		var long: float = club.width if wall in [club.wall_a, club.wall_c] else club.length
		var clear: Array = club.keep_clear[wall].duplicate()
		# The ends stay clear, for the corner numbers, signs and the next wall's.
		clear.append(Vector2(-1.0, 1.1 if with_tables == 1 else 1.6))
		clear.append(Vector2(long - (0.8 if with_tables == 1 else 1.6), long + 1.0))
		if sides[wall] == rostrum_side and margins[rostrum_side].gap < HallMargins.ROSTRUM_ROOM + HallMargins.TABLE_ROOM:
			var stand: float = (wall.affine_inverse() * Vector3(placement.x, 0, placement.y)).x
			var half := back + TrackGeometry.STEPS_ROOM + PitTables.LANDING # with its steps, and a way off them
			clear.append(Vector2(stand - half, stand + half))
		elif wall in [club.wall_b, club.wall_d] and not turned:
			# Beside the rostrum's steps, unless there's room to get off them.
			var off: float = (wall.affine_inverse() * Vector3(placement.x, 0, placement.y)).z - back - TrackGeometry.STEPS_ROOM
			if club.width < 8.0 or off < 1.0 + PitTables.LANDING:
				var deep_end: float = margins[rostrum_side].gap + 0.3
				clear.append(Vector2(long - deep_end, long) if wall == club.wall_b else Vector2(0.0, deep_end))
		clear.append_array(_on_wall(placed_tables, wall, 1.2))
		if mats_zone.has(wall):
			clear.append(mats_zone[wall])
		clear.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
		var from: float = clear[0].y
		for c: Vector2 in clear:
			var room := c.x - from
			var tables := maxi(1, int(room / 2.2)) if room > 1.85 else 0
			for i in tables:
				pit_spots.append(wall * Transform3D(Basis(), Vector3(from + room * (i + 0.5) / tables, 0, 0.6)))
			from = maxf(from, c.y)
	var props := Assets.scene("res://assets/models/props.glb")
	var pit_models: Array = []
	var bay: Node3D = null
	var steps: Node3D = null
	if props != null:
		_tune_prop_materials(props)
		for model_name in ["PitA", "PitB"]:
			var n := props.find_child(model_name, true, false)
			if n != null:
				pit_models.append(n)
		bay = props.find_child("RostrumBay", true, false) as Node3D
		steps = props.find_child("RostrumSteps", true, false) as Node3D
	clutter = PitClutter.new()
	clutter.name = "PitClutter"
	if not pit_models.is_empty():
		var faces := pit_models.map(func(n: Node3D) -> PackedVector3Array: return model_faces(n))
		for i in pit_spots.size():
			var pit := (pit_models[i % pit_models.size()] as Node3D).duplicate() as Node3D
			pit.transform = pit_spots[i]
			hall.add_child(pit)
			clutter.add_table(pit_spots[i], faces[i % pit_models.size()], false)
	else:
		var top_mat := _plain(Color8(0xe7, 0xe7, 0xe2), 0.6)
		for spot in pit_spots:
			_box(hall, top_mat, Vector3(1.8, 0.04, 0.75), Vector3.ZERO, true).transform = spot * Transform3D(Basis(), Vector3(0, 0.74, 0))

	_build_tables(placed_tables)
	clutter.finish()
	hall.add_child(clutter)

	# Race carpet ------------------------------------------------------------
	# The carpet ends at the track's edge, under the downpipe: the gaps to the
	# walls are bare floor.
	carpet_rect = Rect2(0, 0, track_length, track_width)
	var carpet_w := carpet_rect.size.x
	var carpet_d := carpet_rect.size.y
	# Photo colour, fibre detail, rubbered-in racing line (added once the
	# line is worked out), roll shading and seams: see carpet.gdshader.
	var carpet_mat := ShaderMaterial.new()
	carpet_mat.shader = load("res://assets/shaders/carpet.gdshader")
	carpet_mat.set_shader_parameter("albedo_tex", Assets.texture(TEX + "carpet/carpet_diff.jpg"))
	carpet_mat.set_shader_parameter("normal_tex", Assets.texture(TEX + "carpet/carpet_nor_gl.jpg"))
	carpet_mat.set_shader_parameter("fibre_tex", Assets.texture(TEX + "carpet/carpet_fibre.png"))
	carpet_mat.set_shader_parameter("fibre_nor", Assets.texture(TEX + "carpet/carpet_fibre_nor.png"))
	carpet_mat.set_shader_parameter("macro_noise", _macro_noise())
	carpet_mat.set_shader_parameter("brightness", CARPET_BRIGHTNESS)
	carpet_mat.set_shader_parameter("ao_rect", hall_rect)
	carpet_mat.set_shader_parameter("lamp_tex", club.floor_light)
	carpet_mat.set_shader_parameter("photo_tile", CARPET_TILE)
	carpet_mat.set_shader_parameter("fibre_tile", FIBRE_TILE)
	carpet_mat.set_shader_parameter("roll_origin", 0.0)
	carpet_mat.set_shader_parameter("roll_width", 2.0)
	if fod:
		# Black, in 4 m rolls side to side from the drivers' edge, taped together.
		carpet_mat.set_shader_parameter("roll_turned", 0.0 if rostrum_side in ["top", "bottom"] else 1.0)
		carpet_mat.set_shader_parameter("roll_width", 4.0)
		carpet_mat.set_shader_parameter("roll_origin", {"bottom": track_width, "right": track_length}.get(rostrum_side, 0.0))
		carpet_mat.set_shader_parameter("seam_tape", 1.0)
		carpet_mat.set_shader_parameter("roll_shades", 0.12)
		carpet_mat.set_shader_parameter("patches", 0.7)
		carpet_mat.set_shader_parameter("brightness", 0.95)
		carpet_mat.set_shader_parameter("tint", Vector3(1.03, 1.0, 0.97))
	elif holbeach:
		# Black (Joe), in 2 m rolls along the hall from the drivers' edge, with
		# yellow tape over the joins.
		carpet_mat.set_shader_parameter("roll_turned", 0.0 if rostrum_side in ["top", "bottom"] else 1.0)
		carpet_mat.set_shader_parameter("roll_origin", {"bottom": track_width, "right": track_length}.get(rostrum_side, 0.0))
		carpet_mat.set_shader_parameter("seam_tape", 1.0)
		carpet_mat.set_shader_parameter("tape_colour", Vector3(0.62, 0.50, 0.07))
		carpet_mat.set_shader_parameter("roll_shades", 0.05)
		carpet_mat.set_shader_parameter("patches", 0.7)
		carpet_mat.set_shader_parameter("brightness", 0.95)
		carpet_mat.set_shader_parameter("tint", Vector3(1.03, 1.0, 0.97))
	elif rug:
		# Black, in 4 m rolls along the hall from the drivers' edge, with grey tape.
		carpet_mat.set_shader_parameter("roll_turned", 0.0 if rostrum_side in ["top", "bottom"] else 1.0)
		carpet_mat.set_shader_parameter("roll_width", 4.0)
		carpet_mat.set_shader_parameter("roll_origin", {"bottom": track_width, "right": track_length}.get(rostrum_side, 0.0))
		carpet_mat.set_shader_parameter("seam_tape", 1.0)
		carpet_mat.set_shader_parameter("tape_colour", Vector3(0.15, 0.16, 0.17))
		carpet_mat.set_shader_parameter("roll_shades", 0.05)
		carpet_mat.set_shader_parameter("patches", 0.8)
		carpet_mat.set_shader_parameter("brightness", 0.95)
		carpet_mat.set_shader_parameter("tint", Vector3(1.03, 1.0, 0.98))
	elif ews:
		# Black, in 4 m rolls across the hall from the drivers' edge, with grey tape.
		carpet_mat.set_shader_parameter("roll_turned", 0.0 if rostrum_side in ["top", "bottom"] else 1.0)
		carpet_mat.set_shader_parameter("roll_width", 4.0)
		carpet_mat.set_shader_parameter("roll_origin", {"bottom": track_width, "right": track_length}.get(rostrum_side, 0.0))
		carpet_mat.set_shader_parameter("seam_tape", 1.0)
		carpet_mat.set_shader_parameter("tape_colour", Vector3(0.17, 0.175, 0.18))
		carpet_mat.set_shader_parameter("roll_shades", 0.05)
		carpet_mat.set_shader_parameter("patches", 0.8)
		carpet_mat.set_shader_parameter("brightness", 0.95)
		carpet_mat.set_shader_parameter("tint", Vector3(1.03, 1.0, 0.98))
	elif kettering:
		# Dark grey, in 2 m rolls along the hall from the drivers' edge, with pale tape.
		carpet_mat.set_shader_parameter("roll_turned", 0.0 if rostrum_side in ["top", "bottom"] else 1.0)
		carpet_mat.set_shader_parameter("roll_origin", {"bottom": track_width, "right": track_length}.get(rostrum_side, 0.0))
		carpet_mat.set_shader_parameter("seam_tape", 1.0)
		carpet_mat.set_shader_parameter("tape_colour", Vector3(0.24, 0.245, 0.25))
		carpet_mat.set_shader_parameter("patches", 0.7)
		carpet_mat.set_shader_parameter("roll_shades", 0.08)
		carpet_mat.set_shader_parameter("brightness", 3.1)
		carpet_mat.set_shader_parameter("tint", Vector3(1.09, 1.0, 0.91))
	elif crewe or stoke:
		# Black, in 2 m rolls along the hall from the drivers' edge, with grey tape.
		carpet_mat.set_shader_parameter("roll_turned", 0.0 if rostrum_side in ["top", "bottom"] else 1.0)
		carpet_mat.set_shader_parameter("roll_origin", {"bottom": track_width, "right": track_length}.get(rostrum_side, 0.0))
		carpet_mat.set_shader_parameter("seam_tape", 1.0)
		carpet_mat.set_shader_parameter("tape_colour", Vector3(0.13, 0.135, 0.14))
		carpet_mat.set_shader_parameter("roll_shades", 0.05)
		carpet_mat.set_shader_parameter("patches", 0.8)
		carpet_mat.set_shader_parameter("brightness", 0.95)
		carpet_mat.set_shader_parameter("tint", Vector3(1.03, 1.0, 0.98))
	elif st_austell:
		# Dark grey, in 2 m rolls along the hall from the drivers' edge, with blue tape over the joins.
		carpet_mat.set_shader_parameter("roll_turned", 0.0 if rostrum_side in ["top", "bottom"] else 1.0)
		carpet_mat.set_shader_parameter("roll_origin", {"bottom": track_width, "right": track_length}.get(rostrum_side, 0.0))
		carpet_mat.set_shader_parameter("seam_tape", 1.0)
		carpet_mat.set_shader_parameter("tape_colour", Vector3(0.10, 0.33, 0.66))
		carpet_mat.set_shader_parameter("roll_shades", 0.05)
		carpet_mat.set_shader_parameter("patches", 0.7)
		carpet_mat.set_shader_parameter("brightness", 1.0)
		carpet_mat.set_shader_parameter("tint", Vector3(1.03, 1.0, 0.98))
	elif umcc:
		# Black, in 3 m rolls along the hall, the first join 2 m from the drivers' edge, with
		# thin pale joins.
		carpet_mat.set_shader_parameter("roll_turned", 0.0 if rostrum_side in ["top", "bottom"] else 1.0)
		carpet_mat.set_shader_parameter("roll_width", 3.0)
		carpet_mat.set_shader_parameter("roll_origin", {"bottom": track_width - 2.0, "right": track_length - 2.0}.get(rostrum_side, 2.0))
		carpet_mat.set_shader_parameter("seam_tape", 0.4)
		carpet_mat.set_shader_parameter("tape_colour", Vector3(0.19, 0.185, 0.175))
		carpet_mat.set_shader_parameter("roll_shades", 0.08)
		carpet_mat.set_shader_parameter("patches", 0.5)
		carpet_mat.set_shader_parameter("brightness", 1.12)
		carpet_mat.set_shader_parameter("tint", Vector3(1.15, 1.0, 0.92))
	carpet_material = carpet_mat
	var carpet := PlaneMesh.new()
	carpet.size = Vector2(carpet_w, carpet_d)
	ground.append(_mesh(hall, carpet, carpet_mat, Vector3(carpet_rect.get_center().x, 0, carpet_rect.get_center().y)))

	if holbeach or umcc:
		_carpet_to_walls(carpet_mat, rostrum_side)
	_build_perimeter(track_length, track_width)
	_build_barriers(_fitted(track.pipes, track_length, track_width))
	_build_markers(track)
	_build_tapes(track.tapes, track.orange_tapes)
	_lines_on_floor(track.lows.map(func(l: Array) -> Array: return [l[0], l[1], FloorPiece.LOW_WIDE, LOW_WHITE]), FloorPiece.LOW_HIGH, 0.45)
	_build_dots(track.dots)
	_build_start_line(track)
	_build_grid(track)
	if fod:
		_build_stage(placement, rostrum_side)
	elif holbeach:
		_build_truss_stage(placement, margins[rostrum_side].gap + HallMargins.WALL_DEPTH)
	elif rug:
		_build_tube_stage(placement)
		_build_fence(placement, rostrum_side, track_length, track_width)
		_build_edge_tape(track_length, track_width)
	elif kettering:
		_build_low_boxes(placement)
	elif umcc:
		_build_school_stage(placement, _behind(margins[rostrum_side].gap + HallMargins.WALL_DEPTH))
	elif ews:
		pass # (the drivers are on its balcony)
	else:
		_build_rostrum(placement, bay, steps)
	if props != null:
		props.free()
	return hall


## The crash mats, side by side with their middle u along a wall.
func _build_mats(club: ClubHall, wall: Transform3D, u: float, count: int) -> void:
	var vinyl := _plain(Color8(0x1b, 0x4a, 0x9c), 0.36)
	var trim := _plain(Color8(0x10, 0x2a, 0x5c), 0.5)
	var mat := CrashMats.mesh()
	var half := (count * CrashMats.LONG + (count - 1) * CrashMats.SPARE) / 2.0
	# Against the columns, if there's one behind them and room for it.
	var stand_off := HallMargins.WALL_DEPTH
	if club.keep_clear[wall].any(func(z: Vector2) -> bool: return z.x < u + half and z.y > u - half):
		stand_off = club.stands_out(wall)
	mats_zone[wall] = Vector2(u - half - 0.1, u + half + 0.1)
	var lean := CrashMats.LEAN
	var h := CrashMats.HIGH / 2.0
	var t := CrashMats.THICK / 2.0
	for i in count:
		# Their top back edges rest on the columns; the foam gives on the floor.
		var group := Node3D.new()
		group.name = "CrashMat%d" % (i + 1)
		group.transform = wall * Transform3D(Basis(Vector3.RIGHT, -lean), Vector3(u - half + CrashMats.LONG / 2.0 + i * (CrashMats.LONG + CrashMats.SPARE),
			h * cos(lean) + t * sin(lean) - 0.008, stand_off + h * sin(lean) + t * cos(lean)))
		hall.add_child(group)
		_mesh(group, mat, vinyl, Vector3.ZERO)
		# The cover's seams, round the edges of both faces, and its handles.
		var x := CrashMats.LONG / 2.0 - 0.006
		var y := h - 0.006
		for z: float in [t - 0.006, -t + 0.006]:
			var p := [Vector3(-x, -y, z), Vector3(x, -y, z), Vector3(x, y, z), Vector3(-x, y, z)]
			for k in 4:
				_tube(group, trim, 0.006, p[k], p[(k + 1) % 4])
		for side: float in [-0.5, 0.5]:
			_box(group, trim, Vector3(0.2, 0.012, 0.03), Vector3(side, h + 0.004, 0))


## The stretches of a wall with any of these tables within reach of it.
func _on_wall(tables: Array, wall: Transform3D, reach: float) -> Array:
	var out: Array = []
	for t in tables:
		var h := PitTables.half(t)
		var a := wall.affine_inverse() * Vector3(t.x - h.x, 0, t.y - h.y)
		var b := wall.affine_inverse() * Vector3(t.x + h.x, 0, t.y + h.y)
		if minf(a.z, b.z) < reach:
			out.append(Vector2(minf(a.x, b.x) - 0.1, maxf(a.x, b.x) + 0.1))
	return out


## The tables placed one at a time (tools/blender/make_pit_table.py).
func _build_tables(tables: Array) -> void:
	if tables.is_empty():
		return
	var model := Assets.scene("res://assets/models/pit_table.glb")
	if model == null:
		return
	for mi in Assets.meshes(model):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var faces := model_faces(model)
	for t in tables:
		var table := model.duplicate() as Node3D
		table.position = Vector3(t.x, 0, t.y)
		table.rotation.y = PI / 2.0 if t.turn == 90 else 0.0
		hall.add_child(table)
		clutter.add_table(table.transform, faces, true)
	model.free()


## Every face of a model's meshes, in its own frame.
static func model_faces(root: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi in Assets.meshes(root):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		var to := Transform3D()
		var n: Node = m
		while n != null and n != root:
			to = (n as Node3D).transform * to
			n = n.get_parent()
		for f in m.mesh.get_faces():
			out.append(to * f)
	return out


func _tune_prop_materials(root: Node) -> void:
	for mi in Assets.meshes(root):
		var m: MeshInstance3D = mi
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := Assets.surface_material(m, s)
			if mat is StandardMaterial3D:
				var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				sm.vertex_color_use_as_albedo = true
				# Fully metallic tubes mirror the dark carpet; real staging reads as silver.
				if sm.resource_name == "Aluminium" or sm.resource_name == "Steel":
					sm.metallic = 0.55
					sm.roughness = 0.38
				m.set_surface_override_material(s, sm)


# The perimeter: its outside is along the track's edges, with the lengths on
# each side stopping short of the corners, where the L-pieces show. The last
# length on a side is cut to fit (a 19 m side has four and a 2.8 m one).
func _build_perimeter(track_length: float, track_width: float) -> void:
	var plastic := StandardMaterial3D.new()
	plastic.albedo_texture = Assets.texture(TEX + ("downpipe/pipe_umcc.jpg" if umcc else "downpipe/pipe_kettering.jpg" if kettering else "downpipe/pipe_ews.jpg" if ews else "downpipe/pipe_rug.jpg" if rug else ("downpipe/pipe_worn.jpg" if holbeach else "downpipe/pipe_diff.jpg")))
	plastic.roughness = 0.38
	if st_austell: # (black)
		plastic.albedo_color = Color8(0x2a, 0x2a, 0x2c)
	plastic.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = Assets.texture(TEX + "downpipe/pine_diff.jpg")
	wood.roughness = 0.8
	var joint := _plain(Color8(0x55, 0x54, 0x50), 0.8)
	var h := PIPE / 2.0
	var count := 0
	for side in [[Vector2(0, h), Vector2(1, 0), track_length], [Vector2(track_length - h, 0), Vector2(0, 1), track_width],
			[Vector2(track_length, track_width - h), Vector2(-1, 0), track_length], [Vector2(h, track_width), Vector2(0, -1), track_width]]:
		var from: Vector2 = side[0]
		var along: Vector2 = side[1]
		var turn := -along.angle()
		var lengths := pipe_lengths(side[2])
		var at := PIPE
		for i in lengths.size():
			var size: float = lengths[i]
			var mid := from + along * (at + size / 2.0)
			# (a hair's gap where two lengths meet, with the joint inside showing)
			var pipe := _mesh(hall, _beam_mesh(size - 0.003, PIPE, PIPE, PIPE_CORNER, PIPE_LENGTH, count * 0.37), plastic, Vector3(mid.x, 0, mid.y))
			pipe.rotation.y = turn
			pipe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			count += 1
			at += size
			if i < lengths.size() - 1:
				var p := from + along * at
				_box(hall, joint, Vector3(0.1, PIPE_WOOD, PIPE_WOOD), Vector3(p.x, h, p.y)).rotation.y = turn
		# The L-piece at this side's start: one arm into this side's pipe and
		# one (from the other side's face) into the last side's.
		var spare := (PIPE - PIPE_WOOD) / 2.0
		var across := Vector2(-along.y, along.x)
		for arm in [[along, spare, 0.15, 0.0], [across, PIPE - spare, 0.15, 1.0]]:
			var c: Vector2
			var long: float = arm[2] - arm[1]
			if arm[3] == 0.0:
				c = from + along * (arm[1] + long / 2.0)
			else:
				c = from + along * h + across * (arm[1] + long / 2.0 - h)
			var block := _box(hall, wood, Vector3(long, PIPE_WOOD, PIPE_WOOD), Vector3(c.x, h, c.y), true)
			block.rotation.y = -(arm[0] as Vector2).angle()


## The barrier pieces cut to fit inside the perimeter: one that reaches the
## track's edge stops against the downpipe (just inside it, so a slanted end
## leaves no gap) instead of coming out of the other side.
static func _fitted(pipes: Array, track_length: float, track_width: float) -> Array:
	var out: Array = []
	var low := PIPE / 2.0
	for pipe in pipes:
		var a: Vector2 = pipe.a
		var d: Vector2 = pipe.b - a
		var from := 0.0
		var to := 1.0
		for side in [[a.x, d.x, track_length - low], [a.y, d.y, track_width - low]]:
			if absf(side[1]) < 1e-9:
				if side[0] < low or side[0] > side[2]:
					to = -1.0
				continue
			var t0: float = (low - side[0]) / side[1]
			var t1: float = (side[2] - side[0]) / side[1]
			from = maxf(from, minf(t0, t1))
			to = minf(to, maxf(t0, t1))
		if to <= from:
			continue
		var cut: Dictionary = pipe.duplicate()
		if from > 0.0:
			cut.a = a + d * from
		if to < 1.0:
			cut.b = a + d * to
			cut.oval = false # (its loop would be past the downpipe)
		out.append(cut)
	return out


## The lengths of downpipe along a side this long: 4 m ones, then what's left,
## between the corners.
static func pipe_lengths(side: float) -> Array:
	var out: Array = []
	var left := side - 2.0 * PIPE
	while left > PIPE_LENGTH + 0.005:
		out.append(PIPE_LENGTH)
		left -= PIPE_LENGTH
	if left > 0.005:
		out.append(left)
	return out


# Barrier pieces: square foam beams wrapped in glass-fibre filament tape,
# screwed together, with a translucent strap loop ("woggle") on the end of
# oval pieces.
func _build_barriers(pipes: Array) -> void:
	var barrier_mat := StandardMaterial3D.new()
	barrier_mat.albedo_texture = Assets.texture(TEX + "tape/tape_diff.jpg")
	barrier_mat.albedo_color = Color(1.35, 1.35, 1.35).linear_to_srgb()
	barrier_mat.normal_enabled = true
	barrier_mat.normal_texture = Assets.texture(TEX + "tape/tape_nor_gl.jpg")
	barrier_mat.normal_scale = 0.35
	barrier_mat.roughness = 0.75
	barrier_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if ews: # (theirs are wrapped in black)
		barrier_mat.albedo_color = Color8(0x3a, 0x3d, 0x44)
		barrier_mat.roughness = 0.36
	if kettering: # (black, with striped tape along the top)
		barrier_mat.albedo_texture = Assets.texture(TEX + "tape/tape_kettering.jpg")
		barrier_mat.albedo_color = Color.WHITE
		barrier_mat.normal_enabled = false
		barrier_mat.roughness = 0.5
	if fod or holbeach or rug or umcc: # white plastic pipe, like the perimeter's
		barrier_mat.albedo_texture = Assets.texture(TEX + ("downpipe/pipe_umcc.jpg" if umcc else "downpipe/pipe_rug.jpg" if rug else ("downpipe/pipe_worn.jpg" if holbeach else "downpipe/pipe_diff.jpg")))
		barrier_mat.albedo_color = Color.WHITE
		barrier_mat.normal_enabled = false
		barrier_mat.roughness = 0.38
	var woggle_mat := StandardMaterial3D.new()
	woggle_mat.albedo_color = Color(0xf1 / 255.0, 0xef / 255.0, 0xe8 / 255.0, 0.88)
	woggle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	woggle_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	woggle_mat.roughness = 0.45
	var woggle_mesh := CylinderMesh.new()
	woggle_mesh.top_radius = 1.0
	woggle_mesh.bottom_radius = 1.0
	woggle_mesh.height = BEAM_H * 0.9
	woggle_mesh.radial_segments = 48
	woggle_mesh.rings = 1
	woggle_mesh.cap_top = false
	woggle_mesh.cap_bottom = false

	# Where piece ends meet, and in which directions the pieces leave.
	var ends := {}
	_build_hoses(_curves(pipes, "flex"))
	var curves := _curves(pipes)
	pipes = pipes.filter(func(p) -> bool: return not p.has("curve") and not p.has("flex"))
	for pts in curves:
		_add_end(ends, pts[0], (pts[1] - pts[0]).normalized())
		_add_end(ends, pts[-1], (pts[-2] - pts[-1]).normalized())
	for pipe in pipes:
		var a: Vector2 = pipe.a
		var b: Vector2 = pipe.b
		var seg_len := a.distance_to(b)
		if seg_len < 0.01:
			continue
		var d := (b - a) / seg_len
		_add_end(ends, a, d)
		_add_end(ends, b, -d)

	var fixings: Array = []
	var beam_index := 0
	for pipe in pipes:
		var a: Vector2 = pipe.a
		var b: Vector2 = pipe.b
		var full_length := a.distance_to(b)
		if full_length < 0.01:
			continue
		var u := (b - a) / full_length
		var angle := atan2(u.y, u.x)
		# Square beams overlap a little at the ends so corners close up; an
		# oval piece's beam stops where its strap loop begins.
		var start_extend := _extension(ends, a, -u)
		var start := a - u * start_extend
		var end_trim := TrackGeometry.OVAL_LOOP_RADIUS * 0.75 if pipe.oval else -_extension(ends, b, u)
		var finish := b - u * end_trim
		var length := start.distance_to(finish)

		var beam := MeshInstance3D.new()
		beam.mesh = _beam_mesh(length, BEAM_W, BEAM_H, BEAM_CORNER, PIPE_LENGTH, beam_index * 0.37) if fod or holbeach or rug or umcc else _beam_mesh(length)
		beam.material_override = barrier_mat
		var mid := (start + finish) / 2.0
		beam.position = Vector3(mid.x, 0, mid.y)
		beam.rotation.y = -angle
		# Alternate beams are a fraction of a millimetre bigger, so faces that
		# still touch never sit exactly on top of each other.
		var grow := 1.0 if beam_index % 2 == 0 else 1.012
		beam.scale = Vector3(1, grow, grow)
		beam_index += 1
		hall.add_child(beam)

		# Screws with washers near each end, where the pieces are joined.
		for along in ([0.09] if pipe.oval else [0.09, full_length - 0.09]):
			if along <= 0.0 or along >= full_length:
				continue
			var p: Vector2 = a + u * along
			fixings.append(Transform3D(Basis.IDENTITY, Vector3(p.x, BEAM_H + 0.0008, p.y)))

		if pipe.oval:
			var woggle := MeshInstance3D.new()
			woggle.mesh = woggle_mesh
			woggle.material_override = woggle_mat
			woggle.position = Vector3(b.x, BEAM_H * 0.45, b.y)
			woggle.rotation.y = -angle
			woggle.scale = Vector3(TrackGeometry.OVAL_LOOP_RADIUS * 1.15, 1, TrackGeometry.OVAL_LOOP_RADIUS)
			hall.add_child(woggle)

	_build_curves(curves, ends, barrier_mat)

	if not fixings.is_empty():
		var washer := CylinderMesh.new()
		washer.top_radius = 0.009
		washer.bottom_radius = 0.009
		washer.height = 0.0015
		washer.radial_segments = 16
		var screw := CylinderMesh.new()
		screw.top_radius = 0.0045
		screw.bottom_radius = 0.005
		screw.height = 0.0025
		screw.radial_segments = 12
		_multimesh(hall, washer, _plain(Color8(0xb9, 0xbc, 0xc0), 0.35, 0.8), fixings, false)
		var lifted: Array = []
		for t in fixings:
			lifted.append((t as Transform3D).translated(Vector3(0, 0.0018, 0)))
		_multimesh(hall, screw, _plain(Color8(0x3a, 0x3c, 0x40), 0.4, 0.6), lifted, false)


## The curves among the pipes, each as the points along it. (One that runs off
## the track's edge and back is more than one.)
static func _curves(pipes: Array, key := "curve") -> Array:
	var out: Array = []
	var number := -1
	for pipe in pipes:
		if not pipe.has(key) or (pipe.a as Vector2).distance_to(pipe.b) < 0.001:
			continue
		if pipe[key] != number or (out.back()[-1] as Vector2).distance_to(pipe.a) > 0.001:
			out.append(PackedVector2Array([pipe.a]))
			number = pipe[key]
		out.back().append(pipe.b)
	return out


## The flexible barriers, from the Rug Racers' photos: the low rubber strip that covers
## cables, flat underneath with sloping sides, in red and white bands. The grey tape that
## holds it down sticks out from under it. One mesh for all of them.
func _build_hoses(runs: Array) -> void:
	if runs.is_empty():
		return
	var hose := SurfaceTool.new()
	hose.begin(Mesh.PRIMITIVE_TRIANGLES)
	var section: Array = [Vector2(0.5, 0.0), Vector2(0.5, 0.15), Vector2(0.25, 0.92), Vector2(0.2, 1.0), Vector2(-0.2, 1.0), Vector2(-0.25, 0.92), Vector2(-0.5, 0.15), Vector2(-0.5, 0.0), Vector2(0.5, 0.0)]
	section = section.map(func(v: Vector2) -> Vector2: return v * Vector2(HOSE_W, HOSE_H))
	var count := 0
	var skirts: Array = []
	for pts: PackedVector2Array in runs:
		count = _sweep(hose, count, pts, HOSE_W, HOSE_H, 0.0, section)
		var total := 0.0
		for i in range(1, pts.size()):
			total += pts[i].distance_to(pts[i - 1])
		# Tape near both ends and about every 70 cm.
		var gaps := maxi(1, roundi(total / 0.7))
		for k in gaps + 1:
			var at := clampf(total * k / gaps, 0.09, maxf(total - 0.09, 0.09))
			for i in range(1, pts.size()):
				var step := pts[i].distance_to(pts[i - 1])
				if at > step and i < pts.size() - 1:
					at -= step
					continue
				var u := (pts[i] - pts[i - 1]) / step
				var mid := pts[i - 1] + u * minf(at, step)
				skirts.append([mid - u * 0.055, mid + u * 0.055, HOSE_W + 0.05, Color8(0x5c, 0x5f, 0x64)])
				break
	hose.generate_normals()
	var picture := Image.create(1, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		picture.set_pixel(0, y, HOSE_RED if y < 32 else HOSE_WHITE)
	picture.generate_mipmaps()
	var skin := _plain(Color.WHITE, 0.45)
	skin.albedo_texture = ImageTexture.create_from_image(picture)
	skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mesh(hall, hose.commit(), skin, Vector3.ZERO)
	_lines_on_floor(skirts, 0.0022, 0.6)


## Tape stuck to the floor: masking tape, and the orange kind under it.
func _build_tapes(tapes: Array, orange: Array) -> void:
	for kind in [[orange, FlexPiece.ORANGE_WIDE, ORANGE_TAPE, 0.0016], [tapes, FlexPiece.TAPE_WIDE, TAPE_COLOUR, 0.0019]]:
		var lines: Array = []
		for t: PackedVector2Array in kind[0]:
			for i in range(1, t.size()):
				lines.append([t[i - 1], t[i], kind[1], kind[2]])
		_lines_on_floor(lines, kind[3], 0.85)


## Bot dots: thin discs flat on the carpet, all of them one mesh.
func _build_dots(dots: Array) -> void:
	if dots.is_empty():
		return
	const AROUND := 40
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var first := 0
	for d in dots:
		st.set_color(DOT_COLOURS[d.colour])
		st.add_vertex(Vector3(d.c.x, FloorPiece.DOT_HIGH, d.c.y))
		for k in AROUND:
			var out := Vector2.from_angle(TAU * k / AROUND) * float(d.r)
			st.add_vertex(Vector3(d.c.x + out.x, FloorPiece.DOT_HIGH, d.c.y + out.y))
		for k in AROUND:
			for i in [first, first + 1 + k, first + 1 + (k + 1) % AROUND]:
				st.add_index(i)
		first += AROUND + 1
	var mat := _plain(Color.WHITE, 0.9)
	mat.metallic_specular = 0.1 # (matt)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	_mesh(hall, st.commit(), mat, Vector3.ZERO, false)


## Every curve's strips, dowels and tape: one mesh of each for all of them.
func _build_curves(curves: Array, ends: Dictionary, barrier_mat: StandardMaterial3D) -> void:
	if curves.is_empty():
		return
	var strips := SurfaceTool.new()
	var dowels := SurfaceTool.new()
	var tape := SurfaceTool.new()
	for st in [strips, dowels, tape]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var counts := [0, 0, 0] # vertices so far in each
	var joins := 0
	for pts: PackedVector2Array in curves:
		var line := pts.duplicate()
		var total := 0.0
		for i in range(1, pts.size()):
			total += pts[i].distance_to(pts[i - 1])
		for end in 2:
			var from := pts.duplicate()
			if end == 1:
				from.reverse()
			var out := (from[0] - from[1]).normalized()
			var more := _extension(ends, from[0], out)
			line[0 if end == 0 else -1] = from[0] + out * more
			counts[1] = _sweep(dowels, counts[1], _end_of(from, out, more, minf(DOWEL_LONG, total * 0.4)),
				(STRIP_OUT - STRIP_THICK) * 2.0, DOWEL_H, 0.002)
			# Taped where it joins another piece: over both when that carries
			# straight on, else just round this one's end.
			var joined := false
			for dir: Vector2 in ends.get(_end_key(from[0]), []):
				if dir.distance_to(-out) < 1e-4:
					continue
				joined = true
				if dir.dot(out) > 0.985:
					out = dir
					more = CURVE_TAPE
			if joined:
				# (two curves' tapes can overlap: never quite the same size)
				var grow := 1.04 if joins % 2 == 0 else 1.055
				joins += 1
				counts[2] = _sweep(tape, counts[2], _end_of(from, out, more, minf(CURVE_TAPE, total * 0.3)),
					BEAM_W * grow, BEAM_H * grow, BEAM_CORNER)
		counts[0] = _add_strips(strips, counts[0], line)
	_mesh(hall, strips.commit(), _plain(Color8(0xf2, 0xec, 0xd8), 0.35), Vector3.ZERO)
	dowels.generate_normals()
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = Assets.texture(TEX + "downpipe/pine_diff.jpg")
	wood.albedo_color = Color8(0xcc, 0xc0, 0xb0)
	wood.roughness = 0.8
	_mesh(hall, dowels.commit(), wood, Vector3.ZERO, false)
	if joins > 0:
		tape.generate_normals()
		tape.generate_tangents()
		var silver := barrier_mat.duplicate() as StandardMaterial3D
		silver.albedo_color = Color8(0xd6, 0xd8, 0xda)
		silver.roughness = 0.5
		_mesh(hall, tape.commit(), silver, Vector3.ZERO, false)


## The first `inside` metres of a line, begun `outside` metres before it.
static func _end_of(pts: PackedVector2Array, out: Vector2, outside: float, inside: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	if outside > 0.0:
		line.append(pts[0] + out * outside)
	line.append(pts[0])
	var left := inside
	for i in range(1, pts.size()):
		var step := pts[i].distance_to(pts[i - 1])
		if step >= left:
			line.append(pts[i - 1].lerp(pts[i], left / step))
			break
		line.append(pts[i])
		left -= step
	return line


## Which way is across a line at each of its points: mitred, so what's drawn
## along it is as wide between the points as at its ends.
static func _across(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in pts.size():
		var before := (pts[k] - pts[k - 1]).normalized() if k > 0 else (pts[1] - pts[0]).normalized()
		var after := (pts[k + 1] - pts[k]).normalized() if k < pts.size() - 1 else before
		var u := (before + after).normalized()
		out.append(Vector2(-u.y, u.x) / maxf(u.dot(before), 0.5))
	return out


## Adds the two strips of a curve. Returns how many vertices there are now.
static func _add_strips(st: SurfaceTool, base: int, pts: PackedVector2Array) -> int:
	var across := _across(pts)
	var last := pts.size() - 1
	for side in [1.0, -1.0]:
		var hi: float = STRIP_OUT if side > 0.0 else STRIP_THICK - STRIP_OUT
		var lo := hi - STRIP_THICK
		# Its faces, each from one edge to another: [across, up] and which way it looks.
		for face in [[hi, 0.0, hi, STRIP_H, 1.0], [hi, STRIP_H, lo, STRIP_H, 0.0], [lo, STRIP_H, lo, 0.0, -1.0]]:
			for k in pts.size():
				var a := across[k].normalized() * float(face[4])
				st.set_normal(Vector3(a.x, 0, a.y) if face[4] != 0.0 else Vector3.UP)
				for e in [0, 2]:
					var at := pts[k] + across[k] * float(face[e])
					st.add_vertex(Vector3(at.x, face[e + 1], at.y))
				if k < last:
					var p := base + k * 2
					for v in [p, p + 1, p + 2, p + 1, p + 3, p + 2]:
						st.add_index(v)
			base += pts.size() * 2
		for k in [0, last]:
			var u := Vector2(across[k].y, -across[k].x) * (-1.0 if k == 0 else 1.0)
			st.set_normal(Vector3(u.x, 0, u.y))
			for corner in [[hi, 0.0], [hi, STRIP_H], [lo, STRIP_H], [lo, 0.0]]:
				var at := pts[k] + across[k] * float(corner[0])
				st.add_vertex(Vector3(at.x, corner[1], at.y))
			for v in ([0, 2, 1, 0, 3, 2] if k == 0 else [0, 1, 2, 0, 2, 3]):
				st.add_index(base + v)
			base += 4
	return base


## Adds a beam like _beam_mesh's, bent along a line of points on the floor.
## Returns how many vertices there are now.
static func _sweep(st: SurfaceTool, base: int, pts: PackedVector2Array, wide: float, high: float, corner: float, section: Array = []) -> int:
	if section.is_empty():
		section = _beam_section(wide, high, corner)
	var n := section.size()
	var along := [0.0]
	for i in range(1, n):
		along.append(along[i - 1] + (section[i] as Vector2).distance_to(section[i - 1]))
	var perimeter: float = along[n - 1]
	var across := _across(pts)
	var far := 0.0
	for k in pts.size():
		if k > 0:
			far += pts[k].distance_to(pts[k - 1])
		for i in n:
			var s: Vector2 = section[i]
			var at := pts[k] + across[k] * s.x
			st.set_uv(Vector2(along[i] / perimeter, far / TAPE_TILE))
			st.add_vertex(Vector3(at.x, s.y, at.y))
	for k in pts.size() - 1:
		for i in n - 1:
			var p := base + k * n + i
			for v in [p, p + 1, p + n, p + 1, p + n + 1, p + n]:
				st.add_index(v)
	for cap in 2:
		var start := base + pts.size() * n + cap * (n + 1)
		var at := pts[-cap]
		st.set_uv(Vector2(0.5, 0.0))
		st.add_vertex(Vector3(at.x, high / 2.0, at.y))
		for i in n:
			var s: Vector2 = section[i]
			st.set_uv(Vector2(0.5 + s.x / BEAM_W, s.y / TAPE_TILE))
			st.add_vertex(Vector3(at.x + across[-cap].x * s.x, s.y, at.y + across[-cap].y * s.x))
		for i in n - 1:
			for v in ([start, start + 2 + i, start + 1 + i] if cap == 0 else [start, start + 1 + i, start + 2 + i]):
				st.add_index(v)
	return base + pts.size() * n + 2 * (n + 1)


func _end_key(p: Vector2) -> String:
	return "%d,%d" % [roundi(p.x * 200.0), roundi(p.y * 200.0)]


func _add_end(ends: Dictionary, p: Vector2, dir: Vector2) -> void:
	var key := _end_key(p)
	if not ends.has(key):
		ends[key] = []
	ends[key].append(dir)


## How far to extend a beam past its end point: enough to close up an angled
## corner, but not where pieces carry straight on (coplanar faces flicker).
func _extension(ends: Dictionary, p: Vector2, outward: Vector2) -> float:
	var others: Array = []
	for dir in ends.get(_end_key(p), []):
		if absf(dir.x + outward.x) + absf(dir.y + outward.y) > 1e-6:
			others.append(dir)
	if others.is_empty():
		return 0.0
	for dir in others:
		if dir.x * outward.x + dir.y * outward.y > 0.985:
			return 0.0
	return BEAM_W * 0.35


## A beam's cross-section: [across, up], once round it.
static func _beam_section(wide: float, high: float, corner: float) -> Array:
	var section: Array = []
	var hw := wide / 2.0
	var corners := [
		[hw - corner, corner, -PI / 2],
		[hw - corner, high - corner, 0.0],
		[-hw + corner, high - corner, PI / 2],
		[-hw + corner, corner, PI],
	]
	for c in corners:
		for i in 5:
			var ang: float = c[2] + (i / 4.0) * (PI / 2)
			section.append(Vector2(c[0] + cos(ang) * corner, c[1] + sin(ang) * corner))
	section.append(section[0])
	return section


## A square beam with rounded edges, lying along x, standing on y = 0. Its
## texture goes once round it and covers `tile` metres along it.
func _beam_mesh(length: float, wide := BEAM_W, high := BEAM_H, corner := BEAM_CORNER, tile := TAPE_TILE, shift := 0.0) -> ArrayMesh:
	var section := _beam_section(wide, high, corner)
	var along := [0.0]
	for i in range(1, section.size()):
		along.append(along[i - 1] + (section[i] as Vector2).distance_to(section[i - 1]))
	var perimeter: float = along[along.size() - 1]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := section.size()
	for end in [-1.0, 1.0]:
		var x: float = end * length / 2.0
		for i in n:
			var s: Vector2 = section[i]
			st.set_uv(Vector2(along[i] / perimeter, shift + x / tile))
			st.add_vertex(Vector3(x, s.y, s.x))
	# Godot's front faces wind clockwise (three.js: anticlockwise), so each
	# triangle of the web version is reversed.
	for i in n - 1:
		st.add_index(i)
		st.add_index(i + 1)
		st.add_index(n + i)
		st.add_index(i + 1)
		st.add_index(n + i + 1)
		st.add_index(n + i)
	# End caps.
	for cap in [[-1.0, true], [1.0, false]]:
		var start := 2 * n + (0 if cap[0] < 0 else n + 1)
		var x: float = cap[0] * length / 2.0
		st.set_uv(Vector2(0.5, shift + x / tile))
		st.add_vertex(Vector3(x, high / 2.0, 0))
		for i in n:
			var s: Vector2 = section[i]
			st.set_uv(Vector2(0.5 + s.x / wide, shift + (x + s.y) / tile))
			st.add_vertex(Vector3(x, s.y, s.x))
		for i in n - 1:
			if cap[1]:
				st.add_index(start)
				st.add_index(start + 2 + i)
				st.add_index(start + 1 + i)
			else:
				st.add_index(start)
				st.add_index(start + 1 + i)
				st.add_index(start + 2 + i)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


# Rubber corner markers: shallow dishes, flush at the rim and 10 mm high in
# the middle (the same shape the physics drives over).
func _build_markers(track) -> void:
	var r := CarPhysics.BUMP_RADIUS
	var profile := [Vector2(0, 0), Vector2(r, 0)]
	for k in range(1, 11):
		var rr := r * (1.0 - k / 10.0)
		profile.append(Vector2(rr, CarPhysics.BUMP_HEIGHT * (1.0 - rr * rr / (r * r))))
	var mesh := _lathe(profile, 40)
	var mats := {
		"yellow": _plain(Color8(0xf2, 0xc2, 0x18), 0.55),
		"red": _plain(Color8(0xd9, 0x53, 0x1e), 0.55),
	}
	for marker in track.markers:
		var c: Vector2 = marker.c
		_mesh(hall, mesh, mats[marker.colour], Vector3(c.x, 0.0005, c.y))


func _lathe(profile: Array, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := profile.size()
	for k in segments + 1:
		var t := TAU * k / segments
		for i in rows:
			var p: Vector2 = profile[i]
			st.add_vertex(Vector3(p.x * cos(t), p.y, p.x * sin(t)))
	for k in segments:
		for i in rows - 1:
			var a := k * rows + i
			var b := k * rows + i + 1
			var c := (k + 1) * rows + i
			var d := (k + 1) * rows + i + 1
			# (a, b, c) and (b, d, c) are anticlockwise seen from outside.
			st.add_index(a)
			st.add_index(c)
			st.add_index(b)
			st.add_index(b)
			st.add_index(c)
			st.add_index(d)
	st.generate_normals()
	return st.commit()


# Start / finish line and a direction chevron.
func _build_start_line(track) -> void:
	if not track.has_start_line:
		return
	var a := Vector2(track.line_ax, track.line_ay)
	var b := Vector2(track.line_bx, track.line_by)
	var dir := Vector2(track.line_dx, track.line_dy)
	var centre := Vector2(track.line_cx, track.line_cy)
	var seg_len := a.distance_to(b)
	var img := Image.create(64, 16, false, Image.FORMAT_RGBA8)
	for x in 8:
		for y in 2:
			img.fill_rect(Rect2i(x * 8, y * 8, 8, 8), Color8(0xf4, 0xf4, 0xf4) if (x + y) % 2 == 0 else Color8(0x11, 0x11, 0x11))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.9
	mat.uv1_scale = Vector3(maxf(1.0, seg_len / 0.16), 1, 1)
	var plane := PlaneMesh.new()
	plane.size = Vector2(seg_len, 0.08)
	var mid := (a + b) / 2.0
	var line := _mesh(hall, plane, mat, Vector3(mid.x, 0.002, mid.y), false)
	line.rotation.y = -atan2(b.y - a.y, b.x - a.x)

	var arrow := ArrayMesh.new()
	var verts := PackedVector3Array([
		Vector3(0.22, 0, 0), Vector3(0.02, 0, 0), Vector3(-0.05, 0, -0.16),
		Vector3(0.22, 0, 0), Vector3(-0.05, 0, 0.16), Vector3(0.02, 0, 0),
	])
	var normals := PackedVector3Array()
	for i in 6:
		normals.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var chevron_mat := _plain(Color(1, 1, 1, 0.35), 0.9)
	chevron_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	chevron_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var chevron := _mesh(hall, arrow, chevron_mat, Vector3(centre.x + dir.x * 0.6, 0.002, centre.y + dir.y * 0.6), false)
	chevron.rotation.y = -atan2(dir.y, dir.x)


# The finals grid placed in the designer: a painted bracket per position.
func _build_grid(track) -> void:
	if not track.own_grid:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for g in track.grid_marks:
		var u := Vector2(cos(g[2]), sin(g[2]))
		var n := Vector2(-u.y, u.x)
		for r in TrackGeometry.GRID_MARK:
			var q: Array = []
			for k in [[r[0], r[2]], [r[1], r[2]], [r[1], r[3]], [r[0], r[3]]]:
				var p: Vector2 = Vector2(g[0], g[1]) + u * k[0] + n * k[1]
				q.append(Vector3(p.x, 0, p.y))
			for i in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(q[i])
	var paint := _plain(Color(0.94, 0.94, 0.94), 0.9)
	_mesh(hall, st.commit(), paint, Vector3(0, 0.002, 0), false)


## The Forest of Dean's rostrum: their black folding stage, open at the front,
## back towards the curtain as far as there's room, with one flight of steps at the
## drivers' right. Where they stand and walk is as for the other one.
func _build_stage(placement: Dictionary, side: String) -> void:
	var group := Node3D.new()
	group.name = "Rostrum"
	group.position = Vector3(placement.x, 0, placement.y)
	group.rotation.y = -placement.facing
	hall.add_child(group)
	# Local frame: +x faces the track, z runs along it to the drivers' right.
	var span: float = placement.span
	var front := 0.65
	var wall_at: float = (Vector3(placement.x, 0, placement.y) - Vector3(bounds.minX, 0, bounds.minZ)).dot(Vector3(absf(cos(placement.facing)), 0, absf(sin(placement.facing))))
	if side in ["right", "bottom"]:
		wall_at = (bounds.maxX - placement.x) if side == "right" else (bounds.maxZ - placement.y)
	var back := -0.65
	var open: bool = not margins[side].pitTables
	for t in placed_tables: # (nor through anyone's table)
		var p := group.transform.affine_inverse() * Vector3(t.x, 0, t.y)
		if p.x < front and absf(p.z) < span / 2.0 + 1.2:
			open = false
	if open:
		back = -clampf(wall_at - 0.35, 0.65, 1.55)
	var deep := front - back
	var mid := (front + back) / 2.0
	var top := _plain(Color8(0x1c, 0x1d, 0x1f), 0.8)
	var black := _plain(Color8(0x14, 0x15, 0x17), 0.45, 0.3)
	var steel := _plain(Color8(0x9a, 0x9e, 0xa2), 0.4, 0.6)
	var yellow := _plain(Color8(0xe8, 0xb4, 0x12), 0.6)
	var units := maxi(1, roundi(span / 1.85))
	var wide := span / units
	for i in units:
		var z := -span / 2.0 + (i + 0.5) * wide
		_box(group, top, Vector3(deep, 0.05, wide - 0.012), Vector3(mid, deck_height - 0.025, z), true)
		_box(group, steel, Vector3(0.02, 0.05, wide - 0.012), Vector3(front - 0.005, deck_height - 0.03, z))
		_box(group, steel, Vector3(0.02, 0.05, wide - 0.012), Vector3(back + 0.005, deck_height - 0.03, z))
		# Folding legs: two frames a unit, crossed underneath, on castors.
		var under := deck_height - 0.05
		for s: float in [-1.0, 1.0]:
			var at := z + s * (wide / 2.0 - 0.12)
			for x: float in [front - 0.12, back + 0.12]:
				_tube(group, black, 0.02, Vector3(x, 0, at), Vector3(x, under, at)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_tube(group, black, 0.014, Vector3(back + 0.12, 0.12, at), Vector3(front - 0.12, 0.12, at))
			for x: float in [front - 0.12, back + 0.12]:
				_tube(group, black, 0.012, Vector3(x, 0.12, at), Vector3(x, under, z))
				_box(group, black, Vector3(0.11, 0.1, 0.045), Vector3(x, 0.05, z + s * 0.2))
		for x: float in [front - 0.12, back + 0.12]:
			_box(group, black, Vector3(0.04, 0.05, 0.6), Vector3(x, 0.13, z))
	# The steps, with yellow edges and a rail.
	var end := 1.0
	var treads := RostrumStand.treads(deck_height, TrackGeometry.STEPS_RUN)
	var at := func(x: float, y: float, out: float) -> Vector3: return Vector3(x - 0.1, y, end * (span / 2.0 + out))
	for t: Dictionary in treads:
		_box(group, top, Vector3(0.8, 0.03, t.deep + 0.03), at.call(0.0, t.top - 0.015, t.out), true)
		_box(group, yellow, Vector3(0.805, 0.034, 0.05), at.call(0.0, t.top - 0.015, t.out + t.deep / 2.0 - 0.005))
	var foot: float = treads[0].out + treads[0].deep / 2.0
	for x: float in [-0.42, 0.42]:
		_tube(group, black, 0.02, at.call(x, 0.02, foot), at.call(x, deck_height, 0.0))
	_tube(group, black, 0.02, at.call(-0.42, 0.0, foot), at.call(-0.42, 0.95, foot))
	_tube(group, black, 0.02, at.call(-0.42, 0.95, foot), at.call(-0.42, deck_height + 1.0, 0.0))
	_tube(group, black, 0.016, at.call(-0.42, 0.5, foot), at.call(-0.42, deck_height + 0.5, 0.0))
	_tube(group, black, 0.02, at.call(-0.42, deck_height, 0.0), at.call(-0.42, deck_height + 1.0, 0.0))


## Holbeach's carpet carries on past the track to the walls, but for the
## drivers' side and anywhere the wall's far off.
func _carpet_to_walls(material: ShaderMaterial, rostrum_side: String) -> void:
	var size := carpet_rect.size
	var most := 0.7
	var deep := HallMargins.WALL_DEPTH
	var out := {}
	for side in HallMargins.SIDES:
		out[side] = margins[side].gap + deep if side != rostrum_side and margins[side].gap <= most else 0.0
	for r: Rect2 in [Rect2(-out.left, -out.top, out.left, size.y + out.top + out.bottom), Rect2(size.x, -out.top, out.right, size.y + out.top + out.bottom),
			Rect2(0, -out.top, size.x, out.top), Rect2(0, size.y, size.x, out.bottom)]:
		if r.size.x > 0.0 and r.size.y > 0.0:
			var strip := PlaneMesh.new()
			strip.size = r.size
			ground.append(_mesh(hall, strip, material, Vector3(r.get_center().x, 0, r.get_center().y)))


## The Holbeach club's staging: black boards edged in aluminium on folding
## trusses, back against the wall (this far from the track) between two heaters.
## At each end a black block of steps, in front of the heater, leads up to the
## front of it.
func _build_truss_stage(placement: Dictionary, wall: float) -> void:
	var group := Node3D.new()
	group.name = "Rostrum"
	group.position = Vector3(placement.x, 0, placement.y)
	group.rotation.y = -placement.facing
	hall.add_child(group)
	# Local frame: +x faces the track, z runs along it to the drivers' right.
	const FRONT := 0.6
	var behind := wall - minf(1.3, wall - HallMargins.WALL_DEPTH - TrackGeometry.ROSTRUM_FRONT)
	var back := 0.01 - behind if behind < 1.3 else -0.6
	var span: float = placement.span
	var top := _plain(Color8(0x20, 0x21, 0x23), 0.75)
	var alu := _plain(Color8(0xc4, 0xc8, 0xcc), 0.38, 0.55)
	var units := maxi(1, roundi(span))
	var wide := span / units
	for i in units:
		var z := -span / 2.0 + (i + 0.5) * wide
		_box(group, top, Vector3(FRONT - back, 0.03, wide - 0.008), Vector3((FRONT + back) / 2.0, deck_height - 0.015, z), true)
	for x: float in [FRONT, back]:
		_box(group, alu, Vector3(0.012, 0.045, span), Vector3(x, deck_height - 0.024, 0), true)
	for s: float in [-1.0, 1.0]:
		_box(group, alu, Vector3(FRONT - back, 0.045, 0.012), Vector3((FRONT + back) / 2.0, deck_height - 0.024, s * span / 2.0))
	# The trusses: a leg every half metre, crossed between, front and back.
	var under := deck_height - 0.04
	var tubes: Array = []
	var tube := func(a: Vector3, b: Vector3, radius: float) -> void:
		var along := b - a
		var side := along.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		tubes.append(Transform3D(Basis(side * radius, along, side.cross(along.normalized()) * radius), (a + b) / 2.0))
	var cells := units * 2
	for x: float in [FRONT - 0.04, back + 0.04]:
		for i in cells + 1:
			var z := -span / 2.0 + 0.03 + (span - 0.06) * i / cells
			tube.call(Vector3(x, 0, z), Vector3(x, under, z), 0.009)
			if i < cells:
				var next := z + (span - 0.06) / cells
				tube.call(Vector3(x, 0.01, z), Vector3(x, under, next), 0.008)
				tube.call(Vector3(x, under, z), Vector3(x, 0.01, next), 0.008)
	for i in units + 1:
		var z := -span / 2.0 + 0.03 + (span - 0.06) * i / units
		tube.call(Vector3(FRONT - 0.04, 0.01, z), Vector3(back + 0.04, under, z), 0.008)
		tube.call(Vector3(FRONT - 0.04, under, z), Vector3(back + 0.04, 0.01, z), 0.008)
	var rod := CylinderMesh.new()
	rod.top_radius = 1.0
	rod.bottom_radius = 1.0
	rod.height = 1.0
	rod.radial_segments = 6
	rod.rings = 0
	_multimesh(group, rod, alu, tubes, true)
	# The steps: solid blocks, the last step up being the deck itself.
	var black := _plain(Color8(0x19, 0x1a, 0x1c), 0.7)
	var hole := _plain(Color8(0x05, 0x05, 0x06), 0.9)
	var count := maxi(1, roundi(deck_height / RostrumStand.RISE) - 1)
	var rise := deck_height / (count + 1)
	var deep := minf(0.31, (TrackGeometry.STEPS_RUN - 0.04) / count)
	for s: float in [-1.0, 1.0]:
		for i in count: # the highest first, against the stage
			var h := rise * (count - i)
			var z := s * (span / 2.0 + 0.02 + deep * (i + 0.5))
			_box(group, black, Vector3(0.62, h, deep), Vector3(FRONT - 0.33, h / 2.0, z), true)
			_box(group, black, Vector3(0.64, 0.02, deep + 0.015), Vector3(FRONT - 0.33, h - 0.01, z + s * 0.008))
		if count > 1:
			_box(group, hole, Vector3(0.004, 0.035, 0.11), Vector3(FRONT - 0.019, rise * count - 0.1, s * (span / 2.0 + 0.02 + deep / 2.0)))


## Rods along these lines, [from, to, radius], as one mesh.
func _rods(parent: Node3D, material: Material, lines: Array) -> void:
	var at: Array = []
	for line in lines:
		var along: Vector3 = line[1] - line[0]
		var side := along.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		at.append(Transform3D(Basis(side * float(line[2]), along, side.cross(along.normalized()) * float(line[2])), ((line[0] as Vector3) + line[1]) / 2.0))
	var rod := CylinderMesh.new()
	rod.top_radius = 1.0
	rod.bottom_radius = 1.0
	rod.height = 1.0
	rod.radial_segments = 8
	rod.rings = 0
	_multimesh(parent, rod, material, at, true)


## Hanging banners as one mesh, and their backs as another: each [cell, middle, size,
## the way it runs to its reader's right].
func _banners(parent: Node3D, specs: Array) -> void:
	if specs.is_empty():
		return
	var front := SurfaceTool.new()
	var back := SurfaceTool.new()
	for st in [front, back]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in specs.size():
		var right: Vector3 = specs[i][3]
		var out := right.cross(Vector3.UP)
		var size: Vector2 = specs[i][2]
		for st: SurfaceTool in [front, back]:
			st.set_normal(out if st == front else -out)
			for c in [[0.0, 0.0], [1.0, 0.0], [1.0, 1.0], [0.0, 1.0]]:
				st.set_uv(RugHall.cell_uv(specs[i][0], c[0], c[1]))
				st.add_vertex((specs[i][1] as Vector3) + right * (c[0] - 0.5) * size.x + Vector3.UP * (0.5 - c[1]) * size.y - (out * 0.004 if st == back else Vector3.ZERO))
			for v in ([0, 1, 2, 0, 2, 3] if st == front else [0, 2, 1, 0, 3, 2]):
				st.add_index(i * 4 + v)
	_mesh(parent, front.commit(), RugHall.sheet_material(), Vector3.ZERO)
	# (the print shows through the cloth, back to front)
	var behind := RugHall.sheet_material()
	behind.albedo_color = Color8(0x9c, 0x94, 0x92)
	behind.emission_enabled = false
	_mesh(parent, back.commit(), behind, Vector3.ZERO, false)


## The Rug Racers' staging: black ribbed boards edged in red on frames of clamped
## steel tube, rails all round, steps at both ends, and the banners tied to its front.
func _build_tube_stage(placement: Dictionary) -> void:
	var group := Node3D.new()
	group.name = "Rostrum"
	group.position = Vector3(placement.x, 0, placement.y)
	group.rotation.y = -placement.facing
	hall.add_child(group)
	# Local frame: +x faces the track, z runs along it to the drivers' right.
	const FRONT := 0.6
	const BACK := -0.65
	const TUBE := 0.019
	var span: float = placement.span
	var half := span / 2.0
	var steel := _plain(Color8(0xa6, 0xa9, 0xac), 0.4, 0.55)
	var board := _plain(Color8(0x1d, 0x1e, 0x21), 0.7)
	var red := _plain(Color8(0xd6, 0x36, 0x1c), 0.6)
	var units := maxi(1, roundi(span / 1.0))
	var wide := span / units
	_box(group, board, Vector3(FRONT - BACK, 0.035, span), Vector3((FRONT + BACK) / 2.0, deck_height - 0.018, 0), true)
	_box(group, red, Vector3(0.05, 0.037, span + 0.004), Vector3(FRONT - 0.022, deck_height - 0.0175, 0))
	var lines: Array = []
	var top := deck_height + 1.0
	var under := deck_height - 0.05
	var levels := range(maxi(1, int(under / 0.45))).map(func(k: int) -> float: return 0.12 + 0.45 * k)
	for i in units + 1:
		var z := -half + 0.02 + (span - 0.04) * i / units
		for x: float in [FRONT - 0.03, BACK + 0.03]:
			lines.append([Vector3(x, 0, z), Vector3(x, top, z), TUBE])
		for y: float in levels + [under]:
			lines.append([Vector3(FRONT - 0.03, y, z), Vector3(BACK + 0.03, y, z), TUBE * 0.9])
	for x: float in [FRONT - 0.03, BACK + 0.03]:
		for y: float in levels + [under, deck_height + 0.5, top]:
			lines.append([Vector3(x, y, -half), Vector3(x, y, half), TUBE])
	# The steps: a board edged in red on its own frame each, with a rail both sides.
	var treads := RostrumStand.treads(deck_height, TrackGeometry.STEPS_RUN)
	for s: float in [-1.0, 1.0]:
		for t: Dictionary in treads:
			var z: float = s * (half + t.out)
			_box(group, board, Vector3(0.9, 0.03, t.deep + 0.02), Vector3(0.02, t.top - 0.015, z), true)
			_box(group, red, Vector3(0.9, 0.032, 0.04), Vector3(0.02, t.top - 0.015, z + s * (t.deep / 2.0 - 0.012)))
			for x: float in [-0.43, 0.47]:
				lines.append([Vector3(x, 0, z), Vector3(x, t.top - 0.02, z), TUBE])
		var foot: float = s * (half + treads[0].out)
		for x: float in [-0.43, 0.47]:
			lines.append([Vector3(x, 0, foot), Vector3(x, 0.98, foot), TUBE])
			lines.append([Vector3(x, 0.98, foot), Vector3(x, top, s * half), TUBE])
			lines.append([Vector3(x, 0.52, foot), Vector3(x, deck_height + 0.5, s * half), TUBE * 0.9])
	_rods(group, steel, lines)
	# The banners: the club's big one in the middle, a sponsor's each side.
	var k := minf(1.0, span * 0.95 / 5.8)
	k = minf(k, (top - 0.1) / 2.1)
	var x := FRONT + 0.005
	var specs: Array = [["rug_big", Vector3(x + 0.01, top - 1.05 * k, 0), Vector2(2.0, 2.1) * k, Vector3.FORWARD]]
	for s: float in [-1.0, 1.0]:
		specs.append(["schu", Vector3(x, top - 0.6 * k, s * 1.96 * k), Vector2(1.9, 1.193) * k, Vector3.FORWARD])
		if deck_height > 0.95 and span > 6.5:
			specs.append(["sc", Vector3(x, deck_height - 0.42, s * (half - 0.62)), Vector2(1.08, 0.72), Vector3.FORWARD])
	_banners(group, specs)


## The banners round the pits' side of the track, on red and white posts: either
## side of the rostrum, and along the end on the drivers' left. They stand back
## from the track, so the drivers see all of it over them and marshals fit in front.
func _build_fence(placement: Dictionary, side: String, track_length: float, track_width: float) -> void:
	const OUT := 0.75
	const HIGH := 0.8
	var ahead := Vector3(roundf(cos(placement.facing)), 0, roundf(sin(placement.facing)))
	var right := Vector3(-ahead.z, 0, ahead.x)
	var half := (track_length if side in ["top", "bottom"] else track_width) / 2.0
	var deep := track_width if side in ["top", "bottom"] else track_length
	# The middle of the track's edge in front of the drivers.
	var edge := Vector3(track_length / 2.0, 0, track_width / 2.0) - ahead * deep / 2.0
	var stand := (Vector3(placement.x, 0, placement.y) - edge).dot(right)
	var clear: float = placement.span / 2.0 + TrackGeometry.STEPS_ROOM + 0.7
	var runs: Array = [] # [from, to, which way that is], from its reader's left
	if margins[side].gap > 2.4:
		var line := edge - ahead * OUT
		runs.append([line + right * half, line + right * (stand + clear), -right])
		runs.append([line + right * (stand - clear), line - right * half, -right])
	var left: String = HallMargins.OPPOSITE[TrackGeometry.RIGHT_OF[side]]
	if margins[left].gap > 2.4:
		var line := edge - right * (half + OUT)
		runs.append([line, line + ahead * deep, ahead])
	var specs: Array = []
	var posts: Array = []
	var order := ["rug", "schu", "hrcc", "rug", "sc", "rug", "schu", "mb", "rug", "hrcc", "ti"]
	var n := 0
	for run in runs:
		var along: Vector3 = run[1] - run[0]
		if along.dot(run[2]) < 1.6: # (no room for it)
			continue
		var way := along.normalized()
		var at := 0.0
		while true:
			var cell: String = order[n % order.size()]
			var r: Rect2 = RugHall.CELLS[cell]
			var wide := HIGH * r.size.x / r.size.y
			if at + wide > along.length():
				break
			var mid: Vector3 = run[0] + way * (at + wide / 2.0)
			# (not through anyone's table)
			if not placed_tables.any(func(t) -> bool: return Vector2(t.x - mid.x, t.y - mid.z).length() < 1.7):
				specs.append([cell, mid + Vector3(0, 0.1 + HIGH / 2.0, 0), Vector2(wide, HIGH), way])
				for e: float in [-0.5, 0.5]:
					var post := mid + way * e * (wide + 0.1)
					if posts.is_empty() or (posts.back() as Transform3D).origin.distance_to(post + Vector3(0, 0.5, 0)) > 0.05:
						posts.append(Transform3D(Basis(), post + Vector3(0, 0.5, 0)))
			at += wide + 0.1
			n += 1
	if specs.is_empty():
		return
	_banners(hall, specs)
	# One post is a stack of red and white, as one mesh.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.024
	tube.bottom_radius = 0.024
	tube.height = 0.125
	tube.radial_segments = 8
	tube.rings = 0
	var arrays := tube.get_mesh_arrays()
	var count := 0
	for i in 8:
		st.set_color(Color8(0xc8, 0x1c, 0x26) if i % 2 == 1 else Color8(0xee, 0xee, 0xea))
		for v in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			st.set_normal(arrays[Mesh.ARRAY_NORMAL][v])
			st.add_vertex((arrays[Mesh.ARRAY_VERTEX][v] as Vector3) + Vector3(0, -0.4375 + 0.125 * i, 0))
		for v: int in arrays[Mesh.ARRAY_INDEX]:
			st.add_index(count + v)
		count += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var paint := _plain(Color.WHITE, 0.5)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	_multimesh(hall, st.commit(), paint, posts, true)


## The Essex Winter Series' grey carpet from the far fence to the wall, with the sports hall's
## yellow lines showing on it.
func _lay_pit_carpet(material: ShaderMaterial, side: String, track_length: float, track_width: float) -> void:
	var room := Rect2(bounds.minX, bounds.minZ, bounds.maxX - bounds.minX, bounds.maxZ - bounds.minZ)
	var pits := room
	var left := room
	const EDGE := 1.1 # (green shows round it)
	match side:
		"bottom":
			pits = Rect2(room.position.x, room.position.y + EDGE, room.size.x, -room.position.y - EDGE)
			left = Rect2(room.position.x, 0, -room.position.x, track_width)
		"top":
			pits = Rect2(room.position.x, track_width, room.size.x, room.end.y - track_width - EDGE)
			left = Rect2(track_length, 0, room.end.x - track_length, track_width)
		"left":
			pits = Rect2(track_length, room.position.y, room.end.x - track_length - EDGE, room.size.y)
			left = Rect2(0, room.position.y, track_length, -room.position.y)
		"right":
			pits = Rect2(room.position.x + EDGE, room.position.y, -room.position.x - EDGE, room.size.y)
			left = Rect2(0, track_width, track_length, room.end.y - track_width)
	for i in 2:
		var r: Rect2 = [pits, left][i]
		if r.size.x > 0.0 and r.size.y > 0.0:
			material.set_shader_parameter(["bare_a", "bare_b"][i], Vector4(r.position.x, r.position.y, r.end.x, r.end.y))
	if minf(pits.size.x, pits.size.y) < 6.0:
		return
	var yellow := Color8(0xc8, 0xa8, 0x2a)
	var p := pits.grow(-1.6)
	var level := side in ["top", "bottom"]
	var lines: Array = []
	for k in 3:
		var at := lerpf(p.position.x, p.end.x, k / 2.0) if level else lerpf(p.position.y, p.end.y, k / 2.0)
		lines.append([Vector2(at, p.position.y), Vector2(at, p.end.y), 0.05, yellow] if level else [Vector2(p.position.x, at), Vector2(p.end.x, at), 0.05, yellow])
	for k in 2:
		var at := lerpf(p.position.y, p.end.y, 0.15 + 0.7 * k) if level else lerpf(p.position.x, p.end.x, 0.15 + 0.7 * k)
		lines.append([Vector2(p.position.x, at), Vector2(p.end.x, at), 0.05, yellow] if level else [Vector2(at, p.position.y), Vector2(at, p.end.y), 0.05, yellow])
	_lines_on_floor(lines, -0.0015, 0.7)


## The orange tape the Rug Racers lay round the inside of the track's edge.
func _build_edge_tape(track_length: float, track_width: float) -> void:
	const IN := 0.2
	_lines_on_floor([[Vector2(IN, IN), Vector2(track_length - IN, IN)], [Vector2(track_length - IN, IN), Vector2(track_length - IN, track_width - IN)],
		[Vector2(track_length - IN, track_width - IN), Vector2(IN, track_width - IN)], [Vector2(IN, track_width - IN), Vector2(IN, IN)]].map(func(l: Array) -> Array:
			return [l[0], l[1], FlexPiece.ORANGE_WIDE, ORANGE_TAPE]), 0.0015, 0.8)


## Straight lines on the floor, [from, to, how wide, colour], as one mesh.
func _lines_on_floor(lines: Array, height: float, roughness: float) -> void:
	if lines.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in lines.size():
		var a: Vector2 = lines[i][0]
		var b: Vector2 = lines[i][1]
		var u := (b - a).normalized() * float(lines[i][2]) / 2.0
		var v := Vector2(-u.y, u.x)
		st.set_color(lines[i][3])
		for p: Vector2 in [a - u - v, b + u - v, b + u + v, a - u + v]:
			st.add_vertex(Vector3(p.x, height, p.y))
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_index(i * 4 + k)
	var paint := _plain(Color.WHITE, roughness)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	_mesh(hall, st.commit(), paint, Vector3.ZERO, false)


## The Rug Racers' hall's court markings, from its photos: green, white, blue and
## black, the same at both ends. Only what's outside the carpet shows. Places are [along
## from the drivers' left, out from their wall] in the real hall.
func _build_court(ahead: Vector2) -> void:
	var right := Vector2(-ahead.y, ahead.x)
	var size := Vector2(bounds.maxX - bounds.minX, bounds.maxZ - bounds.minZ)
	var corner := Vector2(bounds.minX + bounds.maxX, bounds.minZ + bounds.maxZ) / 2.0 - ahead * absf(ahead.dot(size)) / 2.0 - right * absf(right.dot(size)) / 2.0
	var whole := Vector2(absf(right.dot(size)), absf(ahead.dot(size)))
	var colours := {"g": Color8(0x24, 0x52, 0x34), "w": Color8(0xe6, 0xea, 0xee), "b": Color8(0x1e, 0x4c, 0x9c), "k": Color8(0x26, 0x27, 0x2c)}
	var plan: Array = [["g", 16.16, 5.1, 28.35, 5.1], ["g", 28.35, 5.1, 28.35, 20.64], ["w", 27.75, 3.3, 27.75, 22.4], ["w", 16.16, 3.3, 27.75, 3.3],
		["w", 16.16, 4.3, 27.75, 4.3], ["w", 25.1, 3.3, 25.1, 4.3], ["w", 30.0, 1.6, 30.0, 24.1], ["w", 16.16, 1.6, 30.0, 1.6], ["w", 21.4, 1.6, 21.4, 7.6],
		["k", 26.6, 2.2, 26.6, 7.4], ["k", 23.5, 7.4, 26.6, 7.4], ["k", 16.16, 2.2, 30.6, 2.2], ["k", 30.6, 2.2, 30.6, 23.5], ["b", 16.16, 9.5, 30.3, 9.5], ["b", 16.16, 0.9, 31.4, 0.9], ["b", 31.4, 0.9, 31.4, 24.8]]
	for i in 12: # a blue half circle, and a black one
		var a := PI * i / 12.0
		var b := PI * (i + 1) / 12.0
		plan.append(["b", 25.2 + 3.0 * cos(a), 3.5 + 3.0 * sin(a), 25.2 + 3.0 * cos(b), 3.5 + 3.0 * sin(b)])
		plan.append(["k", 23.5 + 6.2 * cos(a), 2.2 + 6.2 * sin(a), 23.5 + 6.2 * cos(b), 2.2 + 6.2 * sin(b)])
	var lines: Array = []
	for p in plan:
		for flip in [false, true]:
			var ends: Array = [Vector2(p[1], p[2]), Vector2(p[3], p[4])].map(func(q: Vector2) -> Vector2:
				return Vector2(RugHall.RUG_ROOM.y - q.x if flip else q.x, q.y) / Vector2(RugHall.RUG_ROOM.y, RugHall.RUG_ROOM.x) * whole)
			lines.append([corner + right * ends[0].x + ahead * ends[0].y, corner + right * ends[1].x + ahead * ends[1].y, 0.05, colours[p[0]]])
	_lines_on_floor(lines, -0.002, 0.4)


## The badminton courts painted across the Kettering club's floor, side by side along the
## hall. Only what's outside the carpet shows.
func _mark_courts(ahead: Vector2) -> void:
	const LONG := 13.4
	const WIDE := 6.1
	var right := Vector2(-ahead.y, ahead.x)
	var size := Vector2(bounds.maxX - bounds.minX, bounds.maxZ - bounds.minZ)
	var whole := Vector2(absf(right.dot(size)), absf(ahead.dot(size)))
	var corner := Vector2(bounds.minX + bounds.maxX, bounds.minZ + bounds.maxZ) / 2.0 - ahead * whole.y / 2.0 - right * whole.x / 2.0
	var from := (whole.y - LONG) / 2.0
	if from < 0.1:
		return
	var plan: Array = []
	for i in maxi(1, roundi((whole.x + 3.0) / 8.06)):
		var x := (i + 0.5) * 8.06
		if x + WIDE / 2.0 > whole.x and x - WIDE / 2.0 > whole.x - 1.0:
			break
		for e in [0.0, 0.76, LONG - 0.76, LONG]:
			plan.append([x - WIDE / 2.0, from + e, minf(x + WIDE / 2.0, whole.x), from + e])
		for e in [-3.05, -2.59, 2.59, 3.05]:
			if x + e < whole.x:
				plan.append([x + e, from, x + e, from + LONG])
		for e in [0.0, LONG - 4.72]:
			plan.append([x, from + e, x, from + e + 4.72])
	_lines_on_floor(plan.map(func(p: Array) -> Array:
		return [corner + right * p[0] + ahead * p[1], corner + right * p[2] + ahead * p[3], 0.04, Color8(0xee, 0xee, 0xe8)]), -0.002, 0.4)


## The courts painted on the floor at Crewe, from its photos: badminton in white, three across
## the hall and two along it, inside a red, black and white one, with yellow round each end.
## Only what's outside the carpet shows. Places are [along from the drivers' left, out from
## their wall] in the real hall.
func _mark_sports_floor(ahead: Vector2) -> void:
	const LONG := 13.4
	const WIDE := 6.1
	var right := Vector2(-ahead.y, ahead.x)
	var size := Vector2(bounds.maxX - bounds.minX, bounds.maxZ - bounds.minZ)
	var whole := Vector2(absf(right.dot(size)), absf(ahead.dot(size)))
	var corner := Vector2(bounds.minX + bounds.maxX, bounds.minZ + bounds.maxZ) / 2.0 - ahead * whole.y / 2.0 - right * whole.x / 2.0
	var real := Vector2(CreweHall.CREWE_SIZE.y, CreweHall.CREWE_SIZE.x)
	var white := Color8(0xec, 0xf1, 0xf4)
	var red := Color8(0xd8, 0x34, 0x34)
	var black := Color8(0x1c, 0x20, 0x28)
	var yellow := Color8(0xe6, 0xd8, 0x30)
	var plan: Array = [] # [from, to, how wide, colour]
	for x0: float in [3.0, real.x - 3.0 - LONG]:
		for y0: float in [1.35, 9.18, 17.0]:
			for e: float in [0.0, 0.46, WIDE - 0.46, WIDE]:
				plan.append([Vector2(x0, y0 + e), Vector2(x0 + LONG, y0 + e), 0.04, white])
			for e: float in [0.0, 0.76, 4.72, LONG - 4.72, LONG - 0.76, LONG]:
				plan.append([Vector2(x0 + e, y0), Vector2(x0 + e, y0 + WIDE), 0.04, white])
	var in_from := Vector2(1.5, 4.2)
	var out_to := real - in_from
	for spec in [[0.0, red], [-0.06, white], [0.06, black]]:
		var off: float = spec[0]
		var a := in_from + Vector2.ONE * off
		var b := out_to - Vector2.ONE * off
		for ends in [[a, Vector2(b.x, a.y)], [Vector2(b.x, a.y), b], [b, Vector2(a.x, b.y)], [Vector2(a.x, b.y), a]]:
			plan.append([ends[0], ends[1], 0.05, spec[1]])
	var bend: Array[Vector2] = [Vector2(1.5, 8.6), Vector2(4.67, 8.12), Vector2(6.31, 5.98), Vector2(8.6, 4.6), Vector2(11.98, 3.8), Vector2(17.03, 3.8)]
	for i in bend.size() - 1:
		for flip_x in [false, true]:
			for flip_y in [false, true]:
				var ends: Array = [bend[i], bend[i + 1]].map(func(p: Vector2) -> Vector2:
					return Vector2(real.x - p.x if flip_x else p.x, real.y - p.y if flip_y else p.y))
				plan.append([ends[0], ends[1], 0.06, yellow])
	_lines_on_floor(plan.map(func(p: Array) -> Array:
		var a: Vector2 = p[0] / real * whole
		var b: Vector2 = p[1] / real * whole
		return [corner + right * a.x + ahead * a.y, corner + right * b.x + ahead * b.y, p[2], p[3]]), -0.002, 0.4)


## The courts painted on the Stoke club's floor, from its photos: basketball in black across the
## whole hall, handball in blue and red round it, and badminton in white. Only what's outside the
## carpet shows. Places are [along from the drivers' left, out from their wall] in the real hall.
func _mark_stoke_floor(ahead: Vector2) -> void:
	var real := Vector2(StokeHall.STOKE_SIZE.y, StokeHall.STOKE_SIZE.x)
	var right := Vector2(-ahead.y, ahead.x)
	var size := Vector2(bounds.maxX - bounds.minX, bounds.maxZ - bounds.minZ)
	var whole := Vector2(absf(right.dot(size)), absf(ahead.dot(size)))
	var corner := Vector2(bounds.minX + bounds.maxX, bounds.minZ + bounds.maxZ) / 2.0 - ahead * whole.y / 2.0 - right * whole.x / 2.0
	var colours := {"w": Color8(0xec, 0xee, 0xee), "b": Color8(0x2c, 0x50, 0xa8), "r": Color8(0xb0, 0x2c, 0x30), "k": Color8(0x24, 0x26, 0x2a), "y": Color8(0xe4, 0xd0, 0x3c)}
	var plan: Array = []
	for spec in [["r", 1.2, 0.75], ["k", 1.75, 0.95], ["b", 2.3, 1.15]]: # round the hall, one inside another
		var a := Vector2(spec[1], spec[2])
		var b := real - a
		plan.append_array([[spec[0], a.x, a.y, b.x, a.y], [spec[0], a.x, b.y, b.x, b.y], [spec[0], a.x, a.y, a.x, b.y], [spec[0], b.x, a.y, b.x, b.y]])
	for x0: float in [2.6, 11.0, 22.9, 31.3]: # the badminton courts, across the hall
		for e: float in [0.0, 0.46, 5.64, 6.1]:
			plan.append(["w", x0 + e, 2.4, x0 + e, 15.8])
		for y: float in [2.4, 3.16, 7.12, 11.08, 15.04, 15.8]:
			plan.append(["w", x0, y, x0 + 6.1, y])
	for s: float in [0.0, 1.0]: # curves at each end, and the free throw lanes
		for spec in [["k", 6.75, 1.75], ["r", 5.0, 1.2], ["y", 6.0, 1.2], ["b", 7.6, 2.3]]:
			for i in 16:
				var pts: Array = [i, i + 1].map(func(n: int) -> Vector2:
					var turn := -PI / 2.0 + PI * n / 16.0
					return Vector2(absf(s * real.x - spec[2] - cos(turn) * spec[1]), real.y / 2.0 + sin(turn) * spec[1]))
				plan.append([spec[0], pts[0].x, pts[0].y, pts[1].x, pts[1].y])
		var near := absf(s * real.x - 1.75)
		var far := absf(s * real.x - 7.55)
		for y: float in [-2.45, 2.45]:
			plan.append(["k", near, real.y / 2.0 + y, far, real.y / 2.0 + y])
		plan.append(["k", far, real.y / 2.0 - 2.45, far, real.y / 2.0 + 2.45])
	_lines_on_floor(plan.map(func(p: Array) -> Array:
		var a := Vector2(p[1], p[2]) / real * whole
		var b := Vector2(p[3], p[4]) / real * whole
		return [corner + right * a.x + ahead * a.y, corner + right * b.x + ahead * b.y, 0.05, colours[p[0]]]), -0.002, 0.4)


## The white lines on the St Austell hall's floor, from its photos: two badminton courts across it
## and a line all round. Only what's outside the carpet shows.
func _mark_st_austell_floor(ahead: Vector2) -> void:
	var real := Vector2(StAustellHall.ST_AUSTELL_SIZE.y, StAustellHall.ST_AUSTELL_SIZE.x)
	var right := Vector2(-ahead.y, ahead.x)
	var size := Vector2(bounds.maxX - bounds.minX, bounds.maxZ - bounds.minZ)
	var whole := Vector2(absf(right.dot(size)), absf(ahead.dot(size)))
	var corner := Vector2(bounds.minX + bounds.maxX, bounds.minZ + bounds.maxZ) / 2.0 - ahead * whole.y / 2.0 - right * whole.x / 2.0
	var plan: Array = [[0.5, 1.45, 16.1, 1.45], [0.5, 15.15, 16.1, 15.15], [0.5, 1.45, 0.5, 15.15], [16.1, 1.45, 16.1, 15.15]]
	for x0: float in [1.5, 9.0]: # the courts, out from the drivers' wall
		for e: float in [0.0, 0.46, 3.05, 5.64, 6.1]:
			plan.append([x0 + e, 1.6, x0 + e, 15.0])
	_lines_on_floor(plan.map(func(p: Array) -> Array:
		var a := Vector2(p[0], p[1]) / real * whole
		var b := Vector2(p[2], p[3]) / real * whole
		return [corner + right * a.x + ahead * a.y, corner + right * b.x + ahead * b.y, 0.05, Color8(0xee, 0xec, 0xe4)]), -0.002, 0.4)


## The Ulster Model Car Club's floor markings, from its photos: white badminton courts, and
## yellow, red and black lines round it with the basketball courts' ends. Only what's outside
## the carpet shows. Places are [along from the drivers' left, out from their wall] in the
## real hall.
func _mark_sports(ahead: Vector2) -> void:
	var real := Vector2(UmccHall.UMCC.y, UmccHall.UMCC.x)
	var right := Vector2(-ahead.y, ahead.x)
	var size := Vector2(bounds.maxX - bounds.minX, bounds.maxZ - bounds.minZ)
	var whole := Vector2(absf(right.dot(size)), absf(ahead.dot(size)))
	var corner := Vector2(bounds.minX + bounds.maxX, bounds.minZ + bounds.maxZ) / 2.0 - ahead * whole.y / 2.0 - right * whole.x / 2.0
	var colours := {"w": Color8(0xe4, 0xea, 0xee), "y": Color8(0xe4, 0xc8, 0x22), "r": Color8(0x68, 0x1a, 0x24), "k": Color8(0x1e, 0x22, 0x28)}
	var plan: Array = []
	for spec in [["r", 0.55, 0.4], ["y", 0.8, 0.75], ["k", 1.05, 1.1]]: # round the hall, one inside another
		var a := Vector2(spec[2], spec[1])
		var b := real - a
		plan.append_array([[spec[0], a.x, a.y, b.x, a.y], [spec[0], a.x, b.y, b.x, b.y], [spec[0], a.x, a.y, a.x, b.y], [spec[0], b.x, a.y, b.x, b.y]])
	for i in 3: # the badminton courts, side by side
		var x := real.x * (i + 0.5) / 3.0
		for y in [1.6, 2.36, 14.27, 15.03]:
			plan.append(["w", x - 3.05, y, x + 3.05, y])
		for e in [-3.05, -2.59, 2.59, 3.05]:
			plan.append(["w", x + e, 1.6, x + e, 15.03])
		for y in [6.33, 10.3]:
			plan.append(["w", x - 3.05, y, x + 3.05, y])
	for s in [0.0, 1.0]: # curves at each end
		for spec in [["r", 3.6], ["y", 4.6], ["k", 6.4]]:
			for i in 12:
				var pts: Array = [i, i + 1].map(func(n: int) -> Vector2:
					var a := -PI / 2.0 + PI * n / 12.0
					return Vector2(absf(s * real.x - 1.1 - cos(a) * spec[1]), real.y / 2.0 + sin(a) * spec[1]))
				plan.append([spec[0], pts[0].x, pts[0].y, pts[1].x, pts[1].y])
	_lines_on_floor(plan.map(func(p: Array) -> Array:
		var a := Vector2(p[1], p[2]) / real * whole
		var b := Vector2(p[3], p[4]) / real * whole
		return [corner + right * a.x + ahead * a.y, corner + right * b.x + ahead * b.y, 0.05, colours[p[0]]]), -0.002, 0.45)


## How far the wall is behind the middle of the rostrum, from how far it is from the track.
func _behind(wall: float) -> float:
	return wall - minf(1.3, wall - HallMargins.WALL_DEPTH - TrackGeometry.ROSTRUM_FRONT)


## The Ulster Model Car Club's stage: black boards on folding aluminium legs, back against the
## wall behind (this far), with yellow tape round the edge and steps with dark handrails at
## the drivers' left end.
func _build_school_stage(placement: Dictionary, behind: float) -> void:
	var group := Node3D.new()
	group.name = "Rostrum"
	group.position = Vector3(placement.x, 0, placement.y)
	group.rotation.y = -placement.facing
	hall.add_child(group)
	# Local frame: +x faces the track, z runs along it to the drivers' right.
	var back := 0.02 - behind if behind < 1.4 else -0.65
	var span: float = placement.span
	var deep := STAGE_FRONT - back
	var mid := (STAGE_FRONT + back) / 2.0
	var top := _plain(Color8(0x26, 0x25, 0x26), 0.75)
	var alu := _plain(Color8(0xbc, 0xc0, 0xc4), 0.38, 0.55)
	var yellow := _plain(Color8(0xd9, 0xb4, 0x22), 0.6)
	var steel := _plain(Color8(0x1c, 0x1c, 0x1e), 0.45, 0.2)
	var units := maxi(1, roundi(span / 2.0))
	var wide := span / units
	for i in units:
		_box(group, top, Vector3(deep, 0.03, wide - 0.008), Vector3(mid, deck_height - 0.015, -span / 2.0 + (i + 0.5) * wide), true)
	for x: float in [STAGE_FRONT, back]:
		_box(group, alu, Vector3(0.014, 0.08, span), Vector3(x, deck_height - 0.042, 0), true)
	for s: float in [-1.0, 1.0]:
		_box(group, alu, Vector3(deep, 0.08, 0.014), Vector3(mid, deck_height - 0.042, s * span / 2.0))
	for x: float in [STAGE_FRONT - 0.05, back + 0.05]:
		_box(group, yellow, Vector3(0.045, 0.002, span - 0.02), Vector3(x, deck_height + 0.0005, 0))
	# The legs: a pair at each joint, braced.
	var under := deck_height - 0.06
	var tubes: Array = []
	for i in units + 1:
		var z := -span / 2.0 + 0.06 + (span - 0.12) * i / units
		for x: float in [STAGE_FRONT - 0.06, back + 0.06]:
			tubes.append([Vector3(x, 0, z), Vector3(x, under, z), 0.022])
		tubes.append([Vector3(STAGE_FRONT - 0.06, 0.18, z), Vector3(back + 0.06, 0.18, z), 0.014])
		if i < units:
			var next := z + (span - 0.12) / units
			tubes.append([Vector3(back + 0.06, 0.12, z), Vector3(back + 0.06, under, next), 0.012])
	_rods(group, alu, tubes)
	# The steps, and a rail each side of them that starts up on the deck.
	var count := maxi(1, roundi(deck_height / RostrumStand.RISE) - 1)
	var rise := deck_height / (count + 1)
	var tread := minf(0.27, (TrackGeometry.STEPS_RUN - 0.04) / count)
	const STEP_WIDE := 0.75
	var end := -span / 2.0
	var at := STAGE_FRONT - 0.08 - STEP_WIDE / 2.0
	for i in count: # the highest first, against the stage
		var h := rise * (count - i)
		var z := end - 0.02 - tread * (i + 0.5)
		_box(group, top, Vector3(STEP_WIDE, 0.035, tread + 0.02), Vector3(at, h - 0.0175, z), true)
		_box(group, yellow, Vector3(STEP_WIDE, 0.002, 0.03), Vector3(at, h + 0.0005, z - tread / 2.0 + 0.01))
	var foot := end - 0.04 - tread * count
	var bars: Array = []
	for s: float in [-1.0, 1.0]:
		var x := at + s * (STEP_WIDE / 2.0 + 0.03)
		bars.append([Vector3(x, 0, foot), Vector3(x, 0.9, foot), 0.022])
		bars.append([Vector3(x, deck_height - 0.3, end + 0.05), Vector3(x, deck_height + 0.9, end + 0.05), 0.022])
		bars.append([Vector3(x, 0.88, foot - 0.06), Vector3(x, deck_height + 0.88, end + 0.05), 0.026])
		bars.append([Vector3(x, 0.42, foot), Vector3(x, deck_height + 0.42, end + 0.05), 0.016])
		bars.append([Vector3(x, 0.02, foot), Vector3(x, deck_height - 0.05, end), 0.024])
	_rods(group, steel, bars)


## The floor goes on past the front of the store, to the doors in the end wall.
func _floor_past_store(material: ShaderMaterial, ahead: Vector2) -> void:
	var right := Vector2(-ahead.y, ahead.x)
	var size := Vector2(bounds.maxX - bounds.minX, bounds.maxZ - bounds.minZ)
	var mid := Vector2(bounds.minX + bounds.maxX, bounds.minZ + bounds.maxZ) / 2.0 + right * (absf(right.dot(size)) + KetteringHall.STORE) / 2.0
	var more := PlaneMesh.new()
	more.size = (right.abs() * KetteringHall.STORE) + (ahead.abs() * absf(ahead.dot(size)))
	_mesh(hall, more, material, Vector3(mid.x, -0.003, mid.y), false)


## The Kettering club's rostrum: low wooden boxes end to end, 30 cm deep (Joe), dark brown
## with an aluminium edge along the front and a hand hole in each end.
func _build_low_boxes(placement: Dictionary) -> void:
	var group := Node3D.new()
	group.name = "Rostrum"
	group.position = Vector3(placement.x, 0, placement.y)
	group.rotation.y = -placement.facing
	hall.add_child(group)
	# Local frame: +x faces the track, z runs along it to the drivers' right.
	const DEEP := 0.3
	const FRONT := 0.29 # (the drivers' feet are in the middle of it)
	var brown := _plain(Color8(0x35, 0x24, 0x1e), 0.5)
	var top := _plain(Color8(0x2c, 0x21, 0x1d), 0.6)
	var alu := _plain(Color8(0xb4, 0xb6, 0xb8), 0.4, 0.55)
	var hole := _plain(Color8(0x07, 0x07, 0x08), 0.9)
	var span: float = placement.span
	var count := maxi(1, roundi(span / 1.5))
	var long := span / count
	for i in count:
		var z := -span / 2.0 + (i + 0.5) * long
		_box(group, brown, Vector3(DEEP, deck_height - 0.012, long - 0.008), Vector3(FRONT - DEEP / 2.0, (deck_height - 0.012) / 2.0, z), true)
		_box(group, top, Vector3(DEEP - 0.002, 0.012, long - 0.01), Vector3(FRONT - DEEP / 2.0, deck_height - 0.006, z))
		_box(group, alu, Vector3(0.03, 0.003, long - 0.012), Vector3(FRONT - 0.014, deck_height + 0.0005, z))
		_box(group, alu, Vector3(0.003, 0.03, long - 0.012), Vector3(FRONT + 0.001, deck_height - 0.014, z))
	for s: float in [-1.0, 1.0]:
		_box(group, hole, Vector3(0.1, 0.035, 0.004), Vector3(FRONT - DEEP / 2.0, deck_height * 0.72, s * (span / 2.0 - 0.003)))


# Driver rostrum: aluminium staging (Blender model) with a club banner.
func _build_rostrum(placement: Dictionary, bay: Node3D, steps: Node3D) -> void:
	var group := Node3D.new()
	group.name = "Rostrum"
	group.position = Vector3(placement.x, 0, placement.y)
	group.rotation.y = -placement.facing
	hall.add_child(group)
	# Local frame: +x faces the track, z runs along the rostrum.
	var span: float = placement.span
	if bay != null and steps != null:
		var standard := is_equal_approx(deck_height, RostrumStand.STANDARD)
		if not standard:
			RostrumStand.stretch(bay, deck_height)
		var bay_length := 1.5
		var count := maxi(1, int(ceil(span / bay_length - 0.15)))
		for i in count:
			var section := bay.duplicate() as Node3D
			section.transform = Transform3D.IDENTITY
			section.position = Vector3(0, 0, -span / 2 + ((i + 0.5) * span) / count)
			section.scale = Vector3(1, 1, span / (count * bay_length))
			group.add_child(section)
		# Steps up at both ends (the model's run 1.2 m).
		for end in [-1.0, 1.0]:
			var stairs: Node3D
			if standard:
				stairs = steps.duplicate() as Node3D
				stairs.transform = Transform3D.IDENTITY
				stairs.scale = Vector3(1, 1, TrackGeometry.STEPS_RUN / 1.2)
			else:
				var own := MeshInstance3D.new()
				own.mesh = RostrumStand.steps(deck_height, TrackGeometry.STEPS_RUN, _prop_material(bay, "Deck"), _prop_material(bay, "Aluminium"))
				stairs = own
			stairs.position = Vector3(-0.1, 0, end * span / 2)
			stairs.rotation.y = PI if end > 0.0 else 0.0
			group.add_child(stairs)
	else:
		var alu := _plain(Color8(0xc4, 0xc9, 0xcf), 0.35, 0.8)
		var deck := _plain(Color8(0x3d, 0x3f, 0x42), 0.9)
		_box(group, deck, Vector3(1.3, 0.06, span), Vector3(0, deck_height - 0.03, 0), true)
		for x in [0.62, -0.62]:
			for h in [0.5, 1.0]:
				_tube(group, alu, 0.02, Vector3(x, deck_height + h, -span / 2), Vector3(x, deck_height + h, span / 2))
		var legs := maxi(2, roundi(span / 1.5) + 1)
		for i in legs:
			var z := -span / 2 + 0.05 + ((span - 0.1) * i) / (legs - 1)
			for x in [-0.6, 0.6]:
				_tube(group, alu, 0.024, Vector3(x, 0, z), Vector3(x, deck_height - 0.06, z))

	if crewe or stoke or st_austell: # (their banners were the makers' own)
		return
	# The club's banner on the front rail, facing the track; plain back
	# (tools/make_club_banner.py draws it).
	var size := Vector2(1.0, 400.0 / 2048.0) * minf(span * 0.6, 3.2)
	var banner := QuadMesh.new()
	banner.size = size
	var banner_mat := _plain(Color(0.92, 0.92, 0.92), 0.6)
	banner_mat.albedo_texture = Assets.texture(TEX + "banner/frome_banner.png")
	banner_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	banner_mat.cull_mode = BaseMaterial3D.CULL_BACK
	# Printed vinyl catches more light than the hall's lamps give an upright.
	banner_mat.emission_enabled = true
	banner_mat.emission_texture = banner_mat.albedo_texture
	banner_mat.emission_energy_multiplier = 0.3
	# Tied to the outside of the rails, its top just under the top rail's.
	var at := Vector3(0.685, deck_height + 0.99 - size.y / 2.0, 0)
	_mesh(group, banner, banner_mat, at, false).rotation.y = PI / 2
	_mesh(group, banner, _plain(Color8(0x2a, 0x2c, 0x2f), 0.8), at - Vector3(0.004, 0, 0), false).rotation.y = -PI / 2


## A material of the props' own, by name.
func _prop_material(part: Node3D, called: String) -> Material:
	for m: MeshInstance3D in Assets.meshes(part):
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			if mat != null and mat.resource_name == called:
				return mat
	return _plain(Color8(0x3d, 0x3f, 0x42), 0.9)


# --- Building blocks ---------------------------------------------------------

## Soft, seamless noise for large-scale unevenness (carpet patches, wall
## staining), shared by everything that uses it.
static var _noise_tex: NoiseTexture2D
static func _macro_noise() -> NoiseTexture2D:
	if _noise_tex == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.012
		noise.fractal_octaves = 4
		_noise_tex = NoiseTexture2D.new()
		_noise_tex.width = 256
		_noise_tex.height = 256
		_noise_tex.seamless = true
		_noise_tex.normalize = true
		_noise_tex.generate_mipmaps = true
		_noise_tex.noise = noise
	return _noise_tex


func _plain(colour: Color, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = roughness
	m.metallic = metallic
	return m


func _mesh(parent: Node3D, mesh: Mesh, material: Material, position: Vector3, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = position
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Boxes don't cast shadows unless asked (as in the web sim).
func _box(parent: Node3D, material: Material, size: Vector3, position: Vector3, shadows := false) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _mesh(parent, box, material, position, shadows)


func _flat(parent: Node3D, size: Vector2, material: Material, position: Vector3) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = size
	return _mesh(parent, plane, material, position, false)


## A tube between two points.
func _tube(parent: Node3D, material: Material, radius: float, a: Vector3, b: Vector3) -> MeshInstance3D:
	var dir := b - a
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = dir.length()
	cyl.radial_segments = 10
	var mi := _mesh(parent, cyl, material, a + dir * 0.5, false)
	var up := dir.normalized()
	if up.dot(Vector3.UP) < -0.9999:
		mi.basis = Basis(Vector3.RIGHT, PI)
	elif up.dot(Vector3.UP) < 0.9999:
		mi.basis = Basis(Quaternion(Vector3.UP, up))
	return mi


func _multimesh(parent: Node3D, mesh: Mesh, material: Material, xforms: Array, shadows: bool) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

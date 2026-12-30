## The Holbeach club's hall, worked out from Joe's photos: pale green painted
## blockwork with a dark green band round it, cream boards above, high windows with
## green curtains, a white roof on green frames with a long fabric air duct under
## its ridge, big grey heaters behind the drivers and the kitchen's hatch at the
## end on their right. A track asks for it with `hall: "holbeach"`.
##
## It's ClubHall with another shell and other things on the walls (see there for
## which wall is which), and shares some of the Forest of Dean's fittings. This hall is
## wide rather than deep: its frames go from the drivers' wall to the far one,
## so `bays` are places along those two walls, from the drivers' left. The real
## one is SIZE; other sizes get more or fewer bays, and leave out what no longer fits.
##
## The website's is components/drive/holbeachHall.ts: keep the same.
extends "res://scripts/fod_hall.gd"

const HallKind = preload("res://scripts/hall_kind.gd")

## The real hall: from the drivers' wall to the far one, and across (m).
const ROOM := Vector2(14.6, 26.07)
const FRAMES := [0.0, 5.34, 10.68, 15.93, 21.03, 26.07]
const TOP := 6.75
const SLOPE := 0.15
const BEAM := 0.32
const BAND := Vector2(2.46, 2.77)
const DOOR := 2.05
const PLINTH := 0.2
## The windows, high up in the boards.
const SILL := 4.16
const HEADS := 6.48
const PANE := 1.75
const RECESS := 0.25
const END_SILL := 4.6
const END_PANE := 1.4

const FRAME_GREEN := Color8(0x4f, 0x7d, 0x62)
const ROOF_WHITE := Color8(0xd6, 0xd3, 0xca)
const PURLINS := Color8(0x36, 0x34, 0x36)
const CLOTH := Color8(0x0b, 0x7a, 0x46)
const CREAM := Color8(0xe4, 0xde, 0xd4)
const DOORS := Color8(0x2b, 0x1d, 0x1c)
const WINDOW_FRAME := Color8(0x3b, 0x2b, 0x2e)
const HEATER := Color8(0x4b, 0x4e, 0x54)
const HEATER_SIDE := Color8(0x2c, 0x2d, 0x31)

## The openings in each wall: [Rect2].
var _holes := {}
var _hatch := false
## Set before building: the rostrum's middle (x, z) and how long it is. A heater
## it would have to stand in front of is left out.
var stage := Vector2.ZERO
var stage_long := 0.0


static func ridge_height(hall_length: float) -> float:
	return TOP + minf(2.2, hall_length / 2.0 * SLOPE)


func ridge_for(_hall_width: float, hall_length: float) -> float:
	return ridge_height(hall_length)


## Where the long walls end and the roof starts.
func _eaves() -> float:
	return TOP


func stands_out(_side: Transform3D) -> float:
	return 0.15 # HallMargins.WALL_DEPTH


func _plan_bays() -> void:
	# (lamps shine down, not every way: matched to the photos)
	_lamp_cut = Vector2(0.05, 1.0)
	_light_rows = 40
	_gloom = Vector3(0.8, 3.5, 6.0)
	bays = []
	var n := maxi(2, roundi(width / 5.2))
	for i in n + 1:
		bays.append(FRAMES[i] * width / ROOM.y if n == FRAMES.size() - 1 else width * i / n)
	for side in [wall_a, wall_b, wall_c, wall_d]:
		_taken[side] = []
		no_boards[side] = []
		_holes[side] = []
	# A window in every bay but the one at the drivers' left.
	for i in range(1, bays.size() - 1):
		var mid := (bays[i] + bays[i + 1]) / 2.0
		if bays[i + 1] - bays[i] > 3.9:
			_holes[wall_a].append(Rect2(mid - PANE / 2.0, SILL, PANE, HEADS - SILL))
			_holes[wall_c].append(Rect2(width - mid - PANE / 2.0, SILL, PANE, HEADS - SILL))
	for u: float in [1.6, 5.46]:
		if u + 1.4 < length:
			_holes[wall_b].append(Rect2(u - END_PANE / 2.0, END_SILL, END_PANE, HEADS - END_SILL))
	_hatch = length > 3.6 and _room(wall_b, 1.58, 2.8)
	if _hatch:
		_holes[wall_b].append(Rect2(0.61, 0.9, 1.94, 1.14))


## The roof rises from the drivers' wall and the far one to the middle.
func _roof_over(deep: float) -> float:
	return _eaves() + (ridge - _eaves()) * (1.0 - absf(2.0 * deep / length - 1.0))


func _make_materials(noise: Texture2D) -> void:
	super(noise)
	var wall: ShaderMaterial = _materials.wall
	wall.set_shader_parameter("paint", Vector3(0.66, 0.84, 0.56))
	wall.set_shader_parameter("stripe", BAND)
	wall.set_shader_parameter("stripe_paint", Vector3(0.065, 0.175, 0.105))
	wall.set_shader_parameter("board_paint", Vector3(0.84, 0.82, 0.785))
	wall.set_shader_parameter("bounced", 0.45)
	wall.set_shader_parameter("lamps", 0.8)
	_materials.roof.set_shader_parameter("level", 0.6)
	_materials.roof.set_shader_parameter("bounce", Vector3(0.42, 0.42, 0.40))
	_materials.view.set_shader_parameter("level", 5.0)
	_materials.view.set_shader_parameter("leafy", 1.0)
	_materials.view.set_shader_parameter("strength", 1.15)


# --- The shell ---------------------------------------------------------------

func _build_walls() -> void:
	for side in [wall_a, wall_b, wall_c, wall_d]:
		var end: bool = side in [wall_b, wall_d]
		_wall_round(side, length if end else width, end)
		_box("matte", side, BLACK, Vector3((length if end else width) / 2.0, PLINTH / 2.0, 0.011), Vector3(length if end else width, PLINTH, 0.022))
	for side in [wall_a, wall_b, wall_c]:
		for hole: Rect2 in _holes[side]:
			if hole.position.y > 3.0:
				_high_window(side, hole)


## A wall with its openings left out, in cells whose corners all meet so that
## nothing shows between them.
func _wall_round(side: Transform3D, long: float, end: bool) -> void:
	var id := float([wall_a, wall_b, wall_c, wall_d].find(side))
	var across: Array[float] = [0.0, long]
	var eaves := _eaves()
	var up: Array[float] = [0.0, eaves]
	if end:
		across.append(long / 2.0)
	for hole: Rect2 in _holes[side]:
		for u in [hole.position.x, hole.end.x]:
			if not across.has(u):
				across.append(u)
		for y in [hole.position.y, hole.end.y]:
			if not up.has(y):
				up.append(y)
	across.sort()
	up.sort()
	for i in across.size() - 1:
		var u0 := across[i]
		var u1 := across[i + 1]
		for k in up.size() - 1:
			var mid := Vector2((u0 + u1) / 2.0, (up[k] + up[k + 1]) / 2.0)
			if not _holes[side].any(func(hole: Rect2) -> bool: return hole.has_point(mid)):
				_wall_piece(side, [Vector2(u0, up[k]), Vector2(u1, up[k]), Vector2(u1, up[k + 1]), Vector2(u0, up[k + 1])], id)
		if end: # the gable
			var corners := [Vector2(u0, eaves), Vector2(u1, eaves)]
			for u in [u1, u0]: # (a triangle at each end)
				if _roof_over(u) > eaves + 0.001:
					corners.append(Vector2(u, _roof_over(u)))
			_wall_piece(side, corners, id)


func _wall_piece(side: Transform3D, pts: Array, id: float) -> void:
	_poly("wall", side, pts.map(func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, 0)), Vector3.BACK, Color(0, 0, 0, 1), false, pts, Vector2(id, id))


## The four sides of an opening, going this far back into the wall.
func _reveal(side: Transform3D, r: Rect2, deep: float, colour: Color) -> void:
	var a := r.position
	var b := r.end
	for f in [[Vector2(a.x, a.y), Vector2(b.x, a.y), Vector3.UP], [Vector2(a.x, b.y), Vector2(b.x, b.y), Vector3.DOWN],
			[Vector2(a.x, a.y), Vector2(a.x, b.y), Vector3.RIGHT], [Vector2(b.x, a.y), Vector2(b.x, b.y), Vector3.LEFT]]:
		var p: Vector2 = f[0]
		var q: Vector2 = f[1]
		_poly("matte", side, [Vector3(p.x, p.y, 0), Vector3(q.x, q.y, 0), Vector3(q.x, q.y, -deep), Vector3(p.x, p.y, -deep)], f[2], colour, false)


## A dark framed window of four panes set back in the wall, with its curtains:
## a pair in the long walls, one on the right in the end one.
func _high_window(side: Transform3D, r: Rect2) -> void:
	const BAR := 0.07
	_reveal(side, r, RECESS, CREAM)
	_view(side, r, -RECESS, 1.0)
	var mid := r.get_center()
	var z := -RECESS + 0.025
	for x in [r.position.x + BAR / 2.0, mid.x, r.end.x - BAR / 2.0]:
		_box("satin", side, WINDOW_FRAME, Vector3(x, mid.y, z), Vector3(BAR, r.size.y, 0.05))
	for y in [r.position.y + BAR / 2.0, r.position.y + r.size.y * 0.47, r.end.y - BAR / 2.0]:
		_box("satin", side, WINDOW_FRAME, Vector3(mid.x, y, z - 0.002), Vector3(r.size.x, BAR, 0.05))
	_box("matte", side, CREAM.lightened(0.3), Vector3(mid.x, r.position.y - 0.015, 0.012), Vector3(r.size.x + 0.08, 0.03, 0.024))
	var rail := Vector2(r.position.x - 0.85, r.end.x + 0.85)
	if side == wall_b:
		rail = Vector2(r.position.x - 0.05, r.end.x + 0.6)
		_curtain(side, r.end.x - 0.14, r.end.x + 0.56, 3.87, 6.5, 0.1, CLOTH, 0.8)
	else:
		_curtain(side, r.position.x - 0.8, r.position.x - 0.16, 3.85, 6.5, 0.1, CLOTH, 0.8)
		_curtain(side, r.end.x + 0.16, r.end.x + 0.8, 3.85, 6.5, 0.1, CLOTH, 0.8)
	_box("matte", side, CREAM, Vector3((rail.x + rail.y) / 2.0, 6.52, 0.1), Vector3(rail.y - rail.x, 0.035, 0.03))


func _build_roof() -> void:
	var rise := ridge - TOP
	var slope := Vector2(length / 2.0, rise).length()
	# A frame for each slope: x along the hall, y out through the roof, z up it.
	var up_far := Vector3(0, rise, length / 2.0).normalized()
	var up_near := Vector3(0, rise, -length / 2.0).normalized()
	var far := wall_a * Transform3D(Basis(Vector3.RIGHT, up_far.cross(Vector3.RIGHT), up_far), Vector3(0, TOP, 0))
	var near := wall_a * Transform3D(Basis(Vector3.LEFT, up_near.cross(Vector3.LEFT), up_near), Vector3(width, TOP, length))
	var purlins := maxi(3, roundi(slope / 1.5))
	for s in 2:
		var t: Transform3D = [far, near][s]
		_sheet(t, 0.0, 0.0, width, slope, 0.0, ROOF_WHITE, 1.0)
		for i in purlins + 1:
			var z := slope - 0.2 if i == purlins else 0.12 + (slope - 0.2) * i / purlins
			_roof_box(t, PURLINS, Vector3(width / 2.0, -PURLIN / 2.0, z), Vector3(width, PURLIN, 0.065))
		for i in bays.size() - 1:
			var x0 := bays[i] if s == 0 else width - bays[i + 1]
			var x1 := bays[i + 1] if s == 0 else width - bays[i]
			_panel_lamp(t * Transform3D(Basis(), Vector3((x0 + x1) / 2.0, -PURLIN - 0.06, slope * 0.5)))
			if i > 1 and s == 0:
				_roof_box(t, BLACK, Vector3(x0 + 0.9, -PURLIN - 0.16, slope * 0.27), Vector3(0.12, 0.32, 0.12))
			# Braced in the two end bays: two crosses up each slope.
			if i == 0 or i == bays.size() - 2:
				for k in 2:
					var z0 := slope * (0.02 + 0.48 * k)
					var z1 := slope * (0.48 + 0.48 * k)
					_bar("roof", t, FRAME_GREEN, Vector3(x0, -0.24, z0), Vector3(x1, -0.24, z1), Vector2(0.06, 0.06))
					_bar("roof", t, FRAME_GREEN, Vector3(x0, -0.31, z1), Vector3(x1, -0.31, z0), Vector2(0.06, 0.06))
		for i in range(1, bays.size() - 1):
			_rafter(t, bays[i] if s == 0 else width - bays[i], slope)
	if width > 14.0 and length > 8.0:
		_duct()


## One side of a frame: an I-beam from a plate on the wall up to the ridge.
func _rafter(t: Transform3D, x: float, slope: float) -> void:
	var under := -PURLIN - BEAM
	_roof_box(t, FRAME_GREEN, Vector3(x, -PURLIN - BEAM / 2.0, slope / 2.0), Vector3(0.03, BEAM, slope))
	for y in [-PURLIN - 0.01, under]:
		_roof_box(t, FRAME_GREEN, Vector3(x, y, slope / 2.0), Vector3(0.16, 0.02, slope))
	_roof_box(t, FRAME_GREEN, Vector3(x, under + BEAM / 2.0 - 0.06, 0.03), Vector3(0.2, BEAM + 0.14, 0.04))
	# Deeper where the two halves meet.
	_roof_box(t, FRAME_GREEN, Vector3(x, under - 0.06, slope - 0.35), Vector3(0.03, 0.14, 0.7))


func _panel_lamp(t: Transform3D) -> void:
	lamps.append(t)
	_roof_box(t, Color8(0xe6, 0xe6, 0xe2), Vector3(0, 0.02, 0), Vector3(0.62, 0.07, 0.62))
	_box("glow", t, Color(1.0, 0.98, 0.93, 0.9), Vector3(0, -0.02, 0), Vector3(0.54, 0.012, 0.54), true)


## The white fabric air duct hanging along under the ridge, a little slack, and
## the basketball hoop's winch and folded arms beside its end.
func _duct() -> void:
	const ROUND := 14
	const RADIUS := 0.38
	var from := width * 0.24
	var to := width * 0.79
	var y := ridge - 1.75
	var z := length / 2.0
	var cloth := Color(Color8(0xe2, 0xe0, 0xd8), 0.0)
	var rings := maxi(6, roundi((to - from) / 0.45))
	var b := _batch("roof", true)
	var first: int = b.verts.size()
	for i in rings + 1:
		var x := lerpf(from, to, float(i) / rings)
		for k in ROUND + 1:
			var a := TAU * k / ROUND
			var slack := 1.0 + 0.035 * sin(i * 2.3 + sin(a) * 2.0) + 0.02 * sin(i * 1.1 + a * 3.0)
			b.verts.append(wall_a * Vector3(x, y + sin(a) * RADIUS * slack, z + cos(a) * RADIUS * slack))
			b.normals.append((wall_a.basis * Vector3(0.12 * sin(i * 2.3), sin(a), cos(a))).normalized())
			b.colours.append(cloth.darkened(0.05 + 0.05 * sin(i * 1.7 + a)))
			b.uvs.append(Vector2(x, a))
			b.uv2s.append(Vector2.ZERO)
	for i in rings:
		for k in ROUND:
			var p := first + i * (ROUND + 1) + k
			var q := p + ROUND + 1
			for v in [p, p + 1, q + 1, p, q + 1, q]:
				b.indices.append(v)
	for e in [[from, Vector3.LEFT], [to, Vector3.RIGHT]]:
		var pts: Array = []
		for k in ROUND:
			var a := TAU * k / ROUND
			pts.append(Vector3(e[0], y + sin(a) * RADIUS * 0.98, z + cos(a) * RADIUS * 0.98))
		_poly("roof", wall_a, pts, e[1], cloth.darkened(0.08), true)
	for i in range(1, bays.size() - 1):
		if bays[i] > from and bays[i] < to:
			_bar("roof", wall_a, PURLINS, Vector3(bays[i], y + RADIUS, z), Vector3(bays[i], ridge - 0.4, z), Vector2(0.02, 0.02))
	for i in [1, bays.size() - 2]:
		var out := -1.0 if i == 1 else 1.0
		var at := Vector3(bays[i] + out * 0.3, ridge - 0.72, z - 0.75)
		_roof_box(wall_a, BLACK, at, Vector3(0.3, 0.26, 0.3))
		for s in [-0.55, 0.55]:
			_bar("roof", wall_a, PURLINS, at + Vector3(0, 0, s), at + Vector3(out * 1.9, -0.1, s), Vector2(0.05, 0.05))
		_bar("roof", wall_a, PURLINS, at + Vector3(out * 1.9, -0.1, -0.9), at + Vector3(out * 1.9, -0.1, 0.9), Vector2(0.05, 0.05))
		_bar("roof", wall_a, PURLINS, at + Vector3(0, 0, -0.9), at + Vector3(0, 0, 0.9), Vector2(0.05, 0.05))


# --- What's on the walls -------------------------------------------------------

## The far wall: two pairs of fire doors, and the cords and conduits by them.
func _build_wall_a() -> void:
	var a := wall_a
	var spots: Array[float] = [(bays[1] + bays[2]) / 2.0 - 0.13]
	if bays.size() > 3:
		spots.append((bays[bays.size() - 2] + bays[-1]) / 2.0 + 0.1)
	for u in spots:
		if _room(a, u, 1.95, true):
			_dark_doors(a, u, 1.75, true)
			_exit_box(a, u + 0.45, 2.24)
			_box("matte", a, WHITE, Vector3(u - 0.05, 2.25, 0.035), Vector3(0.42, 0.1, 0.07))
			_call_point(a, u + 1.25)
	for i in range(1, bays.size() - 1):
		_conduit(a, bays[i] - 1.2)


## The end on the drivers' right: the kitchen hatch, the doors, plaques, the
## notice board and a way through.
func _build_wall_b() -> void:
	var b := wall_b
	if _hatch:
		_kitchen(b, _holes[b].back())
	if _room(b, 3.5, 0.5):
		_box("matte", b, PLASTIC, Vector3(3.5, 2.12, 0.05), Vector3(0.42, 0.24, 0.1))
		_box("matte", b, RED, Vector3(3.44, 2.1, 0.102), Vector3(0.05, 0.05, 0.004))
		_bar("matte", b, Color8(0x6d, 0x6f, 0x70), Vector3(3.5, 2.24, 0.015), Vector3(3.5, _roof_over(3.5) - 0.2, 0.015), Vector2(0.025, 0.025))
	if _room(b, 7.1, 2.1, true):
		_dark_doors(b, 7.1, 1.9, false)
		_disc(b, RED, Vector3(6.6, 2.26, 0.0), 0.1, 0.05, "satin")
		_box("satin", b, RED, Vector3(7.03, 2.25, 0.04), Vector3(0.09, 0.09, 0.08))
		_box("matte", b, WHITE, Vector3(7.13, 4.41, 0.05), Vector3(0.34, 0.15, 0.1))
	for spec in [[9.65, 0.42, Color8(0x3a, 0x2a, 0x1c)], [10.3, 0.4, Color8(0x8a, 0x6a, 0x30)], [10.8, 0.2, Color8(0xb8, 0xb4, 0xa6)]]:
		if _room(b, spec[0], spec[1]):
			_box("satin", b, spec[2], Vector3(spec[0], 1.92, 0.012), Vector3(spec[1], 0.24, 0.024))
	if _room(b, 11.5, 1.05):
		_notices(b, 11.5)
	if _room(b, 12.65, 1.2, true):
		_way_through(b, 12.65, 1.1)


## Behind the drivers: the tall heaters, with a door by the last of them.
func _build_wall_c() -> void:
	var c := wall_c
	var at := (c.affine_inverse() * Vector3(stage.x, 0, stage.y)).x
	for part: float in HallKind.HOLBEACH_HEATERS: # (this wall's left is the drivers' right)
		var clear := absf(width * part - at) > (stage_long + HallKind.HEATER_WIDE) / 2.0
		if clear and _room(c, width * part, 1.75, true):
			_tall_heater(c, width * part)
	if _room(c, width - 1.88, 1.05, true):
		_single_dark_door(c, width - 1.88, 0.95)
		if _room(c, width - 0.95, 0.4):
			_extinguisher(c, width - 0.95)


## The plain end on the drivers' left: one pair of fire doors.
func _build_wall_d(_track, _track_length: float, _track_width: float) -> void:
	var d := wall_d
	if _room(d, 1.41, 1.95, true):
		_dark_doors(d, 1.41, 1.8, true)
		_exit_box(d, 1.45, 2.24)
		_call_point(d, 2.7)
	if length > 9.0:
		_box("matte", d, WHITE, Vector3(7.33, 2.67, 0.02), Vector3(0.5, 0.1, 0.04))
		_box("matte", d, WHITE, Vector3(7.46, 4.63, 0.05), Vector3(0.34, 0.2, 0.1))


## A pair of dark brown doors; the fire doors have push bars and notices.
func _dark_doors(side: Transform3D, u: float, wide: float, fire: bool) -> void:
	_frame_round(side, u, wide, DOORS.darkened(0.25), "satin", DOOR)
	_box("matte", side, BLACK, Vector3(u, DOOR / 2.0, 0.012), Vector3(wide - 0.1, DOOR - 0.05, 0.024))
	var leaf := wide / 2.0 - 0.06
	for s in [-1.0, 1.0]:
		var cu: float = u + s * (leaf / 2.0 + 0.005)
		_box("satin", side, DOORS, Vector3(cu, DOOR / 2.0 - 0.02, 0.022), Vector3(leaf, DOOR - 0.07, 0.035))
		if fire:
			_box("metal", side, STAINLESS, Vector3(cu, 1.0, 0.095), Vector3(leaf - 0.1, 0.04, 0.035))
			for x in [-1.0, 1.0]:
				_box("metal", side, STAINLESS, Vector3(cu + x * (leaf / 2.0 - 0.07), 1.03, 0.07), Vector3(0.05, 0.13, 0.07))
			_box("matte", side, WHITE, Vector3(cu, 1.5 + s * 0.05, 0.041), Vector3(0.3, 0.21, 0.004))
		else:
			_box("metal", side, STAINLESS.lightened(0.3), Vector3(u + s * 0.1, 1.25, 0.042), Vector3(0.08, 0.34, 0.008))
	if fire:
		_box("metal", side, STAINLESS, Vector3(u, DOOR / 2.0, 0.046), Vector3(0.018, DOOR - 0.1, 0.012))
		_box("matte", side, GREEN, Vector3(u + leaf / 2.0, 1.15, 0.041), Vector3(0.42, 0.09, 0.005))
		_box("matte", side, WHITE, Vector3(u + leaf / 2.0, 1.15, 0.043), Vector3(0.3, 0.025, 0.005))
	else:
		_box("matte", side, WHITE, Vector3(u + leaf / 2.0, 1.55, 0.041), Vector3(0.21, 0.3, 0.004))
		_box("matte", side, Color8(0x2d, 0x4d, 0xa0), Vector3(u + leaf / 2.0, 1.6, 0.043), Vector3(0.17, 0.14, 0.004))


func _single_dark_door(side: Transform3D, u: float, wide: float) -> void:
	_frame_round(side, u, wide, DOORS.darkened(0.25), "satin", DOOR)
	_box("satin", side, DOORS, Vector3(u, DOOR / 2.0 - 0.02, 0.02), Vector3(wide - 0.11, DOOR - 0.07, 0.035))
	_box("matte", side, WHITE, Vector3(u, 1.55, 0.039), Vector3(0.2, 0.28, 0.004))
	_box("matte", side, Color8(0x3a, 0x4a, 0xa8), Vector3(u, 1.27, 0.039), Vector3(0.18, 0.2, 0.004))
	_box("metal", side, STAINLESS, Vector3(u - wide / 2.0 + 0.14, 1.02, 0.06), Vector3(0.12, 0.025, 0.025))


## The way through to the rest of the building, with a paler room beyond.
func _way_through(side: Transform3D, u: float, wide: float) -> void:
	_frame_round(side, u, wide, DOORS.darkened(0.1), "satin", DOOR)
	_box("matte", side, Color8(0x8d, 0x89, 0x7c), Vector3(u, DOOR / 2.0, 0.006), Vector3(wide - 0.1, DOOR - 0.05, 0.012))
	_box("matte", side, Color8(0x5a, 0x4a, 0x38), Vector3(u, 0.15, 0.008), Vector3(wide - 0.1, 0.3, 0.012))
	_box("satin", side, DOORS, Vector3(u + wide / 2.0 - 0.14, DOOR / 2.0, 0.01), Vector3(0.18, DOOR - 0.06, 0.016))


## The hatch through to the kitchen, its shutters folded back on the wall.
func _kitchen(side: Transform3D, r: Rect2) -> void:
	const DEEP := 0.7
	var grey := Color8(0x9d, 0xa0, 0xa2)
	_reveal(side, r, DEEP, Color8(0x6e, 0x66, 0x5a))
	_box("matte", side, Color8(0x8a, 0x78, 0x60), Vector3(r.get_center().x, r.get_center().y, -DEEP), Vector3(r.size.x, r.size.y, 0.01))
	_box("glow", side, Color(1.0, 0.9, 0.72, 0.2), Vector3(r.get_center().x + 0.2, r.end.y - 0.1, -DEEP + 0.02), Vector3(0.9, 0.06, 0.02))
	# Shelves, cupboards and what's on them.
	_box("satin", side, Color8(0x3a, 0x34, 0x30), Vector3(r.position.x + 0.4, r.position.y + 0.62, -DEEP + 0.12), Vector3(0.7, 0.6, 0.22))
	_box("satin", side, STAINLESS, Vector3(r.end.x - 0.45, r.position.y + 0.3, -DEEP + 0.15), Vector3(0.6, 0.45, 0.28))
	for p in [[0.95, 0.2, 0.09, RED], [1.1, 0.26, 0.1, WHITE], [1.24, 0.17, 0.08, Color8(0xe0, 0xb0, 0x28)]]:
		_box("satin", side, p[3], Vector3(r.position.x + p[0], r.position.y + p[1] / 2.0 + 0.02, -0.4), Vector3(p[2], p[1], p[2]))
	_box("satin", side, Color8(0xc9, 0xc4, 0xb8), Vector3(r.get_center().x, r.position.y + 0.005, -DEEP / 2.0 + 0.1), Vector3(r.size.x + 0.04, 0.035, DEEP + 0.2))
	for s in [-1.0, 1.0]:
		var edge: float = r.position.x if s < 0.0 else r.end.x
		_box("satin", side, grey, Vector3(edge + s * 0.25, r.get_center().y, 0.035), Vector3(0.48, r.size.y + 0.06, 0.03))
		_box("satin", side, grey.darkened(0.25), Vector3(edge + s * 0.25, r.get_center().y, 0.051), Vector3(0.012, r.size.y, 0.004))


func _notices(side: Transform3D, u: float) -> void:
	_box("satin", side, Color8(0x6b, 0x6d, 0x6e), Vector3(u, 1.6, 0.01), Vector3(1.0, 0.8, 0.02))
	for p in [[-0.36, 0.24, 0.2, 0.24, Color8(0x3f, 0x8f, 0x5c)], [-0.36, -0.14, 0.2, 0.34, RED], [-0.06, 0.18, 0.28, 0.34, WHITE],
			[-0.06, -0.2, 0.26, 0.3, Color8(0xd9, 0xdc, 0xd2)], [0.3, 0.16, 0.3, 0.4, WHITE], [0.3, -0.24, 0.3, 0.24, Color8(0xcf, 0xd8, 0xe2)]]:
		_box("matte", side, p[4], Vector3(u + p[0], 1.6 + p[1], 0.022), Vector3(p[2], p[3], 0.004))


## A tall dark grey fan heater, with louvres along its top and foot.
func _tall_heater(side: Transform3D, u: float) -> void:
	const WIDE := HallKind.HEATER_WIDE
	const HIGH := 2.27
	const DEEP := 0.41
	_box("satin", side, HEATER_SIDE, Vector3(u, HIGH / 2.0 + 0.04, DEEP / 2.0), Vector3(WIDE, HIGH - 0.08, DEEP))
	_box("matte", side, BLACK, Vector3(u, 0.05, DEEP / 2.0 - 0.03), Vector3(WIDE - 0.06, 0.1, DEEP - 0.06))
	for part in [[0.36, 0.52], [0.9, 1.22], [1.75, 0.46]]: # its panels: middle, height
		_box("satin", side, HEATER, Vector3(u, part[0] + (0.09 if part[0] == 0.36 else 0.0), DEEP + 0.004), Vector3(WIDE - 0.1, part[1] - 0.012, 0.01))
	for y in [0.16, 2.11]:
		_box("matte", side, Color8(0x10, 0x11, 0x13), Vector3(u, y, DEEP + 0.004), Vector3(WIDE - 0.1, 0.19, 0.008))
		for k in 4:
			_box("satin", side, HEATER, Vector3(u, y + (k - 1.5) * 0.046, DEEP + 0.01), Vector3(WIDE - 0.12, 0.014, 0.01))


func _call_point(side: Transform3D, u: float) -> void:
	_box("satin", side, RED, Vector3(u, 1.93, 0.025), Vector3(0.1, 0.1, 0.05))
	_box("matte", side, WHITE, Vector3(u, 1.93, 0.027), Vector3(0.05, 0.05, 0.05))
	_box("matte", side, RED, Vector3(u, 1.76, 0.004), Vector3(0.1, 0.13, 0.008))


## A white conduit down from the band, with a cord up to the window.
func _conduit(side: Transform3D, u: float) -> void:
	_box("matte", side, WHITE, Vector3(u, 2.2, 0.02), Vector3(0.035, 0.52, 0.04))
	_box("matte", side, WHITE, Vector3(u, 1.93, 0.03), Vector3(0.07, 0.12, 0.06))

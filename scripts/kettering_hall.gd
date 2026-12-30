## The Kettering club's hall, worked out from Joe's photos: cream painted blockwork, white
## frames under a white tiled ceiling, full height windows with roller blinds on to a street
## of houses, glazed doors at the end on the drivers' left and a lean-to store at the other.
## A track asks for it with `hall: "kettering"`.
##
## The frames go from the drivers' wall to the windows. Places here are mostly given as x
## along from the drivers' left and y out from their wall: see _at. The hall stops at the
## front of the store (wall_b); over that, and past its far end, it goes on for another
## STORE metres to the real end wall. Other sizes get more or fewer frames, and leave out what
## no longer fits.
##
## The website's is components/drive/ketteringHall.ts: keep the same.
extends "res://scripts/holbeach_hall.gd"

## The real hall: from the drivers' wall to the windows, and across to the store (m).
const KET_SIZE := Vector2(14.75, 21.18)
const EAVE := 5.87
const RISE := 0.316
const STORE := 3.0
const STORE_TOP := 2.87
const STORE_BACK := 4.05
## The way past the store's far end, to the doors in the end wall.
const PAST := 2.37
## Where the frames are along the real hall, in pairs with a window between; and in a
## longer one, in every MODULE metres of it.
const PAIRS := [2.51, 5.81, 10.46, 13.84, 18.36, 21.72]
const MODULE := 8.06
const PAIR := Vector2(0.2957, 0.711)
const COLUMN := 0.3
const COLUMN_DEEP := 0.24
const KNEE := 4.95
const RAFTERS := 0.3
## The windows: the bar across them, and where their blinds stop.
const TRANSOM := 2.83
const UPPER_BLIND := 4.2
const LOWER_BLIND := 1.4
const WINDOW_DEEP := 0.16

const WALL_CREAM := Color8(0xe9, 0xe1, 0xcf)
const GLOSS := Color8(0xee, 0xec, 0xe5)
const CEILING := Color8(0xe4, 0xe3, 0xdf)
const BLIND := Color8(0xe2, 0xda, 0xc8)
const ALUMINIUM := Color8(0x26, 0x2b, 0x33)
const NET_GREEN := Color8(0x10, 0x86, 0x60)
const PAD_BLUE := Color8(0x1d, 0x55, 0xae)
const CLUB_BLUE := Color8(0x1a, 0x46, 0x9c)
const BOARD_GREEN := Color8(0x12, 0x5c, 0x35)
const OLD_CARPET := Color8(0x45, 0x47, 0x4b)
const BEADING := Color8(0x8a, 0x5c, 0x36)

## The whole hall's length, over the store.
var _whole := 0.0
## How far out from the drivers' wall the store goes.
var _store_to := 0.0


static func ridge_height(hall_length: float) -> float:
	return EAVE + minf(4.0, hall_length / 2.0 * RISE)


func ridge_for(_hall_width: float, hall_length: float) -> float:
	return ridge_height(hall_length)


func _eaves() -> float:
	return EAVE


## x along from the drivers' left, up, and y out from their wall, as that wall's own.
func _at(x: float, up: float, y: float) -> Vector3:
	return Vector3(width - x, up, y)


func _plan_bays() -> void:
	# (lamps shine down, not every way: matched to the photos)
	_lamp_cut = Vector2(-0.1, 1.0)
	_light_rows = 40
	_gloom = Vector3(0.9, 3.5, 6.0)
	_whole = width + STORE
	_store_to = length - PAST if length > 8.0 else length
	bays = []
	var real := KET_SIZE.y + STORE
	if _whole > real * 0.8 and _whole < real * 1.25:
		for x: float in PAIRS:
			bays.append(x * _whole / real)
	else:
		var n := maxi(1, roundi(_whole / MODULE))
		for i in n:
			bays.append((i + PAIR.x) * _whole / n)
			bays.append((i + PAIR.y) * _whole / n)
	for side in [wall_a, wall_b, wall_c, wall_d]:
		_taken[side] = []
		no_boards[side] = []
		_holes[side] = []
	for i in bays.size():
		# (each column stands on both long walls)
		for spec in [[wall_a, bays[i]], [wall_c, width - bays[i]]]:
			var z := Vector2(spec[1] - COLUMN / 2.0 - 0.05, spec[1] + COLUMN / 2.0 + 0.05)
			if z.y > 0.0 and z.x < width:
				keep_clear[spec[0]].append(z)
				_taken[spec[0]].append(z)
		if i % 2 == 0:
			var from := bays[i] + COLUMN / 2.0 + 0.02
			var to := bays[i + 1] - COLUMN / 2.0 - 0.02
			if to - from > 0.8:
				_holes[wall_a].append(Rect2(from, 0.0, to - from, EAVE))
				if from < width:
					var z := Vector2(from, minf(to, width))
					no_boards[wall_a].append(z)
					_taken[wall_a].append(z)
	# The glazed end, about its middle.
	var glass := minf(2.95, length - 2.0)
	if glass > 1.6:
		_holes[wall_d].append(Rect2(length / 2.0 + 0.08 - glass / 2.0, 0.0, glass, EAVE))
		var hole: Rect2 = _holes[wall_d][0]
		_room(wall_d, hole.get_center().x, glass + 0.1, true)
	if _store_to < length:
		keep_clear[wall_b].append(Vector2(0.0, length - _store_to))
		_taken[wall_b].append(Vector2(0.0, length - _store_to))
	# The store's two pairs of doors.
	for spec in [[_store_to - 1.6, 1.74], [2.93, 1.74]]:
		var u: float = length - spec[0]
		if spec[0] > 1.0 and _room(wall_b, u, spec[1] + 0.12, true):
			_holes[wall_b].append(Rect2(u - spec[1] / 2.0, 0.0, spec[1], DOOR_HEAD))


const DOOR_HEAD := 2.1


func _make_materials(noise: Texture2D) -> void:
	super(noise)
	var wall: ShaderMaterial = _materials.wall
	wall.set_shader_parameter("painted", 1.0)
	wall.set_shader_parameter("stripe", Vector2(1000.0, 1000.0))
	wall.set_shader_parameter("paint", Vector3(0.93, 0.872, 0.745))
	wall.set_shader_parameter("bounced", 0.6)
	wall.set_shader_parameter("lamps", 0.72)
	_materials.roof.set_shader_parameter("level", 0.72)
	wall.set_shader_parameter("joints", 0.45)
	_materials.roof.set_shader_parameter("bounce", Vector3(0.50, 0.49, 0.465))
	_materials.roof.set_shader_parameter("tiles", 1.0)
	_materials.view.set_shader_parameter("leafy", 0.0)
	_materials.view.set_shader_parameter("street", 1.0)
	_materials.view.set_shader_parameter("strength", 1.1)


# --- The shell ---------------------------------------------------------------

## The end wall behind the store: wall_b, further back.
func _gable() -> Transform3D:
	return wall_b * Transform3D(Basis(), Vector3(0, 0, -STORE))


func _build_walls() -> void:
	_cells(wall_a, 0.0, _whole, EAVE, _holes[wall_a], 0.0)
	_cells(wall_c, -STORE, width, EAVE, [], 2.0)
	_wall_round(wall_d, length, true)
	_cells(wall_b, length - _store_to, length, STORE_TOP, _holes[wall_b], 1.0)
	var back := _gable()
	_cells(back, 0.0, length, EAVE, [], 1.0)
	_wall_piece(back, [Vector2(0, EAVE), Vector2(length, EAVE), Vector2(length / 2.0, ridge)], 1.0)
	_build_store()
	for x in bays:
		_portal(x)
	# Piers up the two ends, and beading round the floor.
	for spec in [[wall_d, 3.5, 0.0], [wall_d, 5.78, 0.0], [wall_d, 9.06, 0.0], [wall_d, 11.1, 0.0],
			[back, 3.2, STORE_BACK], [back, 7.25, STORE_BACK], [back, 10.75, STORE_BACK]]:
		var u: float = spec[1] * length / KET_SIZE.x
		if spec[0] == back:
			u = length - u
		_wall_box(spec[0], u, 0.22, spec[2], _roof_over(u) - 0.05, 0.11)
	_bead(wall_a, 0.0, _whole, _holes[wall_a])
	_bead(wall_c, -STORE, width, [])
	_bead(wall_d, 0.0, length, _holes[wall_d])
	_bead(wall_b, length - _store_to, length, _holes[wall_b])
	for i in _holes[wall_a].size():
		_tall_window(_holes[wall_a][i])
	if not _holes[wall_d].is_empty():
		_glazed_end(_holes[wall_d][0])


## Blockwork from u0 to u1 with openings left out, in cells whose corners all meet.
func _cells(side: Transform3D, u0: float, u1: float, high: float, holes: Array, id: float) -> void:
	var across: Array[float] = [u0, u1]
	var up: Array[float] = [0.0, high]
	for hole: Rect2 in holes:
		for u in [hole.position.x, hole.end.x]:
			if not across.has(u) and u > u0 and u < u1:
				across.append(u)
		for y in [hole.position.y, hole.end.y]:
			if not up.has(y) and y < high:
				up.append(y)
	across.sort()
	up.sort()
	for i in across.size() - 1:
		for k in up.size() - 1:
			var r := Rect2(across[i], up[k], across[i + 1] - across[i], up[k + 1] - up[k])
			if not holes.any(func(hole: Rect2) -> bool: return hole.has_point(r.get_center())):
				_wall_piece(side, [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], id)


## A square pier of the same painted blocks: its front and two sides.
func _wall_box(side: Transform3D, u: float, wide: float, low: float, high: float, deep: float) -> void:
	var row := float(maxi(0, [wall_a, wall_b, wall_c, wall_d].find(side)))
	if side == _gable():
		row = 1.0
	var a := u - wide / 2.0
	var b := u + wide / 2.0
	for f in [[Vector3(a, low, deep), Vector3(b, low, deep), Vector3.BACK, 0.0], [Vector3(a, low, 0), Vector3(a, low, deep), Vector3.LEFT, 0.16], [Vector3(b, low, deep), Vector3(b, low, 0), Vector3.RIGHT, 0.16]]:
		var p: Vector3 = f[0]
		var q: Vector3 = f[1]
		var up := Vector3(0, high - low, 0)
		var far := p.distance_to(q)
		_poly("wall", side, [p, q, q + up, p + up], f[2], Color(0, 0, f[3], 1), false,
			[Vector2(a, low), Vector2(a + far, low), Vector2(a + far, high), Vector2(a, high)], Vector2(row, row))


func _bead(side: Transform3D, u0: float, u1: float, holes: Array) -> void:
	var at := u0
	var stops := holes.map(func(h: Rect2) -> Vector2: return Vector2(h.position.x, h.end.x))
	stops.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
	stops.append(Vector2(u1, u1))
	for s: Vector2 in stops:
		if s.x - at > 0.05:
			_box("matte", side, BEADING, Vector3((at + s.x) / 2.0, 0.035, 0.012), Vector3(s.x - at, 0.07, 0.024))
		at = s.y


## One white frame: its feet against both long walls, deep at the corners, up to the ridge.
func _portal(x: float) -> void:
	const REACH := 1.3
	var c := wall_c
	var mid := length / 2.0
	var reach := minf(REACH, mid * 0.5)
	var paint := Color(CEILING, 0.0)
	for side in [wall_a, wall_c]:
		_wall_box(side, x if side == wall_a else width - x, COLUMN, 0.0, KNEE, COLUMN_DEEP)
	for s in [1.0, -1.0]:
		var put := func(y: float, up: float, off: float) -> Vector3: return _at(x + off, up, y if s > 0.0 else length - y)
		var under := [Vector2(COLUMN_DEEP, KNEE), Vector2(reach, _roof_over(reach) - RAFTERS), Vector2(mid, ridge - RAFTERS)]
		var over := [Vector2(0.0, KNEE), Vector2(0.0, EAVE), Vector2(reach, _roof_over(reach)), Vector2(mid, ridge)]
		for off in [-COLUMN / 2.0, COLUMN / 2.0]:
			var out := Vector3(-signf(off), 0, 0) # (this wall's x runs the other way)
			for face in [[over[0], under[0], under[1], over[2], over[1]], [under[1], under[2], over[3], over[2]]]:
				_poly("roof", c, face.map(func(p: Vector2) -> Vector3: return put.call(p.x, p.y, off)), out, Color(paint.darkened(0.05), 0.0), true)
		for i in 2:
			var a: Vector2 = under[i]
			var b: Vector2 = under[i + 1]
			var out := Vector3(0, -(b.x - a.x), (b.y - a.y) * s).normalized()
			_poly("roof", c, [put.call(a.x, a.y, -COLUMN / 2.0), put.call(a.x, a.y, COLUMN / 2.0), put.call(b.x, b.y, COLUMN / 2.0), put.call(b.x, b.y, -COLUMN / 2.0)], out, paint, true)


func _build_roof() -> void:
	var rise := ridge - EAVE
	var slope := Vector2(length / 2.0, rise).length()
	# A frame for each slope: x along the hall, y out through the roof, z up it.
	var up_far := Vector3(0, rise, length / 2.0).normalized()
	var up_near := Vector3(0, rise, -length / 2.0).normalized()
	var far := wall_a * Transform3D(Basis(Vector3.RIGHT, up_far.cross(Vector3.RIGHT), up_far), Vector3(0, EAVE, 0))
	var near := wall_a * Transform3D(Basis(Vector3.LEFT, up_near.cross(Vector3.LEFT), up_near), Vector3(_whole, EAVE, length))
	for s in 2:
		var t: Transform3D = [far, near][s]
		_sheet(t, 0.0, 0.0, _whole, slope, 0.0, CEILING, 1.0)
		_roof_box(t, GLOSS, Vector3(_whole / 2.0, -0.02, 0.03), Vector3(_whole, 0.04, 0.06))
		for x in bays:
			for part: float in ([0.325, 0.677] if slope > 5.0 else [0.5]):
				_tube_lamp(t * Transform3D(Basis(), Vector3(x if s == 0 else _whole - x, -RAFTERS - 0.05, slope * part)))
	_net_rail()


## A white fluorescent fitting along the underside of a frame.
func _tube_lamp(t: Transform3D) -> void:
	lamps.append(t)
	_roof_box(t, WHITE, Vector3(0, 0.02, 0), Vector3(0.17, 0.05, 1.5))
	_box("glow", t, Color(1.0, 0.985, 0.94, 0.75), Vector3(0, -0.025, 0), Vector3(0.13, 0.05, 1.44), true)


## The rail for the dividing net, hung down the middle and round to the glazed end, where
## the net is pulled back.
func _net_rail() -> void:
	if length < 10.0 or width < 12.0:
		return
	var up := 6.95
	var mid := length / 2.0 - 0.1
	var end := mid + 3.45
	var pts := [_at(_whole - 0.1, up, mid), _at(2.1, up, mid), _at(1.3, up, mid + 0.25), _at(0.62, up, mid + 0.95), _at(0.36, up, mid + 1.8), _at(0.3, up, end)]
	for i in pts.size() - 1:
		_bar("roof", wall_c, Color8(0xb9, 0xba, 0xb6), pts[i], pts[i + 1], Vector2(0.05, 0.05))
	for x in bays:
		if x > 2.2:
			_bar("roof", wall_c, Color8(0xb9, 0xba, 0xb6), _at(x + 0.25, up, mid), _at(x + 0.25, _roof_over(mid) - 0.02, mid), Vector2(0.025, 0.025))


## The store: a lean-to across the end, with white fascia and a cream roof sloping up to the wall.
func _build_store() -> void:
	var b := wall_b
	var from := length - _store_to
	var mid := (from + length) / 2.0
	var long := length - from
	_poly("matte", b, [Vector3(from - 0.06, STORE_TOP + 0.06, 0.1), Vector3(length, STORE_TOP + 0.06, 0.1), Vector3(length, STORE_BACK, -STORE), Vector3(from - 0.06, STORE_BACK, -STORE)],
		Vector3(0, STORE, STORE_BACK - STORE_TOP).normalized(), Color8(0xdb, 0xd5, 0xc6), false)
	_box("matte", b, GLOSS, Vector3(mid - 0.03, STORE_TOP + 0.01, 0.05), Vector3(long + 0.06, 0.1, 0.1))
	if from > 0.0:
		_poly("wall", b, [Vector3(from, 0, 0), Vector3(from, 0, -STORE), Vector3(from, STORE_BACK, -STORE), Vector3(from, STORE_TOP + 0.02, 0)], Vector3.LEFT, Color(0, 0, 0.05, 1), false,
			[Vector2(from, 0), Vector2(from + STORE, 0), Vector2(from + STORE, STORE_BACK), Vector2(from, STORE_TOP + 0.02)], Vector2(1, 1))
		_box("matte", b, GLOSS, Vector3(from - 0.05, STORE_TOP + 0.02, 0.05), Vector3(0.02, 0.1, 0.1))
		# Beyond it, the doors in the end wall.
		var g := _gable()
		_white_doors(g, 1.4, 1.8, true, false)
		_exit_box(g, 1.24, 2.4)
	for i in _holes[b].size():
		var hole: Rect2 = _holes[b][i]
		_reveal(b, hole, 1.7, Color8(0xb9, 0xb2, 0xa2))
		_box("matte", b, Color8(0x9b, 0x95, 0x88), Vector3(hole.get_center().x, hole.get_center().y, -1.7), Vector3(hole.size.x, hole.size.y, 0.01))
		_white_doors(b, hole.get_center().x, hole.size.x, false, true)
		var u := hole.get_center().x + 0.42
		if i == 0: # spare tyres
			for k in 5:
				_add("satin", b * Transform3D(Basis.from_scale(Vector3(0.31, 0.2, 0.31)), Vector3(u, 0.1 + k * 0.21, -0.75)), _shapes.disc, BLACK.lightened(0.02 * (k % 2)), false)
		else: # a shelf, and a red trolley
			_box("matte", b, WHITE, Vector3(u, 1.02, -1.45), Vector3(0.8, 0.04, 0.4))
			for x in [-0.28, 0.0, 0.28]:
				_bar("satin", b, RED, Vector3(u + x, 0.0, -0.95), Vector3(u + x, 0.85, -1.1), Vector2(0.03, 0.03))
			for y in [0.2, 0.84]:
				_bar("satin", b, RED, Vector3(u - 0.28, y, -1.1), Vector3(u + 0.28, y, -1.1), Vector2(0.03, 0.03))


# --- The windows ---------------------------------------------------------------

## A window from the floor to the roof, its two blinds part way down.
func _tall_window(r: Rect2) -> void:
	var a := wall_a
	_reveal(a, r, WINDOW_DEEP, WALL_CREAM)
	_view(a, r, -WINDOW_DEEP, 1.0)
	var z := -WINDOW_DEEP + 0.035
	var mid := r.get_center().x
	var third := r.size.x / 3.0
	for u in [r.position.x + 0.05, r.end.x - 0.05]:
		_box("satin", a, ALUMINIUM, Vector3(u, EAVE / 2.0, z), Vector3(0.1, EAVE, 0.07))
	for k in [1.0, 2.0]:
		_box("satin", a, ALUMINIUM, Vector3(r.position.x + third * k, (TRANSOM + EAVE) / 2.0, z), Vector3(0.24, EAVE - TRANSOM, 0.07))
		_box("satin", a, ALUMINIUM, Vector3(r.position.x + third * k, TRANSOM / 2.0, z), Vector3(0.06, TRANSOM, 0.07))
	for spec in [[0.04, 0.08], [TRANSOM - 0.02, 0.2], [TRANSOM + 0.2, 0.09]]:
		_box("satin", a, ALUMINIUM, Vector3(mid, spec[0], z - 0.004), Vector3(r.size.x, spec[1], 0.066))
	_box("clear", a, Color(0.75, 0.82, 0.88, 0.16), Vector3(mid, 0.62, z + 0.02), Vector3(r.size.x - 0.2, 0.24, 0.004)) # the frosted band
	_blind(a, r, UPPER_BLIND, EAVE - 0.02)
	_blind(a, r, LOWER_BLIND, TRANSOM - 0.02)


## A roller blind across an opening, narrow enough to let light in down its sides.
func _blind(side: Transform3D, r: Rect2, low: float, high: float) -> void:
	var mid := r.get_center().x
	var wide := r.size.x - 0.11
	_box("matte", side, BLIND, Vector3(mid, (low + high) / 2.0, -0.05), Vector3(wide, high - low, 0.008))
	_box("satin", side, ALUMINIUM if high < 4.0 else Color8(0xc2, 0xc3, 0xc0), Vector3(mid, high - 0.03, -0.03), Vector3(r.size.x - 0.03, 0.08, 0.08))
	_box("satin", side, BLIND.darkened(0.12), Vector3(mid, low + 0.012, -0.05), Vector3(wide, 0.024, 0.016))


## The glazed end: a dark framed pair of doors with glass each side and above.
func _glazed_end(r: Rect2) -> void:
	var d := wall_d
	_reveal(d, r, WINDOW_DEEP, WALL_CREAM)
	_view(d, r, -WINDOW_DEEP, 1.0)
	var z := -WINDOW_DEEP + 0.035
	var mid := r.get_center().x
	var half := minf(1.03, r.size.x * 0.36)
	for u in [mid - half, mid, mid + half]:
		_box("satin", d, ALUMINIUM, Vector3(u, EAVE / 2.0, z), Vector3(0.12 if u != mid else 0.15, EAVE, 0.07))
	for u in [r.position.x + 0.02, r.end.x - 0.02]:
		_box("satin", d, ALUMINIUM, Vector3(u, EAVE / 2.0, z), Vector3(0.04, EAVE, 0.07))
	for spec in [[TRANSOM - 0.02, 0.2, r.size.x], [TRANSOM + 0.2, 0.09, half * 2.0], [0.05, 0.1, half * 2.0], [0.02, 0.04, r.size.x]]:
		_box("satin", d, ALUMINIUM, Vector3(mid, spec[0], z - 0.004), Vector3(spec[2], spec[1], 0.066))
	for s in [-1.0, 1.0]:
		_box("metal", d, STAINLESS, Vector3(mid + s * half / 2.0, 1.02, z + 0.08), Vector3(half - 0.2, 0.035, 0.03))
		_box("matte", d, BLIND, Vector3(mid + s * half / 2.0, 1.72, z + 0.02), Vector3(half - 0.15, 1.95, 0.01))
	_blind(d, r, UPPER_BLIND - 0.1, EAVE - 0.02)


# --- What's on the walls -------------------------------------------------------

## A pair of white doors in a white frame. slots: each with a long narrow window. ajar: the
## one on the right stands open into the room behind.
func _white_doors(side: Transform3D, u: float, wide: float, slots: bool, ajar: bool) -> void:
	_frame_round(side, u, wide + 0.1, GLOSS, "satin", DOOR_HEAD + 0.05)
	var leaf := wide / 2.0 - 0.01
	if not ajar:
		_box("matte", side, Color8(0x55, 0x55, 0x52), Vector3(u, DOOR_HEAD / 2.0, 0.006), Vector3(wide, DOOR_HEAD, 0.012))
	for s: float in ([-1.0] if ajar else [-1.0, 1.0]):
		var cu := u + s * wide / 4.0
		_box("satin", side, GLOSS, Vector3(cu, DOOR_HEAD / 2.0, 0.02), Vector3(leaf, DOOR_HEAD - 0.02, 0.035))
		if slots:
			_box("satin", side, Color8(0x30, 0x36, 0x3c), Vector3(u + s * 0.2, 1.32, 0.022), Vector3(0.1, 1.15, 0.035))
			_box("metal", side, STAINLESS, Vector3(u + s * 0.07, 1.1, 0.03), Vector3(0.05, 0.45, 0.035))
		else:
			_disc(side, STAINLESS.darkened(0.3), Vector3(u + s * 0.1, 1.05, 0.037), 0.035, 0.012, "metal")
		_disc(side, CLUB_BLUE, Vector3(cu, 1.62, 0.037), 0.04, 0.003)
	if ajar: # (swung back against the side of the opening)
		_box("satin", side, GLOSS.darkened(0.06), Vector3(u + wide / 2.0 - 0.05, DOOR_HEAD / 2.0, -leaf / 2.0), Vector3(0.04, DOOR_HEAD - 0.02, leaf))


## The windows' wall: the club's sign, its flag, a clock and notices.
func _build_wall_a() -> void:
	var a := wall_a
	for i in range(1, bays.size() - 1, 2): # the plain stretches between the windows
		var from := bays[i]
		var to := bays[i + 1]
		if to > width - 0.2 or to - from < 2.4:
			continue
		_box("metal", a, STAINLESS, Vector3(to - 0.28, 0.5, 0.012), Vector3(0.15, 0.09, 0.024))
		if i == 1 and _room(a, (from + to) / 2.0 + 0.45, 1.24):
			_club_sign(a, (from + to) / 2.0 + 0.45, 1.51)
		if i == 3:
			_bar("satin", a, PLASTIC, Vector3(from + 2.6, 4.5, 0.05), Vector3(to - 0.2, 4.5, 0.05), Vector2(0.03, 0.03))
			if _room(a, (from + to) / 2.0 + 0.2, 0.9):
				_flag(a, (from + to) / 2.0 + 0.2)
	for i in range(1, bays.size()):
		if bays[i] < width - 0.2 and i % 2 == 0:
			_warnings(a, bays[i], COLUMN_DEEP)
			_number_board(a, bays[i] - COLUMN / 2.0 - 0.18, 1.04 if i == 2 else 0.2, "5" if i == 2 else "3")
			if i == 2:
				_clock(a, Vector3(bays[i], 2.32, COLUMN_DEEP))
	if bays.size() > 1:
		_box("satin", a, RED, Vector3(bays[1] + 0.3, 1.5, 0.025), Vector3(0.1, 0.1, 0.05))


## The front of the store: the club's sign, a heater over it and sockets.
func _build_wall_b() -> void:
	var b := wall_b
	var at := func(y: float) -> float: return length - y
	if _store_to > 9.5:
		if _room(b, at.call(8.33), 1.25):
			_club_sign(b, at.call(8.33), 1.5)
		_box("satin", b, WHITE, Vector3(at.call(7.1), 2.7, 0.09), Vector3(2.2, 0.09, 0.14))
		for x in [-0.8, 0.8]:
			_box("satin", b, PLASTIC, Vector3(at.call(7.1) + x, 2.74, 0.03), Vector3(0.05, 0.06, 0.06))
		_box("metal", b, STAINLESS, Vector3(at.call(9.25), 0.45, 0.012), Vector3(0.62, 0.09, 0.024))
		for k in 4:
			_box("matte", b, WHITE, Vector3(at.call(9.25) + (k - 1.5) * 0.15, 0.45, 0.014), Vector3(0.08, 0.05, 0.024))
		_number_board(b, at.call(_store_to - 0.13), 1.0, "3")
	if _store_to > 5.0:
		_number_board(b, at.call(4.12), 1.0, "4")
		_box("metal", b, STAINLESS, Vector3(at.call(1.2), 0.45, 0.012), Vector3(0.6, 0.09, 0.024))
	var g := _gable()
	for y in [2.85, 11.8]:
		if y < length - 1.0 and length > 10.0:
			_vent(g, length - y)


## Behind the drivers: the air conditioning units up the wall, a cupboard door and the fire exit.
func _build_wall_c() -> void:
	var c := wall_c
	for i in range(1, bays.size(), 2): # one over each long bay, and one by each pair
		var x := (bays[i] + bays[i + 1]) / 2.0 if i + 1 < bays.size() else 1000.0
		for at: float in [(bays[i - 1] + bays[i]) / 2.0 - 0.1, x]:
			if at < width - 0.7:
				_air_unit(c, width - at)
	if _room(c, width - 6.55, 1.0, true):
		_cupboard(c, width - 6.55)
	if _room(c, width - 17.49, 1.3, true):
		_white_doors(c, width - 17.49, 1.18, true, false)
		_fire_exit(c, width - 17.3, 2.31)
		_disc(c, RED, Vector3(width - 19.0, 2.25, 0.0), 0.09, 0.06, "satin")
	if bays.size() > 3:
		_warnings(c, width - bays[3], COLUMN_DEEP)
		_box("metal", c, STAINLESS, Vector3(width - bays[3] - 1.4, 2.0, 0.012), Vector3(0.22, 0.09, 0.024))


## The glazed end on the drivers' left: the net and its pad, signs, vents and the spare carpet.
func _build_wall_d(_track, _track_length: float, _track_width: float) -> void:
	var d := wall_d
	var k := length / KET_SIZE.x
	if length > 10.0:
		for u: float in [2.98 * k, 11.93 * k]:
			_vent(d, u)
		_exit_box(d, 5.38 * k, 2.16)
		if _room(d, 5.55 * k, 0.2):
			_extinguisher(d, 5.6 * k)
		if _room(d, 9.24 * k, 0.2):
			_extinguisher(d, 9.27 * k)
			_box("matte", d, WHITE, Vector3(9.27 * k, 1.75, 0.075), Vector3(0.12, 0.5, 0.008))
			_box("matte", d, RED, Vector3(9.27 * k, 1.62, 0.078), Vector3(0.1, 0.16, 0.008))
		_number_board(d, 2.13, 1.22, "1")
		_number_board(d, length - 0.25, 1.05, "2")
		if width > 12.0 and _room(d, 10.12 * k, 1.35):
			_curtain(d, 9.42 * k, 10.78 * k, 1.75, 6.95, 0.24, NET_GREEN, 0.8)
			_box("satin", d, PAD_BLUE, Vector3(10.12 * k, 1.4, 0.24), Vector3(1.18, 1.1, 0.14))
			_box("satin", d, PAD_BLUE.darkened(0.15), Vector3(10.12 * k, 0.88, 0.24), Vector3(1.1, 0.06, 0.18))
			_box("matte", d, WHITE, Vector3(9.8 * k, 1.68, 0.313), Vector3(0.34, 0.26, 0.004))
	var room: float = gaps.d + 0.15
	if room > 0.7 and room < 3.0 and length > 6.0: # the rest of the carpet, rolled up
		var turn := Basis(Vector3.BACK, PI / 2.0)
		for piece in [[2.35, length * 0.52], [length * 0.525, length - 0.45]]:
			var long: float = piece[1] - piece[0]
			_add("matte", d * Transform3D(turn * Basis.from_scale(Vector3(0.13, long, 0.13)), Vector3((piece[0] + piece[1]) / 2.0, 0.13, room - 0.2)), _shapes.disc, OLD_CARPET, false)


func _air_unit(side: Transform3D, u: float) -> void:
	_box("satin", side, WHITE, Vector3(u, 3.92, 0.11), Vector3(1.22, 0.31, 0.22))
	_box("matte", side, Color8(0x7c, 0x7f, 0x80), Vector3(u, 3.79, 0.205), Vector3(1.08, 0.035, 0.04))
	_box("matte", side, Color8(0xb9, 0xbb, 0xba), Vector3(u, 3.758, 0.12), Vector3(1.1, 0.012, 0.18))


func _cupboard(side: Transform3D, u: float) -> void:
	_frame_round(side, u, 0.95, GLOSS, "satin", 2.02)
	_box("satin", side, GLOSS, Vector3(u, 1.0, 0.018), Vector3(0.84, 1.96, 0.03))
	_box("metal", side, STAINLESS, Vector3(u - 0.32, 1.0, 0.05), Vector3(0.13, 0.025, 0.04))


func _vent(side: Transform3D, u: float) -> void:
	_box("matte", side, Color8(0xc4, 0xbf, 0xb2), Vector3(u, 6.24, 0.02), Vector3(0.46, 0.44, 0.04))
	_box("matte", side, Color8(0x6d, 0x67, 0x60), Vector3(u, 6.24, 0.03), Vector3(0.36, 0.34, 0.04))


## A green board with a marshal's number.
func _number_board(side: Transform3D, u: float, y: float, text: String) -> void:
	_box("satin", side, BOARD_GREEN, Vector3(u, y, 0.012), Vector3(0.26, 0.38, 0.024))
	_text(side, text, WHITE, Vector3(u, y, 0.026), 0.2)


func _fire_exit(side: Transform3D, u: float, y: float) -> void:
	_box("matte", side, GREEN, Vector3(u, y, 0.012), Vector3(0.36, 0.24, 0.02))
	_text(side, "Fire", WHITE, Vector3(u, y + 0.05, 0.024), 0.07)
	_text(side, "exit", WHITE, Vector3(u, y - 0.055, 0.024), 0.07)


## Two notices, one over the other, on a column this deep.
func _warnings(side: Transform3D, u: float, deep: float) -> void:
	for spec in [[1.87, 0.17, RED], [1.57, 0.12, Color8(0x3b, 0x5c, 0xa6)]]:
		_box("matte", side, WHITE, Vector3(u, spec[0], deep + 0.004), Vector3(0.19, 0.27, 0.008))
		_disc(side, RED, Vector3(u, spec[0] + 0.07, deep + 0.008), 0.048, 0.002)
		_disc(side, WHITE, Vector3(u, spec[0] + 0.07, deep + 0.009), 0.035, 0.002)
		_box("matte", side, spec[2], Vector3(u, spec[0] - 0.06, deep + 0.006), Vector3(0.165, spec[1] * 0.75, 0.008))


func _clock(side: Transform3D, at: Vector3) -> void:
	_disc(side, Color8(0xd6, 0xd8, 0xd8), at, 0.15, 0.04, "satin")
	_disc(side, WHITE, at + Vector3(0, 0, 0.001), 0.132, 0.042)
	for i in 12:
		var a := TAU * i / 12.0
		_pen(side, BLACK, Vector2(at.x + sin(a) * 0.105, at.y + cos(a) * 0.105), Vector2(at.x + sin(a) * 0.122, at.y + cos(a) * 0.122), 0.007, "matte", at.z + 0.045)
	for hand in [[0.9, 0.07, 0.012], [3.6, 0.1, 0.008]]:
		_pen(side, BLACK, Vector2(at.x, at.y), Vector2(at.x + sin(hand[0]) * hand[1], at.y + cos(hand[0]) * hand[1]), hand[2], "matte", at.z + 0.047)


## The club's blue sign.
func _club_sign(side: Transform3D, u: float, y: float) -> void:
	_box("matte", side, CLUB_BLUE, Vector3(u, y, 0.008), Vector3(1.18, 0.58, 0.012))
	_text(side, "Kettering Model", WHITE, Vector3(u, y + 0.13, 0.016), 0.105)
	_text(side, "Car Club", WHITE, Vector3(u, y - 0.055, 0.016), 0.125)
	_box("matte", side, WHITE, Vector3(u, y - 0.2, 0.015), Vector3(0.62, 0.012, 0.004))


## The club's white feather flag on its pole, leaning a little.
func _flag(side: Transform3D, u: float) -> void:
	var z := 0.2
	_disc(side, BLACK, Vector3(u - 0.22, 0.02, z - 0.0), 0.02, 0.02)
	_box("satin", side, BLACK, Vector3(u - 0.22, 0.015, z), Vector3(0.4, 0.03, 0.3))
	var turn := side * Transform3D(Basis(Vector3.BACK, -0.17), Vector3(u - 0.22, 0.0, z))
	_bar("satin", turn, Color8(0x2a, 0x2c, 0x30), Vector3.ZERO, Vector3(0, 2.3, 0), Vector2(0.02, 0.02))
	var shape: Array = [Vector3(0, 1.0, 0.012), Vector3(0.2, 1.22, 0.012), Vector3(0.36, 1.6, 0.012), Vector3(0.42, 1.98, 0.012), Vector3(0.36, 2.26, 0.012), Vector3(0.2, 2.38, 0.012), Vector3(0.05, 2.36, 0.012), Vector3(0, 2.28, 0.012)]
	_poly("matte", turn, shape, Vector3.BACK, WHITE.lightened(0.2), false)
	var up := turn * Transform3D(Basis(Vector3.BACK, 1.36), Vector3(0.2, 1.82, 0.0))
	_text(up, "Kettering", BLACK, Vector3(0, 0.02, 0.016), 0.105)
	_text(up, "Model Car Club", BLACK, Vector3(0, -0.1, 0.016), 0.05)

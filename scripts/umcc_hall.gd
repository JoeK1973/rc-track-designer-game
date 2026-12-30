## The Ulster Model Car Club's indoor hall in Belfast, worked out from Joe's photos: a
## school's sports hall with white painted blockwork and a flat white tiled ceiling, high
## windows with dark curtains facing the drivers, two blue dividing nets drawn back against
## that wall, basketball hoops all round and a blue-grey floor. A track asks for it with
## `hall: "umcc"`.
##
## It's ClubHall with another shell and other things on the walls (see there for which wall
## is which). Places here are mostly given as x along from the drivers' left in the real hall
## and y out from their wall (UMCC); other sizes spread them out or draw them together, and
## leave out what no longer fits.
##
## The website's is components/drive/umccHall.ts: keep the same.
extends "res://scripts/holbeach_hall.gd"

## The real hall: from the drivers' wall to the windows, and across (m).
const UMCC := Vector2(16.63, 27.88)
const FLAT := 6.49
const KICK := 0.12
const LOW_HEAD := 2.05

## The lamps are boxes on the ceiling that shine down: their light fades out up the walls,
## so the tops of the walls and the ceiling are in a soft gloom (measured from the photos).
const LAMP_CUT := Vector2(0.1, 1.05)
## What's up there gets this much of the light, from here to there up.
const DIM := 0.5
const DIM_FROM := 3.4
const DIM_TO := 6.2

const CEILING := Color8(0xdc, 0xdb, 0xd6)
const CLOTH_DARK := Color8(0x20, 0x40, 0x48)
const CLOTH_PALE := Color8(0x9a, 0x9e, 0xa2)
const GLOSS := Color8(0xee, 0xee, 0xec)
const GLASS := Color8(0x1c, 0x22, 0x2a)
const DOOR_GREY := Color8(0x5a, 0x54, 0x50)
const NET_BLUE := Color8(0x1d, 0x37, 0x86)
const BAG_BLUE := Color8(0x2c, 0x78, 0xc4)
const BRACKET := Color8(0x1b, 0x37, 0x86)
const ORANGE := Color8(0xd8, 0x4a, 0x20)
const RAIL := Color8(0x77, 0x75, 0x70)

## [from, to] of the curtained windows facing the drivers, and of the windows into the
## building behind them, up high and by the floor.
const CURTAINS := [[0.87, 4.08], [5.58, 7.85], [9.75, 12.85], [14.61, 17.82], [19.14, 22.23], [23.92, 27.05]]
const CURTAIN_HIGH := Vector2(4.35, 6.21)
const INNER := [[9.13, 13.57, 5], [15.97, 18.21, 3], [19.31, 21.55, 3]]
const INNER_HIGH := Vector2(4.75, 6.05)
const SHUTTERED := [[12.47, 18.2, 4], [19.98, 22.7, 2]]
const SHUTTERED_HIGH := Vector2(1.13, 2.34)

## Set before building: how far out from their wall the front of the stage is, and how high.
var stage_front := 0.0
var stage_high := 0.0
## How much wider and deeper than the real hall this one is.
var _k := 1.0
var _j := 1.0
var _open := Rect2()


static func ridge_height(_hall_length: float) -> float:
	return FLAT


func ridge_for(_hall_width: float, _hall_length: float) -> float:
	return FLAT


func _eaves() -> float:
	return FLAT


func _roof_over(_deep: float) -> float:
	return FLAT


## x along from the drivers' left, as it is along their own wall.
func _c(x: float) -> float:
	return width - x * _k


func _plan_bays() -> void:
	_lamp_cut = LAMP_CUT
	_k = width / UMCC.y
	_j = length / UMCC.x
	bays = [0.0, width]
	for side in [wall_a, wall_b, wall_c, wall_d]:
		_taken[side] = []
		no_boards[side] = []
		_holes[side] = []
	# Windows into the building, and the doorway by the drivers' left end.
	for w in INNER:
		_holes[wall_c].append(Rect2(_c(w[1]), INNER_HIGH.x, (w[1] - w[0]) * _k, INNER_HIGH.y - INNER_HIGH.x))
	for w in SHUTTERED:
		var r := Rect2(_c(w[1]), SHUTTERED_HIGH.x, (w[1] - w[0]) * _k, SHUTTERED_HIGH.y - SHUTTERED_HIGH.x)
		_holes[wall_c].append(r)
		_taken[wall_c].append(Vector2(r.position.x, r.end.x))
		no_boards[wall_c].append(Vector2(r.position.x, r.end.x))
	if _room(wall_c, _c(3.91), 1.8, true):
		_open = Rect2(_c(3.91) - 0.85, 0.0, 1.7, LOW_HEAD + 0.05)
		_holes[wall_c].append(_open)


## Everything on the walls up there is in the same gloom.
func _commit() -> void:
	for key: String in _batches:
		var b: Dictionary = _batches[key]
		if b.mat in ["wall", "roof", "glow", "sign"]:
			continue
		for i in b.verts.size():
			var c: Color = b.colours[i]
			var k := sqrt(lerpf(1.0, DIM, smoothstep(DIM_FROM, DIM_TO, b.verts[i].y))) # (sRGB)
			b.colours[i] = Color(c.r * k, c.g * k, c.b * k, c.a)
	super()


func _make_materials(noise: Texture2D) -> void:
	super(noise)
	var wall: ShaderMaterial = _materials.wall
	wall.set_shader_parameter("painted", 1.0)
	wall.set_shader_parameter("stripe", Vector2(1000.0, 1000.0))
	wall.set_shader_parameter("paint", Vector3(0.785, 0.85, 0.89))
	wall.set_shader_parameter("bounced", 0.22)
	wall.set_shader_parameter("lamps", 1.95)
	wall.set_shader_parameter("joints", 0.45)
	_materials.roof.set_shader_parameter("bounce", Vector3(0.08, 0.115, 0.14))
	_materials.roof.set_shader_parameter("tiles", 1.0)


# --- The shell ---------------------------------------------------------------

func _build_walls() -> void:
	for side in [wall_a, wall_b, wall_c, wall_d]:
		var long := length if side in [wall_b, wall_d] else width
		_wall_round(side, long, false)
		var at := 0.0
		var stops: Array = [Vector2(long, long)]
		if side == wall_c and _open.has_area():
			stops.push_front(Vector2(_open.position.x, _open.end.x))
		for s: Vector2 in stops: # the black skirting
			_box("matte", side, BLACK, Vector3((at + s.x) / 2.0, KICK / 2.0, 0.009), Vector3(s.x - at, KICK, 0.018))
			at = s.y


func _build_roof() -> void:
	# x along from the drivers' left, y up, z back from the windows.
	var t := wall_a * Transform3D(Basis(), Vector3(0, FLAT, 0))
	_sheet(t, 0.0, 0.0, width, length, 0.0, CEILING, 1.0)
	var across := maxi(1, roundi(width / 4.65))
	var rows := maxi(1, roundi(length / 5.5))
	for i in across:
		for k in rows:
			var part: float = [0.134, 0.507, 0.886][k] if rows == 3 else (k + 0.5) / rows
			_box_lamp(t * Transform3D(Basis(), Vector3(width * (i + 0.43) / across, 0.0, length * part)))
	for x: float in [2.6, 9.8, 17.0, 24.2]: # vents
		for y: float in [12.4, 7.2]:
			_roof_box(t, Color8(0x4e, 0x4e, 0x4c), Vector3((x + 0.35) * _k, -0.004, length - y * _j), Vector3(0.55, 0.02, 0.55))
	for x: float in [9.2, 18.9]: # the rails the dividing nets run on
		_roof_box(t, RAIL, Vector3(x * _k, -0.07, length / 2.0), Vector3(0.12, 0.14, length))
		_roof_box(t, RAIL.darkened(0.35), Vector3(x * _k, -0.15, length / 2.0), Vector3(0.05, 0.03, length))
	if width > 12.0:
		var at := Vector3(5.8 * _k, 0.0, length - 7.2 * _j)
		_roof_box(t, WHITE, at + Vector3(0, -0.42, 0), Vector3(0.62, 0.3, 0.45))
		_roof_box(t, Color8(0x6a, 0x6a, 0x68), at + Vector3(0, -0.42, 0.23), Vector3(0.5, 0.2, 0.02))
		for s in [-0.22, 0.22]:
			_roof_box(t, RAIL, at + Vector3(s, -0.14, 0), Vector3(0.025, 0.28, 0.025))


## A square white fitting under the ceiling with two bright bulbs in it.
func _box_lamp(t: Transform3D) -> void:
	lamps.append(t * Transform3D(Basis(), Vector3(0, -0.2, 0)))
	_roof_box(t, WHITE, Vector3(0, -0.07, 0), Vector3(0.46, 0.14, 0.46))
	_box("glow", t, Color(0.98, 0.98, 0.95, 0.3), Vector3(0, -0.142, 0), Vector3(0.4, 0.012, 0.4), true)
	for s in [-0.095, 0.095]:
		_box("glow", t, Color(1.0, 1.0, 0.98, 1.0), Vector3(s, -0.152, 0), Vector3(0.13, 0.014, 0.3), true)


# --- What's on the walls -------------------------------------------------------

## Facing the drivers: the curtained windows, the nets, three small hoops and the fire doors.
func _build_wall_a() -> void:
	var a := wall_a
	var at := func(x: float) -> float: return x * _k
	for i in CURTAINS.size():
		_curtained(a, at.call(CURTAINS[i][0]), at.call(CURTAINS[i][1]), i)
	if _room(a, at.call(12.23), 2.0, true):
		_fire_pair(a, at.call(12.23), 1.84)
	_lit_sign(a, at.call(12.28), 2.77)
	if width < 14.0:
		return
	for x: float in [9.2, 18.9]:
		_gathered_net(a, at.call(x), 0.4 if x < 14.0 else -0.85, 0.88 if x < 14.0 else 0.92)
	for x: float in [4.83, 13.72, 23.36]:
		_small_hoop(a, at.call(x))
	for spec in [[4.78, 5.63, 1.0], [14.25, 0.0, 0.0], [23.58, 22.47, -1.0]]:
		_caged_clock(a, at.call(spec[0]), 4.42)
		if spec[2] != 0.0:
			_fan_heater(a, at.call(spec[1]), 4.06)
	# Conduits, sockets, the hatch and the numbers by the marshals' places.
	_box("matte", a, GLOSS, Vector3(at.call(5.68), 2.9, 0.012), Vector3(at.call(11.2), 0.03, 0.024))
	for spec in [[5.04, 0.36, 2.88], [13.91, 0.36, 2.86], [22.85, 0.36, 4.1]]:
		_box("matte", a, GLOSS, Vector3(at.call(spec[0]), (spec[1] + spec[2]) / 2.0, 0.01), Vector3(0.025, spec[2] - spec[1], 0.02))
		_box("satin", a, WHITE, Vector3(at.call(spec[0]), 0.25, 0.02), Vector3(0.15, 0.09, 0.04))
	_box("matte", a, GLOSS.darkened(0.12), Vector3(at.call(21.45), 1.46, 0.006), Vector3(0.63, 0.96, 0.012))
	_box("matte", a, GLOSS, Vector3(at.call(21.45), 1.46, 0.009), Vector3(0.58, 0.91, 0.012))
	for i in 8:
		var x: float = [20.72, 18.65, 16.64, 14.63, 12.72, 10.64, 8.59, 6.34][i]
		_number_card(a, at.call(x), 1.17 if i != 4 else 1.42, str(i + 1), 0.002 if i != 4 else 0.05)


## A window with its pair of dark curtains nearly drawn: a strip of daylight is left between.
func _curtained(side: Transform3D, u0: float, u1: float, i: int) -> void:
	var low := CURTAIN_HIGH.x + 0.1
	var high := CURTAIN_HIGH.y - 0.06
	_box("matte", side, GLOSS, Vector3((u0 + u1) / 2.0, (low + high) / 2.0, 0.006), Vector3(u1 - u0 - 0.1, high - low, 0.012))
	_box("glow", side, Color(0.90, 0.96, 1.0, 0.22), Vector3((u0 + u1) / 2.0, (low + high) / 2.0, 0.014), Vector3(u1 - u0 - 0.24, high - low - 0.14, 0.008))
	var part: float = u0 + (u1 - u0) * [0.46, 0.62, 0.5, 0.52, 0.55, 0.57][i]
	var gap: float = [0.1, 0.0, 0.07, 0.08, 0.12, 0.07][i]
	if gap == 0.0:
		_curtain(side, u0, u1, CURTAIN_HIGH.x, CURTAIN_HIGH.y, 0.1, CLOTH_DARK, 0.85)
	else:
		_curtain(side, u0, part - gap / 2.0, CURTAIN_HIGH.x, CURTAIN_HIGH.y, 0.1, CLOTH_DARK, 0.85)
		_curtain(side, part + gap / 2.0, u1, CURTAIN_HIGH.x + 0.04, CURTAIN_HIGH.y, 0.1, CLOTH_DARK, 0.85)
	_box("matte", side, BLACK, Vector3((u0 + u1) / 2.0, CURTAIN_HIGH.y + 0.015, 0.1), Vector3(u1 - u0 + 0.06, 0.03, 0.05))


## The grey fire doors with their push bars, in a white frame under a pale box.
func _fire_pair(side: Transform3D, u: float, wide: float) -> void:
	_frame_round(side, u, wide + 0.12, GLOSS, "satin", LOW_HEAD + 0.05)
	_box("satin", side, GLOSS.darkened(0.3), Vector3(u, LOW_HEAD + 0.19, 0.05), Vector3(wide + 0.16, 0.2, 0.1))
	_box("matte", side, BLACK, Vector3(u, LOW_HEAD / 2.0, 0.006), Vector3(wide, LOW_HEAD, 0.012))
	var leaf := wide / 2.0 - 0.012
	for s in [-1.0, 1.0]:
		var cu: float = u + s * wide / 4.0
		_box("satin", side, DOOR_GREY, Vector3(cu, LOW_HEAD / 2.0, 0.022), Vector3(leaf, LOW_HEAD - 0.03, 0.035))
		_box("metal", side, STAINLESS, Vector3(cu, 1.02, 0.1), Vector3(leaf - 0.1, 0.045, 0.035))
		for x in [-1.0, 1.0]:
			_box("metal", side, STAINLESS, Vector3(cu + x * (leaf / 2.0 - 0.08), 1.03, 0.07), Vector3(0.05, 0.12, 0.07))
		_box("matte", side, GREEN, Vector3(cu, 1.17, 0.041), Vector3(leaf - 0.22, 0.09, 0.005))
		_box("matte", side, WHITE, Vector3(cu, 1.17, 0.043), Vector3(leaf - 0.42, 0.022, 0.005))
	_box("matte", side, WHITE, Vector3(u + 0.22, 1.42, 0.041), Vector3(0.15, 0.21, 0.004))


## A card with a marshal's number, black along its top.
func _number_card(side: Transform3D, u: float, y: float, text: String, z: float) -> void:
	_box("matte", side, WHITE.lightened(0.3), Vector3(u, y, z + 0.004), Vector3(0.16, 0.23, 0.008))
	_box("matte", side, BLACK, Vector3(u, y + 0.095, z + 0.006), Vector3(0.16, 0.04, 0.008))
	_text(side, text, BLACK, Vector3(u, y - 0.02, z + 0.012), 0.13)


## A hoop's board, ring and net, the board's face this far off the wall.
func _board_and_ring(side: Transform3D, u: float, out: float, size: Vector2, low: float) -> void:
	var mid := low + size.y / 2.0
	const EDGE := 0.045
	_box("satin", side, BLACK, Vector3(u, mid, out - 0.015), Vector3(size.x, size.y, 0.03), true)
	_box("matte", side, WHITE.lightened(0.3), Vector3(u, mid, out + 0.001), Vector3(size.x - 2.0 * EDGE, size.y - 2.0 * EDGE, 0.004), true)
	_box("matte", side, WHITE, Vector3(u, mid, out - 0.031), Vector3(size.x - 2.0 * EDGE, size.y - 2.0 * EDGE, 0.004), true)
	var box := Vector2(0.32, 0.25) * size.x / 1.1
	box = box.min(Vector2(0.59, 0.45))
	var foot := 3.08
	for s in [-1.0, 1.0]:
		_box("satin", side, BLACK, Vector3(u + s * box.x / 2.0, foot + box.y / 2.0, out + 0.004), Vector3(0.035, box.y + 0.035, 0.004), true)
		_box("satin", side, BLACK, Vector3(u, foot + box.y * (0.5 + s * 0.5), out + 0.004), Vector3(box.x, 0.035, 0.004), true)
	const RIM := 0.228
	var ring := Vector3(u, 3.05, out + 0.13 + RIM)
	_box("satin", side, ORANGE, Vector3(u, 3.04, out + 0.07), Vector3(0.16, 0.1, 0.14), true)
	for i in 16:
		var a := TAU * i / 16
		var b := TAU * (i + 1) / 16
		_bar("satin", side, ORANGE, ring + Vector3(cos(a), 0, sin(a)) * RIM, ring + Vector3(cos(b), 0, sin(b)) * RIM, Vector2(0.02, 0.02), true)
		_bar("matte", side, WHITE, ring + Vector3(cos(a), 0, sin(a)) * RIM, ring + Vector3(cos(b) * 0.13, -0.4, sin(b) * 0.13), Vector2(0.007, 0.007), true)


## The small hoops along the long walls, on two wooden battens.
func _small_hoop(side: Transform3D, u: float) -> void:
	for s in [-0.3, 0.3]:
		_box("satin", side, OAK.darkened(0.25), Vector3(u + s, 3.34, 0.045), Vector3(0.09, 1.0, 0.09), true)
	_board_and_ring(side, u, 0.12, Vector2(1.1, 0.77), 2.91)
	no_boards[side].append(Vector2(u - 0.6, u + 0.6))


## The big hoops at the ends, that swing aside on a blue frame. to: the way the frame goes.
func _big_hoop(side: Transform3D, u: float, to: float) -> void:
	const OUT := 0.45
	const NEAR := 1.4
	const FAR := 2.55
	_board_and_ring(side, u, OUT, Vector2(1.83, 1.06), 2.89)
	var bar := func(a: Vector3, b: Vector3, wide := 0.055) -> void:
		_bar("satin", side, BRACKET, Vector3(u + to * a.x, a.y, a.z), Vector3(u + to * b.x, b.y, b.z), Vector2(wide, wide), true)
	for post in [[NEAR, 4.2], [FAR, 4.36]]:
		for x in [-0.05, 0.05]:
			bar.call(Vector3(post[0] + x, 3.08, 0.06), Vector3(post[0] + x, post[1], 0.06), 0.045)
		for y in [3.12, post[1] - 0.05]:
			_box("satin", side, BRACKET, Vector3(u + to * post[0], y, 0.03), Vector3(0.22, 0.1, 0.06), true)
	bar.call(Vector3(0.5, 3.05, OUT - 0.06), Vector3(FAR, 3.17, 0.1)) # along the foot, twice
	bar.call(Vector3(0.5, 3.0, OUT - 0.06), Vector3(FAR, 3.08, 0.1), 0.035)
	bar.call(Vector3(0.6, 3.1, OUT - 0.06), Vector3(NEAR, 3.68, 0.14))
	bar.call(Vector3(NEAR, 3.68, 0.14), Vector3(FAR - 0.12, 4.32, 0.1))
	bar.call(Vector3(0.5, 3.64, OUT - 0.06), Vector3(NEAR, 3.68, 0.1))
	bar.call(Vector3(0.75, 3.86, OUT - 0.06), Vector3(NEAR, 4.15, 0.1))
	for x in [-0.45, 0.45]: # behind the board
		_box("satin", side, BRACKET, Vector3(u + x, 3.4, OUT - 0.055), Vector3(0.05, 0.9, 0.04), true)
	no_boards[side].append(Vector2(minf(u - 0.95, u + to * FAR - 0.1), maxf(u + 0.95, u + to * FAR + 0.1)))


## A wire guard this big over something on the wall.
func _guard(side: Transform3D, u: float, y: float, size: Vector3) -> void:
	var wire := Color8(0x6c, 0x70, 0x74)
	var nx := maxi(2, roundi(size.x / 0.1))
	var ny := maxi(2, roundi(size.y / 0.1))
	for i in nx + 1:
		_box("satin", side, wire, Vector3(u + size.x * (float(i) / nx - 0.5), y, size.z), Vector3(0.008, size.y, 0.008))
	for i in ny + 1:
		_box("satin", side, wire, Vector3(u, y + size.y * (float(i) / ny - 0.5), size.z), Vector3(size.x, 0.008, 0.008))
	for s in [-1.0, 1.0]:
		_box("satin", side, wire, Vector3(u + s * size.x / 2.0, y, size.z / 2.0), Vector3(0.012, size.y, size.z))
		_box("satin", side, wire, Vector3(u, y + s * size.y / 2.0, size.z / 2.0), Vector3(size.x, 0.012, size.z))


## A clock with figures, under a wire guard.
func _caged_clock(side: Transform3D, u: float, y: float) -> void:
	_box("satin", side, Color8(0x8d, 0x92, 0x96), Vector3(u, y, 0.05), Vector3(0.46, 0.38, 0.1))
	_box("satin", side, Color8(0x25, 0x29, 0x2d), Vector3(u, y, 0.052), Vector3(0.38, 0.3, 0.1))
	_text(side, "12", Color8(0xb8, 0xbd, 0xbf), Vector3(u, y, 0.104), 0.14)
	_guard(side, u, y, Vector3(0.58, 0.48, 0.16))


## A dark fan heater.
func _fan_heater(side: Transform3D, u: float, y: float) -> void:
	_box("satin", side, Color8(0x2b, 0x30, 0x35), Vector3(u, y, 0.17), Vector3(0.5, 0.5, 0.28))
	for i in 5:
		_box("matte", side, Color8(0x55, 0x5b, 0x60), Vector3(u, y - 0.18 + 0.09 * i, 0.312), Vector3(0.44, 0.03, 0.006))
	_box("matte", side, GLOSS, Vector3(u, (y + FLAT) / 2.0 + 0.12, 0.01), Vector3(0.025, FLAT - y - 0.25, 0.02))


## A blue dividing net drawn back to the wall under its rail, its end tied up in a bag.
## lean: how far along the wall its foot is from its top. foot: how low the bag hangs.
func _gathered_net(side: Transform3D, u: float, lean: float, foot: float) -> void:
	const SIDES := 14
	# [height, how wide, how far folded in, the bag's or not]
	var rings := [[FLAT - 0.12, 0.24, 0.68, 0], [5.6, 0.2, 0.68, 0], [4.2, 0.17, 0.68, 0], [2.9, 0.15, 0.68, 0], [foot + 1.0, 0.14, 0.7, 0],
		[foot + 1.02, 0.16, 0.8, 1], [foot + 0.88, 0.13, 0.8, 1], [foot + 0.72, 0.19, 0.88, 1], [foot + 0.4, 0.22, 0.93, 1], [foot + 0.14, 0.2, 0.9, 1], [foot, 0.08, 0.8, 1]]
	var b := _batch("matte", false)
	var first: int = b.verts.size()
	var low := foot + 1.0
	for ring in rings:
		var along: float = lean * minf(1.0, (rings[0][0] - ring[0]) / (rings[0][0] - low)) + signf(lean) * 0.09 * maxf(0.0, low - ring[0])
		for i in SIDES + 1:
			var a := TAU * i / SIDES
			var fold: float = 1.0 if i % 2 == 0 else ring[2]
			b.verts.append(side * Vector3(u + along + cos(a) * ring[1] * fold, ring[0], 0.2 + sin(a) * minf(0.16, ring[1] * 0.8) * fold))
			b.normals.append((side.basis * Vector3(cos(a), 0.0, sin(a) + 0.4)).normalized())
			b.colours.append(BAG_BLUE.darkened(0.0 if i % 2 == 0 else 0.22) if ring[3] == 1 else NET_BLUE.darkened(0.05 if i % 2 == 0 else 0.45))
			b.uvs.append(Vector2.ZERO)
			b.uv2s.append(Vector2.ZERO)
	for k in rings.size() - 1:
		for i in SIDES:
			var p := first + k * (SIDES + 1) + i
			var q := p + SIDES + 1
			for v in [p, p + 1, q + 1, p, q + 1, q]:
				b.indices.append(v)
	var tip := u + lean
	no_boards[side].append(Vector2(minf(u, tip) - 0.35, maxf(u, tip) + 0.35))


## Two white grilles, one over the other.
func _grilles(side: Transform3D, u: float) -> void:
	for y in [0.59, 0.24]:
		_box("satin", side, GLOSS, Vector3(u, y, 0.012), Vector3(0.98, 0.17, 0.024))
		for i in 3:
			_box("matte", side, Color8(0x5c, 0x60, 0x62), Vector3(u, y - 0.045 + 0.045 * i, 0.022), Vector3(0.88, 0.02, 0.008))


## A yellow notice.
func _caution(side: Transform3D, u: float, y: float) -> void:
	_box("matte", side, Color8(0xe6, 0xc2, 0x1a), Vector3(u, y, 0.005), Vector3(0.22, 0.16, 0.01))
	_box("matte", side, BLACK, Vector3(u, y + 0.01, 0.007), Vector3(0.15, 0.06, 0.01))


## The end on the drivers' right.
func _build_wall_b() -> void:
	var b := wall_b
	if length > 9.0:
		_big_hoop(b, length - 9.92 * _j, 1.0)
	if length > 6.0:
		_grilles(b, length - 3.78 * _j)
		_caution(b, length - 1.65 * _j, 1.28)
		_caution(b, length - 16.0 * _j, 1.05)


## Behind the drivers: windows into the building, wooden doors and the way out.
func _build_wall_c() -> void:
	var c := wall_c
	for i in INNER.size():
		_inner_window(c, _holes[c][i], INNER[i][2], false)
	for i in SHUTTERED.size():
		_inner_window(c, _holes[c][INNER.size() + i], SHUTTERED[i][2], true)
	if _open.has_area():
		_way_out(c, _open)
	if _room(c, _c(10.22), 1.95, true):
		_wood_pair(c, _c(10.22), 1.7)
	if _room(c, _c(19.24), 1.2, true):
		_wood_door(c, _c(19.24), 1.05, "4")
	if _room(c, _c(24.4), 1.2, true):
		_wood_door(c, _c(24.4), 1.05, "")
	if _room(c, _c(7.77), 0.75):
		_box("matte", c, GLOSS, Vector3(_c(7.77), 1.53, 0.008), Vector3(0.66, 0.84, 0.016))
		_box("matte", c, Color8(0xd9, 0xe2, 0xea), Vector3(_c(7.77), 1.53, 0.011), Vector3(0.6, 0.78, 0.016))
	if width > 14.0:
		for x: float in [4.86, 13.69, 23.4]:
			_small_hoop(c, _c(x))
		for spec in [[4.8, 5.55], [14.39, 0.0], [23.5, 22.6]]:
			_caged_clock(c, _c(spec[0]), 4.4)
			if spec[1] > 0.0:
				_fan_heater(c, _c(spec[1]), 4.04)
		_box("satin", c, BLACK, Vector3(_c(12.1), 1.5, 0.006), Vector3(0.09, 0.15, 0.012)) # a socket
	_club_banner()


## A white framed window into the building. low: by the floor, with pale curtains behind it.
func _inner_window(side: Transform3D, r: Rect2, panes: int, low: bool) -> void:
	const BAR := 0.055
	var deep := 0.12
	_jambs(side, r, deep)
	var mid := r.get_center()
	if low:
		_box("matte", side, Color8(0x23, 0x25, 0x28), Vector3(mid.x, mid.y, -0.5), Vector3(r.size.x + 0.6, r.size.y + 0.6, 0.01))
		var part := r.size.x / panes
		for i in panes: # drawn part way across each pane
			var u := r.position.x + part * i
			var from := u + part * (0.0 if i % 2 == 0 else 0.3)
			_curtain(side, from, from + part * 0.7, r.position.y - 0.05, r.end.y + 0.05, -0.27, CLOTH_PALE, 0.9)
		_box("clear", side, Color(0.7, 0.78, 0.84, 0.14), Vector3(mid.x, mid.y, -deep + 0.03), Vector3(r.size.x, r.size.y, 0.004))
		_box("matte", side, GLOSS, Vector3(mid.x, r.position.y - 0.02, 0.02), Vector3(r.size.x + 0.1, 0.04, 0.05))
	else:
		_box("satin", side, GLASS, Vector3(mid.x, mid.y, -deep), Vector3(r.size.x, r.size.y, 0.01))
	for i in panes + 1:
		var u := clampf(r.position.x + r.size.x * i / panes, r.position.x + BAR / 2.0, r.end.x - BAR / 2.0)
		_box("satin", side, GLOSS, Vector3(u, mid.y, -deep + 0.03), Vector3(BAR, r.size.y, 0.05))
	for y in [r.position.y + BAR / 2.0, r.end.y - BAR / 2.0]:
		_box("satin", side, GLOSS, Vector3(mid.x, y, -deep + 0.028), Vector3(r.size.x, BAR, 0.05))


## The four sides of an opening, going this far back, in the wall's own paint.
func _jambs(side: Transform3D, r: Rect2, deep: float) -> void:
	var row := float([wall_a, wall_b, wall_c, wall_d].find(side))
	var a := r.position
	var b := r.end
	for f in [[Vector2(a.x, a.y), Vector2(b.x, a.y), Vector3.UP, 0.0], [Vector2(a.x, b.y), Vector2(b.x, b.y), Vector3.DOWN, 0.22],
			[Vector2(a.x, a.y), Vector2(a.x, b.y), Vector3.RIGHT, 0.12], [Vector2(b.x, a.y), Vector2(b.x, b.y), Vector3.LEFT, 0.12]]:
		var p: Vector2 = f[0]
		var q: Vector2 = f[1]
		_poly("wall", side, [Vector3(p.x, p.y, 0), Vector3(q.x, q.y, 0), Vector3(q.x, q.y, -deep), Vector3(p.x, p.y, -deep)], f[2], Color(0, 0, f[3], 1), false, [p, q, q, p], Vector2(row, row))


## A big lit exit sign.
func _lit_sign(side: Transform3D, u: float, y: float) -> void:
	_box("matte", side, WHITE, Vector3(u, y, 0.03), Vector3(0.62, 0.31, 0.06))
	_box("glow", side, Color(0.10, 0.62, 0.50, 0.2), Vector3(u, y, 0.061), Vector3(0.58, 0.27, 0.004))
	var white := Color(0.95, 1.0, 1.0, 0.24)
	_running_man(side, Vector2(u - 0.15, y), 0.2, white, "glow", 0.065)
	_arrow(side, Vector2(u + 0.02, y), 0.17, white, "glow", 0.065)
	_box("glow", side, white, Vector3(u + 0.18, y, 0.065), Vector3(0.12, 0.18, 0.003))


## The dark strip over a door, in the same white frame.
func _over_door(side: Transform3D, u: float, wide: float) -> void:
	_frame_round(side, u, wide + 0.14, GLOSS, "satin", 2.4)
	_box("satin", side, GLOSS, Vector3(u, LOW_HEAD + 0.03, 0.028), Vector3(wide + 0.04, 0.07, 0.056))
	_box("satin", side, GLASS, Vector3(u, 2.22, 0.01), Vector3(wide + 0.04, 0.29, 0.02))


func _leaf(side: Transform3D, u: float, wide: float, handle: float) -> void:
	_box("oak", side, OAK, Vector3(u, LOW_HEAD / 2.0, 0.02), Vector3(wide - 0.012, LOW_HEAD - 0.02, 0.03))
	_box("metal", side, STAINLESS, Vector3(u + handle * (wide / 2.0 - 0.12), 1.1, 0.038), Vector3(0.08, 0.36, 0.008))


func _wood_door(side: Transform3D, u: float, wide: float, number: String) -> void:
	_over_door(side, u, wide)
	_box("matte", side, BLACK, Vector3(u, LOW_HEAD / 2.0, 0.006), Vector3(wide, LOW_HEAD, 0.012))
	_leaf(side, u, wide, 1.0)
	for y in [0.98, 1.32, 1.62]:
		_box("matte", side, Color8(0x6f, 0x62, 0x86), Vector3(u - 0.12, y, 0.037), Vector3(0.2, 0.2, 0.004))
		_box("matte", side, WHITE, Vector3(u - 0.12, y + 0.02, 0.039), Vector3(0.15, 0.08, 0.004))
	if number != "":
		_number_card(side, u + wide / 2.0 - 0.17, 1.72, number, 0.036)


func _wood_pair(side: Transform3D, u: float, wide: float) -> void:
	_frame_round(side, u, wide + 0.12, GLOSS, "satin", LOW_HEAD + 0.05)
	_box("matte", side, BLACK, Vector3(u, LOW_HEAD / 2.0, 0.006), Vector3(wide, LOW_HEAD, 0.012))
	for s in [-1.0, 1.0]:
		_leaf(side, u + s * wide / 4.0, wide / 2.0, -s)
		_disc(side, Color8(0x25, 0x4f, 0xa0), Vector3(u + s * 0.16, 1.55, 0.036), 0.04, 0.004)


## The open doorway to the rest of the building, one leaf folded back inside.
func _way_out(side: Transform3D, r: Rect2) -> void:
	const DEEP := 2.2
	var u := r.get_center().x
	_over_door(side, u, r.size.x)
	_reveal(side, r, DEEP, Color8(0x7b, 0x68, 0x55))
	_box("matte", side, Color8(0x5c, 0x45, 0x34), Vector3(u, r.get_center().y, -DEEP), Vector3(r.size.x, r.size.y, 0.01))
	_box("oak", side, OAK.darkened(0.45), Vector3(u, 1.0, -DEEP + 0.02), Vector3(0.9, 2.0, 0.02))
	for s in [-1.0, 1.0]:
		_box("oak", side, OAK.darkened(0.3), Vector3(u + s * (r.size.x / 2.0 - 0.03), LOW_HEAD / 2.0, -0.45), Vector3(0.045, LOW_HEAD - 0.03, 0.8))
	_lit_sign(side, u, 2.75)


## The club's banner along the front of the stage: my own lettering, not the club's artwork.
func _club_banner() -> void:
	var high := minf(0.78, stage_high - 0.1)
	if stage_long < 2.6 or high < 0.4:
		return
	var c := wall_c
	var u := (c.affine_inverse() * Vector3(stage.x, 0, stage.y)).x
	var y := stage_high - 0.05 - high / 2.0
	var k := high / 0.78
	var z := stage_front + 0.018
	_box("matte", c, WHITE.lightened(0.2), Vector3(u, y, z), Vector3(2.4 * k, high, 0.006))
	_text(c, "UMCC", RED, Vector3(u - 0.52 * k, y + 0.16 * k, z + 0.005), 0.28 * k)
	_box("matte", c, RED, Vector3(u - 0.52 * k, y - 0.045 * k, z + 0.004), Vector3(1.0 * k, 0.025 * k, 0.003))
	_text(c, "Ulster Model Car Club", BLACK, Vector3(u, y - 0.23 * k, z + 0.005), 0.13 * k)
	for s in [-1.0, 1.0]: # two chequered flags, crossed
		var flag := c * Transform3D(Basis(Vector3.BACK, -s * 0.5), Vector3(u + 0.62 * k, y + 0.02 * k, z + 0.004))
		_box("matte", flag, BLACK, Vector3(0, 0.12 * k, 0), Vector3(0.016 * k, 0.46 * k, 0.002))
		for i in 5:
			for j in 4:
				if (i + j) % 2 == 0:
					_box("matte", flag, BLACK, Vector3(s * (0.032 + 0.05 * i) * k, (0.33 - 0.05 * j) * k, 0.001), Vector3(0.05, 0.05, 0.002 / k) * k)


## The end on the drivers' left.
func _build_wall_d(_track, _track_length: float, _track_width: float) -> void:
	var d := wall_d
	if length > 9.0:
		_big_hoop(d, 10.3 * _j, -1.0)
	if length > 6.0:
		_grilles(d, 14.0 * _j)
		_box("satin", d, RED, Vector3(4.16 * _j, 1.39, 0.025), Vector3(0.1, 0.1, 0.05))

## The sports hall at Crewe that the LMP Nationals and Mini Masters are run in, worked out from
## Jon's photos: brown brick over a blue-grey painted band, a blue sports floor, white
## lattice trusses under dark ribbed decking, pale panels sloping up to it from the two long
## walls, and a spectators' balcony across the end on the drivers' left. The pits are behind
## the drivers. A track asks for it with `hall: "crewe"`.
##
## The trusses go from the drivers' wall to the far one. Places here are mostly given as x
## along from the drivers' left and y out from their wall (see _at), in the real hall's
## metres; other sizes stretch the shell, and leave out what no longer fits.
##
## Measured against the 30 x 14 m carpet: the sizes, what's on the far wall and the drivers'
## right, and the lamps. Estimated: how many trusses there are and how deep, the balcony's
## depth, and what's on the drivers' wall beyond what the pits hide. The makers' banners
## in the photos are left out.
extends "res://scripts/kettering_hall.gd"

## The real hall: from the drivers' wall to the far one, and across (m).
const CREWE_SIZE := Vector2(24.45, 34.05)
const WALL_HEAD := 6.35
## Where the sloping side panels meet the decking: this far in from the long walls, and this high.
const SHOULDER := Vector2(2.0, 8.0)
const DECK_TOP := 8.4
const TRUSS_STEP := 4.86
const CHORD := 6.5
const DADO := 2.05
const LINE_AT := 0.87
## The balcony: the top of its front, its floor, how far it goes back, and where along the end
## wall it is (from the drivers' wall).
const BALCONY_SILL := 3.85
const BALCONY_FLOOR := 3.3
const BALCONY_DEEP := 3.2
const BALCONY_SPAN := Vector2(0.8, 22.9)

const TRUSS_WHITE := Color8(0xdd, 0xd6, 0xc4)
const DECKING := Color8(0x35, 0x37, 0x3a)
const SIDE_PANELS := Color8(0xd0, 0xd3, 0xd4)
const DARK_JOINT := Color8(0x3a, 0x2f, 0x28)
const PALE_LINE := Color8(0xc4, 0xcc, 0xc6)
const MAT_BLUE := Color8(0x1c, 0x1f, 0x8c)
const CREWE_NET := Color8(0x0d, 0x5a, 0x42)
const RIM_ORANGE := Color8(0xe0, 0x4a, 0x2c)
const GREY_DOOR := Color8(0x3e, 0x42, 0x46)
const DARK_RAIL := Color8(0x4a, 0x4e, 0x52)
const PALE_OAK := Color8(0xc8, 0x8f, 0x4a)


func ridge_for(_hall_width: float, _hall_length: float) -> float:
	return DECK_TOP


func _eaves() -> float:
	return WALL_HEAD


## How far in the side panels come.
func _inset() -> float:
	return minf(SHOULDER.x, length * 0.15)


## The roof's underside, this far out from the drivers' wall: up the side panels, then nearly level.
func _roof_over(deep: float) -> float:
	var edge := clampf(minf(deep, length - deep), 0.0, length / 2.0)
	var inset := _inset()
	if edge < inset:
		return lerpf(WALL_HEAD, SHOULDER.y, edge / inset)
	return lerpf(SHOULDER.y, DECK_TOP, (edge - inset) / maxf(0.01, length / 2.0 - inset))


## The real hall's x and y in this one.
func _across(x: float) -> float:
	return x * width / CREWE_SIZE.y


func _out(y: float) -> float:
	return y * length / CREWE_SIZE.x


## Near enough the real one's size for the things that need all of it.
func _big() -> bool:
	return width > CREWE_SIZE.y * 0.8 and length > CREWE_SIZE.x * 0.8


func _plan_bays() -> void:
	# (lamps shine down, not every way)
	_lamp_cut = Vector2(-0.1, 1.0)
	_light_rows = 40
	_gloom = Vector3(0.85, 3.0, 6.0)
	bays = []
	var n := maxi(1, roundi(width / TRUSS_STEP))
	for i in n + 1:
		bays.append(width * i / n)
	for side in [wall_a, wall_b, wall_c, wall_d]:
		_taken[side] = []
		no_boards[side] = []
		_holes[side] = []
	if _big():
		var from := _out(BALCONY_SPAN.x)
		_holes[wall_d].append(Rect2(from, BALCONY_SILL, _out(BALCONY_SPAN.y) - from, WALL_HEAD - BALCONY_SILL))


func _make_materials(noise: Texture2D) -> void:
	super(noise)
	var wall: ShaderMaterial = _materials.wall
	wall.set_shader_parameter("painted", 0.0)
	wall.set_shader_parameter("dado", DADO)
	wall.set_shader_parameter("paint", Vector3(0.185, 0.245, 0.36))
	wall.set_shader_parameter("block", Vector2(0.225, 0.075))
	wall.set_shader_parameter("brick_tint", Vector3(0.88, 0.71, 0.69))
	wall.set_shader_parameter("band_bottom", 1000.0)
	wall.set_shader_parameter("joints", 1.0)
	wall.set_shader_parameter("bounced", 0.42)
	wall.set_shader_parameter("lamps", 0.95)
	var roof: ShaderMaterial = _materials.roof
	roof.set_shader_parameter("tiles", 0.0)
	roof.set_shader_parameter("level", 0.75)
	roof.set_shader_parameter("ribs", 0.5)
	roof.set_shader_parameter("rib_wide", 0.1)
	roof.set_shader_parameter("bounce", Vector3(0.40, 0.42, 0.44))


# --- The shell ---------------------------------------------------------------

func _build_walls() -> void:
	_cells(wall_a, 0.0, width, WALL_HEAD, [], 0.0)
	_cells(wall_c, 0.0, width, WALL_HEAD, [], 2.0)
	for spec in [[wall_b, 1.0], [wall_d, 3.0]]:
		var side: Transform3D = spec[0]
		var id: float = spec[1]
		_cells(side, 0.0, length, WALL_HEAD, _holes[side], id)
		var inset := _inset()
		_wall_piece(side, [Vector2(0, WALL_HEAD), Vector2(length, WALL_HEAD), Vector2(length - inset, SHOULDER.y), Vector2(length / 2.0, DECK_TOP), Vector2(inset, SHOULDER.y)], id)
	for spec in [[wall_a, width], [wall_b, length], [wall_c, width], [wall_d, length]]:
		var side: Transform3D = spec[0]
		var long: float = spec[1]
		_bead(side, 0.0, long, [])
		_box("matte", side, PALE_LINE, Vector3(long / 2.0, LINE_AT, 0.002), Vector3(long, 0.055, 0.004))
	# The dark joints up the brickwork.
	for spec in [[wall_a, _across(17.8)], [wall_c, width - _across(17.8)], [wall_b, length - _out(17.75)], [wall_b, length - _out(6.9)]]:
		var side: Transform3D = spec[0]
		_box("matte", side, DARK_JOINT, Vector3(spec[1], WALL_HEAD / 2.0, 0.002), Vector3(0.022, WALL_HEAD, 0.005))
	if not _holes[wall_d].is_empty():
		_balcony(_holes[wall_d][0])


## The spectators' balcony: a room behind the end wall, open above its front, with a rail along it.
func _balcony(r: Rect2) -> void:
	var d := wall_d
	var from := r.position.x
	var to := r.end.x
	var mid := (from + to) / 2.0
	var long := to - from
	var back := -BALCONY_DEEP
	var tall := WALL_HEAD - BALCONY_FLOOR
	_poly("matte", d, [Vector3(from, BALCONY_FLOOR, 0), Vector3(to, BALCONY_FLOOR, 0), Vector3(to, BALCONY_FLOOR, back), Vector3(from, BALCONY_FLOOR, back)], Vector3.UP, Color8(0x3c, 0x40, 0x48), false)
	_poly("matte", d, [Vector3(from, WALL_HEAD, 0), Vector3(to, WALL_HEAD, 0), Vector3(to, WALL_HEAD, back), Vector3(from, WALL_HEAD, back)], Vector3.DOWN, Color8(0x8e, 0x8f, 0x8c), false)
	_poly("wall", d, [Vector3(from, BALCONY_FLOOR, back), Vector3(to, BALCONY_FLOOR, back), Vector3(to, WALL_HEAD, back), Vector3(from, WALL_HEAD, back)], Vector3.BACK, Color(0, 0, 0.45, 1), false,
		[Vector2(from, BALCONY_FLOOR), Vector2(to, BALCONY_FLOOR), Vector2(to, WALL_HEAD), Vector2(from, WALL_HEAD)], Vector2(3, 3))
	for e in [[from, Vector3.RIGHT], [to, Vector3.LEFT]]:
		var u: float = e[0]
		var normal: Vector3 = e[1]
		_poly("wall", d, [Vector3(u, BALCONY_FLOOR, 0), Vector3(u, BALCONY_FLOOR, back), Vector3(u, WALL_HEAD, back), Vector3(u, WALL_HEAD, 0)], normal, Color(0, 0, 0.35, 1), false,
			[Vector2(u, BALCONY_FLOOR), Vector2(u + BALCONY_DEEP, BALCONY_FLOOR), Vector2(u + BALCONY_DEEP, WALL_HEAD), Vector2(u, WALL_HEAD)], Vector2(3, 3))
	# Its front: a pale coping, and a dark rail with posts.
	_box("matte", d, Color8(0xcf, 0xca, 0xbe), Vector3(mid, BALCONY_SILL, -0.13), Vector3(long, 0.08, 0.34))
	for y: float in [BALCONY_SILL + 0.27, BALCONY_SILL + 0.5]:
		_bar("satin", d, DARK_RAIL, Vector3(from, y, -0.12), Vector3(to, y, -0.12), Vector2(0.05, 0.05))
	var posts := maxi(2, roundi(long / 1.8))
	for i in posts + 1:
		var u := lerpf(from + 0.05, to - 0.05, float(i) / posts)
		_box("satin", d, DARK_RAIL, Vector3(u, BALCONY_SILL + 0.25, -0.12), Vector3(0.05, 0.5, 0.05))
	# A door at the back, columns up to the roof, and a few lights.
	_box("satin", d, Color8(0x52, 0x36, 0x24), Vector3(to - 2.6, BALCONY_FLOOR + 1.0, back + 0.03), Vector3(0.9, 2.0, 0.05))
	for part: float in [0.0, 0.34, 0.67, 1.0]:
		_box("satin", d, TRUSS_WHITE, Vector3(lerpf(from + 0.12, to - 0.12, part), BALCONY_FLOOR + tall / 2.0, -0.42), Vector3(0.2, tall, 0.2))
	for i in 4:
		_box("glow", d, Color(1.0, 0.97, 0.9, 0.35), Vector3(lerpf(from, to, (i + 0.5) / 4.0), WALL_HEAD - 0.03, back * 0.55), Vector3(1.2, 0.03, 0.14))


func _build_roof() -> void:
	var inset := _inset()
	var mid := length / 2.0
	for s: float in [1.0, -1.0]:
		var put := func(x: float, y: float) -> Vector3:
			return _at(x, _roof_over(y), y if s > 0.0 else length - y)
		# The pale panels up from the long wall, then the decking, its ribs along the hall.
		for spec in [[0.0, inset, SIDE_PANELS, 0.0], [inset, mid, DECKING, 1.0]]:
			var y0: float = spec[0]
			var y1: float = spec[1]
			var paint: Color = spec[2]
			var kind: float = spec[3]
			var out := Vector3(0, y0 - y1, (_roof_over(y1) - _roof_over(y0)) * s).normalized()
			_poly("roof", wall_c, [put.call(0.0, y0), put.call(width, y0), put.call(width, y1), put.call(0.0, y1)], out, Color(paint, kind), true,
				[Vector2(y0, 0.0), Vector2(y0, width), Vector2(y1, width), Vector2(y1, 0.0)])
		# A pipe along the top of each long wall.
		_bar("roof", wall_c, PLASTIC, _at(0.0, WALL_HEAD - 0.16, 0.14 if s > 0.0 else length - 0.14), _at(width, WALL_HEAD - 0.16, 0.14 if s > 0.0 else length - 0.14), Vector2(0.09, 0.09))
	for i in range(1, bays.size() - 1):
		_lattice(bays[i])
	_rails()
	# The lamps, in rows of four between the trusses.
	for i in bays.size() - 1:
		var x := (bays[i] + bays[i + 1]) / 2.0
		for off: float in [-6.0, -2.0, 2.0, 6.0]:
			if absf(off) < mid - inset - 0.5:
				_twin_lamp(x, mid + off)


## A white truss from the drivers' wall to the far one.
func _lattice(x: float) -> void:
	var c := wall_c
	var chord := Vector2(0.18, 0.2)
	var inset := _inset()
	var under := 0.16
	_bar("roof", c, TRUSS_WHITE, _at(x, CHORD, 0.05), _at(x, CHORD, length - 0.05), chord)
	var tops: Array[float] = [0.05, inset, length / 2.0, length - inset, length - 0.05]
	for i in tops.size() - 1:
		var a := tops[i]
		var b := tops[i + 1]
		_bar("roof", c, TRUSS_WHITE, _at(x, _roof_over(a) - under, a), _at(x, _roof_over(b) - under, b), chord)
	# Its lacing: down from the top to the middle of each length of the bottom, and up again.
	var run := length - 2.0 * inset
	var n := maxi(1, roundi(run / 2.9))
	var step := run / n
	for i in n:
		var y := inset + step * i
		var foot := _at(x, CHORD, y + step / 2.0)
		for top: float in [y, y + step]:
			_bar("roof", c, TRUSS_WHITE, _at(x, _roof_over(top) - under, top), foot, Vector2(0.1, 0.12))
		_roof_box(c, TRUSS_WHITE, foot + Vector3(0, 0.08, 0), Vector3(0.03, 0.3, 0.5))
	for y: float in [inset, length - inset]:
		_bar("roof", c, TRUSS_WHITE, _at(x, SHOULDER.y - under, y), _at(x, CHORD, 0.4 if y < length / 2.0 else length - 0.4), Vector2(0.1, 0.12))


## The curtain rails hung under the trusses along the hall, the dividing net's across it, and the loudspeakers.
func _rails() -> void:
	var c := wall_c
	var silver := Color8(0xc6, 0xc8, 0xc8)
	for part: float in [0.2, 0.5, 0.8]:
		var y := length * part
		_bar("roof", c, silver, _at(0.1, CHORD - 0.34, y), _at(width - 0.1, CHORD - 0.34, y), Vector2(0.07, 0.1))
		for i in range(1, bays.size() - 1):
			_bar("roof", c, silver, _at(bays[i], CHORD - 0.3, y), _at(bays[i], CHORD, y), Vector2(0.04, 0.04))
	if not _big():
		return
	_bar("roof", c, silver, _at(_across(17.0), CHORD - 0.26, 0.2), _at(_across(17.0), CHORD - 0.26, length - 0.2), Vector2(0.06, 0.08))
	for spot: Vector2 in [Vector2(13.4, 9.9), Vector2(13.4, 14.4), Vector2(15.2, 9.9), Vector2(15.2, 14.4)]:
		_roof_box(c, BLACK, _at(_across(spot.x), CHORD - 0.52, _out(spot.y)), Vector3(0.55, 0.36, 0.42))
		_bar("roof", c, BLACK, _at(_across(spot.x), CHORD - 0.35, _out(spot.y)), _at(_across(spot.x), CHORD, _out(spot.y)), Vector2(0.05, 0.05))
	# A flue up through the decking.
	_roof_box(c, STAINLESS, _at(_across(8.6), DECK_TOP - 0.45, length / 2.0), Vector3(0.3, 0.8, 0.3))
	_roof_box(c, STAINLESS, _at(_across(8.6), DECK_TOP - 0.85, length / 2.0), Vector3(0.5, 0.05, 0.5))


## A white fitting with two bright strips, hung below the decking.
func _twin_lamp(x: float, y: float) -> void:
	var up := _roof_over(y)
	var t := wall_c * Transform3D(Basis(), _at(x, up - 0.6, y))
	lamps.append(t)
	_roof_box(t, WHITE, Vector3(0, 0.05, 0), Vector3(1.25, 0.08, 0.34))
	for z: float in [-0.09, 0.09]:
		_box("glow", t, Color(1.0, 0.99, 0.96, 0.85), Vector3(0, 0.0, z), Vector3(1.18, 0.03, 0.12), true)
	for s: float in [-0.5, 0.5]:
		_bar("roof", t, WHITE, Vector3(s, 0.08, 0), Vector3(s, 0.58, 0), Vector2(0.02, 0.02))


# --- What's on the walls -------------------------------------------------------

## The far wall: the clock, hoops, ball racks, heaters, whiteboards and the way out.
func _build_wall_a() -> void:
	var a := wall_a
	_big_hoop(a, _across(6.2), 1.0)
	_big_hoop(a, _across(27.0), -1.0)
	_small_hoop(a, _across(12.6))
	_small_hoop(a, _across(20.6))
	for x: float in [8.25, 24.05]:
		_ball_rack(a, _across(x))
	for x: float in [7.2, 15.1, 25.0]:
		_fan(a, _across(x))
	if width > 12.0:
		_scoreboard(a, _across(15.1))
	for spec in [[12.6, 1.55, 1.2, 0.9], [20.6, 1.52, 1.2, 0.95], [22.6, 1.52, 1.75, 1.15]]:
		if _room(a, _across(spec[0]), spec[2] + 0.1):
			_plain_board(a, _across(spec[0]), spec[1], Vector2(spec[2], spec[3]))
	_way_out(a, _across(30.3))


## The end on the drivers' right: rolled up mats, a goal folded flat, and the clear hoop swung back on its frame.
func _build_wall_b() -> void:
	var b := wall_b
	var at := func(y: float) -> float: return length - _out(y) # (y: from the drivers' wall)
	if not _big():
		return
	for spec in [[23.05, 17.25], [9.35, 0.85]]:
		var from: float = at.call(spec[0])
		var to: float = at.call(spec[1])
		_curtain(b, from, to, 0.98, 1.95, 0.16, MAT_BLUE, 0.8)
		_box("satin", b, MAT_BLUE.darkened(0.1), Vector3((from + to) / 2.0, 1.94, 0.1), Vector3(to - from, 0.05, 0.2))
		no_boards[b].append(Vector2(from, to))
		_taken[b].append(Vector2(from, to))
	_folded_goal(b, at.call(12.3), 3.85)
	_text(b, "5", WHITE, Vector3(at.call(12.3), 1.82, 0.006), 0.26)
	_swung_hoop(b, at.call(16.1))
	for y: float in [23.7, 0.5]:
		_box("satin", b, RED, Vector3(at.call(y), 0.36, 0.14), Vector3(0.3, 0.72, 0.24))
	# Benches along the foot of it.
	for y: float in [19.0, 15.6, 12.2]:
		_box("satin", b, PALE_OAK.darkened(0.15), Vector3(at.call(y), 0.32, 0.22), Vector3(2.7, 0.04, 0.26))
		for s: float in [-1.0, 1.0]:
			_box("satin", b, PALE_OAK.darkened(0.3), Vector3(float(at.call(y)) + s * 1.1, 0.15, 0.22), Vector3(0.05, 0.3, 0.24))


## Behind the drivers: hoops, the dividing net gathered up, a long whiteboard and the oak doors.
func _build_wall_c() -> void:
	var c := wall_c
	var at := func(x: float) -> float: return width - _across(x)
	_big_hoop(c, at.call(6.0), -1.0)
	_big_hoop(c, at.call(27.0), 1.0)
	_small_hoop(c, at.call(12.4))
	_small_hoop(c, at.call(20.6))
	for x: float in [1.9, 19.2]:
		_ball_rack(c, at.call(x))
	for x: float in [7.6, 17.95, 25.4]:
		_fan(c, at.call(x))
	if _room(c, at.call(1.25), 2.0, true):
		_slot_doors(c, at.call(1.25))
	if _room(c, at.call(3.95), 2.3):
		_plain_board(c, at.call(3.95), 1.48, Vector2(2.2, 1.12))
	_way_out(c, at.call(30.3))
	if _big():
		var net: float = at.call(17.0)
		_curtain(c, net - 0.4, net + 0.4, 1.75, CHORD - 0.3, 0.32, CREWE_NET, 0.8)
		_curtain(c, net - 0.2, net + 0.2, 1.0, 1.8, 0.3, CREWE_NET.darkened(0.2), 0.7)
		_curtain(c, net - 1.2, net - 0.5, 0.45, 1.85, 0.2, MAT_BLUE, 0.7)
		no_boards[c].append(Vector2(net - 1.3, net + 0.5))


## Under the balcony on the drivers' left: oak doors, a goal folded flat, and the clear hoop held out on long arms.
func _build_wall_d(_track, _track_length: float, _track_width: float) -> void:
	var d := wall_d
	if _room(d, _out(21.75), 2.0, true):
		_slot_doors(d, _out(21.75))
	if not _big():
		return
	_folded_goal(d, _out(17.7), 3.7)
	if gaps.d > 2.3:
		_held_out_hoop(d, _out(12.3), 2.1)


## A ring and its net, held out by its bracket: at is the middle of the ring.
func _ring(t: Transform3D, at: Vector3, bracket: float) -> void:
	const RIM := 0.228
	const SIDES := 18
	const STRANDS := 10
	const ROWS := 4
	_box("satin", t, RIM_ORANGE, at + Vector3(0, -0.01, -RIM - bracket / 2.0), Vector3(0.16, 0.06, bracket))
	for i in SIDES:
		var a := TAU * i / SIDES
		var b := TAU * (i + 1) / SIDES
		_bar("satin", t, RIM_ORANGE, at + Vector3(cos(a), 0, sin(a)) * RIM, at + Vector3(cos(b), 0, sin(b)) * RIM, Vector2(0.02, 0.02))
	var radii: Array[float] = [RIM, 0.19, 0.155, 0.135, 0.14]
	for k in ROWS:
		for i in STRANDS:
			for turn: float in [-0.5, 0.5]:
				var a := TAU * (i + 0.5 * (k % 2)) / STRANDS
				var b := a + turn * TAU / STRANDS
				_bar("matte", t, WHITE, at + Vector3(cos(a) * radii[k], -0.42 * k / ROWS, sin(a) * radii[k]),
					at + Vector3(cos(b) * radii[k + 1], -0.42 * (k + 1) / ROWS, sin(b) * radii[k + 1]), Vector2(0.008, 0.008))


## A white backboard with a black edge and target, its middle at u, standing z off the wall.
func _backboard(side: Transform3D, u: float, low: float, size: Vector2, z: float) -> void:
	var mid := low + size.y / 2.0
	_box("satin", side, BLACK, Vector3(u, mid, z - 0.012), Vector3(size.x + 0.05, size.y + 0.05, 0.02))
	_box("satin", side, WHITE, Vector3(u, mid, z), Vector3(size.x - 0.05, size.y - 0.05, 0.02))
	for s: float in [-1.0, 1.0]:
		_box("satin", side, BLACK, Vector3(u + s * 0.28, low + 0.37, z + 0.004), Vector3(0.05, 0.45, 0.02))
	for y: float in [0.17, 0.57]:
		_box("satin", side, BLACK, Vector3(u, low + y, z + 0.004), Vector3(0.61, 0.05, 0.02))
	_ring(side, Vector3(u, 3.05, z + 0.38), 0.15)


## The practice hoops, close to the wall.
func _small_hoop(side: Transform3D, u: float) -> void:
	if u < 0.8 or u > width - 0.8:
		return
	for s: float in [-1.0, 1.0]:
		_box("satin", side, WHITE, Vector3(u + s * 0.25, 3.3, 0.16), Vector3(0.05, 0.5, 0.32))
	_backboard(side, u, 2.88, Vector2(1.2, 0.9), 0.33)


## The match hoops, folded back beside their white frames. way: which side of the board (1: right) the frame's on.
func _big_hoop(side: Transform3D, u: float, way: float) -> void:
	const Z := 0.75
	if u < 3.2 or u > width - 3.2:
		return
	var near := u + way * 1.3
	var far := u + way * 2.7
	for x: float in [near, far]:
		_box("satin", side, WHITE, Vector3(x, 3.75, 0.05), Vector3(0.09, 1.6, 0.09))
		_bar("satin", side, WHITE, Vector3(x, 4.45, 0.08), Vector3(u + way * 0.4, 3.75, Z - 0.05), Vector2(0.06, 0.06))
	for y: float in [3.05, 3.15]:
		_bar("satin", side, WHITE, Vector3(far, y, 0.1), Vector3(u + way * 0.4, y, Z - 0.05), Vector2(0.06, 0.06))
	_backboard(side, u, 2.9, Vector2(1.8, 1.05), Z)


## A clear backboard in a white frame, its middle at u.
func _clear_board(side: Transform3D, u: float, z: float) -> void:
	const W := 1.8
	const LOW := 2.9
	const HIGH := 3.95
	var mid := (LOW + HIGH) / 2.0
	_box("clear", side, Color(0.85, 0.9, 0.95, 0.14), Vector3(u, mid, z), Vector3(W, HIGH - LOW, 0.01))
	for s: float in [-1.0, 1.0]:
		_box("satin", side, WHITE, Vector3(u + s * W / 2.0, mid, z), Vector3(0.05, HIGH - LOW, 0.05))
		_box("satin", side, WHITE, Vector3(u, mid + s * (HIGH - LOW) / 2.0, z), Vector3(W + 0.05, 0.05, 0.05))
		_box("satin", side, WHITE, Vector3(u + s * 0.28, LOW + 0.37, z), Vector3(0.05, 0.45, 0.02))
	for y: float in [0.17, 0.57]:
		_box("satin", side, WHITE, Vector3(u, LOW + y, z), Vector3(0.61, 0.05, 0.02))
	_ring(side, Vector3(u, 3.05, z + 0.38), 0.15)


## The end hoop swung back along the wall, on a tall frame that goes up to the roof.
func _swung_hoop(side: Transform3D, u: float) -> void:
	const Z := 0.45
	for x: float in [3.05, 4.35]:
		_box("satin", side, WHITE, Vector3(u + x, 4.6, 0.06), Vector3(0.08, 3.0, 0.08))
		_bar("satin", side, WHITE, Vector3(u + x, 6.0, 0.1), Vector3(u + (0.3 if x < 4.0 else 0.9), 3.9, Z), Vector2(0.06, 0.06))
	for y: float in [3.05, 3.2]:
		_bar("satin", side, WHITE, Vector3(u + 4.35, y, 0.1), Vector3(u + 0.8, y, Z), Vector2(0.06, 0.06))
	_clear_board(side, u, Z)


## The other end's, held out over the floor on braced arms from the front of the balcony.
func _held_out_hoop(side: Transform3D, u: float, z: float) -> void:
	for s: float in [-0.65, 0.65]:
		for y: float in [3.05, 3.7]:
			_bar("satin", side, WHITE, Vector3(u + s, y, 0.0), Vector3(u + s, y, z - 0.03), Vector2(0.07, 0.07))
		for k in 3:
			var from := z * k / 3.0
			var to := z * (k + 1) / 3.0
			_bar("satin", side, WHITE, Vector3(u + s, 3.05 if k % 2 == 0 else 3.7, from), Vector3(u + s, 3.7 if k % 2 == 0 else 3.05, to), Vector2(0.045, 0.045))
		_bar("satin", side, STAINLESS, Vector3(u + s, 3.95, z), Vector3(u + s, WALL_HEAD, 0.1), Vector2(0.012, 0.012))
	_bar("satin", side, WHITE, Vector3(u - 0.65, 3.7, z * 0.5), Vector3(u + 0.65, 3.7, z * 0.5), Vector2(0.06, 0.06))
	_clear_board(side, u, z)


## A five-a-side goal folded flat against the wall.
func _folded_goal(side: Transform3D, u: float, wide: float) -> void:
	const LOW := 0.86
	const HIGH := 2.1
	for s: float in [-1.0, 1.0]:
		var edge := u + s * wide / 2.0
		_box("satin", side, WHITE, Vector3(edge, (LOW + HIGH) / 2.0, 0.09), Vector3(0.07, HIGH - LOW, 0.07))
		_bar("satin", side, WHITE, Vector3(edge - s * 0.12, HIGH - 0.2, 0.09), Vector3(edge - s * 1.15, LOW + 0.05, 0.09), Vector2(0.05, 0.05))
		_box("satin", side, BLACK, Vector3(edge - s * 0.3, HIGH - 0.1, 0.05), Vector3(0.12, 0.06, 0.1))
	for y: float in [LOW, HIGH]:
		_box("satin", side, WHITE, Vector3(u, y, 0.09), Vector3(wide, 0.07, 0.07))


## A rack of eight coloured balls, high up in its own black box.
func _ball_rack(side: Transform3D, u: float) -> void:
	const LONG := 2.1
	const Y := 4.85
	if u < LONG / 2.0 or u > width - LONG / 2.0:
		return
	_box("satin", side, BLACK, Vector3(u, Y, 0.03), Vector3(LONG, 0.34, 0.06))
	for y: float in [-0.17, 0.17]:
		_box("satin", side, Color8(0x2c, 0x35, 0x2e), Vector3(u, Y + y, 0.18), Vector3(LONG, 0.03, 0.34))
	_box("satin", side, WHITE, Vector3(u, Y + 0.3, 0.1), Vector3(LONG, 0.04, 0.06))
	var colours: Array[Color] = [WHITE, Color8(0xe6, 0xc0, 0x28), Color8(0x24, 0x48, 0xb0), Color8(0x1c, 0x7a, 0x44), Color8(0xd8, 0xa8, 0x20), Color8(0xb0, 0x2a, 0x28), Color8(0x26, 0x3c, 0x9c), Color8(0xa8, 0x28, 0x28)]
	for i in colours.size():
		var x := u + (i - 3.5) * LONG / 8.0
		_add("satin", side * Transform3D(Basis.from_scale(Vector3.ONE * 0.1), Vector3(x, Y - 0.05, 0.2)), _shapes.ball, colours[i], false)
	for i in colours.size() + 1:
		_box("satin", side, BLACK, Vector3(u + (i - 4) * LONG / 8.0, Y, 0.18), Vector3(0.015, 0.33, 0.33))


## A round heater in a wire cage, up under the roof.
func _fan(side: Transform3D, u: float) -> void:
	const Y := 5.75
	if u < 0.6 or u > width - 0.6:
		return
	_disc(side, STAINLESS.darkened(0.15), Vector3(u, Y, 0.12), 0.23, 0.4, "metal")
	_disc(side, BLACK, Vector3(u, Y, 0.13), 0.19, 0.4)
	_box("satin", side, BLACK, Vector3(u, Y + 0.38, 0.2), Vector3(0.9, 0.05, 0.05))
	_box("satin", side, BLACK, Vector3(u, Y, 0.04), Vector3(0.06, 0.8, 0.06))
	for i in 7:
		_box("satin", side, DARK_RAIL, Vector3(u + (i - 3) * 0.13, Y, 0.62), Vector3(0.008, 0.72, 0.008))
		_box("satin", side, DARK_RAIL, Vector3(u, Y + (i - 3) * 0.12, 0.62), Vector3(0.78, 0.008, 0.008))
	for sx: float in [-0.39, 0.39]:
		for sy: float in [-0.36, 0.36]:
			_box("satin", side, DARK_RAIL, Vector3(u + sx, Y + sy, 0.31), Vector3(0.02, 0.02, 0.62))


## The black scoreboard, telling the time in red.
func _scoreboard(side: Transform3D, u: float) -> void:
	const Y := 4.65
	_box("satin", side, STAINLESS, Vector3(u, Y, 0.05), Vector3(1.66, 1.16, 0.1))
	_box("matte", side, BLACK, Vector3(u, Y, 0.056), Vector3(1.6, 1.1, 0.1))
	_text(side, "18:12", Color8(0xff, 0x30, 0x50), Vector3(u + 0.05, Y, 0.11), 0.26)
	for spec in [[-0.45, 0.35, "188"], [0.35, 0.35, "8-8"], [-0.45, -0.36, "8"], [0.45, -0.36, "8"]]:
		_text(side, spec[2], Color8(0x3a, 0x3c, 0x40), Vector3(u + float(spec[0]), Y + float(spec[1]), 0.109), 0.17)


func _plain_board(side: Transform3D, u: float, y: float, size: Vector2) -> void:
	_box("satin", side, STAINLESS, Vector3(u, y, 0.008), Vector3(size.x, size.y, 0.016))
	_box("satin", side, Color8(0xd9, 0xde, 0xe0), Vector3(u, y, 0.012), Vector3(size.x - 0.04, size.y - 0.04, 0.016))


## Grey steel fire doors in a white frame, with a lit sign over them and a dark strip above.
func _way_out(side: Transform3D, u: float) -> void:
	const W := 1.7
	if not _room(side, u, W + 0.2, true):
		return
	_frame_round(side, u, W + 0.1, WHITE, "satin", 2.1)
	_box("matte", side, BLACK, Vector3(u, 1.02, 0.01), Vector3(W, 2.04, 0.02))
	for s: float in [-1.0, 1.0]:
		var cu := u + s * W / 4.0
		_box("satin", side, GREY_DOOR, Vector3(cu, 1.02, 0.02), Vector3(W / 2.0 - 0.02, 2.02, 0.03))
		_box("metal", side, STAINLESS, Vector3(cu, 1.02, 0.09), Vector3(W / 2.0 - 0.16, 0.04, 0.03))
		_box("matte", side, GREEN, Vector3(cu, 1.2, 0.036), Vector3(0.3, 0.07, 0.005))
	_exit_box(side, u + 0.35, 2.36)
	_box("satin", side, DARK_JOINT, Vector3(u, 2.72, 0.02), Vector3(W + 0.6, 0.05, 0.04))


## The pale oak double doors, each with a long narrow window, under a dark lintel.
func _slot_doors(side: Transform3D, u: float) -> void:
	const W := 1.85
	const HIGH := 2.08
	_box("oak", side, PALE_OAK.darkened(0.25), Vector3(u, HIGH / 2.0, 0.012), Vector3(W + 0.08, HIGH + 0.04, 0.024))
	_box("satin", side, DARK_JOINT, Vector3(u, HIGH + 0.1, 0.04), Vector3(W + 0.4, 0.13, 0.08))
	for s: float in [-1.0, 1.0]:
		var cu := u + s * W / 4.0
		_box("oak", side, PALE_OAK, Vector3(cu, HIGH / 2.0 - 0.01, 0.022), Vector3(W / 2.0 - 0.015, HIGH - 0.03, 0.03))
		_box("satin", side, BLACK, Vector3(u + s * 0.3, 1.25, 0.026), Vector3(0.12, 1.1, 0.03))
		_box("metal", side, STAINLESS, Vector3(cu, 0.09, 0.026), Vector3(W / 2.0 - 0.03, 0.16, 0.03))
		_disc(side, STAINLESS, Vector3(u + s * 0.09, 1.1, 0.037), 0.04, 0.012, "metal")
		_disc(side, CLUB_BLUE, Vector3(u + s * 0.1, 1.5, 0.037), 0.035, 0.004)

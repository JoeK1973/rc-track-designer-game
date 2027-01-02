## The sports hall the Stoke Radio Control Model Car Club races in, worked out from the club's own
## photos and the sizes it gave (40 x 18 m, with a 25 x 16 m track): grey painted brick with black
## columns, tall pale sound panels down both long walls, black lattice trusses under pale
## decking, and a maple floor. The drivers stand along a long wall. The pits are at the end on
## their left, under the cricket nets, and the climbing wall's at the other. A track asks for it
## with `hall: "stoke"`.
##
## The trusses go from the drivers' wall to the far one. Places here are mostly given as x
## along from the drivers' left and y out from their wall (see _at), in the real hall's
## metres; other sizes stretch the shell, and leave out what no longer fits.
##
## Measured: the bays, and what's on the walls. Estimated: the roof's height, how deep the
## trusses are, and the ends of the long walls that no photo shows. The banners in the photos
## are left out.
extends "res://scripts/crewe_hall.gd"

## The real hall: from the drivers' wall to the far one, and across (m).
const STOKE_SIZE := Vector2(18.17, 40.0)
const STOKE_BAY := 5.714
const STOKE_END_BAY := 4.54
## Up the walls: the grey beam round the hall, the foot of the panels (the short ones' too),
## the top of the brickwork, and the decking.
const WALL_BEAM := Vector2(2.2, 2.46)
const PANEL_FOOT := 2.85
const PANEL_SHORT := 4.13
const BRICK_TOP := 8.15
const DECK := 10.4
const TRUSS_FOOT := 8.7
const LAMP_UP := 8.45
const DOORS_HIGH := 2.09

const STEEL_BLACK := Color8(0x1b, 0x1c, 0x1f)
const BEAM_GREY := Color8(0x8c, 0x97, 0x9c)
const SOUND_PANEL := Color8(0xe6, 0xe6, 0xe2)
const PANEL_EDGE := Color8(0x8b, 0x8a, 0x86)
const PALE_DECK := Color8(0xb6, 0xb9, 0xba)
const CLAD := Color8(0xa3, 0xa5, 0xa3)
const GRILLE := Color8(0x7d, 0x80, 0x7e)
const GLASS_DARK := Color8(0x22, 0x26, 0x2b)
const NIGHT_BLUE := Color8(0x14, 0x1d, 0x35)
const STOKE_NET := Color8(0x10, 0x5c, 0x46)
const NET_WHITE := Color8(0xf0, 0xec, 0xe0)
const HOOP_BLUE := Color8(0x24, 0x58, 0xb4)

## The sound panels: [from, to, whether it's a short one], along from the drivers' left.
const DRIVERS_PANELS := [[1.5, 3.5, false], [4.9, 6.1, false], [7.35, 9.35, false], [10.6, 11.95, true], [13.2, 15.1, false], [16.4, 17.7, false],
	[18.9, 20.9, false], [22.1, 23.5, false], [24.7, 26.7, false], [27.9, 29.2, true], [30.4, 32.4, false], [33.6, 34.9, false], [36.4, 38.4, false]]
const FAR_PANELS := [[1.6, 3.6, false], [5.1, 6.3, false], [7.6, 9.6, false], [10.8, 12.1, true], [13.3, 15.3, false], [16.5, 17.8, false],
	[19.0, 21.0, false], [22.3, 23.5, false], [24.8, 26.8, false], [28.0, 29.3, true], [30.6, 32.6, false], [33.8, 35.1, false], [36.3, 38.5, false]]


func ridge_for(_hall_width: float, _hall_length: float) -> float:
	return DECK


func _eaves() -> float:
	return DECK


func _roof_over(_deep: float) -> float:
	return DECK


func _across(x: float) -> float:
	return x * width / STOKE_SIZE.y


func _out(y: float) -> float:
	return y * length / STOKE_SIZE.x


func _big() -> bool:
	return width > STOKE_SIZE.y * 0.8 and length > STOKE_SIZE.x * 0.8


func _plan_bays() -> void:
	# (lamps shine down, not every way)
	_lamp_cut = Vector2(-0.1, 1.0)
	_light_rows = 40
	_gloom = Vector3(0.9, 4.0, 8.0)
	bays = []
	var n := maxi(1, roundi(width / STOKE_BAY))
	for i in n + 1:
		bays.append(width * i / n)
	for side in [wall_a, wall_b, wall_c, wall_d]:
		_taken[side] = []
		no_boards[side] = []
		_holes[side] = []


func _make_materials(noise: Texture2D) -> void:
	super(noise)
	var wall: ShaderMaterial = _materials.wall
	wall.set_shader_parameter("painted", 1.0)
	wall.set_shader_parameter("dado", 0.0)
	wall.set_shader_parameter("paint", Vector3(0.59, 0.625, 0.61))
	wall.set_shader_parameter("joints", 0.7)
	wall.set_shader_parameter("bounced", 0.42)
	wall.set_shader_parameter("lamps", 0.9)
	var roof: ShaderMaterial = _materials.roof
	roof.set_shader_parameter("level", 0.7)
	roof.set_shader_parameter("ribs", 0.45)
	roof.set_shader_parameter("rib_wide", 0.09)
	roof.set_shader_parameter("bounce", Vector3(0.42, 0.41, 0.39))


# --- The shell ---------------------------------------------------------------

## Brickwork from here to there along and up a wall, this much darker than the palest.
func _brick(side: Transform3D, u0: float, u1: float, low: float, high: float, darker: float) -> void:
	var id := float([wall_a, wall_b, wall_c, wall_d].find(side))
	_poly("wall", side, [Vector3(u0, low, 0), Vector3(u1, low, 0), Vector3(u1, high, 0), Vector3(u0, high, 0)], Vector3.BACK, Color(0, 0, darker, 1), false,
		[Vector2(u0, low), Vector2(u1, low), Vector2(u1, high), Vector2(u0, high)], Vector2(id, id))


## Where the columns are along a wall.
func _columns(side: Transform3D) -> Array:
	if side in [wall_a, wall_c]:
		return bays.slice(1, -1)
	var n := maxi(1, roundi(length / STOKE_END_BAY))
	return range(1, n).map(func(i: int) -> float: return length * i / n)


func _build_walls() -> void:
	for side in [wall_a, wall_b, wall_c, wall_d]:
		var end: bool = side in [wall_b, wall_d]
		var long := length if end else width
		_brick(side, 0.0, long, 0.0, WALL_BEAM.x, 0.0)
		_brick(side, 0.0, long, WALL_BEAM.x, BRICK_TOP, 0.12 if end else 0.38)
		if end:
			_brick(side, 0.0, long, BRICK_TOP, DECK, 0.12)
			_box("matte", side, STEEL_BLACK, Vector3(long / 2.0, BRICK_TOP + 0.35, 0.02), Vector3(long, 0.07, 0.04))
		else:
			_clerestory(side)
		for u: float in _columns(side):
			_box("matte", side, STEEL_BLACK, Vector3(u, (BRICK_TOP if not end else DECK) / 2.0, 0.006), Vector3(0.2, BRICK_TOP if not end else DECK, 0.02))
		_box("matte", side, BEAM_GREY, Vector3(long / 2.0, (WALL_BEAM.x + WALL_BEAM.y) / 2.0, 0.07), Vector3(long, WALL_BEAM.y - WALL_BEAM.x, 0.14))
	for spec in [[wall_a, FAR_PANELS], [wall_c, DRIVERS_PANELS]]:
		for p: Array in spec[1]:
			_panel(spec[0], _across(p[0]), _across(p[1]), PANEL_SHORT if p[2] else PANEL_FOOT)


## Above the brickwork of a long wall: pale boarding with a small dark window in each bay, and
## black struts leaning out from the columns' heads.
func _clerestory(side: Transform3D) -> void:
	var high := DECK - BRICK_TOP
	_poly("roof", side, [Vector3(0, BRICK_TOP, 0), Vector3(width, BRICK_TOP, 0), Vector3(width, DECK, 0), Vector3(0, DECK, 0)], Vector3.BACK, Color(CLAD, 0.0), true)
	_roof_box(side, BEAM_GREY.lightened(0.15), Vector3(width / 2.0, BRICK_TOP + 0.03, 0.06), Vector3(width, 0.1, 0.12))
	for i in bays.size() - 1:
		var from := bays[i] if side == wall_a else width - bays[i + 1]
		var wide := bays[i + 1] - bays[i]
		_roof_box(side, STEEL_BLACK, Vector3(from + wide * 0.5, BRICK_TOP + 0.95, 0.01), Vector3(1.05, 1.3, 0.03))
		_roof_box(side, NIGHT_BLUE, Vector3(from + wide * 0.5, BRICK_TOP + 0.95, 0.02), Vector3(0.93, 1.18, 0.03))
		for s: float in [0.0, 1.0]:
			_bar("roof", side, STEEL_BLACK, Vector3(from + wide * s, BRICK_TOP + 0.15, 0.12), Vector3(from + wide * (0.27 if s == 0.0 else 0.73), DECK - 0.15, 0.12), Vector2(0.12, 0.12))
	for x: float in bays:
		_roof_box(side, STEEL_BLACK, Vector3(clampf(x if side == wall_a else width - x, 0.12, width - 0.12), BRICK_TOP + high / 2.0, 0.1), Vector3(0.22, high, 0.2))


## A sound panel, in sheets with thin joins.
func _panel(side: Transform3D, x0: float, x1: float, foot: float) -> void:
	var u := (x0 + x1) / 2.0 if side == wall_a else width - (x0 + x1) / 2.0
	var wide := x1 - x0
	_box("matte", side, PANEL_EDGE, Vector3(u, (foot + BRICK_TOP) / 2.0 - 0.02, 0.045), Vector3(wide + 0.02, BRICK_TOP - foot - 0.02, 0.09))
	var y := foot
	while y < BRICK_TOP - 0.1:
		var top := minf(y + 1.35, BRICK_TOP - 0.03)
		_box("matte", side, SOUND_PANEL, Vector3(u, (y + top) / 2.0, 0.055), Vector3(wide, top - y - 0.012, 0.09))
		y = top


func _build_roof() -> void:
	var c := wall_c
	_poly("roof", c, [_at(0, DECK, 0), _at(width, DECK, 0), _at(width, DECK, length), _at(0, DECK, length)], Vector3.DOWN, Color(PALE_DECK, 1.0), true,
		[Vector2(0, 0), Vector2(0, width), Vector2(length, width), Vector2(length, 0)])
	for i in bays.size():
		_black_truss(clampf(bays[i], 0.3, width - 0.3))
	# Purlins along the hall, over the trusses.
	var rows := maxi(2, roundi(length / 2.27))
	for i in range(1, rows):
		_bar("roof", c, STEEL_BLACK, _at(0.1, DECK - 0.1, length * i / rows), _at(width - 0.1, DECK - 0.1, length * i / rows), Vector2(0.09, 0.18))
	_net_rails()
	# The lamps, in four rows along the hall, each on its conduit.
	var lines := maxi(1, roundi(length / STOKE_END_BAY))
	for k in lines:
		var y := length * (k + 0.5) / lines
		_bar("roof", c, STAINLESS, _at(0.4, LAMP_UP + 0.22, y), _at(width - 0.4, LAMP_UP + 0.22, y), Vector2(0.05, 0.05))
		for i in bays.size() - 1:
			_bay_lamp((bays[i] + bays[i + 1]) / 2.0, y)


## A black truss from the drivers' wall to the far one.
func _black_truss(x: float) -> void:
	var c := wall_c
	var top := DECK - 0.3
	for y: float in [TRUSS_FOOT, top]:
		_bar("roof", c, STEEL_BLACK, _at(x, y, 0.05), _at(x, y, length - 0.05), Vector2(0.2, 0.17))
	var n := maxi(2, roundi(length / 2.27))
	var step := length / n
	for i in n:
		var from := step * i
		var mid := from + step / 2.0
		_bar("roof", c, STEEL_BLACK, _at(x, top, from), _at(x, TRUSS_FOOT, mid), Vector2(0.1, 0.1))
		_bar("roof", c, STEEL_BLACK, _at(x, TRUSS_FOOT, mid), _at(x, top, from + step), Vector2(0.1, 0.1))
		_bar("roof", c, STEEL_BLACK, _at(x, TRUSS_FOOT, mid), _at(x, top, mid), Vector2(0.07, 0.07))
	for y: float in [0.1, length - 0.1]: # (down to the columns' heads)
		_bar("roof", c, STEEL_BLACK, _at(x, BRICK_TOP - 0.1, y), _at(x, TRUSS_FOOT, 1.1 if y < 1.0 else length - 1.1), Vector2(0.12, 0.12))


func _bay_lamp(x: float, y: float) -> void:
	var t := wall_c * Transform3D(Basis(), _at(x, LAMP_UP, y))
	lamps.append(t)
	_roof_box(t, WHITE, Vector3(0, 0.08, 0), Vector3(0.62, 0.12, 0.4))
	_box("glow", t, Color(1.0, 0.98, 0.93, 0.95), Vector3(0, 0.0, 0), Vector3(0.56, 0.04, 0.34), true)


## The white rails the nets run on, hung under the trusses.
func _net_rails() -> void:
	var c := wall_c
	const UP := 7.75
	var size := Vector2(0.07, 0.1)
	for y: float in [6.0, 12.1]:
		_bar("roof", c, WHITE, _at(_across(8.0), UP, _out(y)), _at(_across(37.0), UP, _out(y)), size)
		for x: float in bays:
			if x > _across(8.0) and x < _across(37.0):
				_bar("roof", c, WHITE, _at(x, UP, _out(y)), _at(x, TRUSS_FOOT, _out(y)), Vector2(0.03, 0.03))
	for x: float in [22.6, 28.5]:
		_bar("roof", c, WHITE, _at(_across(x), UP, 0.15), _at(_across(x), UP, length - 0.15), size)


# --- What's on the walls -------------------------------------------------------

## The far wall: two pairs of fire doors.
func _build_wall_a() -> void:
	for x: float in [8.0, 31.5]:
		_fire_doors(wall_a, _across(x), 1.72)


## The end on the drivers' right: the climbing wall, a goal, the hoop folded back on its rails,
## and black doors in the corner by the drivers.
func _build_wall_b() -> void:
	var b := wall_b
	if not _big():
		return
	_climbing_wall(b, 0.35, _out(4.42))
	_goal(b, _out(0.35), 2.9)
	_folded_hoop(b, _out(11.2), -1.0)
	for u: float in [5.7, 12.3]:
		_grilles(b, _out(u))
	_pipes(b, _out(6.6), length - 0.2)
	_black_doors(b, _out(15.9), 1.85, 0.0)
	_exit_box(b, _out(15.9), 2.33)


## Behind the drivers: glazed doors, single and double, a store's black ones, the pipes along
## the beam, and the green net gathered up beside the rostrum.
func _build_wall_c() -> void:
	var c := wall_c
	var at := func(x: float) -> float: return width - _across(x)
	for spec in [[2.6, 2.6, 3], [8.3, 1.0, 1], [14.0, 1.1, 1], [19.6, 1.15, 1], [25.65, 1.95, 2]]:
		_glass_doors(c, at.call(spec[0]), spec[1], spec[2])
	_black_doors(c, at.call(31.4), 2.0, 0.0)
	if not _big():
		return
	for x: float in [27.8, 29.35]:
		_grilles(c, at.call(x))
	_pipes(c, 0.3, width - 0.3)
	var net: float = at.call(22.4)
	_curtain(c, net - 0.3, net + 0.3, 2.5, 7.7, 0.3, STOKE_NET, 0.85)
	_curtain(c, net - 0.36, net + 0.36, 1.05, 2.5, 0.28, STOKE_NET.darkened(0.15), 0.8)


## The pit end: two pairs of black doors, the other hoop, and the white cricket nets looped
## up over a long blue mat.
func _build_wall_d(_track, _track_length: float, _track_width: float) -> void:
	var d := wall_d
	_black_doors(d, _out(3.5), 1.4, 0.11)
	_black_doors(d, _out(6.3), 1.62, 0.0)
	if not _big():
		return
	_folded_hoop(d, _out(7.2), 1.0)
	_grilles(d, _out(9.75))
	var from := _out(9.9)
	var to := length - 0.25
	_curtain(d, from, to, 0.85, 1.75, 0.32, MAT_BLUE.darkened(0.1), 0.8)
	_box("satin", d, STAINLESS, Vector3((from + to) / 2.0, 1.78, 0.32), Vector3(to - from, 0.03, 0.03))
	no_boards[d].append(Vector2(from, to))
	_cricket_nets(d, from, to)


## Netting hung in loops from a rail high up, gathered at each hanger and falling to the mat.
func _cricket_nets(side: Transform3D, from: float, to: float) -> void:
	const HIGH := 6.7
	const DROP := 0.95
	const OUT := 0.55
	_bar("satin", side, WHITE, Vector3(from, HIGH + 0.12, OUT), Vector3(to, HIGH + 0.12, OUT), Vector2(0.06, 0.08))
	var loops := maxi(1, roundi((to - from) / 2.7))
	var wide := (to - from) / loops
	for i in loops + 1:
		var u := from + wide * i
		_curtain(side, maxf(u - 0.22, from - 0.05), minf(u + 0.22, to), 1.8, HIGH, OUT, NET_WHITE, 0.92)
	for i in loops:
		var a := from + wide * i
		for k in 12:
			var ends: Array = [k, k + 1].map(func(n: int) -> Vector2:
				var s := n / 12.0
				return Vector2(a + wide * s, HIGH - DROP * 4.0 * s * (1.0 - s)))
			_bar("matte", side, NET_WHITE, Vector3(ends[0].x, ends[0].y - 0.06, OUT), Vector3(ends[1].x, ends[1].y - 0.06, OUT), Vector2(0.12, 0.4))
			# The thin net below: you can see the wall through it.
			_poly("clear", side, [Vector3(ends[0].x, 1.8, OUT - 0.05), Vector3(ends[1].x, 1.8, OUT - 0.05), Vector3(ends[1].x, ends[1].y, OUT - 0.05), Vector3(ends[0].x, ends[0].y, OUT - 0.05)],
				Vector3.BACK, Color(NET_WHITE, 0.42), false)


## White pipes along the wall, just over the beam.
func _pipes(side: Transform3D, from: float, to: float) -> void:
	for y: float in [2.58, 2.74]:
		_bar("satin", side, WHITE, Vector3(from, y, 0.12), Vector3(to, y, 0.12), Vector2(0.075, 0.075))
	var n := maxi(1, roundi((to - from) / 3.0))
	for i in n + 1:
		_box("satin", side, STAINLESS, Vector3(lerpf(from + 0.1, to - 0.1, float(i) / n), 2.65, 0.08), Vector3(0.06, 0.32, 0.12))


## A pair of grilles, one near the floor and one under the beam.
func _grilles(side: Transform3D, u: float) -> void:
	for y: float in [0.34, 1.96]:
		_box("matte", side, GRILLE, Vector3(u, y, 0.012), Vector3(1.05, 0.22, 0.024))
		for i in 4:
			_box("matte", side, GRILLE.darkened(0.35), Vector3(u, y - 0.075 + i * 0.05, 0.022), Vector3(0.99, 0.014, 0.01))


## Dark grey fire doors with push bars, and a lit sign over them.
func _fire_doors(side: Transform3D, u: float, wide: float) -> void:
	if not _room(side, u, wide + 0.2, true):
		return
	_frame_round(side, u, wide + 0.1, STEEL_BLACK, "satin", DOORS_HIGH + 0.05)
	for s: float in [-1.0, 1.0]:
		var cu := u + s * wide / 4.0
		_box("satin", side, GREY_DOOR, Vector3(cu, DOORS_HIGH / 2.0, 0.02), Vector3(wide / 2.0 - 0.02, DOORS_HIGH - 0.03, 0.03))
		_box("metal", side, STAINLESS, Vector3(cu, 1.03, 0.09), Vector3(wide / 2.0 - 0.14, 0.05, 0.04))
		_box("matte", side, GREEN, Vector3(cu, 1.22, 0.036), Vector3(0.34, 0.07, 0.005))
	_exit_box(side, u, 2.62)


## Black double doors with steel kick plates. slots: how wide each leaf's window is (0: none).
func _black_doors(side: Transform3D, u: float, wide: float, slots: float) -> void:
	if not _room(side, u, wide + 0.15, true):
		return
	_frame_round(side, u, wide + 0.1, BLACK, "satin", DOORS_HIGH + 0.05)
	for s: float in [-1.0, 1.0]:
		var cu := u + s * wide / 4.0
		_box("satin", side, STEEL_BLACK, Vector3(cu, DOORS_HIGH / 2.0, 0.02), Vector3(wide / 2.0 - 0.012, DOORS_HIGH - 0.03, 0.03))
		_box("metal", side, STAINLESS, Vector3(cu, 0.1, 0.034), Vector3(wide / 2.0 - 0.03, 0.18, 0.01))
		_disc(side, STAINLESS, Vector3(u + s * 0.1, 1.05, 0.036), 0.035, 0.012, "metal")
		if slots > 0.0:
			_box("satin", side, Color8(0x8d, 0x8a, 0x82), Vector3(cu, 1.15, 0.032), Vector3(slots, 1.45, 0.01))


## Glazed doors in a black frame, in this many panes: the lit passage shows through the middle one.
func _glass_doors(side: Transform3D, u: float, wide: float, panes: int) -> void:
	if not _room(side, u, wide + 0.1, true):
		return
	_frame_round(side, u, wide, BLACK, "satin", DOORS_HIGH + 0.03)
	var each := (wide - 0.1) / panes
	for i in panes:
		var cu := u - wide / 2.0 + 0.05 + each * (i + 0.5)
		var lit := panes < 3 and (i == 0 or panes == 1)
		_box("satin", side, Color8(0x9a, 0x9b, 0x96) if lit else GLASS_DARK, Vector3(cu, DOORS_HIGH / 2.0, 0.012), Vector3(each, DOORS_HIGH, 0.02))
		for s: float in [-1.0, 1.0]:
			_box("satin", side, BLACK, Vector3(cu + s * (each / 2.0 - 0.03), DOORS_HIGH / 2.0, 0.02), Vector3(0.06, DOORS_HIGH, 0.035))
		_box("satin", side, BLACK, Vector3(cu, 0.06, 0.02), Vector3(each, 0.12, 0.035))
	_box("metal", side, STAINLESS, Vector3(u - 0.02 if panes > 1 else u + wide / 2.0 - 0.16, 1.05, 0.07), Vector3(0.03, 0.4, 0.03))


## The climbing wall: ledges and holds on the bricks of the corner bay, over a dark line.
func _climbing_wall(side: Transform3D, from: float, to: float) -> void:
	for y: float in [2.86, 6.2]:
		_box("matte", side, STEEL_BLACK, Vector3((from + to) / 2.0, y, 0.004), Vector3(to - from, 0.025, 0.008))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 95:
		var at := Vector2(rng.randf_range(from + 0.25, to - 0.2), rng.randf_range(3.0, 7.9))
		var wide := rng.randf_range(0.1, 0.24)
		_box("matte", side, Color8(0x55, 0x58, 0x58) if i % 3 else Color8(0x33, 0x35, 0x37), Vector3(at.x, at.y, 0.03), Vector3(wide, rng.randf_range(0.04, 0.09), 0.06))
	for spec in [[0.42, 3.4, 0.65], [0.66, 3.5, 0.6], [0.76, 3.5, 1.3], [0.93, 3.5, 1.35]]: # (cracks to climb)
		_box("matte", side, STEEL_BLACK, Vector3(lerpf(from, to, spec[0]), spec[1] + spec[2] / 2.0, 0.012), Vector3(0.07, spec[2], 0.024))


## A five-a-side goal standing against the wall, with its net.
func _goal(side: Transform3D, from: float, wide: float) -> void:
	const HIGH := 2.0
	const DEEP := 0.9
	no_boards[side].append(Vector2(from - 0.1, from + wide + 0.1))
	if gaps.b < DEEP + 0.15:
		return
	keep_clear[side].append(Vector2(from - 0.1, from + wide + 0.1))
	var size := Vector2(0.08, 0.08)
	for u: float in [from, from + wide]:
		_bar("satin", side, WHITE, Vector3(u, 0, DEEP), Vector3(u, HIGH, DEEP), size)
		_bar("satin", side, WHITE, Vector3(u, 0.04, DEEP), Vector3(u, 0.04, 0.08), Vector2(0.05, 0.05))
		_bar("satin", side, WHITE, Vector3(u, HIGH, DEEP), Vector3(u, 0.04, 0.08), Vector2(0.04, 0.04))
	_bar("satin", side, WHITE, Vector3(from, HIGH, DEEP), Vector3(from + wide, HIGH, DEEP), size)
	_bar("satin", side, WHITE, Vector3(from, 0.04, 0.08), Vector3(from + wide, 0.04, 0.08), Vector2(0.05, 0.05))
	var strands := roundi(wide / 0.16)
	for i in range(1, strands):
		var u := from + wide * i / strands
		_bar("matte", side, NET_WHITE, Vector3(u, HIGH, DEEP), Vector3(u, 0.05, 0.08), Vector2(0.008, 0.008))
	for i in range(1, 12):
		var p := i / 12.0
		_bar("matte", side, NET_WHITE, Vector3(from, HIGH * p, lerpf(0.08, DEEP, p)), Vector3(from + wide, HIGH * p, lerpf(0.08, DEEP, p)), Vector2(0.008, 0.008))


## The match hoop, swung back flat on its white rails. way: which side of the board (1: right) the frame's on.
func _folded_hoop(side: Transform3D, u: float, way: float) -> void:
	const Z := 0.5
	var low := 3.2
	var high := 5.6
	var from := u - way * 1.8
	var to := u + way * 6.2
	for y: float in [low, high]:
		_bar("satin", side, WHITE, Vector3(clampf(from, 0.2, length - 0.2), y, 0.08), Vector3(clampf(to, 0.2, length - 0.2), y, 0.08), Vector2(0.1, 0.12))
	for s: float in [2.7, 3.9]:
		var x := u + way * s
		_box("satin", side, WHITE, Vector3(x, (low + high) / 2.0, 0.17), Vector3(0.08, high - low, 0.08))
		_bar("satin", side, WHITE, Vector3(x, high - 0.05, 0.2), Vector3(u + way * (0.2 if s < 3.0 else 0.8), 3.75, Z - 0.04), Vector2(0.06, 0.06))
		_bar("satin", side, WHITE, Vector3(x, 3.85, 0.2), Vector3(u + way * 0.6, 3.75, Z - 0.04), Vector2(0.05, 0.05))
	_clear_board(side, u, Z)
	for s: float in [-1.0, 1.0]: # (its blue pads)
		_box("satin", side, HOOP_BLUE, Vector3(u + s * 0.9, 3.05, Z + 0.01), Vector3(0.09, 0.36, 0.08))
	_box("satin", side, HOOP_BLUE, Vector3(u, 2.89, Z + 0.01), Vector3(1.88, 0.09, 0.08))

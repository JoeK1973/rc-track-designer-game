## The hall the St Austell RC Car Club races in, worked out from the club's own photos and the
## sizes it gave (16.6 m square, with a 16 x 12 m track): painted blocks, grey below and cream
## above, under white cloths hung in strips from the ridge to the side walls. The drivers stand
## on a stage's decks in front of a white screen with crimson curtains. The pits are along the
## wall facing them, by the wooden folding doors. A track asks for it with `hall: "staustell"`.
##
## The ridge goes out from the middle of the drivers' wall. Places along a wall are from its left
## as you face it, in the real hall's metres; other sizes stretch the shell, and leave out what
## no longer fits.
##
## Measured from the photos: what's on the walls, and the cloths. Estimated: the ridge's height
## and the steel (the cloths hide most of it), and where things are on the drivers' right, which is
## only seen at an angle. The pictures on the walls are plain colours, not the real ones.
extends "res://scripts/stoke_hall.gd"

## The real hall: from the drivers' wall to the far one, and across (m).
const ST_AUSTELL_SIZE := Vector2(16.6, 16.6)
const SIDE_TOP := 5.9
const RIDGE_TOP := 7.6
## Where the grey paint stops and the cream starts.
const GREY_TOP := 2.9
## The cloths: how high they're tied at the side walls and under the ridge, how far they
## hang below a straight line between the two, how wide each is, and the gap to the next.
const CLOTH_SIDE := 5.65
const CLOTH_RIDGE := 6.8
const CLOTH_SAG := 1.35
const CLOTH_WIDE := 1.58
const CLOTH_GAP := 0.26
const LAMP_LONG := 1.5
## Where the lamps are across each half, from the side wall (0) to the ridge (1).
const LAMP_ACROSS := [0.36, 0.75]
## The screen behind the drivers, and its curtains: along, and up.
const SCREEN := Rect2(5.95, 0.75, 4.75, 3.2)
const SWAGS := [Vector2(4.5, 5.95), Vector2(10.5, 11.85)]

const WHITE_CLOTH := Color8(0xf4, 0xf0, 0xe8)
const PLY := Color8(0xe2, 0xb6, 0x7c)
const RED_STEEL := Color8(0xb4, 0x62, 0x4c)
const CURTAIN_BLACK := Color8(0x24, 0x24, 0x28)
const CRIMSON := Color8(0x8c, 0x12, 0x3c)
const SCREEN_WHITE := Color8(0xe4, 0xe3, 0xde)
const DOOR_PALE := Color8(0xa9, 0xab, 0xab)
const TRIM_GREY := Color8(0x9a, 0x9a, 0x9a)
const FOLDING_WOOD := Color8(0x9c, 0x58, 0x28)
const WINDOW_WOOD := Color8(0xa0, 0x62, 0x30)
const BLACK_BLIND := Color8(0x2b, 0x2b, 0x2d)
const FROSTED := Color8(0xa2, 0xa4, 0xa3)
const DARK_GLASS := Color8(0x4a, 0x52, 0x58)
const FOAM := Color8(0x3c, 0x3a, 0x36)
const BOARD_BLUE := Color8(0x26, 0x50, 0x9c)
const DAYLIGHT := Color(0.88, 0.94, 1.0, 0.16)


func ridge_for(_hall_width: float, _hall_length: float) -> float:
	return RIDGE_TOP


func _eaves() -> float:
	return SIDE_TOP


func _across(x: float) -> float:
	return x * width / ST_AUSTELL_SIZE.y


func _out(y: float) -> float:
	return y * length / ST_AUSTELL_SIZE.x


func _big() -> bool:
	return width > ST_AUSTELL_SIZE.y * 0.8 and length > ST_AUSTELL_SIZE.x * 0.8


func _plan_bays() -> void:
	# (the cloths spread the light about)
	_lamp_cut = Vector2(-0.3, 0.9)
	_light_rows = 40
	_gloom = Vector3(0.95, 3.0, 6.0)
	# The cloths, out from the drivers' wall.
	bays = []
	var n := maxi(1, roundi(length / (CLOTH_WIDE + CLOTH_GAP)))
	for i in n + 1:
		bays.append(length * i / n)
	for side in [wall_a, wall_b, wall_c, wall_d]:
		_taken[side] = []
		no_boards[side] = []
		_holes[side] = []


func _make_materials(noise: Texture2D) -> void:
	super(noise)
	var wall: ShaderMaterial = _materials.wall
	wall.set_shader_parameter("block", Vector2(0.45, 0.225))
	wall.set_shader_parameter("paint", Vector3(0.62, 0.61, 0.595))
	wall.set_shader_parameter("upper_from", GREY_TOP)
	wall.set_shader_parameter("upper_paint", Vector3(0.84, 0.79, 0.64))
	wall.set_shader_parameter("joints", 1.0)
	wall.set_shader_parameter("bounced", 0.62)
	wall.set_shader_parameter("lamps", 0.95)
	var roof: ShaderMaterial = _materials.roof
	roof.set_shader_parameter("level", 1.0)
	roof.set_shader_parameter("ribs", 0.12)
	roof.set_shader_parameter("rib_wide", 0.02)
	roof.set_shader_parameter("bounce", Vector3(0.72, 0.70, 0.66))


# --- The shell ---------------------------------------------------------------

func _build_walls() -> void:
	for side in [wall_a, wall_b, wall_c, wall_d]:
		var gable: bool = side in [wall_a, wall_c]
		var long := width if gable else length
		_brick(side, 0.0, long, 0.0, SIDE_TOP, 0.0)
		if gable:
			var id := 0.0 if side == wall_a else 2.0
			_wall_piece(side, [Vector2(0, SIDE_TOP), Vector2(long, SIDE_TOP), Vector2(long / 2.0, RIDGE_TOP)], id)
		_box("matte", side, TRIM_GREY, Vector3(long / 2.0, GREY_TOP + 0.03, 0.03), Vector3(long, 0.07, 0.06))
		_box("matte", side, TRIM_GREY.darkened(0.25), Vector3(long / 2.0, GREY_TOP - 0.09, 0.025), Vector3(long, 0.03, 0.03)) # (a cable along it)
		_bead(side, 0.0, long, [])


## Halfway across, from a side wall (0) to the ridge (1), at this height; s: 1 on the drivers' left, -1 on their right.
func _over(part: float, up: float, y: float, s: float) -> Vector3:
	var x := part * width / 2.0
	return _at(x if s > 0.0 else width - x, up, y)


func _build_roof() -> void:
	var c := wall_c
	for s: float in [1.0, -1.0]:
		var down := Vector3((RIDGE_TOP - SIDE_TOP) * -s, -width / 2.0, 0).normalized()
		_poly("roof", c, [_over(0, SIDE_TOP, 0, s), _over(0, SIDE_TOP, length, s), _over(1, RIDGE_TOP, length, s), _over(1, RIDGE_TOP, 0, s)],
			down, Color(PLY.darkened(0.15), 1.0), true,
			[Vector2(0, 0), Vector2(length, 0), Vector2(length, width / 2.0), Vector2(0, width / 2.0)])
		for i in range(1, bays.size() - 1): # the red steel, seen between the cloths
			_red_truss(bays[i], s)
		for i in bays.size() - 1:
			_cloth(bays[i], bays[i + 1], s)
	# The lamps, in rows out from the drivers' wall, showing through the cloths.
	var rows := maxi(1, roundi(length / 4.1))
	for k in rows:
		for s: float in [1.0, -1.0]:
			for part: float in LAMP_ACROSS:
				_strip_lamp(part, length * (k + 0.5) / rows, s)


func _red_truss(y: float, s: float) -> void:
	var c := wall_c
	const DEEP := 0.45
	for under: float in [0.08, DEEP]:
		_bar("roof", c, RED_STEEL, _over(0.02, SIDE_TOP - under, y, s), _over(1.0, RIDGE_TOP - under, y, s), Vector2(0.07, 0.07))
	var n := maxi(4, roundi(width / 1.3))
	for i in n:
		var from := float(i) / n
		var to := float(i + 1) / n
		var high := i % 2 == 0
		_bar("roof", c, RED_STEEL, _over(maxf(0.02, from), lerpf(SIDE_TOP, RIDGE_TOP, from) - (0.08 if high else DEEP), y, s),
			_over(to, lerpf(SIDE_TOP, RIDGE_TOP, to) - (DEEP if high else 0.08), y, s), Vector2(0.03, 0.03))


## How high the middle of a cloth hangs, from the side wall (0) to the ridge (1).
func _cloth_up(part: float) -> float:
	return lerpf(CLOTH_SIDE, CLOTH_RIDGE, part) - CLOTH_SAG * 4.0 * part * (1.0 - part)


## One white cloth from the ridge down to a side wall, in soft folds along its length.
func _cloth(y0: float, y1: float, s: float) -> void:
	const ALONG := 16
	const FOLDS := 5
	const STEPS := 6
	var b := _batch("roof", true)
	var first: int = b.verts.size()
	var across := FOLDS * STEPS
	var mid := (y0 + y1) / 2.0
	var half := (y1 - y0 - CLOTH_GAP) / 2.0
	for i in ALONG + 1:
		var part := float(i) / ALONG
		var from := maxf(0.0, part - 0.02)
		var to := minf(1.0, part + 0.02)
		var slope := (_cloth_up(to) - _cloth_up(from)) / ((to - from) * width / 2.0)
		for j in across + 1:
			var t := float(j) / across * 2.0 - 1.0
			var turn := PI * FOLDS * (t + 1.0) + 1.3 * sin(mid * 2.1 + t * 2.0)
			var wide := half * (1.0 - 0.1 * sin(PI * part)) # (drawn in a little where it hangs lowest)
			var up := _cloth_up(part) + 0.015 * cos(turn) + 0.1 * t * t * sin(PI * part)
			b.verts.append(wall_c * _over(part, up, mid + wide * t, s))
			b.normals.append((wall_c.basis * Vector3(-slope * s, -1.0, 0.14 * sin(turn))).normalized())
			var shade := 0.965 + 0.035 * sin(turn + 0.6)
			b.colours.append(Color(WHITE_CLOTH.r * shade, WHITE_CLOTH.g * shade, WHITE_CLOTH.b * shade, 0.0))
			b.uvs.append(Vector2.ZERO)
			b.uv2s.append(Vector2.ZERO)
	for i in ALONG:
		for j in across:
			var p: int = first + i * (across + 1) + j
			var q: int = p + across + 1
			for v: int in ([p, q, p + 1, q, q + 1, p + 1] if s > 0.0 else [p, p + 1, q, q, p + 1, q + 1]):
				b.indices.append(v)


func _strip_lamp(part: float, y: float, s: float) -> void:
	var t := wall_c * Transform3D(Basis(), _over(part, _cloth_up(part) - 0.05, y, s))
	lamps.append(t)
	_box("glow", t, Color(1.0, 0.99, 0.96, 0.55), Vector3.ZERO, Vector3(0.1, 0.02, LAMP_LONG), true)


# --- What's on the walls -------------------------------------------------------

## Opposite the drivers: wooden folding doors with a room open beside them under a grey boxed
## beam, small high windows, foam squares, black curtains, and the noticeboard.
func _build_wall_a() -> void:
	var a := wall_a
	var at := _across
	_folding_doors(a, at.call(5.4), at.call(9.95))
	_open_door(a, at.call(10.55), 1.1, 2.35, Color(1.0, 0.97, 0.9, 0.09))
	_box("matte", a, TRIM_GREY.lightened(0.1), Vector3(at.call(8.3), 3.45, 0.05), Vector3(at.call(6.6), 1.0, 0.1))
	for x: float in [2.3, 4.3, 6.4, 8.25, 10.1, 11.85, 13.7]:
		var middle: bool = absf(x - 8.25) < 2.5
		_paned(a, at.call(x) - 0.4, at.call(x) + 0.4, 4.15, 5.2 if middle else 4.95, 1, FRAME, DARK_GLASS)
	if not _big():
		return
	for x: float in [1.2, 2.6, 3.95, 13.9]:
		_foam_square(a, at.call(x), 3.5, 0.0)
	for x: float in [12.5, 15.0]:
		_foam_square(a, at.call(x), 3.55, PI / 4.0)
	for spec in [[2.95, 3.95], [4.05, 5.15], [11.3, 12.7], [15.85, 16.45]]:
		_curtain(a, at.call(spec[0]), at.call(spec[1]), 0.65, 2.75, 0.1, CURTAIN_BLACK, 0.8)
	_curtain(a, at.call(12.85), at.call(14.6), 0.65, 2.75, 0.1, CURTAIN_BLACK, 0.8)
	_small_hoop(a, at.call(14.95))
	_box("matte", a, BOARD_BLUE, Vector3(at.call(1.25), 1.7, 0.015), Vector3(1.45, 1.6, 0.03))
	for i in 20: # (notices)
		var spot := Vector2(fposmod(i * 0.37, 1.25) - 0.62, fposmod(i * 0.53, 1.35) - 0.67)
		_box("matte", a, [WHITE, PLASTIC, Color8(0xd8, 0xe4, 0xee), Color8(0xee, 0xe0, 0xa8)][i % 4],
			Vector3(at.call(1.25) + spot.x, 1.7 + spot.y, 0.033), Vector3(0.17, 0.23, 0.004))


## The drivers' right: blinds all along the top, and black curtains between grey doors.
func _build_wall_b() -> void:
	var b := wall_b
	var at := _out
	var n := maxi(2, roundi(length / 2.07))
	for i in n:
		var from := length * i / n + 0.14
		var to := length * (i + 1) / n - 0.14
		_paned(b, from, to, 4.75, 5.72, 5, FRAME, BLACK_BLIND)
		if i in [1, 2]: # (the blind's not all the way down)
			_box("glow", b, DAYLIGHT, Vector3((from + to) / 2.0, 4.86, 0.045), Vector3(to - from - 0.12, 0.12, 0.004))
	_box("matte", b, WINDOW_WOOD.darkened(0.3), Vector3(length / 2.0, 4.7, 0.05), Vector3(length, 0.05, 0.1))
	_grey_doors(b, at.call(1.45), 0.95)
	_grey_doors(b, at.call(6.85), 1.2)
	_grey_doors(b, at.call(14.75), 1.5)
	if not _big():
		return
	for spec in [[2.45, 4.15], [4.5, 6.05], [7.55, 8.5], [9.0, 11.5], [12.05, 13.75], [15.65, 16.4]]:
		_curtain(b, at.call(spec[0]), at.call(spec[1]), 0.6, 2.72, 0.1, CURTAIN_BLACK, 0.8)
	for spec in [[4.33, Color8(0xc8, 0x3c, 0x68)], [8.75, Color8(0xe0, 0xa8, 0x48)], [11.78, Color8(0x48, 0x8c, 0xc8)]]:
		_picture(b, at.call(spec[0]), 0.7, spec[1])


## Behind the drivers: the screen and its curtains, the way out, and grey doors.
func _build_wall_c() -> void:
	var c := wall_c
	var at := _across
	var mid: float = at.call(SCREEN.get_center().x)
	_box("matte", c, SCREEN_WHITE, Vector3(mid, SCREEN.get_center().y, 0.045), Vector3(at.call(SCREEN.size.x), SCREEN.size.y, 0.09))
	_box("matte", c, WINDOW_WOOD.darkened(0.35), Vector3(mid, SCREEN.end.y + 0.06, 0.12), Vector3(at.call(7.5), 0.1, 0.06))
	for i in SWAGS.size():
		_swag(c, at.call(SWAGS[i].x), at.call(SWAGS[i].y), 0.55 if i == 0 else 0.4)
	_open_door(c, at.call(1.4), 1.0, 2.05, DAYLIGHT)
	_exit_box(c, at.call(1.4), 2.42)
	_grey_doors(c, at.call(3.95), 1.25)
	_grey_doors(c, at.call(15.65), 0.95)
	if not _big():
		return
	for spec in [[1.95, 2.6], [13.9, 14.8], [0.15, 0.45]]:
		_curtain(c, at.call(spec[0]), at.call(spec[1]), 0.5, 2.75, 0.1, CURTAIN_BLACK, 0.8)
	_picture(c, at.call(13.2), 1.1, Color8(0xe2, 0xe0, 0xda))


## The drivers' left: three windows high up over three frosted ones, then curtains and a door.
func _build_wall_d(_track, _track_length: float, _track_width: float) -> void:
	var d := wall_d
	var at := _out
	for spec in [[0.15, 3.1], [3.75, 6.35], [6.95, 9.45]]:
		var u0: float = at.call(spec[0])
		var u1: float = at.call(spec[1])
		_paned(d, u0, u1, 4.6, 5.55, 5, FRAME, BLACK_BLIND)
		_box("glow", d, DAYLIGHT, Vector3((u0 + u1) / 2.0, 5.0, 0.036), Vector3(u1 - u0 - 0.16, 0.68, 0.004))
		for i in range(1, 5):
			_box("satin", d, FRAME, Vector3(lerpf(u0, u1, i / 5.0), 5.0, 0.045), Vector3(0.05, 0.9, 0.02))
		_paned(d, u0, u1, 2.15, 3.85, 3, TRIM_GREY, FROSTED)
		no_boards[d].append(Vector2(u0, u1))
	_paned(d, at.call(14.5), length - 0.15, 3.5, 4.35, 3, WINDOW_WOOD, DARK_GLASS)
	_open_door(d, at.call(15.35), 1.0, 2.05, Color(1.0, 0.95, 0.85, 0.07))
	_exit_box(d, at.call(15.35), 2.42)
	if not _big():
		return
	for spec in [[9.6, 12.1], [12.75, 14.1]]:
		_curtain(d, at.call(spec[0]), at.call(spec[1]), 0.7, 2.75, 0.1, CURTAIN_BLACK, 0.8)
	for x: float in [3.3, 5.05]: # (tied up in knots)
		_curtain(d, at.call(x) - 0.14, at.call(x) + 0.14, 1.15, 2.1, 0.1, CURTAIN_BLACK, 0.8)
		_ball(d, Vector3(at.call(x), 1.1, 0.12), 0.13, CURTAIN_BLACK)


## A window in so many panes: its glass (or the blind down behind it) in a frame.
func _paned(side: Transform3D, u0: float, u1: float, low: float, high: float, panes: int, frame: Color, glass: Color) -> void:
	var mid := Vector2((u0 + u1) / 2.0, (low + high) / 2.0)
	_box("satin", side, frame, Vector3(mid.x, mid.y, 0.01), Vector3(u1 - u0, high - low, 0.02))
	var pane := (u1 - u0 - 0.06) / panes
	for i in panes:
		_box("satin" if glass != BLACK_BLIND else "matte", side, glass, Vector3(u0 + 0.03 + pane * (i + 0.5), mid.y, 0.022),
			Vector3(pane - 0.06, high - low - 0.12, 0.02))


## A pair of plain grey doors, or one if it's narrow.
func _grey_doors(side: Transform3D, u: float, wide: float) -> void:
	_box("satin", side, DOOR_PALE.darkened(0.25), Vector3(u, 1.05, 0.015), Vector3(wide + 0.1, 2.1, 0.03))
	var leaves := 2 if wide > 1.1 else 1
	var leaf := wide / leaves
	for i in leaves:
		var at := u - wide / 2.0 + leaf * (i + 0.5)
		_box("satin", side, DOOR_PALE, Vector3(at, 1.02, 0.035), Vector3(leaf - 0.015, 2.03, 0.03))
		_box("metal", side, STAINLESS, Vector3(at + (leaf / 2.0 - 0.07) * (1.0 if i == 0 else -1.0), 1.0, 0.065), Vector3(0.03, 0.16, 0.03))


## A doorway with the door open: what's lit beyond it.
func _open_door(side: Transform3D, u: float, wide: float, high: float, beyond: Color) -> void:
	_box("satin", side, DOOR_PALE.darkened(0.25), Vector3(u, high / 2.0, 0.015), Vector3(wide + 0.1, high + 0.05, 0.03))
	_box("glow", side, beyond, Vector3(u, high / 2.0, 0.032), Vector3(wide, high - 0.02, 0.004))


func _folding_doors(side: Transform3D, u0: float, u1: float) -> void:
	const HIGH := 2.38
	var n := maxi(2, roundi((u1 - u0) / 0.65))
	var leaf := (u1 - u0) / n
	_box("satin", side, FOLDING_WOOD.darkened(0.6), Vector3((u0 + u1) / 2.0, HIGH / 2.0, 0.01), Vector3(u1 - u0 + 0.08, HIGH + 0.04, 0.02))
	for i in n:
		_box("satin", side, FOLDING_WOOD.darkened(0.1 * ((i * 7) % 3)),
			Vector3(u0 + leaf * (i + 0.5), HIGH / 2.0, 0.035), Vector3(leaf - 0.014, HIGH - 0.03, 0.04))


## A crimson stage curtain, caught in by a tie at this share of the way up.
func _swag(side: Transform3D, u0: float, u1: float, tied: float) -> void:
	var low := SCREEN.position.y - 0.05
	var high := SCREEN.end.y
	var mid := (u0 + u1) / 2.0
	var half := (u1 - u0) / 2.0
	var tie := lerpf(low, high, tied)
	var steps := 8
	for i in steps: # (narrower and narrower down to the tie)
		var part := (i + 0.5) / steps
		var wide := half * lerpf(0.26, 1.0, pow(part, 0.8))
		_curtain(side, mid - wide, mid + wide, lerpf(tie, high, float(i) / steps),
			lerpf(tie, high, float(i + 1) / steps) + 0.01, 0.2, CRIMSON, 0.95)
	_curtain(side, mid - half * 0.34, mid + half * 0.34, low, tie, 0.2, CRIMSON, 0.85)
	_box("satin", side, CRIMSON.lightened(0.15), Vector3(mid, tie, 0.2), Vector3(half * 0.56, 0.09, 0.14))


## A square of grooved foam, this much turned.
func _foam_square(side: Transform3D, u: float, y: float, turned: float) -> void:
	const WIDE := 0.58
	var t := side * Transform3D(Basis(Vector3.BACK, turned), Vector3(u, y, 0))
	_box("matte", t, FOAM, Vector3(0, 0, 0.015), Vector3(WIDE, WIDE, 0.03))
	for i in 4:
		for k in 3:
			var at := Vector2((i % 2) - 0.5, floorf(i / 2.0) - 0.5) * WIDE / 2.0
			var off := (k - 1) * WIDE / 6.0
			var up := i in [0, 3]
			_box("matte", t, FOAM.lightened(0.14), Vector3(at.x + (off if up else 0.0), at.y + (0.0 if up else off), 0.04),
				Vector3(0.045 if up else WIDE / 2.1, WIDE / 2.1 if up else 0.045, 0.03))


## A picture: a white sheet with one colour on it.
func _picture(side: Transform3D, u: float, wide: float, colour: Color) -> void:
	_box("matte", side, WHITE, Vector3(u, 1.6, 0.01), Vector3(wide, 1.25, 0.02))
	_box("matte", side, colour, Vector3(u, 1.6, 0.021), Vector3(wide - 0.1, 1.15, 0.004))

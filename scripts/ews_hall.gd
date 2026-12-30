## The Essex Winter Series hall, worked out from Joe's photos: a big sports hall on
## cream portal frames, teal curtains down both sides, a gym wall behind the drivers with
## the balcony they stand on, pits under a row of flags at the far end, and the club's and
## its sponsors' banners (used with permission). A track asks for it with `hall: "ews"`.
##
## The frames go from side to side. Places here are mostly given as x along from the
## drivers' left and y out from the gym wall: see _at. The real one is EWS_SIZE;
## other sizes leave out what no longer fits.
##
## The website's is components/drive/ewsHall.ts: keep the same.
extends "res://scripts/holbeach_hall.gd"

## The real hall: from the gym wall to the far end, and across (m).
const EWS_SIZE := Vector2(47.44, 36.19)
const EAVE := 4.49
const RISE := 0.273
const FRAME_FOOT := 3.2
const FRAME_DEEP := 0.42
const SPAN := 8.16
## The balcony: where it starts from the drivers' left, its floor, its rail and how deep it is.
const BALCONY := 5.68
const DECK := HallKind.EWS_DECK
const RAIL := 4.15
const BEHIND := 3.5
const CURTAIN_TOP := 4.35
const GABLE_STEP := 6.07

const TEAL := Color8(0x6e, 0xb4, 0xb8)
const STEEL_CREAM := Color8(0xe4, 0xdf, 0xcf)
const SHEETING := Color8(0xc6, 0xc4, 0xbc)
const PURLIN_GREY := Color8(0x4c, 0x51, 0x57)
const PLASTER := Color8(0xe6, 0xe4, 0xdc)
const RAIL_YELLOW := Color8(0xe6, 0xcf, 0x1e)
const NAVY := Color8(0x1c, 0x26, 0x54)
const CHAIR_BLUE := Color8(0x1c, 0x44, 0xa8)
const TABLE_TOP := Color8(0xe8, 0xe8, 0xe4)
const TUBE := Color8(0xa8, 0xad, 0xb0)
const NETTING := Color8(0x14, 0x15, 0x17)

## Where each banner is on ews_banners.png (tools/make_ews_banners.py), in 2048ths:
## the trackside boards three to a row, then the rest.
const PICTURES := "res://assets/textures/banner/ews_banners.png"
const BOARDS := ["ews", "schu", "elc", "toni", "hobby", "ruddog", "iris", "rush", "cayote", "zombie", "arc", "mont",
	"lrp", "nosram", "power", "awes", "ti22", "srt"]
const FLAGS := ["uk", "canada", "italy", "sweden", "portugal", "france", "germany", "uae", "norway", "brazil", "poland",
	"belgium", "slovakia", "denmark", "netherlands"]
const OTHERS := {"big": Rect2(0, 1316, 1400, 400), "strip": Rect2(1410, 1316, 290, 728), "drop": Rect2(1710, 1316, 334, 334),
	"tent": Rect2(1710, 1654, 334, 110), "laps": Rect2(1710, 1768, 160, 276), "art": Rect2(1874, 1768, 170, 276),
	"office": Rect2(1225, 1883, 172, 50), "welcome": Rect2(1225, 1936, 172, 107)}
## The boards as they stood in 2026: along the far side and down the left from the reader's
## left, and down the right from the far end.
const FAR_ROW := ["hobby", "toni", "toni", "toni", "ews", "ews", "schu", "schu", "schu", "schu", "ews", "ews", "elc", "elc", "ews", "mont"]
const LEFT_ROW := ["ews", "arc", "zombie", "cayote", "rush", "rush", "ruddog", "iris", "ruddog", "hobby", "hobby"]
const RIGHT_ROW := ["mont", "lrp", "nosram", "lrp", "power", "power", "power", "awes", "ti22", "srt"]
const BOARD := Vector2(2.0, 0.62)
const SPACING := 2.05
## Those on the drivers' right are six feet long.
const LEANING := 1.83
const FENCE := 1.25
## How far the fence is from the track's edge.
const FENCE_OUT := 0.95

var _top := EAVE
## The middles of the track's own tables: no others stand on them.
var tables: Array[Vector3] = []


static func ridge_height(hall_width: float) -> float:
	return EAVE + hall_width / 2.0 * RISE


func ridge_for(hall_width: float, _hall_length: float) -> float:
	return ridge_height(hall_width)


func _eaves() -> float:
	return _top


## The roof over a place this far across the hall.
func _over(x: float) -> float:
	return EAVE + (ridge - EAVE) * (1.0 - absf(2.0 * x / width - 1.0))


## x along from the drivers' left, up, and y out from the gym wall, as that wall's own.
func _at(x: float, up: float, y: float) -> Vector3:
	return Vector3(width - x, up, y)


## A corner of a banner's place on the picture, inside its edge.
static func picture_uv(cell: String, across: float, down: float) -> Vector2:
	var r: Rect2
	if cell in BOARDS:
		var i := BOARDS.find(cell)
		r = Rect2((i % 3) * 683, (i / 3) * 219, 680, 217)
	elif cell in FLAGS:
		var i := FLAGS.find(cell)
		r = Rect2((i % 8) * 175, 1720 + (i / 8) * 163, 172, 160)
	else:
		r = OTHERS[cell]
	r = r.grow(-2.0)
	return (r.position + r.size * Vector2(across, down)) / 2048.0


func _plan_bays() -> void:
	# (lamps shine down, not every way: matched to the photos)
	_lamp_cut = Vector2(0.1, 1.05)
	_light_rows = 40
	_gloom = Vector3(0.62, 2.0, 5.0)
	bays = []
	var n := maxi(2, roundi(length / SPAN))
	for i in n + 1:
		bays.append(length * i / n)
	for side in [wall_a, wall_b, wall_c, wall_d]:
		_taken[side] = []
		no_boards[side] = []
		_holes[side] = []
	# The gym's windows, from x to x.
	for w: Vector2 in [Vector2(10.08, 11.74), Vector2(13.6, 24.2), Vector2(24.7, 34.9)]:
		if w.y < width - 0.4:
			_holes[wall_c].append(Rect2(width - w.y, 1.21, w.y - w.x, 1.05))


func _make_materials(noise: Texture2D) -> void:
	super(noise)
	var wall: ShaderMaterial = _materials.wall
	wall.set_shader_parameter("painted", 1.0)
	wall.set_shader_parameter("stripe", Vector2(1000.0, 1000.0))
	wall.set_shader_parameter("cladding", 1.0)
	wall.set_shader_parameter("paint", Vector3(0.86, 0.855, 0.82))
	wall.set_shader_parameter("bounced", 0.45)
	wall.set_shader_parameter("lamps", 1.15)
	_materials.roof.set_shader_parameter("level", 0.5)
	_materials.roof.set_shader_parameter("bounce", Vector3(0.30, 0.295, 0.28))
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(PICTURES)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.55
	_materials["sign"] = m


# --- The shell ---------------------------------------------------------------

func _build_walls() -> void:
	for side in [wall_b, wall_d]:
		_top = EAVE
		_wall_round(side, length, false)
	# The gym wall up to the balcony, and all the way up beside it.
	_top = DECK - 0.06
	_wall_round(wall_c, width, false)
	_top = EAVE
	for hole: Rect2 in _holes[wall_c]:
		_gym_window(hole)
	var id := 2.0
	var u0 := width - _balcony_from()
	if u0 < width - 0.01:
		var pts := [Vector2(u0, DECK - 0.06), Vector2(width, DECK - 0.06), Vector2(width, EAVE), Vector2(u0, _over(width - u0))]
		_wall_piece(wall_c, pts, id)
	_build_balcony(u0)
	# The far end is cladding, with a row of dark windows.
	var far := [Vector2(0, 0), Vector2(width, 0), Vector2(width, EAVE), Vector2(width / 2.0, ridge), Vector2(0, EAVE)]
	_clad(wall_a, far, 0.0, 0.0, 0.0)
	for n in range(-2, 3):
		var x := width / 2.0 + n * GABLE_STEP
		if x > 0.4 and x < width - 0.4:
			_box("satin", wall_a, STEEL_CREAM, Vector3(x, _over(x) / 2.0, 0.1), Vector3(0.24, _over(x), 0.2))
		if n < 2 and x > 0.4 and x + GABLE_STEP < width - 0.4:
			var mid := x + GABLE_STEP / 2.0
			_box("satin", wall_a, Color8(0x1b, 0x20, 0x26), Vector3(mid, 4.54, 0.02), Vector3(5.1, 0.84, 0.04))
			for k in 6:
				_box("satin", wall_a, Color8(0x8c, 0x8f, 0x90), Vector3(mid + (k - 2.5) * 1.01, 4.54, 0.035), Vector3(0.05, 0.86, 0.05))
			for y in [4.12, 4.96]:
				_box("satin", wall_a, Color8(0x8c, 0x8f, 0x90), Vector3(mid, y, 0.035), Vector3(5.15, 0.05, 0.05))
		if absi(n) == 1: # braced
			for s in [-1.0, 1.0]:
				var x1: float = x + s * GABLE_STEP
				if x1 > 0.3 and x1 < width - 0.3:
					_bar("satin", wall_a, TUBE, Vector3(x, _over(x) - 0.5, 0.16), Vector3(x1, 5.15 if s * n > 0.0 else 5.6, 0.16), Vector2(0.05, 0.05))


func _balcony_from() -> float:
	return BALCONY if width > 16.0 else 0.0


## Ribbed cladding on a wall, this far back from it, darker by shade.
func _clad(side: Transform3D, pts: Array, back: float, id: float, shade: float) -> void:
	_poly("wall", side, pts.map(func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, -back)), Vector3.BACK, Color(0, 1, shade, 1), false, pts, Vector2(id, id))


## The gym seen through its long windows, white bars between.
func _gym_window(r: Rect2) -> void:
	const DEEP := 1.6
	var c := wall_c
	_reveal(c, r, DEEP, Color8(0x8e, 0x96, 0x98))
	_box("matte", c, Color8(0x86, 0x90, 0x94), Vector3(r.get_center().x, r.get_center().y, -DEEP), Vector3(r.size.x, r.size.y, 0.01))
	_box("glow", c, Color(0.9, 0.95, 1.0, 0.3), Vector3(r.get_center().x, r.end.y - 0.05, -DEEP + 0.3), Vector3(r.size.x * 0.8, 0.02, 0.1))
	var machines := roundi(r.size.x / 1.7)
	for i in machines:
		var u := lerpf(r.position.x + 0.5, r.end.x - 0.5, (i + 0.5) / machines)
		var h := 0.5 + 0.12 * ((i * 7) % 4)
		_box("satin", c, Color8(0x1c, 0x1e, 0x21), Vector3(u, r.position.y + h / 2.0, -0.95), Vector3(0.5 + 0.1 * (i % 3), h, 0.3))
		_box("satin", c, Color8(0x2a, 0x2d, 0x31), Vector3(u + 0.35, r.position.y + 0.18, -0.7), Vector3(0.5, 0.1, 0.3))
	var panes := maxi(1, roundi(r.size.x / 1.05))
	for i in panes + 1:
		_box("satin", c, WHITE, Vector3(lerpf(r.position.x, r.end.x, float(i) / panes), r.get_center().y, 0.0), Vector3(0.07, r.size.y, 0.06))
	for y in [r.position.y, r.end.y]:
		_box("satin", c, WHITE, Vector3(r.get_center().x, y, 0.01), Vector3(r.size.x + 0.07, 0.06, 0.09))


## The balcony behind the drivers, from this far along the gym wall's own left.
func _build_balcony(u1: float) -> void:
	var c := wall_c
	var d := BEHIND
	_poly("matte", c, [Vector3(0, DECK, 0), Vector3(u1, DECK, 0), Vector3(u1, DECK, -d), Vector3(0, DECK, -d)], Vector3.UP, Color8(0x55, 0x5b, 0x62), false)
	_box("matte", c, WHITE, Vector3(u1 / 2.0, DECK - 0.1, 0.02), Vector3(u1, 0.2, 0.05))
	var back := [Vector2(0, DECK), Vector2(u1, DECK), Vector2(u1, _over(width - u1))]
	if u1 > width / 2.0:
		back.append(Vector2(width / 2.0, ridge))
	back.append(Vector2(0, EAVE))
	_clad(c, back, d, 2.0, 0.12)
	for e in [[u1, Vector3.LEFT], [0.0, Vector3.RIGHT]]:
		var u: float = e[0]
		var h := _over(width - u)
		_poly("wall", c, [Vector3(u, DECK, 0), Vector3(u, DECK, -d), Vector3(u, h, -d), Vector3(u, h, 0)], e[1], Color(0, 0, 0.1, 1), false,
			[Vector2(u, DECK), Vector2(u + d, DECK), Vector2(u + d, h), Vector2(u, h)], Vector2(2, 2))
	# Its yellow rail.
	_box("satin", c, RAIL_YELLOW, Vector3(u1 / 2.0, RAIL - 0.02, -0.03), Vector3(u1, 0.05, 0.05))
	_box("satin", c, RAIL_YELLOW, Vector3(u1 / 2.0, DECK + 0.5, -0.03), Vector3(u1, 0.035, 0.035))
	var posts := maxi(2, roundi(u1 / 1.5))
	for i in posts + 1:
		_box("satin", c, RAIL_YELLOW, Vector3(lerpf(0.03, u1 - 0.03, float(i) / posts), (DECK + RAIL) / 2.0, -0.03), Vector3(0.045, RAIL - DECK, 0.045))
	for x: float in [24.34, 18.3, 13.63]:
		if width - x < u1 - 0.5 and x < width - 0.5:
			_box("satin", c, STEEL_CREAM, _at(x, (DECK + _over(x)) / 2.0, -d + 0.1), Vector3(0.22, _over(x) - DECK, 0.2))
	# What's painted and hung along the back, and the doors.
	for spec in [[21.6, 1.9], [16.9, 1.9], [13.0, 1.7], [11.1, 1.7]]:
		if width - spec[0] < u1 - 1.2 and spec[0] < width - 1.0:
			_print(c, "art", _at(spec[0] + spec[1] / 2.0, 4.9, -d + 0.03), _at(spec[0] - spec[1] / 2.0, 4.9, -d + 0.03), 0.9, Color.WHITE, true)
	if width > 33.0:
		_box("matte", c, WHITE, _at(19.8, 5.35, -d + 0.03), Vector3(1.7, 0.75, 0.04))
		_box("satin", c, Color8(0x1d, 0x50, 0x9e), _at(24.0 + 0.95, DECK + 1.0, -d + 0.03), Vector3(0.9, 2.0, 0.06))
		var office := width - 26.4
		_box("matte", c, PLASTER, Vector3(office / 2.0, DECK + 1.3, -d + 0.75), Vector3(office, 2.6, 1.5))
		_box("satin", c, Color8(0x24, 0x26, 0x2a), _at(27.4, DECK + 1.0, -d + 1.52), Vector3(0.9, 2.0, 0.05))
		_print(c, "office", _at(27.95, DECK + 2.1, -d + 1.52), _at(26.85, DECK + 2.1, -d + 1.52), 0.3, Color.WHITE, true)
	for x: float in [8.6, 14.8, 21.0, 27.0]:
		if width - x < u1 - 1.0 and x < width - 1.0:
			_box("glow", c, Color(0.96, 0.98, 1.0, 0.7), _at(x, minf(5.95, _over(x) - 0.3), -d + 0.9), Vector3(1.5, 0.04, 0.09))


func _build_roof() -> void:
	var rise := ridge - EAVE
	var slope := Vector2(width / 2.0, rise).length()
	# A frame for each slope: x along the hall, y out through the roof, z up it.
	var up_left := Vector3(0, rise, width / 2.0).normalized()
	var up_right := Vector3(0, rise, -width / 2.0).normalized()
	var left := wall_d * Transform3D(Basis(Vector3.RIGHT, up_left.cross(Vector3.RIGHT), up_left), Vector3(0, EAVE, 0))
	var right := wall_d * Transform3D(Basis(Vector3.LEFT, up_right.cross(Vector3.LEFT), up_right), Vector3(length, EAVE, width))
	var purlins := maxi(4, roundi(slope / 1.75))
	for s in 2:
		var t: Transform3D = [left, right][s]
		# (carried on over the balcony)
		var x0 := -BEHIND if s == 0 else 0.0
		var x1 := length if s == 0 else length + BEHIND
		_sheet(t, x0, 0.0, x1, slope, 0.0, SHEETING, 1.0)
		for i in purlins + 1:
			var z := slope - 0.15 if i == purlins else 0.2 + (slope - 0.15) * i / purlins
			_roof_box(t, PURLIN_GREY, Vector3((x0 + x1) / 2.0, -PURLIN / 2.0, z), Vector3(x1 - x0, PURLIN, 0.07))
		# Discoloured clear sheets, two to a bay, and a heater in every other one.
		for i in bays.size() - 1:
			var from := bays[i] if s == 0 else length - bays[i + 1]
			var wide := bays[i + 1] - bays[i]
			for k in 2:
				var x := from + wide * (0.27 + 0.46 * k)
				var z := slope * (0.36 if (i + k) % 2 == 0 else 0.62)
				_roof_box(t, Color8(0xa2, 0x98, 0x78) if (i * 3 + k + s) % 4 == 0 else Color8(0xb9, 0xb4, 0xa2), Vector3(x, -0.004, z), Vector3(1.0, 0.012, slope * 0.22))
			if (i + s) % 2 == 0:
				_roof_box(t, WHITE.darkened(0.1), Vector3(from + wide * 0.5, -0.75, slope * 0.2), Vector3(1.25, 0.34, 0.5))
				for e in [-0.45, 0.45]:
					_roof_box(t, PURLIN_GREY, Vector3(from + wide * 0.5 + e, -0.4, slope * 0.2), Vector3(0.02, 0.5, 0.02))
	for i in bays.size() - 1:
		_portal(bays[i])
	# LED floodlights: six across, one row to a bay, hung level.
	var along := maxi(2, roundi(width / 6.03))
	for i in bays.size() - 1:
		for k in along:
			var x := width * (k + 0.5) / along
			_floodlight(x, (bays[i] + bays[i + 1]) / 2.0 + (0.5 if k % 2 == 0 else -0.5))


## One cream steel frame: from its feet behind the curtains, deep at the corners, up to the ridge.
func _portal(y: float) -> void:
	const WIDE := 0.2
	var c := wall_c
	var mid := width / 2.0
	var reach := minf(8.0, mid * 0.6)
	var roof := func(x: float) -> float: return _over(x) - PURLIN - 0.02
	for s in [1.0, -1.0]:
		# Its outline, [from the side, height]: under it, then over it.
		var under := [Vector2(0.0, FRAME_FOOT - 0.12), Vector2(0.34, FRAME_FOOT), Vector2(reach, roof.call(reach) - FRAME_DEEP), Vector2(mid, roof.call(mid) - FRAME_DEEP)]
		var over := [Vector2(0.0, roof.call(0.0)), Vector2(0.34, roof.call(0.34)), Vector2(reach, roof.call(reach)), Vector2(mid, roof.call(mid))]
		var put := func(p: Vector2, side: float) -> Vector3: return _at(p.x if s > 0.0 else width - p.x, p.y, y + side)
		for i in 3:
			for side in [-1.0, 1.0]:
				_poly("roof", c, [put.call(under[i], side * 0.015), put.call(under[i + 1], side * 0.015), put.call(over[i + 1], side * 0.015), put.call(over[i], side * 0.015)],
					Vector3(0, 0, side), Color(STEEL_CREAM.darkened(0.12), 0.0), true)
			# Its bottom flange, seen from below and from either side.
			for f in [[-WIDE / 2.0, WIDE / 2.0, 0.0, Vector3.DOWN, 0.2]]:
				_poly("roof", c, [put.call(under[i], f[0]), put.call(under[i], f[1]), put.call(under[i + 1], f[1]), put.call(under[i + 1], f[0])], f[3], Color(STEEL_CREAM.darkened(f[4]), 0.0), true)
			for side in [-1.0, 1.0]:
				var lip := Vector2(0, 0.03)
				_poly("roof", c, [put.call(under[i], side * WIDE / 2.0), put.call(under[i + 1], side * WIDE / 2.0), put.call(under[i + 1] + lip, side * WIDE / 2.0), put.call(under[i] + lip, side * WIDE / 2.0)],
					Vector3(0, 0, side), Color(STEEL_CREAM, 0.0), true)


func _floodlight(x: float, y: float) -> void:
	var up := _over(x) - 0.85
	var t := wall_c * Transform3D(Basis(), _at(x, up, y))
	lamps.append(t)
	_roof_box(t, Color8(0x3a, 0x3d, 0x42), Vector3(0, 0.04, 0), Vector3(0.74, 0.07, 0.5))
	_box("glow", t, Color(1.0, 1.0, 0.97, 1.0), Vector3(0, -0.005, 0), Vector3(0.68, 0.02, 0.44), true)
	for s in [-0.25, 0.25]:
		_roof_box(t, PURLIN_GREY, Vector3(s, 0.4, 0), Vector3(0.018, 0.7, 0.018))


# --- What's in it --------------------------------------------------------------

## A printed panel between two bottom (or, level, middle) corners as its reader sees them,
## left then right, this high. Its back is printed through.
func _print(side: Transform3D, cell: String, a: Vector3, b: Vector3, high: float, paint := Color.WHITE, one_sided := false, lean := Vector3.ZERO, turned := false) -> void:
	var up := Vector3(0, high, 0) + lean
	var out := (b - a).cross(up).normalized()
	var pts := [a, b, b + up, a + up]
	var uvs := [picture_uv(cell, 0, 1), picture_uv(cell, 1, 1), picture_uv(cell, 1, 0), picture_uv(cell, 0, 0)]
	if turned:
		uvs = [picture_uv(cell, 1, 1), picture_uv(cell, 1, 0), picture_uv(cell, 0, 0), picture_uv(cell, 0, 1)]
	_poly("sign", side, pts, out, paint, false, uvs)
	if not one_sided:
		_poly("sign", side, pts.map(func(p: Vector3) -> Vector3: return p - out * 0.006), -out, paint.darkened(0.35), false, uvs)


## A heavy curtain down a side, from u0 to u1 along it, in uneven folds.
func _drape(side: Transform3D, u0: float, u1: float) -> void:
	const STEP := 0.11
	var n := maxi(2, roundi((u1 - u0) / STEP))
	var b := _batch("matte", false)
	var first: int = b.verts.size()
	for i in n + 1:
		var u := lerpf(u0, u1, float(i) / n)
		var a := u * 9.7 + 1.3 * sin(u * 0.83) + 0.9 * sin(u * 2.17)
		var fold := 0.6 * sin(a) + 0.4 * sin(a * 0.47 + 1.0)
		var steep := 0.6 * cos(a) + 0.2 * cos(a * 0.47 + 1.0)
		var normal := (side.basis * Vector3(-0.45 * steep, 0.0, 1.0)).normalized()
		var shade := 0.88 + 0.12 * fold + 0.05 * sin(u * 0.61)
		for v in [[0.03, 0.72], [1.2, 0.86], [3.2, 1.0], [CURTAIN_TOP, 0.96]]:
			var c: Color = TEAL * (shade * float(v[1]))
			b.verts.append(side * Vector3(u, v[0], 0.075 + 0.045 * fold * (1.15 - float(v[0]) / 8.0)))
			b.normals.append(normal)
			b.colours.append(Color(c, 1.0))
			b.uvs.append(Vector2(u, v[0]))
			b.uv2s.append(Vector2.ZERO)
	for i in n:
		for k in 3:
			var p := first + i * 4 + k
			for v in [p, p + 1, p + 5, p, p + 5, p + 4]:
				b.indices.append(v)


## A net tied back at a frame, black, down to this height.
func _tied_net(side: Transform3D, u: float, low: float, wide: float) -> void:
	var b := _batch("matte", false)
	var first: int = b.verts.size()
	const SIDES := 10
	var rings := [[FRAME_FOOT + 1.0, wide], [low + 0.8, wide * 0.85], [low, wide * 0.3]]
	for k in rings.size():
		for i in SIDES + 1:
			var a := TAU * i / SIDES
			var fold := 1.0 if i % 2 == 0 else 0.75
			b.verts.append(side * Vector3(u + cos(a) * rings[k][1] * fold, rings[k][0], 0.26 + sin(a) * 0.12 * fold))
			b.normals.append((side.basis * Vector3(cos(a), 0.0, sin(a) + 0.3)).normalized())
			b.colours.append(NETTING if i % 2 == 0 else NETTING.lightened(0.08))
			b.uvs.append(Vector2.ZERO)
			b.uv2s.append(Vector2.ZERO)
	for k in rings.size() - 1:
		for i in SIDES:
			var p := first + k * (SIDES + 1) + i
			var q := p + SIDES + 1
			for v in [p, p + 1, q + 1, p, q + 1, q]:
				b.indices.append(v)


## Crowd fencing along here, with boards tied to it: a and b are its ends as its reader
## sees them, first is where the boards start along it.
func _fence_row(a: Vector2, b: Vector2, row: Array, first: float) -> void:
	var c := wall_c
	var way := (b - a).normalized()
	var long := a.distance_to(b)
	var from := func(along: float, up: float) -> Vector3:
		var p := a + way * along
		return _at(p.x, up, p.y)
	var panels := maxi(1, roundi(long / 3.45))
	for y in [FENCE, 0.17]:
		_bar("metal", c, TUBE, from.call(0.0, y), from.call(long, y), Vector2(0.035, 0.035))
	_poly("clear", c, [from.call(0.0, 0.17), from.call(long, 0.17), from.call(long, FENCE), from.call(0.0, FENCE)], Vector3(1, 0, 0) if absf(way.y) > 0.5 else Vector3(0, 0, -1), Color(0.62, 0.65, 0.67, 0.13), false)
	for i in panels + 1:
		var at := long * i / panels
		for s in ([0.05] if i == 0 else ([-0.05] if i == panels else [-0.05, 0.05])):
			_bar("metal", c, TUBE, from.call(at + s, 0.0), from.call(at + s, FENCE), Vector2(0.038, 0.038))
		var foot: Vector3 = from.call(at, 0.02)
		_box("matte", c, Color8(0x9a, 0x9c, 0x9a), foot, Vector3(0.22, 0.03, 0.6) if absf(way.x) > 0.5 else Vector3(0.6, 0.03, 0.22))
		if i < panels:
			var mid := at + long / panels / 2.0
			var ink := from.call(mid, FENCE - 0.12) as Vector3
			_box("matte", c, WHITE, ink, Vector3(0.36, 0.22, 0.012) if absf(way.x) > 0.5 else Vector3(0.012, 0.22, 0.36))
	var out: Vector3 = ((from.call(1.0, 0.0) as Vector3) - (from.call(0.0, 0.0) as Vector3)).cross(Vector3.UP) * 0.03
	for i in row.size():
		var at := first + i * SPACING
		if at + BOARD.x > long - 0.02:
			break
		if at >= 0.0:
			_print(c, row[i], from.call(at, 0.3) + out, from.call(at + BOARD.x, 0.3) + out, BOARD.y)


## The far wall: what's behind the pits.
func _build_wall_a() -> void:
	var a := wall_a
	if _on(a, 26.85, 2.0):
		_print(a, "drop", Vector3(25.9, 0.55, 0.23), Vector3(27.8, 0.55, 0.23), 1.9)
	if _on(a, 31.05, 2.2) and _room(a, 31.05, 2.2, true): # a tall black cupboard
		_box("satin", a, Color8(0x25, 0x28, 0x2c), Vector3(31.05, 1.48, 0.45), Vector3(2.0, 2.95, 0.9))
		for s in [-0.5, 0.5]:
			_box("satin", a, Color8(0x30, 0x34, 0x39), Vector3(31.05 + s, 1.5, 0.91), Vector3(0.94, 2.7, 0.03))
		_box("metal", a, STAINLESS, Vector3(31.05, 1.4, 0.94), Vector3(0.05, 0.9, 0.03))
	_build_pits()


func _build_wall_b() -> void:
	var b := wall_b
	_drape(b, 0.02, length - 0.02)
	for i in [2, 4]:
		if i < bays.size() - 1:
			_tied_net(b, length - bays[i] + 0.5, 0.75, 0.42)
	# The boards lean on the curtain, right beside the track.
	if gaps.b > 0.35:
		var near: float = gaps.c + 0.15
		var deep: float = length - gaps.a - gaps.c - 0.3
		var n := mini(RIGHT_ROW.size(), int((deep - 0.6) / (LEANING + 0.03)))
		var all := n * (LEANING + 0.03)
		var far := near + deep - minf(5.0, (deep - all) / 2.0 + 2.0) if all < deep - 4.0 else near + deep - 0.3
		for i in n:
			var y1 := far - i * (LEANING + 0.03)
			var x := width - 0.42
			_print(wall_c, RIGHT_ROW[i], _at(x, 0.02, y1), _at(x, 0.02, y1 - LEANING), 0.56, Color.WHITE, true, Vector3(-0.2, 0, 0))
		if all < deep - 4.0: # the stand with everyone's heats on it
			_print(wall_c, "laps", _at(width - 0.45, 0.25, far + 1.5), _at(width - 0.45, 0.25, far + 0.5), 1.85, Color.WHITE, false, Vector3(-0.2, 0, 0))
			for e in [0.55, 1.45]:
				_bar("metal", wall_c, TUBE, _at(width - 0.5, 0.0, far + e), _at(width - 0.22, 2.1, far + e), Vector2(0.03, 0.03))


## Behind the drivers: the gym wall under the balcony, and the club's biggest banner.
func _build_wall_c() -> void:
	var c := wall_c
	var u1 := width - _balcony_from()
	var mid := 18.1 if u1 > 30.0 else width - u1 / 2.0
	var wide := minf(7.97, u1 * 0.5)
	var low := RAIL - wide * 0.285
	_print(c, "big", _at(mid + wide / 2.0, low, 0.07), _at(mid - wide / 2.0, low, 0.07), RAIL - low, Color.WHITE, true)
	for s in [-1.0, 1.0]:
		for k in 2:
			var x: float = mid + s * (wide / 2.0 + 0.3 + 0.57 * k)
			if x < width - 0.4 and x > width - u1 + 0.4:
				_print(c, "strip", _at(x + 0.275, low, 0.065), _at(x - 0.275, low, 0.065), RAIL - low, Color.WHITE, true)
	if u1 > 30.0 and _room(c, width - 6.82, 1.75, true):
		_wood_doors(c, width - 6.82, 1.58)
		_exit_box(c, width - 6.82, 2.3)
	if _on(c, width - 8.8, 1.9):
		_box("satin", c, WHITE, _at(8.85, 1.5, 0.03), Vector3(1.75, 1.15, 0.04))
		_box("metal", c, TUBE, _at(8.85, 0.93, 0.06), Vector3(1.75, 0.03, 0.08))
	if u1 > 30.0 and _on(c, width - 3.2, 1.6):
		_print(c, "welcome", _at(3.85, 1.75, 0.03), _at(2.55, 1.75, 0.03), 0.85, Color.WHITE, true)
	if gaps.c > 2.0: # a loudspeaker on its stand, a bin and folded nets, all out of everyone's way
		_box("satin", c, BLACK, _at(minf(17.9, width * 0.5), 1.05, 0.35), Vector3(0.13, 1.7, 0.13))
		_box("satin", c, BLACK, _at(minf(17.9, width * 0.5), 0.1, 0.4), Vector3(0.42, 0.2, 0.42))
		_box("satin", c, Color8(0x22, 0x24, 0x27), _at(width * 0.335, 0.4, 0.3), Vector3(0.42, 0.8, 0.36))
		for i in 3:
			_box("matte", c, NETTING, _at(width - 1.6 - 1.7 * i, 0.11, 0.42), Vector3(1.4 + 0.1 * i, 0.22, 0.42))


func _wood_doors(side: Transform3D, u: float, wide: float) -> void:
	const HIGH := 2.04
	var oak := Color8(0xc8, 0x9a, 0x5c)
	_frame_round(side, u, wide, oak.darkened(0.2), "satin", HIGH)
	for s in [-1.0, 1.0]:
		var leaf := wide / 2.0 - 0.06
		var cu: float = u + s * (leaf / 2.0 + 0.004)
		_box("satin", side, oak, Vector3(cu, HIGH / 2.0 - 0.02, 0.022), Vector3(leaf, HIGH - 0.07, 0.035))
		_box("satin", side, Color8(0x39, 0x40, 0x46), Vector3(cu, 1.45, 0.041), Vector3(0.14, 0.75, 0.004))
		_box("metal", side, STAINLESS, Vector3(u + s * 0.1, 1.05, 0.06), Vector3(0.03, 0.4, 0.03))


## The drivers' left: the curtain, nets, and the fence with its boards.
func _build_wall_d(_track, _track_length: float, _track_width: float) -> void:
	var d := wall_d
	var end := length - 3.4 if length > 20.0 else length
	_drape(d, 0.02, end)
	if end < length and _room(d, length - 1.7, 1.0, true):
		_box("satin", d, Color8(0x1d, 0x50, 0x9e), Vector3(length - 1.7, 1.02, 0.03), Vector3(0.95, 2.04, 0.06))
		_box("metal", d, STAINLESS, Vector3(length - 1.7, 1.02, 0.09), Vector3(0.8, 0.04, 0.04))
		_exit_box(d, length - 1.7, 2.35)
	for i in [2, 4]:
		if i < bays.size() - 1:
			_tied_net(d, bays[i], 2.15, 0.34)
	var near: float = gaps.c + 0.15
	var far: float = length - gaps.a - 0.15
	if gaps.d > 1.2:
		var x: float = gaps.d + 0.15 - FENCE_OUT
		var end_y: float = far + (FENCE_OUT if gaps.a > 1.2 else 0.0)
		_fence_row(Vector2(x, near + 0.2), Vector2(x, end_y), LEFT_ROW, maxf(0.05, (far - near - LEFT_ROW.size() * SPACING) * 0.7))
	if gaps.a > 1.2:
		var x0: float = maxf(0.2, gaps.d + 0.15 - FENCE_OUT)
		var x1: float = minf(width - 0.2, width - gaps.b - 0.15 + FENCE_OUT)
		_fence_row(Vector2(x0, far + FENCE_OUT), Vector2(x1, far + FENCE_OUT), FAR_ROW, 1.3 if x1 - x0 > 33.0 else 0.1)


## The pits beyond the far fence: a row of flags, white tables with blue chairs, and
## race control under two blue tents.
func _build_pits() -> void:
	var c := wall_c
	var start: float = length - gaps.a - 0.15
	if gaps.a < 6.5:
		return
	# The flags, hung close together from a wire.
	var y := start + 4.7
	var each := 0.81
	var from := width * 0.51 - each * 8.0
	if from > 0.6:
		for i in 16:
			var x := from + i * each
			var sway := 0.05 * sin(i * 2.1)
			_print(c, FLAGS[i % 15], _at(x, 1.72, y + sway), _at(x + each - 0.02, 1.72, y - sway), 1.4 + 0.04 * sin(i * 1.7), Color.WHITE)
		_bar("satin", c, TUBE, _at(0.1, 3.3, y), _at(from, 3.14, y), Vector2(0.012, 0.012))
		_bar("satin", c, TUBE, _at(from, 3.14, y), _at(from + each * 16, 3.14, y), Vector2(0.012, 0.012))
		_bar("satin", c, TUBE, _at(from + each * 16, 3.14, y), _at(width - 0.1, 3.3, y), Vector2(0.012, 0.012))
	var control: bool = gaps.a > 10.0 and width > 20.0
	if control:
		_tent(Vector2(width - 3.7, start + 3.8), Vector2(5.0, 3.0))
		_tent(Vector2(width - 6.6, start + 8.6), Vector2(3.0, 3.0))
	var right := width - (8.6 if control else 1.6)
	var row := start + 3.2
	var n := 0
	while row < length - 2.2:
		var x := 2.0
		while x < right:
			_table(Vector2(x, row), n)
			x += 3.3
			n += 1
		row += 2.55


func _table(at: Vector2, n: int) -> void:
	var c := wall_c
	const LONG := 1.83
	const DEEP := 0.76
	for t in tables:
		if (c * _at(at.x, 0.0, at.y)).distance_to(t) < 2.2:
			return
	_box("satin", c, TABLE_TOP, _at(at.x, 0.72, at.y), Vector3(LONG, 0.045, DEEP))
	for s in [-1.0, 1.0]:
		for e in [-1.0, 1.0]:
			_bar("metal", c, TUBE, _at(at.x + s * 0.72, 0.7, at.y + e * 0.26), _at(at.x + s * 0.78, 0.0, at.y + e * 0.3), Vector2(0.028, 0.028))
	for k in 2:
		if (n * 5 + k * 3) % 7 == 0:
			continue
		var s := -1.0 if k == 0 else 1.0
		var x := at.x + s * (0.42 + 0.03 * (n % 4))
		var y := at.y + s * 0.62
		_box("satin", c, CHAIR_BLUE, _at(x, 0.44, y), Vector3(0.44, 0.03, 0.42))
		_box("satin", c, CHAIR_BLUE, _at(x, 0.66, y + s * 0.2), Vector3(0.44, 0.34, 0.035))
		for e in [-0.18, 0.18]:
			for f in [-0.17, 0.17]:
				_box("satin", c, CHAIR_BLUE.darkened(0.15), _at(x + e, 0.22, y + f), Vector3(0.035, 0.44, 0.035))


## A pop-up tent with the club's name round its edge, and a table under it.
func _tent(at: Vector2, size: Vector2) -> void:
	var c := wall_c
	const LOW := 1.95
	const HIGH := 2.95
	var h := size / 2.0
	var q := [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]
	var top := maxf(0.0, h.x - h.y)
	for i in 4:
		var a: Vector2 = at + q[i]
		var b: Vector2 = at + q[(i + 1) % 4]
		var peak := func(p: Vector2) -> Vector3: return _at(at.x + clampf(p.x - at.x, -top, top), HIGH, at.y)
		var pts := [_at(a.x, LOW + 0.28, a.y), _at(b.x, LOW + 0.28, b.y), peak.call(b), peak.call(a)]
		var n := ((pts[1] - pts[0]) as Vector3).cross(pts[2] - pts[0]).normalized()
		if n.y < 0.0:
			n = -n
		_poly("matte", c, pts, n, NAVY.lightened(0.05 * (i % 2)), false)
		if absf(b.x - a.x) > absf(b.y - a.y): # its name on the roof as well
			var s := signf(b.x - a.x)
			var rise := _at(at.x, HIGH, at.y) - _at(at.x, LOW + 0.28, a.y)
			var foot := _at(at.x, LOW + 0.28, a.y) + rise * 0.14 + n * 0.015
			var half := Vector3(-s * 0.8, 0, 0)
			_print(c, "tent", foot - half, foot + half, 0.0, Color.WHITE, true, rise * 0.52)
		_poly("matte", c, pts, -n, NAVY.darkened(0.3), false)
		_box("metal", c, TUBE, _at(a.x, LOW / 2.0 + 0.1, a.y), Vector3(0.045, LOW + 0.2, 0.045))
		# (each side's reader is outside)
		_box("matte", c, NAVY, _at((a.x + b.x) / 2.0, LOW + 0.14, (a.y + b.y) / 2.0), Vector3(absf(a.x - b.x) + 0.01, 0.28, absf(a.y - b.y) + 0.01))
		var way := (b - a).normalized()
		var out := Vector2(way.y, -way.x) * 0.02
		var mid := (a + b) / 2.0 + out
		_print(c, "tent", _at(mid.x - way.x * 0.42, LOW + 0.01, mid.y - way.y * 0.42), _at(mid.x + way.x * 0.42, LOW + 0.01, mid.y + way.y * 0.42), 0.26, Color.WHITE, true)
	for k in maxi(1, int(size.x / 2.2)):
		var x := at.x + (k - (maxi(1, int(size.x / 2.2)) - 1) / 2.0) * 1.9
		_table(Vector2(x, at.y - 0.7), k + 2)
		_box("satin", c, Color8(0x1a, 0x1b, 0x1e), _at(x - 0.3, 0.88, at.y - 0.75), Vector3(0.36, 0.25, 0.02))
		_box("satin", c, Color8(0x1a, 0x1b, 0x1e), _at(x + 0.35, 0.85, at.y - 0.6), Vector3(0.36, 0.22, 0.3))


## Whether something this wide with its middle here is on the wall at all.
func _on(side: Transform3D, u: float, wide: float) -> bool:
	return u - wide / 2.0 > 0.1 and u + wide / 2.0 < (width if side in [wall_a, wall_c] else length) - 0.1

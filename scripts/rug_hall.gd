## The Rug Racers' hall (Hertford Radio Car Club), worked out from Joe's photos: a big
## sports hall in buff blockwork, with concrete frames, a white roof with long
## heating panels and thirty hanging lamps, a balcony over the pits behind the drivers,
## and the club's and its sponsors' banners (used with permission). A track asks for it with
## `hall: "rugracers"`.
##
## Like the Holbeach one it's wide rather than deep, with its frames from the
## drivers' wall to the far one, so it's that hall with another shell and other things
## on the walls. `x` here is always how far along from the drivers' left. The real one is
## RUG_ROOM; other sizes leave out what no longer fits.
##
## The website's is components/drive/rugHall.ts: keep the same.
extends "res://scripts/holbeach_hall.gd"

## The real hall: from the drivers' wall to the far one, and across (m).
const RUG_ROOM := Vector2(25.74, 32.31)
const RUG_FRAMES := [0.0, 6.40, 12.98, 19.46, 25.98, 32.31]
const EAVE := 8.2
const RISE := 0.198
const GABLE := 7.98
const LEAF := 2.03
## The frames: how wide, and how far they hang below the roof.
const WIDE := 0.36
const PILASTER := 0.12
## The balcony: from here to there along from the drivers' left, its floor and how deep.
const BALCONY := Vector2(1.95, 17.29)
const BALCONY_FLOOR := 4.4
const BALCONY_DEEP := 2.3

const CONCRETE := Color8(0x9a, 0x92, 0x86)
const RIBS := Color8(0x3a, 0x3c, 0x40)
const DOOR_GREEN := Color8(0x0c, 0x6b, 0x3a)
const NET_GREEN := Color8(0x12, 0x5a, 0x49)
const BAG := Color8(0x0b, 0x82, 0x5f)
const BLUE := Color8(0x1b, 0x4b, 0x9c)
const CANVAS := Color8(0xde, 0xdb, 0xcd)
const BOARDING := Color8(0xb4, 0x91, 0x60)

## Where each banner is on rug_banners.png (tools/make_rug_banners.py), in 2048ths.
const SHEET := "res://assets/textures/banner/rug_banners.png"
const CELLS := {
	"rug_big": Rect2(0, 0, 820, 860), "rug": Rect2(820, 0, 860, 500), "schu": Rect2(820, 500, 860, 540), "hrcc": Rect2(0, 1040, 860, 430),
	"sc": Rect2(860, 1040, 600, 400), "mb": Rect2(860, 1440, 1188, 356), "ti": Rect2(0, 1470, 860, 330), "hunt": Rect2(1460, 1040, 588, 294),
	"green": Rect2(0, 1800, 1024, 248), "yellow": Rect2(1024, 1800, 1024, 248), "score": Rect2(1750, 0, 298, 260), "stripes": Rect2(1680, 0, 64, 1040),
}

## The lamps' shades cut their light off about 72 degrees from straight down, so it
## stops in arcs on the walls a little below the lamps, with only what comes back up
## off the black carpet above (measured from the photos).
const LAMP_CUT := Vector2(0.27, 0.35)
## What's above the lamps gets this much of the light, from here to there up.
const DIM := 0.3
const DIM_FROM := 6.3
const DIM_TO := 7.7

## The balcony's opening in wall_c (nothing: the hall's too small for it).
var _balcony := Rect2()


static func ridge_height(hall_length: float) -> float:
	return EAVE + hall_length / 2.0 * RISE


func ridge_for(_hall_width: float, hall_length: float) -> float:
	return ridge_height(hall_length)


func _eaves() -> float:
	return EAVE


## A corner of a banner's place on the sheet, inside its edge.
static func cell_uv(cell: String, across: float, down: float) -> Vector2:
	var r: Rect2 = (CELLS[cell] as Rect2).grow(-2.0)
	return (r.position + r.size * Vector2(across, down)) / 2048.0


static func sheet_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(SHEET)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.6
	# Printed cloth catches more light than the hall's lamps give an upright.
	m.emission_enabled = true
	m.emission_texture = m.albedo_texture
	m.emission_energy_multiplier = 0.25
	return m


func _plan_bays() -> void:
	_lamp_cut = LAMP_CUT
	_light_rows = 56
	_light_step = 0.28
	bays = []
	var n := maxi(2, roundi(width / 6.46))
	for i in n + 1:
		bays.append(RUG_FRAMES[i] * width / RUG_ROOM.y if n == RUG_FRAMES.size() - 1 else width * i / n)
	for side in [wall_a, wall_b, wall_c, wall_d]:
		_taken[side] = []
		no_boards[side] = []
		_holes[side] = []
	var far := minf(BALCONY.y, width - 3.0)
	if far - BALCONY.x > 5.0:
		_balcony = Rect2(width - far, BALCONY_FLOOR, far - BALCONY.x, EAVE - BALCONY_FLOOR)
		_holes[wall_c].append(_balcony)
	if length > 12.6:
		_holes[wall_d].append(Rect2(7.15, 4.07, 4.71, 1.24))


func _make_materials(noise: Texture2D) -> void:
	super(noise)
	var wall: ShaderMaterial = _materials.wall
	wall.set_shader_parameter("painted", 0.0)
	wall.set_shader_parameter("band_bottom", 1000.0)
	wall.set_shader_parameter("stripe", Vector2(1000.0, 1000.0))
	wall.set_shader_parameter("buff", 1.0)
	wall.set_shader_parameter("gable", GABLE)
	wall.set_shader_parameter("bounced", 0.17)
	wall.set_shader_parameter("lamps", 1.58)
	_materials.roof.set_shader_parameter("bounce", Vector3(0.18, 0.175, 0.165))
	_materials["sign"] = sheet_material()


## Everything on the walls up there is in the same gloom.
func _commit() -> void:
	for key: String in _batches:
		var b: Dictionary = _batches[key]
		if b.mat in ["wall", "roof", "glow", "sign"]:
			continue
		for i in b.verts.size():
			var c: Color = b.colours[i]
			var k := lerpf(1.0, DIM, smoothstep(DIM_FROM, DIM_TO, b.verts[i].y))
			b.colours[i] = Color(c.r * sqrt(k), c.g * sqrt(k), c.b * sqrt(k), c.a) # (sRGB)
	super()


# --- The shell ---------------------------------------------------------------

func _build_walls() -> void:
	for side in [wall_a, wall_b, wall_c, wall_d]:
		var end: bool = side in [wall_b, wall_d]
		var long := length if end else width
		_wall_round(side, long, end)
		if end:
			for part: float in [0.249, 0.504, 0.755]:
				_strip(side, Rect2(long * (part if side == wall_d else 1.0 - part) - 0.17, 0, 0.34, GABLE), 0.05)
			_strip(side, Rect2(0, GABLE - 0.14, long, 0.14), 0.09)
		else:
			for i in range(1, bays.size() - 1):
				var u := bays[i] if side == wall_a else width - bays[i]
				_strip(side, Rect2(u - WIDE / 2.0, 0, WIDE, 7.12), PILASTER)
	_strip(wall_a, Rect2(0, 6.36, width, 0.09), 0.03)
	for hole: Rect2 in _holes[wall_d]:
		_long_window(wall_d, hole)
	if _balcony.has_area():
		_build_balcony()


## Plain concrete standing off a wall, lit as the wall is.
func _strip(side: Transform3D, r: Rect2, deep: float, shade := 0.0) -> void:
	var id := float([wall_a, wall_b, wall_c, wall_d].find(side))
	var a := r.position
	var b := r.end
	var paint := Color(0, 0, shade, 0)
	var flat := [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]
	_poly("wall", side, flat.map(func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, deep)), Vector3.BACK, paint, false, flat, Vector2(id, id))
	for e in [[a, Vector2(a.x, b.y), Vector3.LEFT], [Vector2(b.x, a.y), b, Vector3.RIGHT], [a, Vector2(b.x, a.y), Vector3.DOWN], [Vector2(a.x, b.y), b, Vector3.UP]]:
		var p: Vector2 = e[0]
		var q: Vector2 = e[1]
		_poly("wall", side, [Vector3(p.x, p.y, 0), Vector3(q.x, q.y, 0), Vector3(q.x, q.y, deep), Vector3(p.x, p.y, deep)], e[2], Color(0, 0, 0.2, 0), false, [p, q, q, p], Vector2(id, id))


## The balcony let into the wall over the pits: blockwork round it, a black rail
## along the front, round lamps, cupboards and doors.
func _build_balcony() -> void:
	var c := wall_c
	var r := _balcony
	var low := r.position.y
	var back := EAVE - BALCONY_DEEP * RISE
	var u0 := r.position.x
	var u1 := r.end.x
	var row := Vector2(2.0, 2.0)
	var dim := Color(0, 0, 0.6, 1)
	var d := BALCONY_DEEP
	_poly("wall", c, [Vector3(u0, low, -d), Vector3(u1, low, -d), Vector3(u1, back, -d), Vector3(u0, back, -d)], Vector3.BACK, dim, false,
		[Vector2(u0, low), Vector2(u1, low), Vector2(u1, back), Vector2(u0, back)], row)
	for e in [[u0, Vector3.RIGHT], [u1, Vector3.LEFT]]:
		var u: float = e[0]
		_poly("wall", c, [Vector3(u, low, 0), Vector3(u, low, -d), Vector3(u, back, -d), Vector3(u, EAVE, 0)], e[1], dim, false,
			[Vector2(u, low), Vector2(u + d, low), Vector2(u + d, back), Vector2(u, EAVE)], row)
	_poly("matte", c, [Vector3(u0, low, 0), Vector3(u1, low, 0), Vector3(u1, low, -d), Vector3(u0, low, -d)], Vector3.UP, CONCRETE.darkened(0.3), false)
	_strip(c, Rect2(u0, low - 0.16, u1 - u0, 0.16), 0.04)
	# Its rail.
	for y in [low + 0.12, low + 0.3]:
		_box("satin", c, BLACK, Vector3((u0 + u1) / 2.0, y, -0.06), Vector3(u1 - u0, 0.035, 0.035))
	var posts := maxi(2, roundi((u1 - u0) / 1.25))
	for i in posts + 1:
		_box("satin", c, BLACK, Vector3(lerpf(u0 + 0.03, u1 - 0.03, float(i) / posts), low + 0.15, -0.06), Vector3(0.03, 0.3, 0.03))
	# The frames' legs stand free here, each with a beam to the back wall.
	for i in range(1, bays.size() - 1):
		var u := width - bays[i]
		if u > u0 + 0.3 and u < u1 - 0.3:
			_box("matte", c, CONCRETE, Vector3(u, (low + 7.12) / 2.0, -0.05), Vector3(WIDE, 7.12 - low, 0.33))
			_box("matte", c, CONCRETE.darkened(0.12), Vector3(u, 6.9, -d / 2.0), Vector3(0.3, 0.44, d))
	# Round lamps along the back, about half of them on.
	var at := -d + 0.01
	for spec in [[2.9, false], [5.3, true], [7.6, true], [9.85, true], [12.1, false], [14.4, true], [16.4, false]]:
		var u: float = width - spec[0]
		if u > u0 + 0.3 and u < u1 - 0.3:
			_disc(c, CREAM.darkened(0.25), Vector3(u, 6.24, at), 0.2, 0.05)
			if spec[1]:
				_disc(c, Color(1.0, 0.86, 0.62, 0.5), Vector3(u, 6.24, at + 0.05), 0.165, 0.02, "glow")
			else:
				_disc(c, CREAM.darkened(0.4), Vector3(u, 6.24, at + 0.05), 0.165, 0.02)
	var cupboards := width - 6.42
	if cupboards + 1.5 < u1 and cupboards - 1.5 > u0:
		for i in 6:
			_box("satin", c, DOOR_GREEN.darkened(0.35), Vector3(cupboards + (i - 2.5) * 0.475, low + 0.47, at + 0.3), Vector3(0.465, 0.94, 0.55))
	if width - 9.3 > u0 + 0.6 and width - 9.3 < u1 - 0.6:
		_box("matte", c, WHITE.darkened(0.12), Vector3(width - 9.3, low + 1.0, at + 0.02), Vector3(0.95, 2.0, 0.05))
		_box("matte", c, Color8(0x9a, 0xa4, 0xac), Vector3(width - 9.3, low + 1.45, at + 0.05), Vector3(0.6, 0.75, 0.02))
	for e in [[u0, 1.0, Color8(0x6a, 0x3a, 0x26)], [u1, -1.0, Color8(0x26, 0x28, 0x2c)]]:
		_box("matte", c, WHITE.darkened(0.3), Vector3(e[0] + e[1] * 0.01, low + 1.02, -d / 2.0 - 0.1), Vector3(0.03, 2.04, 1.5))
		_box("satin", c, e[2], Vector3(e[0] + e[1] * 0.02, low + 1.0, -d / 2.0 - 0.1), Vector3(0.04, 1.96, 1.38))


## The long white window of five lights, each with a shallow one under it.
func _long_window(side: Transform3D, r: Rect2) -> void:
	const BAR := 0.07
	_reveal(side, r, 0.14, WHITE)
	var mid := r.get_center()
	_box("glow", side, Color(0.66, 0.75, 0.88, 0.062), Vector3(mid.x, mid.y, -0.14), Vector3(r.size.x, r.size.y, 0.01)) # (frosted)
	for i in 6:
		_box("satin", side, WHITE, Vector3(lerpf(r.position.x + BAR / 2.0, r.end.x - BAR / 2.0, i / 5.0), mid.y, -0.1), Vector3(BAR, r.size.y, 0.05))
	for y in [r.position.y + BAR / 2.0, r.position.y + 0.42, r.end.y - BAR / 2.0]:
		_box("satin", side, WHITE, Vector3(mid.x, y, -0.102), Vector3(r.size.x, BAR, 0.05))
	for x in [-0.78, 0.62]:
		_box("matte", side, WHITE.darkened(0.1), Vector3(mid.x + x, r.position.y - 0.45, 0.015), Vector3(0.05, 0.9, 0.03))


func _build_roof() -> void:
	var rise := ridge - EAVE
	var slope := Vector2(length / 2.0, rise).length()
	# A frame for each slope: x along the hall, y out through the roof, z up it.
	var up_far := Vector3(0, rise, length / 2.0).normalized()
	var up_near := Vector3(0, rise, -length / 2.0).normalized()
	var far := wall_a * Transform3D(Basis(Vector3.RIGHT, up_far.cross(Vector3.RIGHT), up_far), Vector3(0, EAVE, 0))
	var near := wall_a * Transform3D(Basis(Vector3.LEFT, up_near.cross(Vector3.LEFT), up_near), Vector3(width, EAVE, length))
	var purlins := maxi(3, roundi(slope / 1.65))
	var ribs := maxi(4, roundi(width / 1.25))
	for s in 2:
		var t: Transform3D = [far, near][s]
		_sheet(t, 0.0, 0.0, width, slope, 0.0, ROOF_WHITE, 1.0)
		for i in range(1, ribs):
			_roof_box(t, RIBS, Vector3(width * i / ribs, -0.01, slope / 2.0), Vector3(0.028, 0.02, slope))
		for i in purlins + 1:
			var z := slope - 0.14 if i == purlins else 0.12 + (slope - 0.14) * i / purlins
			_roof_box(t, RIBS, Vector3(width / 2.0, -0.12, z), Vector3(width, 0.17, 0.065))
		# The balcony's under the same roof, carried on down.
		if s == 1 and _balcony.has_area():
			_sheet(t, _balcony.position.x, -BALCONY_DEEP * 1.02, _balcony.end.x, 0.0, 0.0, ROOF_WHITE.darkened(0.35), 1.0)
			_roof_box(t, RIBS, Vector3(_balcony.get_center().x, -0.12, -1.2), Vector3(_balcony.size.x, 0.2, 0.075))
		# A long white heating panel up the middle of each bay.
		for i in bays.size() - 1:
			var mid := (bays[i] + bays[i + 1]) / 2.0
			var x := mid if s == 0 else width - mid
			var z0 := 1.45
			var z1 := slope - 0.55
			if z1 - z0 > 1.5 and bays[i + 1] - bays[i] > 2.5:
				_roof_box(t, ROOF_WHITE.lightened(0.12), Vector3(x, -0.52, (z0 + z1) / 2.0), Vector3(1.0, 0.07, z1 - z0))
				for k in 4:
					_roof_box(t, RIBS, Vector3(x, -0.35, lerpf(z0 + 0.4, z1 - 0.4, k / 3.0)), Vector3(0.7, 0.3, 0.02))
	for i in range(1, bays.size() - 1):
		_portal(bays[i])
	# Thirty lamps in white shades, hanging level.
	var rows := maxi(1, roundi(length / 5.15))
	var along := maxi(1, roundi(width / 5.4))
	for j in rows:
		for i in along:
			var z := length * (j + 0.5) / rows
			_pendant(Vector3(width * (i + 0.5) / along, minf(_roof_over(z) - 0.8, 8.15 + 0.12 * (j % 2)), z))
	_rails()


## One concrete frame: from a pilaster on each wall, up under the roof to the ridge.
func _portal(x: float) -> void:
	var mid := length / 2.0
	var reach := minf(2.9, mid * 0.4)
	for s in [1.0, -1.0]:
		# Its outline, [from the wall, height]: under it, then over it.
		var under := [Vector2(0.0, 6.95), Vector2(PILASTER + 0.05, 7.02), Vector2(reach, 8.05), Vector2(mid, ridge - 1.0)]
		var over := [Vector2(0.0, EAVE - 0.24), Vector2(PILASTER + 0.05, EAVE - 0.21), Vector2(reach, EAVE - 0.24 + reach * RISE), Vector2(mid, ridge - 0.24)]
		var put := func(p: Vector2, side: float) -> Vector3: return Vector3(x + side * WIDE / 2.0, p.y, p.x if s > 0.0 else length - p.x)
		for i in 3:
			for side in [-1.0, 1.0]:
				_poly("roof", wall_a, [put.call(under[i], side), put.call(under[i + 1], side), put.call(over[i + 1], side), put.call(over[i], side)],
					Vector3(side, 0, 0), Color(CONCRETE.darkened(0.12), 0.0), true)
			_poly("roof", wall_a, [put.call(under[i], -1.0), put.call(under[i], 1.0), put.call(under[i + 1], 1.0), put.call(under[i + 1], -1.0)],
				Vector3(0, -1, 0), Color(CONCRETE.darkened(0.28), 0.0), true)


func _pendant(at: Vector3) -> void:
	var t := wall_a * Transform3D(Basis(), at)
	lamps.append(t)
	var tube := func(y: float, radius: float, high: float, colour: Color) -> void:
		_add("roof", t * Transform3D(Basis.from_scale(Vector3(radius, high, radius)), Vector3(0, y, 0)), _shapes.disc, Color(colour, 0.0), true)
	tube.call(0.05, 0.24, 0.05, WHITE)
	tube.call(0.12, 0.17, 0.09, WHITE.darkened(0.08))
	tube.call(0.24, 0.075, 0.16, RIBS)
	_roof_box(t, RIBS, Vector3(0, (0.3 + _roof_over(at.z) - at.y) / 2.0, 0), Vector3(0.018, _roof_over(at.z) - at.y - 0.3, 0.018))
	_add("glow", t * Transform3D(Basis.from_scale(Vector3(0.2, 0.012, 0.2)), Vector3(0, 0.02, 0)), _shapes.disc, Color(0.95, 0.98, 1.0, 0.9), true)


## The rails the nets run on, hung from the roof on blue rods.
func _rails() -> void:
	var steel := Color8(0xb4, 0xb9, 0xbe)
	for from_far: float in [0.55, 3.9, 6.9, 8.4]:
		if from_far > length * 0.45:
			continue
		_roof_box(wall_a, steel, Vector3(width / 2.0, 7.8, from_far), Vector3(width - 0.3, 0.06, 0.05))
		var n := maxi(2, roundi(width / 6.46))
		for i in range(1, n):
			var x := width * (i + 0.12) / n
			_roof_box(wall_a, BLUE, Vector3(x, (7.8 + _roof_over(from_far)) / 2.0, from_far), Vector3(0.022, _roof_over(from_far) - 7.8, 0.022))
			_roof_box(wall_a, BLUE, Vector3(x, 7.86, from_far), Vector3(0.45, 0.05, 0.06))


# --- What's on the walls -------------------------------------------------------

## Whether something this wide with its middle here is on the wall at all.
func _on(side: Transform3D, u: float, wide: float) -> bool:
	return u - wide / 2.0 > 0.1 and u + wide / 2.0 < (width if side in [wall_a, wall_c] else length) - 0.1


## A banner or sign on a wall. turned: it hangs down, to be read from the top.
func _banner(side: Transform3D, cell: String, u: float, y: float, size: Vector2, z := 0.02, turned := false) -> void:
	if not _on(side, u, size.x):
		return
	var a := Vector2(u, y) - size / 2.0
	var b := a + size
	var pts := [Vector3(a.x, a.y, z), Vector3(b.x, a.y, z), Vector3(b.x, b.y, z), Vector3(a.x, b.y, z)]
	var uvs := [cell_uv(cell, 0, 1), cell_uv(cell, 1, 1), cell_uv(cell, 1, 0), cell_uv(cell, 0, 0)]
	if turned:
		uvs = [cell_uv(cell, 1, 1), cell_uv(cell, 1, 0), cell_uv(cell, 0, 0), cell_uv(cell, 0, 1)]
	_poly("sign", side, pts, Vector3.BACK, Color.WHITE, false, uvs)


## The far wall, right beside the track: the banners, hoops, the estate agent's
## sign, gathered nets and a door at each end.
func _build_wall_a() -> void:
	var a := wall_a
	for u: float in [1.4, width - 1.47]:
		if _room(a, u, 1.65, true):
			_green_doors(a, u, 1.45, 1)
			_exit_box(a, u, 2.3)
	for spec in [["hrcc", 8.95, 1.75, 0.88], ["schu", 11.4, 1.65, 1.02], ["rug", 14.25, 1.7, 0.99], ["mb", 18.0, 2.5, 0.75], ["hrcc", 22.0, 1.75, 0.88], ["rug", 27.2, 1.7, 0.99]]:
		if _room(a, spec[1], spec[2] + 0.1):
			_banner(a, spec[0], spec[1], 1.3, Vector2(spec[2], spec[3]))
	_goal(a, 6.21, 10.02)
	_goal(a, 22.85, 26.65)
	_white_hoop(a, 7.25, true)
	_white_hoop(a, 22.97, true)
	_net(a, 16.2, 1.1, CANVAS)
	if _on(a, 19.51, 2.5):
		_box("matte", a, WHITE, Vector3(19.51, 3.55, PILASTER + 0.01), Vector3(2.48, 1.26, 0.03))
		_banner(a, "hunt", 19.51, 3.55, Vector2(2.44, 1.22), PILASTER + 0.03)
	if _on(a, 21.0, 1.0):
		_box("satin", a, BLACK, Vector3(21.0, 6.79, 0.06), Vector3(1.0, 0.88, 0.12))
		_banner(a, "score", 21.0, 6.79, Vector2(0.96, 0.84), 0.125)
	for spec in [[1.4, 5.0], [width - 1.4, 5.1]]:
		if _on(a, spec[0], 0.7):
			_box("matte", a, PLASTIC, Vector3(spec[0], spec[1], 0.06), Vector3(0.6, 0.55, 0.12))
			_box("matte", a, WHITE, Vector3(spec[0], spec[1] - 0.02, 0.065), Vector3(0.38, 0.3, 0.12))


## The end on the drivers' right: two lots of green doors, a vent, nets, and
## the cricket nets' white sheets.
func _build_wall_b() -> void:
	var b := wall_b
	if _room(b, 9.44, 1.75, true):
		_green_doors(b, 9.44, 1.64, 2)
		_exit_box(b, 9.44, 2.3)
	if _room(b, length - 3.22, 3.4, true):
		_green_doors(b, length - 3.22, 3.24, 2)
	if _on(b, 15.96, 0.6):
		_box("matte", b, PLASTIC, Vector3(15.96, 3.77, 0.02), Vector3(0.62, 0.62, 0.04))
		for k in 5:
			_box("matte", b, Color8(0x5b, 0x58, 0x50), Vector3(15.96, 3.57 + k * 0.1, 0.03), Vector3(0.5, 0.035, 0.04))
	_blue_bars(b, 9.09, 10.3)
	_net(b, 8.0, 1.2, NET_GREEN)
	if _on(b, 3.9, 6.1):
		for i in 3:
			_sail(b, 0.95 + 2.0 * i, 2.9 + 2.0 * i, 1.35, 5.5)
		_bar("satin", b, BAG, Vector3(0.9, 1.33, 0.2), Vector3(6.95, 1.33, 0.2), Vector2(0.24, 0.2))
		no_boards[b].append(Vector2(0.8, 7.0))


## Behind the drivers, under the balcony: doors, hoops, loudspeakers, and the
## boarding at the end on their right.
func _build_wall_c() -> void:
	var c := wall_c
	if _room(c, width - 2.34, 1.95, true):
		_green_doors(c, width - 2.34, 1.85, 2)
		_exit_box(c, width - 2.34, 2.3)
	if _on(c, width - 3.75, 0.4):
		_box("matte", c, WHITE, Vector3(width - 3.75, 2.62, 0.01), Vector3(0.42, 0.3, 0.02))
		_disc(c, RED, Vector3(width - 3.75, 2.65, 0.02), 0.1, 0.004)
		_disc(c, WHITE, Vector3(width - 3.75, 2.65, 0.022), 0.075, 0.004)
	if _balcony.has_area(): # smooth concrete along under it
		_strip(c, Rect2(_balcony.position.x, 2.62, _balcony.size.x - 1.2, 0.5), 0.012)
	var boards := width - bays[bays.size() - 2] - WIDE / 2.0
	if boards < 8.0:
		_box("matte", c, BOARDING, Vector3(boards / 2.0, 3.4, 0.012), Vector3(boards, 6.8, 0.024))
		for y in [1.22, 2.44, 3.66, 4.88, 6.1]:
			_box("matte", c, BOARDING.darkened(0.35), Vector3(boards / 2.0, y, 0.014), Vector3(boards, 0.008, 0.024))
		for k in 5:
			for u in range(1, ceili(boards / 2.44)):
				_box("matte", c, BOARDING.darkened(0.35), Vector3(u * 2.44 - (k % 2) * 1.22, 0.61 + 1.22 * k, 0.014), Vector3(0.008, 1.22, 0.024))
	_goal(c, width - 10.6, width - 6.3)
	_white_hoop(c, width - 6.6, false)
	_white_hoop(c, width - 22.45, false)
	_banner(c, "green", width - 12.05, 3.48, Vector2(2.2, 0.55), 0.03)
	_banner(c, "yellow", width - 3.73, 3.5, Vector2(2.2, 0.55), 0.03)
	_banner(c, "yellow", width - 19.05, 3.1, Vector2(0.5, 1.95), 0.03, true)
	_banner(c, "green", width - 28.6, 3.1, Vector2(0.5, 1.95), 0.03, true)
	for x: float in [0.45, 15.84]:
		if _on(c, width - x, 0.4):
			_box("satin", c, BLACK, Vector3(width - x, 3.6, 0.2), Vector3(0.36, 0.56, 0.32))
			_box("matte", c, Color8(0x2a, 0x2c, 0x2e), Vector3(width - x, 3.6, 0.362), Vector3(0.32, 0.52, 0.006))
	_text(c, "2", WHITE, Vector3(width - 11.4, 2.35, 0.014), 0.3)


## The end on the drivers' left: the window over a pale panel, and a net.
func _build_wall_d(_track, _track_length: float, _track_width: float) -> void:
	var d := wall_d
	if length > 13.2:
		_strip(d, Rect2(length * 0.249, 2.4, length * 0.255, 0.9), 0.012)
	_blue_bars(d, 15.41, 16.64)
	_net(d, 17.5, 1.2, NET_GREEN)
	for spec in [[0.6, 3.8], [length - 0.7, 5.2]]:
		_box("matte", d, PLASTIC, Vector3(spec[0], spec[1], 0.05), Vector3(0.4, 0.36, 0.1))


## Green doors in a white frame, with push bars.
func _green_doors(side: Transform3D, u: float, wide: float, leaves: int) -> void:
	_frame_round(side, u, wide, WHITE, "satin", LEAF)
	_box("matte", side, BLACK, Vector3(u, LEAF / 2.0, 0.01), Vector3(wide - 0.1, LEAF - 0.05, 0.02))
	var leaf := (wide - 0.11) / leaves
	for i in leaves:
		var cu := u + (i - (leaves - 1) / 2.0) * leaf
		_box("satin", side, DOOR_GREEN, Vector3(cu, LEAF / 2.0 - 0.02, 0.022), Vector3(leaf - 0.012, LEAF - 0.07, 0.035))
		_box("metal", side, STAINLESS, Vector3(cu, 1.02, 0.085), Vector3(leaf - 0.16, 0.035, 0.03))
		_box("matte", side, WHITE, Vector3(cu, 1.35, 0.041), Vector3(0.26, 0.08, 0.004))


## A five-a-side goal painted on the wall.
func _goal(side: Transform3D, u0: float, u1: float) -> void:
	if not _on(side, (u0 + u1) / 2.0, u1 - u0):
		return
	for u in [u0, u1]:
		_box("matte", side, WHITE, Vector3(u, 0.6, 0.003), Vector3(0.05, 1.2, 0.006))
	_box("matte", side, WHITE, Vector3((u0 + u1) / 2.0, 1.2, 0.003), Vector3(u1 - u0 + 0.05, 0.05, 0.006))


## A basketball hoop: a white board edged in black that swings aside on a blue frame.
func _white_hoop(side: Transform3D, u: float, tall: bool) -> void:
	if not _on(side, u + 0.4, 3.0):
		return
	const LOW := 2.86
	const HIGH := 3.9
	const OUT := 0.6
	var mid := (LOW + HIGH) / 2.0
	var from := -1.7 if not tall else 0.45
	_box("satin", side, BLACK, Vector3(u, mid, OUT), Vector3(1.8, HIGH - LOW, 0.03), true)
	for z in [-0.017, 0.017]:
		_box("matte", side, WHITE, Vector3(u, mid, OUT + z), Vector3(1.7, HIGH - LOW - 0.1, 0.004), true)
	for s in [-1.0, 1.0]:
		_box("satin", side, BLACK, Vector3(u + s * 0.28, 3.3, OUT + 0.021), Vector3(0.045, 0.45, 0.004), true)
		_box("satin", side, BLACK, Vector3(u, 3.3 + s * 0.2, OUT + 0.021), Vector3(0.6, 0.045, 0.004), true)
	for x in [from, from + 1.25]:
		if tall:
			_box("satin", side, BLACK, Vector3(u + x, 4.08, 0.05), Vector3(0.09, 2.45, 0.1), true)
		else:
			_box("satin", side, BLUE, Vector3(u + x, 3.35, 0.05), Vector3(0.07, 1.1, 0.08), true)
	for y in [2.95, 3.25, 3.8]:
		_bar("satin", side, BLUE, Vector3(u + from, y, 0.1), Vector3(u + from + 1.25, y, 0.1), Vector2(0.05, 0.05), true)
		_bar("satin", side, BLUE, Vector3(u + from + (0.0 if tall else 1.25), y, 0.1), Vector3(u + (0.2 if tall else -0.2), y, OUT - 0.03), Vector2(0.05, 0.05), true)
	const RIM := 0.228
	var ring := Vector3(u, 3.05, OUT + 0.12 + RIM)
	var orange := Color8(0xe0, 0x4a, 0x1c)
	_box("satin", side, orange, Vector3(u, 3.04, OUT + 0.07), Vector3(0.16, 0.1, 0.12), true)
	for i in 16:
		var a := TAU * i / 16
		var b := TAU * (i + 1) / 16
		_bar("satin", side, orange, ring + Vector3(cos(a), 0, sin(a)) * RIM, ring + Vector3(cos(b), 0, sin(b)) * RIM, Vector2(0.02, 0.02), true)
		_bar("matte", side, WHITE, ring + Vector3(cos(a), 0, sin(a)) * RIM, ring + Vector3(cos(b) * 0.13, -0.4, sin(b) * 0.13), Vector2(0.007, 0.007), true)


func _blue_bars(side: Transform3D, u0: float, u1: float) -> void:
	if _on(side, (u0 + u1) / 2.0, u1 - u0 + 0.2):
		for u in [u0, u1]:
			_box("satin", side, BLUE, Vector3(u, 4.1, 0.05), Vector3(0.09, 2.6, 0.08))


## One of the cricket nets' white sheets, hanging in loose folds from its corners.
func _sail(side: Transform3D, u0: float, u1: float, low: float, high: float) -> void:
	const ACROSS := 12
	const DOWN := 8
	var b := _batch("matte", false)
	var first: int = b.verts.size()
	for j in DOWN + 1:
		for i in ACROSS + 1:
			var s := float(i) / ACROSS
			var t := float(j) / DOWN
			var hang := 4.0 * s * (1.0 - s)
			var slack := sin(t * 9.0 + hang * 5.0) * 0.5 + 0.5
			b.verts.append(side * Vector3(lerpf(u0, u1, s), lerpf(high - 0.55 * hang, low, t), 0.14 + 0.09 * hang * slack))
			b.normals.append((side.basis * Vector3(0.35 * cos(s * PI), 0.15 * cos(t * 9.0 + hang * 5.0) * hang, 1.0)).normalized())
			b.colours.append(CANVAS.darkened(0.05 + 0.10 * hang * (1.0 - slack)))
			b.uvs.append(Vector2(s, t))
			b.uv2s.append(Vector2.ZERO)
	for j in DOWN:
		for i in ACROSS:
			var p := first + j * (ACROSS + 1) + i
			var q := p + ACROSS + 1
			for v in [p, p + 1, q + 1, p, q + 1, q]:
				b.indices.append(v)


## A net drawn together against the wall, its end tied up in a green bag.
func _net(side: Transform3D, u: float, wide: float, colour: Color) -> void:
	if not _on(side, u, wide + 0.4):
		return
	const SIDES := 14
	var rings := [[7.78, 0.5], [6.2, 0.42], [4.4, 0.32], [3.0, 0.24], [2.35, 0.2]]
	var b := _batch("matte", false)
	var first: int = b.verts.size()
	for k in rings.size():
		var sag := 0.35 * float(k) / rings.size()
		for i in SIDES + 1:
			var a := TAU * i / SIDES
			var fold := 1.0 if i % 2 == 0 else 0.7
			b.verts.append(side * Vector3(u + sag + cos(a) * wide * rings[k][1] * fold, rings[k][0], 0.17 + sin(a) * 0.13 * fold))
			b.normals.append((side.basis * Vector3(cos(a), 0.0, sin(a) + 0.4)).normalized())
			b.colours.append(colour.darkened(0.12 if i % 2 == 0 else 0.45))
			b.uvs.append(Vector2.ZERO)
			b.uv2s.append(Vector2.ZERO)
	for k in rings.size() - 1:
		for i in SIDES:
			var p := first + k * (SIDES + 1) + i
			var q := p + SIDES + 1
			for v in [p, p + 1, q + 1, p, q + 1, q]:
				b.indices.append(v)
	for blob in [[2.32, 0.22, 0.16], [1.85, 0.19, 0.46]]:
		_add("satin", side * Transform3D(Basis.from_scale(Vector3(blob[1], blob[2], 0.14)), Vector3(u + 0.33, blob[0], 0.17)), _shapes.ball, BAG if blob[0] < 2.0 else BAG.darkened(0.3), false)
	no_boards[side].append(Vector2(u - 0.2, u + 0.8))

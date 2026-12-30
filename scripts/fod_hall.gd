## The Forest of Dean club's hall, worked out from Joe's photos: white painted
## blockwork, a low roof on dark green portal frames, green carpet with bare
## concrete at the far end, and the green curtains, lighting truss, windows and
## doors in their real places. A track asks for it with `hall: "fod"`.
##
## It's ClubHall with another shell and other things on the walls (see there for
## which wall is which), so everything that works out where doors, tables and
## boards go works the same. The real one is SIZE; other sizes get more or
## fewer bays, and leave out what no longer fits.
##
## The website's is components/drive/fodHall.ts: keep the same.
extends "res://scripts/club_hall.gd"

## The real hall: from the stage wall to the far end, and across (m).
const SIZE := Vector2(29.5, 25.9)
## How far along the frames stand in it.
const REAL_BAYS := [0.0, 6.26, 12.61, 19.02, 25.02, 29.5]
const WALL_TOP := 3.8
const FALL := 0.09 # the roof's slope
const HEAD := 2.025 # tops of the doors
const PURLIN := 0.18
const RAFTER := 0.36
## The blockwork piers under the frames.
const PIER := Vector2(0.45, 0.33)
const PIER_TOP := 2.7

const DARK_GREEN := Color8(0x1b, 0x33, 0x2e)
const CURTAIN := Color8(0x0f, 0x5d, 0x50)
const PANEL := Color8(0x17, 0x4a, 0x4e)
const GREY_STEEL := Color8(0x5c, 0x60, 0x5f)
const SHEETS := Color8(0x9a, 0xa0, 0xa1)
const PAINTED := Color8(0xe6, 0xe5, 0xde)
const SILVER := Color8(0xc2, 0xc6, 0xca)
const CHAIR := Color8(0x3f, 0x69, 0x57)

## The bare concrete, on the floor (x, z).
var bare: Array[Rect2] = []

## What's taken along each wall so far: [Vector2(from, to)].
var _taken := {}


## How high the ridge of a hall this wide is.
static func ridge_height(hall_width: float) -> float:
	return WALL_TOP + minf(1.6, hall_width / 2.0 * FALL)


func ridge_for(hall_width: float, _hall_length: float) -> float:
	return ridge_height(hall_width)


func stands_out(side: Transform3D) -> float:
	# (shallower than the real ones where they'd stand over the track)
	return clampf(gaps["abcd"[[wall_a, wall_b, wall_c, wall_d].find(side)]] + 0.1, 0.15, PIER.y)


func _plan_bays() -> void:
	# (lamps shine down, not every way: matched to the photos)
	_lamp_cut = Vector2(0.0, 1.0)
	_light_rows = 40
	_gloom = Vector3(0.75, 2.2, 4.0)
	bays = []
	var n := maxi(2, roundi(length / 5.8))
	for i in n + 1:
		bays.append(REAL_BAYS[i] * length / SIZE.x if n == REAL_BAYS.size() - 1 else length * i / n)
	for side in [wall_a, wall_b, wall_c, wall_d]:
		_taken[side] = []
		no_boards[side] = []


func _roof_at(across: float) -> float:
	return WALL_TOP + (ridge - WALL_TOP) * (1.0 - absf(2.0 * across / width - 1.0))


func _make_materials(noise: Texture2D) -> void:
	super(noise)
	var wall: ShaderMaterial = _materials.wall
	wall.set_shader_parameter("painted", 1.0)
	wall.set_shader_parameter("bounced", 0.3)
	wall.set_shader_parameter("lamps", 1.15)
	_materials.roof.set_shader_parameter("level", 0.48)
	_materials.roof.set_shader_parameter("bounce", Vector3(0.24, 0.255, 0.255))
	var view := ShaderMaterial.new()
	view.shader = load("res://assets/shaders/hall_view.gdshader")
	view.set_shader_parameter("macro_noise", noise)
	_materials["view"] = view
	var sign_ := StandardMaterial3D.new()
	sign_.albedo_texture = load("res://assets/textures/banner/forest_oak_barn.png")
	sign_.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sign_.roughness = 0.5
	_materials["sign"] = sign_


# --- The shell ---------------------------------------------------------------

func _build_walls() -> void:
	for side in [wall_b, wall_d]:
		var id := 3.0 if side == wall_d else 1.0
		_wall_strip(side, 0.0, length, WALL_TOP, WALL_TOP, id, 0.0)
		for i in range(1, bays.size() - 1):
			_pier(side, bays[i] if side == wall_d else length - bays[i], id)
	for side in [wall_a, wall_c]:
		var id := 0.0 if side == wall_a else 2.0
		_wall_strip(side, 0.0, width / 2.0, WALL_TOP, ridge, id, 0.0)
		_wall_strip(side, width / 2.0, width, ridge, WALL_TOP, id, 0.0)


## A blockwork pier with a steel frame's foot on it, and a loudspeaker.
func _pier(side: Transform3D, u: float, id: float) -> void:
	var half := PIER.x / 2.0
	var deep := stands_out(side)
	var row := float([wall_a, wall_b, wall_c, wall_d].find(side))
	# Its front and two sides, lit like the wall it stands against.
	for f in [[Vector3(u - half, 0, deep), Vector3(u + half, 0, deep), Vector3.BACK],
			[Vector3(u - half, 0, 0), Vector3(u - half, 0, deep), Vector3.LEFT],
			[Vector3(u + half, 0, deep), Vector3(u + half, 0, 0), Vector3.RIGHT]]:
		var up := Vector3(0, PIER_TOP, 0)
		var a: Vector3 = f[0]
		var b: Vector3 = f[1]
		var far := a.distance_to(b)
		_poly("wall", side, [a, b, b + up, a + up], f[2], Color(0, 0, 0, 1), false,
			[Vector2(u - half, 0), Vector2(u - half + far, 0), Vector2(u - half + far, PIER_TOP), Vector2(u - half, PIER_TOP)], Vector2(id, row))
	_box("matte", side, PAINTED, Vector3(u, PIER_TOP + 0.01, deep / 2.0), Vector3(PIER.x, 0.02, deep))
	if side != wall_a:
		_speaker(side, Vector3(u, 2.52, deep))
	var stretch := Vector2(u - half - 0.05, u + half + 0.05)
	keep_clear[side].append(stretch)
	_taken[side].append(stretch)


func _speaker(side: Transform3D, at: Vector3) -> void:
	_box("matte", side, BLACK, at + Vector3(0, 0, 0.16), Vector3(0.44, 0.27, 0.26))
	_box("matte", side, Color8(0x2a, 0x2c, 0x2e), at + Vector3(0, 0, 0.293), Vector3(0.41, 0.24, 0.006))
	_box("matte", side, BLACK, at + Vector3(0, 0, 0.02), Vector3(0.1, 0.1, 0.06))


func _build_roof() -> void:
	var rise := ridge - WALL_TOP
	var slope := Vector2(width / 2.0, rise).length()
	var up_left := Vector3(0, rise, width / 2.0).normalized()
	var up_right := Vector3(0, rise, -width / 2.0).normalized()
	var left := wall_d * Transform3D(Basis(Vector3.RIGHT, up_left.cross(Vector3.RIGHT), up_left), Vector3(0, WALL_TOP, 0))
	var right := wall_d * Transform3D(Basis(Vector3.LEFT, up_right.cross(Vector3.LEFT), up_right), Vector3(length, WALL_TOP, width))
	var purlins := maxi(3, roundi(slope / 2.0))
	var step := (slope - 0.3) / purlins
	for s in 2:
		var t: Transform3D = [left, right][s]
		_sheet(t, 0.0, 0.0, length, slope, 0.0, SHEETS, 1.0)
		var at: Array[float] = [slope - 0.2]
		for i in purlins:
			at.append(step * (i + 0.3))
		for z in at:
			_roof_box(t, GREY_STEEL, Vector3(length / 2.0, -PURLIN / 2.0, z), Vector3(length, PURLIN, 0.06))
		for i in bays.size() - 1:
			var x0 := bays[i] if s == 0 else length - bays[i + 1]
			var x1 := bays[i + 1] if s == 0 else length - bays[i]
			var mid := (x0 + x1) / 2.0
			# Daylight through the clear sheets, between the purlins.
			for k in range(1, mini(purlins, 5)):
				_box("glow", t, Color(0.93, 0.97, 1.0, 0.135), Vector3(mid, -0.008, step * (k + 0.8)), Vector3(0.95, 0.012, step - 0.1), true)
			# The lamps: 2 m battens along the purlins, and one row on the ridge.
			var rows: Array[float] = [at[1] + 0.03, at[mini(4, at.size() - 1)] + 0.03]
			if width < 14.0:
				rows = [at[mini(2, at.size() - 1)]]
			for z in rows:
				_batten(t * Transform3D(Basis(), Vector3(mid, -PURLIN - 0.05, z)))
			if s == 0:
				_batten(wall_d * Transform3D(Basis(), Vector3(mid, ridge - PURLIN - 0.07, width / 2.0)))
		for i in range(1, bays.size() - 1):
			_frame(t, bays[i] if s == 0 else length - bays[i], slope)
		# Braced in the bay by the stage.
		var x0 := 0.0 if s == 0 else length - bays[1]
		var x1 := bays[1] if s == 0 else length
		for k in 2:
			var z0 := slope * (0.03 + 0.48 * k)
			var z1 := slope * (0.47 + 0.48 * k)
			_bar("roof", t, DARK_GREEN, Vector3(x0, -0.24, z0), Vector3(x1, -0.24, z1), Vector2(0.07, 0.07))
			_bar("roof", t, DARK_GREEN, Vector3(x0, -0.32, z1), Vector3(x1, -0.32, z0), Vector2(0.07, 0.07))
	# Fan heaters under the ridge.
	for i in range(1, bays.size() - 1, 2):
		var t := wall_d * Transform3D(Basis(), Vector3(bays[i] + 1.1, ridge - 0.62, width / 2.0 + 0.7))
		_roof_box(t, PAINTED, Vector3.ZERO, Vector3(0.62, 0.56, 0.6))
		_roof_box(t, Color8(0x3a, 0x3d, 0x3f), Vector3(0.312, 0, 0), Vector3(0.01, 0.44, 0.48))
		_roof_box(t, GREY_STEEL, Vector3(0, 0.42, 0), Vector3(0.05, 0.3, 0.4))
	if width >= 11.0 and length >= 14.0:
		_lighting_rig()


## One side of a portal frame: a deep green I-beam with a haunch down to its pier.
func _frame(t: Transform3D, x: float, slope: float) -> void:
	var under := -PURLIN - RAFTER
	_roof_box(t, DARK_GREEN, Vector3(x, -PURLIN - RAFTER / 2.0, slope / 2.0), Vector3(0.03, RAFTER, slope))
	for y in [-PURLIN - 0.01, under]:
		_roof_box(t, DARK_GREEN, Vector3(x, y, slope / 2.0), Vector3(0.17, 0.02, slope))
	var foot := under - (WALL_TOP + under - PIER_TOP) # down to the pier's top
	var reach := minf(2.4, slope * 0.3)
	for f in [-1.0, 1.0]:
		_poly("roof", t, [Vector3(x + f * 0.015, under, 0), Vector3(x + f * 0.015, foot, 0), Vector3(x + f * 0.015, foot, PIER.y), Vector3(x + f * 0.015, under, reach)],
			Vector3(f, 0, 0), Color(DARK_GREEN, 0.0), true)
	_bar("roof", t, DARK_GREEN, Vector3(x, foot, PIER.y), Vector3(x, under, reach), Vector2(0.17, 0.02))
	_roof_box(t, DARK_GREEN, Vector3(x, foot, PIER.y / 2.0), Vector3(0.2, 0.03, PIER.y))
	_roof_box(t, DARK_GREEN, Vector3(x, (under + foot) / 2.0, PIER.y - 0.02), Vector3(0.17, under - foot, 0.02))


func _batten(t: Transform3D) -> void:
	lamps.append(t)
	_roof_box(t, Color8(0xd8, 0xdb, 0xdb), Vector3(0, 0.02, 0), Vector3(2.0, 0.05, 0.13))
	_box("glow", t, Color(0.97, 0.98, 1.0, 0.8), Vector3(0, -0.02, 0), Vector3(1.96, 0.035, 0.09), true)


## The rectangle of stage lighting over the middle, and the short one by the sign.
func _lighting_rig() -> void:
	var y := ridge - 1.25
	var near := length * 0.18
	var far := near + minf(8.5, length * 0.3)
	var half := minf(2.8, width * 0.16)
	var mid := width / 2.0
	var corner := [Vector3(near, y, mid - half), Vector3(far, y, mid - half), Vector3(far, y, mid + half), Vector3(near, y, mid + half)]
	for i in 4:
		_truss(corner[i], corner[(i + 1) % 4], 0.3)
		_bar("metal", wall_d, SILVER, corner[i] + Vector3(0, 0.13, 0), Vector3(corner[i].x, _roof_at(corner[i].z) - 0.1, corner[i].z), Vector2(0.012, 0.012), true)
	for i in 9:
		var at := Vector3(near, y - 0.32, mid + half * (i - 4) / 4.6)
		if i % 3 == 1:
			_flood(at)
		else:
			_can(at, SILVER if i % 2 == 0 else BLACK, Vector3(0.8, -0.9, (4 - i) * 0.06))
	for i in 4:
		_can(Vector3(far, y - 0.32, mid + half * (i - 1.5) / 2.0), BLACK, Vector3(-0.7, -0.9, 0))
	for s in [-1.0, 1.0]:
		for x in [0.12, 0.75, 0.93]:
			_moving_head(Vector3(lerpf(near, far, x), y - 0.2, mid + s * half))
	# The three spotlights pointing at the sign.
	var at := Vector3(1.0, ridge - 0.85, mid + 0.1)
	_truss(at - Vector3(0, 0, 1.45), at + Vector3(0, 0, 1.45), 0.2)
	for i in 3:
		_can(at + Vector3(0, -0.26, (i - 1) * 0.24), BLACK, Vector3(-0.7, -0.6, 0), 0.7)
	for s in [-1.0, 1.0]:
		_bar("roof", wall_d, DARK_GREEN, at + Vector3(0, 0.1, s * 0.8), Vector3(at.x, ridge - 0.15, at.z + s * 0.8), Vector2(0.05, 0.05))


## Three tubes laced together, from a to b (in wall_d's frame), this wide.
func _truss(a: Vector3, b: Vector3, wide: float) -> void:
	var along := (b - a).normalized()
	var across := along.cross(Vector3.UP) * (wide / 2.0)
	var tops := [a + across + Vector3(0, wide / 2.0, 0), a - across + Vector3(0, wide / 2.0, 0), a - Vector3(0, wide / 2.0, 0)]
	var far := a.distance_to(b)
	for p: Vector3 in tops:
		_bar("metal", wall_d, SILVER, p, p + along * far, Vector2(0.04, 0.04), true)
	var n := maxi(1, roundi(far / (wide * 1.25)))
	for i in n:
		for k in 3:
			var p: Vector3 = tops[k] + along * (far * i / n)
			var q: Vector3 = tops[(k + 1) % 3] + along * (far * (i + 1) / n)
			_bar("metal", wall_d, SILVER, p, q, Vector2(0.017, 0.017), true)


## A stage lamp hanging at a point in wall_d's frame, shining along aim.
func _can(at: Vector3, colour: Color, aim: Vector3, size := 1.0) -> void:
	var up := -aim.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var turn := Basis(side, up, side.cross(up))
	var mat := "satin" if colour == BLACK else "metal"
	_add(mat, wall_d * Transform3D(turn * Basis.from_scale(Vector3(0.1, 0.3, 0.1) * size), at), _shapes.disc, colour, true)
	_add("satin", wall_d * Transform3D(turn * Basis.from_scale(Vector3(0.085, 0.01, 0.085) * size), at - up * 0.151 * size), _shapes.disc, Color8(0x50, 0x54, 0x58), true)
	_bar("satin", wall_d, BLACK, at, at + Vector3(0, 0.22, 0) * size, Vector2(0.03, 0.03), true)


func _flood(at: Vector3) -> void:
	_box("satin", wall_d, BLACK, at, Vector3(0.12, 0.24, 0.3), true)
	_box("satin", wall_d, Color8(0x62, 0x66, 0x6a), at + Vector3(0.062, 0, 0), Vector3(0.006, 0.2, 0.26), true)
	_bar("satin", wall_d, BLACK, at, at + Vector3(0, 0.22, 0), Vector2(0.03, 0.03), true)


func _moving_head(at: Vector3) -> void:
	_box("satin", wall_d, BLACK, at, Vector3(0.24, 0.1, 0.24), true)
	for s in [-0.11, 0.11]:
		_box("satin", wall_d, BLACK, at + Vector3(0, -0.17, s), Vector3(0.09, 0.26, 0.03), true)
	_can(at + Vector3(0, -0.24, 0), BLACK, Vector3(0.3, -1, 0.2), 0.8)


# --- What's on the walls -------------------------------------------------------

## Whether there's room for something this wide with its middle at u, keeping the
## place if so. door: nothing can stand in front of it.
func _room(side: Transform3D, u: float, wide: float, door := false) -> bool:
	var long := width if side in [wall_a, wall_c] else length
	var z := Vector2(u - wide / 2.0, u + wide / 2.0)
	if z.x < 0.15 or z.y > long - 0.15:
		return false
	for t: Vector2 in _taken[side]:
		if z.y > t.x and z.x < t.y:
			return false
	_taken[side].append(z)
	(keep_clear if door else no_boards)[side].append(z)
	return true


## Which of the real hall's bays each of this one's is.
func _kind(i: int) -> int:
	var last := bays.size() - 2
	if i == last:
		return 4
	return i if i < 4 else (2 if i % 2 == 0 else 3)


## Far end: the toilets, the stairs, the main doors, notices and the kitchen.
func _build_wall_a() -> void:
	var a := wall_a
	var mid := width / 2.0
	if _room(a, 1.39, 1.0, true):
		_doorway(a, 1.39, 0.95)
		_plate(a, 1.39, 0.34)
	if _room(a, 5.48, 1.0, true):
		_plain_door(a, 5.48, 0.93, OAK, true)
		_plate(a, 5.48, 0.46)
	if _room(a, 6.65, 1.1, true):
		_doorway(a, 6.65, 1.02)
		_plate(a, 6.65, 0.62)
	if _room(a, mid - 2.85, 3.9):
		_stairs(a, mid - 4.75, mid - 0.9)
	if _room(a, mid + 1.3, 2.0, true):
		_oak_doors(a, mid + 1.3)
		_exit_box(a, mid + 1.3, 2.42)
		_extinguisher(a, mid + 2.7)
	# A hatch into the loft, and the clock under it.
	if width > 14.0:
		_box("matte", a, PAINTED, Vector3(mid - 0.35, 3.75, 0.03), Vector3(0.95, 1.0, 0.06))
		_box("oak", a, OAK.darkened(0.25), Vector3(mid - 0.35, 3.75, 0.05), Vector3(0.7, 0.86, 0.05))
		_box("matte", a, BLACK, Vector3(mid - 0.35, 2.75, 0.03), Vector3(0.44, 0.17, 0.06))
		for x in [-0.13, -0.05, 0.05, 0.13]:
			_box("glow", a, Color(1.0, 0.1, 0.06, 0.2), Vector3(mid - 0.35 + x, 2.75, 0.062), Vector3(0.045, 0.09, 0.004))
	if _room(a, mid + 3.55, 0.6):
		_box("satin", a, STAINLESS, Vector3(mid + 3.55, 1.6, 0.012), Vector3(0.5, 0.7, 0.024))
		_box("matte", a, WHITE, Vector3(mid + 3.55, 1.6, 0.015), Vector3(0.45, 0.65, 0.024))
	if _room(a, mid + 4.75, 1.3):
		_noticeboard(a, mid + 4.75)
	if _room(a, width - 1.15, 1.0, true):
		_plain_door(a, width - 1.15, 0.93, OAK, true)
	if _room(a, width - 2.25, 1.1, true):
		_doorway(a, width - 2.25, 1.02)
	_heater(a, width * 0.31)
	_heater(a, width * 0.86)

	# Bare concrete along this end, either side of the carpet to the doors.
	var deep := minf(4.1, length - bays[bays.size() - 2] - 0.2)
	for span in [Vector2(0.0, mid + 0.1), Vector2(mid + 2.9, width)]:
		if span.y - span.x > 1.0:
			var p: Vector3 = a * Vector3(span.x, 0, 0)
			var q: Vector3 = a * Vector3(span.y, 0, deep)
			bare.append(Rect2(p.x, p.z, 0, 0).expand(Vector2(q.x, q.z)))
	if width > 8.0:
		_box("matte", a, Color8(0x16, 0x18, 0x1a), Vector3(mid + 1.3, 0.003, 0.95), Vector3(2.1, 0.012, 1.5))


## The drivers' right: windows on to the field, and two glazed doors.
func _build_wall_b() -> void:
	for i in bays.size() - 1:
		var size := bays[i + 1] - bays[i]
		var at := func(part: float) -> float: return length - (bays[i] + size * part)
		match _kind(i):
			0:
				for part in [0.348, 0.713]:
					_window(wall_b, at.call(part))
			1:
				_glazed_door(wall_b, at.call(0.489))
			2:
				for part in [0.277, 0.653]:
					_window(wall_b, at.call(part))
			3:
				for part in [0.269, 0.705]:
					_window(wall_b, at.call(part))
			4:
				_glazed_door(wall_b, at.call(0.52))
		_heater(wall_b, at.call(0.5))
		for part in [0.2, 0.85]:
			_disc(wall_b, PLASTIC, Vector3(at.call(part), 0.42, 0.0), 0.05, 0.03)


## Behind the drivers: the stage curtain under its rail, the sign and the fire doors.
func _build_wall_c() -> void:
	var c := wall_c
	var mid := width / 2.0
	var pier := minf(4.3, width * 0.17)
	for u in [pier, width - pier]:
		_pier(c, u, 2.0)
		_box("matte", c, DARK_GREEN, Vector3(u, PIER_TOP + (_roof_at(u) - PIER_TOP) / 2.0, 0.09), Vector3(0.17, _roof_at(u) - PIER_TOP, 0.18))
	_box("matte", c, DARK_GREEN, Vector3(mid, 2.82, 0.1), Vector3(width - 2.0 * pier, 0.12, 0.2))
	var half := minf(4.28, width * 0.167)
	_curtain(c, mid - half, mid + half, 0.04, 2.76, 0.16)
	no_boards[c].append(Vector2(mid - half, mid + half))
	_taken[c].append(Vector2(mid - half, mid + half))
	var big := minf(1.0, width / 14.0)
	_sign(Vector3(mid - 0.2, ridge - 1.79, 0.24), Vector2(2.05, 1.3) * big)
	# (this wall's left is the drivers' right)
	if _room(c, 2.53, 1.7, true):
		_fire_doors(c, 2.53, 1.58)
		_exit_box(c, 2.53, 2.32)
		_extinguisher(c, 3.62)
	if width > 18.0:
		_disc(c, OAK.darkened(0.15), Vector3(pier + 1.75, 0.5, 0.0), 0.16, 0.02, "satin")


## The drivers' left: store doors, the mirror behind its curtain and folding panels.
func _build_wall_d(_track, _track_length: float, _track_width: float) -> void:
	for i in bays.size() - 1:
		var size := bays[i + 1] - bays[i]
		var at := func(part: float) -> float: return bays[i] + size * part
		match _kind(i):
			0:
				if _room(wall_d, at.call(0.577), 1.1, true):
					_plain_door(wall_d, at.call(0.577), 0.96, PAINTED.darkened(0.05), false)
					_extinguisher(wall_d, at.call(0.577) + 0.95)
			1:
				var wide := minf(5.3, size - 0.8)
				if wide > 1.5 and _room(wall_d, at.call(0.5), wide):
					var from: float = at.call(0.5) - wide / 2.0
					_curtain(wall_d, from, from + wide, 0.05, 2.62, 0.07)
					_box("matte", wall_d, DARK_GREEN, Vector3(from + wide / 2.0, 2.66, 0.06), Vector3(wide + 0.1, 0.07, 0.12))
					_panels(wall_d, from, from + wide)
			2:
				if _room(wall_d, at.call(0.534), 1.2, true):
					_plain_door(wall_d, at.call(0.534), 1.05, PAINTED.darkened(0.05), false)
			4:
				if _room(wall_d, at.call(0.62), 1.6, true):
					_fire_doors(wall_d, at.call(0.62), 1.4)
					_exit_box(wall_d, at.call(0.62), 2.32)
					_extinguisher(wall_d, at.call(0.62) + 1.0)
					if size > 3.5 and gaps.d >= 1.0:
						for k in 3:
							_chairs(wall_d, at.call(0.62) - 1.25 - k * 0.66, 13 - k * 3)
						keep_clear[wall_d].append(Vector2(at.call(0.62) - 2.95, at.call(0.62) - 0.8))
		if _kind(i) != 1:
			_heater(wall_d, at.call(0.5))


func _frame_round(side: Transform3D, u: float, wide: float, colour: Color, mat := "satin", top := HEAD) -> void:
	for s in [-1.0, 1.0]:
		_box(mat, side, colour, Vector3(u + s * (wide / 2.0 - 0.025), top / 2.0, 0.03), Vector3(0.05, top, 0.06))
	_box(mat, side, colour, Vector3(u, top - 0.025, 0.03), Vector3(wide - 0.1, 0.05, 0.06))


func _plain_door(side: Transform3D, u: float, wide: float, colour: Color, oak: bool) -> void:
	var mat := "oak" if oak else "satin"
	_frame_round(side, u, wide, OAK.lightened(0.1) if oak else PAINTED, mat)
	_box("matte", side, BLACK, Vector3(u, HEAD / 2.0, 0.01), Vector3(wide - 0.1, HEAD - 0.05, 0.02))
	_box(mat, side, colour, Vector3(u, 0.99, 0.02), Vector3(wide - 0.115, 1.95, 0.03))
	_box("metal", side, STAINLESS, Vector3(u - wide / 2.0 + 0.13, 1.0, 0.04), Vector3(0.04, 0.18, 0.012))
	_box("metal", side, STAINLESS, Vector3(u - wide / 2.0 + 0.18, 1.02, 0.075), Vector3(0.13, 0.02, 0.02))
	if oak:
		_disc(side, Color8(0x25, 0x4f, 0xa0), Vector3(u - wide / 2.0 + 0.16, 1.5, 0.035), 0.035, 0.004)


## An opening with a passage beyond: a dark one with a paler floor.
func _doorway(side: Transform3D, u: float, wide: float) -> void:
	_frame_round(side, u, wide, OAK, "oak")
	_box("matte", side, Color8(0x3d, 0x3c, 0x39), Vector3(u, HEAD / 2.0, 0.005), Vector3(wide - 0.1, HEAD - 0.05, 0.01))
	_box("matte", side, Color8(0x1b, 0x1c, 0x1d), Vector3(u, 0.13, 0.008), Vector3(wide - 0.1, 0.26, 0.01))
	_box("oak", side, OAK.darkened(0.3), Vector3(u + wide / 2.0 - 0.13, 0.99, 0.008), Vector3(0.16, 1.93, 0.014))


## The small dark name plate over a door.
func _plate(side: Transform3D, u: float, wide: float) -> void:
	_box("satin", side, Color8(0x3b, 0x33, 0x25), Vector3(u, HEAD + 0.13, 0.012), Vector3(wide, 0.13, 0.024))
	for i in 3:
		_box("matte", side, Color8(0xb9, 0xa8, 0x7c), Vector3(u + (i - 1) * wide * 0.27, HEAD + 0.13, 0.014), Vector3(wide * 0.14, 0.07, 0.024))


## The main doors: a pair in oak, each with a window high up, plates and notices.
func _oak_doors(side: Transform3D, u: float) -> void:
	const W := 1.92
	_frame_round(side, u, W, OAK.lightened(0.1), "oak")
	_box("matte", side, BLACK, Vector3(u, HEAD / 2.0, 0.01), Vector3(W - 0.1, HEAD - 0.05, 0.02))
	for s in [-1.0, 1.0]:
		var cu: float = u + s * 0.455
		_box("oak", side, OAK, Vector3(cu, 0.99, 0.02), Vector3(0.895, 1.95, 0.03))
		_box("oak", side, OAK.lightened(0.15), Vector3(cu + s * 0.03, 1.55, 0.026), Vector3(0.42, 0.52, 0.03))
		_box("satin", side, Color8(0x4b, 0x5a, 0x66), Vector3(cu + s * 0.03, 1.55, 0.03), Vector3(0.36, 0.46, 0.03))
		_box("matte", side, WHITE, Vector3(cu + s * 0.03, 1.17, 0.022), Vector3(0.32, 0.21, 0.03))
		_box("metal", side, STAINLESS, Vector3(u + s * 0.09, 1.02, 0.03), Vector3(0.075, 0.4, 0.016))
		_disc(side, Color8(0x25, 0x4f, 0xa0), Vector3(u + s * 0.1, 1.36, 0.035), 0.035, 0.004)


## White steel fire doors with a push bar.
func _fire_doors(side: Transform3D, u: float, wide: float) -> void:
	_frame_round(side, u, wide, PAINTED)
	_box("matte", side, Color8(0x55, 0x57, 0x57), Vector3(u, HEAD / 2.0, 0.01), Vector3(wide - 0.1, HEAD - 0.05, 0.02))
	for s in [-1.0, 1.0]:
		var leaf := wide / 2.0 - 0.06
		_box("satin", side, PAINTED.darkened(0.03), Vector3(u + s * (leaf / 2.0 + 0.004), 0.99, 0.02), Vector3(leaf, 1.95, 0.03))
		_box("metal", side, STAINLESS, Vector3(u + s * (leaf / 2.0 + 0.004), 1.02, 0.09), Vector3(leaf - 0.12, 0.035, 0.03))
		_box("metal", side, STAINLESS.darkened(0.3), Vector3(u + s * 0.08, 1.02, 0.06), Vector3(0.06, 0.12, 0.06))
	_box("matte", side, GREEN, Vector3(u + wide * 0.25, 1.17, 0.037), Vector3(0.36, 0.06, 0.004))


## A white sash window on to the field outside.
func _window(side: Transform3D, u: float) -> void:
	const W := 1.1
	const LOW := 0.97
	const HIGH := 2.7
	if not _room(side, u, W + 0.1):
		return
	var y := (LOW + HIGH) / 2.0
	var h := HIGH - LOW
	_view(side, Rect2(u - W / 2.0, LOW, W, h), 0.004, 1.0)
	for s in [-1.0, 1.0]:
		_box("satin", side, WHITE, Vector3(u + s * (W / 2.0 - 0.035), y, 0.02), Vector3(0.07, h, 0.05))
		_box("satin", side, WHITE, Vector3(u, y + s * (h / 2.0 - 0.035), 0.02), Vector3(W, 0.07, 0.05))
	_box("satin", side, WHITE, Vector3(u, y - 0.04, 0.025), Vector3(W, 0.08, 0.05))
	_box("matte", side, PAINTED, Vector3(u, LOW - 0.02, 0.06), Vector3(W + 0.1, 0.035, 0.12))


## A dark framed glass door to the outside, only at this hall: seven tenths of it
## is the door, which opens outwards, and the narrow part nearest the stage is fixed.
func _glazed_door(side: Transform3D, u: float) -> void:
	const W := 1.57
	const DOOR := 0.7
	if not _room(side, u, W + 0.1, true):
		return
	var frame := Color8(0x38, 0x33, 0x33)
	_view(side, Rect2(u - W / 2.0, 0.0, W, HEAD), 0.004, 0.55)
	_frame_round(side, u, W, frame)
	var from := u - W / 2.0 + 0.03
	var to := u + W / 2.0 - 0.03
	var split := u - W / 2.0 + W * DOOR
	# (the door sits a little further out than the fixed part)
	for part in [[from, split - 0.004, 0.016], [split + 0.004, to, 0.026]]:
		var mid: float = (part[0] + part[1]) / 2.0
		var wide: float = part[1] - part[0]
		for x in [part[0] + 0.045, part[1] - 0.045]:
			_box("satin", side, frame, Vector3(x, HEAD / 2.0, part[2]), Vector3(0.09, HEAD - 0.06, 0.04))
		for y in [0.075, 0.87, HEAD - 0.075]:
			_box("satin", side, frame, Vector3(mid, y, part[2] - 0.002), Vector3(wide, 0.09, 0.036))
	_box("matte", side, Color8(0x0c, 0x0c, 0x0d), Vector3(split, HEAD / 2.0, 0.018), Vector3(0.01, HEAD - 0.06, 0.03))
	# Its handle, by the join, and hinges on the other side.
	_box("metal", side, STAINLESS, Vector3(split - 0.05, 1.02, 0.04), Vector3(0.035, 0.22, 0.012))
	_box("metal", side, STAINLESS, Vector3(split - 0.1, 1.05, 0.07), Vector3(0.13, 0.022, 0.022))
	for y in [0.25, 1.0, HEAD - 0.25]:
		_box("satin", side, frame.darkened(0.3), Vector3(from, y, 0.036), Vector3(0.025, 0.1, 0.02))
	_exit_box(side, u, 2.3)


func _view(side: Transform3D, r: Rect2, z: float, dim: float) -> void:
	_poly("view", side, [Vector3(r.position.x, r.position.y, z), Vector3(r.end.x, r.position.y, z), Vector3(r.end.x, r.end.y, z), Vector3(r.position.x, r.end.y, z)],
		Vector3.BACK, Color(1, 1, 1, dim), false)


## A pleated curtain from u0 to u1, standing z off the wall, with a dark hem.
func _curtain(side: Transform3D, u0: float, u1: float, low: float, high: float, z: float, cloth := CURTAIN, hem := 0.12) -> void:
	const PLEAT := 0.17
	const STEPS := 6
	var n := maxi(1, roundi((u1 - u0) / PLEAT)) * STEPS
	var b := _batch("matte", false)
	var first: int = b.verts.size()
	for i in n + 1:
		var a := TAU * i / STEPS + 0.5 * sin(i * 0.61)
		var fold := cos(a)
		var u := u0 + (u1 - u0) * i / n
		var at := z + 0.035 * fold
		var normal := (side.basis * Vector3(0.75 * sin(a), 0, 1)).normalized()
		var shade := 0.62 + 0.38 * (fold * 0.5 + 0.5)
		for v in [[low, hem], [low + 0.07, hem], [low + 0.07, 1.0], [high, 0.9]]:
			var c: Color = cloth * (shade * float(v[1]))
			b.verts.append(side * Vector3(u, v[0], at))
			b.normals.append(normal)
			b.colours.append(Color(c, 1.0))
			b.uvs.append(Vector2(u, v[0]))
			b.uv2s.append(Vector2.ZERO)
	for i in n:
		for k in [0, 2]:
			var p: int = first + i * 4 + k
			for v in [p, p + 1, p + 5, p, p + 5, p + 4]:
				b.indices.append(v)


## The row of dark teal folding panels standing in front of the mirror, and the
## cream rail along them.
func _panels(side: Transform3D, u0: float, u1: float) -> void:
	var n := maxi(1, roundi((u1 - u0) / 1.05))
	var w := (u1 - u0) / n
	for i in n:
		var u := u0 + (i + 0.5) * w
		_box("matte", side, PANEL, Vector3(u, 0.95, 0.22), Vector3(w - 0.03, 1.72, 0.04))
		_box("satin", side, Color8(0x10, 0x2a, 0x2d), Vector3(u, 1.82, 0.22), Vector3(w - 0.01, 0.03, 0.05))
	for y in [0.18, 0.36]:
		_box("satin", side, Color8(0xd6, 0xcf, 0xb6), Vector3((u0 + u1) / 2.0, y, 0.33), Vector3(u1 - u0, 0.07, 0.04))


func _sign(at: Vector3, size: Vector2) -> void:
	var b := _batch("sign", false)
	const N := 48
	for face in [[0.0, 1.0], [-0.03, 1.02]]: # the board, and its edge behind it
		if face[0] < 0.0:
			_add("satin", wall_c * Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(size.x / 2.0, 0.03, size.y / 2.0) * 1.0), at + Vector3(0, 0, -0.016)), _shapes.disc, DARK_GREEN, false)
			continue
		var first: int = b.verts.size()
		for i in N:
			var a := -TAU * i / N
			b.verts.append(wall_c * (at + Vector3(cos(a) * size.x / 2.0, sin(a) * size.y / 2.0, 0.001)))
			b.normals.append(wall_c.basis.z)
			b.colours.append(Color.WHITE)
			b.uvs.append(Vector2(0.5 + cos(a) * 0.5, 0.5 - sin(a) * 0.5))
			b.uv2s.append(Vector2.ZERO)
		for i in range(1, N - 1):
			for v in [0, i, i + 1]:
				b.indices.append(first + v)


## The boxed-in stairs: a low grey wall, then one going up to the right.
func _stairs(side: Transform3D, u0: float, u1: float) -> void:
	const Z := 0.12
	var grey := Color8(0xc9, 0xcb, 0xc8)
	var flat := u0 + 1.0
	var pts := [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 3.35), Vector2(flat, 1.18), Vector2(u0, 1.18)]
	_poly("matte", side, pts.map(func(p: Vector2) -> Vector3: return Vector3(p.x, p.y, Z)), Vector3.BACK, grey, false)
	for e in [[pts[3], pts[2]], [pts[4], pts[3]]]:
		_bar("matte", side, WHITE, Vector3(e[0].x, e[0].y, Z / 2.0), Vector3(e[1].x, e[1].y, Z / 2.0), Vector2(0.05, Z + 0.04))
	for u in [u0, u1]:
		var h := 1.18 if u == u0 else 3.35
		_box("matte", side, grey, Vector3(u, h / 2.0, Z / 2.0), Vector3(0.01, h, Z))
	# The wooden board that leans there.
	_box("oak", side, OAK.darkened(0.2), Vector3(flat + 0.9, 0.3, Z + 0.05), Vector3(1.5, 0.6, 0.04))


func _noticeboard(side: Transform3D, u: float) -> void:
	_box("satin", side, BLACK, Vector3(u, 1.6, 0.012), Vector3(1.2, 1.02, 0.024))
	_box("satin", side, WHITE, Vector3(u, 1.6, 0.016), Vector3(1.14, 0.96, 0.024))
	var papers := [[-0.4, 0.28, 0.2, 0.28, WHITE], [-0.15, 0.3, 0.2, 0.26, Color8(0x9d, 0xc7, 0xe0)], [0.12, 0.27, 0.22, 0.3, WHITE],
		[0.4, 0.3, 0.2, 0.2, Color8(0xf0, 0xd8, 0x70)], [-0.35, -0.12, 0.28, 0.2, WHITE], [0.02, -0.15, 0.2, 0.28, Color8(0xb8, 0xd8, 0xa8)], [0.35, -0.1, 0.26, 0.36, WHITE]]
	for p in papers:
		_box("matte", side, (p[4] as Color).darkened(0.06), Vector3(u + p[0], 1.6 + p[1], 0.03), Vector3(p[2], p[3], 0.003))


func _exit_box(side: Transform3D, u: float, y: float) -> void:
	_box("matte", side, WHITE, Vector3(u, y, 0.025), Vector3(0.44, 0.19, 0.05))
	_box("glow", side, Color(0.03, 0.5, 0.28, 0.12), Vector3(u, y, 0.051), Vector3(0.41, 0.16, 0.004))
	var white := Color(0.95, 1.0, 1.0, 0.13)
	_running_man(side, Vector2(u - 0.1, y), 0.12, white, "glow", 0.055)
	_arrow(side, Vector2(u + 0.05, y), 0.1, white, "glow", 0.055)


func _extinguisher(side: Transform3D, u: float) -> void:
	_add("satin", side * Transform3D(Basis.from_scale(Vector3(0.075, 0.42, 0.075)), Vector3(u, 0.72, 0.09)), _shapes.disc, RED, false)
	_box("satin", side, BLACK, Vector3(u, 0.98, 0.09), Vector3(0.05, 0.1, 0.09))
	_bar("satin", side, BLACK, Vector3(u + 0.03, 0.98, 0.1), Vector3(u + 0.09, 0.62, 0.12), Vector2(0.02, 0.02))
	_box("matte", side, RED, Vector3(u, 1.36, 0.004), Vector3(0.1, 0.17, 0.008))
	_box("matte", side, Color8(0x22, 0x4c, 0xa0), Vector3(u, 1.53, 0.004), Vector3(0.1, 0.12, 0.008))


## The long grey radiant heaters high on the walls, with their cable.
func _heater(side: Transform3D, u: float) -> void:
	_box("satin", side, Color8(0xa9, 0xac, 0xac), Vector3(u, 3.12, 0.12), Vector3(1.25, 0.07, 0.12))
	for s in [-0.45, 0.45]:
		_box("matte", side, Color8(0x8a, 0x8c, 0x8c), Vector3(u + s, 3.14, 0.05), Vector3(0.03, 0.05, 0.1))
	_bar("matte", side, Color8(0x9a, 0x9a, 0x94), Vector3(u + 0.6, 3.1, 0.01), Vector3(u + 0.8, WALL_TOP, 0.01), Vector2(0.015, 0.015))


## A stack of green plastic garden chairs, this many high, backs to the wall.
func _chairs(side: Transform3D, u: float, count: int) -> void:
	for k in count:
		var y := 0.42 + k * 0.055
		var shade := CHAIR.lightened(0.05) if k % 2 == 0 else CHAIR.darkened(0.12)
		_box("satin", side, shade, Vector3(u, y, 0.45), Vector3(0.5, 0.025, 0.44))
		for s in [-1.0, 1.0]:
			_box("satin", side, shade, Vector3(u + s * 0.26, y + 0.2, 0.47), Vector3(0.05, 0.025, 0.42))
	var top := 0.42 + (count - 1) * 0.055
	for s in [-1.0, 1.0]:
		for z in [0.27, 0.64]:
			_box("satin", side, CHAIR.darkened(0.1), Vector3(u + s * 0.25, (top + 0.2) / 2.0, z), Vector3(0.05, top + 0.2, 0.05))
	for k in 5:
		_box("satin", side, CHAIR, Vector3(u + (k - 2) * 0.1, top / 2.0 + 0.45, 0.22), Vector3(0.06, top - 0.05, 0.03))
	_box("satin", side, CHAIR, Vector3(u, top + 0.44, 0.21), Vector3(0.46, 0.06, 0.035))


## A flat patch through these points, seen from the side its normal points to.
func _poly(mat: String, side: Transform3D, pts: Array, normal: Vector3, colour: Color, roof: bool, uvs: Array = [], uv2 := Vector2.ZERO) -> void:
	var b := _batch(mat, roof)
	var first: int = b.verts.size()
	for i in pts.size():
		b.verts.append(side * (pts[i] as Vector3))
		b.normals.append((side.basis * normal).normalized())
		b.colours.append(colour)
		b.uvs.append(uvs[i] if not uvs.is_empty() else Vector2(pts[i].x, pts[i].y))
		b.uv2s.append(uv2)
	# Front faces go clockwise.
	var flip: bool = (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(normal) > 0.0
	for i in range(1, pts.size() - 1):
		for v in ([0, i + 1, i] if flip else [0, i, i + 1]):
			b.indices.append(first + v)

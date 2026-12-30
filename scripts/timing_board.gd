## The timing board in a corner of an indoor hall, turned to face the drivers (see
## HallBoards.corner_spot): a tall LED board like the clubs', with the time, round,
## heat, leader's laps and the cars in first to tenth place. It stands on a
## tripod, as the clubs' does (Joe's photo), and shows what the race information board does.
##
## Its front is a picture (tools/make_timing_board.py). The LEDs are one mesh whose
## texture coordinates point each segment at its digit's column and its own row in a
## little texture, so lighting a number only changes that. The website's is
## components/drive/timingBoard.ts: keep the same.
extends Node3D

const HallBoards = preload("res://scripts/hall_boards.gd")
const InfoBoard = preload("res://scripts/info_board.gd")

const AMBER := Color(1.0, 0.62, 0.03)
const RED := Color(1.0, 0.07, 0.05)
const COLUMNS := 32
const COLON := 31
## The front, in pixels from its top left (as the picture's drawn).
const PX := Vector2(500, 1000)
const FEET := 0.95 ## from the floor to its bottom edge
const BLACK := Color(0.035, 0.035, 0.04)
const SILVER := Color(0.62, 0.62, 0.6)

var _image: Image
var _texture: ImageTexture
var _shown := "?"


## Where each digit is: [x, y, height], in the order of digits().
static func places() -> Array:
	var out := [[40, 220, 90], [97, 56, 100], [173, 56, 100], [277, 56, 100], [353, 56, 100], [344, 220, 90], [410, 220, 90], [186, 365, 100], [258, 365, 100]]
	for i in 10:
		out.append([32 + 94 * (i % 5), 612 + 185 * (i / 5), 108])
	return out


## Round, time, heat, laps, then the last figure of each car's number (car 10 is 0).
static func digits(state: Dictionary) -> String:
	var all := InfoBoard.text(state)
	var out := all.left(9)
	for i in 10:
		out += all[10 + 2 * i]
	return out


static func _colour(column: int) -> Color:
	return AMBER if column in [1, 2, 3, 4, 7, 8, 9, 10, 11, COLON] else RED


func build() -> void:
	var size := HallBoards.TIMING
	var middle := FEET + size.y / 2.0
	var case := SurfaceTool.new()
	case.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(case, Vector3(0, middle, -0.03), Vector3(size.x, size.y, 0.058), SILVER)
	# The tripod, behind it: a post, a bar under the board and three legs with their braces.
	const BACK := -HallBoards.TRIPOD_BACK
	_rod(case, Vector3(0, 0.3, BACK), Vector3(0, FEET + 0.95, BACK), 0.05)
	_rod(case, Vector3(-size.x / 2.0 - 0.04, FEET - 0.02, -0.05), Vector3(size.x / 2.0 + 0.04, FEET - 0.02, -0.05), 0.045)
	_rod(case, Vector3(0, 0.72, BACK), Vector3(0, 0.84, BACK), 0.085)
	_rod(case, Vector3(0, 0.3, BACK), Vector3(0, 0.38, BACK), 0.075)
	for i in 3:
		var out := Vector3(sin(TAU * i / 3.0), 0, cos(TAU * i / 3.0)) # (one straight ahead)
		var foot := Vector3(0, 0.02, BACK) + out * HallBoards.TRIPOD
		var top := Vector3(0, 0.8, BACK) + out * 0.04
		_rod(case, top, foot, 0.032)
		_rod(case, Vector3(0, 0.34, BACK), top.lerp(foot, 0.55), 0.022)
		_rod(case, foot - Vector3(0, 0.015, 0), foot + Vector3(0, 0.03, 0), 0.05)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.5
	_mesh(case.commit(), paint, Vector3.ZERO)

	var front := StandardMaterial3D.new()
	front.albedo_texture = load("res://assets/textures/timing_board.png")
	front.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	front.roughness = 0.45
	var face := QuadMesh.new()
	face.size = size
	_mesh(face, front, Vector3(0, middle, 0.001))

	_image = Image.create(COLUMNS, 8, false, Image.FORMAT_RGB8)
	_texture = ImageTexture.create_from_image(_image)
	var leds := StandardMaterial3D.new()
	leds.albedo_color = Color(0.03, 0.022, 0.02)
	leds.roughness = 0.4
	leds.emission_enabled = true
	leds.emission = Color.BLACK
	leds.emission_texture = _texture
	leds.emission_energy_multiplier = 1.3
	leds.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	leds.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(_led_mesh(size), leds, Vector3(0, middle, 0.004))
	show_state({})


func _mesh(mesh: Mesh, material: Material, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # (the key light isn't really overhead)
	add_child(mi)


static func _box(st: SurfaceTool, at: Vector3, size: Vector3, colour: Color, turn := Basis()) -> void:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	for i in arrays[Mesh.ARRAY_INDEX]:
		st.set_color(colour)
		st.set_normal(turn * arrays[Mesh.ARRAY_NORMAL][i])
		st.add_vertex(turn * arrays[Mesh.ARRAY_VERTEX][i] + at)


## A square black rod from a to b.
static func _rod(st: SurfaceTool, a: Vector3, b: Vector3, thick: float) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.RIGHT if absf(along.x) < 0.7 else Vector3.UP).normalized()
	var turn := Basis(side, along, side.cross(along))
	_box(st, (a + b) / 2.0, Vector3(thick, a.distance_to(b), thick), BLACK, turn)


## Every segment of every digit, and the clock's colon.
static func _led_mesh(size: Vector2) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var unit := size.x / PX.x
	var put := func(points: Array, column: int, row: int) -> void:
		st.set_normal(Vector3.BACK)
		st.set_uv(Vector2((column + 0.5) / COLUMNS, (row + 0.5) / 8.0))
		for i in range(1, points.size() - 1):
			for p: Vector2 in [points[0], points[i], points[i + 1]]:
				st.add_vertex(Vector3((p.x - PX.x / 2.0) * unit, (PX.y / 2.0 - p.y) * unit, 0))
	var all := places()
	for column in all.size():
		var at := Vector2(all[column][0], all[column][1])
		var h: float = all[column][2]
		var t := h * 0.13
		var x0 := t / 2.0
		var x1 := h * 0.56 - t / 2.0
		var y0 := t / 2.0
		var y1 := h - t / 2.0
		var mid := h / 2.0
		var ends := [[x0, y0, x1, y0], [x1, y0, x1, mid], [x1, mid, x1, y1], [x0, y1, x1, y1], [x0, mid, x0, y1], [x0, y0, x0, mid], [x0, mid, x1, mid]]
		for s in 7:
			var a := at + Vector2(ends[s][0], ends[s][1])
			var b := at + Vector2(ends[s][2], ends[s][3])
			var u := (b - a).normalized()
			var n := Vector2(-u.y, u.x) * t / 2.0
			a += u * t * 0.15
			b -= u * t * 0.15
			var slope := u * t / 2.0
			put.call([a, a + slope + n, b - slope + n, b, b - slope - n, a + slope - n], column, s)
	for y in [86.0, 126.0]:
		put.call([Vector2(246, y - 7), Vector2(260, y - 7), Vector2(260, y + 7), Vector2(246, y + 7)], COLON, 0)
	return st.commit()


## state: as InfoBoard's.
func show_state(state: Dictionary) -> void:
	if _image == null:
		return
	var now := digits(state)
	if now == _shown:
		return
	_shown = now
	_image.fill(Color.BLACK)
	for column in now.length():
		var bits: int = InfoBoard.DIGITS.get(now[column], 0)
		for s in 7:
			if bits & (1 << s):
				_image.set_pixel(column, s, _colour(column))
	if now[1] != " ":
		_image.set_pixel(COLON, 0, AMBER)
	_texture.update(_image)

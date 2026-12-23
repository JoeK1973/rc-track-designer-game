## Snetterton's oil drums where Joe's photos show them, numbered 1 to 10 (1, 4, 8 and 10 can't
## be read there: any would do, he says): the marshals' posts, in place of the scenery's own.
## It's here, not in tracks/, so nobody has to download the tracks again.
## Only what's seen: the two on the islands stand where the scenery's did, so
## track.json's colliders still fit, and the rest are out behind the tyres.
extends RefCounted

const RED := Color(0.42, 0.035, 0.045)
const WHITE := Color(0.72, 0.72, 0.7)
## x, y, number (null for a plain red one; "" for 2, whose number is among the scenery's signs)
## and its radius and height if it's a small one.
const TRACKS := {
	"snetterton": [
		[27.275, 21.105, ""], [39.005, 27.565, "1", 0.2, 0.8],
		[4.6, 32.1, "3"], [3.15, 18.2, "10"], [3.15, 14.9, "4"], [8.9, 2.95, "5"],
		[27.3, 3.0, "6"], [42.35, 3.7, "9"], [49.2, 14.7, "7"], [45.4, 33.0, "8"],
		[3.15, 10.9, null], [4.25, 5.05, null],
	],
}
const SIDES := 20


## The drums as one mesh (null: none here), instead of the scenery's.
## look: where their numbers face, the rostrum.
static func build(name: String, terrain, scenery: Node, look: Vector2) -> MeshInstance3D:
	if not TRACKS.has(name):
		return null
	var own := scenery.find_child("Drums", true, false) as Node3D
	if own != null:
		own.visible = false
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ink := SurfaceTool.new()
	ink.begin(Mesh.PRIMITIVE_TRIANGLES)
	for d: Array in TRACKS[name]:
		var r: float = d[3] if d.size() > 3 else 0.29
		var h: float = d[4] if d.size() > 4 else 0.88
		var at := Vector3(d[0], terrain.height_at(d[0], d[1]) - 0.01, d[1])
		var band: Color = RED if d[2] == null else WHITE
		_ring(st, at, r, 0.0, h * 0.33, RED)
		_ring(st, at, r, h * 0.33, h * 0.67, band)
		_ring(st, at, r, h * 0.67, h, RED)
		for y: float in [0.0, h * 0.33 - 0.01, h * 0.67 - 0.01, h - 0.02]: # (the ribs)
			_ring(st, at, r + 0.012, y, y + 0.02, RED)
			_lid(st, at + Vector3.UP * (y + 0.02), r + 0.012, RED)
		if d[2]:
			_number(ink, d[2], at + Vector3.UP * h * 0.5, r + 0.006, h * 0.27, look - Vector2(d[0], d[1]))
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = false
	paint.roughness = 0.55
	st.set_material(paint)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.02, 0.02, 0.02)
	black.roughness = 0.7
	ink.set_material(black)
	var mi := MeshInstance3D.new()
	mi.name = "TrackDrums"
	mi.mesh = ink.commit(st.commit())
	return mi


static func _ring(st: SurfaceTool, at: Vector3, r: float, y0: float, y1: float, colour: Color) -> void:
	st.set_color(colour)
	for i in SIDES:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / SIDES)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / SIDES)
		for v: Array in [[a, y0], [a, y1], [b, y1], [a, y0], [b, y1], [b, y0]]: # (clockwise from outside)
			st.set_normal(v[0])
			st.add_vertex(at + v[0] * r + Vector3.UP * v[1])


static func _lid(st: SurfaceTool, at: Vector3, r: float, colour: Color) -> void:
	st.set_color(colour)
	st.set_normal(Vector3.UP)
	for i in SIDES:
		st.add_vertex(at)
		st.add_vertex(at + Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / SIDES) * r)
		st.add_vertex(at + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / SIDES) * r)


## A number wrapped round the drum's white band.
static func _number(st: SurfaceTool, text: String, at: Vector3, r: float, tall: float, to: Vector2) -> void:
	var mesh := TextMesh.new()
	mesh.font = load("res://assets/fonts/Rajdhani-Bold.ttf")
	mesh.font_size = 64
	mesh.depth = 0.0
	mesh.curve_step = 4.0
	mesh.text = text
	var box := mesh.get_aabb()
	var k := tall / box.size.y
	var mid := box.get_center()
	var out := Vector3(to.x, 0, to.y).normalized()
	for v in mesh.get_faces():
		var way := out.rotated(Vector3.UP, (v.x - mid.x) * k / r)
		st.set_normal(way)
		st.add_vertex(at + way * r + Vector3.UP * (v.y - mid.y) * k)

## Where the 1:5 cars are refuelled: each outdoor track's pit lane and the box to stop in.
## Kept here, not in tracks/, so nobody has to download the tracks again.
##   lane: down the middle of it, from where it leaves the track to where it's back on it
##   wide: how far either side of that is still the pit lane (m)
##   box: the middle of the box and the way the car faces: [x, y, heading]
##   mechanic: where they stand: [x, y, facing]
extends RefCounted

const UiStyle = preload("res://scripts/ui_style.gd")

const TRACKS := {
	# Behind the wall on the straight, in past the last corner; the box is under the rostrum.
	"cotswold": {
		"lane": [[59.7, 39.35], [57.1, 40.3], [55.1, 41.1], [53.2, 42.5], [51.0, 44.0], [48.8, 44.8], [46.4, 44.97],
			[38.0, 44.38], [29.0, 43.7], [18.4, 42.86], [15.8, 42.55], [13.4, 41.6]],
		"wide": 0.75,
		"box": [38.0, 44.38, -3.0717],
		"mechanic": [37.9, 45.55, -1.5],
	},
}
const LONG := 1.7 # m, the box
const WIDE := 0.8
const LINE := 0.05
const LIFT := 0.006 # m above the ground as it's drawn
const STOPPED := 0.15 # m/s

var lane := PackedVector2Array()
var wide := 0.75
var box := Vector2.ZERO
var heading := 0.0
var mechanic: Array = []


## Null where there's nowhere to refuel (yet), or the lap goes the other way round.
static func open(outdoor):
	if outdoor == null or not TRACKS.has(outdoor.dir.get_file()):
		return null
	if outdoor._layout != null and outdoor._layout.reverse:
		return null
	return (load("res://scripts/pits.gd") as GDScript).new(TRACKS[outdoor.dir.get_file()])


## For a track in the menus.
static func has(track) -> bool:
	if not track is Dictionary or str(track.get("outdoor", "")) == "":
		return false
	return TRACKS.has(str(track.outdoor).get_base_dir().get_file()) and not (track.get("layout") is Dictionary and track.layout.get("reverse", false))


func _init(t: Dictionary) -> void:
	for p in t.lane:
		lane.append(Vector2(p[0], p[1]))
	wide = t.wide
	box = Vector2(t.box[0], t.box[1])
	heading = t.box[2]
	mechanic = t.mechanic


func on_lane(p: Vector2) -> bool:
	for i in lane.size() - 1:
		if Geometry2D.get_closest_point_to_segment(p, lane[i], lane[i + 1]).distance_to(p) <= wide:
			return true
	return false


## The middle of the car in the box, and near enough straight.
func in_box(p: Vector2, facing: float) -> bool:
	var off := (p - box).rotated(-heading)
	return absf(off.x) <= LONG * 0.4 and absf(off.y) <= WIDE * 0.5 and absf(angle_difference(facing, heading)) < 0.6


## The box's paint, the word beside it, and the mechanic's fuel can. drawn: DrawnGround.
func build(terrain, drawn) -> Node3D:
	var node := Node3D.new()
	node.name = "Pits"
	var up := func(v: Vector2) -> Vector3:
		return Vector3(v.x, terrain.height_at(v.x, v.y) + maxf(0.0, drawn.lift(v.x, v.y)) + LIFT, v.y)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.92, 0.7, 0.1)
	paint.roughness = 0.8
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := [Vector2(-LONG, -WIDE) / 2.0, Vector2(LONG, -WIDE) / 2.0, Vector2(LONG, WIDE) / 2.0, Vector2(-LONG, WIDE) / 2.0]
	for k in 4:
		var a: Vector2 = c[k]
		var b: Vector2 = c[(k + 1) % 4]
		var along := (b - a).normalized()
		a -= along * LINE / 2.0
		b += along * LINE / 2.0
		var side := along.orthogonal() * LINE / 2.0
		var n := ceili(a.distance_to(b) / 0.1)
		for i in n:
			var p := a.lerp(b, float(i) / n)
			var q := a.lerp(b, float(i + 1) / n)
			var quad: Array = [p - side, p + side, q + side, q - side].map(func(v: Vector2) -> Vector3: return up.call(box + v.rotated(heading)))
			for m in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.add_vertex(quad[m])
	st.set_material(paint)
	var lines := MeshInstance3D.new()
	lines.mesh = st.commit()
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(lines)
	# The word, to be read from the rostrum's side.
	var word := TextMesh.new()
	word.text = "FUEL"
	word.font = UiStyle.FONT_BOLD
	word.font_size = 40
	word.pixel_size = 0.0075
	word.depth = 0.0
	word.material = paint.duplicate()
	word.material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var text := MeshInstance3D.new()
	text.mesh = word
	text.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var right := Vector3(-sin(mechanic[2]), 0.0, cos(mechanic[2])) # (the mechanic's right hand)
	text.basis = Basis(right, Vector3(cos(mechanic[2]), 0.0, sin(mechanic[2])), Vector3.UP)
	text.position = up.call(box)
	node.add_child(text)
	# The can, by their feet.
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.72, 0.05, 0.04)
	red.roughness = 0.45
	var at := Vector2(mechanic[0], mechanic[1]) + Vector2(right.x, right.z) * 0.42
	var foot := Vector3(at.x, terrain.height_at(at.x, at.y), at.y)
	for part in [[Vector3(0.15, 0.34, 0.25), Vector3(0.0, 0.17, 0.0)], [Vector3(0.025, 0.025, 0.17), Vector3(0.0, 0.395, 0.0)],
			[Vector3(0.025, 0.05, 0.025), Vector3(0.0, 0.36, 0.07)], [Vector3(0.025, 0.05, 0.025), Vector3(0.0, 0.36, -0.07)]]:
		var block := BoxMesh.new()
		block.size = part[0]
		block.material = red
		var mi := MeshInstance3D.new()
		mi.mesh = block
		mi.position = foot + part[1]
		node.add_child(mi)
	return node

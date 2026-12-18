## Tufts of real grass blades on an outdoor track: thick where the grass meets
## the track, a path or a fence (where the mower doesn't reach), and a few
## clumps out on the lawn. Where they may grow comes from
## assets/grass/<track>.png (tools/make_grass_maps.gd), so a track without one
## simply has none. The same tufts in the same places for everyone (seeded by
## the track), so a replay looks as the race did.
##
## Cheap enough for VR: one small mesh (7 blades, 21 triangles) drawn many
## times per 4 m patch of ground, no shadows cast, patches out of reach not
## drawn at all, and the shader thins them out with distance. Detail sets how
## far they reach and how many are drawn; off on Low.
extends Node3D

const MAP_CELL := 0.1
const PATCH := 4.0
const BLADES := 7

## Tufts per square metre, by distance (m) from the grass's edge: the uncut
## strip along the edge, thinning out to the odd clump on the lawn.
const EDGE_DENSITY := 130.0
const EDGE_STRIP := 0.16
const EDGE_FADE := 0.6
const LAWN_DENSITY := 1.3

## Detail level: share of the tufts drawn, and the distances (m) the
## furthest-reaching ones start to go and are gone by. VR is a step lighter.
const LEVELS := {
	"low": [],
	"medium": [0.5, 5.0, 14.0],
	"high": [1.0, 7.0, 22.0],
	"ultra": [1.0, 10.0, 32.0],
}
const VR_LEVELS := {"low": "low", "medium": "low", "high": "medium", "ultra": "high"}

static var _mesh: ArrayMesh
static var _shader: Shader

var _material: ShaderMaterial
var _task := -1
var _result := {}
var _level := "high"
var _in_vr := false
var tuft_count := 0


## Starts growing the tufts for the track in `dir` (its res://tracks/<name>
## folder); they appear a moment later, when worked out. `field` (the track's
## LaneLine) keeps them off the racing surface, whatever the map says.
func build(dir: String, field = null) -> void:
	var name := dir.get_file()
	var map_path := "res://assets/grass/%s.png" % name
	if not ResourceLoader.exists(map_path) and not FileAccess.file_exists(map_path):
		return
	var tex := load(map_path) as Texture2D
	if tex == null:
		return
	var img := tex.get_image()
	if img == null:
		return
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	_material = ShaderMaterial.new()
	if _shader == null:
		_shader = load("res://assets/shaders/grass_tuft.gdshader")
	_material.shader = _shader
	var colours = JSON.parse_string(FileAccess.get_file_as_string("res://assets/grass/colours.json"))
	if colours is Dictionary and colours.get(name) is Array:
		var c: Array = colours[name]
		_material.set_shader_parameter("grass", Color(float(c[0]), float(c[1]), float(c[2])))
	_apply_level()
	var seed := hash(name)
	_task = WorkerThreadPool.add_task(_place.bind(img, seed, field))


## Detail level (GraphicsQuality's) and whether it's the headset.
func set_level(level: String, in_vr: bool) -> void:
	_level = level
	_in_vr = in_vr
	_apply_level()


func _apply_level() -> void:
	var lv: String = VR_LEVELS.get(_level, "low") if _in_vr else _level
	var l: Array = LEVELS.get(lv, [])
	visible = not l.is_empty()
	if _material == null or l.is_empty():
		return
	_material.set_shader_parameter("density", l[0])
	_material.set_shader_parameter("near", l[1])
	_material.set_shader_parameter("far", l[2])
	for c in get_children():
		if c is GeometryInstance3D:
			c.visibility_range_end = l[2] + PATCH * 0.75


func _process(_dt: float) -> void:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_make_patches(_result)
	_result = {}


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## On a worker thread: where each tuft goes, grouped by patch. Each tuft is
## 16 floats: its transform (3 x 4, row by row) and custom data.
func _place(img: Image, seed: int, field = null) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.45
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	var cell_area := MAP_CELL * MAP_CELL
	var patches := {}
	for j in h:
		for i in w:
			var k := (j * w + i) * 3
			var edge_cm := data[k]
			if edge_cm == 0:
				continue
			var d := edge_cm / 100.0
			var x := (i + rng.randf()) * MAP_CELL
			var y := (j + rng.randf()) * MAP_CELL
			var per_m2: float
			var tall: float
			# rank: the edge's tufts reach furthest, the lawn's go first
			var rank_lo := 0.0
			var rank_hi := 1.0
			if d < EDGE_STRIP:
				per_m2 = EDGE_DENSITY
				tall = 1.15
				rank_hi = 0.7
			elif d < EDGE_FADE:
				var f := (d - EDGE_STRIP) / (EDGE_FADE - EDGE_STRIP)
				per_m2 = lerpf(EDGE_DENSITY, LAWN_DENSITY * 2.0, sqrt(f))
				tall = lerpf(1.15, 0.7, f)
				rank_lo = 0.15 * f
				rank_hi = lerpf(0.7, 1.0, f)
			else:
				# clumps here and there, not an even sprinkle
				var n := noise.get_noise_2d(x, y)
				per_m2 = LAWN_DENSITY * clampf(n * 2.2 + 0.4, 0.0, 2.0)
				tall = 0.55 + 0.25 * clampf(n + 0.5, 0.0, 1.0)
				rank_lo = 0.3
			var expect := per_m2 * cell_area
			var count := int(expect) + (1 if rng.randf() < expect - int(expect) else 0)
			if count == 0:
				continue
			var ground := (((data[k + 1] << 8) | data[k + 2]) - 32768) / 1000.0
			for n in count:
				if n > 0:
					x = (i + rng.randf()) * MAP_CELL
					y = (j + rng.randf()) * MAP_CELL
				var size := tall * rng.randf_range(0.75, 1.3)
				var wide := rng.randf_range(0.8, 1.25)
				var yaw := rng.randf() * TAU
				var rank := rng.randf_range(rank_lo, rank_hi)
				var shade := rng.randf_range(-1.0, 1.0)
				var phase := rng.randf() * TAU
				if field != null and field.at(x, y) > 0.0:
					continue
				var b := Basis(Vector3.UP, yaw).scaled(Vector3(wide, size, wide))
				var key := Vector2i(int(floor(x / PATCH)), int(floor(y / PATCH)))
				if not patches.has(key):
					patches[key] = [] # (an Array: grows in place)
				var o := Vector3((key.x + 0.5) * PATCH, 0.0, (key.y + 0.5) * PATCH)
				var p := Vector3(x, ground - 0.004, y) - o
				patches[key].append_array([b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y, b.x.z, b.y.z, b.z.z, p.z,
					rank, shade, phase, 0.0])
	for key in patches:
		patches[key] = PackedFloat32Array(patches[key])
	_result = patches


func _make_patches(patches: Dictionary) -> void:
	if not is_inside_tree():
		return
	var mesh := tuft_mesh()
	tuft_count = 0
	for key: Vector2i in patches:
		var buf: PackedFloat32Array = patches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = buf.size() / 16
		mm.buffer = buf
		tuft_count += mm.instance_count
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3((key.x + 0.5) * PATCH, 0.0, (key.y + 0.5) * PATCH)
		add_child(mi)
	_apply_level()
	print("Grass: %d tufts in %d patches" % [tuft_count, patches.size()])


## One tuft: BLADES blades leaning out from a little clump, each a tapered
## strip bent over towards its tip (two quads' worth and a point: 3 triangles).
## About 6 to 9 cm tall before each tuft's own size.
static func tuft_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var idx := PackedInt32Array()
	for b in BLADES:
		var ang := (b + rng.randf_range(-0.3, 0.3)) / BLADES * TAU
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-out.z, 0.0, out.x)
		var root := out * rng.randf_range(0.002, 0.014)
		var tall := rng.randf_range(0.055, 0.09)
		var lean := rng.randf_range(0.25, 0.55) * tall
		var width := rng.randf_range(0.0035, 0.005)
		# a slight twist, so not every blade shows its edge from one side
		side = side.rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
		var mid := root + out * lean * 0.3 + Vector3(0.0, tall * 0.55, 0.0)
		var tip := root + out * lean + Vector3(0.0, tall, 0.0)
		var n0 := side.cross(mid - root).normalized()
		var n1 := side.cross(tip - mid).normalized()
		var s := verts.size()
		verts.append_array([root - side * width, root + side * width, mid - side * width * 0.75, mid + side * width * 0.75, tip])
		normals.append_array([n0, n0, (n0 + n1).normalized(), (n0 + n1).normalized(), n1])
		colours.append_array([Color(0, 0, 0), Color(0, 0, 0), Color(0.55, 0, 0), Color(0.55, 0, 0), Color(1, 0, 0)])
		idx.append_array([s, s + 1, s + 3, s, s + 3, s + 2, s + 2, s + 3, s + 4])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = idx
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _mesh

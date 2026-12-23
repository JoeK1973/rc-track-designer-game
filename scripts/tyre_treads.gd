## Treads for the tyres round the outdoor tracks that were built smooth (Joe):
## Snetterton's wall, Crystal Palace's chains, Cotswold's loose ones and the
## parked cars' wheels. Ashby's have the tread already, and theirs is used.
## It's here, not in tracks/, so nobody has to download the tracks again.
extends RefCounted

const TREAD := "res://tracks/ashby/ashby_tyre_tread.png"
const SHADER := preload("res://assets/shaders/tyre_tread.gdshader")
const BLOCKS := 6.0 # across the picture
const BLOCK := 0.05 # m, about, round the tyre
## Stacks of rings: how tall each tyre is, where its tread starts and stops up
## it, and blocks to each flat face (as snetterton.py made them).
const RINGS := {"Tyre_wall": [0.185, 0.045, 0.14, 2.0]}
## Cylinders that aren't a car wheel's size: [radius, width] in m.
const SIZES := {"Tyre_chains": [0.15, 0.12], "Caravans": [0.33, 0.11], "Race_control": [0.32, 0.23]}
const WHEEL := [0.31, 0.2]


## Gives a track's scenery its treads. Only the materials change, not the meshes.
static func apply(scenery: Node) -> void:
	var made := {}
	for mi: MeshInstance3D in scenery.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var old := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if old == null or old.albedo_texture != null or not old.resource_name.begins_with("Tyre") or old.resource_name.contains("strap"):
				continue
			var key := "%s/%s" % [mi.name if RINGS.has(String(mi.name)) or SIZES.has(String(mi.name)) else "", old.resource_name]
			if not made.has(key):
				made[key] = _material(String(mi.name), old)
			mi.set_surface_override_material(i, made[key])


static func _material(name: String, old: BaseMaterial3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("tint", old.albedo_color)
	m.set_shader_parameter("rough", old.roughness)
	m.set_shader_parameter("tread", load(TREAD))
	if RINGS.has(name):
		var r: Array = RINGS[name]
		m.set_shader_parameter("stack", Vector3(r[0], r[1], r[2]))
		m.set_shader_parameter("around", r[3] / BLOCKS)
	else:
		var size: Array = SIZES.get(name, WHEEL)
		var circle: float = TAU * size[0]
		m.set_shader_parameter("width", size[1])
		m.set_shader_parameter("around", roundf(circle / BLOCK) / BLOCKS / circle)
	return m

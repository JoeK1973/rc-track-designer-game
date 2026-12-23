## godot --headless --path . --script res://tools/tyres_test.gd
## Every tyre in the outdoor tracks' scenery has a tread.
extends SceneTree
const OutdoorTrack = preload("res://scripts/outdoor_track.gd")
## How many kinds of tyre each has (mesh and colour).
const TYRES := {"ashby": 4, "cmcc": 0, "crystal_palace": 2, "snetterton": 3, "tibshelf": 2, "cotswold": 3}


func _init() -> void:
	var fails := 0
	for name: String in TYRES:
		var scenery: Node3D = OutdoorTrack.open("res://tracks/%s/track.json" % name).scene()
		var found := 0
		var smooth: Array = []
		for mi: MeshInstance3D in scenery.find_children("*", "MeshInstance3D", true, false):
			for i in (mi.mesh.get_surface_count() if mi.mesh != null else 0):
				var own := mi.mesh.surface_get_material(i) as BaseMaterial3D
				if own == null or not own.resource_name.begins_with("Tyre") or own.resource_name.contains("strap"):
					continue
				found += 1
				var laid := mi.get_surface_override_material(i) as ShaderMaterial
				if own.albedo_texture == null and (laid == null or laid.get_shader_parameter("tread") == null):
					smooth.append(mi.name)
		var ok: bool = found == TYRES[name] and smooth.is_empty()
		fails += 0 if ok else 1
		print("%s  %s: %d kinds of tyre, smooth: %s" % ["ok  " if ok else "FAIL", name, found, smooth])
		scenery.free()
	print("%d failed" % fails)
	quit(1 if fails else 0)

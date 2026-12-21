## What the ground is on an outdoor track, for what the cars do to it (dust,
## clippings, tyre marks): GRASS where the grass map (assets/grass/<track>.png)
## has grass off the racing surface, else HARD (tarmac, kerbs, paths).
extends RefCounted

const GRASS := 1
const HARD := 2
const MAP_CELL := 0.1

var _map: Image # the grass map, or null (no grass near the track)
var _field = null # LaneLine: > 0 on the racing surface


## For the outdoor track in `dir`, with its field (LaneLine).
func _init(dir: String, field) -> void:
	_field = field
	var map_path := "res://assets/grass/%s.png" % dir.get_file()
	if ResourceLoader.exists(map_path):
		var tex := load(map_path) as Texture2D
		if tex != null:
			_map = tex.get_image()
			if _map != null:
				if _map.is_compressed():
					_map.decompress()
				_map.convert(Image.FORMAT_RGB8)


## GRASS or HARD at x, z (the track frame's x, y). Safe from any thread.
func at(x: float, z: float) -> int:
	if _field != null and _field.is_built and _field.at(x, z) > 0.0:
		return HARD
	if _map == null:
		return HARD
	var i := int(x / MAP_CELL)
	var j := int(z / MAP_CELL)
	if i < 0 or j < 0 or i >= _map.get_width() or j >= _map.get_height():
		return HARD
	return GRASS if _map.get_pixel(i, j).r8 > 0 else HARD

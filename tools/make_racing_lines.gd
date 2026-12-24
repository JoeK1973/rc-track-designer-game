## Works out a track's racing line beforehand, so the game needn't (15 s for a
## lap as long as Cotswold's):
##   godot --headless --path . --script res://tools/make_racing_lines.gd -- cotswold
## Writes tracks/<track>/racing_line.json, and racing_line_<layout>.json for its
## club's other layouts (OutdoorLayout.BUILT_IN). Run it again when the track's
## field.bin or start line changes: until then the game works the line out
## itself, as it does for a track without the file. The other tracks have none,
## so that they needn't be downloaded again.
extends SceneTree

const Ai = preload("res://scripts/ai_driver.gd")
const OutdoorTrack = preload("res://scripts/outdoor_track.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")


func _init() -> void:
	for name in OS.get_cmdline_user_args():
		var t = OutdoorTrack.open("res://tracks/%s/track.json" % name)
		if t == null:
			continue
		_make(t, "res://tracks/%s/racing_line.json" % name)
		for l in OutdoorLayout.BUILT_IN.get(name, []):
			_make(t.with_layout({"track": name, "name": l.name, "barriers": l.barriers}), "res://tracks/%s/racing_line_%s.json" % [name, str(l.name).to_lower()])
	quit()


func _make(t, file: String) -> void:
	var field = t.lane_field()
	var b = t.built()
	var line := Ai.RacingLine.new()
	if not line.build(field, b):
		print("%s: no way round" % file)
		return
	line.save(file, field, b)
	var again := Ai.RacingLine.new()
	print("%s: %.1f m, reads back: %s" % [file, line.length, again.load_ready(file, field, b)])

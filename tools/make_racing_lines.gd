## Works out a track's racing line beforehand, so the game needn't (15 s for a
## lap as long as Cotswold's):
##   godot --headless --path . --script res://tools/make_racing_lines.gd -- cotswold
## Writes tracks/<track>/racing_line.json. Run it again when the track's
## field.bin or start line changes: until then the game works the line out
## itself, as it does for a track without the file. The other tracks have none,
## so that they needn't be downloaded again.
extends SceneTree

const Ai = preload("res://scripts/ai_driver.gd")
const OutdoorTrack = preload("res://scripts/outdoor_track.gd")


func _init() -> void:
	for name in OS.get_cmdline_user_args():
		var t = OutdoorTrack.open("res://tracks/%s/track.json" % name)
		if t == null:
			continue
		var field = t.lane_field()
		var b = t.built()
		var line := Ai.RacingLine.new()
		if not line.build(field, b):
			print("%s: no way round" % name)
			continue
		var points := []
		for p in line.points:
			points.append([snappedf(p.x, 0.0001), snappedf(p.y, 0.0001)])
		var f := FileAccess.open("res://tracks/%s/racing_line.json" % name, FileAccess.WRITE)
		f.store_string(JSON.stringify({"made_for": Ai.RacingLine.made_for(field, b), "points": points}))
		f.close()
		var again := Ai.RacingLine.new()
		print("%s: %.1f m, reads back: %s" % [name, line.length, again.load_ready("res://tracks/%s/racing_line.json" % name, field, b)])
	quit()

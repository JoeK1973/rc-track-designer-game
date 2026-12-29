## Works out the outdoor tracks' racing lines beforehand, so the game needn't (some
## seconds each):
##   godot --headless --quit-after 2 --xr-mode off --path . --script res://tools/make_racing_lines.gd -- cotswold mendip
## Writes assets/lines/<track>.json, and <track>_<layout>.json for its club's other
## layouts (OutdoorLayout.BUILT_IN); each has a ..._wide.json too, for the 1:5 car. Run it for every new track, and again when a
## track's field.bin, surface or start line changes: until then the game works the
## line out itself. (tracks/ has older lines, which only older versions use.)
extends SceneTree

const Ai = preload("res://scripts/ai_driver.gd")
const OutdoorDriver = preload("res://scripts/outdoor_driver.gd")
const OutdoorTrack = preload("res://scripts/outdoor_track.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/lines")
	for name in OS.get_cmdline_user_args():
		if name.begins_with("--"):
			continue
		var t = OutdoorTrack.open("res://tracks/%s/track.json" % name)
		if t == null:
			continue
		_make(t)
		for l in OutdoorLayout.BUILT_IN.get(name, []):
			_make(t.with_layout({"track": name, "name": l.name, "barriers": l.barriers}))
	quit()


func _make(t) -> void:
	for wide: bool in [false, true]:
		if wide or not "--wide-only" in OS.get_cmdline_user_args():
			_make_one(t, wide)


func _make_one(t, wide: bool) -> void:
	var file := OutdoorDriver.line_file(t, wide)
	var field = t.lane_field()
	var b = t.built()
	var line := Ai.RacingLine.new()
	var from := Time.get_ticks_msec()
	OutdoorDriver.build_line(line, field, b, t.terrain, 4, wide)
	if not line.ok:
		print("%s: no way round" % file)
		return
	line.save(file, field, b)
	var again := Ai.RacingLine.new()
	print("%s: %.1f m in %.1f s, reads back: %s" % [file, line.length, (Time.get_ticks_msec() - from) / 1000.0, again.load_ready(file, field, b)])

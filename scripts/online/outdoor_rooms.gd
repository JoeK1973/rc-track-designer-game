## Online rooms on the outdoor tracks. Those tracks come with the game and the
## website doesn't have them, so a room on one says so and carries only which
## track it is:
##   track: {name, trackLength, trackWidth, pieces: null,
##           outdoor: {track: "tibshelf", version, layout?: {name, barriers}}}
## An indoor room's track has no "outdoor", as always, and is shared with the
## website (whose lib/online/outdoorRoom.ts tells the two apart). `pieces` is
## null, not empty, on purpose: versions from before this say the track
## can't be read, rather than opening an empty hall.
##
## Everyone has to have the very same track, or cars would sit above or below
## its ground and drive through its barriers: `version` is worked out from what
## the physics uses (the ground, the surfaces, the barriers, the start), so it
## changes by itself whenever a track does. Each driver tells the host theirs
## in their hello ("outdoor": {track: version}).
extends RefCounted

const OutdoorTrack = preload("res://scripts/outdoor_track.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const StartMarks = preload("res://scripts/start_marks.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
## Add one when a change to the scripts makes outdoor tracks drive differently
## for others (how hills are read, say), as the tracks' own files don't show it.
const RULES := 8 # (2: the frontie, F1 car and Formula Classic, 28 Dec 2026; 3: the 1:5, the same day; 4: the electric cars' new motors, 31 Dec 2026; 5: the touring cars' downforce and pull, 1 Jan 2027; 6: the 1:5 cars' tyres, diffs and clutch, the same day; 7: the 1:12 cars, and the MTC's and Frontie's power out of a bend, 2 Jan 2027; 8: the touring cars' too, and the 1:5 4WD cars' brake bias, later that day)
## With the versions in a hello: this copy can race a layout in reverse.
const REVERSE := "reverse"

static var _versions := {}
static var _task := -1


## The short name of an outdoor track ("" for an indoor one).
static func id_of(track) -> String:
	return str(track.get("outdoor", "")).get_base_dir().get_file() if track is Dictionary and track.get("outdoor") is String else ""


static func is_outdoor_room(room_track) -> bool:
	return room_track is Dictionary and room_track.get("outdoor") is Dictionary


## Starts working out this copy's versions, on a thread (it reads about 150 MB).
static func prepare() -> void:
	if _versions.is_empty() and _task < 0:
		_task = WorkerThreadPool.add_task(_work_out)


## {track: version} of the outdoor tracks this copy of the game has.
static func versions() -> Dictionary:
	prepare()
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	return _versions


static func ready() -> bool:
	return _task < 0 and not _versions.is_empty() or _task >= 0 and WorkerThreadPool.is_task_completed(_task)


static func _work_out() -> void:
	var out := {}
	for path in TrackLoader.BUILT_IN_OUTDOOR:
		var v := _version_of(path)
		if v != "":
			out[path.get_base_dir().get_file()] = v
	out[REVERSE] = "1"
	_versions = out


static func _version_of(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (data is Dictionary):
		return ""
	var name := path.get_base_dir().get_file()
	var parts := [str(RULES), JSON.stringify(StartMarks.apply(name, data), "", true)]
	for file in ["height.bin", "surface.bin", "field.bin"]:
		parts.append(FileAccess.get_md5(path.get_base_dir().path_join(file)))
	if OutdoorLayout.TRACKS.has(name): # (what a layout's barriers are laid on)
		parts.append(FileAccess.get_md5(OutdoorLayout.DIR.path_join(name + ".bin")))
		parts.append(JSON.stringify(OutdoorLayout.TRACKS[name], "", true))
	return "|".join(parts).md5_text().left(12)


## An outdoor track's entry as a room carries it.
static func to_room(t: Dictionary) -> Dictionary:
	var name := id_of(t)
	var o := {"track": name, "version": versions().get(name, "")}
	if t.get("layout") is Dictionary:
		o["layout"] = {"name": str(t.layout.name), "barriers": OutdoorLayout.packed(t.layout)}
	return {"name": str(t.name), "trackLength": float(t.trackLength), "trackWidth": float(t.trackWidth), "outdoor": o, "pieces": null}


## A room's outdoor track: {track: its entry, error: ""}, or why we can't race there.
static func from_room(room_track: Dictionary) -> Dictionary:
	var o: Dictionary = room_track.outdoor
	var name := str(o.get("track", ""))
	var title := str(room_track.get("name", "")).strip_edges().left(90)
	if title == "":
		title = "an outdoor track"
	if not versions().has(name):
		return {"track": null, "error": "This room is on %s, which your version of the game doesn't have. Update the game to join it." % title}
	if str(o.get("version", "")) != versions()[name]:
		return {"track": null, "error": "This room is on %s, and the host's version of that track isn't the same as yours. You both need the latest version of the game." % title}
	var list := TrackLoader.load_file("res://tracks/%s/track.json" % name)
	if list.is_empty():
		return {"track": null, "error": "%s couldn't be loaded." % title}
	if o.get("layout") == null:
		return {"track": list[0], "error": ""}
	var l = o.layout
	var layout = OutdoorLayout.clean({"track": name, "name": l.get("name", ""), "barriers": l.get("barriers")}) if l is Dictionary else null
	# (a barrier left out would be there for the host and not for us)
	if layout == null or layout.barriers.size() != OutdoorLayout.count_packed(l.barriers):
		return {"track": null, "error": "The layout this room is on couldn't be read. You both need the latest version of the game."}
	return {"track": OutdoorLayout.entry(list[0], layout), "error": ""}


## Host: why a driver can't race on this room track ("" when they can).
## can: what their hello said ({outdoor, web}).
static func cant_race(room_track, can: Dictionary, name: String) -> String:
	if not is_outdoor_room(room_track):
		return ""
	if can.get("web", false):
		return "%s is on the website, which doesn't have the outdoor tracks." % name
	if not (can.get("outdoor") is Dictionary):
		return "%s has an older version of the game, or is on the website, and can't race outdoors." % name
	if str(can.outdoor.get(room_track.outdoor.track, "")) != str(room_track.outdoor.version):
		return "%s doesn't have the same version of this track. Everyone needs the latest version of the game." % name
	var l = room_track.outdoor.get("layout")
	if l is Dictionary and l.get("barriers") is Array and OutdoorLayout.count_packed(l.barriers) < l.barriers.size() and not can.outdoor.has(REVERSE):
		return "%s needs the latest version of the game to race a layout in reverse." % name
	return ""

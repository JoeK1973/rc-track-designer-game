## The tracks that came after this copy of the game was installed, one pack each.
##
## The game is installed with all the tracks there were in one tracks.pck, which
## boot.gd loads (versions before 0.55.0 also downloaded new ones of those). This
## goes by data/track_packs.json (written by tools/release/build_release.py):
##   now    {track: id}, the ones this version should have
##   known  {id of tracks/: {track: id}}, what was in each release's tracks.pck
## Whatever that tracks.pck doesn't have is downloaded by update_screen.gd to
## user://updates/tracks/<track>.<id>.pck, and main.gd loads it over the rest.
## An id is the track's git hash. A pack only gets its proper name once it's
## complete and its SHA-256 is right, so stopping half way loses nothing that
## had arrived. A track that isn't here yet just isn't listed (track_loader.gd).
##
## It's not in boot.gd because that never changes once the game's installed: the
## one that runs is always the installed program's own, not a downloaded one.
## The same goes for the scripts it preloads, program_update.gd and version.gd:
## Godot has them already, so nothing here can use anything added to those since 0.32.0.
extends RefCounted

const ProgramUpdate = preload("res://scripts/program_update.gd")
const Version = preload("res://scripts/version.gd")
const LIST := "res://data/track_packs.json"
const STATE_PATH := "user://updates/state.json" # boot.gd's
const DIR := "user://updates/tracks"


static func _json(path: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data if data is Dictionary else {}


## What's in the tracks.pck that boot.gd loaded: {track: id}, {} if we can't tell.
static func _in_big_pack(list: Dictionary) -> Dictionary:
	var state := _json(STATE_PATH)
	var id: String = Version.info().tracks_id # (nothing downloaded: the program's own)
	if state.get("game", false) and int(state.get("exe", -1)) == int(Version.info().exe):
		id = str(state.get("tracks_id", ""))
		if state.get("tracks", false) and not FileAccess.file_exists("user://updates/tracks.pck"):
			id = ""
	var known = list.get("known")
	var has = known.get(id) if known is Dictionary else null
	return has if has is Dictionary else {}


## Whether a pack is loaded that has the track, of whatever age.
static func _is_there(track: String) -> bool:
	return FileAccess.file_exists("res://tracks/" + (track if track.ends_with(".json") else track + "/track.json"))


static func path_of(track: String, id: String) -> String:
	return "%s/%s.%s.pck" % [DIR, track, id]


## The packs downloaded so far: {track: [file names]}.
static func _downloaded() -> Dictionary:
	var out := {}
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			if f.ends_with(".pck"):
				var track := f.trim_suffix(".pck").get_basename()
				out[track] = out.get(track, []) + [f]
	return out


## The tracks still to download: {track: id}. Before load_packs().
static func missing() -> Dictionary:
	var list := _json(LIST)
	var now = list.get("now")
	var out := {}
	if now is Dictionary:
		var big := _in_big_pack(list)
		for track: String in now:
			if (big.get(track) != now[track] or not _is_there(track)) and not FileAccess.file_exists(path_of(track, now[track])):
				out[track] = now[track]
	return out


## Whether a pack is all there (a power cut or a bad disk can cut one short, and
## Godot takes that for an empty one). Its list of files is at the end, and the
## 8 bytes at 32 say where: see tools/release/track_packs.py.
static func _whole(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 112:
		return false
	f.seek(32)
	var at := f.get_64()
	if at + 4 >= f.get_length():
		return false
	f.seek(at)
	return f.get_32() > 0


## Loads the downloaded tracks over the big pack's, once, and removes the ones
## that have been replaced. An old one stays in use until its new one arrives.
static func load_packs() -> void:
	if Engine.has_meta("track_packs_loaded") or not OS.has_feature("template"):
		return
	Engine.set_meta("track_packs_loaded", true)
	var list := _json(LIST)
	var now = list.get("now")
	if not now is Dictionary or now.is_empty():
		return
	var big := _in_big_pack(list)
	var here := _downloaded()
	var loaded := 0
	for track: String in here:
		var want := path_of(track, str(now.get(track, ""))).get_file()
		var covered: bool = not now.has(track) or big.get(track) == now[track] and _is_there(track)
		var used := false
		for f: String in here[track]:
			var path := DIR + "/" + f
			if covered or f != want and here[track].has(want):
				DirAccess.remove_absolute(path)
			elif not used:
				used = _whole(path) and ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(path))
				if not used: # it's downloaded again next time
					push_warning("Couldn't load " + path)
					DirAccess.remove_absolute(path)
		loaded += int(used)
	var left := missing()
	print("Track packs: %d loaded%s" % [loaded, "" if left.is_empty() else ", still to come: " + ", ".join(left.keys())])


## Downloads the missing ones that this release has. progress is as in
## ProgramUpdate.fetch, whose "Not now" also stops this. Returns "", "cancelled"
## or why it couldn't get them all; what did arrive is kept.
static func fetch(host: Node, release: Dictionary, progress: Callable) -> String:
	ProgramUpdate.cancelled = false
	var packs = release.get("track_packs")
	var need := missing()
	var jobs: Array = []
	var total := 0
	if packs is Dictionary:
		for track: String in need:
			var info = packs.get(track)
			if info is Dictionary and info.get("id") == need[track]:
				jobs.append([track, info])
				total += int(info.get("size", 0))
	if jobs.is_empty():
		return ""
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".part"):
			DirAccess.remove_absolute(DIR + "/" + f)
	var space := DirAccess.open(DIR)
	if space != null and space.get_space_left() > 0 and space.get_space_left() < total + (100 << 20):
		return "There isn't enough room on the disk for the new tracks."
	var before := 0
	var failed := 0
	for i in jobs.size():
		var track: String = jobs[i][0]
		var info: Dictionary = jobs[i][1]
		var size := int(info.get("size", 0))
		var path := path_of(track, info.id)
		var what := "Downloading %s" % info.get("name", track)
		if jobs.size() > 1:
			what += " (track %d of %d)" % [i + 1, jobs.size()]
		var ok: bool = await _download(host, ProgramUpdate.update_url() + str(info.get("file", "")), path + ".part",
			func(got: int) -> void: progress.call("%s  %d / %d MB" % [what, (before + got) >> 20, total >> 20], float(before + got) / maxf(1.0, total)))
		if ProgramUpdate.cancelled:
			DirAccess.remove_absolute(path + ".part")
			return "cancelled"
		if not ok:
			DirAccess.remove_absolute(path + ".part")
			failed += jobs.size() - i # (no connection: the others wouldn't come either)
			break
		if FileAccess.get_sha256(path + ".part") != str(info.get("sha256", "")) or DirAccess.rename_absolute(path + ".part", path) != OK:
			DirAccess.remove_absolute(path + ".part")
			failed += 1
		else:
			print("Track downloaded: ", track)
		before += size
	if failed > 0:
		return "%s didn't download. The game will try again next time." % ("1 track" if failed == 1 else "%d tracks" % failed)
	return ""


## Downloads a file, telling progress(bytes so far), until it's done or stopped.
static func _download(host: Node, url: String, path: String, progress: Callable) -> bool:
	var http := HTTPRequest.new()
	http.use_threads = true
	http.download_file = path
	http.download_chunk_size = 1 << 20
	host.add_child(http)
	var done := [false, false]
	http.request_completed.connect(func(r: int, code: int, _h, _b) -> void:
		done[0] = true
		done[1] = r == HTTPRequest.RESULT_SUCCESS and code == 200)
	if http.request(url) != OK:
		http.queue_free()
		return false
	while not done[0] and not ProgramUpdate.cancelled:
		progress.call(http.get_downloaded_bytes())
		await host.get_tree().process_frame
	if ProgramUpdate.cancelled:
		http.cancel_request()
	http.queue_free()
	return done[1] and not ProgramUpdate.cancelled

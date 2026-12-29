## Updates the whole program, engine included, when a release has a different
## "exe" (version.gd). boot.gd can only swap the game's data, and Windows won't
## let a running program replace itself, so:
##   1. this copy downloads the release's full zip, checks it and unpacks it to
##      user://program (fetch)
##   2. it starts the unpacked copy with --finish-update=<this folder> and quits
##   3. that copy waits for this one to close, puts its own files in its place
##      (finish, called by boot.gd) and starts it
## If anything goes wrong the old program is left as it was.
## On a Mac the program is one folder (the .app), which can be moved while it's
## running, so there this copy puts the new one in its place itself (_swap_app).
extends RefCounted

const Version = preload("res://scripts/version.gd")
const RELEASES := "https://github.com/JoeK1973/rc-track-sim-godot/releases/latest/download/"
## What this version and later ones read. manifest.json is for the older ones,
## which can't do this: it leads them to one that can (tools/release/build_release.py).
const MANIFEST := "release.json"
const SETTINGS_PATH := "user://settings.json"
const DIR := "user://program"
const ARG := "--finish-update="
const EXE := "RC Track Sim.exe"
## How long to wait for the old program to close, in seconds.
const PATIENCE := 40.0

static var cancelled := false


static func _args() -> PackedStringArray:
	return OS.get_cmdline_args() + OS.get_cmdline_user_args()


static func update_url() -> String:
	for a in _args():
		if a.begins_with("--update-url="):
			var url := a.substr(13)
			return url if url.ends_with("/") else url + "/"
	return RELEASES


## What this kind of computer reads: a Mac has its own files in a release.
static func manifest() -> String:
	return "release-mac.json" if OS.get_name() == "macOS" else MANIFEST


## Not from the editor or source, with --no-update, or when it's off in Options.
static func should_check() -> bool:
	if _args().has("--no-update") or not OS.has_feature("template"):
		return false
	var settings = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH)) if FileAccess.file_exists(SETTINGS_PATH) else null
	return not (settings is Dictionary and settings.get("auto_update") == false)


## Looks once each time the program starts: main.gd goes to update.tscn first.
static func should_look() -> bool:
	return not Engine.has_meta("program_update_looked") and should_check()


## Whether this release needs a new program, not only new data.
static func needed(release) -> bool:
	if not release is Dictionary or not release.get("program") is Dictionary:
		return false
	return Version.compare(str(release.get("version", "0")), Version.current()) > 0 \
		and int(release.get("exe", -1)) != int(Version.info().exe)


## The folder the program is in; on a Mac, the one the .app is in.
static func install_dir() -> String:
	return app_path().get_base_dir() if OS.get_name() == "macOS" else OS.get_executable_path().get_base_dir()


## The Mac program: "…/RC Track Designer.app".
static func app_path() -> String:
	return OS.get_executable_path().get_base_dir().get_base_dir().get_base_dir()


static func fetch_json(host: Node, url: String):
	var http := HTTPRequest.new()
	http.timeout = 6.0
	host.add_child(http)
	if http.request(url) != OK:
		http.queue_free()
		return null
	var result: Array = await http.request_completed
	http.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		return null
	return JSON.parse_string((result[3] as PackedByteArray).get_string_from_utf8())


## Downloads, checks and unpacks the release, then starts it to finish the job.
## Returns "" when this copy should now quit, else why not (to show).
## progress(text, share done or -1) is called along the way.
static func fetch(host: Node, release: Dictionary, progress: Callable) -> String:
	cancelled = false
	var info: Dictionary = release.program
	var size := int(info.get("size", 0))
	clean()
	# A Mac runs a program that's still where it was downloaded from a hidden copy.
	if OS.get_name() == "macOS" and (app_path().contains("/AppTranslocation/") or not _can_write(install_dir())):
		return "To update, close the game, drag it into your Applications folder and start it from there."
	if not _can_write(install_dir()):
		return "The game can't change its own folder. Download the new zip from GitHub, or move the game out of Program Files."
	DirAccess.make_dir_recursive_absolute(DIR)
	var space := DirAccess.open(DIR)
	if space != null and space.get_space_left() > 0 and space.get_space_left() < size * 4:
		return "There isn't enough room on the disk to update."
	var zip := DIR + "/update.zip"
	var what := "Downloading version %s" % release.version
	var http := HTTPRequest.new()
	http.use_threads = true
	http.download_file = zip
	http.download_chunk_size = 1 << 20
	host.add_child(http)
	var done := [false, false]
	http.request_completed.connect(func(r: int, code: int, _h, _b) -> void:
		done[0] = true
		done[1] = r == HTTPRequest.RESULT_SUCCESS and code == 200)
	if http.request(update_url() + str(info.get("file", ""))) != OK:
		http.queue_free()
		return "The update didn't download."
	while not done[0] and not cancelled:
		var got := http.get_downloaded_bytes()
		progress.call("%s  %d / %d MB" % [what, got >> 20, size >> 20], float(got) / maxf(1.0, size))
		await host.get_tree().process_frame
	if cancelled:
		http.cancel_request()
	http.queue_free()
	if cancelled:
		clean()
		return "cancelled"
	progress.call("Checking the download…", -1.0)
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	if not done[1] or FileAccess.get_sha256(zip) != str(info.get("sha256", "")):
		clean()
		return "The update didn't download."
	if OS.get_name() == "macOS":
		return await _swap_app(host, zip, progress)
	var staged: String = await _unpack(host, zip, progress)
	DirAccess.remove_absolute(zip)
	if staged == "":
		clean()
		return "The update couldn't be unpacked."
	progress.call("Restarting…", -1.0)
	await host.get_tree().process_frame
	var pid := OS.create_process(staged, PackedStringArray(["--xr-mode", "off", "--", ARG + install_dir()]))
	if pid <= 0:
		clean()
		return "The update couldn't start."
	return ""


## Runs one of the Mac's own tools without holding the screen up: whether it worked.
static func _tool(host: Node, path: String, args: PackedStringArray) -> bool:
	var pid := OS.create_process(path, args)
	if pid <= 0:
		return false
	while OS.is_process_running(pid):
		await host.get_tree().create_timer(0.1).timeout
	return OS.get_process_exit_code(pid) == 0


## (Mac) Unpacks the zip, checks the program in it is whole, puts it where this
## one is and starts it. Returns "", or why it couldn't, with this one back in place.
static func _swap_app(host: Node, zip: String, progress: Callable) -> String:
	var dir := ProjectSettings.globalize_path(DIR)
	var app := app_path()
	progress.call("Unpacking…", -1.0)
	# ditto keeps the links and permissions inside an .app, which ZIPReader doesn't.
	var ok := await _tool(host, "/usr/bin/ditto", ["-x", "-k", ProjectSettings.globalize_path(zip), dir.path_join("new")])
	DirAccess.remove_absolute(zip)
	var found := ""
	if ok:
		for d in DirAccess.get_directories_at(dir.path_join("new")):
			if d.ends_with(".app"):
				found = dir.path_join("new").path_join(d)
	if found == "" or not await _tool(host, "/usr/bin/codesign", ["--verify", "--deep", "--strict", found]):
		clean()
		return "The update couldn't be unpacked."
	progress.call("Installing…", -1.0)
	# Beside this one first: that's the slow part if it's on another disk.
	var fresh := app + ".new"
	var old := app + ".old"
	await _tool(host, "/bin/rm", ["-rf", fresh, old])
	if not await _tool(host, "/bin/mv", [found, fresh]):
		await _tool(host, "/bin/rm", ["-rf", fresh])
		clean()
		return "There isn't room to install the update."
	if DirAccess.rename_absolute(app, old) != OK:
		await _tool(host, "/bin/rm", ["-rf", fresh])
		clean()
		return "The Mac wouldn't let the game replace itself. Download the new version from GitHub."
	if DirAccess.rename_absolute(fresh, app) != OK:
		DirAccess.rename_absolute(old, app)
		await _tool(host, "/bin/rm", ["-rf", fresh])
		clean()
		return "The update couldn't replace the old files."
	progress.call("Restarting…", -1.0)
	var args := PackedStringArray(["-n", app])
	if not OS.get_cmdline_user_args().is_empty():
		args.append_array(["--args", "--"])
		args.append_array(OS.get_cmdline_user_args())
	if not await _tool(host, "/usr/bin/open", args):
		DirAccess.rename_absolute(app, fresh)
		DirAccess.rename_absolute(old, app)
		await _tool(host, "/bin/rm", ["-rf", fresh])
		clean()
		return "The update couldn't start."
	return ""


## Unpacks into DIR/new; returns the new program's path, or "".
static func _unpack(host: Node, zip: String, progress: Callable) -> String:
	var reader := ZIPReader.new()
	if reader.open(zip) != OK:
		return ""
	var root := ProjectSettings.globalize_path(DIR + "/new")
	var exe := ""
	var files := reader.get_files()
	for i in files.size():
		var inside := files[i].trim_prefix(files[i].get_slice("/", 0) + "/") # without the zip's own folder
		if files[i].ends_with("/") or inside == "":
			continue
		if not inside.is_relative_path() or inside.contains("..") or inside.contains(":"):
			return ""
		progress.call("Unpacking…", float(i) / files.size())
		await host.get_tree().process_frame
		var to := root.path_join(inside)
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
		var data := reader.read_file(files[i])
		var f := FileAccess.open(to, FileAccess.WRITE)
		if f == null or not f.store_buffer(data):
			return ""
		f.close()
		if inside == _exe_name():
			exe = to
			if OS.get_name() != "Windows": # (testing)
				FileAccess.set_unix_permissions(to, 0x1ED) # rwxr-xr-x
	reader.close()
	return exe


## The program's file name (only ever different when testing away from Windows).
static func _exe_name() -> String:
	return EXE if OS.get_name() == "Windows" else EXE.get_basename()


static func _can_write(dir: String) -> bool:
	var probe := dir.path_join("update.tmp")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	return DirAccess.remove_absolute(probe) == OK


## Removes what's left of an update. The copy that finished one may still be
## closing, so some of it can stay until next time.
static func clean() -> void:
	if OS.get_name() == "macOS": # (an .app has links in it: leave those to the Mac's own rm)
		OS.execute("/bin/rm", ["-rf", ProjectSettings.globalize_path(DIR), app_path() + ".old"])
		return
	_remove_tree(ProjectSettings.globalize_path(DIR))


static func _remove_tree(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for d in DirAccess.get_directories_at(dir):
		_remove_tree(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


# --- In the new copy -----------------------------------------------------------

## The folder to finish updating, or "" (an ordinary start).
static func finishing() -> String:
	for a in _args():
		if a.begins_with(ARG):
			return a.substr(ARG.length())
	return ""


static func _files_under(dir: String, inside := "") -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir.path_join(inside)):
		out.append(inside.path_join(f))
	for d in DirAccess.get_directories_at(dir.path_join(inside)):
		out.append_array(_files_under(dir, inside.path_join(d)))
	return out


## Puts this copy's files in `target` once the old program has closed, and
## starts it. Returns "", or why it couldn't (the old program is then as it was).
static func finish(host: Node, target: String, progress: Callable) -> String:
	var here := install_dir()
	var exe := target.path_join(_exe_name())
	if here == target or not FileAccess.file_exists(exe) or not here.begins_with(ProjectSettings.globalize_path(DIR)):
		return "Nothing to update here."
	var files := _files_under(here)
	# Beside the old ones first, while nothing has changed yet.
	for i in files.size():
		progress.call("Installing…", float(i) / files.size())
		await host.get_tree().process_frame
		var to := target.path_join(files[i])
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
		if DirAccess.copy_absolute(here.path_join(files[i]), to + ".new") != OK:
			_drop(target, files, ".new")
			return "There isn't room to install the update."
	# A program that's running can't be opened for writing.
	var until := Time.get_ticks_msec() + int(PATIENCE * 1000.0)
	while true:
		var f := FileAccess.open(exe, FileAccess.READ_WRITE)
		if f != null:
			f.close()
			break
		if Time.get_ticks_msec() > until:
			_drop(target, files, ".new")
			return "The old version is still running. Close it and start the game again."
		progress.call("Waiting for the old version to close…", -1.0)
		await host.get_tree().create_timer(0.25).timeout
	# Swap, keeping each old file until all the new ones are in.
	var swapped := PackedStringArray()
	for name in files:
		var to := target.path_join(name)
		var ok := true
		if FileAccess.file_exists(to):
			DirAccess.remove_absolute(to + ".old")
			ok = await _rename(host, to, to + ".old")
		if ok and not await _rename(host, to + ".new", to):
			if FileAccess.file_exists(to + ".old"):
				DirAccess.rename_absolute(to + ".old", to)
			ok = false
		if not ok:
			for back in swapped:
				var was := target.path_join(back)
				DirAccess.remove_absolute(was)
				if FileAccess.file_exists(was + ".old"):
					DirAccess.rename_absolute(was + ".old", was)
			_drop(target, files, ".new")
			return "The update couldn't replace the old files."
		swapped.append(name)
	_drop(target, files, ".old")
	return ""


## A virus scanner may hold a new file for a moment: try for a few seconds.
static func _rename(host: Node, from: String, to: String) -> bool:
	for i in 20:
		if DirAccess.rename_absolute(from, to) == OK:
			return true
		await host.get_tree().create_timer(0.25).timeout
	return false


static func _drop(target: String, files: PackedStringArray, ending: String) -> void:
	for name in files:
		if FileAccess.file_exists(target.path_join(name) + ending):
			DirAccess.remove_absolute(target.path_join(name) + ending)


## Starts the program in `target`; after a failed update without looking for it
## again, or it would go round in circles.
static func start(target: String, failed: bool) -> void:
	var passed := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if not a.begins_with(ARG):
			passed.append(a)
	if failed:
		passed.append("--no-update")
	if not passed.is_empty():
		passed.insert(0, "--")
	if OS.get_name() != "Windows": # (testing)
		FileAccess.set_unix_permissions(target.path_join(_exe_name()), 0x1ED) # rwxr-xr-x
	OS.create_process(target.path_join(_exe_name()), passed)

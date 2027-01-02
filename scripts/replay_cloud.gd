## Replays and setups players have shared (tools/replay_server): the lists, sending one,
## getting one and deleting one. Everything needs you to be signed in.
extends Node

const SharedReplay = preload("res://scripts/shared_replay.gd")
const OutdoorRooms = preload("res://scripts/online/outdoor_rooms.gd")
const ReplayStore = preload("res://scripts/replay_store.gd")
const Version = preload("res://scripts/version.gd")

const CONFIG := "res://data/replay_server.json"
const FOLDER := "user://shared"
## How many that you've watched are left here, so they needn't be fetched again.
const RECENT := 5

## 0 to 1, of the one that's being fetched.
signal progress(part: float)

var client # FirebaseClient
var url := ""


func _ready() -> void:
	var read = JSON.parse_string(FileAccess.get_file_as_string(CONFIG)) if FileAccess.file_exists(CONFIG) else null
	if read is Dictionary:
		url = str(read.get("url", "")).trim_suffix("/")


## Is there anywhere to share them?
func ready_to_use() -> bool:
	return url != ""


func signed_in() -> bool:
	return client != null and client.is_signed_in()


## {replays: [{id, owner, mine, created, bytes, driven, what, title, track, class, seconds, cars, best,
## setup, test, version}], next (for the ones after), used, most, most_one (bytes), error}
func fetch(track := "", cls := "", mine := false, after := "") -> Dictionary:
	return await _list("track=%s&class=%s&mine=%s&after=%s" % [track.uri_encode(), cls.uri_encode(), "1" if mine else "", after.uri_encode()])


## Other players' on the very track, layout and class a replay's of, the quickest lap first (as fetch gives them).
func like(replay: Dictionary) -> Dictionary:
	return await _list("course=%s&class=%s" % [SharedReplay.course_of(replay.track), str(replay.speedClass).uri_encode()])


func _list(what: String) -> Dictionary:
	var r := await _ask(HTTPClient.METHOD_GET, "/replays?" + what)
	var d = JSON.parse_string(r.body.get_string_from_utf8()) if r.error == "" else null
	if r.error == "" and not (d is Dictionary and d.get("replays") is Array):
		r.error = "Shared replays aren't answering properly. Try again later."
	if r.error != "":
		return {"replays": [], "next": "", "used": 0, "most": 0, "most_one": 0, "error": r.error}
	d.error = ""
	return d


## Sends one of yours. room_track: its track as a room carries it. "" or why it couldn't.
func share(replay: Dictionary, room_track: Dictionary, you: String, with_setup: bool, names: bool) -> String:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var path := FOLDER + "/sending.replay"
	var out := SharedReplay.outgoing(replay, room_track, you, with_setup, names)
	var written := [false]
	await _on_thread(func() -> void: written[0] = SharedReplay.write(path, out))
	if not written[0]:
		return "Couldn't get the replay ready: is the disk full?"
	var bytes := FileAccess.get_file_as_bytes(path)
	DirAccess.remove_absolute(path)
	var about := Marshalls.utf8_to_base64(JSON.stringify(SharedReplay.about(replay, with_setup)))
	return (await _ask(HTTPClient.METHOD_POST, "/replays", ["X-Replay: " + about, "Content-Type: application/octet-stream"], bytes)).error


## One from the list, ready to play: {replay, error, note}.
func open(entry: Dictionary) -> Dictionary:
	var id := str(entry.id).validate_filename()
	var path := "%s/%s.replay" % [FOLDER, id]
	DirAccess.make_dir_recursive_absolute(FOLDER)
	if not FileAccess.file_exists(path):
		var r := await _ask(HTTPClient.METHOD_GET, "/replays/" + id, [], PackedByteArray(), path + ".part")
		if r.error == "" and DirAccess.rename_absolute(path + ".part", path) != OK:
			r.error = "Couldn't save the replay: is the disk full?"
		if r.error != "":
			if FileAccess.file_exists(path + ".part"):
				DirAccess.remove_absolute(path + ".part")
			return {"replay": {}, "error": r.error, "note": ""}
		_tidy(id)
	OutdoorRooms.prepare()
	while not OutdoorRooms.ready():
		await get_tree().process_frame
	OutdoorRooms.versions()
	var got := [{}]
	await _on_thread(func() -> void: got[0] = SharedReplay.read(path, id, str(entry.owner).left(24)))
	if got[0].error == SharedReplay.UNREADABLE: # (fetched afresh the next time)
		DirAccess.remove_absolute(path)
	return got[0]


## "" or why it couldn't.
func delete(id: String) -> String:
	return (await _ask(HTTPClient.METHOD_DELETE, "/replays/" + id.validate_filename())).error


## Setups: {setups: [{id, owner, mine, created, name, class, track, title, note, setup (safe to use; {} if this
## version hasn't got the class)}], next, error}
func setups(track := "", cls := "", mine := false, after := "") -> Dictionary:
	var r := await _ask(HTTPClient.METHOD_GET, "/setups?track=%s&class=%s&mine=%s&after=%s" % [track.uri_encode(), cls.uri_encode(), "1" if mine else "", after.uri_encode()])
	var d = JSON.parse_string(r.body.get_string_from_utf8()) if r.error == "" else null
	if r.error == "" and not (d is Dictionary and d.get("setups") is Array):
		r.error = "Shared setups aren't answering properly. Try again later."
	if r.error != "":
		return {"setups": [], "next": "", "error": r.error}
	return {"setups": d.setups.map(SharedReplay.setup_entry).filter(func(e: Dictionary) -> bool: return not e.is_empty()), "next": str(d.get("next", "")), "error": ""}


## Shares a setup (in place of yours of that name). "" or why it couldn't.
func share_setup(setup: Dictionary, cls: String, called: String, track: String, title: String, note: String) -> String:
	var sheet := SharedReplay.setup_of(setup, cls)
	sheet.name = called
	var what := {"name": called, "class": cls, "track": track, "title": title, "note": note, "setup": sheet, "version": Version.current()}
	return (await _ask(HTTPClient.METHOD_POST, "/setups", ["Content-Type: application/json"], JSON.stringify(what).to_utf8_buffer())).error


## Sends a Test mode report (Tester.sent). "" or why it couldn't.
func send_report(report: Dictionary) -> String:
	return (await _ask(HTTPClient.METHOD_POST, "/reports", ["Content-Type: application/json"], JSON.stringify(report).to_utf8_buffer())).error


## "" or why it couldn't.
func delete_setup(id: String) -> String:
	return (await _ask(HTTPClient.METHOD_DELETE, "/setups/" + id.validate_filename())).error


## Only the last few are left.
func _tidy(newest: String) -> void:
	var files := Array(DirAccess.get_files_at(FOLDER)).filter(func(f: String) -> bool: return f.ends_with(".replay") and f.get_basename() != newest)
	files.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(FOLDER + "/" + a) > FileAccess.get_modified_time(FOLDER + "/" + b))
	for f in files.slice(RECENT - 1):
		DirAccess.remove_absolute(FOLDER + "/" + f)


func _on_thread(what: Callable) -> void:
	var task := WorkerThreadPool.add_task(what)
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)


## {error, body}. into: a file to put the answer in.
func _ask(method: int, path: String, headers := [], body := PackedByteArray(), into := "") -> Dictionary:
	var them := "shared setups" if path.begins_with("/setups") else "shared replays"
	if path.begins_with("/reports"):
		them = "test reports"
	if not ready_to_use():
		return {"error": _cap(them) + " aren't set up in this version.", "body": PackedByteArray()}
	var token: String = await client.token() if signed_in() else ""
	if token == "":
		return {"error": ("Sign in to send it." if them == "test reports" else "Sign in to use %s." % them) if not signed_in() else "Couldn't reach your account: check the internet connection.", "body": PackedByteArray()}
	var http := HTTPRequest.new()
	http.timeout = 300.0 if into != "" or not body.is_empty() else 20.0
	http.max_redirects = 0 # (who you are goes nowhere else)
	http.download_file = into
	http.body_size_limit = 64 * 1024 * 1024
	add_child(http)
	var err := http.request_raw(url + path, PackedStringArray(headers + ["Authorization: Bearer " + token]), method, body)
	if err != OK:
		http.queue_free()
		return {"error": "Couldn't reach %s: check the internet connection." % them, "body": PackedByteArray()}
	var result := []
	http.request_completed.connect(func(a: int, b: int, _c, d: PackedByteArray) -> void: result.assign([a, b, d]))
	while result.is_empty():
		if into != "" and http.get_body_size() > 0:
			progress.emit(float(http.get_downloaded_bytes()) / http.get_body_size())
		await get_tree().process_frame
	http.queue_free()
	if result[0] != HTTPRequest.RESULT_SUCCESS:
		print("Shared replays: failed to connect (HTTPRequest result %d)" % result[0])
		return {"error": "Couldn't reach %s: check the internet connection." % them, "body": PackedByteArray()}
	if result[1] == 200:
		return {"error": "", "body": result[2]}
	# (an answer that isn't the file has gone into it)
	var said = JSON.parse_string((FileAccess.get_file_as_string(into) if into != "" and FileAccess.file_exists(into) else result[2].get_string_from_utf8()).left(2000))
	var why := str(said.error).left(200) if said is Dictionary and said.get("error") is String else "%s aren't answering (%d). Try again later." % [_cap(them), result[1]]
	print("Shared replays: HTTP %d %s" % [result[1], why])
	return {"error": why, "body": PackedByteArray()}


static func _cap(words: String) -> String:
	return words[0].to_upper() + words.substr(1)

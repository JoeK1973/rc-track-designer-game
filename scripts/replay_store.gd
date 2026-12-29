## Replays kept on this computer, in the game's own folder (replays/). Every
## session is saved by itself; the last few are there to watch, and the ones
## you choose to keep stay until you delete them.
extends RefCounted

const FOLDER := "user://replays"
const LIST := FOLDER + "/list.json"
## How many are there besides the ones kept.
const RECENT := 10

static var _saving := {} # id -> its WorkerThreadPool task


static func _path(id: String) -> String:
	return "%s/%s.replay" % [FOLDER, id.validate_filename()]


## [{id, at, what, track (its name), seconds, cars (how many), kept,
## by (whose, if somebody else shared it)}], newest first.
static func list() -> Array:
	if not FileAccess.file_exists(LIST):
		return []
	var read = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	var out: Array = []
	if read is Array:
		for e in read:
			if e is Dictionary and e.has_all(["id", "at", "what", "track", "seconds", "cars", "kept"]):
				out.append(e)
	out.sort_custom(func(a, b) -> bool: return a.at > b.at)
	return out


static func _write_list(entries: Array) -> bool:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var f := FileAccess.open(LIST, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(entries, "  "))
	return true


## Waits for one that's still being written.
static func _settle(id: String) -> void:
	if _saving.has(id):
		WorkerThreadPool.wait_for_task_completion(_saving[id])
		_saving.erase(id)


## Before the game closes.
static func settle_all() -> void:
	for id in _saving.keys():
		_settle(id)


static func _write(path: String, replay: Dictionary) -> void:
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f != null:
		f.store_var(replay)


## false: the folder can't be written to.
static func save(replay: Dictionary) -> bool:
	_settle(replay.id)
	var entries := list()
	var kept := false
	for e in entries:
		if e.id == replay.id:
			kept = e.kept
	entries = entries.filter(func(e) -> bool: return e.id != replay.id)
	entries.push_front({"id": replay.id, "at": replay.at, "what": replay.what, "track": str(replay.track.get("name", "")),
		"seconds": replay.seconds, "cars": replay.cars.size(), "kept": kept}.merged({"by": replay.by} if replay.has("by") else {}))
	entries.sort_custom(func(a, b) -> bool: return a.at > b.at)
	var recent := 0
	var stay: Array = []
	for e in entries:
		if not e.kept:
			recent += 1
			if recent > RECENT:
				_remove(e.id)
				continue
		stay.append(e)
	if not _write_list(stay):
		return false
	# (a long one takes a moment: not while the game waits)
	_saving[replay.id] = WorkerThreadPool.add_task(_write.bind(_path(replay.id), replay))
	return true


## Empty if it's gone or can't be read.
static func open(id: String) -> Dictionary:
	_settle(id)
	var f := FileAccess.open_compressed(_path(id), FileAccess.READ, FileAccess.COMPRESSION_ZSTD) if FileAccess.file_exists(_path(id)) else null
	var read = f.get_var() if f != null else null
	if not (read is Dictionary and read.has_all(["id", "what", "track", "cars", "events", "frames", "seconds", "start", "laps", "minutes", "speedClass"])):
		return {}
	if read.cars.is_empty() or read.frames.is_empty():
		return {}
	return read


static func is_kept(id: String) -> bool:
	return list().any(func(e) -> bool: return e.id == id and e.kept)


## Keep it until it's deleted, or let it go when there are enough newer ones.
static func keep(id: String, kept: bool) -> void:
	var entries := list()
	for e in entries:
		if e.id == id:
			e.kept = kept
	_write_list(entries)


static func _remove(id: String) -> void:
	_settle(id)
	if FileAccess.file_exists(_path(id)):
		DirAccess.remove_absolute(_path(id))


static func delete(id: String) -> void:
	_remove(id)
	_write_list(list().filter(func(e) -> bool: return e.id != id))

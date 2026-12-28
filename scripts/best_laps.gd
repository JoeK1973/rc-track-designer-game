## Your quickest laps on each track, in each class, kept with everything recorded about
## them (user://laps), to compare others with in the traces: the best of each session, for
## the quickest few sessions. (The ghost has only where the car was.)
extends RefCounted

const Telemetry = preload("res://scripts/telemetry.gd")
const Replay = preload("res://scripts/replay.gd")
const Ghost = preload("res://scripts/ghost.gd")

const DIR := "user://laps"
const MOST := 5

static var _task := -1 # a WorkerThreadPool task: a long session takes a moment to look through


static func _path(track: Dictionary, speed_class: String) -> String:
	return "%s/%s.laps" % [DIR, Ghost.key_for(track, speed_class)]


## The laps kept for a track and class, quickest first: [{time, at (ms), id (its replay),
## setup (its name), from, to, replay (just that lap: see Replay.cut)}].
static func read(track: Dictionary, speed_class: String) -> Array:
	var path := _path(track, speed_class)
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD) if FileAccess.file_exists(path) else null
	var got = f.get_var() if f != null else null
	return got.filter(func(l) -> bool: return l is Dictionary and l.has_all(["time", "at", "id", "setup", "from", "to", "replay"])) if got is Array else []


## After a session: its best lap joins them, if it's quick enough.
static func add(replay: Dictionary) -> void:
	settle()
	if not replay.get("test", false) and replay.has("fine") and not replay.events.is_empty():
		_task = WorkerThreadPool.add_task(_add.bind(replay))


## Waits for one that's still being added.
static func settle() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


static func _add(replay: Dictionary) -> void:
	for i in replay.cars.size():
		if not replay.cars[i].you or Replay.fine_place(replay, i) < 0:
			continue
		var best = Telemetry.quickest(Telemetry.laps(replay, i, Telemetry.line_of(replay)))
		var kept := read(replay.track, replay.speedClass).filter(func(l) -> bool: return l.id != replay.id)
		if best == null or (kept.size() >= MOST and best.time >= kept[-1].time):
			return
		var lap := Replay.cut(replay, i, best.from, best.to)
		var setup = replay.get("setup")
		kept.append({"time": best.time, "at": replay.at, "id": replay.id, "setup": str(setup.get("name", "")) if setup is Dictionary else "",
			"from": best.from - lap.offset, "to": best.to - lap.offset, "replay": lap})
		kept.sort_custom(func(a, b) -> bool: return a.time < b.time)
		DirAccess.make_dir_recursive_absolute(DIR)
		var f := FileAccess.open_compressed(_path(replay.track, replay.speedClass), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		if f != null:
			f.store_var(kept.slice(0, MOST))
		return

## A replay as players share it: made ready to send, and checked when it comes.
## It's a replay (scripts/replay.gd) with the track as an online room carries it, and
##   shared: 1
## Nothing in one that's come is trusted: only what's known is taken from it, each
## number and name looked at, and the track read as a room's is.
extends RefCounted

const FlexPiece = preload("res://scripts/flex_piece.gd")
const Replay = preload("res://scripts/replay.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const Liveries = preload("res://scripts/liveries.gd")
const OutdoorRooms = preload("res://scripts/online/outdoor_rooms.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const TrackGeometry = preload("res://scripts/track_geometry.gd")
const Ghost = preload("res://scripts/ghost.gd")

const FORMAT := 1
const MOST_CARS := 40
const LONGEST := 6.0 * 3600.0
## Unpacked (bytes): a small file could say it's enormous.
const BIGGEST := 160 * 1024 * 1024
const UNREADABLE := "That replay couldn't be read."
const NEWER := "That replay needs a newer version of the game."


# --- Going out ------------------------------------------------------------------------

## The other people in it (from an online room; the computer's drivers don't count).
static func people(replay: Dictionary) -> Array:
	return replay.cars.filter(func(c) -> bool: return not c.you and str(c.id) != str(c.car)).map(func(c) -> String: return str(c.name))


## Your best lap in it (or whoever's, if you weren't driving): seconds, or 0.
static func best(replay: Dictionary) -> float:
	var mine := range(replay.cars.size()).filter(func(i) -> bool: return replay.cars[i].you)
	var out := 0.0
	for e in replay.events:
		if float(e.time) > 0.0 and (mine.is_empty() or int(e.car) in mine) and (out <= 0.0 or float(e.time) < out):
			out = float(e.time)
	return out


## The very same track, layout and way round, whoever's copy of it it is and whatever it's called.
static func course_of(track: Dictionary) -> String:
	if OutdoorRooms.id_of(track) != "":
		return Ghost.key_for(track, "").md5_text()
	# (to the centimetre and the degree: they're not quite the same after being sent)
	var say := func(from, keys: Array) -> String:
		return ",".join(keys.map(func(k: String) -> String: return str(roundi(float(from.get(k, 0.0)) * (1.0 if k == "rotation" else 100.0))))) if from is Dictionary else "-"
	# (tape doesn't change a lap)
	var pieces: Array = track.get("pieces", []).filter(func(p: Dictionary) -> bool: return not FlexPiece.is_tape(p.type)).map(func(p: Dictionary) -> String:
		return str(p.type) + ":" + say.call(p, ["length", "x", "y", "rotation", "bend"]) + ("," + ",".join(p.pts.map(func(v) -> String: return str(roundi(float(v) * 100.0)))) if p.get("pts") is Array else ""))
	pieces.sort()
	var line = TrackGeometry.clean_start_line(track.get("startLine"))
	return "|".join([say.call(track, ["trackLength", "trackWidth"]), say.call(track.get("directionArrow"), ["x", "y", "rotation"]),
		say.call(line.a, ["x", "y"]) + "," + say.call(line.b, ["x", "y"]) if line != null else "-"] + pieces).md5_text()


## room_track: the track as a room carries it. you: the name to go by.
## names: with the other people's names.
static func outgoing(replay: Dictionary, room_track: Dictionary, you: String, with_setup: bool, names: bool) -> Dictionary:
	var track := room_track.duplicate(true)
	if not OutdoorRooms.is_outdoor_room(track):
		track.id = str(replay.track.get("id", "")) # (so laps match the ones you've done there)
	var out := {"shared": FORMAT, "track": track}
	for key in ["at", "what", "speedClass", "start", "minutes", "laps", "seconds", "events", "frames", "fine", "line", "version", "test", "fuel"]:
		if replay.has(key):
			out[key] = replay[key]
	out.cars = []
	for i in replay.cars.size():
		var c: Dictionary = replay.cars[i]
		var name := str(c.name)
		if c.you:
			name = you
		elif not names and str(c.id) != str(c.car):
			name = "Driver %d" % int(c.car)
		out.cars.append({"id": str(i + 1), "car": c.car, "name": name, "livery": c.livery if Liveries.is_stock(str(c.livery)) else "blaze", "you": c.you})
	if with_setup and replay.get("setup") is Dictionary:
		out.setup = replay.setup
	return out


## What the list says about it.
static func about(replay: Dictionary, with_setup: bool) -> Dictionary:
	var outdoor: String = OutdoorRooms.id_of(replay.track)
	var lap := best(replay)
	return {"replay": str(replay.id), "driven": int(replay.at), "what": str(replay.what), "title": str(replay.track.get("name", "")),
		"track": outdoor if outdoor != "" else "indoor", "course": course_of(replay.track), "class": str(replay.speedClass), "seconds": float(replay.seconds), "cars": replay.cars.size(),
		"best": lap if lap > 0.0 else null, "setup": with_setup and replay.get("setup") is Dictionary, "test": bool(replay.get("test", false)), "version": str(replay.get("version", ""))}


static func write(path: String, shared: Dictionary) -> bool:
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	return f != null and f.store_var(shared)


# --- Coming in ------------------------------------------------------------------------

## {replay (ready to play), error, note (something to say about it)}. On a thread: it
## looks at every number. (OutdoorRooms.versions() has to be ready.)
static func read(path: String, id: String, by: String) -> Dictionary:
	var no := func(why: String) -> Dictionary: return {"replay": {}, "error": why, "note": ""}
	# Godot's compressed files: "GCPF", how (2: zstd), a block's size, and the size unpacked.
	var raw := FileAccess.open(path, FileAccess.READ)
	if raw == null or raw.get_length() < 16 or raw.get_buffer(4).get_string_from_ascii() != "GCPF" or raw.get_32() != FileAccess.COMPRESSION_ZSTD:
		return no.call(UNREADABLE)
	var block := raw.get_32()
	if block < 256 or block > 1 << 20 or raw.get_32() > BIGGEST:
		return no.call(UNREADABLE)
	raw.close()
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var got = f.get_var() if f != null else null # (never objects)
	return clean(got, id, by)


static func _num(v, least: float, most: float, otherwise := 0.0) -> float:
	return clampf(float(v), least, most) if (v is float or v is int) and is_finite(float(v)) else otherwise


static func _words(v, most: int) -> String:
	var out := ""
	if v is String:
		for c: String in v.left(most * 2).strip_edges():
			var u := c.unicode_at(0)
			if u >= 32 and not (u >= 127 and u < 160) and not (u >= 0x200E and u <= 0x200F) and not (u >= 0x202A and u <= 0x202E) and not (u >= 0x2066 and u <= 0x2069):
				out += c
	return out.left(most)


## Are they all numbers that a car could be at? (Not NaN or infinity.)
static func _sound(rows: PackedFloat32Array) -> bool:
	for v in rows:
		if not (v > -1e7 and v < 1e7):
			return false
	return true


static func clean(got, id: String, by: String) -> Dictionary:
	var no := func(why: String) -> Dictionary: return {"replay": {}, "error": why, "note": ""}
	if not (got is Dictionary) or not (got.get("shared") is int):
		return no.call(UNREADABLE)
	if got.shared > FORMAT or not CarPhysics.SPEED_CLASSES.has(got.get("speedClass")):
		return no.call(NEWER)
	if not (got.get("cars") is Array and got.get("frames") is PackedFloat32Array and got.get("events") is Array and got.get("track") is Dictionary):
		return no.call(UNREADABLE)
	var n: int = got.cars.size()
	var frame: int = n * Replay.STRIDE
	if n < 1 or n > MOST_CARS or got.frames.size() < frame * 2 or got.frames.size() % frame != 0 or not _sound(got.frames):
		return no.call(UNREADABLE)
	var seconds: float = float(got.frames.size() / frame - 1) / Replay.HZ
	if seconds > LONGEST:
		return no.call(UNREADABLE)
	var where := track_of(got.track)
	if where.error != "":
		return no.call(where.error)
	# (Outdoors any will do: the 1:5 cars used to race at more of the tracks.)
	if str(where.track.get("outdoor", "")) == "" and not CarPhysics.suits_track(got.speedClass, where.track):
		return no.call(UNREADABLE)

	var out := {"id": "shared-" + id, "by": by, "at": int(_num(got.get("at"), 0.0, 1e14)), "what": _words(got.get("what"), 60), "track": where.track,
		"speedClass": got.speedClass, "start": _num(got.get("start"), 0.0, seconds), "minutes": int(_num(got.get("minutes"), 0.0, 1440.0)),
		"laps": int(_num(got.get("laps"), 0.0, 10000.0)), "seconds": seconds, "cars": [], "events": [], "frames": got.frames,
		"version": _words(got.get("version"), 30), "test": got.get("test") is bool and got.test,
		"fuel": int(_num(got.get("fuel"), 0.0, 60.0))}
	var theirs := false # (only one is the driver's own)
	for i in n:
		var c = got.cars[i]
		if not (c is Dictionary):
			return no.call(UNREADABLE)
		var you: bool = c.get("you") is bool and c.you and not theirs
		theirs = theirs or you
		var name := _words(c.get("name"), 24)
		out.cars.append({"id": str(i + 1), "car": int(_num(c.get("car"), 1.0, 999.0, i + 1.0)), "name": name if name != "" else "Driver %d" % (i + 1),
			"livery": c.livery if c.get("livery") is String and Liveries.is_stock(c.livery) else "blaze", "you": you})
	var last := 0.0
	for e in got.events:
		if not (e is Dictionary) or out.events.size() >= 100000:
			return no.call(UNREADABLE)
		var t := _num(e.get("t"), 0.0, seconds, -1.0)
		var car := int(_num(e.get("car"), 0.0, 1e6, -1.0))
		if t < last or car < 0 or car >= n: # (they're in the order they happened)
			return no.call(UNREADABLE)
		last = t
		out.events.append({"t": t, "car": car, "laps": int(_num(e.get("laps"), 0.0, 100000.0)), "cross": _num(e.get("cross"), -LONGEST, LONGEST),
			"time": _num(e.get("time"), -1.0, LONGEST, -1.0), "best": _num(e.get("best"), -1.0, LONGEST, -1.0)})
	var fine = _fine(got.get("fine"), n, seconds)
	if not fine.is_empty():
		out.fine = fine
	if got.get("line") is Array and got.line.size() == 4 and got.line.all(func(v) -> bool: return _num(v, -1e4, 1e4, INF) != INF):
		out.line = got.line.map(func(v) -> float: return float(v))
	if got.get("setup") is Dictionary:
		out.setup = setup_of(got.setup, got.speedClass)
	return {"replay": out, "error": "", "note": where.note}


## The finer recording, or nothing if it isn't as this version makes it (it plays without).
static func _fine(got, cars: int, seconds: float) -> Dictionary:
	if not (got is Dictionary and got.get("hz") is int and got.hz == Replay.FINE_HZ and got.get("names") is Array and got.names == Replay.FINE and
			got.get("cars") is Array and got.get("rows") is PackedFloat32Array):
		return {}
	var seen := []
	for i in got.cars:
		if not (i is int) or i < 0 or i >= cars or i in seen:
			return {}
		seen.append(i)
	var row: int = seen.size() * Replay.FINE.size()
	if row == 0 or got.rows.size() < row * 2 or got.rows.size() % row != 0 or got.rows.size() / row > (seconds + 2.0) * Replay.FINE_HZ or not _sound(got.rows):
		return {}
	return {"hz": Replay.FINE_HZ, "names": Replay.FINE.duplicate(), "cars": seen, "rows": got.rows}


## {track, error, note}. An outdoor track that's changed since is still worth watching.
static func track_of(raw: Dictionary) -> Dictionary:
	if not OutdoorRooms.is_outdoor_room(raw):
		var track = TrackLoader.normalise(raw) if raw.get("pieces") is Array else null
		return {"track": track, "error": "" if track != null else UNREADABLE, "note": ""}
	var name := str(raw.outdoor.get("track", ""))
	var title := _words(raw.get("name"), 90)
	if not OutdoorRooms.versions().has(name):
		return {"track": null, "error": "This replay is on %s, which your version of the game doesn't have. Update the game to watch it." % (title if title != "" else "an outdoor track"), "note": ""}
	var ours := raw.duplicate(true)
	ours.outdoor.version = OutdoorRooms.versions()[name]
	var got := OutdoorRooms.from_room(ours)
	if got.error != "":
		return {"track": null, "error": UNREADABLE, "note": ""}
	return {"track": got.track, "error": "", "note": "" if str(raw.outdoor.get("version", "")) == ours.outdoor.version else
		"This track has changed since that was driven, so the cars may not sit quite right"}


static var _fields: Array = []


## Only settings the sheet has, each within what it allows.
static func setup_of(got: Dictionary, cls: String) -> Dictionary:
	if _fields.is_empty():
		for section in JSON.parse_string(FileAccess.get_file_as_string("res://data/setup_fields.json")).sections:
			_fields.append_array(section.fields)
	if cls in CarSetup.BIG and got.get(cls) is Dictionary:
		got = got.duplicate(true)
		CarSetup.modern_big(got[cls], cls)
	var out := CarSetup.default_setup()
	for each: Dictionary in _fields:
		var field := CarSetup.field_for(each, cls)
		for part in CarSetup.parts(field):
			var from = got if part == "" else got.get(part)
			if not (from is Dictionary) or not from.has(field.key):
				continue
			var v = from[field.key]
			var to: Dictionary = out if part == "" else out[part]
			if field.has("options"):
				for o in field.options:
					if typeof(o.value) == typeof(v) and o.value == v or (o.value is float and v is int and o.value == float(v)):
						to[field.key] = o.value
			elif field.has("min") and (v is float or v is int) and is_finite(float(v)):
				to[field.key] = clampf(float(v), float(field.min), float(field.max))
	out.name = _words(got.get("name"), 40)
	return CarSetup.for_class(out, cls)


## A setup from the shared list, tidied: {} if it isn't one.
static func setup_entry(got) -> Dictionary:
	if not (got is Dictionary and got.get("id") is String and (got.get("created") is float or got.get("created") is int)):
		return {}
	var e := {"id": got.id, "created": got.created, "mine": bool(got.get("mine", false)), "class": str(got.get("class", "")), "track": _words(got.get("track"), 40),
		"owner": _words(got.get("owner"), 24), "name": _words(got.get("name"), 60), "title": _words(got.get("title"), 90), "note": _words(got.get("note"), 120), "setup": {}}
	if CarSetup.CLASSES.has(e["class"]) and got.get("setup") is Dictionary:
		e.setup = setup_of(got.setup, e["class"])
	return e

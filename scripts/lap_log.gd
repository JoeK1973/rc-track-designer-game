## Every lap driven since the game started, a session at a time (a practice,
## a race, a stint in a room), for the Lap times page, and saving them as
## spreadsheet files (CSV). The website's lib/lapLog.ts writes the same files.
extends RefCounted

## [{what, track, speed_class, when: "2026-12-15 14:32", laps: [{time, counted,
##   sectors (its three times, null for one that wasn't timed; none at all without a racing line)}],
##   result: [{name, laps, time, best, you}] (a race's finishing order, or empty)}], oldest first.
var sessions: Array = []
var _next := {}
var _race: Variant = null # the session finish() is for


## The laps from now on are a new session's. It's only kept once it has a lap.
func begin(what: String, track: String, speed_class: String) -> void:
	var d := Time.get_datetime_dict_from_system()
	_next = {"what": what, "track": track if track.strip_edges() != "" else "Untitled track", "speed_class": speed_class,
		"when": "%04d-%02d-%02d %02d:%02d" % [d.year, d.month, d.day, d.hour, d.minute], "laps": [], "result": []}
	_race = _next


func add(time: float, counted: bool, sectors := []) -> void:
	if _next.is_empty():
		return
	if _next.laps.is_empty():
		sessions.append(_next)
	_next.laps.append({"time": time, "counted": counted, "sectors": sectors})


## The race just driven is over: its finishing order.
func finish(result: Array) -> void:
	if _race != null:
		_race.result = result


static func counted(session: Dictionary) -> Array:
	return session.laps.filter(func(l) -> bool: return l.counted).map(func(l) -> float: return l.time)


## {laps, best, average, total} of a session's counted laps (best and average null without any).
static func summary(session: Dictionary) -> Dictionary:
	var times := counted(session)
	var total := 0.0
	for t: float in times:
		total += t
	return {"laps": times.size(), "best": times.min() if not times.is_empty() else null,
		"average": total / times.size() if not times.is_empty() else null, "total": total}


## The quickest of each sector in its counted laps, and those as one lap: {best: [s1, s2, s3], ideal}
## (null without one), or null if none were timed.
static func sectors(session: Dictionary) -> Variant:
	var best := [null, null, null]
	for lap: Dictionary in session.laps:
		for k in lap.get("sectors", []).size():
			var t = lap.sectors[k]
			if lap.counted and t != null and (best[k] == null or t < best[k]):
				best[k] = t
	if best == [null, null, null]:
		return null
	return {"best": best, "ideal": null if best.has(null) else best[0] + best[1] + best[2]}


static func _field(text: String) -> String:
	# (a leading =, +, - or @ would be taken for a formula)
	if text != "" and text[0] in ["=", "+", "-", "@"]:
		text = "'" + text
	return "\"%s\"" % text.replace("\"", "\"\"") if text.contains(",") or text.contains("\"") or text.contains("\n") else text


static func csv(list: Array) -> String:
	var out: PackedStringArray = []
	for s: Dictionary in list:
		if not out.is_empty():
			out.append("")
		var sum := summary(s)
		out.append("Session,%s" % _field(s.what))
		out.append("Track,%s" % _field(s.track))
		out.append("Car class,%s" % _field(s.speed_class))
		out.append("Date,%s" % s.when)
		out.append("Laps,%d" % sum.laps)
		out.append("Best lap,%s" % ("%.3f" % sum.best if sum.best != null else ""))
		out.append("Average lap,%s" % ("%.3f" % sum.average if sum.average != null else ""))
		var parts = sectors(s)
		if parts != null:
			out.append("Ideal lap,%s" % ("%.3f" % parts.ideal if parts.ideal != null else ""))
		out.append("")
		out.append("Lap,Time (s),Counted" + (",Sector 1 (s),Sector 2 (s),Sector 3 (s)" if parts != null else ""))
		for i in s.laps.size():
			out.append("%d,%.3f,%s" % [i + 1, s.laps[i].time, "yes" if s.laps[i].counted else "no (cut)"] + ("".join(range(3).map(func(k: int) -> String:
				var each: Array = s.laps[i].get("sectors", [])
				return ",%.3f" % each[k] if k < each.size() and each[k] != null else ",")) if parts != null else ""))
		if not s.result.is_empty():
			out.append("")
			out.append("Position,Driver,Laps,Time (s),Best lap (s)")
			for i in s.result.size():
				var r: Dictionary = s.result[i]
				out.append("%d,%s,%d,%s,%s" % [i + 1, _field(r.name), r.laps, "%.3f" % r.time if r.time > 0.0 else "", "%.3f" % r.best if r.best > 0.0 else ""])
	return "\r\n".join(out) + "\r\n"


static func folder() -> String:
	var docs := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	return (docs if docs != "" else ProjectSettings.globalize_path("user://")).path_join("RC Track Sim/Lap times")


## A file name for these sessions, without characters Windows won't have.
static func file_name(list: Array) -> String:
	var s: Dictionary = list[-1]
	var text := "%s %s" % [s.when.replace(":", ""), "%s %s" % [s.track, s.what] if list.size() == 1 else "all sessions"]
	for c in "\\/:*?\"<>|·":
		text = text.replace(c, "")
	while text.contains("  "):
		text = text.replace("  ", " ")
	return text.strip_edges().left(110)


## Saves them in a new file in dir: its path, or "" if it couldn't.
static func save(list: Array, dir := folder()) -> String:
	if list.is_empty() or (DirAccess.make_dir_recursive_absolute(dir) != OK and not DirAccess.dir_exists_absolute(dir)):
		return ""
	var base := dir.path_join(file_name(list))
	var path := base + ".csv"
	var n := 2
	while FileAccess.file_exists(path):
		path = "%s (%d).csv" % [base, n]
		n += 1
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string("\ufeff" + csv(list)) # (the mark has Excel read names with accents)
	return path if f.get_error() == OK else ""

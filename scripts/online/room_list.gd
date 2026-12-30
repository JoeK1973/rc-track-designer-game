## The rooms open now, for the session browser on the Multiplayer page (the
## website's lib/online/roomList.ts is the same: change both together).
##
## They're the rooms' own documents, without their tracks. A host says every
## minute that it's still there (seenAt, by the database's clock), and what's
## going on, so a room whose host has gone soon drops off the list.
extends RefCounted

const FIELDS := ["hostUid", "hostName", "trackName", "outdoor", "players", "state", "locked", "classes", "seenAt", "createdAt"]
## A room's gone from the list when its host hasn't been heard from for this long.
const GONE_MS := 150000
const STATES := {"lobby": "In the lobby", "practice": "Timed practice", "racing": "Racing", "results": "Race just finished",
	"setup": "Race meeting: setting up", "seeding": "Race meeting: seeding", "qualifying": "Race meeting: qualifying",
	"break": "Race meeting: break", "finals": "Race meeting: finals", "done": "Race meeting: finished"}
const MOST_PASSWORD := 40


## rows: [{code, data (the document's fields), at (the database's time when it was
## read)}]. Newest first: [{code, host, track, outdoor, players, state, locked, classes, mine}].
static func read(rows: Array, uid: String, to_ms: Callable) -> Array:
	var out: Array = []
	for r in rows:
		var d: Dictionary = r.data
		var seen: int = to_ms.call(d.get("seenAt"))
		if seen <= 0 or int(r.at) - seen > GONE_MS:
			continue
		var classes: Array = d.classes if d.get("classes") is Array else []
		var called := str(d.get("trackName", "")).strip_edges().left(60)
		out.append({"code": str(r.code), "host": str(d.get("hostName", "Host")).left(24), "track": called if called != "" else "Unnamed track",
			"outdoor": d.get("outdoor") == true, "players": maxi(1, int(d.players)) if d.get("players") is int or d.get("players") is float else 1,
			"state": STATES.get(str(d.get("state", "lobby")), STATES.lobby), "locked": d.get("locked") == true,
			"classes": classes.slice(0, 12).map(func(c) -> String: return str(c)), "mine": str(d.get("hostUid", "")) == uid, "made": to_ms.call(d.get("createdAt"))})
	out.sort_custom(func(a, b) -> bool: return a.made > b.made if a.made != b.made else a.code < b.code)
	return out


static func tidy_password(raw: String) -> String:
	return raw.strip_edges().left(MOST_PASSWORD)


## What a guest shows the host instead of the password itself, which never
## leaves either computer. It's only good for that guest and that room.
static func proof(code: String, uid: String, password: String) -> String:
	return ("%s:%s:%s" % [code, uid, tidy_password(password)]).sha256_text()


## "Joe's room"
static func room_name(host: String) -> String:
	return host + ("'" if host.to_lower().ends_with("s") else "'s") + " room"

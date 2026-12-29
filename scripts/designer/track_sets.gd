## The track sets the designer offers: your own, then the ones other people
## have made public (official club sets first). The website's lib/trackSets.ts
## does the same: keep them the same.
extends RefCounted


static func whose(s: Dictionary) -> String:
	for key in ["ownerUsername", "ownerName"]:
		if s.get(key) is String and s[key].strip_edges() != "":
			return s[key].strip_edges().left(40)
	return "another player"


## Other people's are named with whose they are.
static func label(s: Dictionary, uid: String) -> String:
	var title := str(s.get("name", "Track set"))
	return title if not is_public(s, uid) else "%s · %s" % [title, whose(s)]


## Somebody else's, which they've shared.
static func is_public(s: Dictionary, uid: String) -> bool:
	return s.has("ownerId") and str(s.ownerId) != uid


## Only what the designer can use: anyone can write a public one.
static func clean(s: Dictionary) -> Dictionary:
	var out := s.duplicate()
	out["pieces"] = (s.pieces if s.get("pieces") is Array else []).filter(func(p) -> bool:
		return p is Dictionary and p.get("type") is String and _number(p.get("length")) and _number(p.get("quantity")))
	return out


static func _number(v) -> bool:
	return v == null or (v is float or v is int) and is_finite(v)


## own: yours. shared: every public one (yours can be among them).
static func offered(own: Array, shared: Array, uid: String) -> Array:
	var by_name := func(a, b) -> bool: return str(a.get("name", "")).naturalnocasecmp_to(str(b.get("name", ""))) < 0
	var mine := own.map(clean)
	mine.sort_custom(by_name)
	var others := shared.filter(func(s) -> bool: return is_public(s, uid)).map(clean)
	others = others.filter(func(s) -> bool: return not s.pieces.is_empty())
	others.sort_custom(func(a, b) -> bool:
		var first: bool = a.get("officialClubTrackSet") == true
		return first if first != (b.get("officialClubTrackSet") == true) else by_name.call(a, b))
	return mine + others


static func _same_pieces(a: Array, b: Array) -> bool:
	var list := func(pieces: Array) -> Array:
		var out := pieces.map(func(p) -> String: return "%s %.4f %.4f" % [p.type, _or(p.get("length"), 0.0), _or(p.get("quantity"), 1.0)])
		out.sort()
		return out
	return list.call(a) == list.call(b)


static func _or(v, otherwise: float) -> float:
	return otherwise if v == null else float(v)


## The id of the copy you already have of somebody else's set, if it still
## has the same pieces ("": none).
static func copy_of(s: Dictionary, sets: Array, uid: String) -> String:
	for mine in sets:
		if mine.get("ownerId") == uid and mine.get("copiedFrom") == s.id and _same_pieces(mine.pieces, s.pieces):
			return mine.id
	return ""


## What to save as your own, private copy of somebody else's set (the times
## are added when it's saved).
static func copied(s: Dictionary, uid: String, display_name: String, username: String, new_id: Callable) -> Dictionary:
	return {
		"name": "%s (Copy)" % str(s.get("name", "Track set")),
		"description": s.description if s.get("description") is String else "",
		"ownerId": uid, "ownerName": display_name, "ownerUsername": username,
		"copiedFrom": s.id,
		"pieces": s.pieces.map(func(p) -> Dictionary: return {"id": new_id.call(), "type": p.type,
			"length": _or(p.get("length"), 0.0), "quantity": _or(p.get("quantity"), 1.0)}),
		"visibility": "private",
		"officialClubTrackSet": false, "officialClubTrackSetBy": null, "officialClubTrackSetAt": null,
	}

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

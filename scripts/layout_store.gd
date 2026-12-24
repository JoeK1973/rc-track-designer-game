## Outdoor track layouts (OutdoorLayout) saved on this computer, one file each
## (user://layouts/<id>.json), and kept in step with the player's profile
## online (Firestore's outdoorLayouts, the document's id the same). Online is
## only written to when a layout has really changed.
extends RefCounted

const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const FirebaseClient = preload("res://scripts/firebase_client.gd")

const DIR := "user://layouts"


static func _path(id: String) -> String:
	return "%s/%s.json" % [DIR, id.validate_filename()]


## What of a layout is saved: the same means there is nothing to write.
static func stamp(l: Dictionary) -> String:
	return JSON.stringify([l.name, l.track, OutdoorLayout.packed(l), l.public]).md5_text()


static func _read(id: String):
	var data = JSON.parse_string(FileAccess.get_file_as_string(_path(id))) if FileAccess.file_exists(_path(id)) else null
	return data if data is Dictionary else null


## The layouts on this computer, newest first.
static func list() -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(DIR):
		return out
	for f in DirAccess.get_files_at(DIR):
		if not f.ends_with(".json"):
			continue
		var l = OutdoorLayout.clean(_read(f.get_basename()))
		if l != null:
			l["id"] = f.get_basename()
			out.append([FileAccess.get_modified_time(DIR.path_join(f)), l])
	out.sort_custom(func(a, b) -> bool: return a[0] > b[0])
	return out.map(func(e) -> Dictionary: return e[1])


## Saves it here. online: the account it's now also saved to, exactly as it is
## ("" = not, or not these changes).
static func write(l: Dictionary, online := "") -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var data := l.duplicate(true)
	var was = _read(l.id)
	data["uid"] = online if online != "" else (str(was.get("uid", "")) if was != null else "")
	data["synced"] = stamp(l) if online != "" else (str(was.get("synced", "")) if was != null else "")
	var f := FileAccess.open(_path(l.id), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true


static func remove(id: String) -> void:
	if FileAccess.file_exists(_path(id)):
		DirAccess.remove_absolute(_path(id))


## Saves a layout here and, signed in, to the player's profile. Gives it an id
## the first time. {ok, online, error: ""}
static func save(l: Dictionary, client) -> Dictionary:
	var signed_in: bool = client != null and client.is_signed_in()
	var was = _read(l.id) if l.id != "" else null
	if l.id == "" or (signed_in and was != null and str(was.get("uid", "")) not in ["", client.uid]):
		l["id"] = FirebaseClient.new_doc_id() # (another account's: this one becomes a copy)
		was = null
	if not write(l):
		return {"ok": false, "online": false, "error": "It couldn't be saved on this computer."}
	if not signed_in:
		return {"ok": true, "online": false, "error": ""}
	var synced := str(was.get("synced", "")) if was != null else ""
	if synced == stamp(l):
		return {"ok": true, "online": true, "error": ""}
	var code: int = await client.save_layout(l, synced == "")
	if code == 200:
		write(l, client.uid)
		return {"ok": true, "online": true, "error": ""}
	return {"ok": true, "online": false, "error": "no connection" if code == 0 else "error %d" % code}


## Deletes it here and from the profile. False if the online copy is still there.
static func delete(l: Dictionary, client) -> bool:
	var was = _read(l.id)
	var online: bool = was == null or str(was.get("synced", "")) != ""
	if online:
		if client == null or not client.is_signed_in() or (was != null and str(was.get("uid", "")) != client.uid):
			return false
		var code: int = await client.firestore_delete("outdoorLayouts/" + l.id)
		if code not in [200, 404]:
			return false
	remove(l.id)
	return true


## The player's layouts: those here and the profile's together. One changed on
## another computer replaces the copy here, unless that has changes of its own.
static func merge(online: Array, uid: String) -> Array:
	for l in online:
		var was = _read(l.id)
		if was == null:
			write(l, uid)
			continue
		var here = OutdoorLayout.clean(was)
		if here != null and stamp(here) == str(was.get("synced", "")) and stamp(l) != stamp(here):
			write(l, uid)
	return list()

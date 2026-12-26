## The track sets the designer offers: yours, then other people's public ones,
## and saving with one of those. A pretend server: nothing goes online.
##   godot --headless --xr-mode off --path . --script res://tools/track_sets_test.gd -- --desktop --no-update
## (Give config/name a name with "dev" in it first. The website's tools/trackSetsCheck.mjs has the same cases.)
extends SceneTree

const Designer = preload("res://scripts/designer/designer.gd")
const DesignStore = preload("res://scripts/designer/design_store.gd")
const FirebaseClient = preload("res://scripts/firebase_client.gd")
const TrackSets = preload("res://scripts/designer/track_sets.gd")

const PIECE := {"id": "a", "type": "straight", "length": 2.0, "quantity": 4}

var failed := 0


class Pretend extends FirebaseClient:
	var own: Array = []
	var shared: Array = []
	var refuse := "" # the field whose question fails
	var saved: Dictionary = {}

	func _token() -> String:
		return "t" if uid != "" else ""

	func _request(_url: String, _method: int, body = null, _type := "application/json", _bearer := "") -> Dictionary:
		if not (body is Dictionary) or not body.has("structuredQuery") or body.structuredQuery.from[0].collectionId != "trackSets":
			return {"code": 404, "data": null}
		var field: String = body.structuredQuery.where.fieldFilter.field.fieldPath
		if field == refuse:
			return {"code": 403, "data": null}
		return {"code": 200, "data": (own if field == "ownerId" else shared).map(func(s) -> Dictionary: return {"document": {
			"name": "x/trackSets/" + s.id, "fields": _value(s).mapValue.fields}})}

	func _value(v) -> Dictionary:
		if v is Dictionary:
			var f := {}
			for k in v:
				f[k] = _value(v[k])
			return {"mapValue": {"fields": f}}
		if v is Array:
			return {"arrayValue": {"values": v.map(_value)}}
		if v is bool:
			return {"booleanValue": v}
		if v is String:
			return {"stringValue": v}
		return {"doubleValue": v}

	func firestore_commit(path: String, data: Dictionary, _mask = null, _server_time: Array = [], _must_exist = null) -> int:
		if path.begins_with("trackDesigns/"):
			saved = data
		return 200


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String, detail = "") -> void:
	print(("ok    " if ok else "FAIL  ") + what + ("" if ok else "   " + str(detail)))
	if not ok:
		failed += 1


func _made(id: String, title: String, owner: String, more := {}) -> Dictionary:
	return {"id": id, "name": title, "ownerId": owner, "pieces": [PIECE]}.merged(more, true)


func _run() -> void:
	if not str(ProjectSettings.get_setting("application/config/name")).contains("dev"):
		_check(false, "run this with a test config/name")
		quit(1)
		return
	var own := [_made("m10", "Mine 10", "me"), _made("m2", "Mine 2", "me")]
	var shared := [_made("z", "Zed hall", "joe", {"ownerUsername": "Joe"}), _made("m2", "Mine 2", "me"), _made("a", "Arena", "sam", {"ownerName": "Sam"}),
		_made("o", "Official", "club", {"officialClubTrackSet": true}), _made("e", "Empty", "sam", {"pieces": []}),
		_made("b", "Bad", "sam", {"pieces": [PIECE, "x", {"type": 3}, {"type": "oval", "length": "long"}]})]
	var got := TrackSets.offered(own, shared, "me")
	_check(got.map(func(s) -> String: return s.id) == ["m2", "m10", "o", "a", "b", "z"], "yours first, then official ones, then the rest by name", got)
	_check(got.map(func(s) -> String: return TrackSets.label(s, "me")) == ["Mine 2", "Mine 10", "Official · another player", "Arena · Sam", "Bad · another player", "Zed hall · Joe"], "other people's say whose they are")
	_check(got[4].pieces.size() == 1, "pieces that make no sense are left out")
	_check(TrackSets.label(DesignStore.BUILT_IN_SET, "me") == DesignStore.BUILT_IN_SET.name, "the built-in one is just itself")

	var client := Pretend.new()
	root.add_child(client)
	await process_frame
	client.uid = "me"
	client._refresh_token = "t"
	client.shared = shared
	var d := Designer.new()
	d.client = client
	root.add_child(d)
	for i in 5:
		await process_frame
	_check(d._sets.item_count == 5 and d.model.track_set_id == "o", "with none of your own, a public one is ready to use", d.model.track_set_id)
	_check(d._palette.get_child_count() == 1, "with its pieces to drag", d._palette.get_child_count())
	d.model.name = "Test"
	d._sets.select(3)
	d._sets.item_selected.emit(3)
	await process_frame
	await d.save_design()
	_check(client.saved.get("trackSetId") == "z", "and the track saves with the one picked", [client.saved.get("trackSetId"), d._message.text])
	client.own = own
	d.refresh_account()
	for i in 5:
		await process_frame
	_check(d.model.track_set_id == "z" and d._sets.selected == 5, "it's still picked when the list changes", d.model.track_set_id)
	client.refuse = "visibility"
	client.shared = []
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FirebaseClient.CACHE_DIR + "/public_track_sets.json"))
	var r: Dictionary = await client.fetch_track_sets()
	_check(r.sets.size() == 2 and r.error != "", "your own still come if the public ones can't", r)
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)

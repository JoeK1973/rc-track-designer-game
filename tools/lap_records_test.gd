## Lap records: the classes with new motors have new leaderboards, and their old
## times aren't shown or counted. A pretend database: nothing goes online.
##   godot --headless --path . --script res://tools/lap_records_test.gd
extends SceneTree

const CarPhysics = preload("res://scripts/car_physics.gd")
const Client = preload("res://scripts/firebase_client.gd")
const Leaderboard = preload("res://scripts/leaderboard_page.gd")
const RENEWED := ["beginner", "club", "pro", "modified", "frontie", "mtc"]

var failed := 0


class Pretend extends Client:
	var store := {}

	func is_signed_in() -> bool:
		return true

	func firestore_get(path: String) -> Dictionary:
		return {"code": 200, "data": store[path]} if store.has(path) else {"code": 404, "data": null}

	func firestore_commit(path: String, fields: Dictionary, _mask = null, _times: Array = [], _must = null) -> int:
		if store.has(path) and store[path].time <= fields.time: # (as firestore.rules)
			return 403
		store[path] = fields
		return 200

	func fetch_lap_records(track_id: String) -> Dictionary:
		var out := store.values().filter(func(r: Dictionary) -> bool: return r.trackId == track_id)
		out.sort_custom(func(a, b) -> bool: return a.time < b.time)
		return {"records": out, "error": ""}


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var boards := {}
	for c: String in CarPhysics.SPEED_CLASSES:
		var b := CarPhysics.board_of(c)
		_check((b != c) == (c in RENEWED) and not boards.has(b), "%s's laps go on \"%s\"" % [c, b])
		boards[b] = true
	var client := Pretend.new()
	client.uid = "me"
	for c: String in ["pro", "f1"]:
		client.store["lapRecords/t_%s_me" % c] = {"trackId": "t", "speedClass": c, "uid": "me", "name": "Old", "time": 10.0, "setupName": ""}
	_check(await client.my_lap_record("t", "pro") == INF, "a time from before the new motors isn't there to beat")
	_check(await client.my_lap_record("t", "f1") == 10.0, "F1 Modern's records carry on")
	_check(await client.save_lap_record("t", "Track", "pro", 11.0, "New", "") == 200, "a slower lap than the old one counts")
	_check(client.store["lapRecords/t_pro_me"].time == 10.0 and client.store["lapRecords/t_pro2_me"].speedClass == "pro2", "and the old one is still stored")
	_check(await client.my_lap_record("t", "pro") == 11.0, "it's the one to beat now")
	var page := Leaderboard.new()
	page.client = client
	root.add_child(page)
	page.open_for({"id": "t", "name": "Track"}, "pro")
	await process_frame
	_check(page._table.text.contains("11.000") and not page._table.text.contains("10.000"), "the page shows only the new time")
	page.speed_class = "f1"
	page._show()
	_check(page._table.text.contains("10.000"), "and F1 Modern's as before")
	page.speed_class = "club"
	page._show()
	_check(page._table.text.begins_with("No lap records"), "a new board starts empty")
	page.queue_free()
	client.free()
	print("passed" if failed == 0 else "%d failed" % failed)
	quit(1 if failed else 0)

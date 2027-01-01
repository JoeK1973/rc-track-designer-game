## Last time's track list shows at once, and the website's takes its place when it comes:
##   godot --headless --xr-mode off --path . --script res://tools/track_cache_test.gd
extends SceneTree

const FirebaseClient = preload("res://scripts/firebase_client.gd")
const SinglePlayerPage = preload("res://scripts/single_player_page.gd")
const CACHE := "user://cache/public_tracks.json"

var fails := 0


## The real client, with the website's answer held back until it's let go.
class Slow extends FirebaseClient:
	signal answer
	var reply := {}
	func _token() -> String: return "t"
	func _request(_url: String, _method: int, _body = null, _type := "application/json", _bearer := "") -> Dictionary:
		await answer
		return reply


func _check(ok: bool, what: String, got = "") -> void:
	fails += 0 if ok else 1
	print("ok    " if ok else "FAIL  ", what, "" if ok else "   got: %s" % [got])


## A track as Firestore sends it.
static func doc(id: String, name: String, updated: String, long := 20) -> Dictionary:
	return {"readTime": str(Time.get_ticks_usec()), "document": {"name": "projects/x/databases/(default)/documents/trackDesigns/" + id, "fields": {
		"name": {"stringValue": name}, "updatedAt": {"timestampValue": updated}, "trackLength": {"integerValue": str(long)}, "trackWidth": {"integerValue": "10"},
		"pieces": {"arrayValue": {"values": [{"mapValue": {"fields": {"type": {"stringValue": "straight"}, "x": {"integerValue": "5"}, "y": {"integerValue": "5"},
			"rotation": {"integerValue": "0"}, "length": {"integerValue": "2"}}}}]}}}}}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var real = FileAccess.get_file_as_bytes(CACHE) if FileAccess.file_exists(CACHE) else null
	if real != null:
		DirAccess.remove_absolute(CACHE)
	var client := Slow.new()
	root.add_child(client)
	client.uid = "me"
	client._refresh_token = "r"
	var page := SinglePlayerPage.new()
	page.client = client
	page.prefs.source = "public"
	root.add_child(page)
	await process_frame
	var names := func() -> Array: return page._shown.map(func(t) -> String: return t.name)
	page.refresh()
	_check(page._status.text.begins_with("Loading") and page._shown.is_empty(), "the first time there's nothing to show yet", page._status.text)
	client.reply = {"code": 200, "data": [doc("a", "Alpha", "2026-12-01T00:00:00Z"), doc("b", "Bravo", "2026-12-02T00:00:00Z")]}
	client.answer.emit()
	await process_frame
	_check(names.call().size() == 2 and FileAccess.file_exists(CACHE), "they come, and they're kept", names.call())

	# The game's opened again.
	page.clear_online()
	page.refresh()
	_check(names.call().size() == 2 and page._status.text.contains("Checking"), "next time they show at once", [names.call(), page._status.text])
	page._pick(page._shown.filter(func(t) -> bool: return t.name == "Bravo")[0])
	client.reply = {"code": 200, "data": [doc("a", "Alpha", "2026-12-01T00:00:00Z"), doc("b", "Bravo 2", "2026-12-04T00:00:00Z", 24), doc("c", "Charlie", "2026-12-05T00:00:00Z")]}
	client.answer.emit()
	await process_frame
	_check(names.call().size() == 3 and names.call().has("Charlie") and not page._status.text.contains("Checking"), "and the new ones take their place", [names.call(), page._status.text])
	_check(page._selected_track().name == "Bravo 2" and page._selected_track().trackLength == 24.0, "the one picked is still picked, as it is now", page._selected_track().name)

	# Another time: the one you had last, not the newest.
	page._pick(page._shown[0])
	var had: String = page._selected_track().name
	var kept: Dictionary = JSON.parse_string(JSON.stringify(page.prefs))
	page.queue_free()
	await process_frame
	page = SinglePlayerPage.new()
	page.client = client
	page.prefs = kept
	names = func() -> Array: return page._shown.map(func(t) -> String: return t.name)
	root.add_child(page)
	await process_frame
	page.refresh()
	_check(page._selected_track() != null and page._selected_track().name == had, "opened again, it's on the track you had", [had, page._selected_track()])
	page._pick(page._shown[-1])
	var now: String = page._selected_track().name
	client.answer.emit()
	await process_frame
	_check(now != had and page._selected_track().name == now, "and stays on the next one you pick when the list's updated", [had, now])

	# No connection.
	page.clear_online()
	page.refresh()
	client.reply = {"code": 0, "data": null}
	client.answer.emit()
	await process_frame
	_check(names.call().size() == 3 and page._status.text.contains("last time"), "with no connection they stay, and it says so", page._status.text)

	# Signed out before the answer came.
	page.clear_online()
	page.refresh()
	client.sign_out()
	page.clear_online()
	client.reply = {"code": 200, "data": [doc("a", "Alpha", "2026-12-01T00:00:00Z")]}
	client.answer.emit()
	await process_frame
	_check(page._online.public == null and client.cached_tracks("public").is_empty(), "signed out, there's nothing left to show")
	client.uid = "somebody else"
	client._refresh_token = "r"
	_check(not FileAccess.file_exists(CACHE) and client.cached_tracks("public").is_empty(), "and whoever signs in next isn't shown the last one's")
	if FileAccess.file_exists(CACHE):
		DirAccess.remove_absolute(CACHE)
	if real != null:
		FileAccess.open(CACHE, FileAccess.WRITE).store_buffer(real)
	print("%d failed" % fails)
	quit(1 if fails else 0)

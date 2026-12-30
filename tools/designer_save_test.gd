## Saving a design when the account won't have it: it's kept on this computer, and says why.
##   godot --headless --path . -s res://tools/designer_save_test.gd
extends SceneTree

const Designer = preload("res://scripts/designer/designer.gd")
const DesignStore = preload("res://scripts/designer/design_store.gd")
const Client = preload("res://scripts/firebase_client.gd")


## An account, without the website.
class Account extends Client:
	var answer := 403
	var its = null
	var sent := {}
	func _ready() -> void: pass
	func is_signed_in() -> bool: return true
	func fetch_profile(): return its
	static func new_doc_id() -> String: return "test"
	func fetch_tracks(_source) -> Dictionary: return {"tracks": [], "error": ""}
	func firestore_list(_path, _a = null, _b = null) -> Dictionary: return {"docs": [], "code": 200}
	func firestore_get(_path) -> Dictionary: return {"data": null, "code": 404}
	func firestore_commit(_path: String, fields: Dictionary, _mask = null, _time: Array = [], _exist = null) -> int:
		sent = fields
		return answer


var failed := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 20:
		await process_frame
	main._open_designer()
	var d = main.designer
	var account := Account.new()
	account.uid = "tester"
	d.add_child(account)
	d.client = account
	d.profile = null
	d.new_design()
	d.model.name = "Save test (delete me)"
	d.model.add_piece({"type": "straight", "length": 2.0}, Vector2(50, 50))
	d.model.track_set_id = "a-real-set"
	await d.save_design()
	var id: String = d.model.local_id
	var kept = DesignStore.read(id) if id != "" else null
	_check(kept is Dictionary and kept.placedPieces.size() == 1, "refused by the account, it's kept on this computer")
	_check(d._message.text.contains("username") and d.model.website_id == "", "and says a username is missing: " + d._message.text)
	d.model.add_piece({"type": "straight", "length": 2.0}, Vector2(30, 30))
	account.its = {"username": "tester", "displayName": "Tester"}
	account.answer = 500
	await d.save_design()
	kept = DesignStore.read(id)
	_check(d.model.local_id == id and kept.placedPieces.size() == 2 and not d._message.text.contains("username"), "again, over the same file: " + d._message.text)
	_check(account.sent.ownerUsername == "tester", "with the username they've made since")
	account.answer = 200
	await d.save_design()
	_check(d.model.website_id == "test" and not d.dirty, "then it goes to their account: " + d._message.text)
	d.new_design()
	d.model.name = "Save test 2 (delete me)"
	d.model.track_set_id = "built-in"
	await d.save_design()
	_check(d.model.local_id != "" and d.model.website_id == "", "without a track set too: " + d._message.text)
	DesignStore.remove(id)
	DesignStore.remove(d.model.local_id)
	print("FAILED %d" % failed if failed else "all passed")
	quit(1 if failed else 0)

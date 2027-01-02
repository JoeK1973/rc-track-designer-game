## Replays → Shared replays: the ones players have shared, to watch (and compare
## laps with in the traces). Yours can be deleted here; an administrator can
## delete any.
## It asks for (request): "back", "sign_in", "watch" (an entry) and "setup" (an entry).
extends "res://scripts/shared_page.gd"

const ReplaysPage = preload("res://scripts/replays_page.gd")
const ReplayBar = preload("res://scripts/replay_bar.gd")

var cloud: # ReplayCloud
	set(value):
		cloud = value
		cloud.progress.connect(func(part: float) -> void:
			if _busy != "":
				_status.text = "Getting it… %d%%" % roundi(part * 100.0))

var _used := 0.0
var _most := 0.0
var _busy := "" # the one being fetched
var _room: Label


func _ready() -> void:
	_begin("Shared replays", "users")
	_choose_track()
	_choose_class()
	_finish()
	_room = UiStyle.label("", 16, UiStyle.DIM, self)


func _cloud() -> Object:
	return cloud


func _ask(track: String, cls: String, mine: bool, after: String) -> Dictionary:
	return await cloud.fetch(track, cls, mine, after)


func _found_in(answer: Dictionary) -> Array:
	_used = answer.used
	_most = answer.most
	return answer.replays


func _remove(id: String) -> String:
	return await cloud.delete(id)


## The one that's being fetched ("": none), and what went wrong with it, or what's been done.
func fetching(id: String, said := "") -> void:
	_busy = id
	_fill()
	if id != "":
		_status.text = "Getting it…"
	elif said != "":
		_status.text = said


func _fill() -> void:
	super()
	_room.visible = cloud.signed_in() and _most > 0.0
	_room.text = "You've used %.1f of your %d MB." % [_used / 1e6, roundi(_most / 1e6)]


func _words(found: Array) -> String:
	if not cloud.signed_in():
		return "Sign in with your RC Track Designer account to watch the replays other players have shared."
	if not found.is_empty():
		return "The newest are first. On a monitor, press Traces while you watch one to compare its laps with yours."
	if _tracks.selected + _classes.selected + _whose.selected > 0:
		return "There aren't any of those."
	return "Nobody has shared one yet. To share one of yours, press Share beside it in Replays."


func _row(e: Dictionary) -> void:
	var row := UiStyle.row(_list)
	row.set_meta("id", e.id)
	var watch := UiStyle.button("", func() -> void: request.emit("watch", e), row, false)
	watch.icon = UiStyle.icon("player-play")
	watch.tooltip_text = "Watch it (%.1f MB)" % (float(e.bytes) / 1e6)
	watch.disabled = _busy != ""
	_about(row, [["%s · %s" % [e.title if str(e.title) != "" else "Untitled track", e.what], 21, Color.WHITE],
			[" · ".join(["by %s" % e.owner, CarSetup.CLASSES.get(e.class, "a newer class"), "best lap %.3f" % float(e.best) if e.best != null else "", ReplayBar.clock(e.seconds),
				"%d cars" % int(e.cars) if e.cars > 1 else "", "Test mode" if e.test else ""].filter(func(t: String) -> bool: return t != "")), 16, UiStyle.ACCENT_TEXT],
			[ReplaysPage._when(e.driven), 15, UiStyle.DIM]])
	if e.setup:
		var setup := UiStyle.button("Save setup", func() -> void: request.emit("setup", e), row, false)
		setup.tooltip_text = "Puts the car's setup with yours, on the setup sheet"
		setup.disabled = _busy != ""
	_delete_button(e, row)

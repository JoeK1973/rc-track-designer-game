## Shared setups (from the main menu, the setup sheet or the pause menu): the ones players have
## shared, to use or save. Yours can be deleted here; an administrator can delete any.
## It asks for (request): "back", "sign_in" and "used" (its class: it's on the sheet now).
extends "res://scripts/shared_page.gd"

const ReplaysPage = preload("res://scripts/replays_page.gd")

var cloud # ReplayCloud
var sheet # SetupSheet
var _said := "" # what's just been done


func _ready() -> void:
	_begin("Shared setups", "tool")
	_choose_class()
	_choose_track()
	_finish()


func _cloud() -> Object:
	return cloud


func _ask(track: String, cls: String, mine: bool, after: String) -> Dictionary:
	return await cloud.setups(track, cls, mine, after)


func _found_in(answer: Dictionary) -> Array:
	return answer.setups


func _remove(id: String) -> String:
	return await cloud.delete_setup(id)


func _not_deleted(error: String) -> void:
	_said = error
	_fill()


## On opening: those for a class ("": them all), for any track and by anyone.
func show_class(cls: String) -> void:
	_classes.select(1 + CarSetup.CLASSES.keys().find(cls)) # (not there: the first, all of them)
	_tracks.select(0)
	_whose.select(0)
	forget()


func forget() -> void:
	_said = ""
	super()


func _more(after: String) -> void:
	_said = ""
	await super(after)


func _words(found: Array) -> String:
	if not cloud.signed_in():
		return "Sign in with your RC Track Designer account to use the setups other players have shared."
	if _said != "":
		return _said
	if found.is_empty():
		return "There aren't any of those yet. To share yours, press Share on the setup sheet."
	return "The newest are first. Use it puts one on your car now; Save only adds it to your own."


func _row(e: Dictionary) -> void:
	var row := UiStyle.row(_list)
	var names := _about(row, [[e.name, 21, Color.WHITE],
			[" · ".join(["by %s" % e.owner, CarSetup.CLASSES.get(e["class"], "a newer class"), e.title if e.title != "" else "any track"]), 16, UiStyle.ACCENT_TEXT],
			[" · ".join([e.note, ReplaysPage._when(e.created)].filter(func(t: String) -> bool: return t != "")), 15, UiStyle.DIM]])
	for l: Label in names.get_children():
		l.tooltip_text = l.text # (all of it)
		l.mouse_filter = MOUSE_FILTER_PASS
	if not e.setup.is_empty(): # (a newer version's class: nothing to put it on)
		UiStyle.button("Lose my changes?" if _sure == "use " + e.id else "Use it", func() -> void: _use(e), row, false)
		UiStyle.button("Save", func() -> void: _keep(e), row, false)
	_delete_button(e, row)


func _under(e: Dictionary) -> String:
	return e.name if e.mine else ("%s, %s" % [e.owner, e.name]).left(60)


## On the sheet, and so on the car. If what's there now isn't saved, it asks first.
func _use(e: Dictionary) -> void:
	if sheet.unsaved(e["class"]) and _sure != "use " + e.id:
		_sure = "use " + e.id
		_said = "Your %s setup has changes you haven't saved. Press again to use this one instead." % CarSetup.CLASSES[e["class"]]
		_fill()
		return
	_sure = ""
	_said = ""
	_fill()
	sheet.use(e.setup, _under(e), e["class"])
	request.emit("used", e["class"])


func _keep(e: Dictionary) -> void:
	var under: String = sheet.add_saved(e.setup, _under(e), e["class"])
	_sure = ""
	_said = "Saved as \"%s\", in Load on the %s setup sheet." % [under, CarSetup.CLASSES[e["class"]]]
	_fill()

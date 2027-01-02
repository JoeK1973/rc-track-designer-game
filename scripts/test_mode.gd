## Is the player in Test mode, and the setups they have there. Test mode is Single player with tester.gd's sliders on the
## car: nothing done in it reaches Single player, online rooms, ghosts or the leaderboards. So it has a setup of its own
## for each class, which starts as the player's own one.
extends RefCounted

const CarSetup = preload("res://scripts/car_setup.gd")

const PATH := "user://test_setup_%s.json"

var on := false
var _own := {} # the player's own setups, while Test mode's are in use


## Goes in. own: each class's setup now. Returns Test mode's.
func enter(own: Dictionary) -> Dictionary:
	on = true
	_own = own
	var out := {}
	for c: String in own:
		var kept = JSON.parse_string(FileAccess.get_file_as_string(PATH % c)) if FileAccess.file_exists(PATH % c) else null
		out[c] = CarSetup.for_class(kept if kept is Dictionary else own[c].duplicate(true), c)
	return out


## Comes out. Returns the player's own setups.
func leave() -> Dictionary:
	on = false
	var own := _own
	_own = {}
	return own


## A class's setup in Test mode, for next time.
func keep(c: String, setup: Dictionary) -> void:
	var f := FileAccess.open(PATH % c, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(setup, "  "))

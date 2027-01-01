## The computer drivers' characters, and how they race each other (no picture needed):
##   godot --headless --xr-mode off --path . --script res://tools/racecraft_test.gd
extends "res://tools/ai_races.gd"

var failures := 0


func check(what: String, ok: bool, detail = "") -> void:
	if not ok:
		failures += 1
	print("%s%s%s" % ["ok    " if ok else "FAIL  ", what, "" if ok else "   %s" % [detail]])


func _init() -> void:
	_characters()
	opt.merge({"laps": "5", "races": "3", "seed": "2"}, true) # (passes are rare on Hard, so one race can have none)
	var alike := _track("aldershot")
	check("cars of a level race cleanly (hard contact under 0.6 a car a minute)", alike.hard / alike.minutes < 0.6, alike)
	check("places change", alike.passes > 0, alike)
	flags["mixed"] = true
	opt.merge({"laps": "7", "races": "1"}, true)
	var mixed := _track("aldershot")
	check("slow cars get lapped", mixed.lapped > 0, mixed)
	check("and give way", mixed.gave >= mixed.lapped * 0.8, mixed)
	check("without much contact", mixed.hard / mixed.minutes < 0.8, mixed)
	print("all passed" if failures == 0 else "%d failed" % failures)
	quit(1 if failures > 0 else 0)


func _characters() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var middle := {}
	var top := 0
	var words := {}
	for level: String in ["easy", "medium", "hard"]:
		var sum := 0.0
		for k in 400:
			var c = Character.make(level, rng.randf(), rng)
			for key: String in Character.KEYS:
				top = maxi(top, c.scores[key])
				if key != "aggression":
					sum += c.scores[key]
			words[c.words()] = true
		middle[level] = sum / 400.0 / (Character.KEYS.size() - 1)
	check("nobody's perfect", top < 100, top)
	check("a harder level's drivers are better", middle.easy + 10.0 < middle.medium and middle.medium + 10.0 < middle.hard, middle)
	check("they aren't all alike", words.size() > 60, words.size())
	check("each has a few words", not words.has(""))

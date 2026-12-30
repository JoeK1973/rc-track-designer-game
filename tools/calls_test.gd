## Checks the race announcer's recorded calls (race_voice.gd, assets/audio/calls).
##   godot --headless --path . --script res://tools/calls_test.gd
extends SceneTree

const RaceVoice = preload("res://scripts/race_voice.gd")

var failures := 0


func check(what: String, ok: bool) -> void:
	print("  ok  " if ok else "FAIL  ", what)
	failures += 0 if ok else 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var v = RaceVoice.new()
	root.add_child(v)
	v.volume = 0.5
	await process_frame
	var fits := true
	for i in range(1, v.CALLS + 1):
		var n: AudioStream = v._calls[str(i)]
		var done: AudioStream = v._calls["Car %d finished" % i]
		fits = fits and n != null and done != null and n.get_length() > 0.3 and n.get_length() < 0.9 and done.get_length() < 1.6
	check("every number is there, and done within its second", fits)
	v.play([{"say": "6", "now": true}])
	check("a car let go is called at once", v._caller.playing and v._caller.stream == v._calls["6"])
	v.play([{"say": "7", "now": true}])
	check("so is the next", v._caller.stream == v._calls["7"] and v._waiting.is_empty())
	v.quiet()
	check("quiet stops it", not v._caller.playing)
	v._spoke_at = -1000
	v.play([{"say": "Car 3 finished", "now": false}, {"say": "Car 1 finished", "now": false}])
	var order: Array = []
	var t0 := Time.get_ticks_msec()
	while v.busy() and Time.get_ticks_msec() - t0 < 6000:
		await process_frame
		if v._caller.playing and (order.is_empty() or order[-1] != v._caller.stream):
			order.append(v._caller.stream)
	check("two finishers are called one after the other (%d ms)" % (Time.get_ticks_msec() - t0),
		order == [v._calls["Car 3 finished"], v._calls["Car 1 finished"]] and Time.get_ticks_msec() - t0 > 2000)
	v.choice = "off"
	v.play([{"say": "2", "now": true}, {"say": "Car 2 finished", "now": false}])
	await process_frame
	await process_frame
	check("nothing with the announcer off", not v._caller.playing and v._waiting.is_empty())
	print("%d failures" % failures)
	quit(1 if failures else 0)

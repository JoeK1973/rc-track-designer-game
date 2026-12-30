## Plays what announcer.gd decides: speech by the computer's own voices and
## the start beeps.
##
## On Windows the voice holds up the whole game: 60 to 300 ms each time it starts
## to say something (Godot makes the sound in the game's own time), and 200 more
## to cut off what's being said (it's still "speaking" for most of a second after
## a word). So there it waits its turn rather than cut anything off, or isn't said
## at all if that takes too long. What's called while cars are racing is recorded
## instead, which costs nothing: each car's number as it's let go at a heat's
## start, and "Car 3 finished" (assets/audio/calls, from tools/calls; on every
## computer). tools/start_lag.gd measures it.
extends Node

const Fuel = preload("res://scripts/fuel.gd")
const RATE := 22050
const LATE := 4000 # ms: how late a lap time, or the like, can be
const FOREVER := 1 << 60
const CALLS := 12 # car numbers recorded
## Which of the computer's voices are men's: they don't say.
const MEN := ["george", "ryan", "thomas", "daniel", "arthur", "oliver", "james", "harry", "alfie", "elliot", "ethan", "noah",
	"david", "mark", "guy", "christopher", "eric", "roger", "steffan", "andrew", "brian", "richard", "william", "liam", "sean", "connor", "mitchell", "luke", "alex", "fred", "tom", "male"]
const WOMEN := ["female", "hazel", "susan", "sonia", "libby", "maisie", "zira", "jenny", "aria"]
const COUNTRIES := {"GB": "British", "US": "American", "AU": "Australian", "IE": "Irish", "CA": "Canadian", "IN": "Indian", "ZA": "South African", "NZ": "New Zealand"}

## "" for the first British man's voice, "off", or a voice's id.
var choice := ""
var volume := 1.0

var _slow := OS.get_name() == "Windows" # the voice holds up the game
var _caller: AudioStreamPlayer # the recorded calls
var _calls := {} # what's said: its recording
var _beeper: AudioStreamPlayer
var _tick: AudioStreamWAV
var _start: AudioStreamWAV
var _voice := ""
var _for := "?"
var _waiting: Array[Dictionary] = [] # [{text, rate, until: ms, too late after that}]
var _spoke_at := -1000


func _ready() -> void:
	_beeper = AudioStreamPlayer.new()
	add_child(_beeper)
	_tick = _tone([880.0], 0.15)
	_caller = AudioStreamPlayer.new()
	_caller.max_polyphony = 2 # (a number can start before the last has quite died away)
	add_child(_caller)
	for i in range(1, CALLS + 1):
		_calls[str(i)] = load("res://assets/audio/calls/%d.ogg" % i)
		_calls["Car %d finished" % i] = load("res://assets/audio/calls/finished_%d.ogg" % i)
	for when in Fuel.WHENS:
		if when != "":
			_calls[Fuel.words(when)] = load("res://assets/audio/calls/fuel_%s.ogg" % when.replace(":", "_"))
	for k in ["out", "full"]:
		_calls[{"out": "Out of fuel", "full": "Full tank"}[k]] = load("res://assets/audio/calls/fuel_%s.ogg" % k)
	_start = _tone([1320.0, 990.0, 1320.0, 990.0, 1320.0, 990.0, 1320.0, 990.0, 1320.0, 990.0], 0.1)


## The English voices this computer has: [{id, label, british, man}], British first.
static func voices() -> Array:
	var out: Array = []
	for v in DisplayServer.tts_get_voices():
		var language := str(v.get("language", "")).replace("-", "_")
		if not language.to_lower().begins_with("en"):
			continue
		var words := str(v.name).to_lower().replace("(", " ").replace(")", " ").split(" ", false)
		var man := false
		var woman := false
		for w in words:
			man = man or w in MEN
			woman = woman or w in WOMEN
		var country := language.get_slice("_", 1).to_upper() if language.contains("_") else ""
		var about: PackedStringArray = []
		if COUNTRIES.has(country):
			about.append(COUNTRIES[country])
		if man != woman:
			about.append("male" if man else "female")
		var short := str(v.name).get_slice(" - ", 0).trim_prefix("Microsoft ").trim_suffix(" Desktop")
		out.append({"id": str(v.id), "label": short + (" (%s)" % ", ".join(about) if not about.is_empty() else ""),
			"british": country == "GB", "man": man and not woman})
	out.sort_custom(func(a, b) -> bool:
		var ka := (0 if a.british else 2) + (0 if a.man else 1)
		var kb := (0 if b.british else 2) + (0 if b.man else 1)
		return ka < kb if ka != kb else a.label.naturalnocasecmp_to(b.label) < 0)
	return out


func _voice_id() -> String:
	if _for != choice:
		_for = choice
		var all := voices()
		_voice = "" if all.is_empty() else str(all[0].id)
		for v in all:
			if v.id == choice:
				_voice = choice
	return _voice


func say(text: String, now := false) -> void:
	if choice == "off":
		return
	if text == "" or volume <= 0.0:
		if now:
			quiet()
		return
	if now:
		_next(text)
	else:
		_waiting.append({"text": text, "until": FOREVER})


## A fuel reminder: recorded, and said even with the race announcer off, as the player asked for it.
func fuel(text: String) -> void:
	if volume > 0.0:
		_next(text)


## A lap time: said even with the race announcer off, in place of any older one.
func lap(text: String) -> void:
	if volume > 0.0:
		_next(text)


## At once, or as soon as what's being said is done; in place of anything waiting.
func _next(text: String) -> void:
	_waiting.clear()
	if (_slow or _caller.playing) and _speaking():
		_waiting.append({"text": text, "until": Time.get_ticks_msec() + LATE})
	else:
		_speak(text, not _slow)


func _speaking() -> bool:
	return _caller.playing or Time.get_ticks_msec() - _spoke_at < 300 or DisplayServer.tts_is_speaking()


## What's still to be said, one at a time: on Windows, Godot's own queue stops
## after the first until something else is said.
func _process(_delta: float) -> void:
	while not _waiting.is_empty() and _waiting[0].until < Time.get_ticks_msec():
		_waiting.pop_front()
	if not _waiting.is_empty() and not _speaking():
		_speak(_waiting.pop_front().text, false)


func _speak(text: String, interrupt: bool) -> void:
	if _calls.has(text):
		_call(text)
		return
	var id := _voice_id()
	if id != "":
		_spoke_at = Time.get_ticks_msec() # (it takes a moment to start)
		DisplayServer.tts_speak(text, id, roundi(volume * 100.0), 1.0, 1.1, 0, interrupt)


## Something's being said, or waiting to be.
func busy() -> bool:
	return not _waiting.is_empty() or _speaking()


func quiet() -> void:
	_waiting.clear()
	_caller.stop()
	if DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()


func play(events: Array) -> void:
	for e in events:
		if e.has("say") and str(e.say).is_valid_int() and _calls.has(str(e.say)): # (a car let go: on the second, whatever's being said)
			if choice != "off":
				_call(str(e.say))
		elif e.has("say"):
			say(e.say, e.now)
		else:
			_beep(_tick if e.beep == "tick" else _start)


func _call(text: String) -> void:
	if volume > 0.0:
		_caller.volume_db = linear_to_db(volume)
		_caller.stream = _calls[text]
		_caller.play()


func _beep(what: AudioStreamWAV) -> void:
	if volume > 0.0:
		_beeper.volume_db = linear_to_db(volume)
		_beeper.stream = what
		_beeper.play()


## Notes one after another, each `length` seconds.
static func _tone(notes: Array, length: float) -> AudioStreamWAV:
	var n := int(RATE * length)
	var data := PackedByteArray()
	data.resize(n * 2 * notes.size())
	for k in notes.size():
		for i in n:
			var amp := minf(1.0, minf(i / 100.0, (n - i) / 200.0))
			data.encode_s16((k * n + i) * 2, int(sin(TAU * float(notes[k]) * i / RATE) * amp * 0.35 * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav

## Plays what announcer.gd decides: speech by the computer's own voices and
## the start beeps.
extends Node

const RATE := 22050
## Which of the computer's voices are men's: they don't say.
const MEN := ["george", "ryan", "thomas", "daniel", "arthur", "oliver", "james", "harry", "alfie", "elliot", "ethan", "noah",
	"david", "mark", "guy", "christopher", "eric", "roger", "steffan", "andrew", "brian", "richard", "william", "liam", "sean", "connor", "mitchell", "luke", "alex", "fred", "tom", "male"]
const WOMEN := ["female", "hazel", "susan", "sonia", "libby", "maisie", "zira", "jenny", "aria"]
const COUNTRIES := {"GB": "British", "US": "American", "AU": "Australian", "IE": "Irish", "CA": "Canadian", "IN": "Indian", "ZA": "South African", "NZ": "New Zealand"}

## "" for the first British man's voice, "off", or a voice's id.
var choice := ""
var volume := 1.0

var _beeper: AudioStreamPlayer
var _tick: AudioStreamWAV
var _start: AudioStreamWAV
var _voice := ""
var _for := "?"
var _waiting: Array[String] = []
var _spoke_at := -1000


func _ready() -> void:
	_beeper = AudioStreamPlayer.new()
	add_child(_beeper)
	_tick = _tone([880.0], 0.15)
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
		_waiting.clear()
		_speak(text, true)
	else:
		_waiting.append(text)


## A lap time: said even with the race announcer off, in place of any older one.
func lap(text: String) -> void:
	if volume > 0.0:
		_waiting.clear()
		_speak(text, true)


## What's still to be said, one at a time: on Windows, Godot's own queue stops
## after the first until something else is said.
func _process(_delta: float) -> void:
	if not _waiting.is_empty() and Time.get_ticks_msec() - _spoke_at > 300 and not DisplayServer.tts_is_speaking():
		_speak(_waiting.pop_front(), false)


func _speak(text: String, interrupt: bool) -> void:
	var id := _voice_id()
	if id != "":
		_spoke_at = Time.get_ticks_msec() # (it takes a moment to start)
		DisplayServer.tts_speak(text, id, roundi(volume * 100.0), 1.0, 1.1, 0, interrupt)


## Something's being said, or waiting to be.
func busy() -> bool:
	return not _waiting.is_empty() or Time.get_ticks_msec() - _spoke_at < 300 or DisplayServer.tts_is_speaking()


func quiet() -> void:
	_waiting.clear()
	if DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()


func play(events: Array) -> void:
	for e in events:
		if e.has("say"):
			say(e.say, e.now)
		elif volume > 0.0:
			_beeper.volume_db = linear_to_db(volume)
			_beeper.stream = _tick if e.beep == "tick" else _start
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

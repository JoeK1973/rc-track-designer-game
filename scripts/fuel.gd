## A 1:5 petrol car's fuel tank: what the engine burns, what's left in time and laps,
## the reminders the player chose, and running out. main.gd feeds the throttle through
## it, and scripts/pits.gd says where it can be filled.
##
## Fuel is counted in minutes of racing, and a tank lasts the time that was set however hard
## it's raced (Joe, 31 Dec 2026: his 5 minutes had only lasted 4). It lasts longer driven
## gently or stood ticking over, never less.
extends RefCounted

const CarPhysics = preload("res://scripts/car_physics.gd")

## Tanks to choose from (minutes; 0: no refuelling). 30 is the real one's (Joe).
const TANKS := [0, 30, 20, 15, 10, 5]
## What it burns ticking over, against flat out at top revs; and what it burns racing, on
## average, measured from the computer's laps (tools/ai_laps.gd prints it).
const IDLE_USE := 0.08
const RACING := 0.2
const EASY := 0.75 # driven less hard than this, against the computer's laps, it uses less
const FILL := 10.0 # s, an empty tank to a full one, whatever its size
const COUGH := 4.0 # s of fuel at which it starts to splutter
const SMOOTH := 40.0 # s, about: what's left in minutes goes by how it's been driven lately
const WHENS := ["", "percent:50", "percent:25", "percent:20", "percent:15", "percent:10", "percent:5",
	"minutes:10", "minutes:5", "minutes:3", "minutes:2", "minutes:1", "laps:5", "laps:3", "laps:2", "laps:1"]
const HOWS := ["voice", "beep", "message"]
## Three reminders: when, and how it tells you (there's always a message too).
const REMINDERS := [["minutes:3", "voice"], ["minutes:1", "voice"], ["", "voice"]]

var tank := 1800.0 # s at racing pace
var left := 1800.0
var use := 1.0 # what it's burning lately: 1 racing, less driven gently
var _hard := 1.0 # how hard it's been driven lately, against the computer's laps
var lap_uses: Array[float] = [] # the last few whole laps'
var reminders: Array = REMINDERS

var _said := {} # reminders given since the tank was last above them
var _lap_from := -1.0 # what it had burnt when this lap began (-1: not a whole lap)
var _burnt := 0.0
var _cough := 0.0


func _init(minutes := 30, reminds: Array = REMINDERS) -> void:
	tank = minutes * 60.0
	left = tank
	reminders = reminds


## What a real engine would burn, against the computer's racing laps.
static func burn_rate(throttle: float, revs: float) -> float:
	return (IDLE_USE + (1.0 - IDLE_USE) * throttle * minf(revs / CarPhysics.TOP_REVS, 1.1)) / RACING


## The throttle the engine really gives: spluttering on the last of the fuel, then nothing.
func feed(throttle: float, dt: float) -> float:
	if left <= 0.0:
		return 0.0
	if left < minf(COUGH, tank * 0.02):
		_cough = fmod(_cough + dt, 0.55)
		return throttle if _cough < 0.3 else 0.0
	return throttle


func burn(throttle: float, revs: float, dt: float) -> void:
	if left <= 0.0:
		return
	_hard += (burn_rate(throttle, revs) - _hard) * (1.0 - exp(-dt / SMOOTH))
	use = minf(1.0, _hard / EASY)
	_burnt += minf(left, use * dt)
	left = maxf(0.0, left - use * dt)


func fill(dt: float) -> void:
	left = minf(tank, left + tank / FILL * dt)
	for i in reminders.size():
		if _said.has(i) and not _due(reminders[i][0]):
			_said.erase(i)


func full() -> bool:
	return left >= tank


func out() -> bool:
	return left <= 0.0


func part() -> float:
	return left / tank


## How much longer it'll last, driven as it has been (s).
func time_left() -> float:
	return left / clampf(use, 0.6, 1.8)


## In laps, once there's been a whole one (-1: not yet).
func laps_left() -> float:
	if lap_uses.is_empty():
		return -1.0
	var sum := 0.0
	for u in lap_uses:
		sum += u
	return left / maxf(0.1, sum / lap_uses.size())


## Over the start line. whole: whether the lap just done was all driven.
func lap(whole: bool) -> void:
	if whole and _lap_from >= 0.0:
		lap_uses.append(_burnt - _lap_from)
		if lap_uses.size() > 3:
			lap_uses.pop_front()
	_lap_from = _burnt


## Carried to the pits: this lap won't say what one uses.
func broken_lap() -> void:
	_lap_from = -1.0


func _due(when: String) -> bool:
	var n := float(when.get_slice(":", 1))
	match when.get_slice(":", 0):
		"percent":
			return part() * 100.0 <= n
		"minutes":
			return time_left() <= n * 60.0
		"laps":
			return laps_left() >= 0.0 and laps_left() <= n
	return false


## Reminders that have just come due: the last of them, as {text, how} ({}: none).
func due() -> Dictionary:
	var out := {}
	if left <= 0.0:
		return out
	for i in reminders.size():
		if reminders[i][0] != "" and not _said.has(i) and _due(reminders[i][0]):
			_said[i] = true
			out = {"text": words(reminders[i][0]), "how": reminders[i][1]}
	return out


## What a reminder says, which is also its recording's name in race_voice.gd.
static func words(when: String) -> String:
	var n := int(when.get_slice(":", 1))
	match when.get_slice(":", 0):
		"percent":
			return "%d percent fuel left" % n
		"minutes":
			return "%d minute%s of fuel left" % [n, "" if n == 1 else "s"]
		"laps":
			return "%d lap%s of fuel left" % [n, "" if n == 1 else "s"]
	return ""


## For the Options page.
static func when_label(when: String) -> String:
	var n := int(when.get_slice(":", 1))
	match when.get_slice(":", 0):
		"percent":
			return "%d%% left" % n
		"minutes":
			return "%d minute%s left" % [n, "" if n == 1 else "s"]
		"laps":
			return "%d lap%s left" % [n, "" if n == 1 else "s"]
	return "Off"


## Saved reminders, made safe.
static func clean(saved) -> Array:
	var out := REMINDERS.duplicate(true)
	if saved is Array:
		for i in mini(saved.size(), out.size()):
			var r = saved[i]
			if r is Array and r.size() == 2 and r[0] in WHENS and r[1] in HOWS:
				out[i] = [str(r[0]), str(r[1])]
	return out


## For the display: {part, time, laps (-1: not known yet), low, out}.
func state() -> Dictionary:
	return {"part": part(), "time": time_left(), "laps": laps_left(), "low": part() <= 0.1 or time_left() <= 60.0, "out": out()}

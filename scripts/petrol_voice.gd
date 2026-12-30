## The 1:5 car's engine: a small two-stroke with a tuned pipe. It plays single
## turns of the real engine, cut out of recordings of it at ten speeds, pulling
## and slowing (assets/audio/petrol.bin, made by tools/tc5/sound/make_bank.py), end to end
## at whatever speed the engine is turning. On top of those: gear whine,
## tyres on tarmac, the steering servo and knocks.
## The website's petrolVoice.ts is the same: keep them in step.
extends RefCounted

const Biquad = preload("res://scripts/car_audio.gd").Biquad
const FILE := "res://assets/audio/petrol.bin"
const BANDS: Array[float] = [56.0, 100.0, 122.0, 148.0, 176.0, 206.0, 238.0, 274.0, 314.0, 360.0] # turns a second
const RUNS := 4
const TURNS := 5
const N := 512 # samples a turn
const TAIL := 96 # of the last run, fading out under the next
const RUN := TURNS * N + TAIL
const BLOCK := 32
const FIRST_TEETH := 34.0
const IDLE := 55.0 # turns a second

var running := true # (false: out of fuel, and only rolling)
var rate := 44100.0
var _bank := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()
var _turn := IDLE # turns a second now
var _load := 0.0
var _wheel := 0.0
var _slip := 0.0
var _servo := 0.0
var _level := 0.0
var _firing := 1.0
var _at := 0.0 # samples into this run
var _run := 0
var _last := 1
var _wander := 0.0
var _ph_mesh := 0.0
var _ph_servo := 0.0
var _thud := 0.0
var _clack := 0.0
var _lp := Biquad.new()
var _bp_roll := Biquad.new()
var _bp_scrub := Biquad.new()
var _lp_thud := Biquad.new()
var _bp_clack := Biquad.new()


func _init(mix_rate := 44100.0) -> void:
	rate = mix_rate
	_rng.seed = 5
	var raw := FileAccess.get_file_as_bytes(FILE)
	_bank.resize(raw.size() / 2)
	for i in _bank.size():
		_bank[i] = raw.decode_s16(i * 2) / 32768.0
	_lp.setup(0, 6000.0, 0.7, rate)
	_bp_roll.setup(1, 700.0, 0.5, rate)
	_bp_scrub.setup(1, 1500.0, 1.1, rate)
	_lp_thud.setup(0, 260.0, 0.9, rate)
	_bp_clack.setup(1, 1700.0, 2.0, rate)


## turn: engine turns a second; load: 0 slowing to 1 pulling hard; wheel: wheel
## turns a second; hit: a knock's speed (0: none); loud: 0 to 1.
func render(frames: int, turn: float, load: float, wheel: float, slip: float, servo: float, hit: float, loud: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(frames)
	if _bank.size() < 2 * BANDS.size() * RUNS * RUN:
		return out
	var inv := 1.0 / rate
	var t := BLOCK * inv
	if hit > 0.0:
		_thud = minf(1.0, hit * 0.3)
		_clack = minf(0.5, hit * 0.15)
	var thud_fall := pow(0.001, inv / 0.2)
	var clack_fall := pow(0.001, inv / 0.05)
	var band_size := RUNS * RUN
	var slowing := BANDS.size() * band_size
	var i := 0
	while i < frames:
		# It picks up quickly and runs down more slowly.
		_turn += (turn - _turn) * (1.0 - exp(-t / (0.045 if turn > _turn else 0.13)))
		_load += (load - _load) * (1.0 - exp(-t / 0.035))
		_wheel += (wheel - _wheel) * (1.0 - exp(-t / 0.03))
		_slip += (slip - _slip) * (1.0 - exp(-t / 0.08))
		_servo += (servo - _servo) * (1.0 - exp(-t / 0.04))
		var was := _level
		_level += (loud - _level) * (1.0 - exp(-t / 0.08))
		# Ticking over, it hunts up and down a little.
		_wander += (_rng.randf() * 2.0 - 1.0 - _wander) * 0.02
		var idling := clampf(1.0 - (_turn - 60.0) / 60.0, 0.0, 1.0)
		var f := maxf(20.0, _turn * (1.0 + _wander * (0.06 + 0.3 * idling)))
		var b := 0
		while b < BANDS.size() - 2 and f > BANDS[b + 1]:
			b += 1
		var up := clampf(log(f / BANDS[b]) / log(BANDS[b + 1] / BANDS[b]), 0.0, 1.0)
		var pull := clampf(_load, 0.0, 1.0)
		var high := clampf((f - 60.0) / 190.0, 0.0, 1.0)
		_firing += ((1.0 if running else 0.0) - _firing) * (1.0 - exp(-t / 0.05))
		var engine := (0.2 + 0.8 * pow(high, 0.8)) * (0.5 + 0.5 * pull) * _firing
		var a00 := (1.0 - up) * pull * engine
		var a01 := (1.0 - up) * (1.0 - pull) * engine
		var a10 := up * pull * engine
		var a11 := up * (1.0 - pull) * engine
		var whine := 0.02 * minf(1.0, _wheel / 25.0) * (0.3 + 0.7 * pull)
		var roll := 0.1 * pow(minf(_wheel / 50.0, 1.3), 0.9)
		var scrub := clampf((_slip - 0.5) * 0.12, 0.0, 0.3) * minf(1.0, _wheel / 4.0)
		var servo_gain := clampf((_servo - 0.6) * 0.008, 0.0, 0.03)
		_lp.setup(0, 3500.0 + 4000.0 * high + 9000.0 * pull * high, 0.7, rate)
		_bp_roll.setup(1, 450.0 + 900.0 * minf(_wheel / 50.0, 1.2), 0.5, rate)
		var step := f * N * inv
		var d_mesh := _wheel * 72.0 / 24.0 * 63.0 * inv # (the first pair's teeth meeting)
		var d_servo := (900.0 + minf(_servo, 10.0) * 50.0) * inv
		var from := b * band_size
		for k in BLOCK:
			_at += step
			if _at >= TURNS * N:
				_at -= TURNS * N
				_last = _run
				_run = (_run + 1 + _rng.randi() % (RUNS - 1)) % RUNS
			var n := int(_at)
			var part := _at - n
			var p := from + _run * RUN + n
			var q := p + band_size
			var s := a00 * lerpf(_bank[p], _bank[p + 1], part) + a10 * lerpf(_bank[q], _bank[q + 1], part)
			s += a01 * lerpf(_bank[p + slowing], _bank[p + slowing + 1], part) + a11 * lerpf(_bank[q + slowing], _bank[q + slowing + 1], part)
			if n < TAIL - 1:
				var o := from + _last * RUN + TURNS * N + n
				var r := o + band_size
				var fade := _at / (TAIL - 1)
				s = s * fade + (1.0 - fade) * (a00 * _bank[o] + a10 * _bank[r] + a01 * _bank[o + slowing] + a11 * _bank[r + slowing])
			s = _lp.process(s)
			var w1 := _rng.randf() * 2.0 - 1.0
			var w2 := _rng.randf() * 2.0 - 1.0
			_ph_mesh = fmod(_ph_mesh + d_mesh, 1.0)
			_ph_servo = fmod(_ph_servo + d_servo, 1.0)
			s += sin(_ph_mesh * TAU) * whine * (0.7 + 0.3 * w1)
			s += _bp_roll.process(w1) * roll + _bp_scrub.process(w2) * scrub
			s += (2.0 * _ph_servo - 1.0) * servo_gain
			if _thud > 0.0005:
				s += _lp_thud.process(w2) * _thud * 2.5
				_thud *= thud_fall
			if _clack > 0.0005:
				s += _bp_clack.process(w1) * _clack
				_clack *= clack_fall
			s *= lerpf(was, _level, float(k) / BLOCK) * 1.15
			s = s / (1.0 + 0.25 * s * s)
			out[i] = Vector2(s, s)
			i += 1
	return out

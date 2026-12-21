## Black rubber scuffs on the barriers where cars hit them, building up as
## they race: a knock leaves a faint smudge, a big hit or a long scrape a dark
## streak, and the same spot hit again gets darker.
##
## Like the tyre marks (TyreMarks), worked out from how each car is seen to
## move, 20 times a second, so every car leaves them: a sudden change of
## speed with a barrier beside the car, pushing it away from the barrier, is
## a hit. The barriers are the physics' own (TrackColliders' segments). A
## replay works its hits out from its frames on a worker thread, starts with
## clean barriers and puts them back as it plays; going back starts again;
## when it closes the session's come back.
##
## Each scuff is a small Decal facing out of the barrier, so it lies on
## whatever the barrier looks like (beam, pipe, wall, water barrier). The
## most there can be depends on the detail level; past that the oldest go.
extends Node3D

const CarVisual = preload("res://scripts/car_visual.gd")

const HZ := 20
## A hit: speed changed by this much (m/s) between samples, mostly away
## from a barrier within REACH (m) of the car's middle (plus the barrier's
## own half width). Braking hard changes it by under 1 m/s a sample.
const HIT_DV := 1.4
const REACH := 0.3
## Hits this close (m) along the same barrier face build up one scuff.
const SAME := 0.12
## How strong a hit's scuff is: from HIT_DV up to FULL_DV m/s (a single
## hit at most 0.65, so the same spot hit again shows darker).
const FULL_DV := 4.0
## Where on the barrier (m above the ground) and how tall.
const HEIGHT := 0.03
const TALL := 0.05
## The most scuffs at each detail level (the headset is a step lower).
const LEVELS := {"low": 24, "medium": 48, "high": 80, "ultra": 120}

## One hit: x, z (where on the barrier face), nx, nz (out of it), tangential
## speed (m/s, signed along (-nz, nx)), strength 0..1, the replay frame.
const HV := 7

var _colliders = null # TrackColliders
var _ground: Callable # (x, z) -> height
var _most := 80
var _scuffs: Array = [] # [x, z, nx, nz, length, strength, Decal]
var _textures: Array = []

# The session's own hits, as they happened.
var _live := PackedFloat32Array()
var _live_prev := {} # car visual's instance id: [p0, p1, clock of p1, samples so far]
var _clock := 0.0
var _next_sample := 0.0
var _shown := 0 # how many hits (of the list being shown) have scuffs

# A replay's.
var _replay_hits := PackedFloat32Array()
var _replay_task := -1
var _replay_done := false
var _applied := 0
var _replaying := false


## The track's colliders (TrackColliders) and a ground height function.
func setup(colliders, ground: Callable) -> void:
	_colliders = colliders
	_ground = ground
	if _textures.is_empty():
		for k in 3:
			_textures.append(_scuff_texture(k))


func set_level(level: String, in_vr: bool) -> void:
	var lv: String = {"low": "low", "medium": "low", "high": "medium", "ultra": "high"}.get(level, "low") if in_vr else level
	var most: int = LEVELS.get(lv, 48)
	if most != _most:
		_most = most
		_rebuild()


func _exit_tree() -> void:
	if _replay_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_replay_task)
		_replay_task = -1


# --- Finding hits ---------------------------------------------------------------

## The hit (if any) when a car went p0 -> p1 -> p2 (dt apart), appended to
## `out`. Safe from any thread.
func _hit(p0: Vector3, p1: Vector3, p2: Vector3, dt: float, frame: int, out: PackedFloat32Array) -> void:
	if _colliders == null or dt <= 0.0:
		return
	var v1 := Vector2(p1.x - p0.x, p1.z - p0.z) / dt
	var v2 := Vector2(p2.x - p1.x, p2.z - p1.z) / dt
	# Put back on the track: nothing.
	if v1.length() > 40.0 or v2.length() > 40.0:
		return
	var dv := v2 - v1
	if dv.length() < HIT_DV:
		return
	var segs: PackedFloat64Array = _colliders.segments
	var best := INF
	var hit := []
	for idx: int in _colliders.near(p1.x, p1.z):
		if idx >= _colliders.seg_count:
			continue
		var k := idx * 5
		var rb := segs[k + 4]
		var ax := segs[k]
		var ay := segs[k + 1]
		var abx := segs[k + 2] - ax
		var aby := segs[k + 3] - ay
		var len_sq := abx * abx + aby * aby
		var t := 0.0
		if len_sq > 1e-12:
			t = clampf(((p1.x - ax) * abx + (p1.z - ay) * aby) / len_sq, 0.0, 1.0)
		var q := Vector2(ax + abx * t, ay + aby * t)
		var to := Vector2(p1.x, p1.z) - q
		var d := to.length()
		if d < 1e-4 or d > REACH + rb or d >= best:
			continue
		var n := to / d
		# Pushed away from this barrier.
		if dv.dot(n) < 0.6 * dv.length():
			continue
		best = d
		hit = [q + n * rb, n]
	if hit.is_empty():
		return
	var at: Vector2 = hit[0]
	var n: Vector2 = hit[1]
	var along := Vector2(-n.y, n.x)
	var s := 0.35 + 0.3 * clampf((dv.length() - HIT_DV) / (FULL_DV - HIT_DV), 0.0, 1.0)
	out.append_array([at.x, at.y, n.x, n.y, v1.dot(along), s, frame])


## Every frame while driving: the cars as drawn and the time that passed.
func update_live(cars: Array, dt: float) -> void:
	if _replaying:
		return
	_clock += dt
	if _clock < _next_sample:
		return
	_next_sample = maxf(_next_sample + 1.0 / HZ, _clock)
	var seen := {}
	for v in cars:
		if v == null or not is_instance_valid(v) or not v.visible:
			continue
		var id: int = v.get_instance_id()
		seen[id] = true
		var p: Vector3 = v.position
		var prev: Array = _live_prev.get(id, [])
		if prev.is_empty():
			_live_prev[id] = [p, p, _clock, 1]
			continue
		if int(prev[3]) >= 2:
			_hit(prev[0], prev[1], p, _clock - float(prev[2]), 0, _live)
		_live_prev[id] = [prev[1], p, _clock, int(prev[3]) + 1]
	for id in _live_prev.keys():
		if not seen.has(id):
			_live_prev.erase(id)
	_show_upto(_live, _live.size())


# --- Replays --------------------------------------------------------------------

func begin_replay(replay: Dictionary) -> void:
	if _replay_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_replay_task)
	_replaying = true
	_replay_hits = PackedFloat32Array()
	_replay_done = false
	_applied = 0
	_clear()
	_replay_task = WorkerThreadPool.add_task(_work_out_replay.bind(replay))


## On a worker thread: every hit in the replay, in order of its frames.
func _work_out_replay(replay: Dictionary) -> void:
	var out := PackedFloat32Array()
	var frames: PackedFloat32Array = replay.get("frames", PackedFloat32Array())
	var n: int = replay.get("cars", []).size()
	var stride: int = 10 # Replay.STRIDE
	if n > 0:
		var count := frames.size() / (stride * n)
		for k in range(2, count):
			for i in n:
				var a := ((k - 2) * n + i) * stride
				var b := ((k - 1) * n + i) * stride
				var c := (k * n + i) * stride
				if frames[a + 9] < 0.5 or frames[b + 9] < 0.5 or frames[c + 9] < 0.5:
					continue
				_hit(Vector3(frames[a], frames[a + 1], frames[a + 2]), Vector3(frames[b], frames[b + 1], frames[b + 2]),
					Vector3(frames[c], frames[c + 1], frames[c + 2]), 1.0 / HZ, k, out)
	_replay_hits = out
	_replay_done = true


func update_replay(t: float) -> void:
	if not _replaying:
		return
	if _replay_task >= 0:
		if not _replay_done:
			return
		WorkerThreadPool.wait_for_task_completion(_replay_task)
		_replay_task = -1
	var frame := int(t * HZ)
	if _applied > 0 and int(_replay_hits[(_applied - 1) * HV + 6]) > frame:
		_applied = 0
		_clear()
	while _applied * HV < _replay_hits.size() and int(_replay_hits[_applied * HV + 6]) <= frame:
		_applied += 1
	_show_upto(_replay_hits, _applied * HV)


func end_replay() -> void:
	if not _replaying:
		return
	if _replay_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_replay_task)
		_replay_task = -1
	_replaying = false
	_replay_hits = PackedFloat32Array()
	_rebuild()


# --- Scuffs ---------------------------------------------------------------------

func _clear() -> void:
	for s in _scuffs:
		if is_instance_valid(s[6]):
			(s[6] as Decal).queue_free()
	_scuffs.clear()
	_shown = 0


func _rebuild() -> void:
	_clear()
	if _replaying:
		_show_upto(_replay_hits, _applied * HV)
	else:
		_show_upto(_live, _live.size())


## Scuffs for hits[_shown..upto].
func _show_upto(hits: PackedFloat32Array, upto: int) -> void:
	while _shown < upto:
		_add(hits, _shown)
		_shown += HV


func _add(hits: PackedFloat32Array, e: int) -> void:
	var at := Vector2(hits[e], hits[e + 1])
	var n := Vector2(hits[e + 2], hits[e + 3])
	var slide := absf(hits[e + 4])
	var s := hits[e + 5]
	var length := clampf(0.05 + 0.05 * slide, 0.05, 0.3)
	for sc in _scuffs:
		if Vector2(sc[2], sc[3]).dot(n) > 0.8 and Vector2(sc[0], sc[1]).distance_to(at) < SAME:
			sc[5] = 1.0 - (1.0 - float(sc[5])) * (1.0 - s)
			sc[4] = maxf(float(sc[4]), length)
			_place(sc)
			return
	if _scuffs.size() >= _most:
		var old: Array = _scuffs.pop_front()
		if is_instance_valid(old[6]):
			(old[6] as Decal).queue_free()
	var d := Decal.new()
	# Varied by where it is, so a replay's look the same as the session's.
	d.texture_albedo = _textures[absi(int(at.x * 97.0) + int(at.y * 61.0)) % _textures.size()]
	d.cull_mask = 0xFFFFF & ~CarVisual.LAYER
	d.normal_fade = 0.4
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.distance_fade_enabled = true
	d.distance_fade_begin = 30.0
	d.distance_fade_length = 8.0
	add_child(d)
	var sc := [at.x, at.y, n.x, n.y, length, s, d]
	_scuffs.append(sc)
	_place(sc)


## A scuff's decal: its +y out of the barrier, x along it.
func _place(sc: Array) -> void:
	var d: Decal = sc[6]
	var n := Vector3(sc[2], 0.0, sc[3])
	var along := Vector3(-n.z, 0.0, n.x)
	d.transform = Transform3D(Basis(along, n, along.cross(n)), Vector3(sc[0], _ground.call(sc[0], sc[1]) + HEIGHT, sc[1]))
	d.size = Vector3(float(sc[4]), 0.08, TALL)
	d.modulate = Color(1, 1, 1, clampf(float(sc[5]), 0.0, 1.0))


## A rubber smudge: dark streaks along it, soft at the ends and edges.
static func _scuff_texture(variant: int) -> ImageTexture:
	var w := 128
	var h := 32
	var im := Image.create(w, h, true, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 11 + variant * 7
	noise.frequency = 0.08
	for y in h:
		var v := (y + 0.5) / h * 2.0 - 1.0
		var across := 1.0 - v * v
		for x in w:
			var u := (x + 0.5) / w * 2.0 - 1.0
			var ends := clampf((1.0 - absf(u)) * 3.0, 0.0, 1.0)
			# Streaks along the scuff, broken up.
			var streak := 0.5 + 0.5 * noise.get_noise_2d(x * 0.15, y * 2.2)
			var blot := 0.5 + 0.5 * noise.get_noise_2d(x * 1.0 + 300.0, y * 1.0)
			var a := clampf(across * ends * (0.35 + 0.9 * streak) * (0.6 + 0.6 * blot), 0.0, 1.0)
			im.set_pixel(x, y, Color(0.035, 0.035, 0.04, a * 0.92))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

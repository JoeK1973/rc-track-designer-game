## Tyre marks that build up as the cars race: black rubber where a tyre slides
## on the tarmac or the carpet, and worn, flattened grass where cars run
## across it (a little each time, more when they slide).
##
## Marks come from how each car is seen to move, sampled 20 times a second,
## so every car leaves them: yours, the computer's and other people's
## online. A replay works its own out from its frames (on a worker thread
## when it opens), starts with a clean track and builds them up as it plays.
## Going back in it starts again from the clean track. When it closes, the
## session's own marks come back.
##
## Drawn as ground decals, one per 5 m square that has a mark in it (the rest
## cost nothing), each with a small texture updated a few times a second.
## The drawing is done on a worker thread; a big redraw (going back in a
## replay, the replay closing, a change of detail) into new tiles, swapped in
## when it's ready.
## The cars are on their own layer (CarVisual.LAYER), which the decals leave
## alone.
extends Node3D

const CarVisual = preload("res://scripts/car_visual.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const GroundKind = preload("res://scripts/ground_kind.gd")

const HZ := 20
const TILE_PX := 256
## Metres per texture pixel: 2 cm, 4 cm on Low.
const CELL := 0.02
const LOW_CELL := 0.04

## Where the tyres touch, in the car's own frame (nose along +x), rear first.
## Where the wheels sit from the 4WD car's (the frontie's: CarSetup shift).
var shift := Vector3.ZERO
const WHEELS := [Vector3(-CarPhysics.CAR_B, 0.0, 0.082), Vector3(-CarPhysics.CAR_B, 0.0, -0.082),
	Vector3(CarPhysics.CAR_A, 0.0, 0.082), Vector3(CarPhysics.CAR_A, 0.0, -0.082)]

## Rubber from a tyre sliding sideways on a hard surface: none below
## SLIDE_FROM m/s, RUBBER a sample by SLIDE_FULL.
const SLIDE_FROM := 0.5
const SLIDE_FULL := 2.0
const RUBBER := 1.0
## Carpet (indoors) only scuffs: this much of it.
const CARPET := 0.12
## Grass worn a sample: a little from rolling over it at speed, more sliding.
const WEAR_ROLL := 0.09
const WEAR_SLIDE := 0.4
## A wheel higher than this (m) above the ground is in the air.
const AIRBORNE := 0.035
## How wide a tyre's mark is (m).
const TYRE_W := 0.034
## How much the marks shade the ground (ambient occlusion), and how rough
## they are (fully: worn rubber). Most of a dark road's brightness is
## reflected sky, so colour alone hardly shows.
const MARK_SHADE := 0.05
const MARK_ROUGH := 1.0

const RUBBER_KIND := 0
const WEAR_KIND := 1
## One mark: from x0, z0 to x1, z1, its kind, its strength, the replay frame.
const EV := 7

## How dark each looks at its strongest, and its colour (sRGB bytes).
const RUBBER_ALPHA := 0.88
const WEAR_ALPHA := 0.5
const RUBBER_RGB := [8, 8, 9]
const WEAR_RGB := [86, 76, 44]


class Tile:
	var rubber := PackedFloat32Array()
	var wear := PackedFloat32Array()
	var bytes := PackedByteArray()
	var touched := PackedInt32Array() # pixels changed since their colour was worked out
	var all := false # too many to list: work out every pixel's
	var dirty := false

	func touch(k: int) -> void:
		if not all:
			touched.append(k)
			if touched.size() > TILE_PX * TILE_PX:
				all = true
				touched = PackedInt32Array()

	func _init() -> void:
		rubber.resize(TILE_PX * TILE_PX)
		wear.resize(TILE_PX * TILE_PX)
		bytes.resize(TILE_PX * TILE_PX * 4)

	## The colour of every touched pixel, from how much of each it has.
	func colour() -> void:
		if all:
			touched = PackedInt32Array()
			for k in TILE_PX * TILE_PX:
				if rubber[k] > 0.0 or wear[k] > 0.0:
					touched.append(k)
			all = false
		for k in touched:
			var ar := rubber[k] * RUBBER_ALPHA
			var aw := wear[k] * WEAR_ALPHA * (1.0 - ar)
			var a := ar + aw
			var o := k * 4
			if a > 0.0:
				bytes[o] = int((RUBBER_RGB[0] * ar + WEAR_RGB[0] * aw) / a)
				bytes[o + 1] = int((RUBBER_RGB[1] * ar + WEAR_RGB[1] * aw) / a)
				bytes[o + 2] = int((RUBBER_RGB[2] * ar + WEAR_RGB[2] * aw) / a)
			bytes[o + 3] = int(a * 255.0)
		if not touched.is_empty():
			touched = PackedInt32Array()
			dirty = true


var _kind: GroundKind # null indoors: all carpet
var _terrain = null # OutdoorTrack.Terrain, or null (flat carpet)
var _cell := CELL
var _level := "high"
var _in_vr := false
var _tiles := {} # Vector2i: Tile
var _decals := {} # Vector2i: [Decal, ImageTexture]
var _drawn := 0 # how much of the marks being shown is drawn (floats)
var _draw_in := 0.0 # till the next lot is drawn
# The drawing under way on a worker thread: into _tiles, or afresh into new
# tiles; up to which mark; the pictures of the tiles it changed.
var _task := -1
var _task_fresh := false
var _task_upto := 0
var _task_tiles := {}
var _task_images := []
var _images := {} # Vector2i: Image, waiting to go to the graphics card

# The session's own marks, as they were made.
var _live := PackedFloat32Array()
var _live_prev := {} # car visual's instance id: [position, quaternion, clock]
var _clock := 0.0
var _next_sample := 0.0

# A replay's: worked out when it opens, put down as it plays.
var _replay_marks := PackedFloat32Array()
var _replay_task := -1
var _replay_done := false
var _applied := 0 # how many of _replay_marks are due (marks)
var _replaying := false

## More than this many marks to draw at once (floats) are drawn afresh, into
## new tiles.
const BIG := 1500 * EV


## Outdoors: the ground's kinds (GroundKind) and terrain (OutdoorTrack.Terrain).
## Indoors: both null (flat carpet).
func setup(kind: GroundKind, terrain) -> void:
	_kind = kind
	_terrain = terrain
	# Thin marks seen along the ground (as from a car or the rostrum) need
	# the sharper filtering, or they fade into the smaller mipmaps.
	RenderingServer.decals_set_filter(RenderingServer.DECAL_FILTER_LINEAR_MIPMAPS_ANISOTROPIC)


## Detail level (GraphicsQuality's) and whether it's the headset.
func set_level(level: String, in_vr: bool) -> void:
	_level = level
	_in_vr = in_vr
	var lv: String = {"low": "low", "medium": "low", "high": "medium", "ultra": "high"}.get(level, "low") if in_vr else level
	var cell := LOW_CELL if lv == "low" else CELL
	if cell != _cell:
		_cell = cell
		_redraw()


func _exit_tree() -> void:
	_wait(_replay_task)
	_replay_task = -1
	_wait(_task)
	_task = -1


static func _wait(task: int) -> void:
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)


# --- Making marks -------------------------------------------------------------

func _ground(x: float, z: float) -> float:
	return _terrain.height_at(x, z) if _terrain != null else 0.0


## The marks a car makes going from (p0, q0) to (p1, q1) in dt seconds,
## added to `out` (frame: the replay frame it's from). Safe from any thread.
func _marks_between(p0: Vector3, q0: Quaternion, p1: Vector3, q1: Quaternion, dt: float, frame: int, out: PackedFloat32Array) -> void:
	var flat := Vector2(p1.x - p0.x, p1.z - p0.z).length()
	# Put back on the track (or still): nothing.
	if flat > 0.1 + dt * 40.0 or dt <= 0.0:
		return
	if flat < 0.003 and q0.dot(q1) > 0.99999:
		return
	var nose := q1 * Vector3.RIGHT
	var side := Vector3(-nose.z, 0.0, nose.x).normalized()
	for w in WHEELS.size():
		var b: Vector3 = p1 + q1 * ((WHEELS[w] as Vector3) + shift)
		if b.y - _ground(b.x, b.z) > AIRBORNE:
			continue
		var a: Vector3 = p0 + q0 * ((WHEELS[w] as Vector3) + shift)
		var v := (b - a) / dt
		v.y = 0.0
		var lat := absf(v.dot(side))
		var grass := _kind != null and _kind.at(b.x, b.z) == GroundKind.GRASS
		var s := 0.0
		if grass:
			s = WEAR_ROLL * clampf(v.length() / 3.0, 0.0, 1.0) + WEAR_SLIDE * clampf((lat - 0.3) / 2.0, 0.0, 1.0)
		else:
			s = RUBBER * clampf((lat - SLIDE_FROM) / (SLIDE_FULL - SLIDE_FROM), 0.0, 1.0) * (1.0 if w < 2 else 0.6)
			if _kind == null:
				s *= CARPET
		if s > 0.002:
			out.append_array([a.x, a.z, b.x, b.z, WEAR_KIND if grass else RUBBER_KIND, s, frame])


## Every frame while driving: the cars as drawn (hidden ones skipped) and
## the time that passed.
func update_live(cars: Array, dt: float) -> void:
	if _replaying:
		return
	_clock += dt
	if _clock >= _next_sample:
		_next_sample = maxf(_next_sample + 1.0 / HZ, _clock)
		var seen := {}
		for v in cars:
			if v == null or not is_instance_valid(v) or not v.visible:
				continue
			var id: int = v.get_instance_id()
			seen[id] = true
			var prev: Array = _live_prev.get(id, [])
			if not prev.is_empty():
				_marks_between(prev[0], prev[1], v.position, v.quaternion, _clock - float(prev[2]), 0, _live)
			_live_prev[id] = [v.position, v.quaternion, _clock]
		for id in _live_prev.keys():
			if not seen.has(id):
				_live_prev.erase(id)
	_catch_up(_live, _live.size(), dt)


# --- Replays ------------------------------------------------------------------

## A replay opens: a clean track, its marks worked out on a worker thread.
func begin_replay(replay: Dictionary) -> void:
	_wait(_replay_task)
	_replaying = true
	_replay_marks = PackedFloat32Array()
	_replay_done = false
	_applied = 0
	_start_over()
	_replay_task = WorkerThreadPool.add_task(_work_out_replay.bind(replay))


## On a worker thread: every mark in the replay, in order of its frames.
func _work_out_replay(replay: Dictionary) -> void:
	var out := PackedFloat32Array()
	var frames: PackedFloat32Array = replay.get("frames", PackedFloat32Array())
	var n: int = replay.get("cars", []).size()
	var stride: int = 10 # Replay.STRIDE
	if n > 0:
		var count := frames.size() / (stride * n)
		var dt := 1.0 / HZ
		for k in range(1, count):
			for i in n:
				var a := ((k - 1) * n + i) * stride
				var b := (k * n + i) * stride
				if frames[a + 9] < 0.5 or frames[b + 9] < 0.5:
					continue
				_marks_between(Vector3(frames[a], frames[a + 1], frames[a + 2]),
					Quaternion(frames[a + 3], frames[a + 4], frames[a + 5], frames[a + 6]).normalized(),
					Vector3(frames[b], frames[b + 1], frames[b + 2]),
					Quaternion(frames[b + 3], frames[b + 4], frames[b + 5], frames[b + 6]).normalized(),
					dt, k, out)
	_replay_marks = out
	_replay_done = true


## Every frame of a replay: the marks made up to t (seconds into it).
func update_replay(t: float, dt: float) -> void:
	if not _replaying:
		return
	if _replay_task >= 0:
		if not _replay_done:
			return
		_wait(_replay_task)
		_replay_task = -1
	var frame := int(t * HZ)
	# Gone back: start again from a clean track.
	if _applied > 0 and int(_replay_marks[(_applied - 1) * EV + 6]) > frame:
		_applied = 0
		_start_over()
	while _applied * EV < _replay_marks.size() and int(_replay_marks[_applied * EV + 6]) <= frame:
		_applied += 1
	_catch_up(_replay_marks, _applied * EV, dt)


## The replay closes: the session's own marks again.
func end_replay() -> void:
	if not _replaying:
		return
	_wait(_replay_task)
	_replay_task = -1
	_replaying = false
	_replay_marks = PackedFloat32Array()
	_redraw()


# --- Drawing ------------------------------------------------------------------

## Everything drawn again (after a change of detail, or a replay closing).
func _redraw() -> void:
	_start_over()
	_catch_up(_replay_marks if _replaying else _live, _applied * EV if _replaying else _live.size(), 0.0)


## A clean track: nothing drawn (any drawing under way is forgotten).
func _start_over() -> void:
	_wait(_task)
	_task = -1
	_task_tiles = {}
	_task_images = []
	_images.clear()
	_tiles = {}
	_drawn = 0
	_draw_in = 0.0
	_sync_decals()


## Draws marks[_drawn..upto] a few times a second, on a worker thread (a lot
## at once is drawn afresh into new tiles; what's there stays meanwhile), and
## sends a changed tile's picture to the graphics card each frame.
func _catch_up(marks: PackedFloat32Array, upto: int, dt: float) -> void:
	_draw_in -= dt
	if _finish_drawing(false):
		if upto < _drawn:
			_start_over()
		if upto > _drawn and (_draw_in <= 0.0 or upto - _drawn > BIG):
			_draw_in = 1.0 / 5.0
			_task_fresh = upto - _drawn > BIG
			_task_upto = upto
			_task_tiles = {} if _task_fresh else _tiles
			_task_images = []
			var from := 0 if _task_fresh else _drawn
			_task = WorkerThreadPool.add_task(_draw.bind(_task_tiles, marks.slice(from, upto), _cell, _task_images))
	_upload()


## The drawing under way, if it's done (or `wait`): its tiles and pictures
## taken up. True if nothing is under way now.
func _finish_drawing(wait: bool) -> bool:
	if _task < 0:
		return true
	if not wait and not WorkerThreadPool.is_task_completed(_task):
		return false
	_wait(_task)
	_task = -1
	if _task_fresh:
		_tiles = _task_tiles
		_images.clear()
	_task_tiles = {}
	_drawn = _task_upto
	for it in _task_images:
		_images[it[0]] = it[1]
	_task_images = []
	_sync_decals()
	return true


## For tests: everything due drawn, and on the graphics card, now.
func settle() -> void:
	_finish_drawing(true)
	var upto := _applied * EV if _replaying else _live.size()
	if upto != _drawn:
		_draw_in = 0.0
		_catch_up(_replay_marks if _replaying else _live, upto, 0.0)
		_finish_drawing(true)
	while not _images.is_empty():
		_upload()


## On a worker thread: `marks` drawn into `tiles`, and a picture of each
## changed tile added to `images` ([key, Image]).
static func _draw(tiles: Dictionary, marks: PackedFloat32Array, cell: float, images: Array) -> void:
	_put_down(tiles, marks, 0, marks.size(), cell)
	for key: Vector2i in tiles:
		var t: Tile = tiles[key]
		t.colour()
		if t.dirty:
			t.dirty = false
			images.append([key, Image.create_from_data(TILE_PX, TILE_PX, false, Image.FORMAT_RGBA8, t.bytes)])


## Marks from..to (indexes into a list of marks) drawn into `tiles`.
static func _put_down(tiles: Dictionary, marks: PackedFloat32Array, from: int, to: int, cell: float) -> void:
	# The same darkness whatever the pixel size: wider pixels take less a dot.
	var per := minf(1.0, CELL / cell) * 0.9
	var last: Tile = null
	var last_key := Vector2i.ZERO
	for e in range(from, to, EV):
		var x0 := marks[e] / cell - 0.5
		var z0 := marks[e + 1] / cell - 0.5
		var dx := marks[e + 2] / cell - 0.5 - x0
		var dz := marks[e + 3] / cell - 0.5 - z0
		var rubber := int(marks[e + 4]) == RUBBER_KIND
		var amount := marks[e + 5] * per
		# Soft dots a pixel apart, in lanes across the tyre's width, each dot
		# shared between the four pixels around it.
		var length := sqrt(dx * dx + dz * dz)
		var steps := maxi(1, ceili(length))
		var wide := TYRE_W / cell
		var lanes := maxi(1, ceili(wide))
		var sx := 0.0
		var sz := 0.0
		if length > 0.001:
			sx = -dz / length * wide / lanes
			sz = dx / length * wide / lanes
		for lane in lanes:
			var o := lane - (lanes - 1) * 0.5
			for k in steps:
				var f := (k + 0.5) / steps
				var gx := x0 + dx * f + sx * o
				var gz := z0 + dz * f + sz * o
				var i := floori(gx)
				var j := floori(gz)
				var fx := gx - i
				var fz := gz - j
				var a00 := amount * (1.0 - fx) * (1.0 - fz)
				var a10 := amount * fx * (1.0 - fz)
				var a01 := amount * (1.0 - fx) * fz
				var a11 := amount * fx * fz
				if (i & 255) == 255 or (j & 255) == 255:
					# Across a tile's edge: a pixel at a time.
					_add(tiles, i, j, rubber, a00)
					_add(tiles, i + 1, j, rubber, a10)
					_add(tiles, i, j + 1, rubber, a01)
					_add(tiles, i + 1, j + 1, rubber, a11)
					continue
				# All four in one tile (nearly always): straight in.
				var key := Vector2i(i >> 8, j >> 8)
				if key != last_key or last == null:
					last_key = key
					last = tiles.get(key)
					if last == null:
						last = Tile.new()
						tiles[key] = last
				var p := ((j & 255) << 8) + (i & 255)
				# Building up: each pass darkens what's left to darken.
				if rubber:
					last.rubber[p] += a00 * (1.0 - last.rubber[p])
					last.rubber[p + 1] += a10 * (1.0 - last.rubber[p + 1])
					last.rubber[p + 256] += a01 * (1.0 - last.rubber[p + 256])
					last.rubber[p + 257] += a11 * (1.0 - last.rubber[p + 257])
				else:
					last.wear[p] += a00 * (1.0 - last.wear[p])
					last.wear[p + 1] += a10 * (1.0 - last.wear[p + 1])
					last.wear[p + 256] += a01 * (1.0 - last.wear[p + 256])
					last.wear[p + 257] += a11 * (1.0 - last.wear[p + 257])
				if not last.all:
					last.touch(p)
					last.touch(p + 1)
					last.touch(p + 256)
					last.touch(p + 257)


static func _add(tiles: Dictionary, i: int, j: int, rubber: bool, amount: float) -> void:
	if amount <= 0.001:
		return
	var ti := i >> 8 # (TILE_PX is 256)
	var tj := j >> 8
	var key := Vector2i(ti, tj)
	var t: Tile = tiles.get(key)
	if t == null:
		t = Tile.new()
		tiles[key] = t
	var k := ((j - (tj << 8)) << 8) + i - (ti << 8)
	# Building up: each pass darkens what's left to darken.
	if rubber:
		t.rubber[k] += amount * (1.0 - t.rubber[k])
	else:
		t.wear[k] += amount * (1.0 - t.wear[k])
	t.touch(k)


## A decal for every tile, and none for tiles gone.
func _sync_decals() -> void:
	for key in _decals.keys():
		if not _tiles.has(key):
			var d: Decal = _decals[key][0]
			if is_instance_valid(d):
				d.queue_free()
			_decals.erase(key)
	for key: Vector2i in _tiles:
		if not _decals.has(key):
			_decals[key] = _new_decal(key)


## A tile's decal, reaching just above and below the ground in it.
static var _orm_tex: ImageTexture


static func _orm() -> ImageTexture:
	if _orm_tex == null:
		# As big as a tile's: the decals' shared texture sheet is mipmapped as
		# a whole, and a tiny one would blend with its neighbours there when
		# seen from afar, and shine.
		var im := Image.create(TILE_PX, TILE_PX, false, Image.FORMAT_RGBA8)
		im.fill(Color(MARK_SHADE, MARK_ROUGH, 0.0))
		_orm_tex = ImageTexture.create_from_image(im)
	return _orm_tex


func _new_decal(key: Vector2i) -> Array:
	var im0 := Image.create(TILE_PX, TILE_PX, false, Image.FORMAT_RGBA8)
	var tex := ImageTexture.create_from_image(im0)
	var size := TILE_PX * _cell
	var x0 := key.x * size
	var z0 := key.y * size
	var lo := INF
	var hi := -INF
	for a in 9:
		for b in 9:
			var h := _ground(x0 + size * a / 8.0, z0 + size * b / 8.0)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	var d := Decal.new()
	d.size = Vector3(size, hi - lo + 0.2, size)
	d.position = Vector3(x0 + size / 2.0, (lo + hi) / 2.0, z0 + size / 2.0)
	d.texture_albedo = tex
	# The marks shade the ground too (see MARK_SHADE). One flat texture does
	# for every tile, mixed in by the marks' own alpha.
	d.texture_orm = _orm()
	d.cull_mask = 0xFFFFF & ~CarVisual.LAYER
	# Onto the ground, not up the side of a kerb or a barrier.
	d.normal_fade = 0.35
	d.upper_fade = 0.05
	d.lower_fade = 0.05
	d.distance_fade_enabled = true
	d.distance_fade_begin = 60.0
	d.distance_fade_length = 15.0
	add_child(d)
	return [d, tex]


## One changed tile's picture to the graphics card.
func _upload() -> void:
	while not _images.is_empty():
		var key: Vector2i = _images.keys()[0]
		var im: Image = _images[key]
		_images.erase(key)
		if _decals.has(key):
			# A new texture each time: a decal doesn't see its texture change.
			var tex := ImageTexture.create_from_image(im)
			(_decals[key][0] as Decal).texture_albedo = tex
			_decals[key][1] = tex
			return

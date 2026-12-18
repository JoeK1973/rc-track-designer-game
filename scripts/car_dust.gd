## Dust and grass clippings thrown up by the cars on the outdoor tracks:
## clippings and a puff of soil from wheels on the grass, and a little pale
## dust from tyres sliding on the tarmac.
##
## It works from how each car is seen to move (where it is drawn, frame to
## frame), not from the physics, so it is the same for your car, the
## computer's, other people's online and every car in a replay, and replays
## need nothing extra saved.
##
## Cheap enough for VR: one small pool of particles moved here, drawn as two
## MultiMeshes (clippings: small solid flecks; dust: soft see-through
## puffs), no shadows cast. Detail sets how many there may be; VR is a step
## lighter, and Low has the fewest.
extends Node3D

const CarPhysics = preload("res://scripts/car_physics.gd")

## Most particles at once, by detail level (clippings, dust).
const LEVELS := {
	"low": [60, 24],
	"medium": [160, 60],
	"high": [320, 110],
	"ultra": [480, 160],
}
const VR_LEVELS := {"low": "low", "medium": "low", "high": "medium", "ultra": "high"}

## Where the tyres touch, in the car's own frame (nose along +x).
const REAR := [Vector3(-CarPhysics.CAR_B, 0.0, 0.082), Vector3(-CarPhysics.CAR_B, 0.0, -0.082)]
const FRONT := [Vector3(CarPhysics.CAR_A, 0.0, 0.082), Vector3(CarPhysics.CAR_A, 0.0, -0.082)]

## Clippings per second from a wheel on the grass, for each m/s of speed and
## of sideways slide; soil puffs the same way.
const CLIP_SPEED := 9.0
const CLIP_SLIDE := 20.0
const PUFF_SPEED := 1.1
const PUFF_SLIDE := 3.0
## Pale dust from a tyre sliding on a hard surface, per m/s past SLIDE_FROM.
const SLIDE_FROM := 0.8
const SLIDE_PUFF := 5.0
## Above the ground by more than this (m), the car is in the air: nothing.
const AIRBORNE := 0.035

const GRASS := 1
const HARD := 2

const CLIP_STRIDE := 12 # position 3, velocity 3, age, life, tilt, turn, turning speed (0: landed), shade
const PUFF_STRIDE := 10 # position 3, velocity 3, age, life, size, shade

var _clips := PackedFloat32Array()
var _puffs := PackedFloat32Array()
var _max_clips := 320
var _max_puffs := 110
var _level := "high"
var _in_vr := false

var _clip_mm: MultiMesh
var _puff_mm: MultiMesh
var _grass_colour := Color(0.24, 0.37, 0.09)
var _soil := Color(0.6, 0.52, 0.4)
var _pale := Color(0.58, 0.56, 0.52)

var _map: Image # the grass map (assets/grass/<track>.png), or null
var _field = null # LaneLine: > 0 on the racing surface
var _terrain = null # OutdoorTrack.Terrain: the ground's height
var _cars := {} # instance id: {at, emit: [clips, puffs, slide] carried over}
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _clip_victim := 0 # when full, the next one to make way
var _puff_victim := 0
var _clip_buf := PackedFloat32Array()
var _puff_buf := PackedFloat32Array()


## For the outdoor track in `dir`: its terrain (OutdoorTrack.Terrain) and
## field (LaneLine).
func setup(dir: String, terrain, field) -> void:
	_terrain = terrain
	_field = field
	var name := dir.get_file()
	var map_path := "res://assets/grass/%s.png" % name
	if ResourceLoader.exists(map_path):
		var tex := load(map_path) as Texture2D
		if tex != null:
			_map = tex.get_image()
			if _map != null:
				if _map.is_compressed():
					_map.decompress()
				_map.convert(Image.FORMAT_RGB8)
	var colours = JSON.parse_string(FileAccess.get_file_as_string("res://assets/grass/colours.json"))
	if colours is Dictionary and colours.get(name) is Array:
		var c: Array = colours[name]
		_grass_colour = Color(float(c[0]), float(c[1]), float(c[2]))
	_rng.seed = hash(name)
	_build_meshes()
	_apply_level()


## Detail level (GraphicsQuality's) and whether it's the headset.
func set_level(level: String, in_vr: bool) -> void:
	_level = level
	_in_vr = in_vr
	_apply_level()


func _apply_level() -> void:
	var lv: String = VR_LEVELS.get(_level, "low") if _in_vr else _level
	var l: Array = LEVELS.get(lv, LEVELS.low)
	_max_clips = l[0]
	_max_puffs = l[1]
	if _clip_mm == null:
		return
	_clips.resize(mini(_clips.size(), _max_clips * CLIP_STRIDE))
	_puffs.resize(mini(_puffs.size(), _max_puffs * PUFF_STRIDE))
	_clip_mm.instance_count = _max_clips
	_puff_mm.instance_count = _max_puffs
	_clip_victim = 0
	_puff_victim = 0
	_clip_buf = _blank(_max_clips)
	_puff_buf = _blank(_max_puffs)
	_upload()


## Clears everything in the air (a replay jumping, a new session).
func clear() -> void:
	_clips.resize(0)
	_puffs.resize(0)
	_cars.clear()
	_upload()


## Every frame: the cars as drawn (Node3Ds, hidden ones skipped) and how much
## time passed for them (0 while a replay is paused: everything holds still).
func update(cars: Array, step: float) -> void:
	if _clip_mm == null:
		return
	if step > 0.0:
		_time += step
		var seen := {}
		for v in cars:
			if v == null or not is_instance_valid(v) or not v.visible:
				continue
			var id: int = v.get_instance_id()
			seen[id] = true
			_car(id, v, step)
		for id in _cars.keys():
			if not seen.has(id):
				_cars.erase(id)
		_move(minf(step, 0.1))
	_upload()


## One car: how it moved since last time, and what its tyres throw up.
func _car(id: int, v: Node3D, step: float) -> void:
	# (The cars sit straight in the world node, as this does.)
	var at := v.position
	var q := v.quaternion
	var c: Dictionary = _cars.get(id, {})
	if c.is_empty():
		_cars[id] = {"at": at, "emit": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]}
		return
	var was: Vector3 = c.at
	c.at = at
	var vel := (at - was) / step
	vel.y = 0.0
	var speed := vel.length()
	# Put back on the track, or a replay jumped: start again from here.
	if speed > 30.0 or speed < 0.3:
		return
	var nose := q * Vector3.RIGHT
	nose.y = 0.0
	var side := Vector3(-nose.z, 0.0, nose.x).normalized()
	var slide := absf(vel.dot(side))
	var emit: Array = c.emit
	var wheels: Array = REAR + FRONT
	for w in wheels.size():
		var p: Vector3 = at + q * (wheels[w] as Vector3)
		var ground := _ground(p.x, p.z)
		if p.y - ground > AIRBORNE:
			continue
		var kind := _surface(p.x, p.z)
		var rear := w < 2
		var k := (w % 2) * 3
		if kind == GRASS:
			# The rear tyres drive, and throw up the most.
			var share := 1.0 if rear else 0.35
			emit[k] += (CLIP_SPEED * speed + CLIP_SLIDE * slide) * share * step
			emit[k + 1] += (PUFF_SPEED * speed + PUFF_SLIDE * slide) * share * step
			while emit[k] >= 1.0:
				emit[k] -= 1.0
				_clip(Vector3(p.x, ground + 0.01, p.z), vel, nose)
			while emit[k + 1] >= 1.0:
				emit[k + 1] -= 1.0
				_puff(Vector3(p.x, ground + 0.015, p.z), vel, _soil, 0.05)
		elif kind == HARD and rear and slide > SLIDE_FROM:
			emit[k + 2] += SLIDE_PUFF * (slide - SLIDE_FROM) * step
			while emit[k + 2] >= 1.0:
				emit[k + 2] -= 1.0
				_puff(Vector3(p.x, ground + 0.01, p.z), vel, _pale, 0.03)


func _ground(x: float, z: float) -> float:
	return _terrain.height_at(x, z) if _terrain != null else 0.0


## What the ground is at x, z (track frame x, y): GRASS, or HARD.
func _surface(x: float, z: float) -> int:
	if _field != null and _field.is_built and _field.at(x, z) > 0.0:
		return HARD
	if _map == null:
		return HARD
	var i := int(x / 0.1)
	var j := int(z / 0.1)
	if i < 0 or j < 0 or i >= _map.get_width() or j >= _map.get_height():
		return HARD
	return GRASS if _map.get_pixel(i, j).r8 > 0 else HARD


## A clipping thrown up from p by a car going at vel (nose: its heading).
func _clip(p: Vector3, vel: Vector3, nose: Vector3) -> void:
	var at := _clips.size()
	if at >= _max_clips * CLIP_STRIDE:
		_clip_victim = (_clip_victim + 1) % _max_clips
		at = _clip_victim * CLIP_STRIDE
	else:
		_clips.resize(at + CLIP_STRIDE)
	var speed := vel.length()
	# Flung back off the tyre and up, a little to either side.
	var back := -nose * speed * _rng.randf_range(0.05, 0.3)
	var up := _rng.randf_range(0.5, 1.4) + speed * 0.06
	var sideways := Vector3(-nose.z, 0.0, nose.x) * _rng.randf_range(-0.6, 0.6)
	var v := vel * _rng.randf_range(0.3, 0.7) + back + sideways + Vector3(0.0, up, 0.0)
	var one := [p.x, p.y, p.z, v.x, v.y, v.z, 0.0, _rng.randf_range(0.9, 1.6),
		_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf_range(8.0, 25.0) * (1.0 if _rng.randf() < 0.5 else -1.0), _rng.randf_range(0.75, 1.25)]
	for k in CLIP_STRIDE:
		_clips[at + k] = one[k]


## A puff of dust from p, of colour `colour` (its shade varies a little), size
## its starting radius (m).
func _puff(p: Vector3, vel: Vector3, colour: Color, size: float) -> void:
	var at := _puffs.size()
	if at >= _max_puffs * PUFF_STRIDE:
		_puff_victim = (_puff_victim + 1) % _max_puffs
		at = _puff_victim * PUFF_STRIDE
	else:
		_puffs.resize(at + PUFF_STRIDE)
	var v := vel * _rng.randf_range(0.15, 0.35) + Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf_range(0.12, 0.35), _rng.randf_range(-0.15, 0.15))
	var shade := _rng.randf_range(0.88, 1.08)
	# The colour goes in as one number: which of the two dusts it is.
	var one := [p.x, p.y, p.z, v.x, v.y, v.z, 0.0, _rng.randf_range(1.1, 1.9), size,
		shade if colour == _soil else -shade]
	for k in PUFF_STRIDE:
		_puffs[at + k] = one[k]


## Moves everything on by step seconds, and lets go of what has faded.
func _move(step: float) -> void:
	var clip_drag := exp(-3.0 * step)
	var clip_fall := exp(-1.5 * step)
	var puff_drag := exp(-2.2 * step)
	var i := 0
	while i < _clips.size():
		_clips[i + 6] += step
		if _clips[i + 6] >= _clips[i + 7]:
			_remove(_clips, i, CLIP_STRIDE)
			continue
		if _clips[i + 10] != 0.0:
			var ground := _ground(_clips[i], _clips[i + 2])
			# Light and flat: it flutters, so the air slows it a lot.
			_clips[i + 3] *= clip_drag
			_clips[i + 5] *= clip_drag
			_clips[i + 4] = (_clips[i + 4] - 9.8 * step) * clip_fall
			_clips[i] += _clips[i + 3] * step
			_clips[i + 1] += _clips[i + 4] * step
			_clips[i + 2] += _clips[i + 5] * step
			_clips[i + 9] += _clips[i + 10] * step
			if _clips[i + 1] <= ground + 0.002 and _clips[i + 4] < 0.0:
				_clips[i + 1] = ground + 0.002
				_clips[i + 10] = 0.0 # landed: lies still
		i += CLIP_STRIDE
	i = 0
	while i < _puffs.size():
		_puffs[i + 6] += step
		if _puffs[i + 6] >= _puffs[i + 7]:
			_remove(_puffs, i, PUFF_STRIDE)
			continue
		_puffs[i + 3] = _puffs[i + 3] * puff_drag + 0.05 * step # a breath of wind
		_puffs[i + 4] = _puffs[i + 4] * puff_drag + 0.02 * step
		_puffs[i + 5] = _puffs[i + 5] * puff_drag + 0.03 * step
		_puffs[i] += _puffs[i + 3] * step
		_puffs[i + 1] += _puffs[i + 4] * step
		_puffs[i + 2] += _puffs[i + 5] * step
		i += PUFF_STRIDE


static func _remove(a: PackedFloat32Array, i: int, stride: int) -> void:
	var last := a.size() - stride
	if i != last:
		for k in stride:
			a[i + k] = a[last + k]
	a.resize(last)


## Room for n particles' transforms and custom data, each turned no way at all.
static func _blank(n: int) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(n * 16)
	for o in range(0, b.size(), 16):
		b[o] = 1.0
		b[o + 5] = 1.0
		b[o + 10] = 1.0
	return b


## Hands the particles to the graphics card: each one's transform (3 x 4,
## row by row) and custom data: for a clipping, its age as a share of its
## life, shade and two angles it is turned by; for a puff, its age, shade,
## which dust and a little variety.
func _upload() -> void:
	if _clip_mm == null:
		return
	var n := _clips.size() / CLIP_STRIDE
	var o := 0
	for i in range(0, _clips.size(), CLIP_STRIDE):
		# (Its turn the shader makes, from the two angles: no Basis to build here.)
		_clip_buf[o + 3] = _clips[i]
		_clip_buf[o + 7] = _clips[i + 1]
		_clip_buf[o + 11] = _clips[i + 2]
		_clip_buf[o + 12] = _clips[i + 6] / _clips[i + 7]
		_clip_buf[o + 13] = _clips[i + 11]
		_clip_buf[o + 14] = _clips[i + 8]
		_clip_buf[o + 15] = _clips[i + 9]
		o += 16
	_clip_mm.visible_instance_count = n
	if n > 0:
		RenderingServer.multimesh_set_buffer(_clip_mm.get_rid(), _clip_buf)
	n = _puffs.size() / PUFF_STRIDE
	o = 0
	for i in range(0, _puffs.size(), PUFF_STRIDE):
		var f := _puffs[i + 6] / _puffs[i + 7]
		# It spreads as it rises: from its starting size to about four times it.
		# (The shader turns it to face the eye: only its size goes in.)
		_puff_buf[o] = _puffs[i + 8] * (1.0 + 3.0 * sqrt(f))
		_puff_buf[o + 3] = _puffs[i]
		_puff_buf[o + 7] = _puffs[i + 1]
		_puff_buf[o + 11] = _puffs[i + 2]
		_puff_buf[o + 12] = f
		_puff_buf[o + 13] = absf(_puffs[i + 9])
		_puff_buf[o + 14] = 1.0 if _puffs[i + 9] < 0.0 else 0.0
		_puff_buf[o + 15] = fposmod(_puffs[i + 7] * 7.3, 1.0) # (from its life: stays with it)
		o += 16
	_puff_mm.visible_instance_count = n
	if n > 0:
		RenderingServer.multimesh_set_buffer(_puff_mm.get_rid(), _puff_buf)


func _build_meshes() -> void:
	# A clipping: a thin blade-shaped quad, about 22 by 6 mm.
	var clip := QuadMesh.new()
	clip.size = Vector2(0.022, 0.006)
	var clip_mat := ShaderMaterial.new()
	clip_mat.shader = load("res://assets/shaders/clipping.gdshader")
	clip_mat.set_shader_parameter("grass", _grass_colour)
	_clip_mm = _multimesh(clip)
	_add(_clip_mm, clip_mat)
	# A puff: a unit quad the shader turns to face the eye.
	var puff := QuadMesh.new()
	puff.size = Vector2(2.0, 2.0)
	var puff_mat := ShaderMaterial.new()
	puff_mat.shader = load("res://assets/shaders/dust_puff.gdshader")
	puff_mat.set_shader_parameter("soil", _soil)
	puff_mat.set_shader_parameter("pale", _pale)
	_puff_mm = _multimesh(puff)
	_add(_puff_mm, puff_mat)


func _multimesh(mesh: Mesh) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 0
	return mm


func _add(mm: MultiMesh, material: Material) -> void:
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The particles go anywhere on the track: never culled as a whole.
	mmi.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 100, 1000))
	add_child(mmi)

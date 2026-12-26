## Stands the cars on the ground as it's drawn. An outdoor track's scenery has thin
## layers over the ground they drive on (rubbered tarmac, patches, paint: a few mm),
## so their tyres looked sunk into it. This node moves each car's visual up by the
## layers under its wheels, last thing before the frame's drawn: the physics, replays,
## marks and dust all go by where the car really is.
##
## assets/ground/<track>.png is how far the drawn ground is above the driven one
## (tools/make_ground_maps.gd), kept out of tracks/ so a new one doesn't make every
## player download tracks.pck again.
extends Node

const CarVisual = preload("res://scripts/car_visual.gd")
const CELL := 0.05
## A pixel is STEP m a level, and ZERO is level with the driven ground.
const STEP := 0.0001
const ZERO := 100

var _w := 0
var _h := 0
var _map := PackedByteArray()
var _done := {} # each car visual's [as it was put, as it's shown]


## For the outdoor track in `dir`.
func _init(dir := "") -> void:
	process_priority = 1000 # (once every car's been put in its place)
	var path := "res://assets/ground/%s.png" % dir.get_file()
	if dir == "" or not ResourceLoader.exists(path):
		return
	var img := (load(path) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_L8)
	_w = img.get_width()
	_h = img.get_height()
	_map = img.get_data()


## How far (m) the drawn ground is above the driven one at x, z.
func lift(x: float, z: float) -> float:
	var fx := x / CELL - 0.5
	var fz := z / CELL - 0.5
	if fx < 0.0 or fz < 0.0 or fx >= _w - 1 or fz >= _h - 1:
		return 0.0
	var i := int(fx)
	var j := int(fz)
	var k := j * _w + i
	var near := lerpf(_map[k], _map[k + 1], fx - i)
	var far := lerpf(_map[k + _w], _map[k + _w + 1], fx - i)
	return (lerpf(near, far, fz - j) - ZERO) * STEP


## Where a car put at `at` is to be drawn: up, and tipped with what's under its
## wheels (half its wheelbase and track: a, t).
func settled(at: Transform3D, a: float, t: float) -> Transform3D:
	if at.basis.y.y < 0.5: # (on its side or roof)
		return at
	var fwd := at.basis.x * a
	var side := at.basis.z * t
	var o := at.origin
	var fl := lift(o.x + fwd.x - side.x, o.z + fwd.z - side.z)
	var fr := lift(o.x + fwd.x + side.x, o.z + fwd.z + side.z)
	var rl := lift(o.x - fwd.x - side.x, o.z - fwd.z - side.z)
	var rr := lift(o.x - fwd.x + side.x, o.z - fwd.z + side.z)
	var pitch := (fl + fr - rl - rr) / (4.0 * a)
	var roll := (fl + rl - fr - rr) / (4.0 * t)
	return Transform3D(at.basis * Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, roll), o + Vector3(0.0, (fl + fr + rl + rr) / 4.0, 0.0))


func _process(_dt: float) -> void:
	if _map.is_empty():
		return
	var cars := {}
	for v: Node3D in get_tree().get_nodes_in_group(CarVisual.GROUP):
		if v.get_viewport() != get_viewport() or not v.visible:
			continue
		var was = _done.get(v)
		if was != null and v.transform == was[1]: # (not moved since: a pause)
			cars[v] = was
			continue
		var at := v.transform
		v.transform = settled(at, 0.128, 0.08)
		cars[v] = [at, v.transform]
	_done = cars

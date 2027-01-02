## The racing line drawn on the carpet (toggled with a key, L by default):
## the computer drivers' line, coloured by what to do along it (yellow to red
## and wider: brake, harder and harder; blue: off the power; green: power) or
## in one colour.
##
## What to do comes from OutdoorDriver's speed plan for the player's own car as
## it's set up: how hard it corners, pulls and stops, and how much its drag brake
## slows it. Braking eases off as the car turns in, as the tyres have less left for
## it. Where losing speed takes no more than lifting off: blue. Held at a
## corner's limit is still power, just not all of it.
extends MeshInstance3D

const CarPhysics = preload("res://scripts/car_physics.gd")
const OutdoorDriver = preload("res://scripts/outdoor_driver.gd")

## What to do at a point: this, or how much of the brakes to use (over 0, up to 1).
const COAST := -1.0
const POWER := 0.0

## Colours for the "multi" style (the brakes: a touch, half and all of them), and the plain choices.
const COAST_COLOUR := Color(0.2, 0.55, 1.0)
const POWER_COLOUR := Color(0.15, 0.9, 0.3)
const BRAKE_COLOURS := [Color(1.0, 0.9, 0.1), Color(1.0, 0.45, 0.05), Color(0.9, 0.05, 0.1)]
const STYLES := ["multi", "white", "yellow", "cyan", "magenta", "orange"]
const STYLE_LABELS := {"multi": "Brake / coast / power", "white": "White", "yellow": "Yellow",
	"cyan": "Cyan", "magenta": "Magenta", "orange": "Orange"}
const STYLE_COLOURS := {"white": Color(0.95, 0.95, 0.95), "yellow": Color(1.0, 0.85, 0.1),
	"cyan": Color(0.1, 0.9, 1.0), "magenta": Color(1.0, 0.25, 0.85), "orange": Color(1.0, 0.5, 0.05)}

const WIDTH := 0.05 # m
const WIDER := 0.8 # how much wider it is with the brakes all the way on
const HEIGHT := 0.0025 # m above the carpet (clear of the rubber)
const GRIP_SHARE := 0.85 # of the most the car can corner at: nobody holds it there all the way round (an estimate)
const EVEN := 3 # points (10 cm) either side that what to do is averaged over
const SLOWING := 0.7 # m/s²: losing less than this is still on the power
const SHORTEST := 5 # points (10 cm): anything shorter is a fleck, not something to do


## What to do at each point of a line (COAST, POWER or how much brake).
## car: OutdoorDriver.Car; on: its Ground.
static func to_do(car, on) -> PackedFloat32Array:
	var v: PackedFloat32Array = OutdoorDriver.plan(on, car, GRIP_SHARE)
	var n := v.size()
	var need := PackedFloat32Array() # m/s² to lose, past what the air and the corner take
	need.resize(n)
	for i in n:
		var to := v[(i + 1) % n]
		var side := absf(v[i] * v[i] * on.bend[i] - CarPhysics.G * on.bank[i])
		need[i] = (v[i] * v[i] - to * to) / (2.0 * maxf(0.02, on.ds[i])) \
			- car.drag(v[i]) - CarPhysics.G * on.climb[i] - OutdoorDriver.SCRUB * side
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var sum := 0.0
		for j in range(-EVEN, EVEN + 1):
			sum += need[(i + j + n) % n]
		var a := sum / (2 * EVEN + 1)
		if a < SLOWING:
			out[i] = POWER
		elif a <= car.lift:
			out[i] = COAST
		else:
			out[i] = clampf(a / maxf(0.1, car.pedal), 0.01, 1.0)
	return _without_flecks(out)


## Anything too short to do anything about becomes what's before it.
static func _without_flecks(what: PackedFloat32Array) -> PackedFloat32Array:
	var n := what.size()
	var from := 0
	while from < n and signf(what[from]) == signf(what[(from - 1 + n) % n]):
		from += 1
	var i := 0
	while i < n:
		var many := 1
		while i + many < n and signf(what[(from + i + many) % n]) == signf(what[(from + i) % n]):
			many += 1
		if many < SHORTEST:
			for j in many:
				what[(from + i + j) % n] = what[(from + i - 1 + n) % n]
		i += many
	return what


static func colour_of(what: float) -> Color:
	if what == COAST:
		return COAST_COLOUR
	if what == POWER:
		return POWER_COLOUR
	var at := clampf(what, 0.0, 1.0) * 2.0
	return BRAKE_COLOURS[0].lerp(BRAKE_COLOURS[1], at) if at < 1.0 else BRAKE_COLOURS[1].lerp(BRAKE_COLOURS[2], at - 1.0)


## Builds the ribbon for line in style ("multi" or a STYLE_COLOURS name).
## car: what the player's can do (OutdoorDriver.car_for).
## Outdoors, `terrain` (OutdoorTrack.Terrain) lifts it onto the ground.
func build(line, car, style: String, terrain = null) -> void:
	var pts: PackedVector2Array = line.points
	var n := pts.size()
	if n < 3:
		mesh = null
		return
	var what := PackedFloat32Array()
	if style == "multi":
		what = to_do(car, OutdoorDriver.Ground.new(pts, terrain))
	var plain: Color = STYLE_COLOURS.get(style, Color.WHITE)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in n + 1:
		var k := i % n
		var p := pts[k]
		var d := (pts[(k + 1) % n] - pts[(k - 1 + n) % n]).normalized()
		var side := Vector2(-d.y, d.x) * (WIDTH / 2.0 * (1.0 + WIDER * (maxf(0.0, what[k]) if style == "multi" else 0.0)))
		var y0 := HEIGHT
		var y1 := HEIGHT
		if terrain != null:
			y0 = terrain.height_at(p.x + side.x, p.y + side.y) + 0.02
			y1 = terrain.height_at(p.x - side.x, p.y - side.y) + 0.02
		verts.append(Vector3(p.x + side.x, y0, p.y + side.y))
		verts.append(Vector3(p.x - side.x, y1, p.y - side.y))
		var c: Color = colour_of(what[k]) if style == "multi" else plain
		cols.append(c)
		cols.append(c)
		if i < n:
			var b := i * 2
			idx.append_array([b, b + 2, b + 1, b + 1, b + 2, b + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.8)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.surface_set_material(0, mat)
	mesh = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

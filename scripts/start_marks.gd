## Where cars start at the outdoor tracks, as Joe asked for it on 23 Dec 2026:
## what it changes in a track's track.json, and the paint that goes with it.
## It's here, not in tracks/, so nobody has to download the tracks again.
##   start_line, start, release_back: as in track.json. Practice starts at
##       `start`, heats behind the line `release_back` m before the timing line.
##   marks: painted grid places, pole first: [x, y, heading] of each bar. A
##       car waits just behind its bar.
##   grid_ahead: whether the grid is past the timing line, where which side of
##       the line it's on doesn't tell.
##   line: paint the start line too (the others have one already).
##   drop: things in track.json that no longer apply.
## Crystal Palace and Cotswold are right as they are.
extends RefCounted

const FenceGaps = preload("res://scripts/fence_gaps.gd")

const TRACKS := {
	# The club's grid from the satellite picture: ten rows of two marks, with
	# one car to a row, on alternate sides (Joe): pole furthest down the
	# straight on the inside, second on the next row on the outside, and so on. (The straight is
	# wider here than theirs: the marks are as far across it as theirs are.)
	"ashby": {
		"start": {"pos": [27.63, 13.08], "heading": PI / 2.0},
		"release_back": 0.0,
		"rows": {"front": 43.1, "gap": 2.467, "count": 10, "inside": [26.25, 26.6], "outside": [29.3, 29.6]},
		"bar": 0.3,
	},
	# Ten, 2 m apart, back from the timing line.
	"cmcc": {
		"start": {"pos": [29.45, 24.715], "heading": PI / 2.0},
		"release_back": 0.0,
		"stagger": {"front": 24.8, "gap": 2.0, "count": 10, "x": [28.75, 30.15]},
		"bar": 0.24,
	},
	# The plain white line across the straight, 10 m before the chequers.
	"snetterton": {
		"start": {"pos": [27.08, 32.6], "heading": -PI},
		"release_back": 10.2,
	},
	# The timing line is a new one, just before the right-hand hairpin at the
	# point; the grid is on the straight, pole 10 m before turn 1.
	"tibshelf": {
		"start_line": {"a": [22.725, 48.673], "b": [25.53, 48.066], "dir": 1.3578},
		"start": {"pos": [24.062, 48.066], "heading": 1.3578},
		"release_back": 0.0,
		"marks": [
			[5.9, 21.359, -1.6786], [4.81, 23.477, -1.6666],
			[6.291, 25.343, -1.6615], [5.177, 27.492, -1.6586],
			[6.645, 29.362, -1.6615], [5.544, 31.478, -1.6761],
			[7.071, 33.308, -1.7025], [6.093, 35.477, -1.7532],
			[7.788, 37.132, -1.8338], [7.281, 39.502, -2.0493],
		],
		"grid_ahead": true,
		"line": true,
		"bar": 0.24,
		"drop": ["pit_start"],
	},
}
const BEHIND := 0.25 # m from a bar to the middle of the car waiting at it
## Places are rounded to this: a Mac's sines and cosines differ from Windows' in the
## last digit, and rooms need a track's numbers to be the very same (outdoor_rooms.gd).
const ROUND := 0.000001
const WIDE := 0.05 # m, the bars' paint
const LINE_WIDE := 0.08 # m, the start line's
const LIFT := 0.009 # m above the asphalt (Tibshelf's rubbered-in line is at 5.5 mm)
const STEP := 0.1 # m between points along the paint, to follow the ground


## track.json's data with a track's changes (itself if it has none).
static func apply(name: String, data: Dictionary) -> Dictionary:
	data = FenceGaps.apply(name, data)
	if not TRACKS.has(name):
		return data
	var t: Dictionary = TRACKS[name]
	var out := data.duplicate()
	for key in ["start_line", "start", "release_back", "grid_ahead"]:
		if t.has(key):
			out[key] = t[key]
	for key in t.get("drop", []):
		out.erase(key)
	var bars := places(name)
	if not bars.is_empty():
		out["grid"] = bars.map(func(m: Array) -> Array:
			return [m[0] - cos(m[2]) * BEHIND, m[1] - sin(m[2]) * BEHIND, m[2]].map(func(v: float) -> float: return snappedf(v, ROUND)))
	return out


## The painted marks cars start from, pole first: all of them, but one a row,
## on alternate sides, where they're painted in rows of two.
static func places(name: String) -> Array:
	var all := marks(name)
	if not TRACKS.get(name, {}).has("rows"):
		return all
	var out: Array = []
	for row in all.size() / 2:
		out.append(all[row * 2 + row % 2])
	return out


## The painted grid marks, front first (none: the track's own, or none).
static func marks(name: String) -> Array:
	var t: Dictionary = TRACKS.get(name, {})
	if t.has("marks"):
		return t.marks
	var out: Array = []
	if t.has("rows"):
		var r: Dictionary = t.rows
		for i in int(r.count):
			var f: float = 1.0 - float(i) / (r.count - 1)
			for side in [r.inside, r.outside]: # (the lead car's on the inside)
				var lean: float = atan2(side[1] - side[0], r.gap * (r.count - 1))
				out.append([lerpf(side[0], side[1], f), r.front - i * r.gap, PI / 2.0 - lean])
	elif t.has("stagger"):
		var s: Dictionary = t.stagger
		for i in int(s.count):
			out.append([s.x[i % 2], s.front - i * s.gap, PI / 2.0])
	return out


## Whether a track's timing line isn't where it used to be ("" if it is):
## laps kept from the old one start in another place.
static func line_id(name: String) -> String:
	return "line2" if TRACKS.get(name, {}).has("start_line") else ""


## The paint, as one mesh lying on the ground (null: nothing to paint).
static func build(name: String, terrain) -> MeshInstance3D:
	var strips: Array = [] # [from, to, width]
	for m in marks(name):
		var at := Vector2(m[0], m[1])
		var across := Vector2(-sin(m[2]), cos(m[2])) * float(TRACKS[name].bar) / 2.0
		strips.append([at - across, at + across, WIDE])
	if TRACKS.get(name, {}).get("line", false):
		var l: Dictionary = TRACKS[name].start_line
		strips.append([Vector2(l.a[0], l.a[1]), Vector2(l.b[0], l.b[1]), LINE_WIDE])
	if strips.is_empty():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in strips:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var side: Vector2 = (b - a).normalized().orthogonal() * float(s[2]) / 2.0
		var n := maxi(1, ceili(a.distance_to(b) / STEP))
		for i in n:
			var p := a.lerp(b, float(i) / n)
			var q := a.lerp(b, float(i + 1) / n)
			var c: Array = [p - side, p + side, q + side, q - side].map(func(v: Vector2) -> Vector3:
				return Vector3(v.x, terrain.height_at(v.x, v.y) + LIFT, v.y))
			for k in [0, 1, 2, 0, 2, 3]: # (clockwise from above, the side that shows)
				st.set_normal(Vector3.UP)
				st.add_vertex(c[k])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.82, 0.8)
	mat.roughness = 0.8
	st.set_material(mat)
	var mi := MeshInstance3D.new()
	mi.name = "StartMarks"
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

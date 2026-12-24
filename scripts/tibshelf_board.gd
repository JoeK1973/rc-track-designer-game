## The scoreboard on the front of race control at Tibshelf, as in the club's
## photos: amber seven-segment digits (unlit segments faintly grey) in dark
## windows on a black panel, with amber labels.
##   1st  [car]      Laps        [leader's laps]
##   2nd  [car]      Difference  [seconds behind 1st place's car]
##   3rd  [car]      Difference  [seconds behind 2nd place's car]
##   4th 5th 6th 7th 8th 9th 10th  [cars]
##   Heat No [heat]  Time        [race time left, or the time so far]
## The node sits at the face's centre with +Z out of the face; build() sizes it.
extends Node3D

## Layout in "canvas pixels", traced from the photo (y down).
const W := 518.0
const H := 640.0
const SPACING := 0.1
const SLANT := 0.06

const SEGMENTS := {
	"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc",
	"5": "afgcd", "6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg",
	"-": "g", " ": "",
}

const LABELS := [
	["1st", 30, 26, 40], ["Laps", 222, 26, 40],
	["2nd", 30, 178, 40], ["Difference", 180, 178, 40],
	["3rd", 30, 312, 40], ["Difference", 180, 312, 40],
	["Heat No", 30, 538, 30], ["Time", 300, 538, 30],
]

## key: [x, y, digit height, pattern] ("8" a digit, ":" a colon)
const FIELDS := {
	"p1": [58, 80, 88, "8"], "laps": [176, 88, 72, "888"],
	"p2": [58, 230, 74, "8"], "d2": [186, 230, 74, "888"],
	"p3": [58, 364, 74, "8"], "d3": [186, 364, 74, "888"],
	"heat": [40, 572, 58, "88"], "time": [232, 572, 58, "88:88"],
}

## 4th to 10th: one label and one digit per column, each centred on it.
const REST_LABELS := ["4th", "5th", "6th", "7th", "8th", "9th", "10th"]
const REST_X0 := 58.0
const REST_PITCH := 67.0
const REST_LABEL_Y := 446
const REST_Y := 486
const REST_H := 50.0

## West London's board, from Joe's photo of it: white labels, each over a thin
## white box: the time, round, heat and laps on dark blue, then the cars in
## first to tenth place on black. The round is left unlit (the game has none).
const WLRC_SIZE := Vector2(550, 990)
const WLRC_FIELDS := {
	"time": [152, 104, 66, "88:88", "TIME", 38], "rnd": [42, 190, 70, "8", "RND", 28],
	"heat": [432, 176, 52, "88", "HEAT", 28], "laps": [182, 312, 78, "888", "LAPS", 36],
}
const WLRC_PLACES := ["p1", "p2", "p3", "r0", "r1", "r2", "r3", "r4", "r5", "r6"]

var _s := 0.0
var _size := Vector2(W, H)
var _lit: StandardMaterial3D
var _unlit: StandardMaterial3D
var _fields := {}


## club: the club's name, one line each, beside the time (Tibshelf's by default).
## style: "wlrc" for West London's board.
func build(size: Vector2, club: Array = [], style := "") -> void:
	_size = WLRC_SIZE if style == "wlrc" else Vector2(W, H)
	_s = minf(size.x / _size.x, size.y / _size.y)
	var amber := Color(1.0, 0.72, 0.12)
	_lit = _flat(amber)
	_lit.emission_enabled = true
	_lit.emission = amber
	_lit.emission_energy_multiplier = 1.8
	_unlit = _flat(Color(0.16, 0.16, 0.15))
	for m in [_lit, _unlit]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED # segments wind either way
	var panel := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = _size * _s
	panel.mesh = quad
	panel.material_override = _flat(Color(0.035, 0.035, 0.04))
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panel)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Arial", "Liberation Sans", "sans-serif"])
	font.font_weight = 800 if style == "wlrc" else 500
	if style == "wlrc":
		_build_wlrc(font)
		show_board([], 0, [], 0, -1.0)
		return
	for l in LABELS:
		_label(font, l[0], l[3], amber, Vector2(l[1], l[2]))
	var white := Color(0.9, 0.9, 0.88)
	var lines: Array = club if not club.is_empty() else ["Tibshelf", "Model Car", "Racing Club"]
	for i in mini(lines.size(), 3):
		_label(font, str(lines[i]), 20, white, Vector2(382, 76 + 24 * i))
	var window := _flat(Color(0.075, 0.075, 0.08))
	for key in FIELDS:
		var f: Array = FIELDS[key]
		_fields[key] = _make_field(Vector2(f[0], f[1]), f[2], f[3], window)
	for i in REST_LABELS.size():
		var cx := REST_X0 + i * REST_PITCH
		_label(font, REST_LABELS[i], 31, amber, Vector2(cx, REST_LABEL_Y), HORIZONTAL_ALIGNMENT_CENTER)
		_fields["r%d" % i] = _make_field(Vector2(cx - REST_H * 0.28, REST_Y), REST_H, "8", window)
	show_board([], 0, [], 0, -1.0)


func _build_wlrc(font: Font) -> void:
	var white := Color(0.92, 0.92, 0.92)
	var ink := _flat(white)
	var window := _flat(Color(0.03, 0.032, 0.04))
	_rect(Rect2(0, 0, 550, 505), _flat(Color(0.03, 0.055, 0.13)), 0.001)
	_rect(Rect2(0, 502, 550, 6), ink, 0.0015)
	for key in WLRC_FIELDS:
		var f: Array = WLRC_FIELDS[key]
		_fields[key] = _make_field(Vector2(f[0], f[1]), f[2], f[3], window)
		_boxed(font, f[4], f[5], Vector2(f[0], f[1]), f[2], f[3], ink, white)
	_label(font, "POSITION", 38, white, Vector2(275, 520), HORIZONTAL_ALIGNMENT_CENTER)
	for i in 10:
		var at := Vector2(38 + 104 * (i % 5), 622 + 190 * (i / 5))
		_fields[WLRC_PLACES[i]] = _make_field(at, 92, "8", window)
		_boxed(font, str(i + 1), 34, at, 92, "8", ink, white)


## A thin box round a field, its label standing on the top edge.
func _boxed(font: Font, text: String, size: int, at: Vector2, h: float, pattern: String, ink: Material, white: Color) -> void:
	var wide := 0.0
	for c in pattern:
		wide += h * 0.3 if c == ":" else h * (0.56 + SPACING + 0.2)
	wide -= h * (SPACING + 0.2)
	var r := Rect2(at - Vector2(h * 0.1 + 9, h * 0.1 + 9), Vector2(wide + h * 0.2 + 18, h * 1.2 + 18))
	var gap := minf(size * (0.40 * text.length() + 0.1), r.size.x / 2.0) # (the top edge stops either side of the label)
	var mid := r.get_center().x
	for e in [Rect2(r.position.x, r.position.y, mid - gap - r.position.x, 3), Rect2(mid + gap, r.position.y, r.end.x - mid - gap, 3), Rect2(r.position.x, r.end.y - 3, r.size.x, 3), Rect2(r.position, Vector2(3, r.size.y)), Rect2(r.end.x - 3, r.position.y, 3, r.size.y)]:
		_rect(e, ink, 0.003)
	_label(font, text, size, white, Vector2(mid, r.position.y - size * 0.92), HORIZONTAL_ALIGNMENT_CENTER)


func _rect(r: Rect2, mat: Material, z: float) -> void:
	if r.size.x > 0.5:
		_poly([_local(r.position, z), _local(Vector2(r.end.x, r.position.y), z), _local(r.end, z), _local(Vector2(r.position.x, r.end.y), z)], mat)


func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


func _local(p: Vector2, z: float) -> Vector3:
	return Vector3((p.x - _size.x / 2.0) * _s, -(p.y - _size.y / 2.0) * _s, z)


func _label(font: Font, text: String, size: int, color: Color, top_left: Vector2,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = font
	l.font_size = size
	l.pixel_size = _s
	l.modulate = color
	l.outline_size = 0
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.double_sided = false
	l.position = _local(top_left, 0.004)
	add_child(l)


func _make_field(origin: Vector2, h: float, pattern: String, window: Material) -> Dictionary:
	var cells := []
	var x := 0.0
	for c in pattern:
		if c == ":":
			cells.append(_colon(origin, x, h))
			x += h * 0.3
		else:
			# a dark window behind each digit, as on the real board
			var w := h * 0.56
			var pad := h * 0.1
			_poly([_local(origin + Vector2(x - pad, -pad), 0.002), _local(origin + Vector2(x + w + pad, -pad), 0.002),
				_local(origin + Vector2(x + w + pad, h + pad), 0.002), _local(origin + Vector2(x - pad, h + pad), 0.002)], window)
			cells.append(_digit(origin, x, h))
			x += w + h * SPACING + pad * 2.0
	return {"pattern": pattern, "value": "", "cells": cells}


func _slant(origin: Vector2, p: Vector2, h: float) -> Vector2:
	return Vector2(origin.x + p.x - SLANT * p.y + h * SLANT, origin.y + p.y)


func _digit(origin: Vector2, x: float, h: float) -> Dictionary:
	var w := h * 0.56
	var t := h * 0.13
	var left := x + t / 2.0
	var right := x + w - t / 2.0
	var top := t / 2.0
	var mid := h / 2.0
	var bottom := h - t / 2.0
	var segs := {
		"a": [left, top, right, top], "b": [right, top, right, mid], "c": [right, mid, right, bottom],
		"d": [left, bottom, right, bottom], "e": [left, mid, left, bottom], "f": [left, top, left, mid],
		"g": [left, mid, right, mid],
	}
	var out := {}
	for seg_name in segs:
		var sg: Array = segs[seg_name]
		var a := Vector2(sg[0], sg[1])
		var b := Vector2(sg[2], sg[3])
		var u := (b - a).normalized()
		var n := Vector2(-u.y, u.x)
		var gap := t * 0.18
		var half := t / 2.0
		var pts := [a + u * gap, a + u * (gap + half) + n * half, b - u * (gap + half) + n * half,
			b - u * gap, b - u * (gap + half) - n * half, a + u * (gap + half) - n * half]
		var poly: Array = []
		for p in pts:
			poly.append(_local(_slant(origin, p, h), 0.004))
		out[seg_name] = _poly(poly, _unlit)
	return out


func _colon(origin: Vector2, x: float, h: float) -> Array:
	var dots := []
	for fy in [0.3, 0.7]:
		var c := Vector2(x + h * 0.12, h * fy)
		var r := h * 0.06
		var poly: Array = []
		for i in 12:
			var ang := TAU * i / 12.0
			poly.append(_local(_slant(origin, c + Vector2(cos(ang), sin(ang)) * r, h), 0.004))
		dots.append(_poly(poly, _unlit))
	return dots


## A convex polygon facing +Z, clockwise seen from the front (canvas y down).
func _poly(points: Array, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3(0, 0, 1))
	for i in range(1, points.size() - 1):
		st.add_vertex(points[0])
		st.add_vertex(points[i])
		st.add_vertex(points[i + 1])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _put(key: String, value: String) -> void:
	if not _fields.has(key):
		return # (West London's has no gaps)
	var f: Dictionary = _fields[key]
	if f.value == value:
		return
	f.value = value
	var pattern: String = f.pattern
	var digits := pattern.replace(":", "")
	var padded := value.lpad(digits.length()).right(digits.length())
	var k := 0
	for i in pattern.length():
		var cell = f.cells[i]
		if pattern[i] == ":":
			for dot in cell:
				(dot as MeshInstance3D).material_override = _lit if value != "" else _unlit
			continue
		var lit: String = SEGMENTS.get(padded[k], "")
		for seg_name in cell:
			(cell[seg_name] as MeshInstance3D).material_override = _lit if lit.contains(seg_name) else _unlit
		k += 1


## order: car numbers, first place first. gaps: seconds behind the car above
## for 2nd and 3rd (null: none). time: seconds to show (< 0: blank).
func show_board(order: Array, leader_laps: int, gaps: Array, heat: int, time: float) -> void:
	_put("p1", str(int(order[0]) % 10) if order.size() > 0 else "")
	_put("laps", str(mini(999, leader_laps)) if order.size() > 0 else "")
	_put("p2", str(int(order[1]) % 10) if order.size() > 1 else "")
	_put("p3", str(int(order[2]) % 10) if order.size() > 2 else "")
	for k in 2:
		var g = gaps[k] if gaps.size() > k else null
		_put("d%d" % (k + 2), "" if g == null else str(clampi(roundi(g), 0, 999)))
	for i in range(3, 10):
		_put("r%d" % (i - 3), str(int(order[i]) % 10) if i < order.size() else "")
	_put("heat", str(clampi(heat, 0, 99)).pad_zeros(2) if heat > 0 else "")
	if time < 0.0:
		_put("time", "")
	else:
		var t := mini(5999, int(time))
		_put("time", "%02d%02d" % [t / 60, t % 60])

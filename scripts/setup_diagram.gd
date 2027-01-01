## The 1:5 cars' setup sheets, drawn: one front corner and one back one from behind, and the car from above, with the part being
## changed lit up, its holes numbered and the one in use filled in. Our own drawing, not to scale.
extends Control

const UiStyle = preload("res://scripts/ui_style.gd")
const LINE := Color(0.62, 0.66, 0.72)
const FAINT := Color(0.36, 0.39, 0.44)
const LIT := Color(1.0, 0.68, 0.3)
const SIZE := Vector2(270, 190) # what it's drawn on, then made to fit
const TITLES := {"front": "Front Corner, From Behind", "rear": "Rear Corner, From Behind", "top": "From Above"}
## Each corner's holes: where they are, and the setting's value at each.
const HOLES := {
	"shockTopFront": ["front", [Vector2(91, 44), Vector2(84, 54), Vector2(77, 64)], [1, 2, 3]],
	"shockLowFront": ["front", [Vector2(141, 125), Vector2(156, 125)], [1, 2]],
	"barHoleFront": ["front", [Vector2(84, 139), Vector2(96, 139), Vector2(108, 139), Vector2(120, 139)], [1, 2, 3, 4]],
	"shockTopRear": ["rear", [Vector2(68, 72), Vector2(74, 64), Vector2(80, 56), Vector2(86, 48), Vector2(92, 40), Vector2(98, 32)], [1, 2, 3, 4, 5, 6]],
	"shockLowRear": ["rear", [Vector2(141, 125), Vector2(156, 125)], [1, 2]],
	"barHoleRear": ["rear", [Vector2(90, 139), Vector2(103, 139), Vector2(116, 139)], [1, 2, 3]],
	"linkRear": ["rear", [Vector2(54, 88), Vector2(54, 102)], [1, 2]],
	"hubRear": ["rear", [Vector2(181, 64), Vector2(181, 76), Vector2(181, 88)], ["high", "center", "low"]],
	"steerHole": ["top", [Vector2(83, 55), Vector2(83, 65), Vector2(83, 75)], [1, 2, 3]],
}
## The rest: which drawing, and which part of it.
const PARTS := {
	"rideFront": ["front", "ride"], "droopFront": ["front", "arm"], "springFront": ["front", "shock"], "oilFront": ["front", "shock"], "barFront": ["front", "bar"],
	"camberFront": ["front", "camber"], "shimA": ["front", "shimA"], "shimB": ["top", "shimB"], "shimC": ["top", "shimC"], "spacerFront": ["front", "spacer"],
	"rideRear": ["rear", "ride"], "droopRear": ["rear", "arm"], "springRear": ["rear", "shock"], "oilRear": ["rear", "shock"], "barRear": ["rear", "bar"],
	"camberRear": ["rear", "camber"], "plateRear": ["rear", "plate"], "spacerRear": ["rear", "spacer"],
	"toeFront": ["top", "front"], "casterFront": ["top", "shimC"], "shoreFront": ["top", "front"], "toeRear": ["top", "back"], "shoreRear": ["top", "back"], "tread": ["top", "tyres"],
	"longBase": ["top", "base"], "wingAngle": ["top", "wing"], "firstGear": ["top", "gears"], "secondGear": ["top", "gears"], "clutchSpring": ["top", "clutch"], "clutchShoes": ["top", "clutch"],
	"diffPads": ["top", "diff"], "diffRamp": ["top", "diff"], "diffFluid": ["top", "diff"], "discBrake": ["top", "discs"], "brakeBias": ["top", "discs"],
	# (the 4WDs', which have fewer)
	"shockFront": ["front", "shock"], "shockRear": ["rear", "shock"], "rollFront": ["front", "upper"], "rollRear": ["rear", "upper"],
	"ballastFront": ["top", "A"], "ballastRear": ["top", "C"], "diffFront": ["top", "diffFront"], "diffRear": ["top", "diff"],
	"weightA": ["top", "A"], "weightB": ["top", "B"], "weightC": ["top", "C"], "weightD": ["top", "D"], "weightE": ["top", "E"],
}

## Where a 4WD's parts are drawn, which the 2WD has settings for.
const PLAIN := {"shockLowFront": 1, "shockLowRear": 1, "barHoleFront": 2, "barHoleRear": 2, "shimA": 4, "shimB": 6, "shimC": 6, "steerHole": 1, "spacerFront": 1,
	"spacerRear": 1, "plateRear": 0, "linkRear": 1, "hubRear": "center", "weightB": 0, "weightD": 0, "weightE": 0}

var belted := false # a 4WD
var values := {} # the setup's part for this car
var key := "" # the setting pointed at
var _font := ThemeDB.fallback_font


func _init() -> void:
	custom_minimum_size = Vector2(0, 190)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_setting(now: Dictionary, which: String) -> void:
	belted = now.has("diffFront")
	values = now
	if belted:
		values = PLAIN.merged(now)
		values.shockTopFront = {"upright": 1, "inclined": 3}.get(now.shockFront, 2)
		values.shockTopRear = {"upright": 5, "inclined": 1}.get(now.shockRear, 3)
		values.weightA = now.ballastFront
		values.weightC = now.ballastRear
	key = which
	queue_redraw()


## Which drawing a setting is on ("top" if it isn't on any).
static func view_of(which: String) -> String:
	return HOLES[which][0] if HOLES.has(which) else PARTS.get(which, ["top"])[0]


func _draw() -> void:
	if values.is_empty():
		return
	var by := minf(size.x / SIZE.x, size.y / SIZE.y)
	draw_set_transform((size - SIZE * by) / 2.0, 0.0, Vector2(by, by))
	var view := view_of(key)
	_text(Vector2(0, 11), TITLES[view], UiStyle.ACCENT_TEXT, 12)
	if view == "top":
		_top()
	else:
		_corner(view == "front")


func _part() -> String:
	return PARTS[key][1] if PARTS.has(key) else ""


func _shade(part: String) -> Color:
	return LIT if _part() == part else LINE


func _text(at: Vector2, words: String, color := LINE, px := 11) -> void:
	draw_string(_font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _bar(a: Vector2, b: Vector2, wide: float, color: Color) -> void:
	var n := (b - a).normalized().orthogonal() * wide / 2.0
	draw_polyline(PackedVector2Array([a + n, b + n, b - n, a - n, a + n]), color, 1.5, true)


func _box(r: Rect2, color: Color, lit := false) -> void:
	if lit:
		draw_rect(r, Color(color, 0.35))
	draw_rect(r, color, false, 1.5)


## A row of holes, the one in use filled; numbered when it's the setting pointed at.
func _holes(which: String) -> void:
	var it: Array = HOLES[which]
	if belted and not which.begins_with("shockTop"):
		return
	var on := which == key
	for i in it[1].size():
		var used: bool = str(it[2][i]) == str(values[which]) or (it[2][i] is int and float(it[2][i]) == float(values[which]))
		var r := 4.0 if on else 2.4
		if used:
			draw_circle(it[1][i], r, LIT if on else LINE)
		else:
			draw_arc(it[1][i], r, 0.0, TAU, 16, LIT if on else FAINT, 1.3, true)
		if on:
			var upright: bool = it[1][0].x == it[1][1].x
			_text(it[1][i] + (Vector2(8, 4) if upright else Vector2(-3, 16) if which.begins_with("bar") or which.begins_with("shockLow") else Vector2(-14, 1)), {"center": "Centre"}.get(str(it[2][i]), str(it[2][i]).capitalize()), LIT)


func _hole(which: String) -> Vector2:
	var it: Array = HOLES[which]
	for i in it[1].size():
		if str(it[2][i]) == str(values[which]) or (it[2][i] is int and float(it[2][i]) == float(values[which])):
			return it[1][i]
	return it[1][0]


## One right-hand corner, from behind: the chassis on the left, the wheel on the right.
func _corner(front: bool) -> void:
	var end := "Front" if front else "Rear"
	var ground := 176.0
	draw_line(Vector2(0, ground), Vector2(270, ground), FAINT, 1.5)
	# The chassis, and how high it is.
	_box(Rect2(0, 148, 72, 7), LINE)
	draw_polyline(PackedVector2Array([Vector2(50, 148), Vector2(50, 96), Vector2(62, 76), Vector2(96, 28), Vector2(104, 34), Vector2(70, 92), Vector2(62, 112), Vector2(62, 148)]), LINE, 1.5, true)
	var ride := _shade("ride")
	draw_line(Vector2(24, 156), Vector2(24, ground), ride, 1.5)
	for y: Array in [[157.0, 4.0], [ground - 1.0, -4.0]]:
		draw_polyline(PackedVector2Array([Vector2(21, y[0] + y[1]), Vector2(24, y[0]), Vector2(27, y[0] + y[1])]), ride, 1.5)
	_text(Vector2(30, 170), "%s mm" % String.num(float(values["ride" + end]), 1), ride)
	# The lower arm, the bar and the upright.
	if not front:
		_box(Rect2(44, 143, 24, 5), _shade("plate"), _part() == "plate")
		if _part() == "plate":
			_text(Vector2(2, 142), "None" if float(values.plateRear) == 0.0 else "+%d" % int(values.plateRear), LIT)
	_bar(Vector2(62, 139), Vector2(176, 134), 11, _shade("arm"))
	_bar(Vector2(134, 128), Vector2(163, 126), 9, LINE)
	var link := _hole("barHole" + end)
	draw_polyline(PackedVector2Array([link, link + Vector2(0, -22), Vector2(56, 117), Vector2(10, 117)]), FAINT if float(values["bar" + end]) == 0.0 and _part() != "bar" else _shade("bar"), 3.0 if _part() == "bar" else 1.5, true)
	if _part() == "bar":
		_text(Vector2(4, 111), "%s mm" % String.num(float(values["bar" + end]), 1) if float(values["bar" + end]) > 0.0 else "None", LIT)
	_box(Rect2(174, 58, 14, 88), LINE)
	# The upper arm or link.
	var inner := Vector2(60, 94) if front else _hole("linkRear")
	var outer := Vector2(181, 64.0 - (float(values.shimA) if front else 0.0)) if front else _hole("hubRear")
	_bar(inner, outer, 8, _shade("upper"))
	if _part() == "upper":
		_text(Vector2(112, 62), "+%s mm" % String.num(float(values["roll" + end]), 1), LIT)
	if front:
		var tall := 2.0 + float(values.shimA)
		_box(Rect2(175, 66.0 - tall, 12, tall), _shade("shimA"), _part() == "shimA")
		if _part() == "shimA":
			_text(Vector2(150, 42), "A: %d mm" % int(values.shimA), LIT)
	# The shock.
	var top := _hole("shockTop" + end)
	var low := _hole("shockLow" + end)
	var shock := _shade("shock")
	var along := (low - top).normalized()
	draw_line(top, low, shock, 1.5, true)
	_bar(top + along * 12.0, low - along * 14.0, 11, shock)
	for i in 7:
		var at := top.lerp(low, 0.24 + i * 0.085)
		draw_line(at + along.orthogonal() * 7.0 - along * 2.0, at - along.orthogonal() * 7.0 + along * 2.0, shock, 1.3, true)
	# The wheel, leaning as its camber has it.
	var spacer := 2.0 + 2.0 * float(values["spacer" + end])
	_bar(Vector2(188, 105), Vector2(206 + spacer, 105), 7, LINE)
	_box(Rect2(204, 94, spacer, 22), _shade("spacer"), _part() == "spacer")
	if _part() == "spacer":
		_text(Vector2(192, 88), "%d mm" % int(values["spacer" + end]), LIT)
	var lean := deg_to_rad(float(values["camber" + end])) * 2.0 # (twice what it is, to show)
	var hub := Vector2(224 + spacer, 105)
	var wheel := PackedVector2Array()
	for c: Vector2 in [Vector2(-18, -69), Vector2(18, -69), Vector2(18, 69), Vector2(-18, 69), Vector2(-18, -69)]:
		wheel.append(hub + c.rotated(lean))
	draw_polyline(wheel, _shade("camber"), 2.0, true)
	if _part() == "camber":
		draw_dashed_line(hub + Vector2(0, -78), hub + Vector2(0, 69), FAINT, 1.0)
		_text(hub + Vector2(-14, -74), "%s°" % String.num(float(values["camber" + end]), 1), LIT)
	for which: String in HOLES:
		if HOLES[which][0] == ("front" if front else "rear"):
			_holes(which)


## The whole car from above, its nose to the left.
func _top() -> void:
	var part := _part()
	var all := part == "tyres"
	# Wheels (toe drawn four times what it is), and the discs inside them.
	for end: Array in [["Front", 52.0, "front", 30.0, 1.0], ["Rear", 224.0, "back", 32.0, -1.0]]:
		for side: float in [-1.0, 1.0]:
			var at := Vector2(end[1], 100.0 + side * 72.0)
			var turned := deg_to_rad(float(values["toe" + end[0]])) * 4.0 * side
			var w := PackedVector2Array()
			for c: Vector2 in [Vector2(-22, -9), Vector2(22, -9), Vector2(22, 9), Vector2(-22, 9), Vector2(-22, -9)]:
				w.append(at + c.rotated(turned))
			draw_polyline(w, LIT if all or part == end[2] else LINE, 2.0, true)
			_bar(Vector2(at.x, 100.0 + side * 24.0), Vector2(at.x, 100.0 + side * 60.0), 6, LINE)
			_box(Rect2(at.x - 9, 100.0 + side * 56.0 - 1.5, 18, 3), _shade("discs"), part == "discs")
	# The chassis.
	draw_polyline(PackedVector2Array([Vector2(30, 84), Vector2(70, 84), Vector2(92, 70), Vector2(236, 70), Vector2(236, 130), Vector2(92, 130), Vector2(70, 116), Vector2(30, 116), Vector2(30, 84)]), LINE, 1.5, true)
	if belted: # the belt, and the front diff
		for y: float in [97.0, 103.0]:
			draw_line(Vector2(62, y), Vector2(214, y), FAINT, 1.0)
		_box(Rect2(62, 90, 18, 20), _shade("diffFront"), part == "diffFront")
		if part == "diffFront":
			_text(Vector2(42, 64), "Front Diff", LIT)
	# The steering arm, and the front upper arm's two mounts.
	_bar(Vector2(56, 47), Vector2(83, 47), 5, LINE)
	_bar(Vector2(83, 47), Vector2(83, 80), 8, LINE)
	for shim: Array in [["shimB", 40.0, "B"], ["shimC", 64.0, "C"]]:
		for y: float in [84.0, 116.0]:
			draw_circle(Vector2(shim[1], y), 4.5 if part == shim[0] else 3.0, _shade(shim[0]))
		if part == shim[0]:
			_text(Vector2(shim[1] - 10, 104), ("%s: %d mm" % [shim[2], int(values[shim[0]])]) if key != "casterFront" else "%d°" % int(values.casterFront), LIT)
	# Engine, clutch, gears and diff.
	_box(Rect2(138, 76, 34, 22), FAINT)
	_text(Vector2(140, 91), "Engine", FAINT, 9)
	_box(Rect2(176, 79, 12, 16), _shade("clutch"), part == "clutch")
	_box(Rect2(192, 76, 9, 26), _shade("gears"), part == "gears")
	_box(Rect2(214, 90, 20, 20), _shade("diff"), part == "diff")
	for named: Array in [["clutch", "Clutch", Vector2(165, 64)], ["gears", "Gears", Vector2(182, 64)], ["diff", "Diff", Vector2(213, 64)], ["discs", "Discs", Vector2(120, 64)]]:
		if part == named[0]:
			_text(named[2], named[1], LIT)
	# The weights.
	for w: Array in [["A", [Rect2(44, 93, 14, 14)], Vector2(47, 104)], ["B", [Rect2(96, 74, 22, 9), Rect2(96, 117, 22, 9)], Vector2(103, 82)],
			["C", [Rect2(140, 102, 26, 8), Rect2(140, 118, 26, 8)], Vector2(149, 110)], ["D", [Rect2(170, 54, 20, 13)], Vector2(176, 65)], ["E", [Rect2(170, 133, 20, 13)], Vector2(176, 144)]]:
		var grams := int(values["weight" + w[0]])
		var on: bool = part == w[0]
		if w[0] == "A" and part in ["shimB", "shimC"] or belted and w[0] in ["B", "D", "E"]:
			continue
		for r: Rect2 in w[1]:
			if grams > 0:
				draw_rect(r, Color(LIT if on else LINE, 0.45))
			draw_rect(r, LIT if on else FAINT, false, 1.5 if on else 1.0)
		if not belted:
			_text(w[2], w[0], LIT if on else LINE, 10)
		if on:
			_text(Vector2(100, 99), "None" if grams == 0 else "%d g%s" % [grams, " in all" if w[1].size() == 2 else ""], LIT)
	# The wing, and how long it is.
	_box(Rect2(250, 62, 10, 76), _shade("wing"), part == "wing")
	if part == "base":
		draw_line(Vector2(52, 186), Vector2(224, 186), LIT, 1.5)
		for x: float in [52.0, 224.0]:
			draw_line(Vector2(x, 181), Vector2(x, 190), LIT, 1.5)
		_text(Vector2(122, 181), "%d mm" % int(values.longBase), LIT)
	if key == "steerHole":
		_holes("steerHole")

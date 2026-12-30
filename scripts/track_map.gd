## A top-down drawing of a track for menus: the hall floor, the foam beams,
## corner markers and the start line with the race direction. Fits the hall
## into the control, keeping its shape.
extends Control

const HallKind = preload("res://scripts/hall_kind.gd")
const TrackGeometry = preload("res://scripts/track_geometry.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")

var _built = null
var _length := 1.0
var _width := 1.0
var _outline: Array = [] # outdoor tracks: the asphalt's edges (PackedVector2Array loops)
var _start_line = null # outdoor tracks: {a, b, dir}
var _barriers: Array = [] # a layout's hoses or pipes (PackedVector2Array)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS


## track: a loaded track dictionary ({pieces, trackLength, trackWidth,
## directionArrow}), or null for an empty map.
func set_track(track) -> void:
	_built = null
	_outline = []
	_start_line = null
	_barriers = []
	if track != null and track.get("layout") is Dictionary:
		for b in track.layout.barriers:
			_barriers.append(OutdoorLayout.run_of(b, track.layout.track))
	if track != null and track.get("outline") is Array and not track.outline.is_empty():
		_length = maxf(1.0, float(track.get("trackLength", 1.0)))
		_width = maxf(1.0, float(track.get("trackWidth", 1.0)))
		_outline = track.outline
		_start_line = track.get("start_line")
	elif track != null and track.get("pieces") is Array:
		_length = maxf(1.0, float(track.get("trackLength", 1.0)))
		_width = maxf(1.0, float(track.get("trackWidth", 1.0)))
		_built = TrackGeometry.build_track(track.pieces, _length, _width, track.get("directionArrow"), track.get("hallMargins"), str(track.get("rostrum", "bottom")), track.get("startLine"), null, [], HallKind.normalise(track.get("hall")))
	queue_redraw()


func _draw() -> void:
	var pad := 14.0
	var avail := size - Vector2(pad, pad) * 2.0
	if avail.x <= 0.0 or avail.y <= 0.0:
		return
	var k := minf(avail.x / _length, avail.y / _width)
	var origin := (size - Vector2(_length, _width) * k) / 2.0
	var to := func(p: Vector2) -> Vector2: return origin + p * k
	# The hall floor.
	var floor_rect := Rect2(origin, Vector2(_length, _width) * k)
	draw_rect(floor_rect, Color(0.13, 0.14, 0.17))
	draw_rect(floor_rect, Color(1, 1, 1, 0.08), false, 1.0)
	if not _outline.is_empty():
		_draw_outdoor(to, k)
		return
	if _built == null:
		return
	var beam := maxf(3.0, 0.16 * k)
	var glow := Color(UiStyle.ACCENT, 0.18)
	for p in _built.pipes:
		draw_line(to.call(p.a), to.call(p.b), glow, beam + 6.0, true)
	for t: PackedVector2Array in _built.orange_tapes:
		draw_polyline(PackedVector2Array(Array(t).map(to)), Color(0.93, 0.42, 0.18), maxf(1.5, 0.05 * k), true)
	for t: PackedVector2Array in _built.tapes:
		draw_polyline(PackedVector2Array(Array(t).map(to)), Color(0.85, 0.72, 0.35), maxf(1.5, 0.05 * k), true)
	for l in _built.lows:
		draw_line(to.call(l[0]), to.call(l[1]), Color(0.72, 0.74, 0.78), maxf(2.0, 0.1 * k), true)
	for d in _built.dots:
		draw_circle(to.call(d.c), maxf(1.5, d.r * k), Color(0.95, 0.36, 0.1) if d.colour == "orange" else Color(0.1, 0.72, 0.32))
	for p in _built.pipes:
		draw_line(to.call(p.a), to.call(p.b), Color(0.93, 0.36, 0.3) if p.has("flex") else Color(0.93, 0.94, 0.96), beam, true)
		if p.oval:
			for end in [p.a, p.b]:
				draw_circle(to.call(end), beam * 0.9, Color(0.93, 0.94, 0.96))
	for m in _built.markers:
		var c: Color = Color(0.95, 0.76, 0.1) if m.colour == "yellow" else Color(0.85, 0.33, 0.12)
		draw_circle(to.call(m.c), maxf(2.5, 0.15 * k), c)
	if _built.has_start_line:
		var a: Vector2 = to.call(Vector2(_built.line_ax, _built.line_ay))
		var b: Vector2 = to.call(Vector2(_built.line_bx, _built.line_by))
		draw_line(a, b, UiStyle.ACCENT, maxf(2.0, beam * 0.8), true)
		# A chevron pointing the race direction from the line's centre.
		var c: Vector2 = to.call(Vector2(_built.line_cx, _built.line_cy))
		var d := Vector2(_built.line_dx, _built.line_dy).normalized()
		var n := Vector2(-d.y, d.x)
		var s := maxf(7.0, 0.35 * k)
		var tip := c + d * s * 1.6
		draw_polyline(PackedVector2Array([tip - d * s + n * s * 0.7, tip, tip - d * s - n * s * 0.7]), UiStyle.ACCENT, maxf(2.0, beam * 0.7), true)


## An outdoor track: the asphalt's edges and the start line.
func _draw_outdoor(to: Callable, k: float) -> void:
	var w := maxf(2.0, 0.25 * k)
	for loop in _outline:
		var pts := PackedVector2Array()
		for p in loop:
			pts.append(to.call(p))
		if pts.size() > 1:
			pts.append(pts[0])
			draw_polyline(pts, Color(UiStyle.ACCENT, 0.18), w + 5.0, true)
			draw_polyline(pts, Color(0.93, 0.94, 0.96), w, true)
	for run in _barriers:
		var pts := PackedVector2Array()
		for p in run:
			pts.append(to.call(p))
		draw_polyline(pts, Color(1.0, 0.8, 0.15), w + 1.0, true)
	if _start_line is Dictionary:
		var a: Vector2 = to.call(Vector2(float(_start_line.a[0]), float(_start_line.a[1])))
		var b: Vector2 = to.call(Vector2(float(_start_line.b[0]), float(_start_line.b[1])))
		draw_line(a, b, UiStyle.ACCENT, maxf(2.0, w), true)
		var c := (a + b) / 2.0
		var d := Vector2(cos(float(_start_line.dir)), sin(float(_start_line.dir)))
		var n := Vector2(-d.y, d.x)
		var s := 7.0
		var tip := c + d * s * 1.6
		draw_polyline(PackedVector2Array([tip - d * s + n * s * 0.7, tip, tip - d * s - n * s * 0.7]), UiStyle.ACCENT, 2.0, true)

## The track from above in the traces, close in on the way round: the lap, coloured by
## where it gains and loses (or by its speed), the other lap's line, and both cars.
extends Control

signal scrub(x: float)

const TrackMap = preload("res://scripts/track_map.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const Plot = preload("res://scripts/trace_plot.gd")
const EVEN := Color(0.62, 0.64, 0.68)
const SLOW := Color(0.2, 0.24, 0.33)
const FAST := Color(0.72, 0.87, 1.0)
const PAD := 26.0

var _map := TrackMap.new()
var _over := Control.new()
var _dots := Control.new()
var _a := {}
var _b := {}
var _corners: Array = []
var _k := 1.0
var _off := Vector2.ZERO
var _part := Vector2(0, INF) # what the charts are showing
var _cars: Array = [] # [where (m), colour]
var _of = null


func _init() -> void:
	clip_contents = true
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.modulate = Color(1, 1, 1, 0.45)
	add_child(_map)
	for c: Control in [_over, _dots]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(c)
	_over.draw.connect(_draw_laps)
	_dots.draw.connect(_draw_cars)
	resized.connect(_fit)


func set_track(track: Dictionary) -> void:
	if _of != track:
		_of = track
		_map.set_track(track)


## b empty: nothing to compare with.
func show_laps(a: Dictionary, b: Dictionary, corners: Array) -> void:
	_a = a
	_b = b
	_corners = corners
	_fit()


func show_part(from: float, to: float) -> void:
	_part = Vector2(from, to)
	_over.queue_redraw()


func show_cars(cars: Array) -> void:
	if cars != _cars:
		_cars = cars
		_dots.queue_redraw()


func _fit() -> void:
	if _a.is_empty() or size.x < 10.0 or size.y < 10.0:
		_over.queue_redraw()
		return
	var box := Rect2(_a.x[0], _a.y[0], 0, 0)
	for i in range(0, _a.n, 20):
		box = box.expand(Vector2(_a.x[i], _a.y[i]))
	var free := size - Vector2(PAD, PAD) * 2.0
	_k = minf(free.x / maxf(1.0, box.size.x), free.y / maxf(1.0, box.size.y))
	_off = size / 2.0 - box.get_center() * _k
	# (the map keeps 14 px clear round itself: this makes its scale the same)
	_map.size = Vector2(_map._length, _map._width) * _k + Vector2(28, 28)
	_map.position = _off - Vector2(14, 14)
	_map.queue_redraw()
	_over.queue_redraw()
	_dots.queue_redraw()


func _line(tr: Dictionary, colour_at: Callable, wide: float) -> void:
	var pts := PackedVector2Array()
	var colours := PackedColorArray()
	var each := maxi(1, roundi(0.2 / tr.step)) if not tr.by_time else 4
	for i in range(0, tr.n, each):
		pts.append(_off + Vector2(tr.x[i], tr.y[i]) * _k)
		colours.append(colour_at.call(i))
	if pts.size() > 1:
		_over.draw_polyline_colors(pts, colours, wide, true)


func _draw_laps() -> void:
	if _a.is_empty():
		return
	if not _b.is_empty():
		_line(_b, func(_i: int) -> Color: return Color(Plot.OTHER, 0.75), 1.5)
	var dim := func(i: int, c: Color) -> Color:
		var x: float = i * _a.step
		return c if x >= _part.x - 0.01 and x <= _part.y + 0.01 else Color(c, 0.25)
	if _b.is_empty():
		var top := 0.1
		for v in _a.ch.speed:
			top = maxf(top, v)
		_line(_a, func(i: int) -> Color: return dim.call(i, SLOW.lerp(FAST, clampf(_a.ch.speed[i] / top, 0.0, 1.0))), 4.0)
	else:
		# Over the metre or so either side: is the other lap getting away, or being caught?
		var near := maxi(1, roundi(1.5 / _a.step))
		_line(_a, func(i: int) -> Color:
			var p := maxi(0, i - near)
			var q := mini(_a.n - 1, i + near)
			var rate: float = ((_a.t[q] - _b.t[q]) - (_a.t[p] - _b.t[p])) / ((q - p) * _a.step)
			var how := clampf(rate / 0.012, -1.0, 1.0) # (0.012 s in a metre is a lot)
			return dim.call(i, EVEN.lerp(Plot.OTHER if how > 0.0 else Plot.LAP, absf(how))), 4.0)
	for c in _corners:
		var i := clampi(roundi(c.apex / _a.step), 1, _a.n - 2)
		var on := Vector2(_a.x[i + 1] - _a.x[i - 1], _a.y[i + 1] - _a.y[i - 1]).normalized()
		var out := Vector2(on.y, -on.x) * (1.0 if c.right else -1.0) # (the outside of it)
		var p := _off + Vector2(_a.x[i], _a.y[i]) * _k + out * 15.0
		_over.draw_string_outline(UiStyle.FONT_BOLD, p + Vector2(-15, 5), "T%d" % c.n, HORIZONTAL_ALIGNMENT_CENTER, 30, 14, 5, Color(0.05, 0.055, 0.07))
		_over.draw_string(UiStyle.FONT_BOLD, p + Vector2(-15, 5), "T%d" % c.n, HORIZONTAL_ALIGNMENT_CENTER, 30, 14, UiStyle.TEXT)


func _draw_cars() -> void:
	for c in _cars:
		_dots.draw_circle(_off + c[0] * _k, 7.0, Color(0.05, 0.055, 0.07))
		_dots.draw_circle(_off + c[0] * _k, 5.0, c[1])


func _gui_input(event: InputEvent) -> void:
	if _a.is_empty():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var best := 0
		var far := INF
		for i in range(0, _a.n, 2):
			var d: float = (_off + Vector2(_a.x[i], _a.y[i]) * _k).distance_squared_to(event.position)
			if d < far:
				far = d
				best = i
		if far < 40.0 * 40.0:
			scrub.emit(best * _a.step)
		accept_event()

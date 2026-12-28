## The traces themselves: charts one above another, all along the same stretch of track (or
## of time), for one lap or two. The wheel zooms, dragging with the right button moves
## along, and pressing or dragging with the left one takes the replay there.
extends Control

signal scrub(x: float) # along the lap
signal zoomed

const UiStyle = preload("res://scripts/ui_style.gd")
const Telemetry = preload("res://scripts/telemetry.gd")

const GUTTER := 214.0 # the names and numbers, on the left
const RULER := 24.0 # the corners' names, along the top
const FOOT := 22.0 # how far round, along the bottom
const BETWEEN := 6.0
const LAP := Color("e07a1c") # this lap, on every chart
const OTHER := Color("3f94ea") # the one it's compared with
const LEAST_WIDE := 3.0 # as far in as it zooms (m or s)

## [{title, unit, a, b (PackedFloat32Array; b empty: only one), low, high, zero (a line at
## 0), up, down (words for above and below 0), text (a number -> what to write), share
## (how tall, against the others), gap (true: the time between the two)}]
var lanes: Array = []
var corners: Array = []
var step := 1.0
var length := 1.0
var by_time := false
var from := 0.0 # what's in view
var to := 1.0
var at := -1.0 # where the replay is (below 0: not in this lap)

var _over: Control # drawn on top, every frame
var _hover := -1.0
var _pressed := false
var _panning := false


func _init() -> void:
	clip_contents = true
	_over = Control.new()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.draw.connect(_draw_over)
	add_child(_over)
	mouse_exited.connect(func() -> void:
		_hover = -1.0
		_over.queue_redraw())
	resized.connect(queue_redraw)


## keep: stay on the stretch that's in view.
func show_lanes(new_lanes: Array, new_corners: Array, tr: Dictionary, keep: bool) -> void:
	keep = keep and is_equal_approx(length, tr.length) and by_time == tr.by_time
	lanes = new_lanes
	corners = new_corners
	step = tr.step
	length = tr.length
	by_time = tr.by_time
	if not keep:
		from = 0.0
		to = length
		zoomed.emit()
	queue_redraw()
	_over.queue_redraw()


func clear() -> void:
	lanes = []
	corners = []
	queue_redraw()
	_over.queue_redraw()


func set_at(x: float) -> void:
	if x != at:
		at = x
		if x >= 0.0 and is_zoomed() and not _panning and (x < from or x > to) and x - to < (to - from) * 0.5 and x > to:
			show_part(x - (to - from) * 0.1, x + (to - from) * 0.9) # (turning the page)
		_over.queue_redraw()


func is_zoomed() -> bool:
	return to - from < length * 0.999


func show_part(a: float, b: float) -> void:
	var wide := clampf(b - a, minf(LEAST_WIDE, length), length)
	from = clampf((a + b - wide) / 2.0, 0.0, length - wide)
	to = from + wide
	zoomed.emit()
	queue_redraw()
	_over.queue_redraw()


func _area() -> Rect2:
	return Rect2(GUTTER, RULER, maxf(10.0, size.x - GUTTER - 10.0), maxf(10.0, size.y - RULER - FOOT))


func _to_x(x: float) -> float:
	var r := _area()
	return r.position.x + (x - from) / (to - from) * r.size.x


func _from_x(px: float) -> float:
	var r := _area()
	return clampf(from + (px - r.position.x) / r.size.x * (to - from), 0.0, length)


func _lane_rects() -> Array:
	var r := _area()
	var shares := 0.0
	for l in lanes:
		shares += l.share
	var free := r.size.y - BETWEEN * maxi(0, lanes.size() - 1)
	var out: Array = []
	var y := r.position.y
	for l in lanes:
		var h: float = free * l.share / shares
		out.append(Rect2(r.position.x, y, r.size.x, h))
		y += h + BETWEEN
	return out


func _gui_input(event: InputEvent) -> void:
	if lanes.is_empty():
		return
	if event is InputEventMouseButton:
		var there := _from_x(event.position.x)
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					var k := 0.8 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.25
					var wide := clampf((to - from) * k, minf(LEAST_WIDE, length), length)
					var share := (there - from) / (to - from)
					show_part(there - wide * share, there + wide * (1.0 - share))
			MOUSE_BUTTON_LEFT:
				_pressed = event.pressed
				if _pressed:
					scrub.emit(there)
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				_panning = event.pressed
		accept_event()
	elif event is InputEventMouseMotion:
		if _panning:
			var by: float = -event.relative.x / _area().size.x * (to - from)
			show_part(from + clampf(by, -from, length - to), to + clampf(by, -from, length - to))
		elif _pressed:
			scrub.emit(_from_x(event.position.x))
		_hover = _from_x(event.position.x) if event.position.x >= GUTTER else -1.0
		_over.queue_redraw()
		accept_event()


func _y(lane: Dictionary, rect: Rect2, v: float) -> float:
	return rect.end.y - 3.0 - (clampf(v, lane.low, lane.high) - lane.low) / (lane.high - lane.low) * (rect.size.y - 6.0)


## A line's points in view: every one of them, or the lowest and highest in each two pixels.
func _points(lane: Dictionary, rect: Rect2, v: PackedFloat32Array) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(_to_x(from), _y(lane, rect, _value(v, from)))]) # (right up to the edges)
	var a := clampi(floori(from / step) + 1, 0, v.size() - 1)
	var b := clampi(ceili(to / step) - 1, 0, v.size() - 1)
	var each := maxi(1, floori((b - a) / maxf(1.0, rect.size.x / 2.0)))
	var i := a
	while i <= b:
		if each <= 2:
			out.append(Vector2(_to_x(i * step), _y(lane, rect, v[i])))
			i += 1
			continue
		var low := i
		var high := i
		for k in range(i, mini(b, i + each - 1) + 1):
			if v[k] < v[low]:
				low = k
			if v[k] > v[high]:
				high = k
		for k in [mini(low, high), maxi(low, high)]:
			out.append(Vector2(_to_x(k * step), _y(lane, rect, v[k])))
		i += each
	out.append(Vector2(_to_x(to), _y(lane, rect, _value(v, to))))
	return out


## Charts that say how close they may go in (fit) show the ups and downs of what's in view.
func _fit_lanes() -> void:
	for l in lanes:
		if not l.has("fit") or l.a.is_empty():
			continue
		if not l.has("whole"):
			l.whole = [l.low, l.high]
		l.low = l.whole[0]
		l.high = l.whole[1]
		if not is_zoomed():
			continue
		var low := INF
		var high := -INF
		for v in [l.a, l.b]:
			if v.is_empty():
				continue
			for i in range(clampi(floori(from / step), 0, v.size() - 1), clampi(ceili(to / step), 0, v.size() - 1) + 1):
				low = minf(low, v[i])
				high = maxf(high, v[i])
		var wide := maxf(l.fit, (high - low) * 1.16)
		l.low = maxf(l.low, (low + high - wide) / 2.0)
		l.high = minf(l.high, (low + high + wide) / 2.0)


func _draw() -> void:
	if lanes.is_empty():
		return
	_fit_lanes()
	var area := _area()
	var rects := _lane_rects()
	var font := UiStyle.FONT_SEMIBOLD
	for i in lanes.size():
		draw_rect(rects[i], Color(1, 1, 1, 0.025))
	var named := -100.0
	for c in corners:
		if c.to < from or c.from > to:
			continue
		var a := maxf(area.position.x, _to_x(c.from))
		var b := minf(area.end.x, _to_x(c.to))
		draw_rect(Rect2(a, area.position.y, b - a, area.size.y), Color(1, 1, 1, 0.045))
		var middle := _to_x(c.apex)
		if middle > area.position.x and middle < area.end.x and middle - named > 24.0:
			named = middle
			draw_string(font, Vector2(middle - 20, RULER - 7), "T%d" % c.n, HORIZONTAL_ALIGNMENT_CENTER, 40, 16, UiStyle.TEXT)
	# How far round.
	var each := _nice((to - from) / maxf(2.0, area.size.x / 110.0))
	var x := ceilf(from / each) * each
	while x <= to:
		var px := _to_x(x)
		draw_line(Vector2(px, area.position.y), Vector2(px, area.end.y), Color(1, 1, 1, 0.05))
		var said := ("%.*f" % [0 if each >= 1.0 else 1, x]) + (" s" if by_time else " m")
		draw_string(font, Vector2(px - 40, size.y - 6), said, HORIZONTAL_ALIGNMENT_CENTER, 80, 14, UiStyle.DIM)
		x += each
	for i in lanes.size():
		_draw_lane(lanes[i], rects[i], font)


func _draw_lane(lane: Dictionary, rect: Rect2, font: Font) -> void:
	var zero := _y(lane, rect, 0.0)
	if lane.zero and lane.low < 0.0 and lane.high > 0.0:
		draw_line(Vector2(rect.position.x, zero), Vector2(rect.end.x, zero), Color(1, 1, 1, 0.22))
	# Which way is which, or how high it goes, beside it where there's room.
	if rect.size.y > 34.0:
		var words: Array = [lane.up, lane.down] if lane.up != "" else [lane.text.call(lane.high).get_slice(" ", 0), lane.text.call(lane.low).get_slice(" ", 0)]
		draw_string(font, Vector2(GUTTER - 88, rect.position.y + 11), words[0], HORIZONTAL_ALIGNMENT_RIGHT, 82, 12, UiStyle.DIM)
		draw_string(font, Vector2(GUTTER - 88, rect.end.y - 1), words[1], HORIZONTAL_ALIGNMENT_RIGHT, 82, 12, UiStyle.DIM)
	if lane.a.is_empty():
		draw_string(font, Vector2(rect.position.x, rect.get_center().y + 5), "Not recorded for this car", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 15, UiStyle.DIM)
		return
	for one in [[lane.b, OTHER, 1.5], [lane.a, LAP, 2.0]]:
		if one[0].is_empty():
			continue
		var pts := _points(lane, rect, one[0])
		if pts.size() < 2:
			continue
		if lane.get("gap", false):
			# Its colour is the lap that's ahead.
			var colours := PackedColorArray()
			for p in pts:
				colours.append(OTHER if p.y < zero else LAP)
			draw_polyline_colors(pts, colours, one[2], true)
		else:
			draw_polyline(pts, one[1], one[2], true)


static func _nice(v: float) -> float:
	var ten := pow(10.0, floorf(log(maxf(v, 1e-6)) / log(10.0)))
	for m in [1.0, 2.0, 5.0]:
		if v <= m * ten:
			return m * ten
	return 10.0 * ten


func _draw_over() -> void:
	if lanes.is_empty():
		return
	var area := _area()
	var rects := _lane_rects()
	var x := _hover if _hover >= 0.0 else at
	if at >= from and at <= to:
		_over.draw_line(Vector2(_to_x(at), area.position.y - 4), Vector2(_to_x(at), area.end.y), Color.WHITE, 2.0)
	if _hover >= from and _hover <= to:
		_over.draw_line(Vector2(_to_x(_hover), area.position.y), Vector2(_to_x(_hover), area.end.y), Color(1, 1, 1, 0.4), 1.0)
	for i in lanes.size():
		var lane: Dictionary = lanes[i]
		var rect: Rect2 = rects[i]
		var y := rect.position.y + minf(15.0, rect.size.y * 0.5 + 5.0)
		_over.draw_string(UiStyle.FONT_SEMIBOLD, Vector2(8, y), lane.title, HORIZONTAL_ALIGNMENT_LEFT, GUTTER - 88, 16, UiStyle.TEXT)
		# (numbers only for a place that's in view: any other's would match nothing here)
		if x < from or x > to or lane.a.is_empty():
			continue
		var line := 0
		for one in [[lane.a, LAP], [lane.b, OTHER]]:
			if one[0].is_empty():
				continue
			var v := _value(one[0], x)
			var colour: Color = one[1]
			if lane.get("gap", false):
				colour = OTHER if v > 0.0 else LAP
			if x >= from and x <= to:
				_over.draw_circle(Vector2(_to_x(x), _y(lane, rect, v)), 5.0, Color(0.06, 0.066, 0.086))
				_over.draw_circle(Vector2(_to_x(x), _y(lane, rect, v)), 3.5, colour)
			# One under the other, or beside the name where there's no room.
			var below := y + 18.0 + 17.0 * line
			if below < rect.end.y:
				_over.draw_rect(Rect2(8, below - 9, 8, 8), colour)
				_over.draw_string(UiStyle.FONT_SEMIBOLD, Vector2(21, below), lane.text.call(v), HORIZONTAL_ALIGNMENT_LEFT, GUTTER - 100, 16, UiStyle.TEXT)
			elif line == 0:
				_over.draw_string(UiStyle.FONT_SEMIBOLD, Vector2(GUTTER - 92, y), lane.text.call(v), HORIZONTAL_ALIGNMENT_RIGHT, 84, 15, UiStyle.TEXT)
			line += 1


func _value(v: PackedFloat32Array, x: float) -> float:
	var k := clampf(x / step, 0.0, v.size() - 1)
	var i := mini(floori(k), v.size() - 2)
	return lerpf(v[i], v[i + 1], k - i)

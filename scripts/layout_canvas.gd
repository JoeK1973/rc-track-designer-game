## The layout editor's picture of the track from above, with its barriers to
## drag about. Drag on the ground to lay a new one; click one to pick it, drag
## it to move it, drag its round handles to move a point and the small ones
## between them to bend it. Wheel to zoom, right-drag to move the picture.
extends Control

const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

signal edited
signal picked

const HANDLE := 9.0 # px
const LINE_COLOUR := Color(0.25, 0.85, 1.0)

var track := "" # OutdoorLayout.TRACKS
var outdoor = null # OutdoorTrack
var barriers: Array = []
var selected := -1
## The way round: points, or empty (the editor works it out).
var lap := PackedVector2Array()
var start_line := {} # track.json's
var can_edit := true

var _picture: Texture2D
var _base = null # LaneLine: the surface without barriers
var _size := Vector2.ONE # m
var _zoom := 1.0
var _middle := Vector2.ZERO # m, at the control's middle
var _drag := {} # {what: "new" | "move" | "point" | "pan", ...}
var _undo: Array = []
var _redo: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK
	resized.connect(queue_redraw)


func open(name: String, track_scene, list: Array) -> void:
	track = name
	outdoor = track_scene
	_picture = load("%s/%s.png" % [OutdoorLayout.DIR, name])
	_base = OutdoorLayout.base_field(name)
	_size = OutdoorLayout.size_of(name)
	start_line = outdoor.meta.start_line
	barriers = list.duplicate(true)
	_undo = []
	_redo = []
	selected = -1
	lap = PackedVector2Array()
	_zoom = 1.0
	_middle = _size / 2.0
	queue_redraw()
	picked.emit()


# --- Coordinates -----------------------------------------------------------------------

func _ppm() -> float:
	return maxf(1.0, minf(size.x / _size.x, size.y / _size.y) * _zoom)


func to_px(m: Vector2) -> Vector2:
	return size / 2.0 + (m - _middle) * _ppm()


func to_m(px: Vector2) -> Vector2:
	return _middle + (px - size / 2.0) / _ppm()


func _keep_in_view() -> void:
	var half := size / 2.0 / _ppm()
	for a in 2:
		_middle[a] = _size[a] / 2.0 if half[a] * 2.0 >= _size[a] else clampf(_middle[a], half[a], _size[a] - half[a])


func zoom(by: float, at := Vector2.INF) -> void:
	if at == Vector2.INF:
		at = size / 2.0
	var under := to_m(at)
	_zoom = clampf(_zoom * by, 1.0, 6.0)
	_middle += under - to_m(at)
	_keep_in_view()
	queue_redraw()


# --- Changing it -----------------------------------------------------------------------

func _remember(was: Array) -> void:
	_undo.append(was)
	if _undo.size() > 100:
		_undo.pop_front()
	_redo = []


func undo() -> void:
	_swap(_undo, _redo)


func redo() -> void:
	_swap(_redo, _undo)


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func _swap(from: Array, to: Array) -> void:
	if from.is_empty() or not _drag.is_empty():
		return
	to.append(barriers.duplicate(true))
	barriers = from.pop_back()
	_pick(-1)
	edited.emit()


## All the barriers at once (clear, or the standard ones).
func replace(list: Array) -> void:
	_remember(barriers)
	barriers = list.duplicate(true)
	_pick(-1)
	edited.emit()


func delete_selected() -> void:
	if selected < 0 or not _drag.is_empty():
		return
	_remember(barriers.duplicate(true))
	barriers.remove_at(selected)
	_pick(-1)
	edited.emit()


## Straight again between its two ends.
func straighten() -> void:
	if selected < 0 or barriers[selected].pts.size() <= 4:
		return
	_remember(barriers.duplicate(true))
	var p: Array = barriers[selected].pts
	barriers[selected].pts = p.slice(0, 2) + p.slice(-2)
	queue_redraw()
	picked.emit()
	edited.emit()


func _pick(i: int) -> void:
	selected = i
	queue_redraw()
	picked.emit()


func _others(but: int) -> Array:
	var out: Array = []
	for i in barriers.size():
		if i != but:
			out.append(OutdoorLayout.run_of(barriers[i], track))
	return out


func _snapped(p: Vector2, but: int) -> Vector2:
	return OutdoorLayout.snap_end(p, _base, _others(but), outdoor)


func barrier_at(px: Vector2) -> int:
	var best := -1
	var near := 10.0
	for i in barriers.size():
		var run := OutdoorLayout.run_of(barriers[i], track)
		var d := OutdoorLayout.distance_to(run, to_m(px)) * _ppm()
		if d < near:
			near = d
			best = i
	return best


## The selected barrier's handle there: {at: its point's place, new: a point to
## be added there}, or {}.
func _handle_at(px: Vector2) -> Dictionary:
	if selected < 0:
		return {}
	var p := OutdoorLayout.points(barriers[selected].pts)
	for i in p.size():
		if to_px(p[i]).distance_to(px) <= HANDLE + 5.0:
			return {"at": i, "new": false}
	if p.size() < OutdoorLayout.MOST_POINTS:
		for i in p.size() - 1:
			if _roomy(p, i) and to_px(_between(i)).distance_to(px) <= HANDLE + 3.0:
				return {"at": i + 1, "new": true}
	return {}


## Room between two points for a handle, and to take hold of the barrier itself?
func _roomy(p: PackedVector2Array, i: int) -> bool:
	return to_px(p[i]).distance_to(to_px(p[i + 1])) > 80.0


## Half-way along the barrier between point i and the next.
func _between(i: int) -> Vector2:
	var p := OutdoorLayout.points(barriers[selected].pts)
	return OutdoorLayout.nearest_on(OutdoorLayout.run_of(barriers[selected], track), (p[i] + p[i + 1]) / 2.0)


# --- The mouse -------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if outdoor == null:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom(1.15, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom(1.0 / 1.15, event.position)
		elif event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if event.pressed and _drag.is_empty():
				_drag = {"what": "pan", "from": event.position, "middle": _middle}
			elif not event.pressed and _drag.get("what") == "pan":
				_drag = {}
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				grab_focus()
				press(event.position)
			else:
				release(event.position)
		accept_event()
	elif event is InputEventMouseMotion:
		motion(event.position)


func press(px: Vector2) -> void:
	if not _drag.is_empty():
		return
	var was := barriers.duplicate(true)
	var h := _handle_at(px) if can_edit else {}
	if not h.is_empty():
		if h.new:
			var m := _between(h.at - 1)
			barriers[selected].pts.insert(h.at * 2, m.y)
			barriers[selected].pts.insert(h.at * 2, m.x)
		_drag = {"what": "point", "at": h.at, "was": was, "moved": false}
		return
	var i := barrier_at(px)
	if i >= 0:
		_pick(i)
		if can_edit:
			_drag = {"what": "move", "from": to_m(px), "pts": barriers[i].pts.duplicate(), "was": was, "moved": false, "px": px}
		return
	_pick(-1)
	if can_edit and barriers.size() < OutdoorLayout.MOST_BARRIERS:
		_drag = {"what": "new", "a": _snapped(_inside(to_m(px)), -1), "b": to_m(px), "px": px}


func _inside(m: Vector2) -> Vector2:
	return m.clamp(Vector2.ZERO, _size)


func motion(px: Vector2) -> void:
	if _drag.is_empty():
		return
	var m := _inside(to_m(px))
	match _drag.what:
		"pan":
			_middle = _drag.middle - (px - _drag.from) / _ppm()
			_keep_in_view()
		"new":
			_drag.b = _snapped(m, -1)
		"move":
			if not _drag.moved and px.distance_to(_drag.px) < 4.0:
				return
			_drag.moved = true
			_shift(m - _drag.from)
		"point":
			_drag.moved = true
			var last: int = barriers[selected].pts.size() / 2 - 1
			if _drag.at in [0, last]:
				m = _snapped(m, selected)
			barriers[selected].pts[_drag.at * 2] = snappedf(m.x, 0.001)
			barriers[selected].pts[_drag.at * 2 + 1] = snappedf(m.y, 0.001)
	queue_redraw()


func _shift(by: Vector2) -> void:
	var p: Array = _drag.pts
	for i in range(0, p.size(), 2):
		var q := _inside(Vector2(p[i], p[i + 1]) + by)
		barriers[selected].pts[i] = snappedf(q.x, 0.001)
		barriers[selected].pts[i + 1] = snappedf(q.y, 0.001)


func release(_px: Vector2) -> void:
	var d := _drag
	if d.is_empty() or d.what == "pan":
		return
	_drag = {}
	if d.what == "new":
		var b = OutdoorLayout.clean_barrier({"pts": OutdoorLayout.flat(PackedVector2Array([d.a, d.b]))}, _size)
		if b != null and _px.distance_to(d.px) > 8.0:
			_remember(barriers.duplicate(true))
			barriers.append(b)
			_pick(barriers.size() - 1)
			edited.emit()
		queue_redraw()
		return
	if not d.moved:
		barriers = d.was
		queue_redraw()
		return
	if d.what == "move":
		var p: Array = barriers[selected].pts
		for i in [0, p.size() - 2]:
			var q := _snapped(Vector2(p[i], p[i + 1]), selected)
			p[i] = snappedf(q.x, 0.001)
			p[i + 1] = snappedf(q.y, 0.001)
	var c = OutdoorLayout.clean_barrier(barriers[selected], _size)
	if c == null:
		barriers = d.was # (squashed to nothing)
	else:
		_remember(d.was)
		barriers[selected] = c
	queue_redraw()
	picked.emit()
	edited.emit()


# --- Drawing ---------------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.035, 0.045))
	if outdoor == null:
		return
	draw_texture_rect(_picture, Rect2(to_px(Vector2.ZERO), _size * _ppm()), false)
	var k := _ppm()
	if not start_line.is_empty():
		var a := to_px(Vector2(start_line.a[0], start_line.a[1]))
		var b := to_px(Vector2(start_line.b[0], start_line.b[1]))
		draw_line(a, b, UiStyle.ACCENT, 4.0, true)
		_arrow((a + b) / 2.0 + Vector2.from_angle(start_line.dir) * 20.0, Vector2.from_angle(start_line.dir), 11.0, UiStyle.ACCENT, 4.0)
	_draw_lap()
	var w := maxf(5.0, OutdoorLayout.TRACKS[track].width * k * 1.5)
	for i in barriers.size():
		_draw_barrier(OutdoorLayout.run_of(barriers[i], track), w, i == selected)
	if _drag.get("what") == "new" and _drag.a.distance_to(_drag.b) > 0.05:
		_draw_barrier(PackedVector2Array([_drag.a, _drag.b]), w, true)
		_note(_drag.a.distance_to(_drag.b), (_drag.a + _drag.b) / 2.0)
	if selected >= 0 and selected < barriers.size():
		var run := OutdoorLayout.run_of(barriers[selected], track)
		if can_edit:
			var p := OutdoorLayout.points(barriers[selected].pts)
			if p.size() < OutdoorLayout.MOST_POINTS and _drag.is_empty():
				for i in p.size() - 1:
					if _roomy(p, i):
						draw_circle(to_px(_between(i)), 6.0, Color(0, 0, 0, 0.7), true, -1.0, true)
						draw_circle(to_px(_between(i)), 4.5, Color(1, 1, 1, 0.75), true, -1.0, true)
			for q in p:
				draw_circle(to_px(q), HANDLE, Color.WHITE, true, -1.0, true)
				draw_circle(to_px(q), HANDLE - 3.0, UiStyle.ACCENT, true, -1.0, true)
		_note(OutdoorLayout.length_of(run), run[run.size() / 2] if run.size() > 2 else (run[0] + run[1]) / 2.0)


func _draw_barrier(run: PackedVector2Array, w: float, picked_one: bool) -> void:
	var px := PackedVector2Array()
	for p in run:
		px.append(to_px(p))
	draw_polyline(px, UiStyle.ACCENT if picked_one else Color(0, 0, 0, 0.75), w + (7.0 if picked_one else 4.0), true)
	if OutdoorLayout.TRACKS[track].smooth:
		draw_polyline(px, Color(1.0, 0.82, 0.1), w, true)
		return
	draw_polyline(px, Color(0.96, 0.96, 0.96), w, true)
	for i in run.size() - 1:
		var n := maxi(1, int(round(run[i].distance_to(run[i + 1]) / 0.6)))
		for k in range(1, n, 2):
			draw_line(px[i].lerp(px[i + 1], float(k) / n), px[i].lerp(px[i + 1], float(k + 1) / n), Color(0.85, 0.12, 0.1), w)


func _draw_lap() -> void:
	if lap.size() < 10:
		return
	var px := PackedVector2Array()
	for p in lap:
		px.append(to_px(p))
	px.append(px[0])
	draw_polyline(px, Color(LINE_COLOUR, 0.75), 2.5, true)
	for i in range(20, lap.size() - 5, 45):
		_arrow(px[i], (px[i + 3] - px[i - 3]).normalized(), 7.0, LINE_COLOUR, 2.5)


func _arrow(at: Vector2, along: Vector2, s: float, c: Color, w: float) -> void:
	var n := along.orthogonal()
	draw_polyline(PackedVector2Array([at - along * s + n * s * 0.8, at, at - along * s - n * s * 0.8]), c, w, true)


func _note(length: float, at: Vector2) -> void:
	var font := get_theme_default_font()
	var text := "%.1f m" % length
	var s := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	var p := to_px(at) + Vector2(14, -30)
	draw_rect(Rect2(p + Vector2(-6, -s.y + 3), s + Vector2(12, 4)), Color(0, 0, 0, 0.75))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

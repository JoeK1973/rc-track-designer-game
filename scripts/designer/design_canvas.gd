## The designer's track area: draws the design the way the website's canvas
## does (1 m grid, rostrum, dimensions, pieces with length labels, markers,
## race-direction arrow, measurements, validation marks) and handles the
## mouse: drop pieces from the palette, select (click, Ctrl/Shift-click,
## drag a box), move with snapping, move the arrow, measure.
extends Control

signal selection_changed
## The design was edited by the mouse (a move, a drop, a measurement...).
signal edited

const DesignModel = preload("res://scripts/designer/design_model.gd")
const StartSpots = preload("res://scripts/start_spots.gd")
const TrackGeometry = preload("res://scripts/track_geometry.gd")
const ArcPiece = preload("res://scripts/arc_piece.gd")
const FlexPiece = preload("res://scripts/flex_piece.gd")
const FloorPiece = preload("res://scripts/floor_piece.gd")
const ViewPoints = preload("res://scripts/view_points.gd")

const DARK := Color("17212b")
const ACCENT := Color("e54b38")
const GRID := Color("d9e0e4")
const PAPER := Color("fbfcfd")
const BORDER := Color("9daab2")
const MUTED := Color("5f6b74")
const YELLOW := Color("f2c94c")
const YELLOW_EDGE := Color("d8a900")
const RED := Color("e4503b")
const RED_EDGE := Color("c93427")
const ORANGE_DOT := Color("ff5a1a")
const ORANGE_DOT_EDGE := Color("b53a0a")
const GREEN_DOT := Color("12b850")
const GREEN_DOT_EDGE := Color("0b7a35")
const WARN := Color("d97706")
const MOST_ZOOM := 8.0
const PIECE_HALF_HEIGHT := 17.0 # px: the website's 34 px piece box
const MARGIN := {"left": 64.0, "top": 50.0, "right": 64.0, "bottom": 56.0}

var model: DesignModel
var read_only := false
var validation := true
var measure_mode := false:
	set(v):
		measure_mode = v
		_measure_start = null
		_measure_current = null
		_measure_snap = null
		selected_measurement = -1
		queue_redraw()

## Drawing the start line: click its two ends (on a piece, its centre line).
var start_line_mode := false:
	set(v):
		start_line_mode = v
		_measure_start = null
		_measure_current = null
		_measure_snap = null
		queue_redraw()

## Drawing a curve: click its two ends, then bend the line and click again.
var arc_mode := false:
	set(v):
		arc_mode = v
		_arc = {}
		_snap = null
		if v:
			set_selection([], "")
		queue_redraw()

## Drawing a flexible barrier ("flex"), tape ("tape", "orange-tape") or a curve of bot dots
## ("orange-dots", "green-dots"): click each of its
## points, then the last one again to finish. "": not.
var flex_mode := "":
	set(v):
		flex_mode = v
		_flex = PackedVector2Array()
		_flex_at = null
		_snap = null
		if v != "":
			set_selection([], "")
		queue_redraw()

## Placing grid positions: a click puts grid_count of them down, the first
## where you click and the rest behind it, grid_spacing metres apart.
var grid_mode := false:
	set(v):
		grid_mode = v
		_grid_at = null
		queue_redraw()
var grid_count := 1
var grid_spacing := 1.1
var selected_grid: Array = [] # indices into the model's grid

var selected: Array = [] # instanceIds
var primary := "" # the piece the inspector shows
var selected_measurement := -1

var _origin := Vector2.ZERO # px of the track's top-left corner
var _ppm := 50.0 # px per metre
var _zoom := 1.0 # times the size that fits
var _middle := Vector2.ZERO # what's in the middle of the view (metres), zoomed in
var _pan = null # moving the view: {from: px, middle: metres}
var _palette = null # piece being dragged from the palette
var _preview = null # {type, length, x, y, rotation} (percent)
var _snap = null # metres
var _moving := "" # anchor instanceId
var _moving_ids: Array = []
var _move_start = null # snapshot before the move
var _move_changed := false
var _move_offset := Vector2.ZERO # percent, pointer minus anchor
var _arrow_drag = null # percent offset
var _marquee = null # {start, current (px), additive}
var _grid_at = null # metres: where the mouse is while placing
var _grid_drag = null # {at: metres, hit: index, start: snapshot, moved}
var _arc := {} # the curve being drawn: {a, b, at, bend, smooth} (metres), as far as it's got
var _arc_drag := {} # a selected curve's handle: {id, handle: 0 start, 1 end, 2 apex, start, moved, smooth}
var _flex := PackedVector2Array() # the points put down so far (metres)
var _flex_at = null # where the next one would go
var _flex_drag := {} # a selected one's point: {id, index, start, moved}
var flex_point := -1 # which of its points was picked last (Delete takes it out)
var _measure_start = null # metres
var _measure_current = null
var _measure_snap = null
var _time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK


func _process(delta: float) -> void:
	_time += delta
	# The pulses (snap ring, open ends, overlaps) animate.
	if _snap != null or (validation and model != null and (not model.disconnected_endpoints().is_empty() or not model.collisions().is_empty())):
		queue_redraw()


# --- Coordinates -------------------------------------------------------------------------

func _fit() -> void:
	var L := model.safe_length()
	var W := model.safe_width()
	var avail := size - Vector2(MARGIN.left + MARGIN.right, MARGIN.top + MARGIN.bottom)
	_ppm = maxf(1.0, minf(avail.x / L, avail.y / W)) * _zoom
	var used := Vector2(L, W) * _ppm
	var corner := Vector2(MARGIN.left, MARGIN.top)
	_origin = corner + (avail - used) / 2.0
	if _zoom > 1.0:
		for a in 2:
			if used[a] > avail[a]: # (no further than the track's edges)
				_origin[a] = clampf(corner[a] + avail[a] / 2.0 - _middle[a] * _ppm, corner[a] + avail[a] - used[a], corner[a])
		_middle = px_to_m(corner + avail / 2.0)


## In or out, keeping what's at `at` (px; the middle, if it isn't given) where it is.
func zoom(by: float, at := Vector2.INF) -> void:
	if model == null or _marquee != null:
		return
	_fit()
	var centre := Vector2(MARGIN.left, MARGIN.top) + (size - Vector2(MARGIN.left + MARGIN.right, MARGIN.top + MARGIN.bottom)) / 2.0
	if at == Vector2.INF:
		at = centre
	var under := px_to_m(at)
	var was := _ppm / _zoom
	_zoom = clampf(_zoom * by, 1.0, MOST_ZOOM)
	if _zoom < 1.01:
		_zoom = 1.0
	_middle = under + (centre - at) / (was * _zoom)
	_fit()
	queue_redraw()


## All of it in view.
func whole() -> void:
	_zoom = 1.0
	_pan = null
	queue_redraw()


func m_to_px(m: Vector2) -> Vector2:
	return _origin + m * _ppm


func px_to_m(px: Vector2) -> Vector2:
	return (px - _origin) / _ppm


func pct_to_px(p: Vector2) -> Vector2:
	return _origin + Vector2(p.x / 100.0 * model.safe_length(), p.y / 100.0 * model.safe_width()) * _ppm


## Pointer → percent of the area, clamped; null when outside it.
func px_to_pct(px: Vector2, clamp_inside := false):
	var area := Rect2(_origin, Vector2(model.safe_length(), model.safe_width()) * _ppm)
	if not clamp_inside and not (area.has_point(px) and Rect2(Vector2.ZERO, size).has_point(px)): # (zoomed in, it goes on behind the panels)
		return null
	var m := px_to_m(px)
	return Vector2(clampf(m.x / model.safe_length() * 100.0, 0.0, 100.0), clampf(m.y / model.safe_width() * 100.0, 0.0, 100.0))


func _piece_length_px(p: Dictionary) -> float:
	if DesignModel.is_marker(p.type):
		return DesignModel.marker_radius(p) * 2.0 * _ppm
	return minf(float(p.length), model.safe_length()) * _ppm


## Corners of a piece's on-screen box (as the website's rotated element).
func _piece_box(p: Dictionary) -> PackedVector2Array:
	var c := pct_to_px(Vector2(p.x, p.y))
	var half_len := _piece_length_px(p) / 2.0
	var half_h := half_len if DesignModel.is_marker(p.type) else PIECE_HALF_HEIGHT
	var a := deg_to_rad(float(p.rotation))
	var u := Vector2(cos(a), sin(a))
	var n := Vector2(-u.y, u.x)
	return PackedVector2Array([c - u * half_len - n * half_h, c + u * half_len - n * half_h,
		c + u * half_len + n * half_h, c - u * half_len + n * half_h])


func piece_at(px: Vector2):
	var under = null
	for i in range(model.pieces.size() - 1, -1, -1):
		var p: Dictionary = model.pieces[i]
		if FlexPiece.has(p.type):
			if _path_distance(px, model.path(p)) <= (8.0 if FlexPiece.is_tape(p.type) else maxf(8.0, FloorPiece.CURVE_DOT / 2.0 * _ppm) if FloorPiece.is_dots(p.type) else 11.0):
				if p.type == "flex":
					return p
				if under == null: # (tape's under everything else)
					under = p
			continue
		if p.type == "arc":
			if _path_distance(px, model.path(p)) <= PIECE_HALF_HEIGHT:
				return p
			continue
		if Geometry2D.is_point_in_polygon(px, _piece_box(p)):
			if not FloorPiece.is_low(p.type):
				return p
			if under == null:
				under = p
	return under


## How far (px) a point on the screen is from a line of points in metres.
func _path_distance(px: Vector2, path: PackedVector2Array) -> float:
	var best := INF
	for i in path.size() - 1:
		best = minf(best, px.distance_to(Geometry2D.get_closest_point_to_segment(px, m_to_px(path[i]), m_to_px(path[i + 1]))))
	return best


## The selected curve, when it's the only piece selected and can be changed.
func _handled_arc():
	if read_only or selected.size() != 1:
		return null
	var p = model.find(selected[0])
	return p if p != null and p.type == "arc" and not p.get("locked", false) else null


## Its handles, in metres: start, end and apex.
func _arc_handles(p: Dictionary) -> Array:
	return model.endpoints(p) + [model.apex(p)]


func _press_arc(px: Vector2) -> void:
	if px_to_pct(px) == null:
		return
	_move_arc(px)
	if not _arc.has("a"):
		_arc = {"a": _arc.at}
	elif not _arc.has("b"):
		if _arc.a.distance_to(_arc.at) >= ArcPiece.MIN_LENGTH:
			_arc.b = _arc.at
			_arc.bend = 0.0
			_arc.smooth = false
			_snap = null
	else:
		var id := model.add_arc(_arc.a, _arc.b, _arc.bend)
		arc_mode = false
		set_selection([id], id)
		edited.emit()
	queue_redraw()


func _move_arc(px: Vector2) -> void:
	var m := px_to_m(px).clamp(Vector2.ZERO, Vector2(model.safe_length(), model.safe_width()))
	if _arc.has("b"):
		_arc.merge(model.arc_bend(_arc.a, _arc.b, m), true)
	else:
		_snap = model.snap_end(m)
		_arc.at = _snap if _snap != null else m
	queue_redraw()


## Drags a selected curve's end (keeping its shape) or apex.
func _drag_arc(px: Vector2) -> void:
	var p = model.find(_arc_drag.id)
	if p == null:
		_arc_drag = {}
		return
	var m := px_to_m(px).clamp(Vector2.ZERO, Vector2(model.safe_length(), model.safe_width()))
	var e: Array = model.endpoints(p)
	if _arc_drag.handle == 2:
		var got := model.arc_bend(e[0], e[1], m, p.instanceId)
		_arc_drag.smooth = got.smooth
		model.place_arc(p, e[0], e[1], got.bend)
	else:
		_snap = model.snap_end(m, p.instanceId)
		var ends := e.duplicate()
		ends[_arc_drag.handle] = _snap if _snap != null else m
		if ends[0].distance_to(ends[1]) < ArcPiece.MIN_LENGTH:
			return
		model.place_arc(p, ends[0], ends[1], _arc_drag.shape * ends[0].distance_to(ends[1]))
	_arc_drag.moved = true
	model.touch()


## The selected flexible barrier or tape, when it's the only piece selected and can be changed.
func _handled_flex():
	if read_only or selected.size() != 1:
		return null
	var p = model.find(selected[0])
	return p if p != null and FlexPiece.has(p.type) and not p.get("locked", false) else null


func _on_track(px: Vector2) -> Vector2:
	return px_to_m(px).clamp(Vector2.ZERO, Vector2(model.safe_length(), model.safe_width()))


func _press_flex(px: Vector2) -> void:
	if px_to_pct(px) == null:
		return
	if _flex.size() > 0 and px.distance_to(m_to_px(_flex[-1])) <= 9.0:
		finish_flex()
		return
	_move_flex(px)
	_flex.append(_flex_at)
	if _flex.size() >= FlexPiece.MOST_POINTS:
		finish_flex()
	queue_redraw()


func _move_flex(px: Vector2) -> void:
	var m := _on_track(px)
	_snap = model.snap_flex(flex_mode, m, _flex[-1] if _flex.size() > 0 else null)
	_flex_at = _snap if _snap != null else m
	if flex_mode == "tape":
		_snap = null
	queue_redraw()


## Ends what's being drawn at the last point put down.
func finish_flex() -> void:
	if _flex.size() < 2:
		return
	var id := model.add_flex(flex_mode, _flex)
	flex_mode = ""
	if id != "":
		set_selection([id], id)
		edited.emit()


## Takes back the last point put down.
func undo_flex_point() -> void:
	if _flex.size() > 0:
		_flex.remove_at(_flex.size() - 1)
		queue_redraw()


## The handle under the mouse: {index, new: pulled out from between two}, or {}.
func _flex_handle(p: Dictionary, px: Vector2) -> Dictionary:
	var pts := model.flex_points(p)
	var hit := {}
	var best := 9.0
	for i in pts.size():
		if px.distance_to(m_to_px(pts[i])) <= best:
			best = px.distance_to(m_to_px(pts[i]))
			hit = {"index": i, "new": false}
	if not hit.is_empty():
		return hit
	var middles := model.flex_middles(p)
	for i in middles.size():
		if _roomy(pts, i) and px.distance_to(m_to_px(middles[i])) <= 8.0:
			return {"index": i + 1, "new": true}
	return {}


## How big to draw its points: smaller when they're close together on the screen.
func _dot_size(pts: PackedVector2Array) -> float:
	var close := INF
	for i in pts.size() - 1:
		close = minf(close, pts[i].distance_to(pts[i + 1]) * _ppm)
	return clampf(close * 0.42, 4.0, 7.5)


func _roomy(pts: PackedVector2Array, i: int) -> bool:
	return pts[i].distance_to(pts[i + 1]) * _ppm >= 34.0 and pts.size() < FlexPiece.MOST_POINTS


func _drag_flex(px: Vector2) -> void:
	var p = model.find(_flex_drag.id)
	if p == null:
		_flex_drag = {}
		return
	var pts := model.flex_points(p)
	var i: int = _flex_drag.index
	if not _flex_drag.moved and px.distance_to(_flex_drag.at) < 3.0:
		return
	var m := _on_track(px)
	_snap = model.snap_flex(p.type, m, pts[i - 1] if i > 0 else pts[1], p.instanceId)
	pts[i] = _snap if _snap != null else m
	if p.type == "tape":
		_snap = null
	if model.place_flex(p, pts):
		_flex_drag.moved = true
		model.touch()


func _arrow_rect() -> Dictionary:
	var a = model.direction_arrow
	# 18% of the area's width, 110–260 px (as the website's).
	var w := clampf(model.safe_length() * _ppm * 0.18, 110.0, 260.0)
	return {"centre": pct_to_px(Vector2(a.x, a.y)), "width": w, "height": w * 0.28, "angle": deg_to_rad(float(a.rotation))}


func _arrow_hit(px: Vector2) -> bool:
	if model.direction_arrow == null:
		return false
	var r := _arrow_rect()
	var local: Vector2 = (px - r.centre).rotated(-r.angle)
	return absf(local.x) <= r.width / 2.0 and absf(local.y) <= maxf(r.height / 2.0, 12.0)


## The grid position (its car's space and its marking) under the mouse, or -1.
func grid_at(px: Vector2) -> int:
	var m := px_to_m(px)
	for i in range(model.grid.size() - 1, -1, -1):
		var g: Dictionary = model.grid[i]
		var local := (m - Vector2(g.x, g.y)).rotated(-deg_to_rad(g.rotation))
		if absf(local.x) <= 0.25 and absf(local.y) <= 0.16:
			return i
	return -1


func set_grid_selection(ids: Array) -> void:
	set_selection([], "")
	selected_measurement = -1
	selected_grid = ids.duplicate()
	queue_redraw()
	selection_changed.emit()


func _measurement_at(px: Vector2) -> int:
	for i in range(model.measurements.size() - 1, -1, -1):
		var m: Dictionary = model.measurements[i]
		var a := m_to_px(m.start)
		var b := m_to_px(m.end)
		if px.distance_to(Geometry2D.get_closest_point_to_segment(px, a, b)) <= 7.0:
			return i
	return -1


# --- Input -------------------------------------------------------------------------------

## The designer starts a drag from the palette (the mouse button is down).
func begin_palette_drag(source: Dictionary) -> void:
	if read_only:
		return
	_palette = source
	_preview = null
	_snap = null
	set_selection([], "")


func is_busy() -> bool:
	return _palette != null or _moving != "" or _marquee != null or _arrow_drag != null or _grid_drag != null or not _arc_drag.is_empty() or not _flex_drag.is_empty()


func set_selection(ids: Array, primary_id: String) -> void:
	selected = ids.duplicate()
	primary = primary_id
	flex_point = -1
	selected_grid = []
	if not ids.is_empty():
		selected_measurement = -1
	queue_redraw()
	selection_changed.emit()


func _input(event: InputEvent) -> void:
	# A palette drag starts outside the canvas, so follow the mouse everywhere.
	if _palette == null or model == null or not (event is InputEventMouse):
		return
	var px: Vector2 = make_input_local(event).position
	if event is InputEventMouseMotion:
		_update_preview(px)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var at = px_to_pct(px)
		if at != null:
			var id := model.add_piece(_palette, at)
			set_selection([id], id) # (the website selects it too)
			edited.emit()
		_palette = null
		_preview = null
		_snap = null
		queue_redraw()
		# (Not marked handled: the palette button needs its release too.)


func _update_preview(px: Vector2) -> void:
	var at = px_to_pct(px)
	if at == null:
		_preview = null
		_snap = null
	else:
		var cand := {"type": _palette.type, "length": float(_palette.get("length", 0.0)), "x": at.x, "y": at.y, "rotation": 0.0, "instanceId": "preview"}
		var s: Vector2 = model.snap_position(cand, model.pieces)
		cand.x = s.x
		cand.y = s.y
		_preview = cand
		_snap = model.snap_target(cand, model.pieces)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if model == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(event.position, event.ctrl_pressed or event.meta_pressed or event.shift_pressed)
		else:
			_release(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			zoom(1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15, event.position)
			_motion(event.position) # (what's being drawn or dragged stays under the mouse)
		accept_event()
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		if not event.pressed:
			_pan = null
		elif event.button_index == MOUSE_BUTTON_MIDDLE or not _right_press(event.position):
			_pan = {"from": event.position, "middle": _middle}
	elif event is InputEventPanGesture: # (two fingers on a Mac's trackpad)
		zoom(pow(1.15, -event.delta.y), event.position)
	elif event is InputEventMouseMotion:
		if _pan != null:
			_middle = _pan.middle - (event.position - _pan.from) / _ppm
			queue_redraw()
		_motion(event.position)


## A right click takes a point out of a flexible barrier or tape. False if there was nothing for it to do.
func _right_press(px: Vector2) -> bool:
	if is_busy() or read_only:
		return false
	if flex_mode != "":
		undo_flex_point()
		return true
	var p = _handled_flex()
	var hit := _flex_handle(p, px) if p != null else {}
	if hit.is_empty() or hit.new:
		return false
	delete_flex_point(hit.index)
	return true


func delete_flex_point(i := flex_point) -> void:
	var p = _handled_flex()
	if p == null or i < 0:
		return
	model.delete_flex_point(p.instanceId, i)
	set_selection(selected if model.find(p.instanceId) != null else [], primary if model.find(p.instanceId) != null else "")
	edited.emit()


func _press(px: Vector2, multi: bool) -> void:
	grab_focus()
	if measure_mode or (start_line_mode and not read_only):
		var hover = piece_at(px)
		var point = _measure_point(px, hover)
		if point == null:
			return
		if _measure_start == null:
			_measure_start = point
			_measure_current = point
			_measure_snap = point if hover != null else null
		elif start_line_mode:
			if _measure_start.distance_to(point) < 0.2:
				return
			model.set_start_line(_measure_start, point)
			start_line_mode = false
			edited.emit()
		else:
			model.add_measurement(_measure_start, point)
			_measure_start = null
			_measure_current = null
			_measure_snap = null
			selected_measurement = -1
			edited.emit()
		queue_redraw()
		return
	if read_only:
		return
	if arc_mode:
		_press_arc(px)
		return
	if flex_mode != "":
		_press_flex(px)
		return
	if grid_mode:
		if px_to_pct(px) != null:
			var placed := model.place_grid(px_to_m(px), grid_count, grid_spacing)
			if not placed.is_empty():
				grid_mode = false
				set_grid_selection(placed)
				edited.emit()
		return
	var curve = _handled_arc()
	if curve != null and not multi:
		var handles := _arc_handles(curve)
		for i in [2, 0, 1]:
			if px.distance_to(m_to_px(handles[i])) <= 10.0:
				_arc_drag = {"id": curve.instanceId, "handle": i, "start": model.snapshot(), "moved": false, "smooth": false,
					"shape": float(curve.bend) / maxf(float(curve.length), 0.001)}
				return
	var flexible = _handled_flex()
	if flexible != null and not multi:
		var hit := _flex_handle(flexible, px)
		if not hit.is_empty():
			_flex_drag = {"id": flexible.instanceId, "index": hit.index, "start": model.snapshot(), "moved": false, "at": px}
			if hit.new: # (put in where it is: a click alone adds it)
				var pts := model.flex_points(flexible)
				pts.insert(hit.index, model.flex_middles(flexible)[hit.index - 1])
				_flex_drag.moved = model.place_flex(flexible, pts)
				if not _flex_drag.moved:
					_flex_drag = {}
					return
				model.touch()
			flex_point = hit.index
			queue_redraw()
			return
	var gi := grid_at(px)
	if gi >= 0:
		if multi: # Ctrl/Shift-click only selects
			var ids := selected_grid.duplicate()
			if ids.has(gi):
				ids.erase(gi)
			else:
				ids.append(gi)
			set_grid_selection(ids)
			return
		if not selected_grid.has(gi):
			set_grid_selection([gi])
		_grid_drag = {"at": px_to_m(px), "hit": gi, "start": model.snapshot(), "moved": false}
		return
	if _arrow_hit(px):
		var at = px_to_pct(px, true)
		_arrow_drag = at - Vector2(model.direction_arrow.x, model.direction_arrow.y)
		return
	var p = piece_at(px)
	if p != null:
		_start_moving(p, px, multi)
		return
	var mi := _measurement_at(px)
	if mi >= 0:
		selected_measurement = mi
		set_selection([], "")
		return
	if px_to_pct(px) == null:
		return
	_marquee = {"start": px, "current": px, "additive": multi}
	selected_measurement = -1
	if not multi:
		set_selection([], "")


func _start_moving(p: Dictionary, px: Vector2, multi: bool) -> void:
	selected_measurement = -1
	if multi: # Ctrl/Shift-click only selects
		var ids := selected.duplicate()
		if ids.has(p.instanceId):
			ids.erase(p.instanceId)
		else:
			ids.append(p.instanceId)
		set_selection(ids, p.instanceId)
		return
	if p.get("locked", false):
		set_selection([p.instanceId], p.instanceId)
		return
	var next := selected.duplicate() if selected.has(p.instanceId) else [p.instanceId]
	set_selection(next, p.instanceId)
	_moving_ids = model.pieces.filter(func(q) -> bool: return next.has(q.instanceId) and not q.get("locked", false)).map(func(q): return q.instanceId)
	_move_start = model.snapshot()
	_move_changed = false
	_moving = p.instanceId
	var at = px_to_pct(px, true)
	_move_offset = at - Vector2(p.x, p.y)


func _motion(px: Vector2) -> void:
	if _marquee != null:
		var area := Rect2(_origin, Vector2(model.safe_length(), model.safe_width()) * _ppm)
		_marquee.current = px.clamp(area.position, area.end)
		queue_redraw()
	if (measure_mode or start_line_mode) and _measure_start != null:
		var hover = piece_at(px)
		var point = _measure_point(px, hover)
		if point != null:
			_measure_current = point
			_measure_snap = point if hover != null else null
			queue_redraw()
	if arc_mode:
		_move_arc(px)
	if flex_mode != "":
		_move_flex(px)
	if not _arc_drag.is_empty():
		_drag_arc(px)
		queue_redraw()
	if not _flex_drag.is_empty():
		_drag_flex(px)
		queue_redraw()
	if grid_mode:
		_grid_at = px_to_m(px) if px_to_pct(px) != null else null
		queue_redraw()
	if _grid_drag != null:
		var m := px_to_m(px)
		if _grid_drag.moved or m.distance_to(_grid_drag.at) * _ppm >= 4.0:
			# From where the drag began, so the edges don't leave it behind.
			_grid_drag.moved = true
			for i in selected_grid:
				model.grid[i].x = _grid_drag.start.grid[i].x
				model.grid[i].y = _grid_drag.start.grid[i].y
			model.move_grid(selected_grid, m - _grid_drag.at)
			queue_redraw()
	if _arrow_drag != null and model.direction_arrow != null:
		var at = px_to_pct(px)
		if at != null:
			model.direction_arrow.x = clampf(at.x - _arrow_drag.x, 0.0, 100.0)
			model.direction_arrow.y = clampf(at.y - _arrow_drag.y, 0.0, 100.0)
			model.touch()
			edited.emit()
	if _moving != "":
		var at = px_to_pct(px)
		if at != null:
			var anchor = model.find(_moving)
			var before := Vector2(anchor.x, anchor.y)
			# (The website puts the anchor's centre under the pointer; a long flexible
			# barrier or tape is held where it was picked up.)
			model.move_group(_moving, _moving_ids, at - _move_offset if FlexPiece.has(anchor.type) else at)
			if not before.is_equal_approx(Vector2(anchor.x, anchor.y)):
				_move_changed = true
			queue_redraw()


func _release(px: Vector2) -> void:
	if _marquee != null:
		var m: Dictionary = _marquee
		_marquee = null
		if m.start.distance_to(px) >= 4.0:
			var rect := Rect2(m.start, Vector2.ZERO).expand(px)
			var ids: Array = selected.duplicate() if m.additive else []
			for p in model.pieces:
				var box := _piece_box(p)
				if p.type == "arc" or FlexPiece.has(p.type):
					box = PackedVector2Array(Array(model.path(p)).map(m_to_px))
				var bounds := Rect2(box[0], Vector2.ZERO)
				for c in box:
					bounds = bounds.expand(c)
				if bounds.intersects(rect, true) and not ids.has(p.instanceId):
					ids.append(p.instanceId)
			# Grid positions, when the box has no pieces in it.
			var spots: Array = []
			for i in model.grid.size():
				if rect.has_point(m_to_px(Vector2(model.grid[i].x, model.grid[i].y))):
					spots.append(i)
			if ids.is_empty() and not spots.is_empty():
				set_grid_selection(spots)
			else:
				set_selection(ids, ids.back() if not ids.is_empty() else "")
		elif not m.additive:
			set_selection([], "")
		queue_redraw()
	if not _arc_drag.is_empty():
		if _arc_drag.moved:
			model.record_history(_arc_drag.start)
			edited.emit()
		_arc_drag = {}
		_snap = null
		queue_redraw()
	if not _flex_drag.is_empty():
		if _flex_drag.moved:
			model.record_history(_flex_drag.start)
			edited.emit()
		_flex_drag = {}
		_snap = null
		queue_redraw()
	if _moving != "":
		if _move_changed and _move_start != null:
			model.record_history(_move_start)
			edited.emit()
		_moving = ""
		_moving_ids = []
		_move_start = null
	if _grid_drag != null:
		var drag: Dictionary = _grid_drag
		_grid_drag = null
		if drag.moved:
			model.record_history(drag.start)
			set_grid_selection(model.sort_grid(selected_grid))
			edited.emit()
		elif selected_grid.size() > 1: # a plain click on one of several
			set_grid_selection([drag.hit])
	_arrow_drag = null


func _measure_point(px: Vector2, piece):
	if px_to_pct(px) == null:
		return null
	var m := px_to_m(px)
	if piece == null:
		return m
	var path := model.path(piece)
	var best := path[0]
	for i in path.size() - 1:
		var near := DesignModel.nearest_on_segment(m, path[i], path[i + 1])
		if near.distance_to(m) < best.distance_to(m):
			best = near
	return best


# --- Drawing -----------------------------------------------------------------------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("eef1f3"))
	if model == null:
		return
	_fit()
	var L := model.safe_length()
	var W := model.safe_width()
	var area := Rect2(_origin, Vector2(L, W) * _ppm)
	var font := get_theme_default_font()
	draw_rect(Rect2(area.position + Vector2(0, 6), area.size), Color(0.09, 0.13, 0.17, 0.06))
	draw_rect(area, PAPER)
	for i in range(1, int(ceil(L))):
		var x := area.position.x + area.size.x * i / L
		draw_line(Vector2(x, area.position.y), Vector2(x, area.end.y), GRID, 1.0)
	for j in range(1, int(ceil(W))):
		var y := area.position.y + area.size.y * j / W
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), GRID, 1.0)
	draw_rect(area, BORDER, false, 2.0)
	if _palette != null:
		draw_rect(area.grow(5), Color(RED, 0.45), false, 2.0)
	_draw_frame_labels(area, font)
	if model.pieces.is_empty() and _preview == null and flex_mode == "":
		_centred(font, "+", area.get_center() + Vector2(0, -26), 32, Color("b6c0c6"))
		_centred(font, "Your track design starts here", area.get_center() + Vector2(0, 4), 16, Color("53616b"))
		_centred(font, "Drag a track piece from the left onto the grid.", area.get_center() + Vector2(0, 26), 12, Color("71808a"))
	if model.direction_arrow != null:
		_draw_arrow()
	if model.start_line != null:
		_draw_start_line(model.start_line.a, model.start_line.b, 1.0)
	var collisions: Array = model.collisions() if validation else []
	var disconnected_ids := {}
	var boundary_ids := {}
	if validation:
		for e in model.disconnected_endpoints():
			disconnected_ids[e.id] = true
		for b in model.boundary_violations():
			boundary_ids[b.id] = true
	var pulse := 0.65 + 0.35 * (0.5 + 0.5 * sin(_time * TAU / 1.4))
	for p in model.pieces: # (what's flat on the floor first)
		if DesignModel.is_under(p.type) and not selected.has(p.instanceId):
			_draw_piece(p, false, boundary_ids.has(p.instanceId), pulse, font)
	for p in model.pieces:
		if not DesignModel.is_under(p.type) and not selected.has(p.instanceId):
			_draw_piece(p, collisions.has(p.instanceId), boundary_ids.has(p.instanceId), pulse, font)
	for p in model.pieces: # selected on top
		if selected.has(p.instanceId):
			_draw_piece(p, collisions.has(p.instanceId), boundary_ids.has(p.instanceId), pulse, font)
	for p in model.pieces:
		if not DesignModel.is_marker(p.type):
			_draw_length_label(p, font)
	if validation:
		var s := 1.0 + 0.12 * sin(_time * TAU)
		for e in model.disconnected_endpoints():
			var c := m_to_px(e.point)
			draw_circle(c, 11.0 * s, Color.WHITE)
			draw_arc(c, 9.5 * s, 0, TAU, 28, RED, 3.0, true)
			_centred(font, "!", c + Vector2(0, 1), 12, RED)
	if _preview != null:
		_draw_piece_shape(_preview, DARK, 0.55, false)
		if not DesignModel.is_marker(_preview.type):
			_centred(font, DesignModel.format_length(_preview.length), pct_to_px(Vector2(_preview.x, _preview.y)) + Vector2(0, -16), 12, Color("b43d2d"), true)
	if arc_mode:
		_draw_new_arc(area, font)
	if flex_mode != "":
		_draw_new_flex(area, font)
	elif _handled_flex() != null:
		_say(model.flex_note(_handled_flex()) + (", 10 mm apart" if FloorPiece.is_dots(_handled_flex().type) else " long") + ". Drag a dot to move that point, or a small one to add another. Right-click a dot to take it out", area, font)
	if not _arc_drag.is_empty():
		var p = model.find(_arc_drag.id)
		if p != null:
			_arc_note(p, _arc_drag.smooth, font)
	if _snap != null:
		var c := m_to_px(_snap)
		var sc := 0.85 + 0.3 * (0.5 + 0.5 * sin(_time * TAU / 0.8))
		draw_arc(c, 11.0 * sc, 0, TAU, 28, ACCENT, 2.0, true)
		draw_circle(c, 3.0, ACCENT)
	for i in model.measurements.size():
		var m: Dictionary = model.measurements[i]
		_draw_measurement(m.start, m.end, m.distance, i == selected_measurement, font)
	# Marshal (M) and spectator (S) points; those off the track at its edge.
	# They're moved on the plan of the hall, in the settings.
	var names := ViewPoints.labels(model.view_points)
	for i in model.view_points.size():
		var v: Dictionary = model.view_points[i]
		var at := m_to_px(Vector2(v.x, v.y)).clamp(area.position - Vector2(14, 14), area.end + Vector2(14, 14))
		draw_circle(at, 12.0, DARK)
		draw_circle(at, 11.0, ViewPoints.COLOURS[v.kind])
		_centred(font, names[i].left(1) + names[i].get_slice(" ", 1), at, 11, DARK)
	# The finals grid, numbered as it will be with the ones about to be placed.
	var row: Array = model.grid_row(_grid_at, grid_count, grid_spacing) if grid_mode and _grid_at != null else []
	var places := TrackGeometry.grid_order(model.grid + row)
	for i in model.grid.size():
		_draw_grid_position(model.grid[i], places.find(i) + 1, selected_grid.has(i), 1.0, font)
	for i in row.size():
		_draw_grid_position(row[i], places.find(model.grid.size() + i) + 1, false, 0.6, font)
	if start_line_mode and _measure_start != null:
		if _measure_current != null and _measure_current.distance_to(_measure_start) >= 0.2:
			_draw_start_line(_measure_start, _measure_current, 0.7)
		draw_circle(m_to_px(_measure_start), 6.0, DARK)
		draw_circle(m_to_px(_measure_start), 2.5, Color.WHITE)
	if start_line_mode and _measure_snap != null:
		draw_arc(m_to_px(_measure_snap), 7.0, 0, TAU, 20, Color("2563eb"), 2.0, true)
	if measure_mode and _measure_start != null:
		if _measure_current != null and _measure_current.distance_to(_measure_start) > 0.0:
			_draw_measurement(_measure_start, _measure_current, _measure_start.distance_to(_measure_current), false, font, 0.75)
		draw_circle(m_to_px(_measure_start), 6.0, ACCENT)
		draw_circle(m_to_px(_measure_start), 2.5, Color.WHITE)
	if measure_mode and _measure_snap != null:
		draw_arc(m_to_px(_measure_snap), 7.0, 0, TAU, 20, Color("2563eb"), 2.0, true)
	if _marquee != null:
		var r := Rect2(_marquee.start, Vector2.ZERO).expand(_marquee.current)
		draw_rect(r, Color(0.15, 0.39, 0.92, 0.1))
		draw_rect(r, Color(0.15, 0.39, 0.92, 0.8), false, 1.5)
	var hint := "+ - or the mouse wheel: zoom" if _zoom == 1.0 else "Zoom %d%% · drag with the right or middle button to move" % roundi(_zoom * 100.0)
	draw_rect(Rect2(4, size.y - 25, font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12, 21), Color("eef1f3", 0.9))
	draw_string(font, Vector2(10, size.y - 9), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)


func _centred(font: Font, text: String, at: Vector2, font_size: int, color: Color, boxed := false) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var asc := font.get_ascent(font_size)
	var h := font.get_height(font_size)
	if boxed:
		draw_rect(Rect2(at - Vector2(w / 2.0 + 5.0, h / 2.0 + 2.0), Vector2(w + 10.0, h + 4.0)), Color(1, 1, 1, 0.88))
	draw_string(font, at + Vector2(-w / 2.0, asc - h / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_frame_labels(area: Rect2, font: Font) -> void:
	# ROSTRUM: a dark tag outside the chosen side.
	var text := "R O S T R U M"
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 32.0
	var tag := Vector2(tw, 30.0)
	var centre := Vector2.ZERO
	var angle := 0.0
	match model.rostrum:
		"top":
			centre = Vector2(area.get_center().x, area.position.y - 23.0)
		"bottom":
			centre = Vector2(area.get_center().x, area.end.y + 23.0)
		"left":
			centre = Vector2(area.position.x - 23.0, area.get_center().y)
			angle = -PI / 2.0
		_:
			centre = Vector2(area.end.x + 23.0, area.get_center().y)
			angle = PI / 2.0
	draw_set_transform(centre, angle)
	draw_rect(Rect2(-tag / 2.0, tag), DARK)
	_centred(font, text, Vector2.ZERO, 11, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	# Dimensions (the top one is hidden when the rostrum is top or bottom).
	var L_text := DesignModel._trim(model.safe_length(), 3) + "m"
	var W_text := DesignModel._trim(model.safe_width(), 3) + "m"
	if model.rostrum != "top" and model.rostrum != "bottom":
		_centred(font, L_text, Vector2(area.get_center().x, area.position.y - 16.0), 12, MUTED)
	var side_x := area.position.x - 18.0 if model.rostrum != "left" else area.end.x + 18.0
	draw_set_transform(Vector2(side_x, area.get_center().y), -PI / 2.0)
	_centred(font, W_text, Vector2.ZERO, 12, MUTED)
	draw_set_transform(Vector2.ZERO)


## A grid position: its painted bracket, the car's space and its place.
func _draw_grid_position(g: Dictionary, place: int, sel: bool, alpha: float, font: Font) -> void:
	var u := Vector2.from_angle(deg_to_rad(g.rotation))
	var n := Vector2(-u.y, u.x)
	var at := Vector2(g.x, g.y)
	var quad := func(x0: float, x1: float, y0: float, y1: float) -> PackedVector2Array:
		return PackedVector2Array([m_to_px(at + u * x0 + n * y0), m_to_px(at + u * x1 + n * y0), m_to_px(at + u * x1 + n * y1), m_to_px(at + u * x0 + n * y1)])
	var space: PackedVector2Array = quad.call(-0.205, 0.186, -0.15, 0.15)
	draw_colored_polygon(space, Color(ACCENT, 0.3 * alpha) if sel else Color(1, 1, 1, 0.85 * alpha))
	space.append(space[0])
	draw_polyline(space, Color(ACCENT if sel else MUTED, 0.45 * alpha), 1.0, true)
	# To scale, but never too thin to see.
	var thin := maxf(0.0, 2.5 / _ppm - 0.026)
	var col := Color(ACCENT if sel else DARK, alpha)
	for r in TrackGeometry.GRID_MARK:
		var front: bool = r[3] - r[2] > 0.1
		var wide := 0.0 if front else maxf(0.0, 2.5 / _ppm - 0.04)
		var reach := 0.0 if front else thin
		draw_colored_polygon(quad.call(r[0] - reach, r[1] + (thin if front else 0.0), r[2] - (wide if r[2] > 0.0 else 0.0), r[3] + (wide if r[2] < 0.0 else 0.0)), col)
	_centred(font, str(place), m_to_px(at), clampi(roundi(0.26 * _ppm), 8, 16), col)


## The start line as a chequered strip, the race direction across it, and
## where a heat's eight cars line up behind it (rows of three, 10 cm apart).
func _draw_start_line(a_m: Vector2, b_m: Vector2, alpha: float) -> void:
	var u := (b_m - a_m).normalized()
	var d := Vector2(-u.y, u.x)
	var mid := (a_m + b_m) / 2.0
	const CAR_W := 0.19
	for row in 3:
		var back := StartSpots.FRONT_ROW_GAP + StartSpots.CAR_LENGTH / 2.0 + row * (StartSpots.CAR_LENGTH + StartSpots.ROW_GAP)
		for across in [-1.0, 0.0, 1.0] if row < 2 else [-1.0, 0.0]:
			var spot: Vector2 = mid - d * back + u * float(across) * 0.26
			var pts := PackedVector2Array()
			for k in [[1, 1], [1, -1], [-1, -1], [-1, 1]]:
				pts.append(m_to_px(spot + d * k[0] * StartSpots.CAR_LENGTH / 2.0 + u * k[1] * CAR_W / 2.0))
			draw_colored_polygon(pts, Color(0.36, 0.42, 0.47, 0.18 * alpha))
			pts.append(pts[0])
			draw_polyline(pts, Color(0.36, 0.42, 0.47, 0.6 * alpha), 1.0, true)
	var a := m_to_px(a_m)
	var b := m_to_px(b_m)
	var length := a.distance_to(b)
	var pu := (b - a) / length
	var pd := Vector2(-pu.y, pu.x)
	var squares := maxi(2, roundi(length / 7.0))
	var step := length / squares
	for i in squares:
		for row in 2:
			var p0: Vector2 = a + pu * step * i + pd * (row - 1) * 4.0
			var quad := PackedVector2Array([p0, p0 + pu * step, p0 + pu * step + pd * 4.0, p0 + pd * 4.0])
			draw_colored_polygon(quad, Color(Color.WHITE if (i + row) % 2 == 0 else DARK, alpha))
	draw_polyline(PackedVector2Array([a - pd * 4.0, b - pd * 4.0, b + pd * 4.0, a + pd * 4.0, a - pd * 4.0]), Color(DARK, alpha), 1.0, true)
	# The race direction, ahead of the line.
	var c := (a + b) / 2.0 + pd * 10.0
	var tip := c + pd * 14.0
	draw_line(c, tip - pd * 6.0, Color(ACCENT, alpha), 3.0, true)
	draw_colored_polygon(PackedVector2Array([tip, tip - pd * 8.0 + pu * 6.0, tip - pd * 8.0 - pu * 6.0]), Color(ACCENT, alpha))


func _draw_arrow() -> void:
	var r := _arrow_rect()
	var w: float = r.width
	var h: float = r.height
	draw_set_transform(r.centre, r.angle)
	var to := func(x: float, y: float) -> Vector2: return Vector2((x / 100.0 - 0.5) * w, (y / 28.0 - 0.5) * h)
	var col := Color("111820")
	draw_line(to.call(4, 14) + Vector2(0, 2), to.call(76, 14) + Vector2(0, 2), Color(col, 0.16), h * 7.0 / 28.0)
	draw_line(to.call(4, 14), to.call(76, 14), col, h * 7.0 / 28.0, true)
	draw_circle(to.call(4, 14), h * 3.5 / 28.0, col)
	draw_colored_polygon(PackedVector2Array([to.call(72, 4), to.call(98, 14), to.call(72, 24)]), col)
	draw_set_transform(Vector2.ZERO)


func _draw_piece_shape(p: Dictionary, color: Color, alpha: float, glow: bool) -> void:
	var c := pct_to_px(Vector2(p.x, p.y))
	var a := deg_to_rad(float(p.rotation))
	var u := Vector2(cos(a), sin(a))
	if FloorPiece.is_dots(p.type):
		var at := model.dots(p)
		if glow:
			for d in at:
				draw_circle(m_to_px(d), FloorPiece.CURVE_DOT / 2.0 * _ppm + 4.0, Color(ACCENT, 0.3))
		var paint := _dot_paint(p.type)
		for d in at:
			draw_circle(m_to_px(d), FloorPiece.CURVE_DOT / 2.0 * _ppm, Color(color if color == WARN else paint[1], alpha), true, -1.0, true)
			draw_circle(m_to_px(d), maxf(1.0, FloorPiece.CURVE_DOT / 2.0 * _ppm - 1.2), Color(paint[0], alpha), true, -1.0, true)
		return
	if DesignModel.is_marker(p.type):
		var rad := DesignModel.marker_radius(p) * _ppm
		var paint := _dot_paint(p.type)
		var fill: Color = paint[0]
		var edge: Color = paint[1]
		if glow:
			draw_circle(c, rad + 4.0, Color(ACCENT, 0.3))
		draw_circle(c, rad, Color(fill, alpha))
		draw_arc(c, rad - 1.0, 0, TAU, 32, Color(edge, alpha), 2.0, true)
		return
	if FlexPiece.has(p.type):
		_draw_flex(p.type, PackedVector2Array(Array(model.path(p)).map(m_to_px)), color, alpha, glow)
		return
	if p.type == "arc":
		var pts := PackedVector2Array(Array(model.path(p)).map(m_to_px))
		if glow:
			draw_polyline(pts, Color(ACCENT, 0.25), 10.0, true)
		draw_set_transform(Vector2(0, 1))
		draw_polyline(pts, Color(0, 0, 0, 0.18 * alpha), 4.0, true)
		draw_set_transform(Vector2.ZERO)
		draw_polyline(pts, Color(color, alpha), 4.0, true)
		return
	var half := _piece_length_px(p) / 2.0
	var s := c - u * half
	var e := c + u * half
	if FloorPiece.is_low(p.type): # (its real width, white with a thin edge)
		var wide := maxf(FloorPiece.LOW_WIDE * _ppm, 4.0)
		if glow:
			draw_line(s, e, Color(ACCENT, 0.3), wide + 8.0, true)
		draw_line(s, e, Color(color if color != DARK else MUTED, alpha), wide + 2.0, true)
		draw_line(s + u, e - u, Color(Color.WHITE, alpha), wide, true)
		return
	if glow:
		draw_line(s, e, Color(ACCENT, 0.25), 10.0, true)
	draw_line(s + Vector2(0, 1), e + Vector2(0, 1), Color(0, 0, 0, 0.18 * alpha), 4.0, true)
	draw_line(s, e, Color(color, alpha), 4.0, true)
	if p.type == "oval":
		# The hairpin: an upright oval sitting over the far end.
		var oc := e + u * 0.0
		draw_set_transform(oc, a)
		var pts := PackedVector2Array()
		for i in 33:
			var t := TAU * i / 32.0
			pts.append(Vector2(cos(t) * 7.5, sin(t) * 11.5))
		draw_colored_polygon(pts, Color(PAPER, alpha))
		draw_polyline(pts, Color(color, alpha), 2.0, true)
		draw_set_transform(Vector2.ZERO)


## A round piece's colour, and its edge's.
static func _dot_paint(type: String) -> Array:
	match type:
		"yellow-marker":
			return [YELLOW, YELLOW_EDGE]
		"red-marker":
			return [RED, RED_EDGE]
	return [GREEN_DOT, GREEN_DOT_EDGE] if FloorPiece.colour_of(type) == "green" else [ORANGE_DOT, ORANGE_DOT_EDGE]


func _draw_piece(p: Dictionary, collision: bool, boundary: bool, pulse: float, font: Font) -> void:
	var sel := selected.has(p.instanceId)
	var color := DARK
	var alpha := 1.0
	if boundary:
		color = WARN
	if collision:
		color = ACCENT
		alpha = pulse
	if p.get("locked", false):
		alpha *= 0.78
	_draw_piece_shape(p, color, alpha, sel)
	var c := pct_to_px(Vector2(p.x, p.y))
	if p.type == "arc":
		c = m_to_px(model.apex(p))
		if sel:
			var handles := _arc_handles(p)
			if _handled_arc() == p: # how far its apex stands off the line
				draw_dashed_line(m_to_px(handles[0]), m_to_px(handles[1]), Color(ACCENT, 0.5), 1.0, 5.0)
			for i in 3 if _handled_arc() == p else 2:
				draw_circle(m_to_px(handles[i]), 7.5, Color.WHITE)
				draw_circle(m_to_px(handles[i]), 5.5, Color("2563eb") if i == 2 else ACCENT)
	elif FlexPiece.has(p.type):
		c = m_to_px(model.path(p)[model.path(p).size() / 2])
		if sel:
			var pts := model.flex_points(p)
			var dot := _dot_size(pts)
			if _handled_flex() == p:
				var middles := model.flex_middles(p)
				for i in middles.size():
					if _roomy(pts, i):
						draw_circle(m_to_px(middles[i]), 5.0, Color("2563eb"))
						draw_circle(m_to_px(middles[i]), 3.5, Color.WHITE)
			for i in pts.size():
				draw_circle(m_to_px(pts[i]), dot, Color.WHITE)
				draw_circle(m_to_px(pts[i]), dot - 1.8, Color("2563eb") if i == flex_point else DARK)
	elif sel:
		var box := _piece_box(p)
		var a := deg_to_rad(float(p.rotation))
		var u := Vector2(cos(a), sin(a))
		var half := _piece_length_px(p) / 2.0
		for end in [c - u * (half + 1.5), c + u * (half + 1.5)]:
			draw_circle(end, 6.5, Color.WHITE)
			draw_circle(end, 4.5, ACCENT)
	if collision:
		var top := c + Vector2(0, -18)
		draw_circle(top, 11.0, ACCENT)
		_centred(font, "!", top + Vector2(0, 1), 13, Color.WHITE)
	if p.get("locked", false):
		_draw_lock(c)


func _draw_lock(c: Vector2) -> void:
	draw_rect(Rect2(c + Vector2(-6, -2), Vector2(12, 9)), Color("8a6d1d"))
	draw_arc(c + Vector2(0, -2), 4.0, PI, TAU, 10, Color("8a6d1d"), 2.0, true)
	draw_circle(c + Vector2(0, 2.5), 1.4, Color.WHITE)


## A flexible barrier, in its red and white bands, or a strip of tape. at: pixels.
func _draw_flex(type: String, at: PackedVector2Array, color: Color, alpha: float, glow: bool) -> void:
	if at.size() < 2:
		return
	if glow:
		draw_polyline(at, Color(ACCENT, 0.25), 13.0, true)
	if FlexPiece.is_tape(type):
		var orange := type == "orange-tape"
		var wide := clampf((FlexPiece.ORANGE_WIDE if orange else FlexPiece.TAPE_WIDE) * _ppm, 3.5, 8.0)
		draw_polyline(at, Color(color if color == WARN else Color("9c3a12" if orange else "a8842a"), alpha), wide + 1.6, true)
		draw_polyline(at, Color(Color("ff6a2b" if orange else "f1d98a"), alpha), wide, true)
		return
	draw_polyline(at, Color(color, alpha), 7.0, true)
	draw_polyline(at, Color(Color.WHITE, alpha), 5.0, true)
	# Every other 15 cm is red.
	var band := maxf(0.15 * _ppm, 6.0)
	var far := 0.0
	var red := PackedVector2Array([at[0]])
	for i in range(1, at.size()):
		var a := at[i - 1]
		var left := a.distance_to(at[i])
		while left > 0.0:
			var step := minf(left, band - fmod(far, band))
			if step < 1e-3:
				step = minf(left, 1e-3)
			a = a.move_toward(at[i], step)
			left -= step
			var was := int(far / band) % 2 == 0
			far += step
			if was:
				red.append(a)
			if int(far / band) % 2 == 1 and red.size() > 1:
				draw_polyline(red, Color(RED, alpha), 5.0, true)
				red = PackedVector2Array()
			elif int(far / band) % 2 == 0 and red.is_empty():
				red = PackedVector2Array([a])
	if red.size() > 1:
		draw_polyline(red, Color(RED, alpha), 5.0, true)


## What to do next, over the track.
func _say(text: String, area: Rect2, font: Font) -> void:
	_centred(font, text, Vector2(area.get_center().x, maxf(14.0, area.position.y - 32.0)), 14, Color("b43d2d"), true)


## The flexible barrier or tape being drawn, and what to do next.
func _draw_new_flex(area: Rect2, font: Font) -> void:
	var what := "tape" if FlexPiece.is_tape(flex_mode) else "curve of dots" if FloorPiece.is_dots(flex_mode) else "barrier"
	var say := "Click where the %s starts" % what
	if _flex.size() > 0:
		say = "Click each point it goes through" if _flex.size() < 2 else "Click the next point, or the last one again to finish (or press Enter). Right-click takes one back"
		var pts := _flex.duplicate()
		if _flex_at != null and _flex_at.distance_to(_flex[-1]) >= 0.03:
			pts.append(_flex_at)
		var p := {"type": flex_mode}
		if model.place_flex(p, pts):
			_draw_piece_shape(p, DARK, 0.85, false)
			_centred(font, model.flex_note(p), m_to_px(pts[-1]) + Vector2(0, -20), 12, DARK, true)
		for v in _flex:
			draw_circle(m_to_px(v), 6.0, ACCENT)
			draw_circle(m_to_px(v), 2.5, Color.WHITE)
	_say(say, area, font)


## The curve being drawn, and what to do next.
func _draw_new_arc(area: Rect2, font: Font) -> void:
	var say := "Click where the curve starts (it snaps to the end of a piece)"
	if _arc.has("b"):
		say = "Move the mouse to bend it, then click to finish"
		var p := {"id": "", "type": "arc", "instanceId": ""}
		model.place_arc(p, _arc.a, _arc.b, _arc.bend)
		draw_dashed_line(m_to_px(_arc.a), m_to_px(_arc.b), Color(ACCENT, 0.5), 1.0, 5.0)
		_draw_piece_shape(p, DARK, 0.8, true)
		_arc_note(p, _arc.smooth, font)
	elif _arc.has("a"):
		say = "Click where it ends"
		draw_line(m_to_px(_arc.a), m_to_px(_arc.at), Color(DARK, 0.6), 4.0, true)
		_centred(font, "%.2f m" % _arc.a.distance_to(_arc.at), m_to_px((_arc.a + _arc.at) / 2.0) + Vector2(0, -18), 12, DARK, true)
	for k in ["a", "b"]:
		if _arc.has(k):
			draw_circle(m_to_px(_arc[k]), 6.0, ACCENT)
			draw_circle(m_to_px(_arc[k]), 2.5, Color.WHITE)
	_centred(font, say, Vector2(area.get_center().x, maxf(14.0, area.position.y - 32.0)), 14, Color("b43d2d"), true)


## A curve's length and apex, while it's being bent.
func _arc_note(p: Dictionary, smooth: bool, font: Font) -> void:
	var text := "%s · apex %.2f m" % [DesignModel.format_length(DesignModel.piece_length(p)), absf(float(p.bend))]
	_beside_apex(p, text + (" · smooth join" if smooth else ""), 13, Color("15803d") if smooth else Color("b43d2d"), font)


## Writes something just outside a curve's apex, clear of the curve.
func _beside_apex(p: Dictionary, text: String, font_size: int, colour: Color, font: Font) -> void:
	var out := model.arc_label(p, 1.0) - model.arc_label(p, 0.0)
	var half := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x / 2.0
	_centred(font, text, m_to_px(model.apex(p)) + out * (14.0 + absf(out.x) * half + absf(out.y) * 8.0), font_size, colour, true)


func _draw_length_label(p: Dictionary, font: Font) -> void:
	if p.type == "arc":
		if _arc_drag.get("id", "") != p.instanceId:
			_beside_apex(p, DesignModel.format_length(DesignModel.piece_length(p)), 12, DARK, font)
		return
	if FlexPiece.has(p.type):
		if not FlexPiece.is_tape(p.type) and not selected.has(p.instanceId): # (it would hide the points, or the tape)
			_centred(font, model.flex_note(p), m_to_px(model.flex_label(p, 0.2 + 30.0 / _ppm if FloorPiece.is_dots(p.type) else 22.0 / _ppm)), 12, DARK, true)
		return
	var w := model.safe_length() * _ppm
	var h := model.safe_width() * _ppm
	var at := pct_to_px(Vector2(p.x, p.y))
	var rot := DesignModel.normalise_rotation(float(p.rotation))
	if rot == 0.0 or rot == 180.0:
		at.y -= 0.04 * h
	elif p.x < 50.0:
		at.x -= 0.03 * w
	else:
		at.x += 0.03 * w
	_centred(font, DesignModel.format_length(float(p.length)), at, 12, DARK, true)


func _draw_measurement(a_m: Vector2, b_m: Vector2, distance: float, sel: bool, font: Font, alpha := 1.0) -> void:
	var a := m_to_px(a_m)
	var b := m_to_px(b_m)
	if a.distance_to(b) < 1.0:
		return
	var u := (b - a).normalized()
	var n := Vector2(-u.y, u.x)
	var col := Color(ACCENT, alpha)
	if sel:
		draw_line(a, b, Color(ACCENT, 0.25), 9.0, true)
	draw_line(a, b, col, 3.0, true)
	for end in [[a, -1.0], [b, 1.0]]:
		var tip: Vector2 = end[0]
		var base: Vector2 = tip - u * end[1] * 9.0
		draw_colored_polygon(PackedVector2Array([tip, base + n * 5.0, base - n * 5.0]), col)
	var label := "%.2f m" % distance
	var mid := (a + b) / 2.0
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var box := Rect2(mid - Vector2(tw / 2.0 + 6.0, 10.0), Vector2(tw + 12.0, 20.0))
	if sel:
		draw_rect(box.grow(3.0), ACCENT)
	draw_rect(box, Color.WHITE)
	_centred(font, label, mid, 12, DARK)

## A little plan of the hall for the track settings: the walls, the track
## inside them, the rostrum and any pit tables, to scale. The tables placed
## one at a time can be picked and dragged.
extends Control

const DesignModel = preload("res://scripts/designer/design_model.gd")
const HallMargins = preload("res://scripts/hall_margins.gd")
const PitTables = preload("res://scripts/pit_tables.gd")
const HallBoards = preload("res://scripts/hall_boards.gd")
const TrackGeometry = preload("res://scripts/track_geometry.gd")

const WALL := Color("c9b48a")
const FLOOR := Color("8a6a48")
const CARPET := Color("1b1f24")
const TABLE := Color("f2f2ee")
const BOARDS := {"info": Color("ff3b24"), "tv": Color("39a9ff")}

const PICKED := Color("ff8a1f")
const CLASH := Color("ff3b24")

## The table picked has changed, or been moved by the user.
signal picked
signal moved

var model: DesignModel
var read_only := false
var selected := -1
var _grab = null # from the table's middle to the pointer, while it's dragged


func pick(i: int) -> void:
	selected = i if i < model.pit_tables.size() else -1
	queue_redraw()
	picked.emit()


## The hall, and the plan's scale (pixels a metre).
func _hall() -> Rect2:
	var m := HallMargins.effective(model.real_margins(), model.rostrum)
	return Rect2(0, 0, model.safe_length(), model.safe_width()).grow_individual(m.left.gap, m.top.gap, m.right.gap, m.bottom.gap)


func _scale_for(hall: Rect2) -> float:
	return minf((size.x - 8.0) / hall.size.x, (size.y - 8.0) / hall.size.y)


func to_metres(p: Vector2) -> Vector2:
	var hall := _hall()
	return (p - size / 2.0) / _scale_for(hall) + hall.get_center()


func to_pixels(p: Vector2) -> Vector2:
	var hall := _hall()
	return (p - hall.get_center()) * _scale_for(hall) + size / 2.0


## A placed table where it really goes, or null.
func _fitted(i: int):
	return PitTables.fit(model.pit_tables[i], model.real_margins(), model.rostrum, model.safe_length(), model.safe_width())


func _table_at(p: Vector2) -> int:
	var spare := 4.0 / _scale_for(_hall()) # (they're small)
	for i in range(model.pit_tables.size() - 1, -1, -1):
		var t = _fitted(i)
		if t != null and Rect2(Vector2(t.x, t.y) - PitTables.half(t), PitTables.half(t) * 2.0).grow(spare).has_point(p):
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if model == null or read_only:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_grab = null
		if event.pressed:
			var p := to_metres(event.position)
			pick(_table_at(p))
			if selected >= 0:
				var t = _fitted(selected)
				_grab = p - Vector2(t.x, t.y)
		accept_event()
	elif event is InputEventMouseMotion:
		var p := to_metres(event.position)
		if _grab != null and selected >= 0 and selected < model.pit_tables.size():
			model.move_pit_table(selected, p - _grab, model.pit_tables[selected].turn)
			queue_redraw()
			moved.emit()
		mouse_default_cursor_shape = Control.CURSOR_MOVE if _grab != null or _table_at(p) >= 0 else Control.CURSOR_ARROW


func _draw() -> void:
	if model == null:
		return
	var m := HallMargins.effective(model.real_margins(), model.rostrum)
	var track := Rect2(0, 0, model.safe_length(), model.safe_width())
	var hall := _hall()
	var k := _scale_for(hall)
	draw_set_transform(size / 2.0 - hall.get_center() * k, 0.0, Vector2(k, k))
	var px := 1.0 / k
	draw_rect(hall, FLOOR)
	draw_rect(track, CARPET)
	var spot := TrackGeometry.rostrum_placement(model.rostrum, track.size.x, track.size.y, model.real_margins(), model.pit_tables)
	var upright: bool = model.rostrum in ["left", "right"]
	var stand := Vector2(1.33, spot.span) if upright else Vector2(spot.span, 1.33)
	# Tables are 1.8 m along the wall; behind them is the rostrum's, so leave it clear.
	var deck := Rect2(Vector2(spot.x, spot.y) - stand / 2.0, stand)
	var steps := TrackGeometry.STEPS_RUN
	var own: Array = range(model.pit_tables.size()).map(_fitted)
	var keep := deck.grow_individual(0, steps, 0, steps) if upright else deck.grow_individual(steps, 0, steps, 0)
	for side in HallMargins.SIDES:
		if not m[side].pitTables:
			continue
		var level: bool = side in ["top", "bottom"]
		var long: float = hall.size.x if level else hall.size.y
		var count := maxi(1, int((long - 1.9) / 2.2))
		for i in count:
			var along: float = (hall.position.x if level else hall.position.y) + 1.1 + (long - 1.9) * (i + 0.5) / count
			var at := Vector2(along, hall.position.y + 0.45 if side == "top" else hall.end.y - 0.45) if level \
				else Vector2(hall.position.x + 0.45 if side == "left" else hall.end.x - 0.45, along)
			var box := Vector2(1.7, 0.75) if level else Vector2(0.75, 1.7)
			var table := Rect2(at - box / 2.0, box)
			var clear := own.all(func(t) -> bool: return t == null or not table.intersects(Rect2(Vector2(t.x, t.y) - PitTables.half(t), PitTables.half(t) * 2.0)))
			if clear and (side != model.rostrum or not table.grow(0.3).intersects(keep)):
				draw_rect(table, TABLE)
	draw_rect(keep.grow_individual(-0.25, 0, -0.25, 0) if upright else keep.grow_individual(0, -0.25, 0, -0.25), Color("a33a2c"))
	draw_rect(deck, Color("e54b38"))
	for i in own.size():
		if own[i] == null:
			continue
		var table := Rect2(Vector2(own[i].x, own[i].y) - PitTables.half(own[i]), PitTables.half(own[i]) * 2.0)
		draw_rect(table, TABLE)
		var clash := PitTables.under_rostrum(own[i], spot, steps)
		draw_rect(table, PICKED if i == selected else (CLASH if clash else Color("4b5058")), false, (2.5 if i == selected or clash else 1.0) * px)
	draw_rect(hall.grow(px * 1.5), WALL, false, 3.0 * px)
	# The race information board and the TV, a little bigger than they are.
	var walls := HallBoards.place(model.hall_boards, model.rostrum,
		{"minX": hall.position.x, "maxX": hall.end.x, "minZ": hall.position.y, "maxZ": hall.end.y}, {})
	for key in walls:
		var board: Dictionary = walls[key]
		var wide: float = HallBoards.SIZES[key].x
		var thick := 5.0 * px
		var flat: bool = board.side in ["top", "bottom"]
		var plate := Vector2(wide, thick) if flat else Vector2(thick, wide)
		draw_rect(Rect2(Vector2(board.x, board.y) - plate / 2.0, plate), BOARDS[key])

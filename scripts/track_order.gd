## The order of the track lists (Joe, 29 Dec 2026): headings as in Windows' File
## Explorer. A click on "Name" sorts A to Z, another Z to A, and the arrow says
## which (up: A to Z). Lists that come newest first have "Newest" as well.
## Each list's choice is remembered on this computer.
extends HBoxContainer

signal changed

const UiStyle = preload("res://scripts/ui_style.gd")
const PATH := "user://track_order.json"
const ORDERS := ["az", "za", "new"]

static var _saved = null # list -> its order

var _list := ""
var _first := "az" # until it's been clicked
var _name: Button
var _newest: Button


## A small arrow, as the fonts haven't one that's clear at this size.
class Arrow extends Control:
	var down := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		var y := 3.0 if down else -3.0
		draw_polyline(PackedVector2Array([c + Vector2(-6, -y), c + Vector2(0, y), c + Vector2(6, -y)]), UiStyle.ACCENT, 2.5, true)


## list: which one it's for (each has its own order). newest: it comes newest first, so offer that too.
func setup(list: String, newest := false, first := "az") -> void:
	_list = list
	_first = first
	name = "sort"
	add_theme_constant_override("separation", 4)
	_name = _heading("Name")
	_name.name = "by_name"
	_name.pressed.connect(func() -> void: pick("za" if order() == "az" else "az"))
	_newest = _heading("Newest")
	_newest.name = "by_newest"
	_newest.tooltip_text = "The newest first"
	_newest.pressed.connect(func() -> void: pick("new"))
	offer_newest(newest)


func _heading(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(96, 34)
	b.add_theme_font_size_override("font_size", 17)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(1, 1, 1, 0.04 if state == "normal" else 0.1)
		s.set_corner_radius_all(6)
		s.content_margin_left = 12
		s.content_margin_right = 30
		b.add_theme_stylebox_override(state, s)
	var arrow := Arrow.new()
	arrow.name = "arrow"
	b.add_child(arrow)
	arrow.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	arrow.offset_left = -28
	arrow.offset_right = -8
	add_child(b)
	return b


func offer_newest(on: bool) -> void:
	_newest.visible = on
	_show()


## "az", "za" or "new".
func order() -> String:
	var o := str(_all().get(_list, _first))
	if not ORDERS.has(o):
		o = _first
	return o if o != "new" or _newest.visible else "az"


func pick(to: String) -> void:
	_all()[_list] = to
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_all()))
		f.close()
	_show()
	changed.emit()


func _show() -> void:
	var o := order()
	var arrow: Arrow = _name.get_node("arrow")
	arrow.visible = o != "new"
	arrow.down = o == "za"
	arrow.queue_redraw()
	_newest.get_node("arrow").visible = o == "new"
	_newest.get_node("arrow").down = true
	_name.tooltip_text = "Sort Z to A" if o == "az" else "Sort A to Z"
	for b: Button in [_name, _newest]:
		b.add_theme_color_override("font_color", UiStyle.TEXT if (b == _newest) == (o == "new") else UiStyle.DIM)


## The items in this order, in a new array ("new" is the order they come in).
func sorted(items: Array, name_of: Callable) -> Array:
	return by_name(items, name_of, order() == "za") if order() != "new" else items.duplicate()


## By name, as people read them: capitals don't matter and 2 comes before 10. Ones with the same name stay as they were.
static func by_name(items: Array, name_of: Callable, down := false) -> Array:
	var rows: Array = []
	for i in items.size():
		rows.append([str(name_of.call(items[i])).strip_edges(), i])
	rows.sort_custom(func(a, b) -> bool:
		var c: int = a[0].naturalnocasecmp_to(b[0])
		return a[1] < b[1] if c == 0 else (c > 0 if down else c < 0))
	return rows.map(func(r) -> Variant: return items[r[1]])


static func _all() -> Dictionary:
	if _saved == null:
		var got = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_saved = got if got is Dictionary else {}
	return _saved

## A card with a picture, to choose from: a track from above (or its map), a type of car or a livery.
## It draws itself, so a list of a hundred is still light. Hover or focus lights its edge; the one
## picked has an orange edge and a tick.
extends Button

const TrackMap = preload("res://scripts/track_map.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

const ROUND := 11.0
const PILL := Color(0.063, 0.07, 0.086, 0.91)

## "track": the picture all over, the name top left, sub bottom right and by bottom left;
## "car": the picture on the right, the name and sub bottom left; "livery": the picture over the name.
var kind := "track"
var title := ""
var sub := ""
var by := ""
var picture: Texture2D
var icon_name := "" # where there's no picture
var picked := false:
	set(v):
		if picked != v:
			picked = v
			queue_redraw()
var _map: TrackMap


func _init(what := "track", smallest := Vector2(170, 106)) -> void:
	kind = what
	custom_minimum_size = smallest
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_ALL
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())


## A track without a picture: its map.
func set_map(track) -> void:
	if _map == null:
		var back := Panel.new()
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.04, 0.045, 0.06)
		s.set_corner_radius_all(int(ROUND))
		back.add_theme_stylebox_override("panel", s)
		back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.show_behind_parent = true
		add_child(back)
		_map = TrackMap.new()
		_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.add_child(_map)
	_map.get_parent().visible = track != null
	_map.set_track(track)


func _rounded(r: Rect2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var corners := [[Vector2(r.end.x - radius, r.position.y + radius), -PI / 2.0], [r.end - Vector2(radius, radius), 0.0],
		[Vector2(r.position.x + radius, r.end.y - radius), PI / 2.0], [r.position + Vector2(radius, radius), PI]]
	for c in corners:
		for i in 7:
			out.append(c[0] + Vector2.from_angle(c[1] + PI / 2.0 * i / 6.0) * radius)
	return out


## One line of text, cut short with dots if there isn't the room; returns how wide it is.
func _text(words: String, at: Vector2, room: float, size_: int, colour: Color, bold := true, middle := false, draw := true) -> float:
	var line := TextLine.new()
	line.add_string(words, UiStyle.FONT_BOLD if bold else UiStyle.FONT_SEMIBOLD, size_)
	line.width = room
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.alignment = HORIZONTAL_ALIGNMENT_CENTER if middle else HORIZONTAL_ALIGNMENT_LEFT
	if draw:
		line.draw(get_canvas_item(), at, colour)
	return minf(room, line.get_line_width())


func _pill(words: String, right: bool, bottom: bool, size_: int, colour: Color, room: float) -> void:
	if words == "":
		return
	var w := _text(words, Vector2.ZERO, room - 16.0, size_, colour, true, false, false) + 17.0
	var h := size_ + 8.0
	var at := Vector2(size.x - w if right else 0.0, size.y - h if bottom else 0.0)
	var s := StyleBoxFlat.new()
	s.bg_color = PILL
	s.corner_radius_top_left = int(ROUND) if not right and not bottom else (8 if right and bottom else 0)
	s.corner_radius_bottom_right = int(ROUND) if right and bottom else (8 if not right and not bottom else 0)
	s.corner_radius_bottom_left = int(ROUND) if not right and bottom else 0
	s.corner_radius_top_right = 8 if not right and bottom else 0
	draw_style_box(s, Rect2(at, Vector2(w, h)))
	_text(words, at + Vector2(8, 1), room - 16.0, size_, colour)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var lit := not disabled and (is_hovered() or has_focus())
	if kind == "track":
		if picture != null:
			# As much of it as fills the card.
			var ts := picture.get_size()
			var k := maxf(size.x / ts.x, size.y / ts.y)
			var part := size / (ts * k)
			var pts := _rounded(r, ROUND)
			var uv := PackedVector2Array()
			for p in pts:
				uv.append((Vector2.ONE - part) / 2.0 + p / size * part)
			draw_colored_polygon(pts, Color.WHITE if lit or picked else Color(0.88, 0.88, 0.88), uv, picture)
		_pill(title, false, false, 16, Color.WHITE, size.x - (32.0 if picked else 0.0))
		_pill(sub, true, true, 15, UiStyle.ACCENT_TEXT, size.x * 0.6)
		_pill(by, false, true, 13, Color(0.8, 0.82, 0.86), size.x * (0.5 if sub != "" else 1.0))
	else:
		var back := StyleBoxFlat.new()
		back.bg_color = Color(0.2, 0.13, 0.07) if picked else (Color(0.16, 0.175, 0.21) if lit else Color(0.125, 0.137, 0.165))
		back.set_corner_radius_all(int(ROUND))
		draw_style_box(back, r)
		var faded := Color(1, 1, 1, 0.4 if disabled else 1.0)
		var tall := size.y - (6.0 if kind == "car" else 22.0)
		if picture != null:
			var wide := minf(tall * picture.get_width() / picture.get_height(), size.x)
			tall = wide * picture.get_height() / picture.get_width()
			var at := Vector2(size.x - wide - 4.0, 3.0) if kind == "car" else Vector2((size.x - wide) / 2.0, 1.0)
			draw_texture_rect(picture, Rect2(at, Vector2(wide, tall)), false, faded)
		elif icon_name != "":
			draw_texture_rect(UiStyle.icon(icon_name), Rect2(Vector2(size.x / 2.0 - 16.0, tall / 2.0 - 16.0), Vector2(32, 32)), false, UiStyle.ACCENT_TEXT)
		if kind == "car":
			_text(title, Vector2(11, size.y - 47.0), size.x - 20.0, 20, Color(1, 1, 1, faded.a))
			_text(sub, Vector2(11, size.y - 25.0), size.x - 20.0, 15, Color(UiStyle.ACCENT_TEXT, 0.7 if disabled else 1.0), false)
		else:
			_text(title, Vector2(4, size.y - 21.0), size.x - 8.0, 15, Color.WHITE, false, true)
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.set_corner_radius_all(int(ROUND))
	edge.set_border_width_all(2 if picked or lit else 1)
	edge.border_color = UiStyle.ACCENT if picked else (Color(UiStyle.ACCENT_TEXT, 0.8) if lit else Color(1, 1, 1, 0.12))
	if picked and has_focus():
		edge.set_border_width_all(3)
	draw_style_box(edge, r)
	if picked and kind != "livery":
		var c := Vector2(size.x - 17.0, 17.0)
		draw_circle(c, 11.0, UiStyle.ACCENT, true, -1.0, true)
		draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1.5, 4), c + Vector2(5, -4)]), Color(0.1, 0.06, 0.02), 2.5, true)

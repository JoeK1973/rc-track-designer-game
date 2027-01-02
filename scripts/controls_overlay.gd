## What the driver's doing, as a steering wheel with a brake and a throttle bar: your own
## car's as you drive, the followed one's in a replay. Options → Graphics, or its key (O by default).
## Asked for by Joe, with a picture, 2 Jan 2027.
extends Control

const UiStyle = preload("res://scripts/ui_style.gd")
const WHEEL := preload("res://assets/ui/controls_wheel.svg")
const SHADER := preload("res://assets/shaders/controls_overlay.gdshader")
const BACK := Color(0.055, 0.062, 0.08, 0.7)
const TROUGH := Color(1, 1, 1, 0.12)
const FRAME := Color("c9cfd3")
const BRAKE := Color("ff2d45")
const THROTTLE := Color("05e676")
## How far the wheel's turned at full lock: a choice, to be easy to read. An RC car has no wheel to measure.
const LOCK := deg_to_rad(110.0)
const SIZE := Vector2(252, 166)
const WHEEL_BOX := Rect2(12, 23, 120, 120)
const BRAKE_BOX := Rect2(156, 12, 28, 120)
const THROTTLE_BOX := Rect2(208, 12, 28, 120)
const EDGE := 3.0 # px, the bars' frames
const FIGURES := 18 # px, the percentages under the bars
const FIGURES_WIDE := 52.0
## Drawn at this much of those sizes (Joe, 2 Jan 2027: smaller than it first was).
const DRAWN := 0.75
## Where it can be along the bottom of the monitor.
const PLACES := ["left", "middle", "right"]
## Its width in the headset (m), before the rostrum's own scale.
const VR_WIDE := 0.21

var _wheel := TextureRect.new()
var _now := PackedFloat32Array([0.0, 0.0, 0.0]) # throttle, brake, steering


func _init() -> void:
	size = SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	_wheel.texture = WHEEL
	_wheel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wheel.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_wheel.mouse_filter = MOUSE_FILTER_IGNORE
	_wheel.position = WHEEL_BOX.position
	_wheel.size = WHEEL_BOX.size
	_wheel.pivot_offset = WHEEL_BOX.size / 2.0
	add_child(_wheel)


## ctl: [throttle 0 to 1, brake 0 to 1, steering -1 (left) to 1 (right)].
func show_controls(ctl: Array) -> void:
	_wheel.rotation = clampf(ctl[2], -1.0, 1.0) * LOCK
	var now := PackedFloat32Array([clampf(ctl[0], 0.0, 1.0), clampf(ctl[1], 0.0, 1.0), clampf(ctl[2], -1.0, 1.0)])
	if now != _now:
		_now = now
		queue_redraw()


## Along the bottom of what's between left and right (window px), above bottom. at: one of PLACES.
func place(at: String, left: float, right: float, bottom: float, k: float) -> void:
	scale = Vector2(k, k) * DRAWN
	var gap := 14.0 * k
	var wide := SIZE.x * scale.x
	var x := right - wide - gap
	if at == "left":
		x = left + gap
	elif at == "middle":
		x = (left + right - wide) / 2.0
	position = Vector2(x, bottom - SIZE.y * scale.y - gap)


static func _figure(part: float) -> String:
	return "%d%%" % roundi(part * 100.0)


func _draw() -> void:
	draw_style_box(UiStyle._box(BACK, 12), Rect2(Vector2.ZERO, SIZE))
	_bar(BRAKE_BOX, BRAKE, _now[1])
	_bar(THROTTLE_BOX, THROTTLE, _now[0])


func _bar(box: Rect2, colour: Color, part: float) -> void:
	draw_rect(box, TROUGH)
	var inside := box.grow(-EDGE)
	var high := inside.size.y * part
	draw_rect(Rect2(inside.position.x, inside.end.y - high, inside.size.x, high), colour)
	draw_rect(box.grow(-EDGE / 2.0), FRAME, false, EDGE)
	var under := Vector2(box.get_center().x - FIGURES_WIDE / 2.0, box.end.y + FIGURES + 2.0)
	draw_string(UiStyle.FONT_SEMIBOLD, under, _figure(part), HORIZONTAL_ALIGNMENT_CENTER, FIGURES_WIDE, FIGURES, UiStyle.TEXT)


## The same for the headset: one flat square, drawn by its shader, so it costs next to nothing.
static func in_headset() -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(VR_WIDE, VR_WIDE * SIZE.y / SIZE.x)
	var look := ShaderMaterial.new()
	look.shader = SHADER
	look.render_priority = 1
	for part: Array in [["wheel_box", WHEEL_BOX], ["brake_box", BRAKE_BOX], ["throttle_box", THROTTLE_BOX]]:
		var box: Rect2 = part[1]
		look.set_shader_parameter(part[0], Vector4(box.position.x, box.position.y, box.size.x, box.size.y))
	look.set_shader_parameter("size", SIZE)
	look.set_shader_parameter("edge", EDGE)
	look.set_shader_parameter("wheel", WHEEL)
	for part: Array in [["back", BACK], ["frame", FRAME], ["brake_colour", BRAKE], ["throttle_colour", THROTTLE]]:
		look.set_shader_parameter(part[0], part[1])
	quad.material = look
	var out := MeshInstance3D.new()
	out.mesh = quad
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.visible = false
	var metre := VR_WIDE / SIZE.x # a px of the drawing
	for box: Rect2 in [THROTTLE_BOX, BRAKE_BOX]:
		var figure := Label3D.new()
		figure.font = UiStyle.FONT_SEMIBOLD
		figure.font_size = FIGURES * 3
		figure.pixel_size = metre / 3.0
		figure.outline_size = 0
		figure.modulate = UiStyle.TEXT
		figure.no_depth_test = true
		figure.render_priority = 2
		figure.text = _figure(0.0)
		figure.position = Vector3(box.get_center().x - SIZE.x / 2.0, SIZE.y / 2.0 - box.end.y - 4.0 - FIGURES / 2.0, 0.0) * metre
		out.add_child(figure)
	return out


static func show_in_headset(on: MeshInstance3D, ctl: Array) -> void:
	var look: ShaderMaterial = on.mesh.material
	look.set_shader_parameter("controls", Vector3(clampf(ctl[0], 0.0, 1.0), clampf(ctl[1], 0.0, 1.0), clampf(ctl[2], -1.0, 1.0) * LOCK))
	for i in 2: # (throttle, brake)
		var figure: Label3D = on.get_child(i)
		figure.text = _figure(clampf(ctl[i], 0.0, 1.0))

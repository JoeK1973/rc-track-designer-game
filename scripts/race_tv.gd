## The TV on the hall's wall: the race clock, the heat or final number and
## everyone's predicted result, average and best lap. The screen is drawn in
## a viewport, only when something on it changes.
extends Node3D

const HallBoards = preload("res://scripts/hall_boards.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

const PX := Vector2i(1280, 720)
const FRAME := 0.015

const SHADER := "shader_type spatial;
render_mode unshaded;
uniform sampler2D screen : source_color, filter_linear, repeat_disable;
void fragment() {
	// Far smaller on screen than it's drawn: average over each pixel.
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 5; i++)
		for (int j = 0; j < 5; j++)
			sum += texture(screen, UV + dx * (float(i) - 2.0) / 5.0 + dy * (float(j) - 2.0) / 5.0).rgb;
	ALBEDO = sum / 25.0 * 0.85;
}"


class Screen extends Control:
	const GREEN := Color("128a2e")
	const BLUE := Color("1d3fd1")
	var state := {}
	var italic := FontVariation.new()

	func _init() -> void:
		italic.base_font = UiStyle.FONT_BOLD
		italic.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)

	## Text in a column from x (or, aligned right, up to x), cut to its width.
	func _text(font: Font, at: Vector2, text: String, px: int, colour: Color, width := -1.0, right := false) -> void:
		while width > 0.0 and text.length() > 1 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			text = text.left(-1)
		if right:
			at.x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, colour)

	func _draw() -> void:
		var bold: Font = UiStyle.FONT_BOLD
		draw_rect(Rect2(Vector2.ZERO, Vector2(PX)), Color.WHITE)
		var timer = state.get("timer")
		var s := clampi(int(timer), 0, 5999) if timer != null else 0
		_text(bold, Vector2(36, 142), "%02d:%02d" % [s / 60, s % 60] if timer != null else "--:--", 150, Color.BLACK)
		var number: int = state.get("number", 0)
		if number > 0:
			_text(bold, Vector2(1244, 142), str(number), 150, Color.BLACK, -1.0, true)
		_text(bold, Vector2(500, 78), str(state.get("title", "")), 38, Color("4a4f57"), 600.0)
		_text(bold, Vector2(500, 128), str(state.get("caption", "")), 34, Color("7a808a"), 600.0)
		draw_rect(Rect2(0, 168, PX.x, 8), BLUE)
		for h in [[36, "Pos"], [122, "Car"], [214, "Name"], [600, "Predicted"]]:
			_text(italic, Vector2(h[0], 222), h[1], 38, BLUE)
		_text(italic, Vector2(1092, 222), "Average", 38, BLUE, -1.0, true)
		_text(italic, Vector2(1244, 222), "Best", 38, BLUE, -1.0, true)
		var rows: Array = state.get("rows", [])
		for i in mini(rows.size(), 10):
			var r: Dictionary = rows[i]
			var y := 272.0 + i * 47.0
			_text(bold, Vector2(84, y), str(i + 1), 40, GREEN, -1.0, true)
			_text(bold, Vector2(176, y), str(r.car), 40, GREEN, -1.0, true)
			_text(bold, Vector2(214, y), str(r.name), 40, GREEN, 370.0)
			_text(bold, Vector2(600, y), str(r.predicted), 40, GREEN)
			_text(bold, Vector2(838, y), str(r.place), 40, GREEN)
			_text(bold, Vector2(1092, y), str(r.average), 40, GREEN, -1.0, true)
			_text(bold, Vector2(1244, y), str(r.best), 40, GREEN, -1.0, true)


var _viewport: SubViewport
var _screen: Screen
var _shown := "?"


func build() -> void:
	var size: Vector2 = HallBoards.SIZES.tv
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(0.015, 0.016, 0.018)
	body.roughness = 0.35
	var case := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size.x, size.y, 0.045)
	case.mesh = box
	case.material_override = body
	add_child(case)
	_viewport = SubViewport.new()
	_viewport.size = PX
	_viewport.disable_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_viewport)
	_screen = Screen.new()
	_screen.size = Vector2(PX)
	_viewport.add_child(_screen)
	var shader := Shader.new()
	shader.code = SHADER
	var glass := ShaderMaterial.new()
	glass.shader = shader
	glass.set_shader_parameter("screen", _viewport.get_texture())
	var picture := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size - Vector2.ONE * FRAME * 2.0
	picture.mesh = quad
	picture.material_override = glass
	picture.position.z = 0.0235
	picture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(picture)


## state: {timer (seconds or null), number, title, caption, rows: race_board.gd's}
func show_state(state: Dictionary) -> void:
	var timer = state.get("timer")
	var key := str([null if timer == null else int(timer), state.get("number"), state.get("title"), state.get("caption"), state.get("rows")])
	if key == _shown or _viewport == null:
		return
	_shown = key
	_screen.state = state
	_screen.queue_redraw()
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

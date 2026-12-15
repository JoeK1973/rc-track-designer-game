## The race information board on the hall's wall (assets/models/info_board.glb):
## red LED digits for the round, time, heat, laps and the first ten cars.
## Its LEDs are one mesh whose texture coordinates point each dot at its
## digit's column and segment's row in a little texture, so lighting a number
## only changes that texture.
extends Node3D

const Assets = preload("res://scripts/assets.gd")

const LIT := Color(1.0, 0.1, 0.05)
## Segments a to g, as bits.
const DIGITS := {"0": 63, "1": 6, "2": 91, "3": 79, "4": 102, "5": 109, "6": 125, "7": 7, "8": 127, "9": 111, " ": 0}
const COLON := 31

var _image: Image
var _texture: ImageTexture
var _shown := "?"


func build() -> void:
	var model := Assets.scene("res://assets/models/info_board.glb")
	if model == null:
		return
	add_child(model)
	model.rotation.y = PI / 2.0 # its front faces -X
	model.position = Vector3(0, -0.5, 0.03)
	_image = Image.create(32, 8, false, Image.FORMAT_RGB8)
	_texture = ImageTexture.create_from_image(_image)
	var leds := StandardMaterial3D.new()
	leds.albedo_color = Color(0.13, 0.012, 0.01)
	leds.roughness = 0.35
	leds.emission_enabled = true
	leds.emission = Color.BLACK
	leds.emission_texture = _texture
	leds.emission_energy_multiplier = 3.0
	leds.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	leds.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mi: MeshInstance3D in Assets.meshes(model):
		if mi.name.contains("LEDs"):
			mi.material_override = leds
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	show_state({})


## state: {round, number, timer (seconds or null), laps, rows: [{car}]}
func show_state(state: Dictionary) -> void:
	if _image == null:
		return
	var digits := text(state)
	if digits == _shown:
		return
	_shown = digits
	_image.fill(Color.BLACK)
	for column in digits.length():
		var bits: int = DIGITS.get(digits[column], 0)
		for s in 7:
			if bits & (1 << s):
				_image.set_pixel(column, s, LIT)
	if digits[1] != " ":
		_image.set_pixel(COLON, 0, LIT)
	_texture.update(_image)


## All 29 digits: round, time, heat, laps, then the cars by position.
static func text(state: Dictionary) -> String:
	var out := _number(state.get("round", 0), 1)
	var timer = state.get("timer")
	if timer == null:
		out += "    "
	else:
		var s := clampi(int(timer), 0, 5999)
		out += "%02d%02d" % [s / 60, s % 60]
	out += _number(state.get("number", 0), 2) + _number(state.get("laps", 0), 2)
	var rows: Array = state.get("rows", [])
	for i in 10:
		out += _number(rows[i].car if i < rows.size() else 0, 2)
	return out


static func _number(n: int, width: int) -> String:
	return str(n).right(width).lpad(width) if n > 0 else " ".repeat(width)

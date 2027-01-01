## The pop-ups a new player gets over the main menu, before anything else: set
## up your transmitter (or skip it), then whether to have the tutorial. Which
## have been answered is kept in settings.json ("welcome", see main.gd), so
## neither comes back when the game's opened again or updated.
extends Control

const CarPhysics = preload("res://scripts/car_physics.gd")
const ControllerConfig = preload("res://scripts/controller_config.gd")
const OptionsPage = preload("res://scripts/options_page.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

## What's still to be asked.
const CONTROLLER := 0
const TUTORIAL := 1
const DONE := 2
const GEARS := 3 # not a new player's: setups moved to the new motors' gears

## Set up this joypad (the menu's own wizard).
signal setup_device(id: int)
## This one's been answered. tour: they'd like the tutorial.
signal answered(stage: int, tour: bool)

var stage := DONE
var gears := {} # {class: [ratio then, ratio now]}

var _box: VBoxContainer
var _devices: VBoxContainer
var _carry_on: Button
var _devices_key := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.035, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in [SIDE_LEFT, SIDE_TOP]: # the whole window, not only the menu
		dim.set_offset(side, -4000.0)
	for side in [SIDE_RIGHT, SIDE_BOTTOM]:
		dim.set_offset(side, 4000.0)
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var card := UiStyle.card(centre, 26)
	card.custom_minimum_size = Vector2(690, 0)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 16)
	card.add_child(_box)
	show_stage(stage)


func show_stage(s: int) -> void:
	stage = s
	if _box == null:
		return
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	_devices = null
	match stage:
		CONTROLLER:
			_build_controller()
		TUTORIAL:
			_build_tutorial()
		GEARS:
			_build_gears()


func _text(text: String, size := 20, color := UiStyle.TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(l)
	return l


func _button(text: String, on_press: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _buttons() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	r.alignment = BoxContainer.ALIGNMENT_END
	_box.add_child(r)
	return r


func _build_controller() -> void:
	UiStyle.header(_box, "Set up your transmitter", "device-gamepad")
	_text("Welcome! If you drive with an RC transmitter, plug its USB dongle in now and switch it on. The game needs to learn which control is which: you turn the wheel and pull the trigger when it asks, and it takes about a minute.")
	var list := UiStyle.card(_box, 6)
	_devices = VBoxContainer.new()
	_devices.add_theme_constant_override("separation", 0)
	list.add_child(_devices)
	_text("You can do this at any time, in Options, under Controls. The keyboard and ordinary gamepads work without it.", 17, UiStyle.DIM)
	_carry_on = _button("Skip", func() -> void: answered.emit(CONTROLLER, false), _buttons())
	_devices_key = "?"
	_refresh_devices()


func _build_tutorial() -> void:
	UiStyle.header(_box, "New here?", "school")
	_text("The tutorial shows you what's in the game and how to use it: driving, racing, setting up the car, going online, and making tracks and liveries.")
	_text("It's in short sections. Leave out any you don't want, and stop whenever you like. It's always there under Tutorial on the main menu.", 17, UiStyle.DIM)
	var r := _buttons()
	_button("Skip the tutorial", func() -> void: answered.emit(TUTORIAL, false), r)
	UiStyle.primary(_button("Show me round", func() -> void: answered.emit(TUTORIAL, true), r), "school")


func _build_gears() -> void:
	UiStyle.header(_box, "New motors, new gears", "settings")
	_text("The electric cars now have real motors, which need different gearing. These setups have been moved to suit:")
	var lines := PackedStringArray()
	for c: String in CarPhysics.SPEED_CLASSES:
		if gears.has(c):
			lines.append("%s: final drive ratio %s, was %s" % [CarPhysics.SPEED_CLASSES[c].label, _ratio(gears[c][1]), _ratio(gears[c][0])])
	_text("\n".join(lines), 18)
	_text("Nothing else in them has changed. Gearing you chose yourself is as you left it, unless it's lower than the car can have now. Setups you've saved by name haven't been touched, so they may need new gears when you use them: they're on the setup sheet.", 17, UiStyle.DIM)
	UiStyle.primary(_button("OK", func() -> void: answered.emit(GEARS, false), _buttons()))


static func _ratio(fdr: float) -> String:
	return String.num(fdr, 2)


func _process(_delta: float) -> void:
	if is_visible_in_tree() and _devices != null:
		_refresh_devices()


## What's plugged in, as it changes.
func _refresh_devices() -> void:
	var pads := Input.get_connected_joypads()
	var key := ""
	for id in pads:
		key += "%d:%s;" % [id, ControllerConfig.device_key(id)]
	if key == _devices_key:
		return
	_devices_key = key
	for child in _devices.get_children():
		_devices.remove_child(child)
		child.queue_free()
	if pads.is_empty():
		_devices.add_child(OptionsPage.device_row("Nothing plugged in yet", "Plug it in and it appears here straight away", "", ""))
	for id in pads:
		var known := Input.is_joy_known(id)
		var row := OptionsPage.device_row(Input.get_joy_name(id), "Standard gamepad: works without setup" if known else "Needs setting up",
			"Ready" if known else "", "g")
		var b := _button("Set up", func() -> void: setup_device.emit(id), row.get_meta("buttons"))
		if not known:
			UiStyle.primary(b)
		_devices.add_child(row)
	# A gamepad needs nothing more, so there's nothing to skip.
	_carry_on.text = "Carry on" if not pads.is_empty() and pads.all(func(id: int) -> bool: return Input.is_joy_known(id)) else "Skip"

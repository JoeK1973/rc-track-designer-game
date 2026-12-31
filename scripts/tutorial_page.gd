## The tutorial: what's in the game and how to use it, in short sections. The
## first page lists them, each with a switch, so any can be left out; Start goes
## through the rest a step at a time (a picture, a few words, and a button to
## try the real thing), and a section can be skipped from inside too. A page of
## the in-app menu, so it works on the desktop and on the VR panel.
##
## The pictures (assets/tutorial/<section>_<step>.jpg) are taken from the game by
## tools/make_tutorial_pictures.gd: run it again when a page's look changes.
extends VBoxContainer

const Assets = preload("res://scripts/assets.gd")
const OptionsPage = preload("res://scripts/options_page.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

## "back", "seen" (the sections seen so far), "try" (a page or a thing to open).
signal request(what: String, arg)

## {key} in the words is that action's keys, as they're set now. desktop: can
## only be tried on the monitor.
const SECTIONS := [
	{"id": "driving", "title": "Driving", "note": "The controls, the views, and getting unstuck", "icon": "steering-wheel",
		"try": ["Have a drive", "drive"], "steps": [
		["The controls", "Keyboard: {throttle} for throttle, {brake} to brake and reverse, {left} and {right} to steer.\nGamepad: right trigger for throttle, left trigger to brake, left stick to steer.\nAn RC transmitter needs setting up once: Options, then Controls."],
		["Choose your view", "{camera} changes the view. Rostrum is where a real driver stands, and {stand_left} and {stand_right} walk you along it. Chase follows the car, Onboard rides in it, and Top looks straight down (on a monitor only). There, + and - or the mouse wheel zoom any view in and out."],
		["Getting unstuck", "{marshal} calls a marshal, who puts the car back on the track near where it stopped. Cut a corner and the lap won't count, unless you call the marshal: you go back to where you left the track. {reset} takes it back to the start. In a race, both call the marshal."],
		["Help on the way", "{pause} pauses: the setup sheet, lap times, views and Restart are all there. {line} shows the racing line, coloured for where to brake, coast and use the power. {help} hides or shows the list of keys."]]},
	{"id": "single", "title": "Practice and racing", "note": "Single player: the track, the car, its setup and the session", "icon": "flag",
		"try": ["Open Single player", "single"], "steps": [
		["Pick a track", "The first of its four tabs has the real outdoor circuits, layouts made from them, and your own designs. Sign in and you also get your tracks from the website, and everyone's public ones."],
		["Pick a car", "Pick the type of car, then its class. Beginner, Novice, Club Racer and Modified are four-wheel drive touring cars. Frontie and MTC are front-wheel drive. F1 Modern and Formula Classic are rear-wheel drive, and spin if you brake too hard. The three 1:5 cars are twice the size, with petrol engines and disc brakes, for eight of the outdoor tracks. The 1:12 cars are small and light, on foam tyres. Its livery is there too. Your saved setups are on the next tab."],
		["Pick a session", "Open practice goes on as long as you like. Timed practice runs for the minutes you set, then lets you finish your lap. Race puts you on the grid with up to five computer drivers. In practice, Ghost car lets you chase your own best lap."]]},
	{"id": "setup", "title": "Setting up the car", "note": "The setup sheet, and what to change", "icon": "tool",
		"try": ["Open the setup sheet", "setup"], "steps": [
		["The setup sheet", "Each class has its own setup. Press − and + to change something: the car has it straight away, and the right-hand side says what your change does. Settings you've changed are orange."],
		["When it won't handle", "Handling Help lists what a car does wrong, with what to try for each, best first. Change one thing at a time. Save keeps a setup under its name, and Baseline puts everything back. Share lets other players use yours, and Shared setups has theirs."]]},
	{"id": "online", "title": "Racing online", "note": "Rooms with friends, and race meetings", "icon": "users",
		"try": ["Open Multiplayer", "multi"], "steps": [
		["Rooms", "Sign in, then host a room: pick a track, and a password if you only want friends in. Everyone else finds it in the list under Multiplayer and presses Join, at any time. In an indoor room they can use the website instead of the game. The race starts when everyone has pressed ready."],
		["Race meetings", "Host a race meeting for a proper club day: qualifying heats, then finals from Z to A. The game sorts out who races when. You can run several car classes, set rules for the cars, and fill empty places with computer drivers. The results are kept under Results on the main menu."]]},
	{"id": "designer", "title": "Track designer", "note": "Build your club's indoor track", "icon": "route", "desktop": true,
		"try": ["Open the designer", "designer"], "steps": [
		["Lay out the track", "Drag barriers on to the floor: they snap to each other and to the walls. Click one to pick it, then drag, turn or lengthen it. Draw curve makes a bent barrier, Draw flexible barrier a red and white one through as many points as you like, and the two tapes mark the floor. The mouse wheel, or + and -, zooms."],
		["Finish it and drive it", "Draw the start line across the track. Settings has the size of the track, the rostrum, and the hall's pit tables and boards. Then press Drive track. Save keeps it on this computer, or in your account when you're signed in."]]},
	{"id": "layouts", "title": "Outdoor layouts", "note": "Move the barriers at the real circuits, and share them", "icon": "road", "desktop": true,
		"try": ["Open the Layout editor", "layouts"], "steps": [
		["The Layout editor", "Some outdoor circuits have barriers that can be moved. Drag on the track to lay one, drag its ends to move it, and its small dot to bend it. The blue line is the way round: if it cuts through somewhere, close that gap. You can also run a layout in reverse."],
		["Public Layouts", "Turn on Share this layout and press Save, and everyone can race it. Public Layouts on the main menu has the ones other players have shared."]]},
	{"id": "liveries", "title": "Liveries", "note": "Choose your car's paint, or make your own", "icon": "brush", "desktop": true,
		"try": ["Open Liveries", "liveries"], "steps": [
		["Pick a livery", "Each car has its own list. Click one to see it, drag to turn the car, and press Use this livery to race in it. Take the body off shows the chassis underneath."],
		["Paint your own", "Get the template gives you a picture of the body laid out flat. Paint over it in any paint program and save it as a PNG or JPG in the folder: it appears in the list by itself, and updates each time you save."]]},
	{"id": "replays", "title": "Replays and lap times", "note": "Watch yourself back, and keep your times", "icon": "player-play",
		"try": ["Open Replays", "replays"], "steps": [
		["Replays", "Your last 10 sessions are there by themselves. Save one and it stays until you delete it. You can watch from the rostrum or trackside, follow any car, and slow it right down."],
		["Lap times", "Lap times, on Single player's Session tab and on the pause menu, has every lap since you started the game, with your sector times, and can save them to a file. On tracks from the website, Leaderboard has everyone's best laps."],
		["Traces", "On a monitor, press Traces while you watch one. The charts show your speed, throttle, brake, steering and more all the way round, against your best lap, and a list says which corners you gained or lost time in. Click a chart to jump there, and turn the mouse wheel to zoom."]]},
	{"id": "graphics", "title": "Graphics and VR", "note": "Smooth running, and driving in a headset", "icon": "cardboards",
		"try": ["Open Options", "options"], "steps": [
		["Look and speed", "If the game isn't smooth, turn Detail down first, in Options under Graphics. On a monitor, Upscaling helps too. The FPS counter shows how fast it's running."],
		["In a headset", "Start your headset's PC link, then press Enter VR in Options, under Graphics. Point a controller at the menu to use it. Recentre view, on the pause menu, puts you back in your place. Menus and the designer are on a flat screen; the track appears round you when you drive."]]},
]
const PICTURE := Vector2(776, 360)

var _state: Dictionary = {}
var _seen: Array = []
var _running := false
var _queue: Array = [] # indexes into SECTIONS
var _at := 0 # in the queue
var _step := 0

var _header: HBoxContainer
var _leave: Button
var _list: VBoxContainer
var _intro: Label
var _start: Button
var _switches: Array = []
var _pills: Array = []
var _view: VBoxContainer
var _progress: Label
var _dots: HBoxContainer
var _picture: TextureRect
var _title: Label
var _words: RichTextLabel
var _previous: Button
var _skip: Button
var _try: Button
var _next: Button


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_header = UiStyle.header(self, "Tutorial", "school", _leave_pressed)
	_leave = _header.get_child(_header.get_child_count() - 1)
	_build_list()
	_build_view()
	for i in SECTIONS.size():
		_switches[i].set_pressed_no_signal(true)
	_show()


func _button(text: String, on_press: Callable, parent: Control) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b


func _build_list() -> void:
	_list = VBoxContainer.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	add_child(_list)
	_intro = Label.new()
	_intro.add_theme_font_size_override("font_size", 19)
	_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(_intro)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	scroll.add_child(col)
	for i in SECTIONS.size():
		_build_row(col, i)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	_list.add_child(foot)
	_button("All", func() -> void: _switch_all(true), foot)
	_button("None", func() -> void: _switch_all(false), foot)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap)
	_start = UiStyle.primary(_button("Start", _start_chosen, foot), "player-play")


func _build_row(col: Control, i: int) -> void:
	var s: Dictionary = SECTIONS[i]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	row.add_child(UiStyle.badge(s.icon, 42))
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", -4)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var t := Label.new()
	t.text = s.title
	t.add_theme_font_override("font", UiStyle.FONT_BOLD)
	t.add_theme_font_size_override("font_size", 21)
	text.add_child(t)
	var n := Label.new()
	n.text = s.note
	n.add_theme_font_size_override("font_size", 16)
	n.add_theme_color_override("font_color", UiStyle.DIM)
	n.clip_text = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(n)
	var pill := Label.new()
	pill.text = "SEEN"
	pill.add_theme_font_override("font", UiStyle.FONT_BOLD)
	pill.add_theme_font_size_override("font_size", 15)
	pill.add_theme_color_override("font_color", Color(0.4, 0.86, 0.56))
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pill)
	_pills.append(pill)
	_button("Show me", func() -> void: _begin([i]), row).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var on := UiStyle.switch(func(_on: bool) -> void: _show())
	on.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(on)
	_switches.append(on)


func _build_view() -> void:
	_view = VBoxContainer.new()
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.add_theme_constant_override("separation", 10)
	add_child(_view)
	var top := HBoxContainer.new()
	_view.add_child(top)
	_progress = UiStyle.section("", 16)
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_progress)
	_dots = HBoxContainer.new()
	_dots.add_theme_constant_override("separation", 6)
	top.add_child(_dots)
	var round_ := StyleBoxFlat.new()
	round_.bg_color = Color.WHITE
	round_.set_corner_radius_all(12)
	var mask := Panel.new()
	mask.custom_minimum_size = PICTURE
	mask.size_flags_horizontal = Control.SIZE_SHRINK_CENTER # (all of the picture, however wide the page)
	mask.add_theme_stylebox_override("panel", round_)
	mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_view.add_child(mask)
	_picture = TextureRect.new()
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mask.add_child(_picture)
	var edge := Panel.new() # (so a picture of a page isn't taken for the page)
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.set_corner_radius_all(12)
	line.set_border_width_all(2)
	line.border_color = Color(1, 1, 1, 0.28)
	edge.add_theme_stylebox_override("panel", line)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.add_child(edge)
	_title = Label.new()
	_title.add_theme_font_override("font", UiStyle.FONT_BOLD)
	_title.add_theme_font_size_override("font_size", 27)
	_view.add_child(_title)
	_words = RichTextLabel.new()
	_words.bbcode_enabled = true
	_words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_words.add_theme_font_size_override("normal_font_size", 20)
	_words.add_theme_font_size_override("bold_font_size", 20)
	_words.add_theme_font_override("bold_font", UiStyle.FONT_BOLD)
	_view.add_child(_words)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	_view.add_child(foot)
	_previous = _button("Previous", func() -> void: _go(-1), foot)
	_skip = _button("Skip this section", _skip_section, foot)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap)
	_try = _button("", func() -> void: request.emit("try", _section()["try"][1]), foot)
	_next = UiStyle.primary(_button("Next", func() -> void: _go(1), foot))


# --- Going through it --------------------------------------------------------------

func _section() -> Dictionary:
	return SECTIONS[_queue[_at]]


func _switch_all(on: bool) -> void:
	for s: TextureButton in _switches:
		s.set_pressed_no_signal(on)
	_show()


func _chosen() -> Array:
	return range(SECTIONS.size()).filter(func(i: int) -> bool: return _switches[i].button_pressed)


func _start_chosen() -> void:
	_begin(_chosen())


func _begin(queue: Array) -> void:
	if queue.is_empty():
		return
	_queue = queue
	_at = 0
	_step = 0
	_running = true
	_show()


func _go(by: int) -> void:
	_step += by
	if _step >= _section().steps.size():
		_mark_seen()
		_next_section()
		return
	if _step < 0:
		if _at == 0:
			_step = 0
		else:
			_at -= 1
			_step = _section().steps.size() - 1
	_show()


func _skip_section() -> void:
	_next_section()


func _next_section() -> void:
	_at += 1
	_step = 0
	if _at >= _queue.size():
		_running = false
	_show()


func _mark_seen() -> void:
	var id: String = _section().id
	_switches[_queue[_at]].set_pressed_no_signal(false) # (there next time only if it's asked for)
	if not _seen.has(id):
		_seen.append(id)
		request.emit("seen", _seen.duplicate())


## In a section it's the way out of the tutorial, from the list the way back.
func _leave_pressed() -> void:
	if _running:
		_running = false
		_show()
	else:
		request.emit("back", null)


# --- What's shown ------------------------------------------------------------------

func refresh(s: Dictionary) -> void:
	var first := _state.is_empty()
	_state = s
	_seen = s.get("tutorial_seen", []).duplicate()
	if first and is_node_ready() and SECTIONS.any(func(x: Dictionary) -> bool: return not _seen.has(x.id)):
		for i in SECTIONS.size(): # what's been seen before starts switched off
			_switches[i].set_pressed_no_signal(not _seen.has(SECTIONS[i].id))
	_show()


func _show() -> void:
	if not is_node_ready():
		return
	_list.visible = not _running
	_view.visible = _running
	_leave.text = "All sections" if _running else "Back"
	UiStyle.set_title(_header, _section().title if _running else "Tutorial")
	if _running:
		_show_step()
		return
	var n := _chosen().size()
	_start.disabled = n == 0
	_start.text = "Start" if n == SECTIONS.size() or n == 0 else "Start (%d section%s)" % [n, "" if n == 1 else "s"]
	for i in SECTIONS.size():
		_pills[i].visible = _seen.has(SECTIONS[i].id)
	_intro.text = "That's everything. Look any of it up again here, whenever you like." if SECTIONS.all(func(s: Dictionary) -> bool: return _seen.has(s.id)) \
		else "What's in the game and how to use it. Switch off anything you don't want to see, then press Start."


func _show_step() -> void:
	var s := _section()
	var step: Array = s.steps[_step]
	_progress.text = ("Section %d of %d" % [_at + 1, _queue.size()] if _queue.size() > 1 else "Step %d of %d" % [_step + 1, s.steps.size()]).to_upper()
	for child in _dots.get_children():
		_dots.remove_child(child)
		child.queue_free()
	for i in s.steps.size():
		var dot := ColorRect.new()
		dot.color = UiStyle.ACCENT if i <= _step else Color(1, 1, 1, 0.16)
		dot.custom_minimum_size = Vector2(34, 5)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_dots.add_child(dot)
	_picture.texture = Assets.texture("res://assets/tutorial/%s_%d.jpg" % [s.id, _step + 1])
	_title.text = step[0]
	_words.text = words(step[1])
	var here: bool = not (s.get("desktop", false) and _state.get("in_vr", false))
	_try.text = s["try"][0] if here else "On the monitor only"
	_try.disabled = not here
	_previous.disabled = _at == 0 and _step == 0
	var last: bool = _step == s.steps.size() - 1
	_next.text = "Finish" if last and _at == _queue.size() - 1 else ("Next section" if last else "Next")
	_skip.visible = _at < _queue.size() - 1 or not last


## With the keys as they're set, in bold.
func words(text: String) -> String:
	var keys: Dictionary = _state.get("keys", {})
	for action: String in keys:
		var names: PackedStringArray = []
		for k in keys[action]:
			if int(k) != 0:
				names.append(OptionsPage.key_name(int(k)))
		if action == "pause":
			names.insert(0, "Esc")
		text = text.replace("{%s}" % action, "[b][color=#ffb34d]%s[/color][/b]" % (" or ".join(names) if not names.is_empty() else "(no key set)"))
	return text

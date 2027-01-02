## The game's menus: main menu, single player, sign-in, options, the pause
## menu while driving, session results, the setup sheet and the controller
## setup wizard (port of components/drive/ControllerSetup.tsx). Shown on the
## desktop as an overlay and in VR on a flat screen in front of the player.
extends PanelContainer

const ControllerConfig = preload("res://scripts/controller_config.gd")
const CarFeel = preload("res://scripts/car_feel.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const SetupSheet = preload("res://scripts/setup_sheet.gd")
const SinglePlayerPage = preload("res://scripts/single_player_page.gd")
const LayoutsPage = preload("res://scripts/layouts_page.gd")
const PublicLayoutsPage = preload("res://scripts/public_layouts_page.gd")
const MultiplayerPage = preload("res://scripts/multiplayer_page.gd")
const EventPage = preload("res://scripts/event_page.gd")
const ResultsPage = preload("res://scripts/results_page.gd")
const LeaderboardPage = preload("res://scripts/leaderboard_page.gd")
const OptionsPage = preload("res://scripts/options_page.gd")
const ReplaysPage = preload("res://scripts/replays_page.gd")
const SharedReplaysPage = preload("res://scripts/shared_replays_page.gd")
const ShareReplayPage = preload("res://scripts/share_replay_page.gd")
const SharedSetupsPage = preload("res://scripts/shared_setups_page.gd")
const ShareSetupPage = preload("res://scripts/share_setup_page.gd")
const ReplayCloud = preload("res://scripts/replay_cloud.gd")
const ReplayBar = preload("res://scripts/replay_bar.gd")
const TesterPage = preload("res://scripts/tester_page.gd")
const Welcome = preload("res://scripts/welcome.gd")
const TutorialPage = preload("res://scripts/tutorial_page.gd")
const LapTimesPage = preload("res://scripts/lap_times_page.gd")
const Assets = preload("res://scripts/assets.gd")
const UiStyle = preload("res://scripts/ui_style.gd")
const Version = preload("res://scripts/version.gd")

## The look (scripts/ui_style.gd): dark panels, orange accents, Rajdhani.
const ACCENT := UiStyle.ACCENT
const LINE := UiStyle.LINE
const DIM := UiStyle.DIM
static var FONT_SEMIBOLD: Font = UiStyle.FONT_SEMIBOLD
static var FONT_BOLD: Font = UiStyle.FONT_BOLD

## Asks the main scene to do something: "resume", "reset", "marshal",
## "restart", "main_menu", "start" (session dict), "prefs" (single player
## choices), "open_file", "camera" (mode), "colour", "vr_scale", "msaa", "quality", "upscaling", "foveation", "vr_runtime", "fullscreen", "resolution", "show_fps", "people", "sectors", "sectors_at" ("left" or "right"), "hud_size" ("normal" or "small"), "help", "volume", "line_toggle", "line_style" (each with the new value, or null to step to the next), "bind_key" ([action, slot, keycode or 0]), "keys_default",
## "vr", "vr_drive", "recentre", "setup" (setup dictionary, after every change
## on the setup sheet), "quit"; online rooms: "online_host" (session dict),
## "online_join" (code), "online_leave",
## "online_lobby", "online_drive"; "liveries" (open the Livery Viewer);
## "tester_changed", "tester_drive", "tester_setup", "tester_send", "tester_copy" (see tester_page.gd),
## "test_mode" (going in or out of it);
## "replay" (watch the session so far, or the one just finished), "replay_file"
## (a saved one's id), "welcome" (which of a new player's pop-ups is next),
## "tutorial_seen" (its sections), "tutorial_drive", "replay_control" ([what, arg], see replay_bar.gd).
signal action(name: String, arg)
## The controller bindings were changed and saved.
signal bindings_changed(bindings: Dictionary)
## Another page is showing.
signal page_shown

const SIZE := Vector2(820, 790)
## What it is on a monitor with room for it: the same text and buttons, with more in sight.
const ROOMY := Vector2(984, 948)
const STEPS := ["left", "right", "throttle", "brake", "reset", "camera", "test"]
const STEP_TEXT := {
	"wake": ["Wake the controller", "Switch the transmitter on, wiggle the steering a little and let it go back to centre.\n(The controller hasn't sent any readings yet.)", false],
	"left": ["Steering: full left", "Turn the steering fully LEFT, then let it go back to centre. The furthest it goes counts as full.\n(Keep your hands off the controls until you've read each step.)", false],
	"right": ["Steering: full right", "Now turn the steering fully RIGHT, then let it go back to centre.", false],
	"throttle": ["Throttle", "Pull the throttle fully, then let go.", false],
	"brake": ["Brake", "Push the trigger forward for brake fully, then let go.\nSkip if your controller has no brake.", true],
	"reset": ["Reset button (optional)", "Press and release the button you want for resetting the car.\n(Keyboard keys are set in Options → Controls.)", true],
	"camera": ["Camera button (optional)", "Press and release the button you want for changing camera.", true],
}

var bindings: Dictionary = {}
var state: Dictionary = {} # tracks, track_index, speed_class, camera_mode, cameras, in_vr

var client # FirebaseClient, set by the main scene
var _pages: Dictionary = {}
var _nav: Array = [] # pages to go back to
var _single: SinglePlayerPage
var _multi: MultiplayerPage
var _event: EventPage
var _results: ResultsPage
var _leaderboard: LeaderboardPage
var _options: OptionsPage
var _lap_times: LapTimesPage
var _replays: ReplaysPage
var replay_cloud: ReplayCloud
var shared_replays: SharedReplaysPage
var share_replay: ShareReplayPage
var shared_setups: SharedSetupsPage
var share_setup: ShareSetupPage
var _pause_sharing := [] # the pause menu's buttons for setups
var tester: TesterPage
var tester_store # Tester, set by the main scene
var _pause_tester: Button
var _replay_bar: ReplayBar # the controls in VR
var _replay_buttons: Array = []
var _pause_restart: Button
var _pause_main: Button
var _pause_room: Button
var _pause_designer: Button
var _layouts: LayoutsPage
var _public_layouts: PublicLayoutsPage
var _public_button: Button
var _setups_button: Button
var _welcome: Welcome
var _from_welcome := false # the wizard was opened by it
var _tutorial: TutorialPage
var _tutorial_button: Button
var _home_tiles: Array = []
var _home_buttons: Array = []
var _account_dot: Panel
var _panel_dark: StyleBox
var _panel_clear: StyleBox
var _account_label: Label
var _account_button: Button
var _email: LineEdit
var _password: LineEdit
var _signin_status: Label
var _signin_busy := false
var _google_button: Button
var _google_cancel: Button
var _results_title: Label
var _results_main: Label
var _results_detail: RichTextLabel
var _session_label: Label
var _camera_buttons: HBoxContainer
var _recentre_button: Button

# Wizard
var _pad := -1
var _step := ""
var _draft: Dictionary = {}
var _detector = null
var _settle_ref := PackedFloat64Array()
var _settle_time := 0.0
var _step_title: Label
var _step_body: Label
var _progress: ProgressBar
var _message: Label
var _skip_button: Button
var _raw_label: Label
var _steer_bar: ProgressBar
var _throttle_bar: ProgressBar
var _brake_bar: ProgressBar
var _test_summary: Label
var _invert: CheckBox
var _deadzone: HSlider
var _deadzone_label: Label
var _throttle_deadzone: HSlider
var _throttle_deadzone_label: Label


func _ready() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.083, 0.1, 0.95)
	style.set_corner_radius_all(16)
	style.set_border_width_all(1)
	style.border_color = LINE
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 30
	style.shadow_offset = Vector2(0, 10)
	style.set_content_margin_all(22)
	_panel_dark = style
	# The desktop main menu has no panel: it sits straight on the picture.
	var clear := StyleBoxEmpty.new()
	clear.set_content_margin_all(22)
	_panel_clear = clear
	add_theme_stylebox_override("panel", style)
	theme = _make_theme()
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(stack)
	for page_name in ["home", "signin", "pause", "session_results", "wizard", "test", "replay"]:
		var page := VBoxContainer.new()
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		page.add_theme_constant_override("separation", 12)
		page.visible = false
		stack.add_child(page)
		_pages[page_name] = page
	_build_home(_pages.home)
	_build_signin(_pages.signin)
	_build_pause(_pages.pause)
	_build_results(_pages.session_results)
	_build_wizard(_pages.wizard)
	_build_test(_pages.test)
	_build_replay(_pages.replay)
	_options = OptionsPage.new(back)
	_options.action.connect(func(n: String, arg) -> void: action.emit(n, arg))
	_options.setup_device.connect(_start_setup)
	_options.bindings_edited.connect(_save)
	_add_page(stack, "options", _options)
	var sheet := SetupSheet.new()
	sheet.changed.connect(func(s: Dictionary) -> void: action.emit("setup", s))
	sheet.done.connect(back)
	sheet.share.connect(func() -> void: _go_share_setup(sheet.cls))
	sheet.others.connect(func() -> void: _go_shared_setups(sheet.cls))
	_add_page(stack, "setup", sheet)
	_single = SinglePlayerPage.new()
	_single.request.connect(_on_single_request)
	_single.sheet = sheet
	_single.tester = tester_store
	_add_page(stack, "single", _single)
	_layouts = LayoutsPage.new()
	_layouts.request.connect(_on_layouts_request)
	_add_page(stack, "layouts", _layouts)
	_public_layouts = PublicLayoutsPage.new()
	_public_layouts.request.connect(_on_public_layouts_request)
	_add_page(stack, "public_layouts", _public_layouts)
	_multi = MultiplayerPage.new()
	_multi.request.connect(_on_multi_request)
	_add_page(stack, "multi", _multi)
	_event = EventPage.new()
	_event.request.connect(_on_event_request)
	_add_page(stack, "event", _event)
	_results = ResultsPage.new()
	_results.request.connect(_on_results_request)
	_add_page(stack, "results", _results)
	_leaderboard = LeaderboardPage.new()
	_leaderboard.request.connect(func(what: String, _arg) -> void:
		if what == "back":
			back())
	_add_page(stack, "leaderboard", _leaderboard)
	_lap_times = LapTimesPage.new()
	_lap_times.request.connect(func(_what: String, _arg) -> void: back())
	_add_page(stack, "lap_times", _lap_times)
	_replays = ReplaysPage.new()
	_replays.request.connect(_on_replays_request)
	_add_page(stack, "replays", _replays)
	replay_cloud = ReplayCloud.new()
	add_child(replay_cloud)
	shared_replays = SharedReplaysPage.new()
	shared_replays.cloud = replay_cloud
	shared_replays.request.connect(_on_shared_request)
	_add_page(stack, "shared_replays", shared_replays)
	share_replay = ShareReplayPage.new()
	share_replay.cloud = replay_cloud
	share_replay.request.connect(_on_shared_request)
	_add_page(stack, "share_replay", share_replay)
	share_setup = ShareSetupPage.new()
	shared_setups = SharedSetupsPage.new()
	for page in [share_setup, shared_setups]:
		page.cloud = replay_cloud
		page.sheet = sheet
		page.request.connect(_on_setups_request)
	_add_page(stack, "share_setup", share_setup)
	_add_page(stack, "shared_setups", shared_setups)
	tester = TesterPage.new()
	tester.tester = tester_store
	tester.request.connect(_on_tester_request)
	_add_page(stack, "tester", tester)
	_tutorial = TutorialPage.new()
	_tutorial.request.connect(_on_tutorial_request)
	_add_page(stack, "tutorial", _tutorial)
	_welcome = Welcome.new()
	_welcome.visible = false
	_welcome.setup_device.connect(func(id: int) -> void:
		_from_welcome = true
		_start_setup(id))
	_welcome.answered.connect(_on_welcome_answered)
	stack.add_child(_welcome)
	_show_page("home")


# --- A new player -----------------------------------------------------------------

## Its pop-ups, from this one on, over the main menu (see welcome.gd).
## gears: the setups whose gears have been moved, for anyone who hasn't been told.
func welcome(stage: int, gears := {}) -> void:
	_welcome.gears = gears
	_welcome.show_stage(Welcome.GEARS if stage == Welcome.DONE and not gears.is_empty() else stage)
	_show_page(current_page())


func _on_welcome_answered(stage: int, tour: bool) -> void:
	if stage == Welcome.GEARS:
		action.emit("gears_seen", null)
		welcome(Welcome.DONE)
		return
	action.emit("welcome", stage + 1)
	welcome(stage + 1)
	if tour:
		go("tutorial")


func _on_tutorial_request(what: String, arg) -> void:
	match what:
		"back":
			back()
		"seen":
			action.emit("tutorial_seen", arg)
		"try":
			match str(arg):
				"drive":
					action.emit("tutorial_drive", null)
				"single":
					_go_single()
				"setup":
					_go_setup(_single.speed_class())
				"replays":
					go_replays()
				"designer", "liveries":
					action.emit(str(arg), null)
				_:
					go(str(arg))


func _on_tester_request(what: String, arg) -> void:
	match what:
		"back":
			_follow_tester()
			back()
		"sheet":
			_go_setup(tester.tester.speed_class())
		_:
			action.emit("tester_" + what, arg)


## Test mode's page has the car its settings are for.
func _follow_tester() -> void:
	var cls: String = tester.tester.speed_class()
	var now: String = _single.speed_class()
	if CarPhysics.feel_of(now) != CarPhysics.feel_of(cls) or (tester.tester.car == "tc" and now != cls):
		_single.pick_class(cls)


## Starts Test mode's session, as its page has it, in a class. Not if that class can't go on the track picked.
func start_test(cls: String) -> bool:
	if not _single.testing:
		return false
	_follow_tester()
	if CarPhysics.feel_of(_single.speed_class()) != CarPhysics.feel_of(cls) or _single._picked == null:
		return false
	_single._start_pressed()
	return true


func _go_tester(cls: String) -> void:
	tester.tester.show_class(cls)
	tester.refresh()
	go("tester")


func _add_page(stack: Control, page_name: String, page: Control) -> void:
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.visible = false
	stack.add_child(page)
	_pages[page_name] = page


func _make_theme() -> Theme:
	return UiStyle.make_theme()


func _label(text: String, font_size := 22, color := Color(0.92, 0.92, 0.92)) -> Label:
	var title := font_size >= 28
	var l := UiStyle.wrapped(text, font_size + 4 if title else font_size, color)
	if title:
		l.add_theme_font_override("font", FONT_BOLD)
	return l


func _button(text: String, on_press: Callable, parent: Control) -> Button:
	var b := UiStyle.button(text, on_press, parent)
	if text == "Back" or text == "Main menu":
		b.icon = UiStyle.icon("arrow-left")
	return b


## Set-up and unrecognised devices mustn't press menu buttons (their button 0
## would count as "accept"). The sim polls controllers, so nothing else needs these events.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if not Input.is_joy_known(event.device) or bindings.has(ControllerConfig.device_key(event.device)):
			get_viewport().set_input_as_handled()


func _show_page(page_name: String) -> void:
	for k in _pages:
		_pages[k].visible = k == page_name
	_welcome.visible = page_name == "home" and _welcome.stage != Welcome.DONE
	# (nor can the keyboard get at the menu behind it)
	_pages.home.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if _welcome.visible else Control.FOCUS_BEHAVIOR_INHERITED
	_update_panel_style()
	if page_name == "single": # (the setup may have changed since)
		_single.refresh()
	if page_name == "layouts":
		_layouts.refresh()
	if page_name == "public_layouts":
		_public_layouts.refresh()
	if page_name == "shared_replays":
		shared_replays.refresh()
	if page_name == "share_replay":
		share_replay.refresh()
	if page_name == "shared_setups":
		shared_setups.refresh()
	if page_name == "share_setup":
		share_setup.refresh()
	if page_name == "wizard" or page_name == "test":
		# Controller buttons pressed during setup mustn't click a focused button.
		get_viewport().gui_release_focus()
	page_shown.emit()


## The main menu sits straight on the picture; every other page is a dark panel.
func _update_panel_style() -> void:
	if _panel_dark == null:
		return
	add_theme_stylebox_override("panel", _panel_clear if current_page() == "home" else _panel_dark)


func current_page() -> String:
	for k in _pages:
		if _pages[k].visible:
			return k
	return ""


## Opens a page on top of the current one (Back returns to it).
func go(page_name: String) -> void:
	if page_name == "devices": # the controller list lives in Options → Controls now
		page_name = "options"
		_options.show_tab(2)
	_nav.append(current_page())
	_show_page(page_name)


## test: Test mode, which is the same page.
func _go_single(test := false) -> void:
	action.emit("test_mode", test)
	_single.testing = test
	_single.host_mode = false
	_single.changing = false
	_single.meeting = false
	go("single")
	_single.open_at()


## The setup sheet, for a class.
func _go_setup(cls: String) -> void:
	_pages.setup.show_class(cls)
	go("setup")


func _go_share_setup(cls: String) -> void:
	share_setup.show_setup(cls, state.get("here", {}))
	go("share_setup")


## cls: only that class's, to begin with ("": every class's).
func _go_shared_setups(cls: String) -> void:
	shared_setups.show_class(cls)
	go("shared_setups")


func _on_setups_request(what: String, arg) -> void:
	match what:
		"back":
			back()
		"sign_in":
			go("signin")
		"shared":
			var cls := share_setup._cls
			back() # (Back from there goes to where Share was pressed)
			_go_shared_setups(cls)
		"used":
			back()
			if current_page() != "setup":
				_go_setup(str(arg))


func back() -> void:
	_show_page(_nav.pop_back() if not _nav.is_empty() else "home")


## Opens the menu at a page, forgetting where it was.
func open(page_name := "home") -> void:
	_nav.clear()
	_pad = -1
	_step = ""
	_show_page(page_name)


func _section(p: Control, text: String) -> void:
	p.add_child(UiStyle.section(text))


func _spacer(p: Control) -> void:
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_child(spacer)


# --- Main menu ---------------------------------------------------------------------

## Logo, picture tiles (single player, multiplayer, and on the desktop the
## track designer and the outdoor layout editor, then Test mode),
## then options, results and quit, and the account.
func _build_home(p: VBoxContainer) -> void:
	p.add_theme_constant_override("separation", 0)
	var logo := TextureRect.new()
	logo.texture = Assets.texture("res://assets/ui/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(540, 200)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_child(logo)
	_gap(p, 14)
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10) # (five of them: _fit_home)
	tiles.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(tiles)
	_tile(tiles, "Single player", "Open or timed practice", "steering-wheel", "tile_single", func() -> void: _go_single())
	_tile(tiles, "Multiplayer", "Rooms and meetings", "users", "tile_multi", func() -> void: go("multi"))
	_tile(tiles, "Track designer", "Build your club's layout", "route", "tile_designer",
		func() -> void: action.emit("designer", null))
	_tile(tiles, "Layout editor", "Change outdoor tracks", "road", "tile_layouts",
		func() -> void: go("layouts"))
	_tile(tiles, "Test mode", "Change how cars drive", "adjustments-horizontal", "tile_test", func() -> void: _go_single(true))
	_home_tiles = tiles.get_children()
	_gap(p, 20)
	# What players have shared.
	var upper := HBoxContainer.new()
	upper.add_theme_constant_override("separation", 19)
	upper.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(upper)
	_public_button = _button("PUBLIC LAYOUTS", func() -> void: go("public_layouts"), upper)
	_public_button.icon = UiStyle.icon("users")
	_public_button.tooltip_text = "Race the outdoor layouts other players have shared"
	_setups_button = _button("SHARED SETUPS", func() -> void: _go_shared_setups(""), upper)
	_setups_button.icon = UiStyle.icon("tool")
	_setups_button.tooltip_text = "Car setups other players have shared, to use or save"
	for b: Button in [_public_button, _setups_button]:
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_override("font", FONT_BOLD)
	_tutorial_button = _button("TUTORIAL", func() -> void: go("tutorial"), upper)
	_tutorial_button.icon = UiStyle.icon("school")
	_tutorial_button.custom_minimum_size = Vector2(142, 54)
	_tutorial_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_button.add_theme_font_override("font", FONT_BOLD)
	_home_buttons.append(_tutorial_button)
	_gap(p, 14)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 19)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(row)
	for item in [["Liveries", "brush", func() -> void: action.emit("liveries", null)],
			["Options", "adjustments-horizontal", func() -> void: go("options")],
			["Replays", "player-play", go_replays],
			["Results", "trophy", func() -> void: _on_multi_request("results", null)],
			["Quit", "power", func() -> void: action.emit("quit", null)]]:
		var b := _button(item[0].to_upper(), item[2], row)
		b.icon = Assets.texture("res://assets/ui/icons/%s.svg" % item[1])
		b.custom_minimum_size = Vector2(142, 54)
		_home_buttons.append(b)
		b.add_theme_font_override("font", FONT_BOLD)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spacer(p)
	var chip := PanelContainer.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.05, 0.057, 0.075, 0.82)
	cs.set_corner_radius_all(24)
	cs.set_border_width_all(1)
	cs.border_color = LINE
	cs.shadow_color = Color(0, 0, 0, 0.45)
	cs.shadow_size = 8
	cs.shadow_offset = Vector2(0, 4)
	cs.content_margin_left = 18
	cs.content_margin_right = 8
	cs.content_margin_top = 4
	cs.content_margin_bottom = 4
	chip.add_theme_stylebox_override("panel", cs)
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_child(chip)
	var acc := UiStyle.row(chip, 10)
	acc.add_theme_constant_override("separation", 10)
	_account_dot = Panel.new()
	_account_dot.custom_minimum_size = Vector2(10, 10)
	_account_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	acc.add_child(_account_dot)
	_account_label = _label("", 18, DIM)
	_account_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_account_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	acc.add_child(_account_label)
	_account_button = _button("", _account_pressed, acc)
	_account_button.flat = true
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var e := StyleBoxFlat.new()
		e.bg_color = Color(1, 1, 1, 0.06) if st != "normal" else Color(0, 0, 0, 0)
		e.set_corner_radius_all(18)
		e.content_margin_left = 10
		e.content_margin_right = 10
		e.content_margin_top = 4
		e.content_margin_bottom = 4
		_account_button.add_theme_stylebox_override(st, e)
	_account_button.add_theme_font_size_override("font_size", 20)
	_account_button.add_theme_color_override("font_color", Color(1, 0.7, 0.35))
	_account_button.add_theme_color_override("font_hover_color", Color(1, 0.8, 0.5))
	var version := _label("Version " + Version.current(), 14, DIM)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var foot := UiStyle.row(p, 10)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	version.autowrap_mode = TextServer.AUTOWRAP_OFF
	foot.add_child(version)


## The main menu has no panel round it, so it can be wider than the other pages.
func _fit_home() -> void:
	var wide := 110.0
	_pages.home.offset_left = -wide
	_pages.home.offset_right = wide
	for t: Button in _home_tiles:
		t.custom_minimum_size.x = 200
	_setups_button.visible = replay_cloud.ready_to_use()
	var across := 785 # (what the two of them have)
	for b: Button in [_public_button, _setups_button]:
		b.custom_minimum_size = Vector2((across - 19) / 2.0 if _setups_button.visible else float(across), 54)
	for b: Button in _home_buttons:
		b.custom_minimum_size.x = 181


func _on_layouts_request(what: String, arg) -> void:
	match what:
		"back":
			back()
		"edit":
			action.emit("layout", arg.merged({"from_page": true}))
		"deleted":
			_single.layouts_changed()
			_public_layouts.layouts_changed()


func _on_replays_request(what: String, arg) -> void:
	match what:
		"back":
			back()
		"shared":
			go("shared_replays")
		"share":
			share_replay.show_replay(str(arg))
			go("share_replay")
		_:
			action.emit("replay_file", arg)


func _on_shared_request(what: String, arg) -> void:
	match what:
		"back":
			back()
		"sign_in":
			go("signin")
		"shared":
			back() # (Back from there goes to Replays, not to the one that's been shared)
			go("shared_replays")
		_: # ("send", "watch" or "setup")
			action.emit("shared_" + what, arg)


func _on_public_layouts_request(what: String, arg) -> void:
	match what:
		"back":
			back()
		"sign_in":
			go("signin")
		"race": # chosen in Single player, to pick the session and the car
			_single.host_mode = false
			_single.changing = false
			_single.meeting = false
			_single.testing = false
			go("single")
			_single.show_public_layout(arg.layouts, arg.id)
		"edit":
			action.emit("layout", arg.merged({"from_page": true}))


## A layout was saved.
func layouts_changed() -> void:
	_single.layouts_changed()
	_layouts.layouts_changed()
	_public_layouts.layouts_changed()


func _gap(p: Control, height: int) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, height)
	p.add_child(g)


func _tile(parent: Control, title: String, sub: String, icon: String, art: String, on_press: Callable) -> Button:
	return UiStyle.tile(parent, title, sub, icon, art, on_press)


func _account_pressed() -> void:
	if client != null and client.is_signed_in():
		client.sign_out()
	else:
		go("signin")


func refresh_account() -> void:
	var signed_in: bool = client != null and client.is_signed_in()
	_account_label.text = ("Signed in as " + client.display_name()) if signed_in else "Not signed in to RC Track Designer"
	var dot := StyleBoxFlat.new()
	dot.bg_color = Color(0.23, 0.82, 0.42) if signed_in else Color(0.45, 0.47, 0.5)
	dot.set_corner_radius_all(5)
	if signed_in:
		dot.shadow_color = Color(0.23, 0.82, 0.42, 0.6)
		dot.shadow_size = 4
	_account_dot.add_theme_stylebox_override("panel", dot)
	_account_button.text = "Sign out" if signed_in else "Sign in…"
	_single.client = client
	_layouts.client = client
	_layouts.clear_online()
	_public_layouts.client = client
	_public_layouts.clear_online()
	replay_cloud.client = client
	shared_replays.forget()
	share_replay.refresh()
	shared_setups.forget()
	share_setup.refresh()
	_single.clear_online()
	_single.refresh()
	_multi.client = client
	_multi.refresh()
	var sheet: SetupSheet = _pages.setup
	sheet.client = client
	if signed_in:
		sheet.sync_cloud()
	else:
		sheet.signed_out()


# --- Sign in -------------------------------------------------------------------------

func _build_signin(p: VBoxContainer) -> void:
	UiStyle.header(p, "Sign in", "user")
	p.add_child(_label("Use your RC Track Designer website account to drive your own tracks and everyone's public tracks. The game keeps you signed in; your password isn't stored.", 18, Color(0.75, 0.77, 0.8)))
	var g := UiStyle.row(p, 10)
	_google_button = _button("Sign in with Google", _do_google, g)
	_google_cancel = _button("Cancel", func() -> void: client.cancel_google(), g)
	_google_cancel.visible = false
	p.add_child(_label("Opens your web browser at Google's sign-in (take the headset off for this bit in VR), then comes back here.", 16, Color(0.6, 0.62, 0.66)))
	_section(p, "Or with email and password")
	_email = LineEdit.new()
	_email.placeholder_text = "you@example.com"
	_email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	p.add_child(_email)
	_section(p, "Password")
	_password = LineEdit.new()
	_password.secret = true
	_password.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PASSWORD
	_password.text_submitted.connect(func(_t: String) -> void: _do_sign_in())
	p.add_child(_password)
	var r := UiStyle.row(p, 10)
	_button("Sign in", _do_sign_in, r)
	_button("Forgot password", _do_reset, r)
	_button("Back", back, r)
	_signin_status = _label("", 18, Color(1.0, 0.75, 0.45))
	p.add_child(_signin_status)
	_spacer(p)
	p.add_child(_label("No account yet? Register on the website (rc-track-sim.vercel.app).", 16, Color(0.6, 0.62, 0.66)))


func _do_sign_in() -> void:
	if client == null or _signin_busy:
		return
	_signin_busy = true
	_signin_status.text = "Signing in…"
	var error: String = await client.sign_in(_email.text, _password.text)
	_signin_busy = false
	_password.text = ""
	if error != "":
		_signin_status.text = error
		return
	_signin_status.text = ""
	refresh_account()
	back()


func _do_google() -> void:
	if client == null or _signin_busy:
		return
	_signin_busy = true
	_google_cancel.visible = true
	_google_button.disabled = true
	_signin_status.text = "Waiting for Google sign-in in your web browser…"
	var error: String = await client.sign_in_with_google()
	_signin_busy = false
	_google_cancel.visible = false
	_google_button.disabled = false
	if error != "":
		_signin_status.text = error
		return
	_signin_status.text = ""
	refresh_account()
	back()


func _do_reset() -> void:
	if client == null or _signin_busy:
		return
	if _email.text.strip_edges() == "":
		_signin_status.text = "Enter your email first."
		return
	_signin_busy = true
	var error: String = await client.send_password_reset(_email.text)
	_signin_busy = false
	_signin_status.text = error if error != "" else "Password reset email sent to %s." % _email.text.strip_edges()


# --- Single player -----------------------------------------------------------------

func _on_single_request(what: String, arg) -> void:
	match what:
		"back":
			back()
		"home":
			open("home")
		"sign_in":
			go("signin")
		"setup":
			_go_setup(_single.speed_class())
		"shared_setups":
			_go_shared_setups(_single.speed_class())
		"tests":
			_go_tester(_single.speed_class())
		"lap_times":
			_go_lap_times()
		"leaderboard":
			_leaderboard.client = client
			go("leaderboard")
			_leaderboard.open_for(arg, _single.speed_class())
		"host":
			action.emit("online_host", arg)
		"change_track":
			action.emit("online_change_track", arg)
		_:
			action.emit(what, arg)


func go_replays() -> void:
	_replays.can_share = replay_cloud.ready_to_use()
	go("replays")
	_replays.refresh()


## The controls for the replay that's playing (VR: there's a bar on the monitor).
func _build_replay(p: VBoxContainer) -> void:
	UiStyle.header(p, "Replay", "player-play")
	_replay_bar = ReplayBar.new(true)
	_replay_bar.request.connect(func(what: String, arg) -> void: action.emit("replay_control", [what, arg]))
	p.add_child(_replay_bar)
	_spacer(p)
	var r := UiStyle.row(p, 10)
	_button("Carry on watching", func() -> void: action.emit("resume", null), r)
	_button("Recentre view", func() -> void: action.emit("recentre", null), r)
	_button("Options…", func() -> void: go("options"), r)


func show_replay(view: Dictionary) -> void:
	_replay_bar.show_view(view)


func _go_lap_times() -> void:
	go("lap_times")
	_lap_times.refresh()


# --- Multiplayer ---------------------------------------------------------------------

func _on_event_request(what: String, _arg) -> void:
	match what:
		"back":
			back()
		"drive":
			action.emit("online_drive", null)


func _on_results_request(what: String, arg) -> void:
	match what:
		"back":
			back()
		"open":
			_event.race = null
			_event.saved = arg
			_event.refresh()
			go("event")


func _on_multi_request(what: String, arg) -> void:
	match what:
		"back":
			back()
		"sign_in":
			go("signin")
		"host", "host_meeting", "change_track":
			_single.host_mode = true
			_single.testing = false
			_single.meeting = what == "host_meeting"
			_single.changing = what == "change_track"
			go("single")
			_single.open_at()
		"event":
			_event.race = _multi.race
			_event.saved = null
			_event.refresh()
			go("event")
		"results":
			_results.client = client
			go("results")
			_results.load_events()
		_:
			action.emit("online_" + what, arg)


## The race meeting's rules for each class's cars, for the setup sheet.
func set_limits(limits: Dictionary) -> void:
	_pages.setup.limits = limits


## The room being raced in (null when not in one).
func set_online(race) -> void:
	_multi.race = race
	if _event.saved == null:
		_event.race = race
	if race != null and not race.changed.is_connected(_multi.refresh):
		race.changed.connect(_multi.refresh)
		race.changed.connect(func() -> void:
			if _event.race == race:
				_event.refresh())
	_multi.refresh()


## The password typed for the room we're about to host ("": none).
func host_password() -> String:
	return _multi.host_password()


## A race meeting was just hosted: straight to its setup (Back is the room).
func open_event() -> void:
	_event.race = _multi.race
	_event.saved = null
	_event.refresh()
	go("event")


## While hosting or joining: busy, and the error if it failed.
func set_online_busy(busy: bool, error := "") -> void:
	_multi.busy = busy
	_multi.error = error
	_multi.refresh()


# --- Options -------------------------------------------------------------------------

# --- Pause menu (while driving) ----------------------------------------------------

func _build_pause(p: VBoxContainer) -> void:
	UiStyle.header(p, "Paused", "player-pause")
	_session_label = _label("", 19, Color(0.75, 0.77, 0.8))
	p.add_child(_session_label)
	var r := UiStyle.row(p, 10)
	_button("Resume", func() -> void: action.emit("resume", null), r)
	_button("Reset car", func() -> void: action.emit("reset", null), r)
	_button("Marshal", func() -> void: action.emit("marshal", null), r)
	_recentre_button = _button("Recentre view", func() -> void: action.emit("recentre", null), r)
	_section(p, "Camera")
	_camera_buttons = UiStyle.row(p, 10)
	_section(p, "Car setup")
	r = UiStyle.row(p, 10)
	_button("Setup Sheet…", func() -> void: _go_setup(str(state.get("speed_class", "club"))), r)
	_pause_sharing = [_button("Share setup…", func() -> void: _go_share_setup(str(state.get("speed_class", "club"))), r),
		_button("Shared Setups…", func() -> void: _go_shared_setups(str(state.get("speed_class", "club"))), r)]
	_spacer(p)
	r = UiStyle.row(p, 10)
	_pause_tester = _button("Test settings…", func() -> void: _go_tester(str(state.get("speed_class", ""))), r)
	_button("Options…", func() -> void: go("options"), r)
	_button("Lap times…", _go_lap_times, r)
	_replay_buttons.append(_button("Watch replay", func() -> void: action.emit("replay", null), r))
	r = UiStyle.row(p, 10)
	_pause_room = _button("Room…", func() -> void: go("multi"), r)
	_pause_restart = _button("Restart session", func() -> void: action.emit("restart", null), r)
	_pause_designer = _button("Back to designer", func() -> void: action.emit("designer", null), r)
	_pause_main = _button("Main menu", func() -> void: action.emit("main_menu", null), r)


# --- Results -------------------------------------------------------------------------

func _build_results(p: VBoxContainer) -> void:
	_results_title = _label("", 26, Color(0.75, 0.77, 0.8))
	p.add_child(_results_title)
	_results_main = _label("", 46, Color.WHITE)
	p.add_child(_results_main)
	_results_detail = RichTextLabel.new()
	_results_detail.bbcode_enabled = true
	_results_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_results_detail.add_theme_font_size_override("normal_font_size", 20)
	_results_detail.add_theme_font_size_override("bold_font_size", 21)
	p.add_child(_results_detail)
	var r := UiStyle.row(p, 10)
	_button("Drive again", func() -> void: action.emit("restart", null), r)
	_replay_buttons.append(_button("Watch replay", func() -> void: action.emit("replay", null), r))
	_button("Lap times…", _go_lap_times, r)
	_button("Single player", func() -> void:
		action.emit("main_menu", null)
		go("single"), r)
	_button("Main menu", func() -> void: action.emit("main_menu", null), r)


## r: {track, minutes, laps, total, best, lap_times: Array, lap_valid: Array}
func show_results(r: Dictionary) -> void:
	_results_title.text = "Timed practice · %d min · %s" % [r.minutes, r.track]
	_results_main.text = "%d lap%s in %.2f" % [r.laps, "" if r.laps == 1 else "s", r.total]
	var t := ""
	if r.best != null:
		t += "[b]Best lap[/b]  %.3f\n" % r.best
	if r.laps > 0:
		t += "[b]Average[/b]  %.3f\n" % (r.total / r.laps)
	t += "\n"
	for i in r.lap_times.size():
		var lap_time: float = r.lap_times[i]
		var best: bool = r.best != null and is_equal_approx(lap_time, r.best)
		var mark := "  [color=#ffb066]best[/color]" if best else ""
		if not r.lap_valid[i]:
			mark = "  [color=#a0a4aa](cut, not counted)[/color]"
		t += "Lap %d   %.3f%s\n" % [i + 1, lap_time, mark]
	_results_detail.text = t
	open("session_results")


## r: {track, laps, skill, rows: [{name, you, finished, time, laps, best}],
## lap_times, lap_valid, best}: a race against the computer.
func show_race_results(r: Dictionary) -> void:
	var pos := 1
	for i in r.rows.size():
		if r.rows[i].you:
			pos = i + 1
	_results_title.text = "Race vs AI · %s · %s · %s" % ["%d min" % r.minutes if int(r.get("minutes", 0)) > 0 else "%d laps" % r.laps, str(r.skill).capitalize(), r.track]
	_results_main.text = "You won!" if pos == 1 else ("You finished P%d of %d" if r.rows[pos - 1].finished else "Out of time: P%d of %d") % [pos, r.rows.size()]
	var t := "[table=4][cell][b]Pos   [/b][/cell][cell][b]Driver   [/b][/cell][cell][b]Result   [/b][/cell][cell][b]Best lap[/b][/cell]"
	for i in r.rows.size():
		var row: Dictionary = r.rows[i]
		var result: String = ("%d lap%s  %.2f" % [row.laps, "" if row.laps == 1 else "s", row.time]) if row.finished else ("%d lap%s, not finished" % [row.laps, "" if row.laps == 1 else "s"])
		var best: String = "--" if row.best == null else "%.3f" % row.best
		var c := "[color=#ffb066]" if row.you else "[color=#e8e8ea]"
		t += "[cell]%s%d[/color][/cell][cell]%s%s   [/color][/cell][cell]%s%s   [/color][/cell][cell]%s%s[/color][/cell]" % [c, i + 1, c, row.name, c, result, c, best]
	t += "[/table]

"
	for i in r.lap_times.size():
		var lap_time: float = r.lap_times[i]
		var mark := "  [color=#ffb066]best[/color]" if r.best != null and is_equal_approx(lap_time, r.best) else ""
		if not r.lap_valid[i]:
			mark = "  [color=#a0a4aa](cut, not counted)[/color]"
		t += "Lap %d   %.3f%s
" % [i + 1, lap_time, mark]
	_results_detail.text = t
	open("session_results")


## Called whenever the menu opens or the main scene's state changes.
func refresh(s: Dictionary) -> void:
	state = s
	for child in _camera_buttons.get_children():
		child.queue_free()
	for mode in s.cameras:
		var b := _button(s.camera_labels[mode], func() -> void: action.emit("camera", mode), _camera_buttons)
		b.toggle_mode = true
		b.set_pressed_no_signal(mode == s.camera_mode)
	_recentre_button.visible = s.in_vr
	_session_label.text = s.get("session_text", "")
	var online: bool = s.get("online", false)
	_pause_room.visible = online
	_pause_restart.visible = not online
	for b: Button in _replay_buttons:
		b.visible = not online
		b.disabled = not s.get("can_replay", false)
	tester.setups = s.get("setups", {})
	tester.refresh()
	_pause_tester.visible = s.get("testing", false)
	_pause_main.text = "Leave room" if online else "Main menu"
	_pause_designer.visible = s.get("from_designer", false)
	_pause_designer.text = "Back to the layout" if s.get("from_layouts", false) else "Back to designer"
	_fit_home()
	_update_panel_style()
	_options.refresh(s)
	_tutorial.refresh(s)
	if s.has("setups"):
		_pages.setup.set_setups(s.setups)
	_pages.setup.can_share(replay_cloud.ready_to_use())
	for b: Button in _pause_sharing:
		b.visible = replay_cloud.ready_to_use()
	_single.can_share = replay_cloud.ready_to_use()
	_single.liveries = s.get("liveries", {})
	_single.local_tracks = s.tracks
	_single.designs = s.get("designs", [])
	_lap_times.log_ = s.lap_log
	if s.has("prefs"):
		_single.prefs = s.prefs.duplicate()
	_single.refresh()


## True while the wizard is listening to a controller (its input must not drive).
func is_capturing() -> bool:
	return _pages.wizard.visible or _pages.test.visible


func _save() -> void:
	ControllerConfig.save_bindings(bindings)
	bindings_changed.emit(bindings)


## Back from the wizard to the controller list (Options → Controls), or to a new
## player's pop-ups: the next of them once it's set up.
func _back_to_controls(saved := false) -> void:
	if _from_welcome:
		_from_welcome = false
		_show_page("home")
		if saved:
			_on_welcome_answered(Welcome.CONTROLLER, false)
		return
	_options.show_tab(2)
	_show_page("options")


# --- Wizard ------------------------------------------------------------------------

func _build_wizard(p: VBoxContainer) -> void:
	_step_title = _label("", 32, Color.WHITE)
	p.add_child(_step_title)
	_step_body = _label("", 22)
	p.add_child(_step_body)
	_progress = ProgressBar.new()
	_progress.max_value = 1.0
	_progress.show_percentage = false
	_progress.custom_minimum_size = Vector2(0, 22)
	p.add_child(_progress)
	_message = _label("", 20, Color(1, 0.75, 0.35))
	p.add_child(_message)
	p.add_child(_label("Live readings", 18, Color(0.6, 0.62, 0.66)))
	_raw_label = _label("", 16, Color(0.7, 0.72, 0.76))
	_raw_label.add_theme_font_override("font", SystemFont.new())
	p.add_child(_raw_label)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_child(spacer)
	var r := UiStyle.row(p, 10)
	_skip_button = _button("Skip", _skip, r)
	_button("Cancel", _back_to_controls, r)


func _start_setup(id: int) -> void:
	_pad = id
	var existing: Dictionary = bindings.get(ControllerConfig.device_key(id), {})
	_invert.button_pressed = bool(existing.get("invertSteer", false))
	_deadzone.value = float(existing.get("steerDeadzone", 0.03))
	_throttle_deadzone.value = float(existing.get("throttleDeadzone", ControllerConfig.THROTTLE_DEADZONE))
	_message.text = ""
	var ch := ControllerConfig.read_channels(id)
	if _has_reported(ch):
		# Every channel at rest, taken now with hands off the controls.
		_begin_step("left", {"rest": ch})
	else:
		_begin_step("wake", {})


## Some devices (the Arduino Joystick library, many dongles) only send a report
## when something moves; until then Godot reads every axis as exactly 0, which
## would be a false rest position.
static func _has_reported(ch: PackedFloat64Array) -> bool:
	for i in ControllerConfig.AXIS_COUNT:
		if ch[i] != 0.0:
			return true
	return false


func _begin_step(step: String, draft: Dictionary) -> void:
	_draft = draft
	_step = step
	_detector = null
	_progress.value = 0.0
	_progress.visible = step != "wake"
	if step == "test":
		_show_page("test")
		return
	_show_page("wizard")
	_step_title.text = STEP_TEXT[step][0]
	_step_body.text = STEP_TEXT[step][1]
	_skip_button.visible = STEP_TEXT[step][2]


func _advance(draft: Dictionary) -> void:
	_begin_step(STEPS[STEPS.find(_step) + 1], draft)


func _skip() -> void:
	var d := _draft.duplicate()
	match _step:
		"brake":
			d["brake"] = null
		"reset":
			d["resetButton"] = null
		"camera":
			d["cameraButton"] = null
	_message.text = ""
	_advance(d)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not is_capturing():
		return
	if not Input.get_connected_joypads().has(_pad):
		_message.text = "Controller disconnected."
		return
	_listen(ControllerConfig.read_channels(_pad), _delta)


## One frame of the controller's readings, on whichever step it is.
func _listen(ch: PackedFloat64Array, _delta: float) -> void:
	if _step == "test":
		_update_test(ch)
		return
	_raw_label.text = _raw_text(ch)

	if _step == "wake":
		# Wait for the first readings, then for the controls to settle at rest.
		if not _has_reported(ch):
			_settle_time = 0.0
			return
		var moved := _settle_ref.size() != ch.size()
		for i in ControllerConfig.AXIS_COUNT:
			if moved or absf(ch[i] - _settle_ref[i]) > 0.02:
				moved = true
				break
		if moved:
			_settle_ref = ch
			_settle_time = 0.0
			_message.text = "Got readings. Let go of the controls…"
			return
		_settle_time += _delta
		if _settle_time > 0.6:
			_message.text = ""
			_begin_step("left", {"rest": ch})
		return

	if _step == "reset" or _step == "camera":
		if _detector == null:
			var used := []
			for cal in [_draft.get("throttle"), _draft.get("brake")]:
				if cal != null and int(cal.channel) >= ControllerConfig.AXIS_COUNT:
					used.append(int(cal.channel) - ControllerConfig.AXIS_COUNT)
			if _step == "camera" and _draft.get("resetButton") != null:
				used.append(int(_draft.resetButton))
			_detector = ControllerConfig.ButtonDetector.new(ControllerConfig.read_buttons(_pad), used)
		var pressed = _detector.update(_pad)
		if pressed != null:
			var d := _draft.duplicate()
			d["resetButton" if _step == "reset" else "cameraButton"] = pressed
			_message.text = "Detected button %d" % pressed
			_advance(d)
		return

	if _detector == null:
		var step := _step
		var draft := _draft
		var allowed := func(channel: int, offset: float) -> bool:
			return ControllerConfig.listens(step, draft, channel, offset)
		_detector = ControllerConfig.MovementDetector.new(_draft.rest, allowed)
	var result = _detector.update(ch, _delta)
	_progress.value = _detector.progress
	if result == null:
		return
	_message.text = "Detected " + ControllerConfig.channel_label(result.channel)
	var d := _draft.duplicate()
	match _step:
		"left":
			d["left"] = result
			_advance(d)
		"right":
			var left: Dictionary = _draft.left
			if signf(result.full - result.rest) == signf(float(left.full) - float(left.rest)):
				_message.text = "That moved the same way as left. Try turning fully right."
				_detector = null
				return
			d["steer"] = {"channel": left.channel, "centre": _draft.rest[int(left.channel)], "left": left.full, "right": result.full}
			_advance(d)
		"throttle":
			d["throttle"] = result
			_advance(d)
		"brake":
			d["brake"] = result
			_advance(d)


func _raw_text(ch: PackedFloat64Array) -> String:
	var parts: PackedStringArray = []
	for i in ControllerConfig.AXIS_COUNT:
		parts.append("A%d %+.2f" % [i, ch[i]])
	var line := "   ".join(parts.slice(0, 5)) + "\n" + "   ".join(parts.slice(5))
	var held: PackedStringArray = []
	for i in ControllerConfig.BUTTON_COUNT:
		if ch[ControllerConfig.AXIS_COUNT + i] > 0.5:
			held.append(str(i))
	return line + "\nButtons held: " + (", ".join(held) if not held.is_empty() else "none")


# --- Test page ---------------------------------------------------------------------

func _bar(p: VBoxContainer, title: String, lo: float) -> ProgressBar:
	var r := UiStyle.row(p, 10)
	var l := _label(title, 22)
	l.custom_minimum_size = Vector2(130, 0)
	r.add_child(l)
	var b := ProgressBar.new()
	b.min_value = lo
	b.max_value = 1.0
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 26)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(b)
	return b


func _build_test(p: VBoxContainer) -> void:
	UiStyle.header(p, "Test it", "device-gamepad")
	p.add_child(_label("Move each control all the way: the bars should follow, and reach their ends. Steering right should fill the bar to the right.", 20))
	_steer_bar = _bar(p, "Steering", -1.0)
	_steer_bar.fill_mode = ProgressBar.FILL_BEGIN_TO_END
	_throttle_bar = _bar(p, "Throttle", 0.0)
	_brake_bar = _bar(p, "Brake", 0.0)
	_invert = CheckBox.new()
	_invert.text = "Invert steering"
	p.add_child(_invert)
	_deadzone_label = _label("", 20)
	_deadzone = _deadband(p, _deadzone_label)
	_throttle_deadzone_label = _label("", 20)
	_throttle_deadzone = _deadband(p, _throttle_deadzone_label)
	p.add_child(_label("How far each control moves before the car does anything. Raise it if the car creeps or won't run straight with your hands off.", 17, DIM))
	_test_summary = _label("", 17, Color(0.7, 0.72, 0.76))
	p.add_child(_test_summary)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_child(spacer)
	var r := UiStyle.row(p, 10)
	_button("Save", _save_draft, r)
	_button("Start again", func() -> void: _start_setup(_pad), r)
	_button("Cancel", _back_to_controls, r)


func _deadband(p: VBoxContainer, label: Label) -> HSlider:
	var r := UiStyle.row(p, 10)
	label.custom_minimum_size = Vector2(290, 0)
	r.add_child(label)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 0.2
	s.step = 0.01
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	OptionsPage.style_slider(s)
	r.add_child(s)
	return s


func _update_test(ch: PackedFloat64Array) -> void:
	ControllerConfig.widen_steer(ch, _draft.steer)
	ControllerConfig.widen_one_way(ch, _draft.throttle)
	ControllerConfig.widen_one_way(ch, _draft.get("brake"))
	var steer := ControllerConfig.steer_value(ch, _draft.steer, _deadzone.value, _invert.button_pressed)
	_steer_bar.value = steer
	_throttle_bar.value = ControllerConfig.one_way_value(ch, _draft.throttle, _throttle_deadzone.value)
	_brake_bar.value = ControllerConfig.one_way_value(ch, _draft.get("brake"), _throttle_deadzone.value)
	_deadzone_label.text = "Steering deadband %d%%" % roundi(_deadzone.value * 100)
	_throttle_deadzone_label.text = "Throttle/brake deadband %d%%" % roundi(_throttle_deadzone.value * 100)
	var brake = _draft.get("brake")
	_test_summary.text = "Steering %s · Throttle %s · Brake %s · Reset %s · Camera %s" % [
		ControllerConfig.channel_label(int(_draft.steer.channel)),
		ControllerConfig.channel_label(int(_draft.throttle.channel)),
		ControllerConfig.channel_label(int(brake.channel)) if brake != null else "none",
		_control_text(_draft.get("resetButton"), null),
		_control_text(_draft.get("cameraButton"), null)]


static func _control_text(button, key) -> String:
	if button != null:
		return "button %d" % int(button)
	if key != null:
		return "key " + OS.get_keycode_string(int(key))
	return "none"


func _save_draft() -> void:
	bindings[ControllerConfig.device_key(_pad)] = {
		"name": Input.get_joy_name(_pad),
		"steer": _draft.steer,
		"throttle": _draft.throttle,
		"brake": _draft.get("brake"),
		"resetButton": _draft.get("resetButton"),
		"cameraButton": _draft.get("cameraButton"),
		"steerDeadzone": _deadzone.value,
		"throttleDeadzone": _throttle_deadzone.value,
		"invertSteer": _invert.button_pressed,
	}
	_save()
	_back_to_controls(true)

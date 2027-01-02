## The drive sim: port of the simulation loop, input, cameras and lap timing
## in components/drive/TrackDriveSim.tsx (no online rooms, setup sheet,
## or timing board in this prototype).
extends Node3D

const TrackGeometry = preload("res://scripts/track_geometry.gd")
const ArcPiece = preload("res://scripts/arc_piece.gd")
const FlexPiece = preload("res://scripts/flex_piece.gd")
const TrackColliders = preload("res://scripts/track_colliders.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const CarFeel = preload("res://scripts/car_feel.gd")
const Tester = preload("res://scripts/tester.gd")
const TestMode = preload("res://scripts/test_mode.gd")
const XrRuntimes = preload("res://scripts/xr_runtimes.gd")
const LaneLine = preload("res://scripts/lane_line.gd")
const LapGates = preload("res://scripts/lap_gates.gd")
const Sectors = preload("res://scripts/sectors.gd")
const Fuel = preload("res://scripts/fuel.gd")
const Battery = preload("res://scripts/battery.gd")
const Pits = preload("res://scripts/pits.gd")
const PitStop = preload("res://scripts/pit_stop.gd")
const HallBuilder = preload("res://scripts/hall_builder.gd")
const HallBoards = preload("res://scripts/hall_boards.gd")
const HallKind = preload("res://scripts/hall_kind.gd")
const RostrumStand = preload("res://scripts/rostrum_stand.gd")
const CarVisual = preload("res://scripts/car_visual.gd")
const TrackLoader = preload("res://scripts/track_loader.gd")
const ControllerConfig = preload("res://scripts/controller_config.gd")
const FitWindow = preload("res://scripts/fit_window.gd")
const Menu = preload("res://scripts/menu.gd")
const CarAudio = preload("res://scripts/car_audio.gd")
const InfoBoard = preload("res://scripts/info_board.gd")
const RaceTv = preload("res://scripts/race_tv.gd")
const TimingBoard = preload("res://scripts/timing_board.gd")
const RaceVoice = preload("res://scripts/race_voice.gd")
const ViewZoom = preload("res://scripts/view_zoom.gd")
const Announcer = preload("res://scripts/online/announcer.gd")
const RaceBoard = preload("res://scripts/online/race_board.gd")
const TibshelfBoard = preload("res://scripts/tibshelf_board.gd")
const RaceLights = preload("res://scripts/race_lights.gd")
const GroundBake = preload("res://scripts/ground_bake.gd")
const FirebaseClient = preload("res://scripts/firebase_client.gd")
const RoomConnection = preload("res://scripts/online/room_connection.gd")
const OutdoorRooms = preload("res://scripts/online/outdoor_rooms.gd")
const OnlineRace = preload("res://scripts/online/online_race.gd")
const RoomDrivers = preload("res://scripts/online/room_drivers.gd")
const RaceEvent = preload("res://scripts/online/race_event.gd")
const Designer = preload("res://scripts/designer/designer.gd")
const DesignStore = preload("res://scripts/designer/design_store.gd")
const LayoutEditor = preload("res://scripts/layout_editor.gd")
const Ghost = preload("res://scripts/ghost.gd")
const Ai = preload("res://scripts/ai_driver.gd")
const OutdoorDriver = preload("res://scripts/outdoor_driver.gd")
const DriverCharacter = preload("res://scripts/driver_character.gd")
const RacingLanes = preload("res://scripts/racing_lanes.gd")
const Racecraft = preload("res://scripts/racecraft.gd")
const Traffic = preload("res://scripts/traffic.gd")
const RacingLineView = preload("res://scripts/racing_line_view.gd")
const CarpetWear = preload("res://scripts/carpet_wear.gd")
const StartSpots = preload("res://scripts/start_spots.gd")
const OutdoorTrack = preload("res://scripts/outdoor_track.gd")
const TripleScreen = preload("res://scripts/triple_screen.gd")
const LapLog = preload("res://scripts/lap_log.gd")
const RaceHud = preload("res://scripts/race_hud.gd")
const Version = preload("res://scripts/version.gd")
const Liveries = preload("res://scripts/liveries.gd")
const LiveryViewer = preload("res://scripts/livery_viewer.gd")
const ViewPoints = preload("res://scripts/view_points.gd")
const Replay = preload("res://scripts/replay.gd")
const ReplayStore = preload("res://scripts/replay_store.gd")
const ReplayBar = preload("res://scripts/replay_bar.gd")
const Telemetry = preload("res://scripts/telemetry.gd")
const BestLaps = preload("res://scripts/best_laps.gd")
const TraceView = preload("res://scripts/trace_view.gd")
const ControlsOverlay = preload("res://scripts/controls_overlay.gd")
const People = preload("res://scripts/people.gd")
const GrassTufts = preload("res://scripts/grass_tufts.gd")
const CarDust = preload("res://scripts/car_dust.gd")
const TyreMarks = preload("res://scripts/tyre_marks.gd")
const BarrierScuffs = preload("res://scripts/barrier_scuffs.gd")
const PitClutter = preload("res://scripts/pit_clutter.gd")
const GroundKind = preload("res://scripts/ground_kind.gd")
const DrawnGround = preload("res://scripts/drawn_ground.gd")
const UiStyle = preload("res://scripts/ui_style.gd")

const ICON := "res://assets/ui/icon.ico"
const PHYSICS_DT := 1.0 / 500.0
## Driver eye height above the rostrum deck: at least 40 cm over the rail.
const EYE_MIN := 1.5 # max(1.5, rail height 1.0 + 0.4)
## How far ahead of the middle of the rostrum a driver's eyes are in VR: 5 cm
## behind the front rail in the hall. An outdoor track's rostrum has its front
## 0.85 m ahead.
const VR_EYE_HALL := 0.56
const VR_EYE_OUTDOOR := 0.65
const EYE_MAX := 2.0
const DESKTOP_CAMERAS := ["rostrum", "chase", "onboard", "top"]
const VR_CAMERAS := ["rostrum", "chase", "onboard"]
const CAMERA_LABELS := {"rostrum": "Rostrum", "chase": "Chase", "onboard": "Onboard", "top": "Top"}

# Scene -----------------------------------------------------------------------
var world: Node3D
var sun: DirectionalLight3D
var env: Environment
var probe: ReflectionProbe
var desk_cam: Camera3D
var triple: TripleScreen # three views across triple monitors (Options → Graphics)
var livery_viewer: LiveryViewer # main menu → Liveries, while open
var _spanning := false # the window is borderless across separate monitors
var origin: XROrigin3D
var xr_cam: XRCamera3D
var left_ctrl: XRController3D
var right_ctrl: XRController3D
var vr_hud: Label3D
var vr_controls: MeshInstance3D # the controls overlay, in the headset
var hud: Label # the text one, on the desktop mirror in VR
var race_hud: RaceHud # the monitor's: laps, clock and positions
var fps_label: Label # the FPS counter (Options → Graphics), top right over everything
var vr_fps: Label3D # the same in the headset: fixed to the view, up and to the right
var _fps_timer := 0.0
var toast_label: Label
var help_label: Label
var car_visual: CarVisual
## On the hall's walls, if the track has them (see HallBoards).
var info_board: InfoBoard
var race_tv: RaceTv
var timing_board: TimingBoard
var boards_timer := 0.0
var board_clock := 0.0
var voice: RaceVoice
var announcer := Announcer.new()
## Online, between an event's races: this driver isn't in the next one, so
## their car is off the track.
var sidelined := false
var last_cross := -1.0 # race time (s) at our last line crossing (single player)
## Outdoor tracks: the club's scoreboard and the race lights box (else null).
var club_board: TibshelfBoard
var race_lights: RaceLights
var gantry_lights: RaceLights
var club_board_timer := 0.0
var heat_no := 0
## Car number -> [[progress, sim_time], ...] for the board's gaps.
var progress_log := {}
var audio: CarAudio
var client: FirebaseClient
var beeper: AudioStreamPlayer

var xr_interface: XRInterface
var in_vr := false

# Track -----------------------------------------------------------------------
var tracks: Array = []
var track_index := 0
var track_path := ""
var track_length := 10.0
var track_width := 6.0
var rostrum_side := "bottom"
var built: TrackGeometry.Built
var colliders: TrackColliders
var field: LaneLine
var field_thread: Thread
var _quitting := false
var placement := {}
## An outdoor track (OutdoorTrack) while one is being driven, else null.
var outdoor = null
## Its grass tufts (GrassTufts), else null.
var grass = null
var dust = null # CarDust: what the cars throw up (outdoor tracks)
var marks = null # TyreMarks: the marks they leave
var scuffs = null # BarrierScuffs: and on the barriers
var outdoor_tracks: Array = [] # the built-in outdoor tracks, for the menus
## Height of the rostrum's deck (the hall's, or an outdoor track's).
var rostrum_deck := RostrumStand.STANDARD
## Extra eye height on an outdoor rostrum whose front board would otherwise
## fill the view (track.json rostrum.eye_raise, metres).
var rostrum_eye_raise := 0.0
var _hall_sky: Sky
var _outdoor_sky: Sky

# Simulation ------------------------------------------------------------------
## Each class's own setup (see CarSetup.for_class), and the one in use.
var setups := CarSetup.baselines()
var setup: Dictionary:
	get:
		return setups[speed_class]
var _derived := CarSetup.derive_all(setups)
var derived: CarSetup.Derived:
	get:
		return _derived[speed_class]
## Test mode: the test driver's own numbers, and your car with them (see _own_car).
var tester := Tester.new()
var test_mode := TestMode.new()
var _derived_test := _derived
var derived_test: CarSetup.Derived:
	get:
		return _derived_test[speed_class]
var speed_class := "club"
var picked_class := "club" # the player's choice: speed_class is Novice instead where that can't go (CarPhysics.class_on)
var car: CarPhysics.State
var sim_time := 0.0
var accumulator := 0.0
var prev_x := 0.0
var prev_y := 0.0
var prev_heading := 0.0
var prev_origin := Vector3.ZERO # the car model's origin and orientation before the last step
var prev_quat := Quaternion.IDENTITY
var view_x := 0.0
var view_y := 0.0
var view_heading := 0.0
var trail: Array = [] # [t, x, y]

# Laps
var lap_start = null
var lap_valid := true
var lap_whole := true # false: it began on a grid past the line, so it's short of a lap (no record)
var last_lap = null
var best_lap = null
var laps := 0
var previous_side := 0.0

# Input
var keyboard_steer := 0.0
var previous_buttons := {}
var armed := {}

# Cameras
var camera_mode := "rostrum"
var cam_initialised := false
var cam_position := Vector3.ZERO
var cam_look := Vector3.ZERO
var rig_yaw := 0.0
var rostrum_eye := Vector3.ZERO
var rostrum_middle := Vector3.ZERO # the eye's place in the middle of the rostrum
## Where along the rostrum you stand: metres to the right of the middle, and
## how far there you've got.
var stand := 0.0
var stand_now := 0.0
## How far the view's zoomed in just now (it glides to each step), and for which camera.
var zoom_now := 1.0
var _zoom_view := ""
var _panned := 0.0
var _zoom_unsaved := false
var _stand_place := "" # the place last given out

var hud_timer := 0.0
var toast_timer := 0.0
var file_dialog: FileDialog
var autopilot := false
var autopilot_driver = null # development aid (tests): an Ai.AiDriver driving our car
var help_shown := true

# Menu: an overlay on the desktop. In VR the same thing on a big flat screen with nothing
# round it (Joe, 31 Dec 2026), until you drive or watch a replay. From then until you're
# back at the main menu, the pause menu and all it opens are a panel there at the track.
var menu: Menu
var menu_open := false
var menu_centre: CenterContainer
var menu_picture: TextureRect # carpet and tarmac, behind the menu on the monitor
var _picture_for := 0.0 # seconds it's been up
var vr_panel: MeshInstance3D
var vr_viewport: SubViewport
var laser: MeshInstance3D
var pointer_down := false
var mouse_cursor: Polygon2D # the desktop mouse's cursor on the VR panel
var mouse_px := Vector2(-1, -1)
var laser_px := Vector2(-1, -1) # where the laser last met the panel
var mouse_used_ms := -100000
var place_panel := 0 # frames left to (re)place the VR panel
var placed_scale := 0.0 # the rig's scale when it was placed (0: it isn't up)
var placed_blind := false # ... before the headset had said where the player's head is
var flat_now := false # the headset shows the flat screen, and only that
var at_track := false # they've been put at the track, and haven't left it yet
var flat_env: Environment # what's round it
var flat_layers: Array[CanvasLayer] = [] # the menu, and the screens that cover it
const FLAT_SIZE := Vector2i(1600, 900) # an ordinary window's
const FLAT_LAYER := 1 << 18 # what's drawn with it (see VisualInstance3D.layers)
const FLAT_AWAY := 2.0 # metres
const FLAT_WIDE := 2.8
var bindings: Dictionary = {}

# Display settings, kept between runs (menu: Colours, VR resolution).
const SETTINGS_PATH := "user://settings.json"
## Linear matches the web sim's Neutral tone mapping below the highlights
## (Godot has no Neutral); the others are there to compare.
const COLOUR_MODES := ["linear", "aces", "filmic", "agx"]
const COLOUR_LABELS := {"linear": "Vivid (like web)", "aces": "ACES", "filmic": "Filmic", "agx": "Natural (AgX)"}
## All about as bright as each other. AgX on its own comes out a little dull: it's
## lifted towards Vivid's punch. ACES and Filmic are brighter and (ACES) harsher
## than the rest, so they're held back.
const COLOUR_LOOKS := {
	"linear": {"exposure": 1.15, "contrast": 1.0, "saturation": 1.0},
	"aces": {"exposure": 0.85, "contrast": 0.92, "saturation": 1.0},
	"filmic": {"exposure": 0.72, "contrast": 1.0, "saturation": 1.0},
	"agx": {"exposure": 1.35, "contrast": 1.0, "saturation": 1.15},
}
const ProgramUpdate = preload("res://scripts/program_update.gd")
const TrackPacks = preload("res://scripts/track_packs.gd")
const GraphicsQuality = preload("res://scripts/graphics_quality.gd")
const ScreenSize = preload("res://scripts/screen_size.gd")
const RaceEnd = preload("res://scripts/race_end.gd")
const VR_SCALES := [1.0, 1.25, 1.5, 1.75]
## Multisample anti-aliasing (smooths the edges of small, distant things like
## the car; 4× costs a little more GPU, 8× a lot more).
const MSAA_LEVELS := [0, 2, 4, 8]
const MSAA_MODES := {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X, 8: Viewport.MSAA_8X}
## Keyboard actions (Options → Controls), in the order shown there. Each has
## two keys (0 = none). Esc (pause / back) and F11 (fullscreen) are fixed.
const KEY_ACTIONS := [["throttle", "Throttle"], ["brake", "Brake / reverse"], ["left", "Steer left"],
	["right", "Steer right"], ["reset", "Reset car"], ["camera", "Change camera"], ["marshal", "Marshal"],
	["line", "Racing line"], ["controls", "Show / hide controls overlay"], ["sound", "Mute sound"], ["help", "Show / hide help"], ["pause", "Pause"],
	["ready", "Ready to race (in a room)"],
	["stand_left", "Move left on the rostrum"], ["stand_right", "Move right on the rostrum"]]
const DEFAULT_KEYS := {"throttle": [KEY_W, KEY_UP], "brake": [KEY_S, KEY_DOWN], "left": [KEY_A, 0],
	"right": [KEY_D, 0], "reset": [KEY_R, 0], "camera": [KEY_C, 0], "marshal": [KEY_SPACE, 0],
	"line": [KEY_L, 0], "sound": [KEY_M, 0], "help": [KEY_H, 0], "pause": [KEY_TAB, 0], "ready": [KEY_ENTER, 0],
	"stand_left": [KEY_LEFT, 0], "stand_right": [KEY_RIGHT, 0], "controls": [KEY_O, 0]}
const FIXED_KEYS := [KEY_ESCAPE, KEY_F11]
## Triple monitor settings' ranges (Options → Graphics).
const TRIPLE_LIMITS := {"triple_bezel": [0.0, 400.0], "triple_angle": [0.0, 90.0], "triple_fov": [0.0, 120.0]}
var settings := {"colour": "agx", "vr_scale": 1.0, "msaa": 2, "quality": "high", "upscaling": "off", "foveation": "off", "vr_runtime": "", "vr_drive": false, "volume": 1.0, "voice": "", "say_laps": false, "say_best": false, "fullscreen": false, "resolution": "", "show_fps": false, "people": true, "sectors": true, "sectors_at": "left", "hud_size": "normal", "help": true, "controls": true, "controls_at": "right", "zoom": {},
	"line_on": false, "line_style": "multi", "keys": DEFAULT_KEYS.duplicate(true),
	# Triple monitors: bezel gap in pixels (both bezels), side screens' angle and
	# vertical field of view in degrees (0 = each camera's own).
	"triple": false, "triple_bezel": 0.0, "triple_angle": 45.0, "triple_fov": 0.0, "triple_rostrum": "follow",
	# What a new player hasn't been asked yet (welcome.gd: 2 is nothing), and the
	# sections of the tutorial that have been seen.
	"welcome": 2, "tutorial_seen": [],
	# Whether setups from before the real motors have had their gears moved, and
	# what's still to be said about it: {class: [ratio then, ratio now]}.
	"gears_moved": false, "gears_news": {},
	"traces": TraceView.USUAL.duplicate(), "trace_ghost": true, # the charts shown with a replay
	"auto_update": true, # check GitHub for a new version at start-up (scripts/boot.gd)
	"livery": "blaze", # the player's car: a stock livery or "custom:<file>" (scripts/liveries.gd)
	"frontie_livery": "blaze", # and the same for the front-wheel drive car, which has a different layout
	"mtc_livery": "blaze", # and the MTC's
	"f1_livery": "speckle", # and the F1 car's
	"classic_livery": "ember", # and the Formula Classic's
	"tc5_livery": "apex", # and the 1:5 car's
	"hatch5_livery": "tiger", # and the 1:5 four-wheel drive one's
	"tour5_livery": "ss_wildfire", # and the 1:5 four-wheel drive touring car's, which says which body too
	"lmp12_livery": "blaze", # and the LMP12's
	"gt12_livery": "blaze", # and the GT12's
	"gt12evo_livery": "venom", # and the GT12 Evo's
	"lmgt3_livery": "scarlet", # and the LMGT3's
	"mini_livery": "sunburst", # and the Mini's
	"single": {"source": "local", "mode": "open", "minutes": 5, "speed_class": "club", "ghost": true, "ghost_of": "session", "ai": 3, "skill": "medium", "race_laps": 5, "race_minutes": 0, "fuel": 0, "battery": false, "track": ""},
	"fuel_reminders": Fuel.REMINDERS.duplicate(true)}

# Session -----------------------------------------------------------------------
## "none" (main menu, the car parked behind it), "open" or "timed" practice.
var session_mode := "none"
var session := {} # what Start was pressed with: {track, mode, minutes, speed_class}
## "countdown" → "running" → (timed) "final" (time's up, finishing the lap) → "done"
var session_state := "running"
var countdown := 0.0
var start_pause := 0.0 # a race against the computer: the lights wait this long after 0
var race_done := false # ... you've finished it (it goes on until the last car has)
var flag_at := -1.0 # ... its winner's time (below 0: nobody's finished)
var solo_order: Array = [] # ... and its finishing order (car numbers), for the announcer
var go_time := 0.0
var end_time := INF
var lap_times: Array = []
var lap_counted: Array = []
var lap_log := LapLog.new() # every session's laps, for the Lap times page
var current_track: Dictionary = {}
const SESSION_TRACK_PATH := "user://cache/session_track.json"
const VOLUMES := [1.0, 0.75, 0.5, 0.25, 0.0]
const CURRENT_SETUP_PATH := "user://current_setup_%s.json" # each class's
const OLD_SETUP_PATH := "user://current_setup.json" # one for all, before that

# Online rooms (shared with the website).
var online: OnlineRace = null
var online_busy := false
var designer = null # the track designer, once opened
var designer_open := false
var from_designer := false # driving a layout straight from the designer
var layout_editor = null # the outdoor tracks' layout editor, once opened
var layouts_from_page := false # opened from the main menu's Layout editor page
var from_layouts := false # ... from_designer, but it was that one
## The race in progress: grid start, countdown, laps to go (as the web sim).
## rolling: a qualifying-style start (see StartSpots): we leave the queue at
## release_at and our clock runs from own_start, our first crossing.
## ahead: a finals grid past the line, so the clock runs from the start signal
## and the first crossing completes lap 1.
var race := {"active": false, "start_at": 0.0, "laps": 0, "minutes": 0, "last_cross": -1.0, "finished": false, "go": false,
	"count": 0, "watching": false, "time_up": false, "rolling": false, "release_at": 0.0, "own_start": -1.0, "ahead": false,
	"released": false}
var remotes := {} # id -> {visual, tag, seen}
var remote_states: Array = [] # other drivers' cars as CarPhysics states (pose and velocity)
var remote_people: Array = [] # [[id, its state]]: those of them that people drive
var room_drivers := RoomDrivers.new() # the host's: a race meeting's computer drivers
var _held_key := "" # the meeting's limits our setups are held to

# Ghost car and computer drivers (single player) ------------------------------------
var ghost := Ghost.new()
var put_down = null # where the marshal button last put the car (x, y, heading), and when
var put_at := 0.0
var ai_grid_ahead := false # the race against the computer starts past the line
var ghost_on := false
var ai_cars: Array = [] # Ai.AiDriver, in a race against the computer
var ai_line = null # Ai.RacingLine for the current track
var ai_line_built = null # the built track it was traced on
var gates := LapGates.new() # the mini-sectors a lap has to go through, once they're worked out (gates_for)
var pits = null # this track's pit lane and refuelling box (Pits; null: none)
var pit_box: Node3D # its paint and fuel can, there only when refuelling is on
var fuel = null # your car's tank (Fuel; null: not refuelling)
var battery = null # your electric car's (Battery; null: a new one next time it's driven, or it burns petrol)
var test_input: Array = [] # (tools/fuel_test.gd drives with it: throttle, brake, steer)
var fuel_stop := 0.0 # s it's stood in the box
var fuel_filling := false
var fuel_done := false # it's been filled (or sent off early): not again till it's left the box
var fuel_lift := 0.0 # how far your car is out of the pit lane: 0 in its box, 1 on the stand behind the wall
var fuel_from := Vector3.ZERO # where it was picked up from: x, y, heading
var fuel_empty := 0.0 # s it's stood on the track with none
var fuel_landing := false # going down again: nobody was in the way
var fuel_minutes := 0 # how long a full tank lasts here (0: no refuelling), whoever's driving
var _room_tank_key := ""
var _pits_shown := [false, 1, 0]
var sectors := Sectors.new() # the lap in three: their times, and the best of them
var _gates_made = null # [the built track, its gates], from the thread that traces the line
var carpet_material: ShaderMaterial
var _wear_image: Image # made on the field thread, applied when it's joined
var ai_tick := 0
var ai_traffic = null # Traffic: where everyone in the race is, for the computer drivers
var ai_cast: Array = [] # their characters (DriverCharacter), in grid order: new ones each race
var _keep_cast := false # the race is being restarted: the same drivers again
var race_laps := 0 # laps in a race against the computer (UNTIL_TIME: it's over minutes)
var race_minutes := 0 # ... and its length then
const UNTIL_TIME := 1 << 30
var record_track := "" # a website track's id while its lap records count
var record_best := INF # our record there (this speed class)
const AI_NAMES := ["Max", "Lena", "Ravi", "Sofia", "Tom"]
const AI_LIVERIES := ["venom", "scarlet", "sunburst", "silver", "venom"]
var _last_phase := ""
var _was_waiting := false


func _ready() -> void:
	get_window().title = Version.NAME
	# A program from before the icon changed has the old one in it, and an update
	# only brings new data: this gives its window the new one.
	if OS.get_name() == "Windows" and FileAccess.file_exists(ICON):
		DisplayServer.set_native_icon(ICON)
	if ProgramUpdate.should_look(): # a new engine, or new tracks? (before VR starts)
		set_process(false)
		set_process_input(false)
		set_process_unhandled_input(false)
		get_tree().change_scene_to_file.call_deferred("res://update.tscn")
		return
	TrackPacks.load_packs()
	_load_settings()
	if _relaunch_for_runtime():
		return
	_apply_fullscreen()
	_build_scene_graph()
	_apply_msaa()
	_start_xr()
	bindings = ControllerConfig.load_bindings()
	_migrate_controller_keys()
	_build_menu()
	get_tree().auto_accept_quit = false # _quit() leaves any online room first
	client = FirebaseClient.new()
	add_child(client)
	menu.client = client
	client.account_changed.connect(menu.refresh_account)
	client.account_changed.connect(func() -> void:
		if designer != null:
			designer.refresh_account()
		if layout_editor != null:
			layout_editor.refresh_account())
	menu.refresh_account()
	audio = CarAudio.new()
	add_child(audio)
	beeper = AudioStreamPlayer.new()
	add_child(beeper)
	voice = RaceVoice.new()
	add_child(voice)
	_apply_volume()
	picked_class = settings.single.speed_class
	speed_class = picked_class
	var args := _args()
	# --setup=file for testing; otherwise the setups last made on the setup sheet.
	for c: String in setups:
		var setup_path: String = args.get("setup", CURRENT_SETUP_PATH % c)
		if not FileAccess.file_exists(setup_path) and not c in CarSetup.FRONT_DRIVE:
			setup_path = OLD_SETUP_PATH
		var given = _read_json(setup_path) if FileAccess.file_exists(setup_path) else null
		var gears := {} if settings.gears_moved or args.has("setup") else CarSetup.new_gears(given, c)
		if not gears.is_empty():
			given.fdr = gears.to
			settings.gears_news[c] = [gears.from, gears.to]
		setups[c] = CarSetup.for_class(given, c) if given is Dictionary else CarSetup.baseline(c)
		if not gears.is_empty():
			_keep_setup(c)
	if not settings.gears_moved and not args.has("setup"):
		settings.gears_moved = true
		_save_settings()
	_derived = CarSetup.derive_all(setups)
	_derived_test = _derived
	tester.load_from_disk()
	_tester_changed()
	if args.has("class") and CarPhysics.SPEED_CLASSES.has(args["class"]):
		picked_class = args["class"]
		speed_class = picked_class
	outdoor_tracks = TrackLoader.outdoor_tracks()
	var path: String = args.get("track", "res://tracks/sample.json")
	_open_track_file(path, int(args.get("index", "0")))
	if args.has("camera") and args["camera"] in (VR_CAMERAS if in_vr else DESKTOP_CAMERAS):
		camera_mode = args["camera"]
	# Straight into open practice for the development aids (screenshots,
	# --practice, restarting into VR mid-session); otherwise the main menu.
	if args.has("practice") or args.has("screenshot") or args.has("drive"):
		_start_session({"track": tracks[track_index], "mode": "open", "minutes": 5, "speed_class": speed_class}, false)
	elif not args.has("menu"):
		_set_menu(true, "home")
		menu.welcome(settings.welcome, settings.gears_news)
	if args.has("menu"): # development aid: --menu=home|single|multi|options|pause|setup|devices|wizard
		if args["menu"] == "pause":
			_start_session({"track": tracks[track_index], "mode": "open", "minutes": 5, "speed_class": speed_class}, false)
		_set_menu(true, "home")
		if args["menu"] in ["single", "multi", "options", "pause", "setup", "devices", "signin", "tester", "layouts", "tutorial"]:
			if args["menu"] == "setup":
				menu._go_setup(speed_class)
			else:
				menu.go(args["menu"])
		elif args["menu"] == "wizard" and not Input.get_connected_joypads().is_empty():
			menu._start_setup(Input.get_connected_joypads()[0])
	if args.has("quit-in"): # development aid: --quit-in=seconds closes it as the Quit button does
		get_tree().create_timer(float(args["quit-in"])).timeout.connect(_quit)
	if args.has("screenshot"):
		_take_screenshot(args["screenshot"], float(args.get("drive", "0")))


## Development aid: --screenshot=file.png [--drive=seconds] [--camera=chase] [--traces=1]
## drives forward (with a little steer) for the given time, saves a frame and quits.
func _take_screenshot(file: String, drive_seconds: float) -> void:
	if drive_seconds > 0.0:
		autopilot = true
		await get_tree().create_timer(drive_seconds).timeout
		autopilot = false
	if _args().has("traces"): # (watched back, with the traces open)
		_watch_replay("pause")
		_show_traces(true)
		await get_tree().create_timer(2.0).timeout
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(file)
	print("Saved ", file)
	_quit()


func _exit_tree() -> void:
	room_drivers.stop()
	_join_field_thread()
	_end_recording()
	ReplayStore.settle_all()
	BestLaps.settle()
	if traces != null and is_instance_valid(traces):
		traces.settle()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


## Leaves any room first: an open WebRTC link keeps the process from exiting,
## and the room (or our place in it) is removed from Firestore.
func _quit() -> void:
	if _quitting:
		return
	_quitting = true
	if online != null:
		var leaving := online
		online = null
		for link in leaving.connection.links.values():
			link.close()
		leaving.connection.links.clear()
		var done := [false]
		var finish := func() -> void:
			await leaving.leave()
			done[0] = true
		finish.call()
		var t := Time.get_ticks_msec()
		while not done[0] and Time.get_ticks_msec() - t < 2500:
			await get_tree().process_frame
	# The sound card works on its own thread. Anything still playing while the
	# engine shuts down can crash it, so stop every sound and give it time to
	# let go of them (it fades each one out first).
	if audio != null:
		audio.shut_down()
	for type in ["AudioStreamPlayer", "AudioStreamPlayer3D", "AudioStreamPlayer2D"]:
		for player in get_tree().root.find_children("*", type, true, false):
			player.stop()
	await get_tree().create_timer(0.2, true, false, true).timeout
	print("Closing")
	get_tree().quit()


func _args() -> Dictionary:
	var out := {}
	for a: String in OS.get_cmdline_args() + OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv := a.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1]
		elif a == "--desktop":
			out["desktop"] = "1"
	return out


func _read_json(path: String):
	if path == "":
		return null
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		return null
	return JSON.parse_string(text)


# --- Scene graph and rendering ------------------------------------------------

func _load_settings() -> void:
	var data = _read_json(SETTINGS_PATH) if FileAccess.file_exists(SETTINGS_PATH) else null
	# Nobody's chosen a resolution yet: it starts filling the monitor, at its own (Joe, 2 Jan 2027). Not when it's run from
	# the project, where the tests open window after window.
	var first_size: bool = not (data is Dictionary and data.has("resolution")) and not OS.has_feature("editor")
	settings.merge(GraphicsQuality.defaults(), true)
	if data is Dictionary:
		for k in [["quality", GraphicsQuality.LEVELS], ["upscaling", GraphicsQuality.UPSCALING], ["foveation", GraphicsQuality.FOVEATION]]:
			if data.get(k[0]) is String and data[k[0]] in k[1]:
				settings[k[0]] = data[k[0]]
		if COLOUR_MODES.has(data.get("colour")):
			settings.colour = data.colour
		if data.get("volume") is float:
			settings.volume = clampf(data.volume, 0.0, 1.0)
		if data.get("voice") is String:
			settings.voice = data.voice
		for k in ["say_laps", "say_best"]:
			if data.get(k) is bool:
				settings[k] = data[k]
		if data.get("single") is Dictionary:
			for k in settings.single:
				if data.single.has(k) and typeof(data.single[k]) == typeof(settings.single[k]) or (settings.single[k] is int and data.single.get(k) is float):
					settings.single[k] = data.single[k]
			if not CarPhysics.SPEED_CLASSES.has(settings.single.speed_class):
				settings.single.speed_class = "club" # (one this version of the game hasn't got)
			for k in ["minutes", "ai", "race_laps", "race_minutes", "fuel"]:
				settings.single[k] = int(settings.single[k])
			# (its lists open at the one with the track from last time in)
			var list := str(settings.single.track).get_slice("/", 0).replace("shared", "layouts")
			if list in ["local", "layouts", "files", "mine", "public"]:
				settings.single.source = list
			if not settings.single.fuel in Fuel.TANKS:
				settings.single.fuel = 0
		settings.fuel_reminders = Fuel.clean(data.get("fuel_reminders"))
		if data.get("traces") is Array:
			settings.traces = data.traces.filter(func(k) -> bool: return k in TraceView.ALL)
		if data.get("trace_ghost") is bool:
			settings.trace_ghost = data.trace_ghost
		if data.get("vr_drive") is bool:
			settings.vr_drive = data.vr_drive
		if data.get("fullscreen") is bool:
			settings.fullscreen = data.fullscreen
		if ScreenSize.read(data.get("resolution")) != Vector2i.ZERO:
			settings.resolution = data.resolution
		if data.get("show_fps") is bool:
			settings.show_fps = data.show_fps
		if data.get("sectors") is bool:
			settings.sectors = data.sectors
		if data.get("sectors_at") in ["left", "right"]:
			settings.sectors_at = data.sectors_at
		if data.get("hud_size") in ["normal", "small"]:
			settings.hud_size = data.hud_size
		if data.get("help") is bool:
			settings.help = data.help
			help_shown = data.help
		if data.get("controls") is bool:
			settings.controls = data.controls
		if data.get("controls_at") in ControlsOverlay.PLACES:
			settings.controls_at = data.controls_at
		if data.get("people") is bool:
			settings.people = data.people
		if data.get("vr_scale") is float:
			settings.vr_scale = clampf(data.vr_scale, 0.5, 2.0)
		if data.get("msaa") is float and MSAA_LEVELS.has(int(data.msaa)):
			settings.msaa = int(data.msaa)
		if data.get("vr_runtime") is String:
			settings.vr_runtime = data.vr_runtime
		if data.get("line_on") is bool:
			settings.line_on = data.line_on
		if data.get("keys") is Dictionary:
			for k in DEFAULT_KEYS:
				var v = data.keys.get(k)
				if v is Array and v.size() == 2:
					settings.keys[k] = [int(v[0]), int(v[1])]
			if not data.keys.has("controls") and settings.keys.keys().any(func(a) -> bool: return a != "controls" and settings.keys[a].has(KEY_O)):
				settings.keys.controls = [0, 0] # (they'd chosen that key for something else before there was this)
			if not data.keys.has("stand_left"):
				# The arrows steered until they moved you along the rostrum. Anyone
				# who chose their own steering keys keeps them.
				for k in [["left", KEY_A, KEY_LEFT, "stand_left"], ["right", KEY_D, KEY_RIGHT, "stand_right"]]:
					if settings.keys[k[0]] == [k[1], k[2]]:
						settings.keys[k[0]] = [k[1], 0]
					for a in settings.keys:
						if a != k[3] and settings.keys[a].has(k[2]):
							settings.keys[k[3]] = [0, 0]
		elif data.get("line_key") is float and not FIXED_KEYS.has(int(data.line_key)):
			settings.keys.line = [int(data.line_key), 0] # the old single racing line key
		if RacingLineView.STYLES.has(data.get("line_style")):
			settings.line_style = data.line_style
		if data.get("triple") is bool:
			settings.triple = data.triple
		if data.get("welcome") is float:
			settings.welcome = clampi(int(data.welcome), 0, 2)
		if data.get("gears_moved") is bool:
			settings.gears_moved = data.gears_moved
		if data.get("gears_news") is Dictionary:
			for c in data.gears_news:
				var fdrs = data.gears_news[c]
				if CarSetup.START_FDR.has(c) and fdrs is Array and fdrs.size() == 2 and fdrs[0] is float and fdrs[1] is float:
					settings.gears_news[c] = fdrs
		if data.get("tutorial_seen") is Array:
			settings.tutorial_seen = data.tutorial_seen.filter(func(v) -> bool: return v is String)
		if data.get("zoom") is Dictionary:
			for view: String in DESKTOP_CAMERAS:
				if data.zoom.get(view) is float:
					settings.zoom[view] = ViewZoom.limit(data.zoom[view])
		if data.get("auto_update") is bool:
			settings.auto_update = data.auto_update
		if data.get("livery") is String and (data.livery in Liveries.STOCK or Liveries.is_custom(data.livery)):
			settings.livery = data.livery
			if data.livery in Liveries.STOCK: # (it used to be both cars')
				settings.frontie_livery = data.livery
		for car_id: String in ["fwd", "mtc", "f1", "classic", "tc5", "hatch5", "tour5", "lmp12", "gt12", "gt12evo", "lmgt3", "mini"]:
			var lk: String = LIVERY_KEYS[car_id]
			if data.get(lk) is String and Liveries.fits(data[lk], car_id):
				settings[lk] = data[lk]
		if data.get("triple_rostrum") in ["follow", "track"]:
			settings.triple_rostrum = data.triple_rostrum
		for k in TRIPLE_LIMITS:
			if data.get(k) is float:
				settings[k] = clampf(data[k], TRIPLE_LIMITS[k][0], TRIPLE_LIMITS[k][1])
	elif _new_player():
		settings.welcome = 0
		settings.gears_moved = true
	if first_size:
		settings.fullscreen = true
	if first_size or not data is Dictionary:
		_save_settings()


## A class's current setup, for next time.
func _keep_setup(c: String) -> void:
	if test_mode.on:
		test_mode.keep(c, setups[c])
		return
	var f := FileAccess.open(CURRENT_SETUP_PATH % c, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(setups[c], "  "))


## Nothing of theirs is on this computer: the game's never been played here.
## (Anyone from before the pop-ups has some of these, so an update asks nothing.)
func _new_player() -> bool:
	for f in [SETTINGS_PATH, ControllerConfig.SAVE_PATH, OLD_SETUP_PATH, "user://saved_setups.json", "user://account.json"]:
		if FileAccess.file_exists(f):
			return false
	for c: String in CarSetup.CLASSES:
		if FileAccess.file_exists(CURRENT_SETUP_PATH % c):
			return false
	for d in ["user://replays", "user://ghosts", "user://designs", "user://layouts"]:
		if DirAccess.dir_exists_absolute(d) and not DirAccess.get_files_at(d).is_empty():
			return false
	return true


func _save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(settings))


## The desktop window fills the screen (borderless) or goes back to a window.
func _apply_fullscreen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Triple monitors as three separate displays: a borderless window over all
	# of them (fullscreen would only cover one).
	var span := _span_rect()
	if span.has_area():
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(span.position)
		DisplayServer.window_set_size(span.size)
		_spanning = true
		return
	if _spanning:
		_spanning = false
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		var win := Vector2i(1600, 900)
		DisplayServer.window_set_size(win)
		DisplayServer.window_set_position(screen.position + (screen.size - win) / 2)
	if OS.has_feature("editor") and not settings.fullscreen and settings.resolution == "" and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		return # (run from the project: the size it was asked to be)
	ScreenSize.apply(get_window(), settings.resolution, settings.fullscreen, in_vr)


## The FPS counter, refreshed four times a second (also shown on the VR HUD).
func _update_fps(delta: float) -> void:
	if fps_label == null:
		return
	fps_label.visible = settings.show_fps
	_fps_timer += delta
	if vr_fps != null:
		# The rig shrinks the player in the chase/onboard cameras: keep the
		# readout the same size and distance in view whatever the scale.
		vr_fps.visible = in_vr and settings.show_fps
		var k: float = origin.world_scale
		vr_fps.position = Vector3(0.16, 0.13, -0.6) * k
		vr_fps.scale = Vector3.ONE * k
	if settings.show_fps and _fps_timer >= 0.25:
		_fps_timer = 0.0
		fps_label.text = "%d FPS" % roundi(Engine.get_frames_per_second())
		if vr_fps != null:
			vr_fps.text = fps_label.text


func _toggle_fullscreen() -> void:
	settings.fullscreen = not settings.fullscreen
	_apply_fullscreen()
	_save_settings()
	if menu != null:
		menu.refresh(_menu_state())


## With triple screens on and fullscreen, the rectangle over three or more
## separate monitors side by side; empty when one display already spans them
## (Nvidia Surround / AMD Eyefinity: plain fullscreen covers it) or otherwise.
func _span_rect() -> Rect2i:
	if not (settings.triple and settings.fullscreen) or DisplayServer.get_screen_count() < 3:
		return Rect2i()
	var own := DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	if float(own.x) / maxf(1.0, own.y) >= 3.0:
		return Rect2i()
	var r := Rect2i(DisplayServer.screen_get_position(0), DisplayServer.screen_get_size(0))
	for i in range(1, DisplayServer.get_screen_count()):
		r = r.merge(Rect2i(DisplayServer.screen_get_position(i), DisplayServer.screen_get_size(i)))
	return r if float(r.size.x) / maxf(1.0, r.size.y) >= 2.5 else Rect2i()


## Triple screens: three views on the desktop (not in VR, and not the top
## camera, which is a flat plan of the track across the whole window). Called
## every frame after the desk camera has moved.
func _update_triple() -> void:
	if triple == null:
		return
	var want: bool = settings.triple and not in_vr and _camera() != "top"
	if want != triple.active:
		triple.set_active(want)
		_layout_hud()
	if not want:
		return
	triple.bezel_px = float(settings.triple_bezel)
	triple.angle_deg = float(settings.triple_angle)
	if _camera() == "rostrum" and _watch_point().is_empty() and settings.triple_rostrum == "track" and ai_line != null and ai_line_built == built and ai_line.ok:
		# Whole track: one still view from the driver's spot, aimed and widened
		# so the three screens hold the whole racing line (the eyes find the
		# car). Until the line is traced (or on a track without one) the
		# rostrum follows the car as usual.
		var fit := _fit_whole_track()
		desk_cam.position = rostrum_eye
		desk_cam.rotation = Vector3(fit.pitch, fit.yaw, 0.0)
		desk_cam.fov = _zoom_fov(fit.fov)
		triple.update_cameras(desk_cam, desk_cam.fov)
		return
	# A set field of view is for the chase and onboard cameras; the rostrum
	# keeps its zoom (following the car like a driver's eyes).
	var fov := float(settings.triple_fov)
	triple.update_cameras(desk_cam, _zoom_fov(fov) if fov > 0.0 and _camera() in ["chase", "onboard"] else desk_cam.fov)


## The triple screens' whole-track rostrum view: {yaw, pitch, fov}, worked
## out again when the track, its racing line, the screens or the window change.
var _track_fit := {}
var _track_fit_key := ""

func _fit_whole_track() -> Dictionary:
	var key := "%d %d %s %.1f %.1f %s" % [built.get_instance_id(), ai_line.get_instance_id(),
		rostrum_eye, float(settings.triple_bezel), float(settings.triple_angle), get_viewport().get_visible_rect().size]
	if key == _track_fit_key:
		return _track_fit
	_track_fit_key = key
	# What has to be in view: the racing line.
	var flat: Array[Vector2] = []
	var pts: PackedVector2Array = ai_line.points
	var step := maxi(1, pts.size() / 200)
	for i in range(0, pts.size(), step):
		flat.append(pts[i])
	var points: Array[Vector3] = []
	var yaws: Array[float] = []
	var low := INF
	var high := -INF
	for p in flat:
		var w := Vector3(p.x, _ground_height(p.x, p.y) + 0.05, p.y)
		points.append(w)
		var d := w - rostrum_eye
		yaws.append(atan2(-d.x, -d.z))
		var pitch := atan2(d.y, Vector2(d.x, d.z).length())
		low = minf(low, pitch)
		high = maxf(high, pitch)
	# Aim across the middle of the smallest arc holding every point.
	yaws.sort()
	var gap_at := yaws.size() - 1
	var gap := yaws[0] + TAU - yaws[yaws.size() - 1]
	for i in range(yaws.size() - 1):
		if yaws[i + 1] - yaws[i] > gap:
			gap = yaws[i + 1] - yaws[i]
			gap_at = i
	var yaw: float = yaws[(gap_at + 1) % yaws.size()] + (TAU - gap) / 2.0
	var mid := (low + high) / 2.0
	# The narrowest field of view showing every point (a few aims up and down).
	var best := {"yaw": yaw, "pitch": mid, "fov": 110.0, "seen": -1}
	for tilt in [0.0, -0.05, 0.05, -0.1, 0.1, -0.15, 0.15]:
		var pitch: float = mid + tilt
		var lo := 20.0
		var hi := 110.0
		if _count_in_view(points, yaw, pitch, hi) < points.size():
			var seen := _count_in_view(points, yaw, pitch, hi)
			if best.fov >= 110.0 and seen > best.seen:
				best = {"yaw": yaw, "pitch": pitch, "fov": hi, "seen": seen}
			continue
		for k in 8:
			var m := (lo + hi) / 2.0
			if _count_in_view(points, yaw, pitch, m) == points.size():
				hi = m
			else:
				lo = m
		if hi < best.fov or best.seen < points.size():
			best = {"yaw": yaw, "pitch": pitch, "fov": hi, "seen": points.size()}
	best.fov = minf(110.0, best.fov + 2.0) # a little room round the edges
	_track_fit = best
	return best


func _count_in_view(points: Array[Vector3], yaw: float, pitch: float, fov: float) -> int:
	desk_cam.position = rostrum_eye
	desk_cam.rotation = Vector3(pitch, yaw, 0.0)
	triple.update_cameras(desk_cam, fov)
	var cams: Array = triple.cameras()
	var n := 0
	for p in points:
		if cams[0].is_position_in_frustum(p) or cams[1].is_position_in_frustum(p) or cams[2].is_position_in_frustum(p):
			n += 1
	return n


## The driving HUD on the centre screen while the triple views are shown.
func _layout_hud() -> void:
	if hud == null:
		return
	var off := triple.centre_screen().position.x if triple != null and triple.active else 0.0
	hud.position.x = 16 + off
	race_hud.side = off
	help_label.offset_left = 16 + off
	help_label.offset_right = -off
	fps_label.offset_left = -140 - off
	fps_label.offset_right = -14 - off


## Options → Graphics: the window's size as three screens.
func _triple_text() -> String:
	var size := get_viewport().get_visible_rect().size
	var each := Vector2i(roundi(size.x / 3.0), roundi(size.y))
	var text := "Window %d×%d: three %d×%d screens" % [roundi(size.x), roundi(size.y), each.x, each.y]
	if float(size.x) / maxf(1.0, size.y) < 2.5:
		text += " (go fullscreen across all three)"
	return text


func _apply_volume() -> void:
	if audio != null:
		audio.volume = float(settings.volume)
		audio.set_enabled(not menu_open)
	if voice != null:
		voice.volume = float(settings.volume)
		voice.choice = settings.voice


func _apply_colour() -> void:
	var mode_name := "TONE_MAPPER_" + String(settings.colour).to_upper()
	if mode_name in ClassDB.class_get_enum_constants("Environment", "ToneMapper"):
		env.set("tonemap_mode", ClassDB.class_get_integer_constant("Environment", mode_name))
	else:
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var look: Dictionary = COLOUR_LOOKS[settings.colour]
	env.tonemap_exposure = look.exposure
	env.tonemap_agx_contrast = 1.35
	env.adjustment_enabled = look.contrast != 1.0 or look.saturation != 1.0
	env.adjustment_contrast = look.contrast
	env.adjustment_saturation = look.saturation


func _apply_msaa() -> void:
	var mode: Viewport.MSAA = MSAA_MODES[GraphicsQuality.smoothing(int(settings.msaa), settings.quality, in_vr)]
	get_viewport().msaa_3d = mode
	if triple != null:
		triple.set_msaa(mode)


## Quality, upscaling and foveated rendering, for the screen or the headset.
func _apply_quality() -> void:
	var views: Array = [get_viewport()]
	if triple != null:
		views.append_array(triple.views())
	GraphicsQuality.apply_detail(settings.quality, in_vr, env, sun, views)
	GraphicsQuality.apply_upscaling(settings.upscaling, in_vr, views)
	_apply_msaa() # (which can depend on the quality)
	_apply_foveation()
	if car_visual != null:
		car_visual.set_detail(_own_car_detailed())
	if grass != null and is_instance_valid(grass):
		grass.set_level(settings.quality, in_vr)
	if dust != null and is_instance_valid(dust):
		dust.set_level(settings.quality, in_vr)
	if marks != null and is_instance_valid(marks):
		marks.set_level(settings.quality, in_vr)
	if scuffs != null and is_instance_valid(scuffs):
		scuffs.set_level(settings.quality, in_vr)


## Your own car gets the detailed body on the monitor, where the cameras come
## close, at High and Ultra. Never in VR, where every triangle is drawn twice.
func _own_car_detailed() -> bool:
	return not in_vr and settings.quality in ["high", "ultra"]


## Off while the menu is open: it would pixellate the panel's buttons.
func _apply_foveation() -> void:
	GraphicsQuality.apply_foveation("off" if menu_open else settings.foveation, in_vr, get_viewport(), xr_interface)


## The VR runtime picked in Options, or "" for the system default (also when
## the picked one has since been uninstalled).
func _wanted_runtime() -> String:
	var path := str(settings.vr_runtime)
	return path if path != "" and FileAccess.file_exists(path) else ""


## True when OpenXR is running on a different runtime from the one picked.
func _runtime_mismatch() -> bool:
	var want := _wanted_runtime()
	return want != "" and not XrRuntimes.same(want, XrRuntimes.current())


## The OpenXR loader only reads XR_RUNTIME_JSON at start-up: if another
## runtime was picked, start again with it set (the new instance has it set,
## so this happens once). Not with --xr-mode off, which means no VR at all.
func _relaunch_for_runtime() -> bool:
	if DisplayServer.get_name() == "headless" or not _runtime_mismatch():
		return false
	var args := OS.get_cmdline_args()
	for i in args.size():
		if args[i] == "--xr-mode" and i + 1 < args.size() and args[i + 1] == "off" or args[i] == "--xr-mode=off":
			return false
	var engine_args := PackedStringArray(args)
	if not OS.has_feature("template") and not engine_args.has("--path"):
		engine_args = PackedStringArray(["--path", ProjectSettings.globalize_path("res://")]) + engine_args
	engine_args.append("--")
	engine_args.append_array(OS.get_cmdline_user_args())
	OS.set_environment(XrRuntimes.ENV, _wanted_runtime())
	var pid := OS.create_instance(engine_args)
	print("Restarting on ", XrRuntimes.label(_wanted_runtime()), ": ", engine_args, " pid ", pid)
	if pid <= 0:
		return false
	set_process(false)
	set_physics_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	get_tree().quit()
	return true


## "System default (Virtual Desktop)".
func _runtime_text_default() -> String:
	var d := XrRuntimes.system_default()
	return "System default" + (" (%s)" % XrRuntimes.label(d) if d != "" else "")


func _runtime_text() -> String:
	var want := _wanted_runtime()
	if want == "":
		var d := XrRuntimes.system_default()
		return "System default" + (" (%s)" % XrRuntimes.label(d) if d != "" else "")
	return XrRuntimes.label(want)


## Headset render resolution relative to what the runtime recommends.
func _apply_vr_scale() -> void:
	if xr_interface != null and "render_target_size_multiplier" in xr_interface:
		xr_interface.set("render_target_size_multiplier", float(settings.vr_scale))


func _build_scene_graph() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color8(0xc9, 0xcc, 0xd0)
	# Soft hall fill, like the web sim's hemisphere light.
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color8(0xf4, 0xf1, 0xea)
	sky_mat.sky_horizon_color = Color8(0xb5, 0xab, 0x9a)
	sky_mat.ground_horizon_color = Color8(0xb5, 0xab, 0x9a)
	sky_mat.ground_bottom_color = Color8(0x6b, 0x5a, 0x44)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_apply_colour()
	env.ssao_radius = 0.6
	env.ssao_intensity = 1.5
	env.glow_intensity = 0.25
	env.glow_hdr_threshold = 1.5
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.light_color = Color8(0xff, 0xf6, 0xea)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	add_child(sun)

	desk_cam = Camera3D.new()
	desk_cam.near = 0.02
	desk_cam.far = 300.0
	desk_cam.fov = 55.0
	add_child(desk_cam)
	desk_cam.current = true
	triple = TripleScreen.new()
	add_child(triple)
	_apply_quality()
	get_viewport().size_changed.connect(_layout_hud)

	origin = XROrigin3D.new()
	add_child(origin)
	xr_cam = XRCamera3D.new()
	xr_cam.near = 0.02
	xr_cam.far = 300.0
	origin.add_child(xr_cam)
	left_ctrl = XRController3D.new()
	left_ctrl.tracker = &"left_hand"
	origin.add_child(left_ctrl)
	right_ctrl = XRController3D.new()
	right_ctrl.tracker = &"right_hand"
	origin.add_child(right_ctrl)
	vr_hud = Label3D.new()
	vr_hud.font_size = 48
	vr_hud.pixel_size = 0.0008
	vr_hud.outline_size = 8
	vr_hud.no_depth_test = true
	vr_hud.visible = false
	origin.add_child(vr_hud)
	vr_controls = ControlsOverlay.in_headset()
	origin.add_child(vr_controls)
	vr_fps = Label3D.new()
	vr_fps.font_size = 40
	vr_fps.pixel_size = 0.0008
	vr_fps.outline_size = 8
	vr_fps.modulate = Color(0.55, 1.0, 0.55)
	vr_fps.no_depth_test = true
	vr_fps.render_priority = 10
	vr_fps.visible = false
	vr_fps.layers = 1 | FLAT_LAYER
	xr_cam.add_child(vr_fps)


	var fps_layer := CanvasLayer.new()
	fps_layer.layer = 100
	add_child(fps_layer)
	fps_label = Label.new()
	fps_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	fps_label.offset_left = -140
	fps_label.offset_right = -14
	fps_label.offset_top = 10
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.add_theme_font_size_override("font_size", 18)
	fps_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
	fps_label.add_theme_constant_override("outline_size", 6)
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fps_label.visible = false
	fps_layer.add_child(fps_label)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(16, 12)
	hud.add_theme_font_size_override("font_size", 20)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud)
	race_hud = RaceHud.new()
	race_hud.visible = false
	layer.add_child(race_hud)
	replay_panel = PanelContainer.new()
	replay_panel.visible = false
	replay_panel.add_theme_stylebox_override("panel", UiStyle.card_style(14, Color(0.055, 0.062, 0.08, 0.9)))
	var bar_theme := UiStyle.make_theme()
	for type in ["Button", "OptionButton"]:
		bar_theme.set_font_size("font_size", type, 18)
	replay_panel.theme = bar_theme
	layer.add_child(replay_panel)
	replay_bar = ReplayBar.new()
	replay_bar.request.connect(_on_replay_request)
	replay_panel.add_child(replay_bar)
	controls = ControlsOverlay.new()
	controls.visible = false
	layer.add_child(controls)
	toast_label = Label.new()
	toast_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toast_label.offset_top = 60
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_color_override("font_outline_color", Color.BLACK)
	toast_label.add_theme_constant_override("outline_size", 8)
	layer.add_child(toast_label)
	help_label = Label.new()
	help_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	help_label.offset_left = 16
	help_label.offset_top = -120
	help_label.offset_bottom = -10
	help_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	help_label.add_theme_color_override("font_outline_color", Color.BLACK)
	help_label.add_theme_constant_override("outline_size", 5)
	_update_help_text()
	layer.add_child(help_label)
	_size_hud_text()


## Options → Graphics → Text size, for what isn't on the race display itself.
func _size_hud_text() -> void:
	var k: float = RaceHud.SMALL if settings.hud_size == "small" else 1.0
	toast_label.add_theme_font_size_override("font_size", roundi(32 * k))
	help_label.add_theme_font_size_override("font_size", roundi(15 * k))


## The list of keys at the bottom of the screen: kept for next time.
func _show_help(on: bool) -> void:
	help_shown = on
	settings.help = on
	_save_settings()


## The wheel and bars that show what the driver's doing: kept for next time.
func _show_controls(on: bool) -> void:
	settings.controls = on
	_save_settings()


## Along the bottom, clear of the list of keys and the replay's bar.
func _place_controls() -> void:
	var window := get_viewport().get_visible_rect().size
	var k := clampf(minf(window.y / RaceHud.HEIGHT, (window.x - race_hud.side * 2.0) / 1100.0), 0.6, 2.5)
	if settings.hud_size == "small":
		k *= RaceHud.SMALL
	var bottom := window.y
	if replay_panel.visible:
		bottom = replay_panel.position.y
	elif help_label.visible:
		bottom -= help_label.get_line_count() * help_label.get_line_height() + 10.0
	controls.place(settings.controls_at, race_hud.side, window.x - race_hud.side, bottom, k)


func _place_vr_controls(at: Vector3, rig_scale: float) -> void:
	vr_controls.position = at * rig_scale
	vr_controls.rotation = Vector3(-0.45, 0, 0)
	vr_controls.scale = Vector3.ONE * rig_scale


## How the race display's laid out, before it's shown.
func _lay_race_hud() -> void:
	race_hud.right_drop = 30.0 if fps_label.visible else 0.0
	race_hud.small = settings.hud_size == "small"
	race_hud.sectors_right = settings.sectors_at == "right"


func _update_help_text() -> void:
	help_label.text = "%s pause · %s throttle · %s brake · %s %s steer · %s %s move on the rostrum · %s marshal · %s reset · %s camera · %s racing line · %s controls overlay · + - or the mouse wheel zoom · %s sound · %s hide help\n" % [
			_keys_text("pause", "Esc"), _keys_text("throttle"), _keys_text("brake"), _keys_text("left"), _keys_text("right"), _keys_text("stand_left"), _keys_text("stand_right"),
			_keys_text("marshal"), _keys_text("reset"), _keys_text("camera"), _keys_text("line"), _keys_text("controls"), _keys_text("sound"), _keys_text("help")] \
		+ "Gamepad: RT throttle, LT brake, left stick steer, B reset, Y camera, Start pause\n" \
		+ "VR: right trigger throttle, left trigger brake, stick steer, A/X reset, B camera, left Y pause\n" \
		+ "Watching a race: Up and Down (or the d-pad, or a VR stick) to watch from the track's marshal and spectator points"


func _start_xr() -> void:
	xr_interface = XRServer.find_interface("OpenXR")
	_apply_vr_scale() # before the first frame, when the headset's buffers are made
	if _xr_ready():
		if xr_interface.has_signal("session_begun"):
			xr_interface.connect("session_begun", _recentre)
		if xr_interface.has_signal("pose_recentered"):
			xr_interface.connect("pose_recentered", _recentre)
		print("OpenXR started")
		if not _args().has("desktop"):
			_apply_vr(true)
	else:
		print("OpenXR not available: desktop mode")


func _vr_size_text() -> String:
	if not _xr_ready():
		return ""
	var size := xr_interface.get_render_target_size()
	return "%d × %d per eye" % [size.x, size.y]


func _xr_ready() -> bool:
	return xr_interface != null and xr_interface.is_initialized()


## Switches between the headset and the desktop window in place. Only possible
## when OpenXR started with the app (Godot can't start it later); otherwise
## _restart_in_vr() relaunches the app.
func _apply_vr(on: bool) -> void:
	in_vr = on
	if on:
		xr_cam.current = true # before the headset's first frame
	get_viewport().use_xr = on
	_apply_quality()
	# The headset paces frames in VR; the window's vsync would only get in the way.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED if on else DisplayServer.VSYNC_ENABLED)
	if on:
		if not VR_CAMERAS.has(camera_mode):
			camera_mode = "rostrum"
	else:
		desk_cam.current = true
		# The window's 2D size stays at the headset's resolution after XR
		# rendering stops; re-applying the scale makes it match the window
		# again (otherwise mouse clicks land in the wrong place).
		get_window().content_scale_factor = get_window().content_scale_factor
		origin.world_scale = 1.0
		vr_hud.visible = false
		vr_controls.visible = false
		laser.visible = false
	if settings.resolution != "":
		_apply_fullscreen() # (a smaller picture is only for the monitor)
	cam_initialised = false
	if menu != null:
		_host_menu()
		if menu_open:
			_set_menu(true)


## Relaunch the app with the same track, class and camera, letting OpenXR
## start this time (if no headset is found it comes back on the desktop).
func _restart_in_vr() -> void:
	var engine_args := _restart_args("on")
	var want := _wanted_runtime()
	if want == "":
		OS.unset_environment(XrRuntimes.ENV) # the system default
	else:
		OS.set_environment(XrRuntimes.ENV, want)
	var pid := OS.create_instance(engine_args)
	print("Restarting for VR: ", engine_args, " pid ", pid)
	if pid <= 0:
		_toast("Couldn't restart: quit and start again with the headset connected")
		return
	_quit()


## Leave VR. Once OpenXR is running Godot can't let go of the headset, which
## would stay black, so start again on the desktop, on the same track: the
## headset goes back to showing the PC. An online room can't survive that, so
## there the game only moves to the monitor.
func _exit_vr() -> void:
	if online == null and not online_busy:
		var engine_args := _restart_args("off")
		var pid := OS.create_instance(engine_args)
		print("Restarting on the desktop: ", engine_args, " pid ", pid)
		if pid > 0:
			_quit()
			return
	_apply_vr(false)
	_toast("On the monitor now. Quit the game to see the PC in the headset")


func _restart_args(xr_mode: String) -> PackedStringArray:
	var engine_args: PackedStringArray = []
	var skip := false
	for a in OS.get_cmdline_args():
		if skip:
			skip = false
			continue
		if a == "--xr-mode":
			skip = true
			continue
		if a.begins_with("--xr-mode="):
			continue
		engine_args.append(a)
	var user_args: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a == "--desktop" or a == "--practice" or a.begins_with("--track=") or a.begins_with("--index=") \
				or a.begins_with("--class=") or a.begins_with("--camera=") or a.begins_with("--menu="):
			continue
		user_args.append(a)
	if session_mode != "none" and not current_track.is_empty():
		# Back into practice on the same track (it may have come from the website).
		var f := FileAccess.open(SESSION_TRACK_PATH, FileAccess.WRITE)
		f.store_string(JSON.stringify(current_track))
		f.close()
		user_args.append("--track=" + ProjectSettings.globalize_path(SESSION_TRACK_PATH))
		user_args.append("--practice")
	else:
		user_args.append("--track=" + ProjectSettings.globalize_path(track_path))
		user_args.append("--index=%d" % track_index)
	user_args.append("--class=" + speed_class)
	if VR_CAMERAS.has(camera_mode):
		user_args.append("--camera=" + camera_mode)
	if not OS.has_feature("template") and not engine_args.has("--path"):
		# Running from the editor binary: tell the new instance where the project is.
		engine_args = PackedStringArray(["--path", ProjectSettings.globalize_path("res://")]) + engine_args
	engine_args.append_array(["--xr-mode", xr_mode, "--"])
	engine_args.append_array(user_args)
	return engine_args


func _recentre() -> void:
	# Like WebXR's local-floor space: the player's current spot and facing are
	# the origin, the floor stays at the floor.
	XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, true)
	cam_initialised = false
	if menu_open and in_vr:
		place_panel = 3


# --- Menu ------------------------------------------------------------------------

func _build_menu() -> void:
	menu = Menu.new()
	menu.tester_store = tester
	menu.bindings = bindings
	menu.action.connect(_on_menu_action)
	menu.bindings_changed.connect(func(b: Dictionary) -> void: bindings = b)
	menu.resized.connect(_fit_vr_panel)
	menu.page_shown.connect(func() -> void: _show_flat.call_deferred()) # (after the click that did it)
	menu.resized.connect(_fit_desktop_menu)
	menu.page_shown.connect(_fit_desktop_menu)
	# Both hosts are built; the menu moves between them when switching VR on/off.
	# VR: drawn into a texture shown on a panel; the controller's laser clicks it.
	vr_viewport = SubViewport.new()
	vr_viewport.size = Vector2i(Menu.SIZE)
	vr_viewport.transparent_bg = true
	vr_viewport.disable_3d = true
	vr_viewport.gui_embed_subwindows = true
	vr_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vr_viewport)
	vr_panel = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Menu.SIZE / 1000.0 # 1 px = 1 mm
	vr_panel.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Drawn in the transparent pass with no depth test, so it's always on top:
	# in the opaque pass nearer things (the rostrum rail, posts) could cover it.
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.render_priority = 10
	mat.albedo_texture = vr_viewport.get_texture()
	vr_panel.mesh.surface_set_material(0, mat)
	vr_panel.visible = false
	vr_panel.layers = FLAT_LAYER
	origin.add_child(vr_panel)
	flat_env = Environment.new()
	flat_env.background_mode = Environment.BG_COLOR
	flat_env.background_color = Color(0.012, 0.013, 0.016)
	flat_env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	flat_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR # (the colours a monitor shows)
	laser = MeshInstance3D.new()
	var beam := BoxMesh.new()
	beam.size = Vector3(0.003, 0.003, 1.0)
	laser.mesh = beam
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.albedo_color = Color(1.0, 0.6, 0.2)
	lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lmat.no_depth_test = true
	lmat.render_priority = 11
	beam.material = lmat
	laser.visible = false
	laser.layers = FLAT_LAYER
	origin.add_child(laser)
	mouse_cursor = Polygon2D.new()
	mouse_cursor.polygon = PackedVector2Array([Vector2(0, 0), Vector2(0, 25), Vector2(6, 19.5), Vector2(10.5, 29), Vector2(14.5, 27), Vector2(10, 18), Vector2(18, 18)])
	mouse_cursor.color = Color(1.0, 0.6, 0.2)
	var edge := Line2D.new()
	edge.points = mouse_cursor.polygon
	edge.closed = true
	edge.width = 2.0
	edge.default_color = Color.BLACK
	mouse_cursor.add_child(edge)
	mouse_cursor.visible = false
	var over := CanvasLayer.new()
	over.layer = 1100 # (over the dialogs and lists too, which are at 1024)
	over.add_child(mouse_cursor)
	vr_viewport.add_child(over)
	# Point with the aim pose (along the controller), not the grip.
	left_ctrl.pose = &"aim"
	right_ctrl.pose = &"aim"
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	flat_layers.append(layer)
	# Behind the desktop menu: in a session, the track, blurred; otherwise a picture.
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var blur := ShaderMaterial.new()
	blur.shader = load("res://assets/shaders/menu_blur.gdshader")
	backdrop.material = blur
	backdrop.visible = false
	layer.add_child(backdrop)
	menu_picture = TextureRect.new()
	menu_picture.texture = load("res://assets/ui/menu_background.jpg")
	menu_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	menu_picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	menu_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ground := ShaderMaterial.new()
	ground.shader = load("res://assets/shaders/menu_ground.gdshader")
	menu_picture.material = ground
	menu_picture.resized.connect(func() -> void: ground.set_shader_parameter("window", menu_picture.size))
	menu_picture.visible = false
	layer.add_child(menu_picture)
	menu_centre = CenterContainer.new()
	menu_centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_centre.visible = false
	menu_centre.visibility_changed.connect(func() -> void: backdrop.visible = menu_centre.visible and not in_vr)
	layer.add_child(menu_centre)
	get_viewport().size_changed.connect(_fit_desktop_menu)
	_host_menu()


## The VR panel's texture and quad follow the menu's actual size (it grows if
## its contents need more room), at 1 px = 1 mm.
func _fit_vr_panel() -> void:
	if vr_viewport == null:
		return
	var px := FLAT_SIZE if flat_now else Vector2i(menu.size.ceil())
	if vr_viewport.size != px:
		vr_viewport.size = px
		(vr_panel.mesh as QuadMesh).size = Vector2(px) / 1000.0


## On the monitor the menu's panel is as big as the window has room for, from Menu.SIZE to
## Menu.ROOMY, and the whole of it shrinks to fit a window that's smaller than that.
func _fit_desktop_menu() -> void:
	if menu_centre == null:
		return
	const EDGE := 24.0 # (clear of the window, both sides together)
	var panel: Vector2 = Menu.SIZE
	var centred := menu.get_parent() == menu_centre
	if centred:
		panel = (menu_centre.get_viewport_rect().size - Vector2(EDGE, EDGE)).clamp(Menu.SIZE, Menu.ROOMY).floor()
	if not menu.custom_minimum_size.is_equal_approx(panel):
		menu.custom_minimum_size = panel
		menu.size = panel
	if centred:
		FitWindow.fit(menu_centre, Menu.SIZE.max(menu.get_combined_minimum_size()))


## Should the headset show the flat screen? Not once they're at the track. (In a room that
## isn't till they first press Drive, or a race starts: its page comes up before that.)
func _wants_flat() -> bool:
	return in_vr and menu_open and (designer_open or livery_viewer != null or not at_track)


## The headset between the flat screen and the track (or neither, on the monitor).
func _show_flat() -> void:
	if menu == null or vr_panel == null:
		return
	if not menu_open:
		at_track = true
	elif session_mode == "none" and not _replaying():
		at_track = false
	var want := _wants_flat()
	var was := flat_now
	flat_now = want
	# Nothing but the screen is drawn round the player.
	xr_cam.cull_mask = FLAT_LAYER if want else 0xFFFFF
	xr_cam.environment = flat_env if want else null
	if not in_vr or not menu_open: # (the menu itself stays where it is till it's next wanted)
		place_panel = 0
		placed_scale = 0.0
		return
	if want == was and menu.get_parent() == (menu_centre if want else vr_viewport):
		return
	place_panel = 3
	placed_scale = 0.0
	_host_menu()


## A screen that covers the menu: on the window, or the headset's flat screen.
func _add_screen(layer: CanvasLayer, screen: Control, least: Vector2) -> void:
	(vr_viewport if in_vr else self).add_child(layer)
	layer.add_child(screen)
	flat_layers.append(layer)
	FitWindow.keep(screen, least)
	screen.set_meta("least", least)


## The menu and the screens that cover it go where they're to be seen.
func _move_screens() -> void:
	var home: Node = vr_viewport if in_vr else self
	for layer in flat_layers:
		if layer.get_parent() == home:
			continue
		layer.get_parent().remove_child(layer)
		home.add_child(layer)
		for screen in layer.get_children():
			if screen.has_meta("least"):
				FitWindow.keep(screen, screen.get_meta("least"))


func _host_menu() -> void:
	_move_screens()
	var host: Node = vr_viewport if in_vr and not flat_now else menu_centre
	if menu.get_parent() != host:
		if menu.get_parent() != null:
			menu.get_parent().remove_child(menu)
		host.add_child(menu)
	if host == vr_viewport:
		# It keeps the position the desktop's centring gave it; in the panel's
		# texture it must sit at the top-left corner.
		menu.position = Vector2.ZERO
	vr_panel.visible = in_vr and menu_open
	_show_menu_centre()
	_fit_vr_panel()
	_fit_desktop_menu()


func _show_menu_centre() -> void:
	menu_centre.visible = menu_open and (flat_now or not in_vr) and not designer_open and livery_viewer == null


## The built-in outdoor tracks not already in the loaded list.
func _menu_outdoor_tracks() -> Array:
	var loaded := {}
	for t in tracks:
		loaded[[str(t.get("outdoor", "")), str(t.name)]] = true
	return outdoor_tracks.filter(func(t): return not loaded.has([str(t.outdoor), str(t.name)]))


func _menu_state() -> Dictionary:
	return {
		"tracks": _menu_outdoor_tracks(), "designs": _design_tracks() + tracks, "track_index": track_index, "speed_class": speed_class,
		"camera_mode": camera_mode, "cameras": VR_CAMERAS if in_vr else DESKTOP_CAMERAS,
		"camera_labels": CAMERA_LABELS, "in_vr": in_vr, "xr_ready": _xr_ready(),
		"colour": COLOUR_LABELS[settings.colour],
		"volume": "Off" if float(settings.volume) <= 0.0 else "%d%%" % roundi(float(settings.volume) * 100.0),
		"vr_scale": "%d%%" % roundi(float(settings.vr_scale) * 100.0),
		"msaa": "Off" if int(settings.msaa) == 0 else "%d×" % int(settings.msaa),
		"vr_runtime": _runtime_text(),
		"runtime_mismatch": _xr_ready() and _runtime_mismatch(),
		"fullscreen": settings.fullscreen, "resolution": settings.resolution, "resolutions": ScreenSize.choices(ScreenSize.monitor()),
		"show_fps": settings.show_fps,
		"people": settings.people,
		"sectors": settings.sectors,
		"sectors_at": settings.sectors_at, "hud_size": settings.hud_size, "help": help_shown, "controls": settings.controls, "controls_at": settings.controls_at,
		"triple": settings.triple, "triple_bezel": float(settings.triple_bezel),
		"triple_angle": float(settings.triple_angle), "triple_fov": float(settings.triple_fov),
		"triple_rostrum": settings.triple_rostrum,
		"auto_update": settings.auto_update, "version": Version.current(),
		"triple_text": _triple_text(),
		"line_on": settings.line_on,
		"keys": settings.keys, "key_actions": KEY_ACTIONS,
		"colour_key": settings.colour, "colour_modes": COLOUR_MODES, "colour_labels": COLOUR_LABELS,
		"vr_scale_value": float(settings.vr_scale), "vr_scales": VR_SCALES,
		"msaa_value": int(settings.msaa), "msaa_levels": MSAA_LEVELS,
		"quality": settings.quality, "upscaling": settings.upscaling, "foveation": settings.foveation,
		"volume_value": float(settings.volume),
		"fuel_reminders": settings.fuel_reminders,
		"say_laps": settings.say_laps, "say_best": settings.say_best,
		"voice": settings.voice, "voices": RaceVoice.voices(),
		"runtimes": XrRuntimes.available(), "runtime_wanted": _wanted_runtime(), "runtime_default": _runtime_text_default(),
		"line_style_key": settings.line_style, "line_styles": RacingLineView.STYLES, "line_style_labels": RacingLineView.STYLE_LABELS,
		"bindings": bindings,
		"line_style": RacingLineView.STYLE_LABELS[settings.line_style],
		"vr_size": _vr_size_text(),
		"vr_drive": settings.vr_drive,
		"setups": setups, "tutorial_seen": settings.tutorial_seen,
		"prefs": settings.single, "liveries": _liveries(),
		"session_text": _session_text(),
		"here": _here(),
		"online": online != null, "testing": test_mode.on and online == null,
		"lap_log": lap_log,
		"can_replay": online == null and (recorder.worth_it() or not last_replay.is_empty()),
		"from_designer": from_designer, "from_layouts": from_layouts,
	}


## The track being driven, for sharing a setup: {id, title}, or {} from the main menu.
func _here() -> Dictionary:
	if session.is_empty() and online == null:
		return {}
	var id: String = OutdoorRooms.id_of(current_track)
	var title := str(current_track.get("name", ""))
	return {"id": id if id != "" else "indoor", "title": title if title != "" else "Indoor track"}


## page: open the menu at that page; "" keeps the page it's on.
func _set_menu(open: bool, page := "") -> void:
	if _zoom_unsaved:
		_zoom_unsaved = false
		_save_settings()
	menu_open = open
	_apply_volume() # quiet while the car waits
	if open:
		if page != "":
			menu.open(page)
		menu.refresh(_menu_state())
	vr_panel.visible = open and in_vr
	_apply_foveation()
	laser.visible = false
	_show_flat()
	if in_vr and open and not flat_now: # (the flat screen stays where it is, like a monitor)
		place_panel = 3 # the headset pose catches up with a rig change a frame late
	vr_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if open and in_vr else SubViewport.UPDATE_DISABLED
	_show_menu_centre()
	if not open:
		pointer_down = false
	# In VR the desktop mouse moves a cursor on the panel (captured so it
	# doesn't run off the edge of the screen).
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if open and in_vr else Input.MOUSE_MODE_VISIBLE
	if mouse_cursor != null:
		mouse_cursor.visible = false


## The picture behind the menu when there's no session, and always on the headset's flat
## screen, which has no track behind it. On the monitor the track
## behind it is drawn for the first moments (so its shaders are ready), then not.
func _update_menu_picture(delta: float) -> void:
	var on := menu_centre.visible and (in_vr or session_mode == "none" and online == null and not _replaying())
	menu_picture.visible = on
	if on and not in_vr:
		_picture_for += delta
		if _picture_for > 2.0:
			get_viewport().disable_3d = true
	elif _picture_for > 0.0:
		_picture_for = 0.0
		get_viewport().disable_3d = livery_viewer != null or (triple != null and triple.active)


## In front of the player, facing them: the panel at chest height, the flat screen further
## off and larger, about at eye level (in origin space, so it
## follows the chase rig and scales with it). Done after the rig has moved.
func _place_vr_panel() -> void:
	var s := origin.world_scale
	var cam := xr_cam.transform
	var fwd := -cam.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var away := FLAT_AWAY if flat_now else 1.0
	var pos := cam.origin + (fwd * away + Vector3(0, -0.1 if flat_now else -0.2, 0)) * s
	var size := s * (FLAT_WIDE * 1000.0 / FLAT_SIZE.x if flat_now else 1.0)
	vr_panel.transform = Transform3D(Basis.looking_at(-fwd, Vector3.UP, true).scaled(Vector3.ONE * size), pos)
	placed_scale = s
	placed_blind = cam.origin.y < 0.2 * s


## The Livery Viewer (main menu → Liveries) over everything, the menu hidden
## until it closes.
## The livery of the car you're driving: each of them has its own.
const LIVERY_KEYS := {"tc": "livery", "fwd": "frontie_livery", "mtc": "mtc_livery", "f1": "f1_livery", "classic": "classic_livery", "tc5": "tc5_livery", "hatch5": "hatch5_livery", "tour5": "tour5_livery", "lmp12": "lmp12_livery", "gt12": "gt12_livery", "gt12evo": "gt12evo_livery", "lmgt3": "lmgt3_livery", "mini": "mini_livery"}


## Every car's: its id -> the livery's.
func _liveries() -> Dictionary:
	var out := {}
	for car_id: String in LIVERY_KEYS:
		out[car_id] = settings[LIVERY_KEYS[car_id]]
	return out


func _my_livery() -> String:
	return settings[LIVERY_KEYS[CarPhysics.car_of(speed_class)]]


func _open_livery_viewer() -> void:
	if livery_viewer != null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 60
	livery_viewer = LiveryViewer.new()
	livery_viewer.car = CarPhysics.car_of(picked_class if session_mode == "none" else speed_class)
	for car_id: String in LIVERY_KEYS:
		livery_viewer.currents[car_id] = settings[LIVERY_KEYS[car_id]]
	livery_viewer.chosen.connect(func(id: String, for_car: String) -> void: _on_menu_action(LIVERY_KEYS[for_car], id))
	livery_viewer.closed.connect(func() -> void:
		flat_layers.erase(layer)
		layer.queue_free()
		livery_viewer = null
		get_viewport().disable_3d = triple != null and triple.active
		_show_menu_centre()
		menu.refresh(_menu_state()))
	_add_screen(layer, livery_viewer, LiveryViewer.LEAST)
	menu_centre.visible = false
	get_viewport().disable_3d = not in_vr # the viewer covers the hall: don't draw it


func _on_menu_action(what: String, arg) -> void:
	match what:
		"resume":
			_set_menu(false)
		"reset":
			_reset_car()
			_set_menu(false)
		"marshal":
			_ask_marshal()
			_set_menu(false)
		"start":
			from_designer = false
			_start_session(arg)
		"replay":
			_watch_replay(menu.current_page())
		"replay_file":
			_open_replay(str(arg))
		"shared_send":
			_share_replay(arg)
		"shared_watch":
			_watch_shared(arg)
		"shared_setup":
			_save_shared_setup(arg)
		"replay_control":
			_on_replay_request(arg[0], arg[1])
		"restart":
			if not session.is_empty():
				_keep_cast = session_state != "done" # ("Drive again" after the results is a new race)
				_start_session(session)
				_keep_cast = false
		"main_menu":
			if online != null:
				await _leave_room()
				return
			_end_recording()
			session_mode = "none"
			voice.quiet()
			record_track = ""
			_clear_ai()
			ghost_on = false
			from_designer = false
			_reset_car()
			_set_menu(true, "home")
		"prefs":
			settings.single = arg.duplicate()
			picked_class = settings.single.speed_class
			speed_class = CarPhysics.class_on(picked_class, current_track)
			_save_settings()
		"open_file":
			_open_dialog()
		"camera":
			camera_mode = arg
			cam_initialised = false
			menu.refresh(_menu_state())
			if in_vr:
				_set_menu(true) # the rig moved: bring the panel along
		"vr":
			if in_vr:
				_exit_vr()
			elif _xr_ready() and not _runtime_mismatch():
				_apply_vr(true)
				_toast("VR")
			else:
				_restart_in_vr()
		"colour":
			settings.colour = arg if COLOUR_MODES.has(arg) else COLOUR_MODES[(COLOUR_MODES.find(settings.colour) + 1) % COLOUR_MODES.size()]
			_apply_colour()
			_save_settings()
			menu.refresh(_menu_state())
		"quality", "upscaling", "foveation":
			settings[what] = str(arg)
			_apply_quality()
			_save_settings()
			menu.refresh(_menu_state())
		"fullscreen":
			if arg == null or bool(arg) != settings.fullscreen:
				_toggle_fullscreen()
		"resolution":
			settings.resolution = str(arg)
			_apply_fullscreen()
			_save_settings()
			menu.refresh(_menu_state())
		"show_fps":
			settings.show_fps = bool(arg) if arg != null else not settings.show_fps
		"sectors":
			settings.sectors = bool(arg) if arg != null else not settings.sectors
			_save_settings()
			menu.refresh(_menu_state())
		"sectors_at", "hud_size", "controls_at":
			settings[what] = str(arg)
			_size_hud_text()
			_save_settings()
			menu.refresh(_menu_state())
		"help":
			_show_help(bool(arg) if arg != null else not help_shown)
			menu.refresh(_menu_state())
		"controls":
			_show_controls(bool(arg))
			menu.refresh(_menu_state())
		"people":
			settings.people = bool(arg) if arg != null else not settings.people
			_save_settings()
			menu.refresh(_menu_state())
		"triple":
			settings.triple = bool(arg) if arg != null else not settings.triple
			_apply_fullscreen()
			_update_triple()
			_save_settings()
			menu.refresh(_menu_state())
		"auto_update":
			settings.auto_update = bool(arg)
			_save_settings()
		"car_livery": # (from Single player: which car's, and the livery)
			_on_menu_action(LIVERY_KEYS[arg.car], arg.id)
			menu.refresh(_menu_state())
		"liveries":
			_open_livery_viewer()
		"livery", "frontie_livery", "mtc_livery", "f1_livery", "classic_livery", "tc5_livery", "hatch5_livery", "tour5_livery", "lmp12_livery", "gt12_livery", "gt12evo_livery", "lmgt3_livery", "mini_livery":
			settings[what] = str(arg)
			if car_visual != null:
				car_visual.set_livery(_my_livery())
			_save_settings()
		"triple_rostrum":
			settings.triple_rostrum = "track" if arg == "track" else "follow"
			cam_initialised = false
			_save_settings()
		"triple_bezel", "triple_angle", "triple_fov":
			settings[what] = clampf(float(arg), TRIPLE_LIMITS[what][0], TRIPLE_LIMITS[what][1])
			_update_triple()
			_save_settings()
		"line_toggle":
			if arg == null or bool(arg) != settings.line_on:
				_toggle_racing_line(false)
			menu.refresh(_menu_state())
		"line_style":
			var li := RacingLineView.STYLES.find(settings.line_style)
			settings.line_style = arg if RacingLineView.STYLES.has(arg) else RacingLineView.STYLES[(li + 1) % RacingLineView.STYLES.size()]
			_save_settings()
			menu.refresh(_menu_state())
		"bind_key":
			_bind_key(str(arg[0]), int(arg[1]), int(arg[2]))
			menu.refresh(_menu_state())
		"keys_default":
			settings.keys = DEFAULT_KEYS.duplicate(true)
			_save_settings()
			_update_help_text()
			menu.refresh(_menu_state())
		"voice":
			settings.voice = str(arg)
			_apply_volume()
			_save_settings()
			voice.quiet()
			voice.say("2 minutes to the start of Heat 1", true)
			menu.refresh(_menu_state())
		"fuel_reminder": # [which, 0 when or 1 how, the new value]
			var reminder: Array = settings.fuel_reminders[int(arg[0])]
			reminder[int(arg[1])] = str(arg[2])
			_save_settings()
			voice.quiet()
			if reminder[0] != "":
				_fuel_says(Fuel.words(reminder[0]), reminder[1], false)
			menu.refresh(_menu_state())
		"say_laps", "say_best":
			settings[what] = bool(arg)
			_save_settings()
			if arg:
				voice.quiet()
				voice.lap("Fastest lap, 10.28" if what == "say_best" else "10.28")
			menu.refresh(_menu_state())
		"volume":
			var vi := VOLUMES.find(float(settings.volume))
			settings.volume = clampf(float(arg), 0.0, 1.0) if arg != null else VOLUMES[(vi + 1) % VOLUMES.size()]
			_apply_volume()
			_save_settings()
			menu.refresh(_menu_state())
		"vr_scale":
			var i := VR_SCALES.find(float(settings.vr_scale))
			settings.vr_scale = float(arg) if arg != null else VR_SCALES[(i + 1) % VR_SCALES.size()]
			_apply_vr_scale()
			_save_settings()
			menu.refresh(_menu_state())
		"msaa":
			settings.msaa = int(arg) if arg != null and MSAA_LEVELS.has(int(arg)) else MSAA_LEVELS[(MSAA_LEVELS.find(int(settings.msaa)) + 1) % MSAA_LEVELS.size()]
			_apply_msaa()
			_save_settings()
			menu.refresh(_menu_state())
		"vr_runtime":
			# Cycle: system default, then each installed runtime.
			var paths: Array = [""]
			for r in XrRuntimes.available():
				paths.append(r.path)
			var cur := 0
			for k in paths.size():
				if paths[k] != "" and XrRuntimes.same(paths[k], _wanted_runtime()):
					cur = k
			settings.vr_runtime = str(arg) if arg != null else paths[(cur + 1) % paths.size()]
			_save_settings()
			if in_vr and _runtime_mismatch():
				_toast("Restarting on " + _runtime_text())
				_restart_in_vr()
				return
			menu.refresh(_menu_state())
		"vr_drive":
			settings.vr_drive = bool(arg)
			_save_settings()
		"setup":
			var c: String = arg.car if setups.has(arg.get("car")) else speed_class
			setups[c] = CarSetup.for_class(arg, c)
			_derive_setups(c)
			_keep_setup(c)
		"tester_changed":
			_tester_changed()
			if car != null and online == null:
				car.placed = false # stand it at its (perhaps new) height
		"tester_setup":
			_on_menu_action("setup", arg)
			menu.refresh(_menu_state())
		"tester_drive":
			_tester_drive(str(arg))
		"tester_send":
			_tester_send()
		"tester_copy":
			_tester_copy()
		"test_mode":
			_set_test_mode(bool(arg))
		"recentre":
			_recentre()
			_set_menu(true)
		"quit":
			_quit()
		"online_host":
			_set_test_mode(false)
			_host_room(arg)
		"online_change_track":
			_change_room_track(arg)
		"online_join":
			_set_test_mode(false)
			_join_room(arg)
		"online_leave":
			_leave_room()
		"online_lobby":
			if online != null:
				online.back_to_lobby()
		"online_drive":
			_set_menu(false)
		"welcome":
			settings.welcome = int(arg)
			_save_settings()
		"gears_seen":
			settings.gears_news = {}
			_save_settings()
		"tutorial_seen":
			settings.tutorial_seen = arg
			_save_settings()
		"tutorial_drive":
			from_designer = false
			_start_session({"track": tracks[track_index], "mode": "open", "minutes": 5, "speed_class": speed_class})
		"designer":
			if from_designer and from_layouts:
				_open_layout_editor(null)
			else:
				_open_designer()
		"layout":
			_open_layout_editor(arg)


# --- Track designer ------------------------------------------------------------------------

func _open_designer() -> void:
	if designer == null:
		designer = Designer.new()
		var t: Theme = menu.theme.duplicate()
		t.default_font_size = 16
		designer.theme = t
		designer.client = client
		designer.request.connect(_on_designer_request)
		var layer := CanvasLayer.new()
		layer.layer = 6
		_add_screen(layer, designer, Designer.LEAST)
	if session_mode != "none": # back from driving the layout
		session_mode = "none"
		_reset_car()
	from_designer = false
	designer_open = true
	designer.visible = true
	designer.show_dialogs_inside(in_vr)
	_set_menu(true) # holds the car; the designer covers the screen


func _on_designer_request(what: String, arg) -> void:
	match what:
		"close":
			designer_open = false
			designer.visible = false
			_set_menu(true, "" if menu.current_page() == "tutorial" else "home")
		"drive":
			designer_open = false
			designer.visible = false
			_start_session({"track": arg, "mode": "open", "minutes": 5, "speed_class": speed_class})
			from_designer = true
			from_layouts = false
		"tracks_changed":
			menu._single.clear_online()


# --- Outdoor layouts --------------------------------------------------------------------------

## arg: {track, mine, from_page} to open, or null to go back to the one being worked on.
func _open_layout_editor(arg) -> void:
	if layout_editor == null:
		if arg == null:
			return
		layout_editor = LayoutEditor.new()
		layout_editor.visible = false
		var t: Theme = menu.theme.duplicate()
		t.default_font_size = 17
		layout_editor.theme = t
		layout_editor.client = client
		layout_editor.request.connect(_on_layout_request)
		var layer := CanvasLayer.new()
		layer.layer = 6
		_add_screen(layer, layout_editor, LayoutEditor.LEAST)
	if session_mode != "none": # back from driving it
		session_mode = "none"
		_reset_car()
	layout_editor.visible = true # (first: it may ask about unsaved changes)
	if arg != null:
		layouts_from_page = bool(arg.get("from_page", false))
		layout_editor.open_after_check(arg.track, bool(arg.get("mine", false)))
	from_designer = false
	designer_open = true
	_set_menu(true)


func _on_layout_request(what: String, arg) -> void:
	match what:
		"close":
			designer_open = false
			layout_editor.visible = false
			if layouts_from_page:
				_set_menu(true, "layouts")
				return
			if str(arg) != "":
				menu._single.show_layout(str(arg))
			_set_menu(true, "single")
		"drive":
			designer_open = false
			layout_editor.visible = false
			_start_session({"track": arg, "mode": "open", "minutes": 5, "speed_class": picked_class})
			from_designer = true
			from_layouts = true
		"changed":
			menu.layouts_changed()


## Designs saved by the designer, as tracks (listed under "My designs").
func _design_tracks() -> Array:
	var out: Array = []
	for d in DesignStore.list():
		var t = TrackLoader.normalise(d.data)
		if t != null and not t.pieces.is_empty():
			if t.name == "":
				t.name = "Untitled design"
			t["design"] = d.id
			out.append(t)
	return out


## VR: a laser from the controller; where it meets the panel becomes the mouse,
## the trigger clicks and the thumbstick scrolls.
func _update_vr_pointer() -> void:
	var ctrl: XRController3D = right_ctrl if right_ctrl.get_is_active() else left_ctrl
	if not ctrl.get_is_active():
		laser.visible = false
		return
	var from := ctrl.global_position
	var dir := -ctrl.global_basis.z.normalized()
	var panel := vr_panel.global_transform
	var normal := panel.basis.z.normalized()
	var denom := dir.dot(normal)
	var hit := false
	var pixel := Vector2.ZERO
	var length := (FLAT_AWAY + 0.5 if flat_now else 2.0) * origin.world_scale
	if absf(denom) > 1e-4:
		var t := (panel.origin - from).dot(normal) / denom
		if t > 0.0:
			var local := panel.affine_inverse() * (from + dir * t)
			var px := Vector2(vr_viewport.size)
			var half: Vector2 = px / 2000.0
			if absf(local.x) <= half.x and absf(local.y) <= half.y:
				hit = true
				length = t
				pixel = Vector2((local.x / half.x + 1.0) * 0.5 * px.x, (1.0 - local.y / half.y) * 0.5 * px.y)
	laser.visible = true
	var s := origin.world_scale
	laser.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP).scaled(Vector3(s, s, length)), from + dir * length * 0.5)
	if not hit or Time.get_ticks_msec() - mouse_used_ms < 1500:
		return # the mouse was used just now: leave the cursor where it is
	mouse_cursor.visible = false
	var motion := InputEventMouseMotion.new()
	motion.position = pixel
	motion.global_position = pixel
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if pointer_down else 0
	motion.relative = pixel - laser_px if laser_px.x >= 0.0 else Vector2.ZERO # (turning the car in the Livery Viewer)
	laser_px = pixel
	vr_viewport.push_input(motion)
	var down := ctrl.get_float(&"trigger") > 0.6
	if down != pointer_down:
		pointer_down = down
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = pixel
		click.global_position = pixel
		vr_viewport.push_input(click)
	var stick_y := ctrl.get_vector2(&"primary").y
	if absf(stick_y) > 0.5 and Engine.get_process_frames() % 6 == 0:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_UP if stick_y > 0.0 else MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		wheel.position = pixel
		wheel.global_position = pixel
		vr_viewport.push_input(wheel)


# --- Tracks ---------------------------------------------------------------------

func _open_track_file(path: String, index := 0) -> void:
	var list := TrackLoader.load_file(path)
	if list.is_empty():
		_toast("No track in %s" % path.get_file())
		if tracks.is_empty():
			list = TrackLoader.load_file("res://tracks/sample.json")
		else:
			return
	tracks = list
	track_path = path
	track_index = clampi(index, 0, tracks.size() - 1)
	_build_world(tracks[track_index])


func _build_world(track: Dictionary) -> void:
	speed_class = CarPhysics.class_on(speed_class, track)
	_clear_replay()
	current_track = track
	watch_at = 0
	watch_spots = []
	watch_places = ["Rostrum"]
	remotes.clear() # their cars go with the old world
	_join_field_thread()
	if world != null:
		world.queue_free()
	grass = null
	dust = null
	marks = null
	scuffs = null
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	if str(track.get("outdoor", "")) != "":
		outdoor = OutdoorTrack.open(str(track.outdoor))
		if outdoor != null:
			if track.get("layout") is Dictionary:
				outdoor = outdoor.with_layout(track.layout)
			_build_outdoor_world(track)
			return
		_toast("Couldn't load %s" % track.name)
	outdoor = null
	club_board = null
	race_lights = null
	gantry_lights = null
	_set_outdoor_look(false)
	rostrum_deck = HallKind.deck(HallKind.normalise(track.get("hall")), RostrumStand.normalise(track.get("rostrumHeight")))
	rostrum_eye_raise = 0.0

	track_length = track.trackLength
	track_width = track.trackWidth
	rostrum_side = track.rostrum
	built = TrackGeometry.build_track(track.pieces, track_length, track_width, track.directionArrow, track.get("hallMargins"), rostrum_side, track.get("startLine"), track.get("gridPositions"), track.get("pitTables", []), HallKind.normalise(track.get("hall")), track.get("hallBoards"))
	colliders = TrackColliders.new(built.segments, built.circles, built.bumps(), built.strips)

	# Distance to the nearest barrier everywhere, for the marshal (on a thread).
	field = LaneLine.new()
	gates = LapGates.new() # (until this track's are ready, laps aren't checked)
	# Then the racing line, and the rubber it lays on the carpet.
	field_thread = Thread.new()
	field_thread.start(_build_field_and_line.bind(built, track_length, track_width, Rect2(0, 0, track_length, track_width)))

	var builder := HallBuilder.new()
	builder.build(world, built, track_length, track_width, rostrum_side, track.get("hallMargins"), track.get("pitTables", []), rostrum_deck, HallKind.normalise(track.get("hall")), track.get("hallTurned") == true)
	carpet_material = builder.carpet_material
	placement = builder.rostrum
	marks = TyreMarks.new()
	world.add_child(marks)
	marks.setup(null, null)
	marks.set_level(settings.quality, in_vr)
	_add_scuffs()
	var hb: Dictionary = builder.bounds
	var points := ViewPoints.normalise(track.get("viewPoints"))
	watch_places.append_array(ViewPoints.labels(points))
	watch_spots = points.map(func(p) -> Dictionary: return ViewPoints.fit(p, hb, placement, TrackGeometry.STEPS_RUN))

	# One overhead light stands in for all the lamps on the cars and for soft
	# shadows under them; the light on the hall itself is baked (hall_light.gd).
	var span := maxf(track_length, track_width)
	var light_pos := Vector3(track_length / 2 + 1.6, 12, track_width / 2 + 2.4)
	sun.transform = Transform3D.IDENTITY
	sun.position = light_pos
	sun.look_at(Vector3(track_length / 2, 0, track_width / 2), Vector3(0, 0, -1))
	sun.directional_shadow_max_distance = span * 1.5 + 12.0

	# Reflections and ambient light from the hall itself.
	probe = ReflectionProbe.new()
	var hall_w: float = hb.maxX - hb.minX
	var hall_d: float = hb.maxZ - hb.minZ
	probe.size = Vector3(hall_w, hb.height, hall_d)
	probe.position = Vector3((hb.minX + hb.maxX) / 2, hb.height / 2, (hb.minZ + hb.maxZ) / 2)
	probe.origin_offset = Vector3(0, 1.2 - hb.height / 2, 0)
	probe.box_projection = true
	probe.interior = true
	probe.intensity = 1.3
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	world.add_child(probe)

	car_visual = CarVisual.new()
	car_visual.hi_detail = _own_car_detailed()
	car_visual.livery = _my_livery()
	car_visual.car = CarPhysics.car_of(speed_class)
	world.add_child(car_visual)

	# The race information board and the TV, on the walls the track wants them.
	info_board = null
	race_tv = null
	var spots := HallBoards.place(track.get("hallBoards"), rostrum_side, hb, builder.wall_clear)
	for key in spots:
		var spot: Dictionary = spots[key]
		var b: Node3D
		if key == "info":
			info_board = InfoBoard.new()
			b = info_board
		else:
			race_tv = RaceTv.new()
			b = race_tv
		world.add_child(b)
		b.build()
		# On a bracket, clear of the steel columns and whatever else sticks out.
		var deep := 0.16
		b.rotation.y = PI / 2.0 - spot.facing
		b.position = Vector3(spot.x + cos(spot.facing) * deep, HallBoards.CENTRE, spot.y + sin(spot.facing) * deep)
		var bracket := MeshInstance3D.new()
		var arm := BoxMesh.new()
		arm.size = Vector3(0.5, 0.5, deep)
		bracket.mesh = arm
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color(0.03, 0.03, 0.035)
		steel.roughness = 0.5
		bracket.material_override = steel
		bracket.position.z = -deep / 2.0
		b.add_child(bracket)
		for mi: GeometryInstance3D in b.find_children("*", "GeometryInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # (the key light isn't really overhead)
	# The timing board in a corner, if the track has one, facing the drivers.
	timing_board = null
	var corner := HallBoards.corner_spot(track.get("hallBoards"), rostrum_side, HallBoards.corner_bounds(HallKind.normalise(track.get("hall")), hb, track_length, track_width), Vector2(placement.x, placement.y))
	if not corner.is_empty():
		timing_board = TimingBoard.new()
		world.add_child(timing_board)
		timing_board.build()
		timing_board.position = Vector3(corner.x, 0, corner.y)
		timing_board.rotation.y = PI / 2.0 - corner.facing
	boards_timer = 0.0

	# Soft contact shadows on the floor and carpet from everything standing
	# on them, baked on the GPU over the next few dozen frames.
	var bake := GroundBake.new()
	world.add_child(bake)
	var ground: Array[MeshInstance3D] = builder.ground
	bake.finished.connect(func(tex: Texture2D) -> void: _apply_ground_occlusion(ground, tex, hb))
	bake.bake([builder.hall, timing_board] if timing_board != null else [builder.hall], hb)

	var f: float = placement.facing
	rostrum_middle = Vector3(placement.x + cos(f) * 0.45, rostrum_deck + 1.7, placement.y + sin(f) * 0.45)
	_take_place(true)
	people = People.new()
	world.add_child(people)
	people.setup(placement, rostrum_deck, false, People.hall_spots(watch_spots, hb, placement, builder, track_length, track_width))

	laps = 0
	last_lap = null
	best_lap = null
	sectors.forget()
	_reset_car()
	_toast(track.name if track.name != "" else track_path.get_file())


## The baked occlusion texture covers the hall bounds (u along x, v along z);
## it is mapped onto the floor and carpet in world space.
func _apply_ground_occlusion(ground: Array[MeshInstance3D], tex: Texture2D, b: Dictionary) -> void:
	var size_x: float = b.maxX - b.minX
	var size_z: float = b.maxZ - b.minZ
	for mi in ground:
		if not is_instance_valid(mi):
			return
		var sm := mi.material_override as ShaderMaterial
		sm.set_shader_parameter("ao_tex", tex)
		sm.set_shader_parameter("ao_rect", Vector4(b.minX, b.minZ, size_x, size_z))


## The barrier scuffs, for the track's colliders.
func _add_scuffs() -> void:
	scuffs = BarrierScuffs.new()
	world.add_child(scuffs)
	scuffs.setup(colliders, _ground_height)
	scuffs.set_level(settings.quality, in_vr)


## Ground height under x, y: an outdoor track's terrain, else the hall floor.
func _ground_height(x: float, y: float) -> float:
	return outdoor.terrain.height_at(x, y) if outdoor != null else 0.0


## An outdoor track (see OutdoorTrack): its scenery, the ground the cars drive
## on, its fences as colliders, and the field and racing line it ships with.
func _build_outdoor_world(track: Dictionary) -> void:
	track_length = track.trackLength
	track_width = track.trackWidth
	rostrum_side = "bottom"
	built = outdoor.built()
	colliders = TrackColliders.new(built.segments, built.circles, PackedFloat64Array())
	colliders.terrain = outdoor.terrain
	field = outdoor.lane_field()
	gates = LapGates.new()
	carpet_material = null
	_wear_image = null
	# The racing line (for the computer drivers and the line on the track).
	field_thread = Thread.new()
	field_thread.start(_build_outdoor_line.bind(built))

	pits = Pits.open(outdoor)
	var scenery: Node3D = outdoor.scene()
	world.add_child(scenery)
	var laid = outdoor.layout_barriers(scenery)
	if laid != null:
		world.add_child(laid)
	var paint: MeshInstance3D = outdoor.start_marks()
	if paint != null:
		world.add_child(paint)
	var drums: MeshInstance3D = outdoor.drums(scenery)
	if drums != null:
		world.add_child(drums)
	# Kit on the pit tables.
	var clutter = PitClutter.new()
	clutter.add_scenery_tables(scenery)
	clutter.finish()
	world.add_child(clutter)
	grass = GrassTufts.new()
	world.add_child(grass)
	grass.set_level(settings.quality, in_vr)
	grass.build(outdoor.dir, field)
	dust = CarDust.new()
	world.add_child(dust)
	dust.setup(outdoor.dir, outdoor.terrain, field)
	dust.set_level(settings.quality, in_vr)
	marks = TyreMarks.new()
	world.add_child(marks)
	marks.setup(GroundKind.new(outdoor.dir, field), outdoor.terrain)
	marks.set_level(settings.quality, in_vr)
	_add_scuffs()
	var drawn := DrawnGround.new(outdoor.dir)
	world.add_child(drawn)
	pit_box = pits.build(outdoor.terrain, drawn) if pits != null else null
	if pit_box != null:
		world.add_child(pit_box)
	_set_outdoor_look(true)
	sun.transform = Transform3D.IDENTITY
	sun.position = Vector3(track_length / 2, 30, track_width / 2)
	# Afternoon sun from the south-west, as in the renders.
	sun.rotation = Vector3(deg_to_rad(-38), deg_to_rad(215 - 90), 0)
	sun.directional_shadow_max_distance = 90.0

	car_visual = CarVisual.new()
	car_visual.hi_detail = _own_car_detailed()
	car_visual.livery = _my_livery()
	car_visual.car = CarPhysics.car_of(speed_class)
	world.add_child(car_visual)

	placement = outdoor.rostrum()
	rostrum_deck = float(placement.deck)
	rostrum_eye_raise = float(placement.get("eye_raise", 0.0))
	var f: float = placement.facing
	# Right up to the front opening (its inside face is 0.85 m ahead of the
	# placement): further back, the hut's end wall and roof fill the edges.
	rostrum_middle = Vector3(placement.x + cos(f) * 0.75, rostrum_deck + rostrum_eye_raise + 1.7, placement.y + sin(f) * 0.75)
	_take_place(true)
	people = People.new()
	world.add_child(people)
	people.setup(placement, rostrum_deck + rostrum_eye_raise, true, People.outdoor_spots(outdoor.dir, field, outdoor.terrain))

	# The club's own scoreboard (on race control) instead of the hall's boards,
	# and the race lights box across the track from the rostrum.
	info_board = null
	race_tv = null
	timing_board = null
	club_board = null
	race_lights = null
	gantry_lights = null
	progress_log = {}
	var sb = outdoor.meta.get("scoreboard")
	if sb is Dictionary:
		club_board = TibshelfBoard.new()
		world.add_child(club_board)
		club_board.build(Vector2(float(sb.size[0]), float(sb.size[1])), sb.get("club_lines", []), str(sb.get("style", "")))
		var sf := float(sb.facing)
		club_board.position = Vector3(float(sb.pos[0]), _ground_height(float(sb.pos[0]), float(sb.pos[1])) + float(sb.height), float(sb.pos[1]))
		club_board.rotation.y = atan2(cos(sf), sin(sf))
		club_board.translate_object_local(Vector3(0, 0, 0.005))
	# The hall's race information board and TV, where the track has them.
	var boards = outdoor.meta.get("boards")
	if boards is Dictionary:
		for key in boards:
			var spot: Dictionary = boards[key]
			var b: Node3D
			if key == "info":
				info_board = InfoBoard.new()
				b = info_board
			else:
				race_tv = RaceTv.new()
				b = race_tv
			world.add_child(b)
			b.build()
			var bf := float(spot.facing)
			b.position = Vector3(float(spot.pos[0]), float(spot.height), float(spot.pos[1]))
			b.rotation.y = atan2(cos(bf), sin(bf))
			b.scale = Vector3.ONE * float(spot.get("scale", 1.0)) # (a bigger one, to read from further off)
		boards_timer = 0.0
	var lt = outdoor.meta.get("lights")
	if lt is Dictionary:
		race_lights = RaceLights.new()
		world.add_child(race_lights)
		race_lights.build()
		var lf := float(lt.facing)
		race_lights.position = Vector3(float(lt.pos[0]), _ground_height(float(lt.pos[0]), float(lt.pos[1])) + float(lt.get("height", 0.0)), float(lt.pos[1]))
		race_lights.rotation.y = atan2(cos(lf), sin(lf))
	# the start gantry's lights work the same way
	var gl = outdoor.meta.get("gantry_lights")
	if gl is Dictionary:
		gantry_lights = RaceLights.new()
		world.add_child(gantry_lights)
		gantry_lights.build_panel(Vector2(float(gl.size[0]), float(gl.size[1])))
		var gf := float(gl.facing)
		gantry_lights.position = Vector3(float(gl.pos[0]), float(gl.height), float(gl.pos[1]))
		gantry_lights.rotation.y = atan2(cos(gf), sin(gf))

	laps = 0
	last_lap = null
	best_lap = null
	sectors.forget()
	_reset_car()
	_toast(track.name)


func _build_outdoor_line(b) -> void:
	var line := Ai.RacingLine.new()
	var t0 := Time.get_ticks_msec()
	# Worked out beforehand (tools/make_racing_lines.gd) for the track and its club's
	# other layouts; for a player's own layout, kept from last time (it takes some seconds).
	var file := OutdoorDriver.line_file(outdoor)
	var kept := ""
	if outdoor._layout != null:
		kept = "user://line_%s%s.json" % [outdoor._layout.track, "_reverse" if outdoor._layout.reverse else ""]
	if not line.load_ready(file, field, b) and not (kept != "" and line.load_ready(kept, field, b)):
		OutdoorDriver.build_line(line, field, b, outdoor.terrain)
		if line.ok and kept != "":
			line.save(kept, field, b)
	if line.ok:
		line.set_terrain(outdoor.terrain)
	_make_gates(line, b, true)
	print("Racing line: %s, %d points in %d ms" % ["ok" if line.ok else "none", line.points.size(), Time.get_ticks_msec() - t0])
	ai_line = line
	ai_line_built = b


## Outdoors: open sky and stronger, cooler fill; back to the hall's otherwise.
func _set_outdoor_look(on: bool) -> void:
	if _hall_sky == null:
		_hall_sky = env.sky
	if on:
		if _outdoor_sky == null:
			_outdoor_sky = Sky.new()
			var m := ProceduralSkyMaterial.new()
			# A bright day under thin high cloud: a paler, hazier blue, so the
			# fill it gives is brighter and less blue and shade stays readable.
			m.sky_top_color = Color(0.42, 0.58, 0.80)
			m.sky_horizon_color = Color(0.78, 0.83, 0.88)
			m.ground_horizon_color = Color(0.45, 0.50, 0.42)
			m.ground_bottom_color = Color(0.20, 0.24, 0.16)
			m.sun_angle_max = 20.0
			_outdoor_sky.sky_material = m
		env.sky = _outdoor_sky
		env.background_mode = Environment.BG_SKY
		env.ambient_light_energy = 1.3
		env.ssao_radius = 1.0
		sun.light_energy = 1.45
		sun.light_color = Color8(0xff, 0xf3, 0xe0)
		sun.shadow_opacity = 0.7   # haze scatters light into the shade
		sun.shadow_blur = 1.5
		sun.light_specular = 1.0
	else:
		env.sky = _hall_sky
		env.background_mode = Environment.BG_COLOR
		env.ambient_light_energy = 1.0
		env.ssao_radius = 0.6
		sun.light_energy = 0.75
		sun.light_color = Color8(0xff, 0xf9, 0xf2)
		sun.shadow_opacity = 0.75 # light still gets in from the other lamps
		sun.shadow_blur = 4.0
		sun.light_specular = 0.3 # the lamps' real reflections are in the probe


## On the field thread: the marshal's distance field, then (with a start
## line) the racing line and the carpet rubber along it.
func _build_field_and_line(b, length: float, width: float, carpet: Rect2) -> void:
	field.build(b.edges(), b.circles, length, width)
	if not b.has_start_line:
		return
	var line := Ai.RacingLine.new()
	line.build(field, b)
	_make_gates(line, b, false)
	ai_line = line
	ai_line_built = b
	_wear_image = CarpetWear.bake(line, carpet)


## On that thread too, before the line's there to be seen.
func _make_gates(line, b, outdoors: bool) -> void:
	var g := LapGates.new()
	g.build(line, field, b, outdoors)
	_gates_made = [b, g]


## This track's gates, taken up as soon as they're ready: they may come a moment into a lap.
func _take_gates() -> void:
	var made = _gates_made
	if made == null:
		return
	_gates_made = null
	if made[0] != built:
		return
	gates = made[1]
	if outdoor != null:
		gates.add_pit_lane(pits, built)
	if lap_start != null:
		gates.begin_at(Vector2(car.x, car.y))
		sectors.join(gates.sectors())


func _join_field_thread() -> void:
	if field_thread != null and field_thread.is_started():
		field_thread.wait_to_finish()
	field_thread = null
	if _wear_image != null and carpet_material != null:
		carpet_material.set_shader_parameter("groove_tex", ImageTexture.create_from_image(_wear_image))
		carpet_material.set_shader_parameter("groove_rect", _rect_vec(Rect2(0, 0, track_length, track_width)))
		carpet_material.set_shader_parameter("groove_strength", 1.0)
	_wear_image = null


static func _rect_vec(r: Rect2) -> Vector4:
	return Vector4(r.position.x, r.position.y, r.size.x, r.size.y)


# --- Car ------------------------------------------------------------------------

## A car standing on the ground there. The first physics step sets it down too,
## but until then (on the grid, or with the menu open) it's drawn where it is now,
## and the ground isn't at height 0 everywhere (Cotswold's start is 40 cm down).
func _new_car(x: float, y: float, heading: float) -> CarPhysics.State:
	var c := CarPhysics.create_state(x, y, heading)
	if outdoor != null:
		CarPhysics.find_ground(c, outdoor.terrain, _own_part())
	CarPhysics.place(c, _own_part())
	c.placed = false # (its setup may change before the start)
	return c


func _reset_car() -> void:
	car = _new_car(built.start_x, built.start_y, built.start_heading)
	# Outdoors, practice starts in the pit lane (races from the grid).
	if outdoor != null and session_mode != "race" and outdoor.meta.get("pit_start") is Dictionary:
		var ps: Dictionary = outdoor.meta.pit_start
		car = _new_car(float(ps.pos[0]), float(ps.pos[1]), float(ps.heading))
	prev_x = car.x
	prev_y = car.y
	prev_heading = car.heading
	lap_start = null
	lap_valid = true
	gates.begin()
	sectors.begin(-INF)
	trail.clear()
	previous_side = _line_side(car.x, car.y) if built.has_start_line else 0.0
	cam_initialised = false


## R / reset button: in a race it puts the car back where it is (a marshal), not on the grid.
func _reset_pressed() -> void:
	if race.active and race.watching:
		return
	if race.active:
		if RoomConnection.now_ms() >= race.release_at:
			_ask_marshal()
		return
	if session_mode == "race":
		if session_state == "running":
			_ask_marshal()
		return
	_reset_car()
	battery = null # (practice: a fresh one)
	if fuel != null: # (practice: filled up too)
		if online != null:
			_room_tank(true)
		else:
			_fresh_tank(fuel_minutes)
	_toast("Reset")


## The marshal button. Once the car's been put back, it does nothing more until the car's been driven (or knocked) from there.
func _ask_marshal() -> void:
	if put_down != null and Vector2(car.x - put_down.x, car.y - put_down.y).length() < 0.05 and absf(angle_difference(put_down.z, car.heading)) < 0.1 \
			and (car.throttle < 0.05 or sim_time - put_at < 0.5):
		return
	_marshal()
	put_down = Vector3(car.x, car.y, car.heading)
	put_at = sim_time


func _marshal() -> void:
	if race.active and RoomConnection.now_ms() < race.release_at:
		return
	if fuel_lift > 0.0:
		return # (it's on the stand already)
	_join_field_thread() # the distance field must be finished
	var travel = null
	for p in trail:
		if sim_time - p[0] <= 1.5:
			travel = [car.x - p[1], car.y - p[2]]
			break
	# Facing the way the track goes, towards the racing line.
	var line = ai_line if ai_line != null and ai_line_built == built and ai_line.ok else null
	var pose := field.marshal_pose(car.x, car.y, car.heading, travel) if line == null else field.marshal_to_line(car.x, car.y, car.heading, line.points, outdoor == null)
	# Over a barrier, or round the back of one: back to the last mini-sector it finished.
	_take_gates()
	var back = gates.back_to(Vector2(pose.x, pose.y), field) if lap_start != null else null
	if back != null:
		pose = back
		gates.cut = false
	elif lap_start != null:
		gates.put_at(Vector2(pose.x, pose.y))
	car = _new_car(pose.x, pose.y, pose.heading)
	trail.clear()
	# Being put back on the track doesn't count as crossing the line.
	if built.has_start_line:
		previous_side = _line_side(car.x, car.y)
	cam_initialised = false
	_toast("Marshal" if back == null else "Marshal: back to where you left the track")


## In a room: ready for the next race, or not after all.
func _say_ready(toggle := true) -> void:
	if online == null or not online.asks_ready() or (online.self_ready() and not toggle):
		return
	online.set_ready(not online.self_ready())
	_toast("You're ready" if online == null or online.self_ready() or online.phase == "countdown" else "Not ready")


func _cycle_camera() -> void:
	if _replaying():
		_switch_place(1)
		return
	var list: Array = VR_CAMERAS if in_vr else DESKTOP_CAMERAS
	var i := list.find(camera_mode)
	camera_mode = list[(i + 1) % list.size()]
	cam_initialised = false
	_toast(CAMERA_LABELS[camera_mode])


# --- Main loop --------------------------------------------------------------------

func _process(delta: float) -> void:
	_update_menu_picture(delta)
	# Pick up the distance field (and carpet rubber) when the thread is done.
	if field_thread != null and field_thread.is_started() and not field_thread.is_alive():
		_join_field_thread()
	_update_fps(delta)
	if built == null or car == null:
		return
	var dt := minf(0.05, maxf(0.0, delta))
	var input := _read_input(dt)
	if _replaying():
		_play_replay(dt)
		_update_view(dt, delta, 0.0)
		return

	car.impact = 0.0
	if online != null:
		online.tick(delta)
	_update_session(dt)
	if not test_input.is_empty():
		input = test_input
		_sticks = input
	_grid_hold = _update_race()
	if _grid_hold:
		input = [0.0, 1.0, input[2]] # held on the grid until the lights go out
	var out_now: bool = online != null and not race.active and not online.can_drive(online.self_id)
	if out_now != sidelined:
		sidelined = out_now
		if not sidelined and online != null and not race.active:
			_reset_car() # on the track again
		cam_initialised = false
	if sidelined:
		_follow_leader()
	# Nobody should miss that the race is being held up, headset on or not.
	var waiting := online != null and online.wait_text() != ""
	if waiting != _was_waiting:
		_was_waiting = waiting
		if waiting:
			var count: int = online.not_ready().size()
			voice.say("The start is on hold. %d driver%s not ready" % [count, " is" if count == 1 else "s are"])
	_announce()
	room_drivers.step(dt, remote_people)
	_update_remotes()
	# The driving HUD only while driving (not behind the main menu).
	var driving := session_mode != "none"
	replay_panel.visible = false
	hud.visible = driving and in_vr
	race_hud.visible = driving and not in_vr and not menu_open
	help_label.visible = driving and help_shown
	vr_hud.visible = driving and in_vr
	# The car waits while the menu is open, and on the grid until "GO".
	# Online the race goes on while the menu is open (the car just coasts).
	var watching: bool = (race.active and race.watching) or sidelined
	var show_sticks: bool = settings.controls and driving and not menu_open and not watching
	controls.visible = show_sticks and not in_vr
	vr_controls.visible = show_sticks and in_vr
	if controls.visible:
		controls.show_controls(_sticks)
		_place_controls()
	elif vr_controls.visible:
		ControlsOverlay.show_in_headset(vr_controls, _sticks)
	var held := (menu_open and online == null) or session_state == "countdown" or session_mode == "none" or watching
	accumulator = 0.0 if held else accumulator + dt
	if menu_open and in_vr:
		_update_vr_pointer()
	var own := _own_car()
	while accumulator >= PHYSICS_DT:
		prev_x = car.x
		prev_y = car.y
		prev_heading = car.heading
		prev_origin = CarPhysics.view_origin(car)
		prev_quat = CarPhysics.view_quat(car)
		if fuel_lift > 0.0: # (being refuelled: in the mechanic's hands, not on the track)
			sim_time += PHYSICS_DT
			_step_refuel(input[0])
			if not ai_cars.is_empty():
				_step_ai(PHYSICS_DT)
				_check_race_over()
			_collide_cars()
			accumulator -= PHYSICS_DT
			continue
		var gas: float = input[0] if fuel == null else fuel.feed(input[0], PHYSICS_DT)
		car.charge = _charge(own)
		CarPhysics.step_car(car, gas, input[1], input[2], speed_class, PHYSICS_DT, colliders, own)
		if not CarPhysics.is_sane(car) and own == derived: # (before the battery, the laps or the views take anything from it)
			push_error("The car's sums ran away at %.2f, %.2f: put back where it was" % [prev_x, prev_y])
			car = _new_car(prev_x, prev_y, prev_heading)
			_marshal()
			accumulator = 0.0
			break
		if CarPhysics.update_tipped(car, PHYSICS_DT):
			_marshal()
		sim_time += PHYSICS_DT
		_update_laps()
		if fuel != null:
			_step_fuel(input[0])
		_step_battery(own)
		if ghost_on and lap_start != null:
			ghost.record(sim_time - lap_start, car.x, car.y, car.heading, car.steer)
		if not ai_cars.is_empty():
			_step_ai(PHYSICS_DT)
			_check_race_over()
		_collide_cars()
		accumulator -= PHYSICS_DT
	if trail.is_empty() or sim_time - trail[trail.size() - 1][0] >= 0.05:
		trail.append([sim_time, car.x, car.y])
	while not trail.is_empty() and sim_time - trail[0][0] > 2.0:
		trail.pop_front()
	if online != null:
		online.announcing(voice.busy())
		online.update_event()
		online.speed_class = speed_class
		online.car = CarPhysics.car_of(speed_class)
		var ahead := CarPhysics.ahead_of(speed_class, derived)
		online.update({"x": car.x + cos(car.heading) * ahead, "y": car.y + sin(car.heading) * ahead, "heading": car.heading, "vx": car.vx, "vy": car.vy,
			"yawRate": car.yawRate, "steer": car.steer, "wheelSpin": car.wheelSpin, "z": car.z, "roll": car.roll, "pitch": car.pitch},
			{"laps": laps if race.active else 0, "lastCross": race.last_cross if race.active else -1.0})

	# Where the car is drawn: between the last two physics steps, matching the
	# moment the frame is shown.
	if own != derived and not is_finite(car.x + car.y + car.z + car.vx + car.vy + car.vz + car.yawRate + car.qw):
		car = CarPhysics.create_state(0.0, 0.0, 0.0)
		trail.clear()
		accumulator = 0.0
		_reset_car()
		prev_x = car.x
		prev_y = car.y
		prev_heading = car.heading
		prev_origin = CarPhysics.view_origin(car)
		prev_quat = CarPhysics.view_quat(car)
		_toast("Those test settings threw the car off: it's been reset")
	var alpha := accumulator / PHYSICS_DT
	var jumped := Vector2(car.x - prev_x, car.y - prev_y).length() > 0.1 # reset/marshal
	view_x = car.x if jumped else prev_x + (car.x - prev_x) * alpha
	view_y = car.y if jumped else prev_y + (car.y - prev_y) * alpha
	view_heading = car.heading if jumped else prev_heading + (car.heading - prev_heading) * alpha
	if car_visual != null:
		car_visual.set_car(CarPhysics.car_of(speed_class))
		if car_visual.asked_livery() != _my_livery():
			car_visual.set_livery(_my_livery())
		if (speed_class in CarSetup.BIG or speed_class == "mtc") and not is_equal_approx(car_visual.wheelbase, _own_wheelbase()):
			car_visual.set_wheelbase(_own_wheelbase())
		car_visual.visible = not watching
		# The body as the physics has it: pitch, roll, airborne, upside down.
		var origin := CarPhysics.view_origin(car)
		var quat := CarPhysics.view_quat(car)
		# Snap after a reset or marshal (or before the first step).
		var snap := jumped or prev_origin.distance_to(origin) > 0.1 or prev_quat.dot(quat) ** 2 < 0.5
		car_visual.position = origin if snap else prev_origin.lerp(origin, alpha)
		car_visual.quaternion = quat if snap else prev_quat.slerp(quat, alpha)
		# (its weight may not be where the model has it)
		car_visual.position += car_visual.basis.x * (_own_part().shift - derived.of(CarPhysics.car_of(speed_class)).shift)
		car_visual.pose_wheels(car.steer, car.wheelSpin, car.travel)
	_draw_ghost_and_ai(alpha)
	_update_racing_line()
	_rec_input = input
	_record(dt)
	_update_view(dt, delta, input[1])


## The cameras, sound, boards and displays, driving or watching a replay.
func _update_view(dt: float, delta: float, brake: float) -> void:
	_update_camera(dt)
	_update_triple()
	_boost_far_cars()
	_update_dust(dt)
	_update_people(dt)
	if audio != null and _replaying():
		_replay_sound(dt)
	elif audio != null:
		var top_speed := float(CarPhysics.SPEED_CLASSES[speed_class].maxSpeed) * _own_part().maxSpeedFactor
		audio.wheel_radius = _own_part().wheel_back
		audio.engine_runs = fuel == null or not fuel.out()
		audio.update(car, Vector3(view_x, car.z, view_y), top_speed, CarSetup.ratio_of(setup, speed_class), brake, dt, _engine(car, top_speed))
	if info_board != null or race_tv != null or timing_board != null:
		boards_timer -= dt
		if boards_timer <= 0.0:
			boards_timer = 0.1
			_update_boards()
	if club_board != null or race_lights != null or gantry_lights != null:
		club_board_timer -= dt
		if club_board_timer <= 0.0:
			club_board_timer = 0.2
			_update_club_board()
	if place_panel == 0 and in_vr and menu_open and placed_scale > 0.0:
		# The rig's size changed under it, or it was put up at floor level as the headset started.
		if not is_equal_approx(placed_scale, origin.world_scale) or placed_blind and xr_cam.position.y >= 0.2 * origin.world_scale:
			place_panel = 1
	if place_panel > 0:
		place_panel -= 1
		_place_vr_panel()

	hud_timer += dt
	if hud_timer > 0.1:
		hud_timer = 0.0
		_update_hud()
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_label.text = ""


# --- Input -------------------------------------------------------------------------

## VR menu: the desktop mouse drives a cursor on the panel.
func _input(event: InputEvent) -> void:
	# F11 anywhere (menus, driving, the designer).
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		get_viewport().set_input_as_handled()
		_toggle_fullscreen()
		return
	if not (in_vr and menu_open and vr_viewport != null):
		return
	# Keys go to the panel too (setup name field, wizard key detection).
	if event is InputEventKey:
		vr_viewport.push_input(event)
		if vr_viewport.is_input_handled():
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventMouseMotion or event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	var px := Vector2(vr_viewport.size)
	if mouse_px.x < 0.0:
		mouse_px = px / 2.0
	mouse_used_ms = Time.get_ticks_msec()
	if event is InputEventMouseMotion:
		var before := mouse_px
		mouse_px = (mouse_px + event.relative).clamp(Vector2.ZERO, px - Vector2.ONE)
		var motion := InputEventMouseMotion.new()
		motion.relative = mouse_px - before
		motion.position = mouse_px
		motion.global_position = mouse_px
		motion.button_mask = event.button_mask
		vr_viewport.push_input(motion)
	else:
		var click: InputEventMouseButton = event.duplicate()
		click.position = mouse_px
		click.global_position = mouse_px
		vr_viewport.push_input(click)
	mouse_cursor.visible = true
	mouse_cursor.position = mouse_px


func _unhandled_input(event: InputEvent) -> void:
	if designer_open:
		return
	if _zoom_event(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not menu_open and _watch_key(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and session_mode != "none" and not menu_open:
		# (held down, it keeps going)
		match _key_action(event.physical_keycode):
			"stand_left":
				_step_along(-1)
			"stand_right":
				_step_along(1)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			_menu_key()
			return
		var driving: bool = session_mode != "none" and not menu_open
		match _key_action(event.physical_keycode):
			"line":
				if driving:
					_toggle_racing_line(true)
			"reset":
				if driving:
					_reset_pressed()
			"camera":
				if driving:
					_cycle_camera()
			"marshal":
				if driving:
					_ask_marshal()
			"ready":
				if driving:
					_say_ready()
			"":
				if event.physical_keycode == KEY_G: # development aid
					env.sdfgi_enabled = not env.sdfgi_enabled
					_toast("SDFGI " + ("on" if env.sdfgi_enabled else "off"))
			"sound":
				settings.volume = 0.0 if float(settings.volume) > 0.0 else 1.0
				_apply_volume()
				_save_settings()
				_toast("Sound " + ("off" if float(settings.volume) <= 0.0 else "on"))
			"help":
				_show_help(not help_shown)
			"controls":
				if driving:
					_show_controls(not settings.controls)
			"pause":
				_menu_key()


## Esc / Tab / pad Start / VR left Y: pause and resume while driving; in the
## menus, back a page.
func _menu_key() -> void:
	if designer_open:
		return
	if _replaying() and not menu_open:
		if in_vr:
			_set_menu(true, "replay")
		elif _tracing():
			_show_traces(false)
		else:
			_stop_replay()
		return
	if not menu_open:
		if session_mode != "none":
			_set_menu(true, "pause")
		return
	match menu.current_page():
		"pause", "replay":
			_set_menu(false)
		"home", "session_results", "wizard", "test":
			pass
		_:
			menu.back()


## Into this class on this track. The player's own choice is kept where it can't go,
## for when they're back outdoors.
func _pick_class(cls: String, track: Dictionary) -> void:
	if cls != CarPhysics.class_on(picked_class, track):
		picked_class = cls
	speed_class = CarPhysics.class_on(cls, track)


func _next_track(step: int) -> void:
	if tracks.size() < 2:
		_toast("Only one track in this file")
		return
	track_index = (track_index + step + tracks.size()) % tracks.size()
	_build_world(tracks[track_index])


func _open_dialog() -> void:
	if file_dialog != null and file_dialog.get_parent() != (vr_viewport if in_vr else self):
		file_dialog.queue_free() # (it was made for the other screen)
		file_dialog = null
	if file_dialog == null:
		file_dialog = FileDialog.new()
		file_dialog.access = FileDialog.ACCESS_FILESYSTEM
		file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		file_dialog.filters = PackedStringArray(["*.json ; Track JSON"])
		file_dialog.use_native_dialog = not in_vr # (Windows' own would open on the monitor)
		file_dialog.file_selected.connect(func(p: String) -> void:
			_open_track_file(p, 0)
			if menu_open:
				menu.refresh(_menu_state()))
		(vr_viewport if in_vr else self).add_child(file_dialog)
	file_dialog.popup_centered_ratio(0.6)


func _key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)


## Is either key of a keyboard action (Options → Controls) held?
func _action_down(action_name: String) -> bool:
	for k in settings.keys[action_name]:
		if int(k) != 0 and Input.is_physical_key_pressed(int(k)):
			return true
	return false


## The keyboard action a key is bound to, or "".
func _key_action(keycode: int) -> String:
	for a in settings.keys:
		if settings.keys[a].has(keycode):
			return a
	return ""


## "W/Up"-style text for an action's keys (fixed is a key always added first).
func _keys_text(action_name: String, fixed := "") -> String:
	var parts: PackedStringArray = []
	if fixed != "":
		parts.append(fixed)
	for k in settings.keys[action_name]:
		if int(k) != 0:
			parts.append(OS.get_keycode_string(int(k)))
	return "/".join(parts) if not parts.is_empty() else "(none)"


## Puts key on an action's slot (0 clears it), taking it off any other action.
func _bind_key(action_name: String, slot: int, key: int) -> void:
	if not settings.keys.has(action_name) or slot < 0 or slot > 1:
		return
	if FIXED_KEYS.has(key):
		_toast("%s is fixed: pick another key" % OS.get_keycode_string(key))
		return
	if key != 0:
		for a in settings.keys:
			for i in 2:
				if int(settings.keys[a][i]) == key and not (a == action_name and i == slot):
					settings.keys[a][i] = 0
					_toast("%s moved from %s" % [OS.get_keycode_string(key), _action_label(a)])
	settings.keys[action_name][slot] = key
	_save_settings()
	_update_help_text()


func _action_label(action_name: String) -> String:
	for a in KEY_ACTIONS:
		if a[0] == action_name:
			return a[1]
	return action_name


## Keys that controller setups used to record for reset/camera (dongles that
## send keystrokes) become ordinary keyboard bindings, if that slot is free.
func _migrate_controller_keys() -> void:
	var changed := false
	for dk in bindings:
		var b: Dictionary = bindings[dk]
		for pair in [["resetKey", "reset"], ["cameraKey", "camera"]]:
			if b.get(pair[0]) == null:
				continue
			var key := int(b[pair[0]])
			b.erase(pair[0])
			changed = true
			if _key_action(key) == "" and not FIXED_KEYS.has(key):
				var keys: Array = settings.keys[pair[1]]
				if int(keys[0]) == 0:
					keys[0] = key
				elif int(keys[1]) == 0:
					keys[1] = key
	if changed:
		ControllerConfig.save_bindings(bindings)
		_save_settings()


func _edge(id: String, pressed: bool) -> bool:
	var was: bool = previous_buttons.get(id, false)
	previous_buttons[id] = pressed
	return pressed and not was


func _deadzone(value: float, dz := 0.08) -> float:
	return 0.0 if absf(value) < dz else signf(value) * ((absf(value) - dz) / (1.0 - dz))


## A gamepad or VR controller only counts once it has been seen at rest, so a
## stuck trigger or drifting stick can't drive the car by itself.
func _arm(key: String, at_rest: bool) -> bool:
	if at_rest:
		armed[key] = true
	return armed.has(key)


## Returns [throttle, brake, steer].
func _read_input(dt: float) -> Array:
	# Menu buttons still work while it's open; driving doesn't.
	for id in Input.get_connected_joypads():
		if Input.is_joy_known(id) and not bindings.has(ControllerConfig.device_key(id)):
			if _edge("pad%d-menu" % id, Input.is_joy_button_pressed(id, JOY_BUTTON_START)):
				_menu_key()
	if in_vr and left_ctrl.get_is_active() and _edge("left-b", left_ctrl.is_button_pressed(&"by_button")):
		_menu_key() # left Y opens the menu, as in the web sim
	if menu_open or (file_dialog != null and file_dialog.visible):
		return [0.0, 0.0, 0.0]
	if _is_watching():
		_read_watch_controls()
	if _replaying():
		return [0.0, 0.0, 0.0]
	# Keyboard (steering ramps in like a servo rather than snapping).
	var left := _action_down("left")
	var right := _action_down("right")
	var target := (1.0 if right else 0.0) - (1.0 if left else 0.0)
	var rate := 7.0 if target == 0.0 else 4.0
	if CarSetup.TWELFTHS.has(CarPhysics.car_of(speed_class)): # (at 11 m/s they'd be 2.7 m on before it got there)
		rate = 12.0
	keyboard_steer += clampf(target - keyboard_steer, -rate * dt, rate * dt)
	var throttle := 1.0 if _action_down("throttle") else 0.0
	var brake := 1.0 if _action_down("brake") else 0.0
	var steer := keyboard_steer
	if autopilot:
		throttle = 0.6
		steer = 0.15
	if autopilot_driver != null: # development aid: a computer driver drives our car
		autopilot_driver.car = car
		var c: Array = autopilot_driver.control(dt)
		_sticks = [c[0], c[1], c[2]]
		return _sticks

	for id in Input.get_connected_joypads():
		# Set-up controllers (transmitter dongles, Arduino joysticks, ...): also
		# work in VR, e.g. a transmitter on the PC streaming to a headset.
		var binding = bindings.get(ControllerConfig.device_key(id))
		if binding != null:
			if not ControllerConfig.has_reported(id):
				continue
			var bound := ControllerConfig.read_bound(id, binding)
			if absf(bound.steer) > absf(steer):
				steer = bound.steer
			throttle = maxf(throttle, bound.throttle)
			brake = maxf(brake, bound.brake)
			if _edge("pad%d-reset" % id, bound.reset):
				_reset_pressed()
				_toast("Reset")
			if _edge("pad%d-camera" % id, bound.camera):
				_cycle_camera()
			continue
		# Otherwise only gamepads with a known (standard) mapping.
		if not Input.is_joy_known(id):
			continue
		var rt := Input.get_joy_axis(id, JOY_AXIS_TRIGGER_RIGHT)
		var lt := Input.get_joy_axis(id, JOY_AXIS_TRIGGER_LEFT)
		var right_y := _deadzone(Input.get_joy_axis(id, JOY_AXIS_RIGHT_Y))
		var left_x := _deadzone(Input.get_joy_axis(id, JOY_AXIS_LEFT_X))
		if not _arm("pad:%d" % id, rt < 0.05 and lt < 0.05 and right_y == 0.0 and left_x == 0.0):
			continue
		if absf(left_x) > absf(steer):
			steer = left_x
		throttle = maxf(throttle, maxf(rt, maxf(0.0, -right_y)))
		brake = maxf(brake, maxf(lt, maxf(0.0, right_y)))
		if _edge("pad%d-reset" % id, Input.is_joy_button_pressed(id, JOY_BUTTON_B)):
			_reset_pressed()
			_toast("Reset")
		if _edge("pad%d-camera" % id, Input.is_joy_button_pressed(id, JOY_BUTTON_Y)):
			_cycle_camera()
		if _edge("pad%d-ready" % id, Input.is_joy_button_pressed(id, JOY_BUTTON_A)):
			_say_ready(false)

	# VR controllers: only drive if chosen in Controllers… (by default they
	# just open and point at the menu, so they can't fight a transmitter).
	if in_vr and settings.vr_drive:
		for ctrl in [left_ctrl, right_ctrl]:
			var c: XRController3D = ctrl
			if not c.get_is_active():
				continue
			var hand := "left" if c == left_ctrl else "right"
			if _edge(hand + "-a", c.is_button_pressed(&"ax_button")):
				_reset_pressed()
			if hand == "right" and _edge("right-b", c.is_button_pressed(&"by_button")):
				_cycle_camera()
			var trigger := c.get_float(&"trigger")
			var stick := c.get_vector2(&"primary")
			var stick_x := _deadzone(stick.x, 0.12)
			var stick_y := _deadzone(-stick.y, 0.12) # +y is down, as in WebXR
			if not _arm("xr:" + hand, trigger < 0.05 and stick_x == 0.0 and stick_y == 0.0):
				continue
			if absf(stick_x) > absf(steer):
				steer = stick_x
			if hand == "left":
				brake = maxf(brake, trigger)
			else:
				throttle = maxf(throttle, trigger)
				# Right stick forward/back also works as throttle/brake.
				throttle = maxf(throttle, maxf(0.0, -stick_y))
				brake = maxf(brake, maxf(0.0, stick_y))
	_sticks = [CarSetup.expo(throttle, float(setup.throttleExpo)), brake, CarSetup.expo(steer, float(setup.steeringExpo))]
	return [_sticks[0], brake, CarPhysics.slow_steer(speed_class, _sticks[2], car.forwardSpeed)]


# --- Cameras -------------------------------------------------------------------------

static func _smooth(rate: float, dt: float) -> float:
	return 1.0 - exp(-rate * dt)


static func _shortest_angle(from: float, to: float) -> float:
	var d := fmod(to - from, PI * 2.0)
	if d > PI:
		d -= PI * 2.0
	if d < -PI:
		d += PI * 2.0
	return d


## One person's width on the rostrum (m), and how close to its ends you can stand.
const STAND_STEP := 0.55
const STAND_END := 0.4

func _along(distance: float) -> Vector3:
	return Vector3(-sin(placement.facing), 0, cos(placement.facing)) * distance


func _stand_limit() -> float:
	return maxf(0.0, float(placement.span) / 2.0 - STAND_END)


## A step along the rostrum (the arrow keys): -1 left, 1 right.
func _step_along(dir: int) -> void:
	if camera_mode != "rostrum":
		return
	stand = clampf(stand + dir * STAND_STEP, -_stand_limit(), _stand_limit())


## Your place on the rostrum: the middle, or in a room one of your own, with
## everyone side by side in car order (the website's standPlace is the same).
## It's given out again when who's there changes; until then you can move.
func _take_place(fresh := false) -> void:
	var ids: Array = []
	if online != null:
		ids = online.drivers if online.phase in ["countdown", "racing"] and online.drivers.has(online.self_id) \
			else online.sorted_players().map(func(p) -> String: return p.id)
	var at := ids.find(online.self_id) if online != null else -1
	var place := "%d of %d" % [at, ids.size()]
	if place == _stand_place and not fresh:
		return
	_stand_place = place
	stand = stand_place(at, ids.size(), _stand_limit())
	if fresh:
		stand_now = stand
		rostrum_eye = rostrum_middle + _along(stand_now)


static func stand_place(at: int, count: int, limit: float) -> float:
	if at < 0 or count < 2:
		return 0.0
	return (at - (count - 1) / 2.0) * minf(STAND_STEP * 1.3, 2.0 * limit / (count - 1))


## The view zoomed in (1) or out (-1) a step, on a monitor.
func _zoom(dir: int) -> void:
	if in_vr:
		return
	var view := _camera()
	var step := ViewZoom.limit(settings.zoom.get(view, 0) + dir)
	settings.zoom[view] = step
	_zoom_unsaved = true # (saved with the menu's next opening: not while driving)
	_toast(ViewZoom.says(step))


func _zoom_fov(degrees: float) -> float:
	return ViewZoom.fov(degrees, zoom_now)


## Zooming with the keyboard or the mouse (or two fingers on a Mac's trackpad); true if it was that.
func _zoom_event(event: InputEvent) -> bool:
	if in_vr or menu_open or designer_open or session_mode == "none" and not _replaying():
		return false
	if event is InputEventKey and event.pressed:
		var dir := ViewZoom.key(event)
		if dir != 0 and _key_action(event.physical_keycode) == "": # (not a key they've chosen for something else)
			_zoom(dir)
			return true
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
		return true
	elif event is InputEventPanGesture:
		_panned += event.delta.y
		if absf(_panned) >= 1.0:
			_zoom(-1 if _panned > 0.0 else 1)
			_panned = 0.0
		return true
	return false


func _update_camera(dt: float) -> void:
	_take_place()
	if stand_now != stand:
		stand_now = move_toward(stand_now, stand, dt * 3.0)
		rostrum_eye = rostrum_middle + _along(stand_now)
	var fx := cos(view_heading)
	var fz := sin(view_heading)
	# The ground under the car (outdoor tracks have hills and banking).
	var gy := _ground_height(view_x, view_y)
	var car_pos := Vector3(view_x, gy, view_y)
	var mode := _camera()
	var point := _watch_point() # (not from the rostrum)

	if in_vr:
		# The headset drives the camera; we move the origin (the player's feet).
		if mode == "chase" or mode == "onboard":
			var chase := mode == "chase"
			var big := CarVisual.size_of(_seen_car())
			var rig_scale := (0.12 if chase else 0.065) * big
			var back := (0.55 if chase else -0.22) * big
			var target_yaw := -view_heading - PI / 2
			if not cam_initialised:
				rig_yaw = target_yaw
				cam_initialised = true
			var yaw_rate := 4.0 if chase else 30.0
			rig_yaw += _shortest_angle(rig_yaw, target_yaw) * _smooth(yaw_rate, dt)
			origin.world_scale = rig_scale
			origin.position = Vector3(view_x - fx * back, gy, view_y - fz * back)
			origin.rotation = Vector3(0, rig_yaw, 0)
			vr_hud.visible = true
			vr_hud.position = Vector3(0, 0.95, -0.75) * rig_scale
			vr_hud.rotation = Vector3(-0.45, 0, 0)
			vr_hud.scale = Vector3.ONE * rig_scale
			_place_vr_controls(Vector3(0.36, 0.95, -0.75), rig_scale)
		else:
			origin.world_scale = 1.0
			# Keep the driver's eyes 1.5–2 m above the deck (and well above the
			# rail) whatever their real height, or if they're sitting down.
			var real_eye := xr_cam.position.y
			var eye_lift := clampf(real_eye, EYE_MIN, EYE_MAX) - real_eye if real_eye > 0.2 else 0.0
			vr_hud.visible = false # (a replay's readout is on its page of the menu)
			_place_vr_controls(Vector3(0.0, 0.95, -0.75), 1.0) # below where you look at the track: glance down
			if not point.is_empty():
				# On the floor there, facing the middle of the track.
				origin.position = Vector3(point.x, eye_lift, point.y)
				origin.rotation = Vector3(0, atan2(point.x - track_length / 2, point.y - track_width / 2), 0)
				return
			# Stand at the front of the deck, just behind the rail, like a driver.
			var f: float = placement.facing
			var ahead := VR_EYE_HALL if outdoor == null else VR_EYE_OUTDOOR
			origin.position = Vector3(placement.x + cos(f) * ahead, rostrum_deck + rostrum_eye_raise + eye_lift, placement.y + sin(f) * ahead) + _along(stand_now)
			origin.rotation = Vector3(0, -f - PI / 2, 0)
		return

	var zoom := ViewZoom.times(settings.zoom.get(mode, 0))
	zoom_now = zoom if mode != _zoom_view else lerpf(zoom_now, zoom, _smooth(12.0, dt))
	_zoom_view = mode
	var k := lerpf(1.0, CarVisual.size_of(_seen_car()), 0.8) # (further back from a bigger car)
	desk_cam.cull_mask = 0xFFFFF & ~HallBuilder.ROOF_LAYER if mode == "top" else 0xFFFFF
	match mode:
		"rostrum":
			if not cam_initialised:
				cam_look = car_pos
				cam_initialised = true
			cam_look = cam_look.lerp(car_pos, _smooth(9.0, dt))
			desk_cam.position = rostrum_eye if point.is_empty() else Vector3(point.x, ViewPoints.EYE, point.y)
			_look(desk_cam, cam_look, Vector3.UP)
			# Gentle zoom, like a driver's eyes following the car: on to 20°
			# (about 15 m out) so the far side of an outdoor track isn't tiny.
			var distance := desk_cam.position.distance_to(cam_look)
			desk_cam.fov = clampf(rad_to_deg(2.0 * atan(2.6 / distance)), 20.0, 62.0 if point.is_empty() else 72.0)
			desk_cam.fov = _zoom_fov(desk_cam.fov)
			if _tracing(): # (the car in the middle of what's left above the charts)
				desk_cam.fov = minf(maxf(75.0, desk_cam.fov), desk_cam.fov * 1.2)
				desk_cam.rotate_object_local(Vector3.RIGHT, -atan(tan(deg_to_rad(desk_cam.fov) / 2.0) * traces.covered()))
		"chase":
			var pos := Vector3(view_x - fx * 0.85 * k, gy + 0.42 * k, view_y - fz * 0.85 * k)
			var look := Vector3(view_x + fx * 0.6, gy + 0.05, view_y + fz * 0.6)
			if not cam_initialised:
				cam_position = pos
				cam_look = look
				cam_initialised = true
			cam_position = cam_position.lerp(pos, _smooth(6.0, dt))
			cam_look = cam_look.lerp(look, _smooth(12.0, dt))
			desk_cam.position = cam_position
			_look(desk_cam, cam_look, Vector3.UP)
			desk_cam.fov = _zoom_fov(65.0)
		"onboard":
			desk_cam.position = Vector3(view_x + fx * 0.22 * k, gy + 0.075 * k, view_y + fz * 0.22 * k)
			_look(desk_cam, Vector3(view_x + fx * 2, _ground_height(view_x + fx * 2, view_y + fz * 2) + 0.04 * k, view_y + fz * 2), Vector3.UP)
			desk_cam.fov = _zoom_fov(80.0)
		_:
			var size := get_viewport().get_visible_rect().size
			var aspect := size.x / maxf(1.0, size.y)
			var fov := 50.0
			var half_v := deg_to_rad(fov / 2)
			var needed := maxf((track_width + 1.5) / 2, (track_length + 1.5) / 2 / aspect)
			needed /= zoom_now
			var x := ViewZoom.middle(view_x, track_length, needed * aspect)
			var y := ViewZoom.middle(view_y, track_width, needed)
			desk_cam.position = Vector3(x, needed / tan(half_v), y + 0.001)
			_look(desk_cam, Vector3(x, 0, y), Vector3(0, 0, -1))
			desk_cam.fov = fov


## The car in front of the cameras: yours, or the one a replay follows.
func _seen_car() -> String:
	return str(_replay_class().get("car", "tc")) if _replaying() else CarPhysics.car_of(speed_class)


func _look(cam: Camera3D, target: Vector3, up: Vector3) -> void:
	if cam.position.distance_squared_to(target) > 1e-8:
		cam.look_at(target, up)


# --- People -------------------------------------------------------------------------

var people: People

## The other cars' drivers on the rostrum beside you, and the marshals.
func _update_people(dt: float) -> void:
	if people == null or not is_instance_valid(people):
		return
	people.visible = settings.people
	if not people.visible:
		return
	var mode := _camera()
	var up_there := mode == "rostrum" and _watch_point().is_empty()
	var cars: Array = [] # whose drivers are there
	var targets: Array = [] # every car there is to look at
	if _replaying():
		for i in replay_visuals.size():
			if replay_visuals[i].visible:
				targets.append(replay_visuals[i].position)
				cars.append({"key": "replay%d" % i, "livery": str(replay.cars[i].livery), "at": replay_visuals[i].position})
	else:
		for i in ai_cars.size():
			targets.append(ai_cars[i].visual.position)
			cars.append({"key": "ai%d" % i, "livery": ai_cars[i].livery, "at": ai_cars[i].visual.position})
		if online != null:
			# (in car order, as _take_place has them)
			var racing: bool = online.phase in ["countdown", "racing"]
			for id in (online.drivers if racing else online.sorted_players().map(func(p) -> String: return p.id)):
				var r = remotes.get(id)
				if id == online.self_id or r == null or not r.visual.visible:
					continue
				targets.append(r.visual.position)
				cars.append({"key": "room" + str(id), "livery": str(r.livery), "at": r.visual.position})
		if car_visual != null and car_visual.visible:
			targets.append(car_visual.position)
			if not up_there: # seen from elsewhere, you're there too
				cars.append({"key": "you", "livery": _my_livery(), "at": car_visual.position})
	people.update(dt, cars, stand if up_there else null, _stand_limit(), targets, _watch_point())


# --- Laps ---------------------------------------------------------------------------

func _line_side(x: float, y: float) -> float:
	return (x - built.line_cx) * built.line_dx + (y - built.line_cy) * built.line_dy


func _within_line(x: float, y: float) -> bool:
	var lx := built.line_bx - built.line_ax
	var ly := built.line_by - built.line_ay
	var len_sq := lx * lx + ly * ly
	if len_sq < 1e-6:
		return false
	var t := ((x - built.line_ax) * lx + (y - built.line_ay) * ly) / len_sq
	if t >= -0.05 and t <= 1.05:
		return true
	# (just past the end of the line, in the pit lane beside it)
	return fuel_minutes > 0 and maxf(-t, t - 1.0) * sqrt(len_sq) < 3.0 and pits.on_lane(Vector2(x, y))


## Seconds on this car's race clock: from the start signal or, in a heat,
## from when it was called.
func _race_clock() -> float:
	var from: float = race.own_start if race.rolling else race.start_at
	return (RoomConnection.now_ms() - from) / 1000.0


## What your car takes from its battery this step.
func _step_battery(own: CarSetup.Derived) -> void:
	if not Battery.has(speed_class) or _grid_hold:
		return
	var fit := Battery.fitted(speed_class, setup.get("battery", 0.0), setup.get("batteryIr", 0.0))
	if battery == null or battery.speed_class != speed_class or (Battery.fades(speed_class) and [battery.mah, battery.ir] != fit):
		battery = Battery.new(speed_class, fit[0], fit[1]) # (a different pack: a full one)
	battery.use(car.throttle, _motor_turning(own), PHYSICS_DT)


## How fast the motor's turning, against the most it could do.
func _motor_turning(own: CarSetup.Derived) -> float:
	return absf(car.forwardSpeed) / maxf(0.1, float(CarPhysics.SPEED_CLASSES[speed_class].maxSpeed) * own.of(CarPhysics.feel_of(speed_class)).maxSpeedFactor)


## What the battery's volts do to the motor (CarPhysics.State.charge): with battery usage on, but not in a room,
## where everybody's is the same.
func _charge(own: CarSetup.Derived) -> float:
	return battery.share(car.throttle, _motor_turning(own)) if _battery_shown() and online == null else 1.0


## Whether there's a battery to show: an electric car's, with battery usage on (Single player's page; in a room it's as
## it was left there, as it's only for show).
func _battery_shown() -> bool:
	return settings.single.battery and battery != null and battery.speed_class == speed_class


# --- Refuelling the 1:5 cars (scripts/fuel.gd, scripts/pits.gd) -------------------------

const FUEL_CARRY := PitStop.CARRY # s stood empty on the track before it's in the pits
var _grid_hold := false # (nothing's burnt while it's held for the start)


## A full tank that lasts that many minutes (0: no refuelling), if it's a car and track for it.
## number: your car's, and so its box. count: how many cars there are. driving: false to only watch.
func _fresh_tank(minutes: int, number := 1, count := 1, driving := true) -> void:
	battery = null
	fuel_minutes = minutes if minutes > 0 and pits != null and speed_class in CarSetup.BIG else 0
	fuel = Fuel.new(minutes, settings.fuel_reminders) if fuel_minutes > 0 and driving else null
	fuel_stop = 0.0
	fuel_filling = false
	fuel_empty = 0.0
	fuel_done = false
	fuel_lift = 0.0
	fuel_landing = false
	if pits != null:
		pits.choose(number)
	_show_pits(fuel_minutes > 0, count, pits.number if fuel != null else 0)


## The boxes, and the stands and mechanics for so many cars. mine: your own box, which flashes red (0: none).
func _show_pits(on: bool, count: int, mine := 0) -> void:
	_pits_shown = [on, count, mine]
	if pit_box != null and is_instance_valid(pit_box):
		pit_box.visible = on
		pits.show_kits(count)
		pits.show_mine(mine)
	if people != null and is_instance_valid(people):
		var spots: Array = []
		if on:
			spots.append(pits.mechanic)
			for n in range(1, mini(count, Pits.BOXES) + 1):
				if n != pits.number:
					spots.append(pits.place(n).mechanic)
		people.set_mechanics(spots, outdoor.terrain if outdoor != null else null, not in_vr and settings.quality in ["high", "ultra"])


## In a room: the tank the host has set, and the box with our car's number. afresh: filled up whatever's changed.
func _room_tank(afresh := false) -> void:
	if online == null or (fuel_lift > 0.0 and not afresh):
		return
	online.pits_here = pits != null
	var racing: bool = race.active
	var minutes: int = online.race_fuel if racing else online.fuel_on()
	var count := 1
	for id in online.drivers if racing and not online.drivers.is_empty() else online.sorted_players().map(func(p) -> String: return p.id):
		count = maxi(count, online._car_number(id))
	var number := maxi(1, online._car_number(online.self_id))
	var driving: bool = not (racing and race.watching)
	var key := JSON.stringify([minutes, count, number, driving, speed_class, racing, current_track.get("name", "")])
	if key == _room_tank_key and not afresh:
		return
	_room_tank_key = key
	_fresh_tank(minutes, number, count, driving)


## Every other car that's about, for the pit lane.
func _other_cars() -> Array:
	return ai_cars.map(func(d) -> Variant: return d.car) + remote_states


## After each physics step: burning it, taking it on, and running out.
func _step_fuel(throttle: float) -> void:
	if _grid_hold or race_done or (race.active and race.finished):
		return
	var had: bool = not fuel.out()
	var part := _own_part()
	var top := float(CarPhysics.SPEED_CLASSES[speed_class].maxSpeed) * part.maxSpeedFactor
	fuel.burn(car.throttle, CarPhysics.engine_revs(car.forwardSpeed, car.throttle, top, part.engage, car.spin, car.bog), PHYSICS_DT)
	if had and fuel.out():
		_fuel_says("Out of fuel", "voice")
	var speed := Vector2(car.vx, car.vy).length()
	# Stopped in the box, off the throttle: the mechanic lifts it out over the wall.
	if not pits.in_box(Vector2(car.x, car.y), car.heading):
		fuel_done = false
	elif speed < Pits.STOPPED and throttle < 0.05 and not fuel_done:
		fuel_empty = 0.0
		fuel_stop += PHYSICS_DT
		if fuel_stop >= Pits.WAIT:
			fuel_from = Vector3(car.x, car.y, car.heading)
			fuel_filling = true
			fuel_landing = false
			fuel_lift = 0.001
		return
	fuel_stop = 0.0
	fuel_filling = false
	if fuel.out():
		fuel_empty = fuel_empty + PHYSICS_DT if speed < 0.3 else 0.0
		if fuel_empty >= FUEL_CARRY:
			_carry_to_pits()
		return
	var reminder: Dictionary = fuel.due()
	if not reminder.is_empty():
		_fuel_says(reminder.text, reminder.how)


## While it's out of the pit lane: up over the wall, filled on the stand, and back down into the
## box once it's full, or sooner if the driver's on the throttle.
func _step_refuel(throttle: float) -> void:
	if fuel_filling and fuel_lift >= 1.0:
		fuel.fill(PHYSICS_DT)
		if fuel.full():
			_fuel_says("Full tank", "voice")
		fuel_filling = not fuel.full() and throttle < 0.2
	fuel_lift = clampf(fuel_lift + PHYSICS_DT / Pits.LIFT_TIME * (1.0 if fuel_filling else -1.0), 0.0, 1.0)
	if not fuel_filling and not fuel_landing and fuel_lift <= Pits.DOWN: # (not onto anyone going by)
		fuel_landing = Pits.clear(car, fuel_from, _other_cars(), outdoor.terrain)
		if not fuel_landing:
			fuel_lift = Pits.DOWN
	prev_x = car.x
	prev_y = car.y
	prev_heading = car.heading
	prev_origin = CarPhysics.view_origin(car)
	prev_quat = CarPhysics.view_quat(car)
	if fuel_lift <= 0.0:
		car = _new_car(fuel_from.x, fuel_from.y, fuel_from.z)
		trail.clear()
		fuel_done = true
		fuel_stop = 0.0
		return
	Pits.carry(car, _own_part(), outdoor.terrain, fuel_from, pits.place(pits.number), fuel_lift)


func _fuel_says(text: String, how: String, message := true) -> void:
	if message:
		_toast(text, 3.0)
	if how == "voice":
		voice.fuel(text)
	elif how == "beep":
		_beep(1560.0, 0.35)


## Run dry on the track: the marshal brings it in. The lap it was on is lost; the next one
## counts from the box, if that's near enough the start of the lap to be nearly a whole one.
func _carry_to_pits() -> void:
	fuel_empty = 0.0
	car = _new_car(pits.box.x, pits.box.y, pits.heading)
	fuel_from = Vector3(car.x, car.y, car.heading)
	fuel_filling = true
	fuel_landing = false
	fuel_lift = 1.0
	trail.clear()
	previous_side = _line_side(car.x, car.y) if built.has_start_line else 0.0
	cam_initialised = false
	if lap_start != null:
		lap_start = sim_time
		lap_whole = false
		gates.begin_at(pits.box)
		lap_valid = gates.done <= gates.at.size() / 4
		sectors.begin(-INF)
	fuel.broken_lap()
	_toast("In the pits: it's being filled", 3.0)


## What to do about it now, under the clock.
func _pit_text() -> String:
	if fuel_lift > 0.0:
		return "Refuelling %d%%: throttle to go now" % floori(fuel.part() * 100.0) if fuel_filling else ("Waiting for a gap" if not fuel_landing and fuel_lift <= Pits.DOWN else "Going back down")
	if fuel.out():
		return "Out of fuel: the marshal's bringing it in, %d s" % ceili(FUEL_CARRY - fuel_empty) if fuel_empty > 0.0 else "Out of fuel"
	if pits.on_lane(Vector2(car.x, car.y)):
		if fuel_done:
			return "Go!"
		if fuel.part() < 0.9 and Vector2(car.x, car.y).distance_to(pits.box) < 12.0 and (pits.box - Vector2(car.x, car.y)).dot(Vector2.from_angle(pits.heading)) > -0.5:
			return "Stop in the red box, number %d" % pits.number
	return ""


## Practice: says the lap just done, if it's wanted (Options → Sound).
func _speak_lap(time: float, is_best: bool) -> void:
	var best: bool = settings.say_best and is_best
	if not settings.say_laps and not best:
		return
	var minutes := floori(snappedf(time, 0.01) / 60.0)
	var said := ("%d minute%s " % [minutes, "" if minutes == 1 else "s"] if minutes > 0 else "") + "%.2f" % (snappedf(time, 0.01) - minutes * 60.0)
	voice.lap(("Fastest lap, " if best else "") + said)


func _update_laps() -> void:
	if not built.has_start_line:
		return
	_take_gates()
	if lap_start != null and gates.moved(Vector2(prev_x, prev_y), Vector2(car.x, car.y)) and not race_done:
		_toast("Track cut: this lap won't count. %s puts you back" % _keys_text("marshal"))
	if lap_start != null and not race_done and gates.sectors() > sectors.done:
		sectors.reached(sim_time - lap_start, sim_time)
	var side := _line_side(car.x, car.y)
	if _within_line(car.x, car.y):
		if previous_side < 0.0 and side >= 0.0:
			if lap_start == null:
				lap_start = sim_time
				lap_valid = true
				lap_whole = true
				if fuel != null:
					fuel.lap(false)
				gates.begin()
				sectors.begin(sim_time)
				if ghost_on:
					ghost.begin_lap()
				_line_crossed()
			elif session_mode == "race" and race_done:
				lap_start = sim_time # (slowing down: the race's laps stand)
				lap_valid = true
				gates.begin()
				sectors.begin(-INF)
			elif gates.ok and gates.done == 0 and not gates.cut and lap_valid:
				pass # (the marshal put it back just behind the line: the same lap goes on)
			elif sim_time - lap_start > 2.0:
				var time: float = sim_time - lap_start
				lap_valid = lap_valid and gates.round()
				if ghost_on:
					ghost.end_lap(time, lap_valid)
					ghost.begin_lap()
				lap_times.append(time)
				lap_counted.append(lap_valid)
				if fuel != null:
					fuel.lap(lap_whole)
				var parts := sectors.finish(time, sim_time, lap_valid, gates.round()) if gates.ok else []
				if not (race.active and race.finished): # (the slowing-down laps)
					lap_log.add(time, lap_valid, parts)
				if lap_valid:
					laps += 1
					last_lap = time
					last_cross = sim_time - go_time
					var is_best: bool = best_lap == null or time < best_lap
					if is_best:
						best_lap = time
					if record_track != "" and lap_whole and time < record_best and session_mode in ["open", "timed", "race"]:
						record_best = time
						_save_record.call_deferred(record_track, speed_class, time)
					recorder.lap(_record_clock(), _recorded_self(), laps, _race_clock() if race.active else last_cross, time, best_lap)
					if race.active and not race.finished and race.minutes > 0:
						race.last_cross = _race_clock()
						if race.last_cross >= race.minutes * 60.0:
							race.finished = true
							online.finish(race.last_cross, laps)
							_beep(1320.0, 0.8)
					elif race.active and not race.finished and not race.watching:
						race.last_cross = _race_clock()
						if laps >= race.laps:
							race.finished = true
							online.finish(race.last_cross, laps)
							_beep(1320.0, 0.8)
					elif session_mode == "race":
						if RaceEnd.finishes(laps, last_cross, race_laps, flag_at):
							race_done = true
							if flag_at < 0.0:
								flag_at = last_cross
							_beep(1320.0, 0.8)
					if not race.active and session_mode != "race":
						_speak_lap(time, is_best)
						if online != null:
							online.practice_lap(time)
				lap_start = sim_time
				lap_valid = true
				lap_whole = true
				gates.begin()
				sectors.begin(sim_time)
				_line_crossed()
		elif previous_side >= 0.0 and side < 0.0 and lap_start != null:
			lap_valid = false
	previous_side = side


static func _format_time(seconds) -> String:
	if seconds == null or not is_finite(seconds):
		return "--.---"
	var minutes := int(floor(seconds / 60.0))
	var rest: float = seconds - minutes * 60
	if minutes > 0:
		return "%d:%06.3f" % [minutes, rest]
	return "%.3f" % rest


# --- HUD -----------------------------------------------------------------------------

func _update_hud() -> void:
	if _replaying():
		_show_replay_hud()
		return
	var current = null if lap_start == null else sim_time - lap_start
	if race_hud.visible:
		_lay_race_hud()
		race_hud.show_state(_hud_state(current))
	toast_label.offset_top = maxf(60.0, race_hud.below_clock() + 8.0) if race_hud.visible else 60.0
	var timing := "Lap %s   Last %s   Best %s   Laps %d%s" % [
		_format_time(current), _format_time(last_lap), _format_time(best_lap), laps,
		"" if lap_valid and not gates.cut else "  (cut)"]
	if not built.has_start_line:
		timing = "No start line (draw one, or add a direction arrow, in the designer for lap timing)"
	var speed := absf(car.forwardSpeed) * 3.6
	var line := _session_text()
	hud.text = "%s%s\n%.0f km/h   %s   %s camera%s" % [line + "   " if line != "" else "", timing, speed, _class_label(),
		CAMERA_LABELS[camera_mode], "   VR" if in_vr else ""]
	vr_hud.text = "%s%.0f km/h\n%s\nBest %s" % [line + "\n" if line != "" else "", speed, _format_time(current), _format_time(best_lap)]
	if fuel != null:
		vr_hud.text += "\nFuel %d%%  %s" % [ceili(fuel.part() * 100.0), RaceHud.fuel_text(fuel.state())]
		var pit_words := _pit_text()
		if pit_words != "" or toast_timer > 0.0:
			vr_hud.text += "\n" + (pit_words if pit_words != "" else toast_label.text)
	if _battery_shown():
		vr_hud.text += "\nBattery %s" % RaceHud.battery_text(battery.state())
	if gates.ok and settings.sectors:
		vr_hud.text += _sectors_text()


## For the VR display: the sector just done, and the ideal lap.
func _sectors_text() -> String:
	var out := ""
	var s := sectors.state(sim_time)
	if s.ideal != null:
		out = "\nIdeal %s" % _format_time(s.ideal)
	var k := sectors.done - 1 if sectors.done > 0 else Sectors.COUNT - 1
	if s.rows[k] != null:
		out += "\nS%d %s  %s" % [k + 1, _format_time(s.rows[k].time), Sectors.gap_text(s.split.gap if s.split != null else null)]
	return out


## What the monitor's display shows (see race_hud.gd).
func _hud_state(current) -> Dictionary:
	var out := {"what": "", "time": "", "note": "", "driving": true, "laps": laps, "total": null,
		"lap": _format_time(current), "last": _format_time(last_lap), "best": _format_time(best_lap), "valid": lap_valid and not gates.cut,
		"timing": built.has_start_line, "speed": absf(car.forwardSpeed) * 3.6,
		"speed_class": _class_label(), "places": []}
	if gates.ok and settings.sectors:
		out.sectors = sectors.state(sim_time)
	if fuel != null:
		out.fuel = fuel.state()
		out.prompt = _pit_text()
	if _battery_shown():
		out.battery = battery.state()
	if not built.has_start_line:
		out.note = "No start line: no lap timing"
	if session_mode == "online":
		if online != null:
			_online_hud(out)
		return out
	var waiting := session_state == "countdown"
	if waiting:
		out.time = _clock_text(countdown)
		out.note = "to the start" if countdown > 0.0 else "Stand by"
	elif session_state != "done":
		out.time = _elapsed_text(sim_time - go_time)
	match session_mode:
		"open":
			out.what = "Open practice"
		"timed":
			out.what = "Timed practice · %d min" % session.minutes
			if not waiting:
				out.note = _left_text(end_time - sim_time)
		"race":
			out.what = _race_name()
			if flag_at >= 0.0 and session_state == "running":
				out.note = RaceEnd.note(race_done, _still_racing(), _race_left())
			elif race_minutes > 0 and session_state == "running":
				out.note = _left_text(race_minutes * 60.0 - (sim_time - go_time))
			out.total = race_laps if race_minutes <= 0 else null
			out.places = _solo_cars().map(func(c) -> Dictionary:
				return {"car": c.car, "name": c.name, "laps": c.laps, "finished": c.finished, "you": c.car == 1,
					"about": ai_cars[c.car - 2].who.words() if waiting and c.car > 1 else ""})
	return out


func _online_hud(out: Dictionary) -> void:
	var now := RoomConnection.now_ms()
	if race.active:
		out.driving = not race.watching
		out.total = race.laps if race.minutes <= 0 else null
		out.what = "%s · %s" % [online.race_title if online.race_title != "" else "Race",
			"%d min" % race.minutes if race.minutes > 0 else "%d laps" % race.laps]
		if now < race.start_at:
			out.time = _clock_text((online.count_to - now) / 1000.0)
			out.note = "to the start" if now < online.count_to else "Stand by"
		else:
			var clock: float = (now - race.start_at) / 1000.0 if race.watching else maxf(0.0, _race_clock())
			out.time = _elapsed_text(clock)
			var left := online.end_left()
			if left >= 0.0 and not race.watching:
				out.note = RaceEnd.note(race.finished, online.still_racing(), left)
			elif left >= 0.0:
				out.note = "%d to come · %s" % [online.still_racing(), _clock_text(left)]
			elif race.finished and not race.watching:
				out.note = "Finished"
			elif race.rolling and not race.watching and now < race.release_at:
				out.note = "Wait to be called"
			elif race.minutes > 0:
				out.note = _left_text(race.minutes * 60.0 - clock)
		if race.watching:
			out.note = "Watching" + (" · " + out.note if out.note != "" else "")
	else:
		out.driving = not sidelined
		var until = online.next_left()
		var due = online._next_due()
		out.what = online.room_name()
		out.note = "Watching" if sidelined else "Practice"
		if due != null and until != null:
			out.what = "Next: " + RaceEvent.race_title(due)
			out.time = _clock_text(until)
			if online.next_held >= 0.0:
				out.note += " · on hold"
		var practising: bool = online.practice != null and online.phase == "lobby"
		if practising:
			out.what = "Practice · %d min" % online.practice.minutes
			if online.practice_on():
				out.time = _clock_text(online.practice_left())
				out.note = "left"
			else:
				out.note = "Practice is over"
			out.places_by = "BEST"
			out.places = online.practice.rows.map(func(r) -> Dictionary:
				return {"car": online._car_number(r.id), "name": r.name, "laps": "%.2f" % r.best, "finished": false, "you": r.id == online.self_id})
		# (while a practice runs, nobody's asked until the host wants the race)
		if (online.players.size() > 1 and (not online.practice_on() or online.waiting)) or online.event != null:
			if (online.phase == "lobby" and (not practising or online.waiting)) or online.event != null:
				out["ready"] = online.due_drivers().map(func(id) -> Dictionary:
					return {"name": online.players[id].name, "ready": online.players[id].ready, "you": id == online.self_id})
			var wait := online.wait_text()
			if online.asks_ready() and not online.self_ready():
				out["prompt"] = ("Everyone's waiting: press %s when you're ready" if wait != "" else "Press %s when you're ready") % _keys_text("ready")
			elif wait != "":
				out["prompt"] = "On hold: %s%s" % [wait, "\nOpen the room (Esc) to race without them" if online.is_host() else ""]
	if online.phase in ["countdown", "racing", "results"]:
		out.places = online.standings.map(func(r) -> Dictionary:
			return {"car": online._car_number(r.id), "name": r.name, "laps": int(r.laps), "finished": bool(r.finished), "you": bool(r.self)})
	if _is_watching():
		out["camera"] = watch_places[watch_at] if _camera() == "rostrum" else CAMERA_LABELS[camera_mode]


static func _left_text(seconds: float) -> String:
	return _clock_text(seconds) + " left" if seconds > 0.0 else "Finish this lap"


## m:ss for a clock going up.
static func _elapsed_text(seconds: float) -> String:
	var s := maxi(0, floori(seconds))
	return "%d:%02d" % [s / 60, s % 60]


# --- Racing line on the carpet ------------------------------------------------------------

var line_view: MeshInstance3D = null
var line_view_for := "" # what the drawn line was built for


var _wide_line = null # ai_line, moved over for the 1:5 cars
var _wide_line_for = null


## The racing line for this class's car: the 1:5 ones need more room.
func _line_for_class():
	if not CarPhysics.car_of(speed_class) in CarSetup.BIG:
		return ai_line
	if _wide_line_for != ai_line:
		_wide_line = Ai.RacingLine.new()
		if outdoor == null or not _wide_line.load_ready(OutdoorDriver.line_file(outdoor, true), field, built):
			_wide_line = ai_line.widened(field, 0.36, outdoor.terrain if outdoor != null else null)
		_wide_line_for = ai_line
	return _wide_line


func _toggle_racing_line(announce: bool) -> void:
	settings.line_on = not settings.line_on
	_save_settings()
	if not announce:
		return
	if not settings.line_on:
		_toast("Racing line off")
	elif not built.has_start_line:
		_toast("No racing line: this track has no start line")
	elif ai_line == null or ai_line_built != built:
		_toast("Racing line on (still working it out…)")
	elif not ai_line.ok:
		_toast("No racing line: couldn't find the way round")
	else:
		_toast("Racing line on")


## Shows, hides and (re)builds the line: it depends on the track, the car's
## top speed (class and gearing) and the colour style.
func _update_racing_line() -> void:
	var ready: bool = ai_line != null and ai_line_built == built and ai_line.ok
	var show: bool = settings.line_on and session_mode != "none" and ready and world != null
	if line_view != null and not is_instance_valid(line_view):
		line_view = null
	if not show:
		if line_view != null:
			line_view.visible = false
		return
	var cls: Dictionary = CarPhysics.SPEED_CLASSES[speed_class]
	var top := float(cls.maxSpeed) * _own_part().maxSpeedFactor
	var drive := float(cls.drive) * _own_part().driveFactor
	var key := "%d %s %.4f %.4f %s" % [ai_line.get_instance_id(), speed_class, top, drive, settings.line_style]
	if line_view == null or line_view.get_parent() != world:
		line_view = RacingLineView.new()
		line_view.name = "RacingLine"
		world.add_child(line_view)
		line_view_for = ""
	if key != line_view_for:
		line_view.build(_line_for_class(), top, drive, settings.line_style, colliders.terrain)
		line_view_for = key
	line_view.visible = true


func _toast(message: String, seconds := 1.6) -> void:
	if toast_label == null:
		return
	toast_label.text = message
	toast_timer = seconds


# --- Test mode (scripts/tester.gd) -----------------------------------------------------

## Goes in or out of it: the setups are swapped for the ones there.
func _set_test_mode(on: bool) -> void:
	if on == test_mode.on:
		return
	setups = test_mode.enter(setups) if on else test_mode.leave()
	_derive_setups()
	menu.refresh(_menu_state())


## Is your car using a test driver's settings? Never online: everyone there
## drives the standard cars.
func _testing() -> bool:
	return online == null and test_mode.on and tester.changes(CarPhysics.feel_of(speed_class))


## The numbers your own car drives with (the computer's cars use `derived`).
func _own_car() -> CarSetup.Derived:
	return derived_test if _testing() else derived


## The petrol engine's turns a second, for the sound (0: an electric car).
func _engine(c: CarPhysics.State, top_speed: float) -> float:
	var part := _own_part()
	return CarPhysics.engine_revs(c.forwardSpeed, c.throttle, top_speed, part.engage, c.spin, c.bog) / 60.0 if part.petrol else 0.0


func _own_part() -> CarSetup.Derived:
	return _own_car().of(CarPhysics.feel_of(speed_class))


## Your car's wheelbase as it's set (m).
func _own_wheelbase() -> float:
	return CarSetup.mtc_base(setup.get("mtcBase")) / 1000.0 if speed_class == "mtc" else _own_part().L


func _class_label() -> String:
	# (the MTC's and Modified's say which motor it has)
	return ("TEST · " if test_mode.on and online == null else "") + str(CarPhysics.SPEED_CLASSES[speed_class].label).replace("21.5T/17.5T", str(setup.motor)).replace("Open", str(setup.motor))


## What a class drives with ("": every class), now its setup's changed: held to the race meeting's rules, and with Test
## mode's numbers on it.
func _derive_setups(only := "") -> void:
	for c: String in setups if only == "" else [only]:
		_derived[c] = CarSetup.derive(CarSetup.held_to(setups[c], c, online.limits(c) if online != null else {}))
		_derived_test[c] = CarSetup.derive(setups[c], tester.values)


## In a race meeting: the car is the one for the class we're racing next, and its
## setup is held to the host's rules.
func _follow_meeting() -> void:
	var limits := JSON.stringify(online.event.config.get("limits", {})) if online != null and online.event != null and online.event.stage != "done" else ""
	if limits != _held_key:
		_held_key = limits
		menu.set_limits(online.event.config.get("limits", {}) if limits != "" else {})
		_derive_setups()
	if online == null:
		return
	var cls: String = online.meeting_class()
	if cls == "" or cls == speed_class or not CarPhysics.suits_track(cls, current_track):
		return
	speed_class = cls
	session.speed_class = cls
	online.livery = _my_livery() if Liveries.is_stock(_my_livery()) else "blaze"
	menu.refresh(_menu_state())
	if not online.phase in ["countdown", "racing"]:
		_reset_car()
		laps = 0
		last_lap = null
		best_lap = null
		sectors.forget()
		_begin_laps("Online practice")
		_toast("You're in the %s car now" % CarSetup.CLASSES[cls])


func _tester_changed() -> void:
	_derived_test = CarSetup.derive_all(setups, tester.values)


func _tester_drive(cls: String) -> void:
	if online != null:
		return
	if session_mode in ["open", "timed", "race"] and session_state != "done" and speed_class == cls:
		_set_menu(false)
		return
	from_designer = false
	if menu.start_test(cls):
		return
	settings.single.speed_class = cls
	_save_settings()
	var track: Dictionary = current_track
	if not CarPhysics.suits_track(cls, track):
		track = outdoor_tracks.filter(func(t) -> bool: return CarPhysics.suits_track(cls, t))[0]
	_start_session({"track": track, "mode": "open", "minutes": 5, "speed_class": cls, "test": true})


## The report of the settings on the page, and this session's best lap with them: [its words, as it's sent].
func _tester_report() -> Array:
	var cls := tester.speed_class()
	var label := str(CarPhysics.SPEED_CLASSES[cls].label)
	var here := {}
	if test_mode.on and session_mode != "none" and speed_class == cls and best_lap != null:
		here = {"best": float(best_lap), "laps": laps, "track": _here().get("id", ""), "title": _here().get("title", "")}
	return [tester.report(setups[cls], label, Version.current(), here.get("best", 0.0), str(here.get("title", ""))),
		tester.sent(setups[cls], label, Version.current(), "%d.%d" % [OnlineRace.DRIVES, OutdoorRooms.RULES], here)]


func _tester_copy() -> void:
	DisplayServer.clipboard_set(_tester_report()[0])
	menu.tester.say("Copied: paste it into a message")


## Sends it, and keeps a copy on this computer whether or not it gets there.
func _tester_send() -> void:
	var report := _tester_report()
	var file := Tester.save_report(report[0], str(tester.names[tester.car]))
	var kept := "" if file == "" else " There's a copy in Documents, RC Track Sim, Test reports."
	menu.tester.sending(true)
	var why: String = await menu.replay_cloud.send_report(report[1])
	menu.tester.sending(false)
	menu.tester.say(("Sent: thank you!" if why == "" else "Not sent. " + why) + kept)


# --- Sessions (open / timed practice) -------------------------------------------------

## Starts practice: {track, mode "open"|"timed", minutes, speed_class}.
## countdown: the 3-2-1-GO start (off for the development aids).
func _start_session(cfg: Dictionary, with_countdown := true) -> void:
	_end_recording()
	last_replay = {}
	var test := bool(cfg.get("test", false))
	_set_test_mode(test)
	session = cfg.duplicate()
	session_mode = cfg.mode
	_pick_class(cfg.speed_class, cfg.track)
	session.speed_class = speed_class
	if cfg.track != current_track:
		_build_world(cfg.track)
	_fresh_tank(int(cfg.get("fuel", 0)), 1, clampi(int(cfg.get("ai", 3)), 1, 5) + 1 if session_mode == "race" else 1)
	_reset_car()
	_clear_ai()
	voice.quiet()
	record_track = ""
	record_best = INF
	var info: Dictionary = CarPhysics.SPEED_CLASSES[speed_class]
	if bool(cfg.get("leaderboard", false)) and not test and client.is_signed_in() and not info.get("trial", false):
		record_track = str(current_track.get("id", ""))
		_load_record.call_deferred(record_track, speed_class)
	ghost_on = bool(cfg.get("ghost", false)) and not test and session_mode in ["open", "timed"] and built.has_start_line
	if ghost_on:
		# (by its leaderboard, so a class whose motor's changed doesn't chase a lap from before)
		ghost.open(Ghost.key_for(current_track, CarPhysics.board_of(speed_class)), str(cfg.get("ghost_of", "session")) == "session")
		ghost.make_visual(world).set_car(CarPhysics.car_of(speed_class))
	if session_mode == "race" and not _start_ai_race(cfg):
		session_mode = "open"
		session.mode = "open"
		_toast("The computer cars can't find their way round this track: open practice instead")
	laps = 0
	last_lap = null
	best_lap = null
	sectors.forget()
	lap_times = []
	lap_counted = []
	_begin_laps({"open": "Open practice", "timed": "Timed practice · %d min" % int(cfg.get("minutes", 0)), "race": _race_name()}[session_mode])
	last_cross = -1.0
	end_time = INF
	heat_no += 1
	progress_log = {}
	session_state = "countdown" if with_countdown else "running"
	# Timed practice is run like a heat and a race like a final: held on the
	# line for the last 30 seconds, a final with a random pause at the end.
	countdown = 3.0 if session_mode == "open" else 30.0
	start_pause = 0.0
	solo_order = []
	race_done = false
	flag_at = -1.0
	if session_mode == "race":
		start_pause = randf_range(OnlineRace.FINAL_PAUSE_MS[0], OnlineRace.FINAL_PAUSE_MS[1]) / 1000.0 - OnlineRace.FINAL_BEEPS_END_MS / 1000.0
	if not with_countdown:
		go_time = sim_time
		if session_mode == "timed":
			end_time = go_time + cfg.minutes * 60.0
	_set_menu(false)
	if with_countdown and session_mode == "open":
		_beep(880.0, 0.15)


func _begin_laps(what: String) -> void:
	lap_log.begin(what, str(current_track.get("name", "")), _class_label())


func _update_session(dt: float) -> void:
	if session_mode == "none" or menu_open:
		return
	if session_state == "countdown":
		var before := ceili(countdown)
		countdown -= dt
		if countdown <= -start_pause:
			session_state = "running"
			go_time = sim_time
			_show_about(false)
			end_time = go_time + session.minutes * 60.0 if session_mode == "timed" else INF
			if session_mode == "race":
				# From a grid past the line the race clock runs from GO, so
				# the first crossing completes lap 1.
				if ai_grid_ahead:
					lap_start = sim_time
					lap_whole = false
					gates.begin_at(Vector2(car.x, car.y))
					sectors.begin(sim_time, false)
				for d in ai_cars:
					if d.grid_ahead:
						d.lap_start = sim_time
			if session_mode == "open": # (the announcer does the others)
				_beep(1320.0, 0.5)
		elif session_mode == "open" and ceili(countdown) != before:
			_beep(880.0, 0.15)
	elif session_state == "running" and sim_time >= end_time:
		session_state = "final"
		_beep(1100.0, 0.25)


## The car crossed the start/finish line (forwards).
func _line_crossed() -> void:
	if session_mode == "timed" and session_state == "final":
		session_state = "done"
		_beep(1320.0, 0.8)
		var track_name: String = str(current_track.get("name", ""))
		menu.show_results({
			"track": track_name if track_name.strip_edges() != "" else "(unnamed track)",
			"minutes": session.minutes, "laps": laps, "total": sim_time - go_time,
			"best": best_lap, "lap_times": lap_times.duplicate(), "lap_valid": lap_counted.duplicate(),
		})
		_set_menu(true)


func _session_text() -> String:
	match session_mode:
		"online":
			if online == null:
				return ""
			var now := RoomConnection.now_ms()
			if race.active and race.watching:
				var what: String = online.race_title if online.race_title != "" else "The race"
				if now < race.start_at:
					return "%s %s · watching" % [what, _until_start(now)]
				return "Watching %s" % what + (" · %s left" % _clock_text(race.minutes * 60.0 - (now - race.start_at) / 1000.0) if race.minutes > 0 else "")
			if race.active:
				if now < race.start_at:
					return "%s %s" % [online.race_title if online.race_title != "" else "Race", _until_start(now)]
				var position := 0
				for i in online.standings.size():
					if online.standings[i].self:
						position = i + 1
				var count: int = maxi(1, online.standings.size())
				if race.finished:
					return "Finished P%d of %d" % [position, count]
				if race.rolling and now < race.release_at:
					return "Wait to be called"
				if race.minutes > 0:
					var left: float = race.minutes * 60.0 - _race_clock()
					return "P%d of %d · %d lap%s · %s" % [position, count, laps, "" if laps == 1 else "s",
						(_clock_text(left) + " left") if left > 0.0 else "finish this lap"]
				if online.flag_at >= 0.0:
					return "P%d of %d · finish this lap" % [position, count]
				return "P%d of %d · Lap %d/%d" % [position, count, mini(laps + 1, race.laps), race.laps]
			var until = online.next_left()
			var due = online._next_due()
			if due != null and until != null:
				return "%s in %s%s · %s" % [RaceEvent.race_title(due), _clock_text(until), " (on hold)" if online.next_held >= 0.0 else "",
					"watching" if sidelined else "practice"]
			match online.phase:
				"results":
					return "%s · results" % online.room_name()
			if online.practice_on():
				return "Practice · %s left" % _clock_text(online.practice_left())
			return "%s · lobby (free practice)" % online.room_name()
		"open":
			return "Open practice" if session_state != "countdown" else "Get ready…"
		"race":
			if session_state == "countdown":
				return "Race · starts in %s" % _clock_text(countdown) if countdown > 0.0 else "Race · stand by"
			if session_state == "done":
				return "Race · finished"
			if race_done:
				return "Finished P%d of %d" % [_race_position(), ai_cars.size() + 1]
			if flag_at >= 0.0:
				return "P%d of %d · finish this lap" % [_race_position(), ai_cars.size() + 1]
			if race_minutes > 0:
				return "P%d of %d · %d lap%s · %s left" % [_race_position(), ai_cars.size() + 1, laps, "" if laps == 1 else "s", _clock_text(race_minutes * 60.0 - (sim_time - go_time))]
			return "P%d of %d · Lap %d/%d" % [_race_position(), ai_cars.size() + 1, mini(laps + 1, race_laps), race_laps]
		"timed":
			match session_state:
				"countdown":
					return "Timed practice · starts in %s" % _clock_text(countdown)
				"running":
					var left := maxf(0.0, end_time - sim_time)
					return "Timed practice · %d:%02d left" % [floori(left / 60.0), floori(fmod(left, 60.0))]
				"final":
					return "Timed practice · FINAL LAP"
				"done":
					return "Timed practice · finished"
	return ""


## "starts in 0:12", then (a final's random pause) "stand by".
func _until_start(now: float) -> String:
	return "starts in %s" % _clock_text((online.count_to - now) / 1000.0) if now < online.count_to else "· stand by"


## Race control's voice and beeps: an online event's races, timed practice and
## races against the computer (you are car 1, the computer's cars 2 on).
func _announce() -> void:
	var now = null
	if online != null:
		now = online.announcement()
	elif session_mode == "timed" and not menu_open:
		var going := session_state != "countdown"
		now = {"id": "solo%d" % heat_no, "name": "timed practice", "kind": "solo", "gap": 30.0,
			"left": null if going else countdown, "since": sim_time - go_time if going else null,
			"minutes": session.minutes, "order": [1], "standings": [1], "finished": [], "over": null}
	elif session_mode == "race" and (not menu_open or session_state == "done"):
		var going := session_state != "countdown"
		var id := "solo%d" % heat_no
		var finished := [1] if race_done else []
		for i in ai_cars.size():
			if ai_cars[i].finished:
				finished.append(i + 2)
		now = {"id": id, "name": "the race", "kind": "final", "gap": 30.0,
			"left": null if going else countdown, "since": sim_time - go_time if going else null,
			"minutes": race_minutes, "order": [], "standings": [], "finished": finished,
			"over": {"id": id, "order": solo_order} if session_state == "done" else null}
	if now != null:
		voice.play(announcer.tick(now))


## The race information board and the TV (about ten times a second).
func _update_boards() -> void:
	var state: Dictionary = _replay_board() if _replaying() else (online.board_state() if online != null else _solo_board())
	if info_board != null:
		info_board.show_state(state)
	if race_tv != null:
		race_tv.show_state(state)
	if timing_board != null:
		timing_board.show_state(state)


## The same for single player: you are car 1, the computer's cars 2 on.
func _solo_board() -> Dictionary:
	var out := {"timer": null, "number": 0, "round": 0, "laps": 0, "title": str(current_track.get("name", "")), "caption": "", "rows": []}
	if session_mode == "none":
		return out
	var waiting := session_state == "countdown"
	match session_mode:
		"open":
			out.caption = "Open practice"
		"timed":
			out.caption = "Timed practice · %d min" % session.minutes
		"race":
			out.caption = _race_name()
	if session_state != "done":
		board_clock = ceilf(maxf(0.0, countdown)) if waiting else sim_time - go_time
	out.timer = board_clock
	var cars := _solo_cars()
	out.laps = cars.reduce(func(most: int, c) -> int: return maxi(most, int(c.laps)), 0)
	out.rows = RaceBoard.rows(cars, session.minutes * 60.0 if session_mode == "timed" else 0.0)
	return out


## You and the computer's cars, in race order.
func _solo_cars() -> Array:
	var cars := [{"id": "1", "car": 1, "name": _driver_name() if client.is_signed_in() else "You", "laps": laps, "cross": last_cross if laps > 0 else -1.0,
		"best": best_lap if best_lap != null else -1.0, "at": 0.0, "finished": race_done}]
	if not ai_cars.is_empty() and ai_line != null:
		cars[0].at = RaceEnd.place(laps, last_cross, race_done, _progress(car, laps, lap_start != null))
		for i in ai_cars.size():
			var d = ai_cars[i]
			cars.append({"id": str(i + 2), "car": i + 2, "name": d.name, "laps": d.laps, "cross": d.last_cross,
				"best": d.best_lap if d.best_lap != null else -1.0, "finished": d.finished,
				"at": RaceEnd.place(d.laps, d.last_cross, d.finished, _progress(d.car, d.laps, d.lap_start != null, d.index))})
		cars.sort_custom(func(a, b) -> bool: return a.at > b.at)
	return cars


## A short start-light beep.
func _beep(freq: float, length: float) -> void:
	if float(settings.volume) <= 0.0:
		return
	var rate := 22050
	var n := int(rate * length)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var amp := minf(1.0, minf(i / 200.0, (n - i) / 400.0))
		var v := int(sin(TAU * freq * i / rate) * amp * 0.35 * float(settings.volume) * 32767.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	beeper.stream = wav
	beeper.play()


# --- Online rooms --------------------------------------------------------------------

## The name other drivers see (as the website: username, else the email's first part).
func _driver_name() -> String:
	var n: String = client.username if client.username != "" else client.email.get_slice("@", 0)
	return (n if n != "" else "Driver").substr(0, 24)


## The website's RoomTrack: the track as a room carries it.
static func _room_track(t: Dictionary) -> Dictionary:
	if OutdoorRooms.id_of(t) != "":
		return OutdoorRooms.to_room(t)
	var arrow = t.directionArrow
	var out := {
		"name": str(t.name).strip_edges() if str(t.name).strip_edges() != "" else "RC track",
		"trackLength": float(t.trackLength),
		"trackWidth": float(t.trackWidth),
		"rostrum": t.rostrum,
		"rostrumHeight": RostrumStand.normalise(t.get("rostrumHeight")),
		"hallMargins": t.get("hallMargins"),
		"hallBoards": t.get("hallBoards"),
		"pitTables": t.get("pitTables", []),
		"viewPoints": t.get("viewPoints", []),
		"directionArrow": {"x": float(arrow.x), "y": float(arrow.y), "rotation": float(arrow.rotation)} if arrow is Dictionary else null,
		"startLine": TrackGeometry.clean_start_line(t.get("startLine")),
		"gridPositions": TrackGeometry.clean_grid(t.get("gridPositions")),
		"pieces": ArcPiece.for_room(t.pieces, float(t.trackLength), float(t.trackWidth)),
	}
	var laid := FlexPiece.laid_for_room(t.pieces)
	if not laid.is_empty(): # (older versions leave it out)
		out["laid"] = laid
	if HallKind.normalise(t.get("hall")) != HallKind.CLUB: # (older versions draw the club hall round it)
		out["hall"] = t.hall
		if t.get("hallTurned") == true:
			out["hallTurned"] = true
	return out


## cfg: the single player page's {track, speed_class, ...} (picked to host on).
func _host_room(cfg: Dictionary) -> void:
	if online_busy or online != null:
		return
	online_busy = true
	menu.back() # from the track list to the multiplayer page
	menu.set_online_busy(true)
	OutdoorRooms.prepare()
	while not OutdoorRooms.ready():
		await get_tree().process_frame
	var conn := RoomConnection.new()
	add_child(conn)
	var my_name := _driver_name()
	var err: String = await conn.host(client, my_name, _room_track(cfg.track), menu.host_password())
	online_busy = false
	if err != "":
		conn.queue_free()
		menu.set_online_busy(false, err)
		return
	_pick_class(cfg.speed_class, cfg.track)
	_enter_room(conn, my_name, cfg.track)
	if cfg.get("meeting", false):
		online.create_event()
		menu.open_event()


## arg: {code, password}, or just the code.
func _join_room(arg) -> void:
	var raw: String = str(arg.code) if arg is Dictionary else str(arg)
	var password: String = str(arg.get("password", "")) if arg is Dictionary else ""
	if online_busy or online != null:
		return
	var room_code := RoomConnection.normalise_code(raw)
	if room_code == "":
		menu.set_online_busy(false, "That room can't be found.")
		return
	online_busy = true
	menu.set_online_busy(true)
	OutdoorRooms.prepare()
	while not OutdoorRooms.ready():
		await get_tree().process_frame
	var conn := RoomConnection.new()
	add_child(conn)
	var my_name := _driver_name()
	var err: String = await conn.join(client, room_code, my_name, func(raw) -> String: return _read_room_track(raw).error, password)
	online_busy = false
	if err != "":
		await conn.leave()
		conn.queue_free()
		menu.set_online_busy(false, err)
		return
	_enter_room(conn, my_name, _read_room_track(conn.room_info.track).track)


## The track a room is on, ready to build: {track, error (why it can't be)}.
static func _read_room_track(raw) -> Dictionary:
	if OutdoorRooms.is_outdoor_room(raw):
		return OutdoorRooms.from_room(raw)
	var track = TrackLoader.normalise(raw) if raw is Dictionary else null
	return {"track": track, "error": "" if track != null else "That room's track couldn't be read."}


## In the room: drive its track freely until the host starts a race.
func _enter_room(conn: RoomConnection, my_name: String, track: Dictionary) -> void:
	speed_class = CarPhysics.class_on(picked_class, track)
	online = OnlineRace.new()
	# Other players see a custom livery as the stock blue one (for now).
	online.livery = _my_livery() if Liveries.is_stock(_my_livery()) else "blaze"
	add_child(online)
	online.setup(conn, client.uid, my_name, _room_track(track))
	online.race_start.connect(_on_race_start)
	online.lobby.connect(func() -> void:
		if race.active and race.watching:
			_reset_car()
		if race.active:
			_begin_laps("Online practice")
		race.active = false
		_room_tank(true))
	online.practice_start.connect(_on_practice_start)
	online.changed.connect(_on_online_changed)
	online.event_save.connect(_save_event)
	online.late_driver.connect(func(called: String) -> void:
		_toast("%s has joined: put them in a heat on the race event page" % called))
	online.track_changed.connect(func(raw: Dictionary) -> void:
		var moved := _read_room_track(raw)
		if moved.track == null:
			online.message = moved.error + " Leave the room and join it again."
			return
		_move_room(moved.track))
	_last_phase = online.phase
	menu.set_online_busy(false)
	menu.set_online(online)
	_end_recording()
	last_replay = {}
	_was_practice = false
	session = {"track": track, "mode": "online", "minutes": 0, "speed_class": speed_class}
	session_mode = "online"
	session_state = "running"
	if track != current_track:
		_build_world(track)
	_reset_car()
	_room_tank(true)
	laps = 0
	last_lap = null
	best_lap = null
	sectors.forget()
	_begin_laps("Online practice")


## Host: everyone in the room to another track (cfg: as _host_room's).
func _change_room_track(cfg: Dictionary) -> void:
	if online == null or not online.is_host():
		return
	menu.back() # from the track list to the room
	var room := online
	var err: String = await room.change_track(_room_track(cfg.track))
	if online != room: # (left it meanwhile)
		return
	if err != "":
		room.say(err)
		return
	_pick_class(cfg.speed_class, cfg.track)
	_move_room(cfg.track)


## The room we're in is on this track now.
func _move_room(track: Dictionary) -> void:
	speed_class = CarPhysics.class_on(picked_class, track)
	session.speed_class = speed_class
	online.track = _room_track(track)
	online.livery = _my_livery() if Liveries.is_stock(_my_livery()) else "blaze"
	_end_recording()
	last_replay = {}
	race.active = false
	_was_practice = false
	session.track = track
	for id in remotes.keys():
		_free_remote(id)
	if track != current_track:
		_build_world(track)
	_reset_car()
	_room_tank(true)
	laps = 0
	last_lap = null
	best_lap = null
	sectors.forget()
	_begin_laps("Online practice")
	_toast("The room has moved to %s" % online.track.name)
	menu.set_online(online)


func _leave_room() -> void:
	if online == null:
		return
	var leaving := online
	_end_recording()
	last_replay = {}
	online = null
	race.active = false
	sidelined = false
	room_drivers.stop()
	speed_class = CarPhysics.class_on(picked_class, current_track)
	_follow_meeting()
	voice.quiet()
	for id in remotes.keys():
		_free_remote(id)
	if colliders != null:
		colliders.set_dynamic(PackedFloat64Array())
	menu.set_online(null)
	session_mode = "none"
	_fresh_tank(0)
	_reset_car()
	_set_menu(true, "home")
	menu.go("multi")
	await leaving.leave()
	leaving.connection.queue_free()
	leaving.queue_free()


## m:ss for a countdown.
static func _clock_text(seconds: float) -> String:
	var s := maxi(0, ceili(seconds))
	return "%d:%02d" % [s / 60, s % 60]


func _on_race_start(slot: int, start_at_local: float, race_laps: int, race_minutes: int) -> void:
	_put_on_grid(slot, start_at_local, race_laps, race_minutes)
	_room_tank(true)
	if not online.computers().is_empty() and not room_drivers.begin(self, online, _start_spots(maxi(online.grid_size, 1), online.rolling), start_at_local):
		_toast("The computer drivers can't find their way round this track")


func _put_on_grid(slot: int, start_at_local: float, race_laps: int, race_minutes: int) -> void:
	if slot < 0:
		# Not in this race: watch it (the camera follows the leader).
		race = {"active": true, "start_at": start_at_local, "laps": race_laps, "minutes": race_minutes, "last_cross": -1.0,
			"finished": true, "go": false, "count": 0, "watching": true, "time_up": false, "rolling": online.rolling,
			"release_at": start_at_local, "own_start": -1.0, "ahead": false, "released": true}
		_set_menu(false)
		return
	var spots := _start_spots(maxi(online.grid_size, slot + 1), online.rolling)
	var pose: Dictionary = spots.poses[slot]
	car = _new_car(pose.x, pose.y, pose.heading)
	prev_x = car.x
	prev_y = car.y
	prev_heading = car.heading
	trail.clear()
	laps = 0
	lap_start = null
	lap_valid = true
	last_lap = null
	sectors.begin(-INF)
	if built.has_start_line:
		previous_side = _line_side(car.x, car.y)
	var release: float = start_at_local + (slot * StartSpots.RELEASE_SECONDS * 1000.0 if online.rolling else 0.0)
	race = {"active": true, "start_at": start_at_local, "laps": race_laps, "minutes": race_minutes, "last_cross": -1.0,
		"finished": false, "go": false, "count": 0, "watching": false, "time_up": false, "rolling": online.rolling,
		"release_at": release, "own_start": release, "ahead": spots.ahead[slot], "released": slot == 0}
	cam_initialised = false
	_begin_laps("%s · %s" % [online.race_title if online.race_title != "" else "Race",
		"%d min" % race_minutes if race_minutes > 0 else "%d laps" % race_laps])
	_set_menu(false)


var _was_practice := false


## The host starts a timed practice: everyone to the start, lap times afresh.
func _on_practice_start(slot: int, count: int) -> void:
	# (Outdoors from the start line, where heats start; indoors on the grid.)
	var pose: Dictionary = _start_spots(maxi(count, slot + 1), outdoor != null).poses[maxi(0, slot)]
	_reset_car()
	car = _new_car(pose.x, pose.y, pose.heading)
	prev_x = car.x
	prev_y = car.y
	prev_heading = car.heading
	previous_side = _line_side(car.x, car.y) if built.has_start_line else 0.0
	laps = 0
	last_lap = null
	best_lap = null
	sectors.forget()
	_room_tank(true)
	_begin_laps("Practice · %d min" % online.practice.minutes)
	_beep(1320.0, 0.5)
	voice.say("Practice has started. %d minutes" % online.practice.minutes)
	_set_menu(false)


func _on_online_changed() -> void:
	if online == null:
		return
	_follow_meeting()
	if not race.active:
		_room_tank()
	if online.practice_on() != _was_practice:
		_was_practice = online.practice_on()
		if online.practice != null and not _was_practice:
			_beep(990.0, 0.6)
			voice.say("Practice is over")
	if online.phase == "results" and _last_phase != "results":
		if race.active and not race.watching:
			lap_log.finish(online.standings.map(func(r) -> Dictionary:
				return {"name": r.name, "laps": int(r.laps), "time": float(r.time) if r.get("time") != null else 0.0, "best": float(r.best), "you": bool(r.self)}))
		_set_menu(true, "home")
		menu.go("multi")
		if online.event != null:
			menu._on_multi_request("event", null)
	_last_phase = online.phase


## Host: saves the race event to the website (after qualifying, and at the end).
var _saved_events := {}
func _save_event() -> void:
	if online == null or online.event == null:
		return
	var ev: Dictionary = online.event.duplicate(true)
	var first: bool = not _saved_events.has(ev.id)
	var code: int = await client.save_event(ev, online.self_name, online.connection.code, first)
	if code == 200:
		_saved_events[ev.id] = true
		_toast("Results saved" if ev.stage == "done" else "Qualifying results saved")
	else:
		_toast("Couldn't save the results (%d)" % code)


## Countdown beeps and GO; true while the car is held on the grid.
func _update_race() -> bool:
	if not race.active:
		return false
	if online == null or online.phase not in ["countdown", "racing"]:
		race.active = false
		if race.watching:
			_reset_car() # (it was on the leader)
		_room_tank(true)
		_begin_laps("Online practice")
		return false
	var now := RoomConnection.now_ms()
	if now < race.start_at:
		var secs := ceili((race.start_at - now) / 1000.0)
		if online.race_index < 0 and secs <= 3 and secs != race.count: # (the announcer does an event's)
			race.count = secs
			_beep(880.0, 0.15)
		return true
	if not race.go:
		race.go = true
		online.mark_racing()
		if online.race_index < 0:
			_beep(1320.0, 0.5)
		if race.ahead and not race.watching:
			lap_start = sim_time # from the grid past the line: the clock runs from now
			lap_whole = false
			gates.begin_at(Vector2(car.x, car.y))
			sectors.begin(sim_time, false)
	if race.rolling and not race.watching and not race.released:
		if now < race.release_at:
			return true
		race.released = true
	var run_from: float = race.own_start if race.rolling else race.start_at
	if race.minutes > 0 and not race.time_up and run_from >= 0.0 and now - run_from >= race.minutes * 60000.0:
		race.time_up = true
		if not race.watching:
			_beep(990.0, 0.6)
	if race.minutes <= 0 and not race.finished and online.flag_at >= 0.0:
		if not race.get("flag", false):
			race["flag"] = true
			_beep(990.0, 0.6)
		if race.last_cross > online.flag_at: # (or we were across before word of it came)
			race.finished = true
			online.finish(race.last_cross, laps)
			_beep(1320.0, 0.8)
	if race.watching:
		_follow_leader()
		return true
	return false


## Watching a race: our (hidden, parked) car sits on the leader so the
## cameras follow them.
func _follow_leader() -> void:
	var cars := online.remote_cars()
	if cars.is_empty():
		return
	var lead: Dictionary = cars[0]
	for row in online.standings:
		var found := cars.filter(func(c) -> bool: return c.id == row.id)
		if not found.is_empty():
			lead = found[0]
			break
	var p: Dictionary = lead.pose
	car = _new_car(p.x, p.y, p.heading)
	prev_x = car.x
	prev_y = car.y
	prev_heading = car.heading


## Start spots for count cars: the qualifying queue (rolling), or a finals
## grid past the line, or (a short straight) the old grid behind it.
## {poses: [{x, y, heading}], ahead: which of them are past the line}.
func _start_spots(count: int, rolling: bool) -> Dictionary:
	_join_field_thread()
	if rolling:
		return {"poses": StartSpots.queue_poses(field, built, count, CarPhysics.car_of(speed_class) in CarSetup.BIG), "ahead": _repeat(false, count)}
	var grid := StartSpots.grid_poses(field, built, count)
	if not grid.is_empty():
		return {"poses": grid, "ahead": grid.map(_is_past_line) if built.own_grid or not built.grid_marks.is_empty() else _repeat(true, count)}
	var poses: Array = []
	for i in count:
		poses.append(_grid_pose(i))
	return {"poses": poses, "ahead": _repeat(false, count)}


static func _repeat(value: bool, count: int) -> Array:
	var out: Array = []
	out.resize(count)
	out.fill(value)
	return out


## Whether a grid place is past the start line (its first crossing then
## completes lap 1) or still has to reach it: near the line by which side
## it's on, further off by which half of the lap it's in.
func _is_past_line(pose: Dictionary) -> bool:
	if not built.has_start_line or built.grid_behind:
		return false
	if built.grid_ahead:
		return true
	var side := _line_side(pose.x, pose.y)
	if (_within_line(pose.x, pose.y) and absf(side) < 2.0) or ai_line == null or ai_line_built != built or not ai_line.ok:
		return side >= 0.0
	return ai_line.nearest(Vector2(pose.x, pose.y)) < ai_line.points.size() / 2


## Grid slots behind the start line: two staggered columns (as the web sim),
## where the straight past the line is too short for a grid.
func _grid_pose(slot: int) -> Dictionary:
	_join_field_thread()
	var heading: float = built.start_heading
	var dir := Vector2(cos(heading), sin(heading))
	var normal := Vector2(-dir.y, dir.x)
	var start := Vector2(built.start_x, built.start_y)
	var side := -1.0 if slot % 2 == 0 else 1.0
	var big := CarPhysics.car_of(speed_class) in CarSetup.BIG # (over twice as long)
	var gap := 1.1 if big else 0.6
	var staggered := floorf(slot / 2.0) * gap + (slot % 2) * gap / 2.0
	for lateral in ([0.3, 0.25] if big else [0.2, 0.12]):
		var p: Vector2 = start - dir * staggered + normal * side * lateral
		if field.at(p.x, p.y) > (0.22 if big else 0.13):
			return {"x": p.x, "y": p.y, "heading": heading}
	# A narrow lane: single file.
	var q := start - dir * (slot * (1.05 if big else 0.55))
	if field.at(q.x, q.y) > (0.22 if big else 0.11):
		return {"x": q.x, "y": q.y, "heading": heading}
	return field.marshal_pose(q.x, q.y, heading, [dir.x, dir.y])


## Other drivers' cars: drawn where their packets say, and solid to ours
## (remote_states: their poses and velocities, for _collide_cars).
func _update_remotes() -> void:
	remote_states.clear()
	remote_people.clear()
	var now := RoomConnection.now_ms()
	if online != null and world != null:
		var made := false
		for other in online.remote_cars():
			var r = remotes.get(other.id)
			if r == null:
				if made: # (one a frame: a whole grid at once held the game up for most of a second)
					continue
				made = true
				var visual := CarVisual.new()
				visual.livery = other.livery
				visual.car = other.car
				world.add_child(visual)
				var tag := Label3D.new()
				tag.text = other.name
				tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				tag.font_size = 40
				tag.outline_size = 10
				tag.pixel_size = 0.0022
				tag.position = Vector3(0, 0.3, 0)
				tag.fixed_size = false
				visual.add_child(tag)
				r = {"visual": visual, "tag": tag, "seen": now, "livery": other.livery, "wheels": [0.0, 0.0]}
				remotes[other.id] = r
			r.visual.set_car(other.car)
			r.tag.position.y = 0.3 * lerpf(1.0, CarVisual.size_of(other.car), 0.6)
			if r.livery != other.livery:
				r.visual.set_livery(other.livery)
				r.livery = other.livery
			r.seen = now
			var p: Dictionary = other.pose
			r.visual.visible = true
			var other_car := CarPhysics.create_state(p.x, p.y, p.heading)
			CarPhysics.set_orientation(other_car, p.heading, float(p.get("roll", 0.0)), float(p.get("pitch", 0.0)))
			CarPhysics.fit_remote(other_car, other.car)
			other_car.z = float(p.get("z", other_car.rest_h))
			if outdoor != null and p.has("from"): # (carried on past its last packet: over the hills, not through them)
				other_car.z += _ground_height(p.x, p.y) - _ground_height(p.from.x, p.from.y)
			other_car.vx = float(p.get("vx", 0.0))
			other_car.vy = float(p.get("vy", 0.0))
			other_car.yawRate = float(p.get("yawRate", 0.0))
			remote_states.append(other_car)
			if not online.live.has(other.id):
				remote_people.append([other.id, other_car])
			r.visual.position = CarPhysics.view_origin(other_car)
			r.visual.quaternion = CarPhysics.view_quat(other_car)
			r.visual.pose_wheels(p.steer, p.wheelSpin)
			r.wheels = [p.steer, p.wheelSpin]
	for id in remotes.keys():
		var r: Dictionary = remotes[id]
		if r.seen != now:
			r.visual.visible = false
		if now - float(r.seen) > 10000.0:
			_free_remote(id)


func _free_remote(id: String) -> void:
	var r = remotes.get(id)
	remotes.erase(id)
	if r != null and is_instance_valid(r.visual):
		r.visual.queue_free()


# --- Ghost car and the computer drivers ------------------------------------------------

## Grid, line and cars for a race against the computer; false if the cars
## can't find their way round this track.
func _start_ai_race(cfg: Dictionary) -> bool:
	if not built.has_start_line:
		return false
	_join_field_thread()
	if ai_line == null or ai_line_built != built:
		ai_line = Ai.RacingLine.new()
		ai_line_built = built
		ai_line.build(field, built)
		_make_gates(ai_line, built, outdoor != null)
	if not ai_line.ok:
		return false
	race_minutes = int(cfg.get("race_minutes", 0))
	race_laps = int(cfg.get("race_laps", 5)) if race_minutes <= 0 else UNTIL_TIME
	var skill: Dictionary = Ai.SKILLS.get(str(cfg.get("skill", "medium")), Ai.SKILLS.medium)
	var count := clampi(int(cfg.get("ai", 3)), 1, 5)
	var start_index: int = _line_for_class().nearest(Vector2(built.line_cx, built.line_cy)) # (the start can be well before it)
	var spots := _start_spots(count + 1, false)
	ai_grid_ahead = spots.ahead[count]
	var level := str(cfg.get("skill", "medium"))
	if not _keep_cast or ai_cast.size() != count or ai_cast[0].level != level:
		_cast_drivers(level, count)
	var lanes := RacingLanes.new(_line_for_class(), field, outdoor.terrain if outdoor != null else null, CarPhysics.car_of(speed_class) in CarSetup.BIG)
	ai_traffic = Traffic.new(lanes, start_index)
	var can = null # what the car can do, and the ground along the line (outdoors)
	var ground = null
	if outdoor != null:
		can = OutdoorDriver.car_for(derived, speed_class)
		ground = OutdoorDriver.Ground.new(_line_for_class().points, outdoor.terrain)
	var paints := Liveries.rivals(CarPhysics.car_of(speed_class), _my_livery())
	for i in count:
		# Most of the motor's no-load speed, as a car really reaches on a straight.
		var top := float(CarPhysics.SPEED_CLASSES[speed_class].maxSpeed) * derived.of(CarPhysics.feel_of(speed_class)).maxSpeedFactor * 0.92
		var size: Dictionary = CarSetup.CARS[CarPhysics.car_of(speed_class)]
		var d: Ai.AiDriver
		if outdoor != null:
			d = OutdoorDriver.new(_line_for_class(), skill, ai_cast[i].ability, can, ground, size)
		else:
			d = Ai.AiDriver.new(_line_for_class(), skill, ai_cast[i].ability, top, size)
		d.name = AI_NAMES[i]
		d.livery = AI_LIVERIES[i] if paints.is_empty() else paints[i % paints.size()]
		d.start_index = start_index
		d.race(ai_cast[i], lanes)
		d.craft = Racecraft.new(d, lanes, d.who, i + 1)
		if fuel_minutes > 0:
			d.pit = PitStop.new(d, pits, i + 2, fuel_minutes, derived.of(CarPhysics.feel_of(speed_class)), outdoor.terrain, top / 0.92)
		var pose: Dictionary = spots.poses[i]
		d.grid_ahead = spots.ahead[i]
		d.car = _new_car(pose.x, pose.y, pose.heading)
		d.prev = Vector3(d.car.x, d.car.y, d.car.heading)
		# (drawn in its place on the grid until the start)
		d.prev_o = CarPhysics.view_origin(d.car)
		d.prev_q = CarPhysics.view_quat(d.car)
		d.previous_side = _line_side(d.car.x, d.car.y)
		var visual := CarVisual.new()
		visual.livery = d.livery
		visual.car = CarPhysics.car_of(speed_class)
		world.add_child(visual)
		var tag := Label3D.new()
		tag.text = d.name
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tag.font_size = 40
		tag.outline_size = 10
		tag.pixel_size = 0.0022
		tag.position = Vector3(0, 0.3 * lerpf(1.0, CarVisual.size_of(visual.car), 0.6), 0)
		visual.add_child(tag)
		d.visual = visual
		d.tag = tag
		# What they're like, on the grid only.
		var about := Label3D.new()
		about.text = d.who.words()
		about.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		about.font_size = 30
		about.outline_size = 8
		about.pixel_size = 0.0022
		about.position = tag.position - Vector3(0, 0.095, 0)
		visual.add_child(about)
		d.about = about
		ai_cars.append(d)
	# The player starts at the back of the grid.
	var mine: Dictionary = spots.poses[count]
	car = _new_car(mine.x, mine.y, mine.heading)
	prev_x = car.x
	prev_y = car.y
	prev_heading = car.heading
	previous_side = _line_side(car.x, car.y)
	return true


## New drivers for a race: a spread of speeds, slowest to quickest, in a random grid order,
## each with their own strengths and weaknesses.
func _cast_drivers(level: String, count: int) -> void:
	var rng := RandomNumberGenerator.new()
	var speeds: Array = []
	for i in count:
		speeds.append((float(i) + rng.randf()) / float(count))
	speeds.shuffle()
	ai_cast = speeds.map(func(quickness: float): return DriverCharacter.make(level, quickness, rng))


## Shows or hides what each computer driver is like (on the grid only).
func _show_about(on: bool) -> void:
	for d in ai_cars:
		if is_instance_valid(d.about):
			d.about.visible = on


func _clear_ai() -> void:
	ai_traffic = null
	for d in ai_cars:
		if is_instance_valid(d.visual):
			d.visual.queue_free()
	ai_cars.clear()
	if colliders != null and online == null:
		colliders.set_dynamic(PackedFloat64Array())
	if ghost.visual != null and is_instance_valid(ghost.visual):
		ghost.visual.visible = false


## Car-to-car contacts after a physics step: the computer cars and ours all
## move (equal and opposite impulses); other drivers' cars online are moved
## by their own game, so only ours takes its share here.
func _collide_cars() -> void:
	for i in ai_cars.size():
		if ai_cars[i].pit != null and ai_cars[i].pit.lifted(): # (over the pit wall)
			continue
		if fuel_lift <= 0.0:
			CarPhysics.collide_cars(car, ai_cars[i].car)
		for k in range(i + 1, ai_cars.size()):
			if ai_cars[k].pit == null or not ai_cars[k].pit.lifted():
				CarPhysics.collide_cars(ai_cars[i].car, ai_cars[k].car)
	for other in remote_states if fuel_lift <= 0.0 else []:
		CarPhysics.collide_cars(car, other, false)


func _step_ai(dt: float) -> void:
	ai_tick += 1
	if ai_tick % 25 == 1 and ai_traffic != null:
		var cars := []
		# (one that's refuelling isn't in anybody's way)
		if fuel_minutes <= 0 or (fuel_lift <= 0.0 and not (absf(car.forwardSpeed) < 6.0 and pits.among(Vector2(car.x, car.y)))):
			cars.append({"id": 0, "car": car, "laps": laps, "started": lap_start != null})
		for i in ai_cars.size():
			if ai_cars[i].pit != null and ai_cars[i].pit.in_lane():
				continue
			cars.append({"id": i + 1, "car": ai_cars[i].car, "laps": ai_cars[i].laps, "started": ai_cars[i].lap_start != null})
		ai_traffic.update(cars)
		for d in ai_cars:
			if d.craft != null:
				d.craft.think(ai_traffic)
			if d.pit != null:
				d.pit.think(0.0 if d.finished else PitStop.laps_to_go(d.laps, d.last_part, race_laps if race_minutes <= 0 else 0,
					race_minutes * 60.0 - (sim_time - go_time), flag_at >= 0.0, d.best_lap if d.best_lap != null else 20.0))
	var others: Array = ai_cars.map(func(d) -> Variant: return d.car) if fuel_minutes > 0 else []
	if fuel_minutes > 0 and fuel_lift <= 0.0:
		others.append(car)
	for d in ai_cars:
		if ai_tick % 5 == 0:
			d.ctl = d.control(dt * 5.0) if d.pit == null else d.pit.control(dt * 5.0, others)
		d.prev = Vector3(d.car.x, d.car.y, d.car.heading)
		d.prev_o = CarPhysics.view_origin(d.car)
		d.prev_q = CarPhysics.view_quat(d.car)
		if d.pit != null and d.pit.step(dt, others):
			continue
		CarPhysics.step_car(d.car, d.ctl[0], d.ctl[1], d.ctl[2], speed_class, dt, colliders, derived)
		if d.pit != null and ai_tick % 5 == 0:
			d.pit.drove(dt * 5.0)
		if CarPhysics.update_tipped(d.car, dt):
			d.back_on_line()
			if d.pit != null:
				d.pit.put_back()
			d.prev = Vector3(d.car.x, d.car.y, d.car.heading)
			d.previous_side = _line_side(d.car.x, d.car.y)
		elif (d.pit == null or not d.pit.busy()) and d.check_stuck(dt):
			if d.pit != null:
				d.pit.put_back()
			d.prev = Vector3(d.car.x, d.car.y, d.car.heading)
			d.previous_side = _line_side(d.car.x, d.car.y)
		_ai_laps(d)


func _ai_laps(d) -> void:
	var side := _line_side(d.car.x, d.car.y)
	var within := _within_line(d.car.x, d.car.y)
	var crossed: bool = within and d.previous_side < 0.0 and side >= 0.0
	# One that slid off and rejoined past the line without crossing it (the
	# inside of Tibshelf's hairpin) has still been round; and a lap has to go
	# round: going back over the line and on again isn't one. The same for one
	# shoved wide of the line at the start (Stonehaven's grid is eight abreast).
	var n: int = d.line.points.size()
	var part: float = float((maxi(d.index, 0) - d.start_index + n) % n) / n
	if part > 0.3 and part < 0.7:
		d.been_round = true
	if d.last_part > 0.8 and part < 0.2 and (d.been_round or d.lap_start == null) and not (within and absf(side) < 1.5):
		crossed = true
	d.last_part = part
	if crossed:
		if d.lap_start == null:
			d.lap_start = sim_time
		elif d.been_round and not d.finished:
			d.been_round = false
			var time: float = sim_time - d.lap_start
			d.laps += 1
			d.last_cross = sim_time - go_time
			d.best_lap = time if d.best_lap == null else minf(d.best_lap, time)
			d.lap_start = sim_time
			if RaceEnd.finishes(d.laps, d.last_cross, race_laps, flag_at):
				d.finished = true
				if flag_at < 0.0:
					flag_at = d.last_cross
					if not race_done:
						_beep(990.0, 0.6)
			recorder.lap(_record_clock(), ai_cars.find(d) + 1, d.laps, d.last_cross, time, d.best_lap)
	d.previous_side = side


## How far round a car is: laps, plus the way round this lap (the grid,
## before the first crossing, counts as just short of the line).
func _progress(c, car_laps: int, started: bool, around := -1) -> float:
	var line = ai_cars[0].line # (the one their places on it are measured along)
	var n: int = line.points.size()
	var i: int = line.nearest(Vector2(c.x, c.y), around)
	var frac := float((i - ai_cars[0].start_index + n) % n) / n
	# Right by the line, which side it's on decides: the nearest point can be
	# just over the line before the car is, or just short of it after. (Only at
	# a lap's ends: another lane can run right beside the line, as at Eastbourne.)
	var side := _line_side(c.x, c.y)
	if absf(side) < 1.0 and _within_line(c.x, c.y):
		if side >= 0.0 and frac > 0.9:
			frac = 0.0
		elif side < 0.0 and frac < 0.1:
			frac = 1.0 - 0.5 / n
	if not started and frac > 0.5:
		frac -= 1.0
	return car_laps + frac


## The club scoreboard and the race lights (outdoor tracks): cars in order
## (you are car 1, the computer's cars 2 on), the leader's laps, the gaps of
## 2nd and 3rd to the car ahead, the heat and the race clock.
func _update_club_board() -> void:
	if _replaying():
		_replay_club_board()
		return
	var racing := session_state in ["running", "final"] and session_mode != "none"
	if race_lights != null:
		race_lights.set_green(racing and not menu_open)
	if gantry_lights != null:
		gantry_lights.set_green(racing and not menu_open)
	if club_board == null or session_state == "done":
		return # (after a race the board holds its last state)
	var cars := [{"num": 1, "laps": laps, "progress": float(laps)}]
	if not ai_cars.is_empty() and ai_line != null:
		cars[0].progress = RaceEnd.place(laps, last_cross, race_done, _progress(car, laps, lap_start != null))
		for i in ai_cars.size():
			var d = ai_cars[i]
			var prog := RaceEnd.place(d.laps, d.last_cross, d.finished, _progress(d.car, d.laps, d.lap_start != null, d.index))
			cars.append({"num": i + 2, "laps": d.laps, "progress": prog})
	if session_state == "countdown":
		for c in cars:
			c.progress = 0.0
	cars.sort_custom(func(a, b) -> bool: return a.progress > b.progress)
	# Gaps: how long ago the car ahead was where this one is now.
	for c in cars:
		var log_: Array = progress_log.get(c.num, [])
		if log_.is_empty() or c.progress > log_[-1][0]:
			log_.append([c.progress, sim_time])
		while log_.size() > 600:
			log_.pop_front()
		progress_log[c.num] = log_
	var gaps := []
	for k in [1, 2]:
		if k >= cars.size() or session_state == "countdown":
			gaps.append(null)
			continue
		var ahead: Array = progress_log.get(cars[k - 1].num, [])
		var g = null
		var known := false # was the car ahead seen reaching this point?
		for j in ahead.size():
			if ahead[j][0] >= cars[k].progress:
				known = j > 0
				g = sim_time - float(ahead[j][1])
				break
		gaps.append(g if known else null)
	var order := []
	for c in cars:
		order.append(c.num)
	var leader_laps: int = cars[0].laps
	var time := -1.0
	if session_state == "countdown":
		time = session.get("minutes", 0) * 60.0 if session_mode == "timed" else 0.0
	elif racing:
		if session_mode == "timed" and is_finite(end_time):
			time = maxf(0.0, end_time - sim_time)
		else:
			time = sim_time - go_time
	club_board.show_board(order, leader_laps, gaps, heat_no, time)


func _race_position() -> int:
	return _solo_cars().find_custom(func(c) -> bool: return c.car == 1) + 1


## A race against the computer: cars still to finish, and the seconds they have.
func _still_racing() -> int:
	return ai_cars.filter(func(d) -> bool: return not d.finished).size() + (0 if race_done else 1)


## "Race · 5 laps", or "Race · 30 min"
func _race_name() -> String:
	return "Race · %d min" % race_minutes if race_minutes > 0 else "Race · %d laps" % race_laps


func _race_left() -> float:
	return flag_at + RaceEnd.WINDOW - (sim_time - go_time)


## It's over when the last car has finished, or its time is up.
func _check_race_over() -> void:
	# (over minutes: the time's up, and everyone finishes the lap they're on)
	if race_minutes > 0 and session_mode == "race" and session_state == "running" and flag_at < 0.0 and sim_time - go_time >= race_minutes * 60.0:
		flag_at = race_minutes * 60.0
		_beep(990.0, 0.6)
	if session_mode == "race" and session_state == "running" and flag_at >= 0.0 and (_still_racing() == 0 or _race_left() <= 0.0):
		_finish_ai_race()


func _finish_ai_race() -> void:
	var cars := _solo_cars()
	session_state = "done"
	var rows := cars.map(func(c) -> Dictionary:
		return {"name": _driver_name() if c.car == 1 else c.name, "you": c.car == 1, "car": c.car, "finished": c.finished, "laps": c.laps,
			"time": c.cross, "best": c.best if c.best >= 0.0 else null})
	solo_order = rows.filter(func(r) -> bool: return r.laps > 0).map(func(r) -> int: return r.car)
	var track_name: String = str(current_track.get("name", ""))
	menu.show_race_results({"track": track_name if track_name.strip_edges() != "" else "(unnamed track)",
		"laps": race_laps if race_minutes <= 0 else 0, "minutes": race_minutes, "skill": str(session.get("skill", "medium")), "rows": rows,
		"lap_times": lap_times.duplicate(), "lap_valid": lap_counted.duplicate(), "best": best_lap})
	lap_log.finish(rows.map(func(r) -> Dictionary:
		return {"name": r.name, "laps": r.laps, "time": r.time if r.finished else 0.0, "best": r.best if r.best != null else 0.0, "you": r.you}))
	_set_menu(true)


func _draw_ghost_and_ai(alpha: float) -> void:
	var ahead := CarPhysics.ahead_of(speed_class, derived)
	if ghost_on and ghost.visual != null and is_instance_valid(ghost.visual):
		var pose = ghost.pose_at(sim_time - lap_start) if lap_start != null and session_state != "countdown" else null
		ghost.visual.visible = pose != null
		if pose != null:
			ghost.visual.position = Vector3(pose.x, _ground_height(pose.x, pose.y), pose.y)
			ghost.visual.rotation = Vector3(0, -pose.heading, 0)
			ghost.visual.position += ghost.visual.basis.x * ahead
			ghost.visual.pose_wheels(pose.steer, 0.0)
	for d in ai_cars:
		var c = d.car
		var p: Vector3 = d.prev
		var jumped := Vector2(c.x - p.x, c.y - p.y).length() > 0.1 # back on the line
		var origin := CarPhysics.view_origin(c)
		var quat := CarPhysics.view_quat(c)
		d.visual.position = origin if jumped else (d.prev_o as Vector3).lerp(origin, alpha)
		d.visual.quaternion = quat if jumped else (d.prev_q as Quaternion).slerp(quat, alpha)
		d.visual.position += d.visual.basis.x * ahead
		d.visual.pose_wheels(c.steer, c.wheelSpin, c.travel)


## The tyre marks and scuffs, and the dust and clippings: from the replay's cars as
## they play (held still while it's paused), or the session's.
func _update_dust(dt: float) -> void:
	if not _replaying():
		_shift_wheels(speed_class)
	if marks != null and is_instance_valid(marks):
		if _replaying():
			marks.update_replay(replay_t, dt)
		else:
			marks.update_live(_session_cars(), dt)
	if scuffs != null and is_instance_valid(scuffs):
		if _replaying():
			scuffs.update_replay(replay_t)
		else:
			scuffs.update_live(_session_cars(), dt)
	if dust == null or not is_instance_valid(dust):
		return
	if _replaying():
		dust.update(replay_visuals, dt * replay_speed if replay_playing and not menu_open else 0.0)
		return
	dust.update(_session_cars(), dt)


## Where each car's wheels sit from its centre of mass: its marks and dust follow.
func _shift_wheels(cls: String) -> void:
	var which := CarPhysics.car_of(cls)
	var wheels := CarPhysics.wheel_places(derived.of(which), which)
	if marks != null and is_instance_valid(marks):
		marks.wheels = wheels
	if dust != null and is_instance_valid(dust):
		dust.wheels = wheels
		dust.front_drive = which in ["fwd", "mtc"]


## The session's cars as drawn: yours, the computer's and other people's.
func _session_cars() -> Array:
	var cars: Array = [car_visual]
	for d in ai_cars:
		cars.append(d.visual)
	for r in remotes.values():
		cars.append(r.visual)
	return cars


func _clear_dust() -> void:
	if dust != null and is_instance_valid(dust):
		dust.clear()


## Far cars are hard to see from the rostrum (the far side of an outdoor
## track is ~45 m away, where a car is under half a degree long), and a VR
## headset can't zoom. So, seen from the rostrum, each car is drawn a little
## bigger the further it is from the driver's eyes: nothing up to
## CAR_BOOST_NEAR, easing up to CAR_BOOST at CAR_BOOST_FAR. Drawing only;
## the physics and collisions keep the real size. (Each car's origin is
## where its wheels meet the ground, so it stays on the ground.)
const CAR_BOOST := 0.25
const CAR_BOOST_NEAR := 12.0
const CAR_BOOST_FAR := 45.0

func _boost_far_cars() -> void:
	var mode := _camera()
	var on_rostrum := (in_vr and mode != "chase" and mode != "onboard") or (not in_vr and mode == "rostrum")
	var eye := Vector3.ZERO
	if on_rostrum:
		eye = xr_cam.global_position if in_vr else desk_cam.global_position
	var visuals: Array = [car_visual]
	if ghost.visual != null and is_instance_valid(ghost.visual):
		visuals.append(ghost.visual)
	for d in ai_cars:
		visuals.append(d.visual)
	for r in remotes.values():
		visuals.append(r.visual)
	visuals.append_array(replay_visuals)
	for v in visuals:
		if v == null or not is_instance_valid(v):
			continue
		var s := 1.0
		if on_rostrum:
			s += CAR_BOOST * smoothstep(CAR_BOOST_NEAR, CAR_BOOST_FAR, eye.distance_to(v.global_position))
		v.scale = Vector3.ONE * s


# --- Watching: where from, and replays ---------------------------------------------------

## Places to watch from when not driving: the rostrum, then the track's
## marshal and spectator points (watch_spots, where each one stands).
var watch_places: Array = ["Rostrum"]
var watch_spots: Array = []
var watch_at := 0

var recorder := Replay.new()
var last_replay := {} # the session just finished, to watch from its results
var _rec_key := "" # the session being recorded
var _rec_cars: Array = [] # its cars
var _rec_laps: Array = [] # (a room's other drivers) laps recorded, and
var _rec_cross: Array = [] # when the last one ended
var _rec_clock := 0.0 # on your own: seconds of session (it stops with the menu open)
var _rec_input: Array = [0.0, 0.0, 0.0] # your throttle, brake and steering this frame
var _sticks: Array = [0.0, 0.0, 0.0] # the same as your sticks have them, for the controls overlay: before the 1:12 cars' own steering, and on the grid

var replay := {} # the one being watched
var replay_t := 0.0
var replay_playing := true
var replay_speed := 1.0
var replay_follow := -1 # a car of its cars, or -1: the leader
var replay_kept := false
var replay_visuals: Array = []
var replay_back := "" # the menu page it was opened from
var replay_panel: PanelContainer
var replay_bar: ReplayBar
var controls: ControlsOverlay # the driver's wheel and bars: yours, or in a replay the followed car's
var traces: TraceView # the charts (the monitor only), once opened
var trace_ghost: CarVisual # the lap they're comparing with, on the track beside it


func _replaying() -> bool:
	return not replay.is_empty()


func _is_watching() -> bool:
	return _replaying() or (race.active and race.watching) or sidelined


## The camera in use (replays are watched from the rostrum and the points).
func _camera() -> String:
	return "rostrum" if _replaying() else camera_mode


## The marshal or spectator point being watched from; empty: the rostrum.
func _watch_point() -> Dictionary:
	return watch_spots[watch_at - 1] if watch_at > 0 and _is_watching() and _camera() == "rostrum" else {}


## Watching: from the next place along.
func _switch_place(dir: int) -> void:
	if not _is_watching():
		return
	if _camera() != "rostrum":
		camera_mode = "rostrum"
	elif watch_places.size() > 1:
		watch_at = posmod(watch_at + dir, watch_places.size())
	else:
		_toast("Only the rostrum: this track has no marshal or spectator points")
		return
	cam_initialised = false
	hud_timer = 1.0 # (say so at once)
	if in_vr:
		_toast(watch_places[watch_at])


## Keys while watching; true if it was one of them.
func _watch_key(event: InputEventKey) -> bool:
	if not _is_watching():
		return false
	var key := event.physical_keycode
	if key == KEY_UP or key == KEY_DOWN:
		if not event.echo:
			_switch_place(-1 if key == KEY_UP else 1)
		return true
	if not _replaying():
		return false
	if (key == KEY_COMMA or key == KEY_PERIOD) and event.echo:
		_on_replay_request("step", 1 if key == KEY_PERIOD else -1)
		return true
	if key == KEY_LEFT or key == KEY_RIGHT:
		_on_replay_request("seek", replay_t + (5.0 if key == KEY_RIGHT else -5.0))
		return true
	if event.echo:
		return true
	match key:
		KEY_SPACE:
			_on_replay_request("play", null)
		KEY_HOME:
			_on_replay_request("seek", 0.0)
		KEY_F:
			_follow_next()
		KEY_T:
			_on_replay_request("traces", null)
		KEY_COMMA, KEY_PERIOD:
			_on_replay_request("step", 1 if key == KEY_PERIOD else -1)
		_:
			# Leaving, the camera key and the sound work as they do driving.
			var action := _key_action(key)
			if action == "camera":
				_switch_place(1)
			elif action == "controls":
				_show_controls(not settings.controls)
			return key != KEY_ESCAPE and not action in ["sound", "pause"]
	return true


func _follow_next() -> void:
	_on_replay_request("follow", posmod(replay_follow + 2, replay.cars.size() + 1) - 1)


## A gamepad's d-pad or a VR stick: up and down change where from; in a replay
## left and right skip 5 seconds, and A or the trigger plays and pauses.
func _read_watch_controls() -> void:
	var act := func(id: String, up: bool, down: bool, left: bool, right: bool, play: bool, camera: bool) -> void:
		if _edge(id + "-up", up):
			_switch_place(-1)
		if _edge(id + "-down", down):
			_switch_place(1)
		# (called each time, so that a press is only seen once)
		var back := _edge(id + "-back", left)
		var on := _edge(id + "-on", right)
		var go := _edge(id + "-play", play)
		var next := _edge(id + "-next", camera)
		if not _replaying():
			return
		if back or on:
			_on_replay_request("seek", replay_t + (5.0 if on else -5.0))
		if go:
			_on_replay_request("play", null)
		if next:
			_switch_place(1)
	for id in Input.get_connected_joypads():
		var binding = bindings.get(ControllerConfig.device_key(id))
		if binding != null:
			if ControllerConfig.has_reported(id):
				act.call("watch%d" % id, false, false, false, false, false, ControllerConfig.read_bound(id, binding).camera)
		elif Input.is_joy_known(id):
			act.call("watch%d" % id, Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_UP), Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_DOWN),
				Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_LEFT), Input.is_joy_button_pressed(id, JOY_BUTTON_DPAD_RIGHT),
				Input.is_joy_button_pressed(id, JOY_BUTTON_A), Input.is_joy_button_pressed(id, JOY_BUTTON_Y))
	if in_vr:
		for c: XRController3D in [left_ctrl, right_ctrl]:
			if c.get_is_active():
				var at := c.get_vector2(&"primary") # (+y is up)
				act.call("watch-" + str(c.name), at.y > 0.6, at.y < -0.6, at.x < -0.6, at.x > 0.6,
					c.get_float(&"trigger") > 0.6, c == right_ctrl and c.is_button_pressed(&"by_button"))


# Recording (every session, for its replay)

## In a room, the room's clock: it never stops.
func _record_clock() -> float:
	return _rec_clock


## It goes on by what each frame moved the cars by, and is only eased towards the room's
## clock: that one's small unevenness would show in slow motion.
func _run_record_clock(dt: float) -> void:
	if online == null:
		if not menu_open:
			_rec_clock += dt
		return
	var room := RoomConnection.now_ms() / 1000.0
	_rec_clock += dt
	if absf(room - _rec_clock) > 0.15:
		_rec_clock = room
	else:
		_rec_clock += (room - _rec_clock) * minf(1.0, dt)


func _recorded_self() -> int:
	for i in _rec_cars.size():
		if _rec_cars[i].you:
			return i
	return 1000 # (not in it)


## Called once the cars are drawn.
func _record(dt: float) -> void:
	_run_record_clock(dt)
	var key := ""
	var to_start := 0.0 # seconds to the start signal
	if online != null:
		if race.active:
			key = "race %.0f" % race.start_at
			to_start = (race.start_at - RoomConnection.now_ms()) / 1000.0
	elif session_mode in ["open", "timed", "race"] and session_state != "done":
		key = "%s %d" % [session_mode, heat_no]
		to_start = countdown + start_pause if session_state == "countdown" else 0.0
	var clock := _record_clock()
	if key != _rec_key:
		if recorder.on() and online != null and online.phase == "results" and _rec_key.begins_with("race "):
			_record_others(clock)
		_end_recording()
		if key == "" or to_start > Replay.LEAD:
			return
		_rec_key = key
		_begin_recording()
		recorder.set_start(clock)
	if not recorder.on() or (online == null and menu_open):
		return
	if to_start > 0.0:
		recorder.set_start(clock + to_start)
	var poses := PackedFloat32Array()
	var fine := PackedFloat32Array()
	var kind := CarPhysics.feel_of(speed_class)
	for i in _rec_cars.size():
		var c: Dictionary = _rec_cars[i]
		if c.you:
			fine.append_array(Telemetry.row(car, car_visual, _rec_input, speed_class, _own_part(), setup))
		elif online == null and i <= ai_cars.size():
			var d = ai_cars[i - 1]
			fine.append_array(Telemetry.row(d.car, d.visual, d.ctl, speed_class, derived.of(kind), setup))
		var visual = null
		var wheels := [0.0, 0.0]
		if c.you:
			visual = car_visual
			wheels = [car.steer, car.wheelSpin]
		elif online != null:
			var r = remotes.get(c.id)
			if r != null:
				visual = r.visual
				wheels = r.wheels
		elif i <= ai_cars.size():
			visual = ai_cars[i - 1].visual
			wheels = [ai_cars[i - 1].car.steer, ai_cars[i - 1].car.wheelSpin]
		if visual == null or not is_instance_valid(visual):
			poses.append_array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0])
			continue
		var p: Vector3 = visual.position
		var q: Quaternion = visual.quaternion
		poses.append_array([p.x, p.y, p.z, q.x, q.y, q.z, q.w, wheels[0], wheels[1], 1.0 if visual.visible else 0.0])
	recorder.sample(clock, poses, fine)
	if online != null:
		_record_others(clock)


## The others' laps, as the room has them (the race is closed as the last car
## finishes: its last lap is in the results).
func _record_others(clock: float) -> void:
	for r in online.standings:
		for i in _rec_cars.size():
			if _rec_cars[i].id != r.id or _rec_cars[i].you:
				continue
			var n := int(r.laps)
			var cross := float(r.time) if r.finished and r.get("time") != null and int(recorder.info.laps) > 0 else float(r.cross)
			if n <= _rec_laps[i]:
				continue
			var time: float = cross - _rec_cross[i] if n == _rec_laps[i] + 1 and _rec_laps[i] > 0 else -1.0
			_rec_laps[i] = n
			_rec_cross[i] = cross
			recorder.lap(clock, i, n, cross, time, time if time > 0.0 and (float(r.best) <= 0.0 or time < float(r.best)) else float(r.best))


func _begin_recording() -> void:
	_rec_cars = []
	var what := "Open practice"
	var minutes := 0
	var over := 0
	if online != null:
		what = online.race_title if online.race_title != "" else "Race"
		minutes = race.minutes
		over = race.laps if minutes <= 0 else 0
		var ids: Array = online.drivers if not online.drivers.is_empty() else online.players.keys()
		for id in ids:
			if online.players.has(id):
				var p: Dictionary = online.players[id]
				_rec_cars.append({"id": id, "car": online._car_number(id), "name": str(p.name), "livery": _my_livery() if id == online.self_id else str(p.livery), "you": id == online.self_id})
	else:
		_rec_cars.append({"id": "1", "car": 1, "name": _driver_name() if client.is_signed_in() else "You", "livery": _my_livery(), "you": true})
		for i in ai_cars.size():
			_rec_cars.append({"id": str(i + 2), "car": i + 2, "name": ai_cars[i].name, "livery": ai_cars[i].livery, "you": false})
		if session_mode == "timed":
			minutes = int(session.minutes)
			what = "Timed practice · %d min" % minutes
		elif session_mode == "race":
			over = race_laps if race_minutes <= 0 else 0
			minutes = race_minutes
			what = _race_name()
	_rec_laps = _rec_cars.map(func(_c) -> int: return 0)
	_rec_cross = _rec_cars.map(func(_c) -> float: return 0.0)
	if not _rec_cars.is_empty():
		var info := {"what": what, "track": current_track.duplicate(true), "speedClass": speed_class, "minutes": minutes, "laps": over, "cars": _rec_cars,
			"fine_cars": range(_rec_cars.size()).filter(func(i) -> bool: return online == null or _rec_cars[i].you),
			"setup": setup.duplicate(true), "version": Version.current(), "test": test_mode.on and online == null, "fuel": fuel_minutes}
		if built.has_start_line:
			info.line = [built.line_cx, built.line_cy, built.line_dx, built.line_dy]
		recorder.begin(info, Replay.LONGEST if session_mode == "open" else 0.0)


func _end_recording() -> void:
	_rec_key = ""
	if recorder.on():
		_store_replay(recorder.finish())


func _store_replay(r: Dictionary) -> void:
	if r.is_empty():
		return
	last_replay = r
	if not ReplayStore.save(r):
		_toast("Couldn't save the replay")
	BestLaps.add(r)


# Playing one back

## The session so far, or the one just finished. back: the menu page to return to.
func _watch_replay(back: String) -> void:
	if online != null:
		return
	var now := recorder.so_far()
	if not now.is_empty():
		_store_replay(now) # (it goes on being recorded after)
	var r: Dictionary = now if not now.is_empty() else last_replay
	if r.is_empty():
		_toast("Nothing to watch yet: drive a little first")
		return
	_start_replay(r, back)


func _open_replay(id: String) -> void:
	if online != null:
		_toast("Leave the room to watch a replay")
		return
	var r := ReplayStore.open(id)
	if r.is_empty():
		_toast("That replay can't be read")
		return
	if r.track != current_track:
		_build_world(r.track)
	_start_replay(r, "replays")


## Shares one of yours: {id, setup, names}.
func _share_replay(what: Dictionary) -> void:
	var page = menu.share_replay
	page.sending()
	var r := ReplayStore.open(what.id)
	var error := "That replay can't be read"
	if not r.is_empty():
		if OutdoorRooms.id_of(r.track) != "":
			OutdoorRooms.prepare()
			while not OutdoorRooms.ready():
				await get_tree().process_frame
		error = await menu.replay_cloud.share(r, _room_track(r.track), client.username if client.username != "" else "A driver", what.setup, what.names)
	page.sent(error)
	if error == "":
		menu.shared_replays.forget()


## One from the shared list: fetched, checked, and {} if that didn't work (the page says why).
func _fetch_shared(entry: Dictionary) -> Dictionary:
	menu.shared_replays.fetching(entry.id)
	var got: Dictionary = await menu.replay_cloud.open(entry)
	menu.shared_replays.fetching("", got.error)
	if got.note != "":
		_toast(got.note)
	return got.replay


func _watch_shared(entry: Dictionary) -> void:
	if online != null:
		_toast("Leave the room to watch a replay")
		return
	var r := await _fetch_shared(entry)
	# (gone somewhere else while it came)
	if r.is_empty() or online != null or _replaying() or not menu_open or menu.current_page() != "shared_replays":
		return
	if r.track != current_track:
		_build_world(r.track)
	_start_replay(r, "shared_replays")


func _save_shared_setup(entry: Dictionary) -> void:
	var r := await _fetch_shared(entry)
	if r.is_empty():
		return
	if not r.has("setup"):
		menu.shared_replays.fetching("", "There's no setup with that one.")
		return
	var theirs := str(r.setup.name) if str(r.setup.name) != "" else "Setup"
	var under: String = menu._pages.setup.add_saved(r.setup, "%s, %s" % [r.by, theirs], r.speedClass)
	menu.shared_replays.fetching("", "Saved as \"%s\", in Load on the %s setup sheet." % [under, CarSetup.CLASSES[r.speedClass]])


func _start_replay(r: Dictionary, back: String) -> void:
	_clear_replay()
	voice.quiet()
	replay = r
	replay_back = back
	replay_t = 0.0
	_clear_dust()
	_shift_wheels(str(r.speedClass))
	if marks != null and is_instance_valid(marks):
		marks.begin_replay(r)
	if scuffs != null and is_instance_valid(scuffs):
		scuffs.begin_replay(r)
	var had := _pits_shown
	_show_pits(int(r.get("fuel", 0)) > 0 and pits != null, r.cars.size())
	_pits_shown = had # (put back when it's over)
	replay_playing = true
	replay_speed = 1.0
	replay_kept = ReplayStore.is_kept(r.id)
	replay_follow = -1
	watch_at = 0
	for i in r.cars.size():
		var c: Dictionary = r.cars[i]
		if c.you:
			replay_follow = i
		var visual := CarVisual.new()
		visual.livery = str(c.livery)
		visual.car = CarPhysics.car_of(str(r.speedClass))
		world.add_child(visual)
		if c.you and (visual.car in CarSetup.BIG or visual.car == "mtc") and str(r.speedClass) == speed_class:
			visual.set_wheelbase(_own_wheelbase())
		if r.cars.size() > 1:
			var tag := Label3D.new()
			tag.text = str(c.name)
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.font_size = 40
			tag.outline_size = 10
			tag.pixel_size = 0.0022
			tag.position = Vector3(0, 0.3 * lerpf(1.0, CarVisual.size_of(visual.car), 0.6), 0)
			visual.add_child(tag)
		replay_visuals.append(visual)
	cam_initialised = false
	hud_timer = 1.0
	_set_menu(false)


## The session's own cars come back.
func _clear_replay() -> void:
	if not _replaying():
		return
	_show_traces(false)
	controls.visible = false
	replay = {}
	_clear_dust()
	if marks != null and is_instance_valid(marks):
		marks.end_replay()
	if scuffs != null and is_instance_valid(scuffs):
		scuffs.end_replay()
	for v in replay_visuals:
		if is_instance_valid(v):
			v.queue_free()
	replay_visuals.clear()
	for d in ai_cars:
		if is_instance_valid(d.visual):
			d.visual.visible = true
	_show_pits(_pits_shown[0], _pits_shown[1], _pits_shown[2])
	cam_initialised = false
	watch_at = 0


func _stop_replay() -> void:
	var back := replay_back
	_clear_replay()
	if back == "replays":
		_set_menu(true, "home")
		menu.go_replays()
	elif back == "shared_replays":
		_set_menu(true, "home")
		menu.go_replays()
		menu.go(back)
	else:
		_set_menu(true, back)


## The bar's controls (see replay_bar.gd), the keys and the VR menu.
func _on_replay_request(what: String, arg) -> void:
	if not _replaying():
		return
	match what:
		"play":
			if replay_t >= replay.seconds:
				replay_t = 0.0
				replay_playing = true
				_clear_dust()
			else:
				replay_playing = not replay_playing
		"seek":
			replay_t = clampf(float(arg), 0.0, replay.seconds)
			cam_initialised = false
			_clear_dust()
		"speed":
			replay_speed = float(arg)
		"step": # a fiftieth of a second, standing still
			replay_playing = false
			replay_t = clampf(replay_t + int(arg) / float(Replay.FINE_HZ), 0.0, replay.seconds)
		"traces":
			_show_traces(not _tracing())
		"follow":
			replay_follow = int(arg)
			cam_initialised = false
		"place":
			watch_at = clampi(int(arg), 0, watch_places.size() - 1)
			cam_initialised = false
		"keep":
			replay_kept = bool(arg)
			if replay_kept and replay.has("by") and not ReplayStore.save(replay): # (somebody else's: it isn't with yours yet)
				replay_kept = false
				_toast("Couldn't save the replay: is the disk full?", 3.0)
			else:
				ReplayStore.keep(replay.id, replay_kept)
				_toast("Saved in Replays, on the main menu" if replay_kept else "Not saved: it goes once there are %d newer ones" % ReplayStore.RECENT, 3.0)
		"close":
			_stop_replay()
		"main_menu":
			_clear_replay()
			_on_menu_action("main_menu", null) # (ends a session it was opened from)
	hud_timer = 1.0


func _tracing() -> bool:
	return traces != null and is_instance_valid(traces) and traces.visible


## The traces, over the bottom of the replay. Only on the monitor.
func _show_traces(on: bool) -> void:
	if in_vr or not _replaying():
		on = false
	if on:
		if traces == null:
			traces = TraceView.new(settings)
			traces.cloud = menu.replay_cloud
			traces.request.connect(func(what: String, arg) -> void:
				if what == "settings":
					_save_settings()
				else:
					_on_replay_request(what, arg))
			replay_panel.get_parent().add_child(traces)
			replay_panel.get_parent().move_child(traces, replay_panel.get_index())
		traces.show_replay(replay, Telemetry.line_of(replay) if replay.has("line") else
			({"c": Vector2(built.line_cx, built.line_cy), "d": Vector2(built.line_dx, built.line_dy)} if built.has_start_line else null), _racing_line_round())
	elif traces != null:
		traces.close()
	if not on and trace_ghost != null:
		if is_instance_valid(trace_ghost):
			trace_ghost.queue_free()
		trace_ghost = null


## The racing line, once round from the start line (empty: there's none, or it isn't worked out yet).
func _racing_line_round() -> PackedVector2Array:
	var out := PackedVector2Array()
	if outdoor == null: # (that's quick)
		_join_field_thread()
	if ai_line == null or ai_line_built != built or not ai_line.ok:
		return out
	var from: int = ai_line.nearest(Vector2(built.line_cx, built.line_cy))
	for i in ai_line.points.size() + 1:
		out.append(ai_line.points[(from + i) % ai_line.points.size()])
	return out


## The other lap's car, see-through, as far into its lap as this one is.
func _show_trace_ghost() -> void:
	var pose := traces.other_pose(replay_t) if _tracing() and settings.trace_ghost else PackedFloat32Array()
	if pose.is_empty():
		if trace_ghost != null and is_instance_valid(trace_ghost):
			trace_ghost.visible = false
		return
	if trace_ghost == null or not is_instance_valid(trace_ghost):
		trace_ghost = CarVisual.new()
		trace_ghost.livery = "silver"
		trace_ghost.car = CarPhysics.car_of(str(replay.speedClass))
		world.add_child(trace_ghost)
		Ghost.see_through(trace_ghost)
	trace_ghost.visible = true
	trace_ghost.position = Vector3(pose[0], pose[1], pose[2])
	trace_ghost.quaternion = Quaternion(pose[3], pose[4], pose[5], pose[6]).normalized()
	trace_ghost.pose_wheels(pose[7], pose[8])


## The car the cameras follow: the one chosen, or whoever leads.
func _followed() -> int:
	return replay_follow if replay_follow >= 0 else int(Replay.places(replay, replay_t)[0].index)


## A frame of it: the cars where they were.
func _play_replay(dt: float) -> void:
	if replay_playing and not menu_open:
		replay_t += dt * replay_speed
		if replay_t >= replay.seconds:
			replay_t = replay.seconds
			replay_playing = false
		if _tracing():
			var again := traces.repeat_from(replay_t)
			if again >= 0.0:
				_on_replay_request("seek", again)
	accumulator = 0.0
	car_visual.visible = false
	if ghost.visual != null and is_instance_valid(ghost.visual):
		ghost.visual.visible = false
	for d in ai_cars:
		d.visual.visible = false
	for i in replay_visuals.size():
		var p := Replay.smooth_pose(replay, i, replay_t)
		var row := Replay.fine_row(replay, i, replay_t)
		var v = replay_visuals[i]
		v.position = Vector3(p[0], p[1], p[2])
		v.quaternion = Quaternion(p[3], p[4], p[5], p[6]).normalized()
		v.visible = p[9] > 0.5
		v.pose_wheels(p[7], p[8], [] if row.is_empty() else [row[F_TRAVEL], row[F_TRAVEL + 1], row[F_TRAVEL + 2], row[F_TRAVEL + 3]])
	_show_trace_ghost()
	var at = replay_visuals[_followed()]
	var nose: Vector3 = at.quaternion * Vector3.RIGHT
	view_x = at.position.x
	view_y = at.position.z
	view_heading = atan2(nose.z, nose.x)
	if menu_open and in_vr:
		_update_vr_pointer()
	hud.visible = in_vr
	if in_vr and _tracing():
		_show_traces(false)
	race_hud.visible = not in_vr and not _tracing()
	vr_controls.visible = false # (nothing in front of you as you watch in the headset)
	help_label.visible = false
	replay_panel.visible = not in_vr
	var view := {"id": replay.id, "t": replay_t, "seconds": replay.seconds, "playing": replay_playing, "speed": replay_speed, "follow": replay_follow,
		"controls_key": _keys_text("controls"), "cars": replay.cars, "place": watch_at, "places": watch_places, "kept": replay_kept, "close": "Replays" if replay_back == "replays" else "Leave the replay", "tracing": _tracing()}
	if replay_panel.visible:
		replay_bar.show_view(view)
		var window := get_viewport().get_visible_rect().size
		replay_panel.size = replay_panel.get_combined_minimum_size()
		var k := clampf(minf(window.y / RaceHud.HEIGHT, (window.x - race_hud.side * 2.0) / 1000.0), 0.6, 2.5)
		replay_panel.scale = Vector2(k, k)
		replay_panel.position = Vector2((window.x - replay_panel.size.x * k) / 2.0, window.y - (replay_panel.size.y + 14.0) * k)
		var now := Replay.fine_row(replay, _followed(), replay_t)
		controls.visible = settings.controls and not now.is_empty() and not _tracing()
		if controls.visible:
			controls.show_controls([now[F_THROTTLE], now[F_THROTTLE + 1], now[F_THROTTLE + 2]])
			_place_controls()
		if _tracing():
			traces.fit(Rect2(race_hud.side, 0.0, window.x - race_hud.side * 2.0, replay_panel.position.y - 8.0))
			traces.follow(_followed(), replay_t)
	elif menu_open:
		menu.show_replay(view)


func _replay_class() -> Dictionary:
	return CarPhysics.SPEED_CLASSES[replay.speedClass if CarPhysics.SPEED_CLASSES.has(replay.speedClass) else "club"]


## Where these are in a row of Replay.FINE.
static var F_THROTTLE := Replay.FINE.find("throttle")
static var F_TRAVEL := Replay.FINE.find("fl")
var _heard_speed := 0.0
var _heard_gain := 0.0


func _replay_sound(dt: float) -> void:
	audio.engine_runs = true
	var speed := Replay.speed(replay, _followed(), replay_t) * minf(1.0, replay_speed) if replay_playing and not menu_open else 0.0
	var top := float(_replay_class().maxSpeed)
	var heard := CarPhysics.create_state(view_x, view_y, view_heading)
	heard.vx = cos(view_heading) * speed
	heard.vy = sin(view_heading) * speed
	heard.forwardSpeed = speed
	heard.throttle = minf(0.6, speed / top)
	var engine := 0.0
	var part := CarSetup.baseline_part(replay.speedClass) if _replay_class().get("car", "") in CarSetup.BIG else null
	if part != null:
		# On the throttle or off it, from how its speed is changing.
		var gain := clampf((speed - _heard_speed) / maxf(dt, 0.001), -30.0, 30.0) if absf(speed - _heard_speed) < 3.0 else 0.0
		_heard_gain = lerpf(_heard_gain, gain, 1.0 - exp(-dt / 0.08))
		heard.throttle = clampf(0.3 + _heard_gain * 0.15, 0.0, 1.0) if speed > 0.3 else 0.0
		audio.wheel_radius = part.wheel_back
		engine = CarPhysics.engine_revs(speed, heard.throttle, top, part.engage) / 60.0
	# What the driver was really doing, if it was recorded.
	var row := Replay.fine_row(replay, _followed(), replay_t)
	var brake := 0.0
	if not row.is_empty() and replay_playing and not menu_open:
		heard.throttle = row[F_THROTTLE]
		brake = row[F_THROTTLE + 1]
		if part != null:
			engine = row[Replay.FINE.find("rpm")] / 60.0 * minf(1.0, replay_speed)
	_heard_speed = speed
	audio.update(heard, Vector3(view_x, replay_visuals[_followed()].position.y, view_y), top, float(setup.fdr), brake, dt, engine)


func _show_replay_hud() -> void:
	var index := _followed()
	var places := Replay.places(replay, replay_t)
	var p: Dictionary = places.filter(func(one) -> bool: return one.index == index)[0]
	# The session's clock: counting down to the start, then up.
	var since: float = replay_t - replay.start
	var note := ""
	if replay_t >= replay.seconds:
		note = "The end"
	elif not replay_playing:
		note = "Paused"
	elif replay_speed != 1.0:
		note = ReplayBar.speed_text(replay_speed) + " speed"
	elif since < 0.0:
		note = "to the start"
	var rows: Array = []
	if replay.cars.size() > 1:
		rows = places.map(func(one) -> Dictionary:
			var c: Dictionary = replay.cars[one.index]
			return {"car": c.car, "name": c.name, "laps": one.laps, "finished": one.finished, "you": one.index == index})
	var lap = null if p.finished or p.lapFrom < 0.0 else replay_t - p.lapFrom
	var time := _clock_text(-since) if since < 0.0 else _elapsed_text(since)
	var speed := Replay.speed(replay, index, replay_t) * 3.6
	if race_hud.visible:
		_lay_race_hud()
		race_hud.show_state({"what": "Replay · " + str(replay.what), "time": time, "note": note, "driving": true, "laps": p.laps,
			"total": replay.laps if replay.laps > 0 else null, "lap": _format_time(lap), "last": _format_time(p.last if p.last > 0.0 else null),
			"best": _format_time(p.best if p.best > 0.0 else null), "valid": true, "timing": built.has_start_line, "speed": speed,
			"speed_class": _replay_class().label, "places": rows, "camera": watch_places[watch_at]})
	toast_label.offset_top = maxf(60.0, race_hud.below_clock() + 8.0) if race_hud.visible else 60.0
	vr_hud.text = "%s  %s%s\n%s   %d lap%s   %.0f km/h\nCamera: %s" % ["Replay" if replay_playing else "Paused", time,
		"   " + ReplayBar.speed_text(replay_speed) if replay_speed != 1.0 else "", replay.cars[index].name, p.laps, "" if p.laps == 1 else "s", speed, watch_places[watch_at]]
	hud.text = vr_hud.text


func _replay_board() -> Dictionary:
	var places := Replay.places(replay, replay_t)
	var since: float = replay_t - replay.start
	return {"timer": ceilf(-since) if since < 0.0 else since, "number": 0, "round": 0, "laps": places[0].laps,
		"title": str(current_track.get("name", "")), "caption": "Replay · " + str(replay.what),
		"rows": RaceBoard.rows(places.map(func(p) -> Dictionary:
			var c: Dictionary = replay.cars[p.index]
			return {"id": c.id, "car": c.car, "name": c.name, "laps": p.laps, "cross": p.cross, "best": p.best}), replay.minutes * 60.0)}


## The same on an outdoor track's scoreboard and lights.
func _replay_club_board() -> void:
	var since: float = replay_t - replay.start
	for lights in [race_lights, gantry_lights]:
		if lights != null:
			lights.set_green(since >= 0.0)
	if club_board != null:
		var places := Replay.places(replay, replay_t)
		club_board.show_board(places.map(func(p) -> int: return int(replay.cars[p.index].car)), places[0].laps, [null, null], heat_no, maxf(0.0, since))


# --- Lap records (leaderboards on website tracks) ---------------------------------------

func _load_record(track_id: String, cls: String) -> void:
	var t: float = await client.my_lap_record(track_id, cls)
	if record_track == track_id and speed_class == cls:
		record_best = minf(record_best, t)


## A new personal best on this track: one write, only when it improves.
func _save_record(track_id: String, cls: String, time: float) -> void:
	var code: int = await client.save_lap_record(track_id, str(current_track.get("name", "")), cls, time,
		_driver_name(), str(setup.get("name", "")))
	if code == 200:
		_toast("New lap record for you · %s on the leaderboard" % _format_time(time))
	elif code == 403:
		# Someone (you, elsewhere) already has a faster one stored.
		record_best = minf(record_best, await client.my_lap_record(track_id, cls))

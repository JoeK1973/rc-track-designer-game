## An online race in a room: a port of the website's
## components/drive/onlineRace.ts (same messages and packets).
## Who's in the room, everyone's car (smoothed from their state packets), the
## shared race clock, and the lobby -> countdown -> racing -> results flow.
##
## Races are a number of laps, or timed ("minutes": when the time is up each
## driver finishes the lap they're on; the result is laps plus time). Over laps
## it's the same once the winner's done them ({"t": "flag"}, see race_end.gd;
## the host watches for cars on older versions, which don't know it). A race
## can be for some of the room only ("drivers"); the others watch. On top of
## that the host can run a race event (heats, qualifying, finals: see
## race_event.gd), sent to everyone as {"t": "event"}.
##
## A race waits for its drivers: each says when they're ready ({"t": "ready"}),
## everyone sees who is (in the roster), and the host can leave out whoever
## isn't, or take them out of the room ({"t": "removed"}, with "why" if there's a reason). Drivers on versions
## from before that (no "ready" in their hello) aren't waited for.
##
## Outside a race event the host can also run a timed practice ({"t":
## "practice"}: everyone goes to the start, a clock runs, and each driver's
## laps ({"t": "lap"}) make a list of best ones). Older versions don't know
## the message and just carry on driving.
##
## Race meetings have classes ({"t": "enter"}: a guest goes in for one, or comes
## out) and computer drivers. The host's game drives those (room_drivers.gd): for
## their race they're in the roster like everyone else ("ai": true), and their
## packets come from the host. A version from before that (no "meeting" in its
## hello) isn't entered and isn't sent the event: it watches.
##
## Anyone can come in at any time. During a race they're sent its {"t": "start"}
## again ("late": true) and watch it; during a meeting the host can put them in
## any heat or final still to come (race_event.gd, place).
extends Node

const RoomConnection = preload("res://scripts/online/room_connection.gd")
const RaceEvent = preload("res://scripts/online/race_event.gd")
const RaceBoard = preload("res://scripts/online/race_board.gd")
const RaceEnd = preload("res://scripts/race_end.gd")
const OutdoorRooms = preload("res://scripts/online/outdoor_rooms.gd")
const Liveries = preload("res://scripts/liveries.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const CarStream = preload("res://scripts/online/car_stream.gd")
const RoomList = preload("res://scripts/online/room_list.gd")

## A race is starting: grid slot (-1: you're watching), local start time
## (RoomConnection.now_ms()), laps (0 for a timed race), minutes (0 for laps).
signal race_start(slot: int, start_at_local: float, laps: int, minutes: int)
signal lobby
## A timed practice is starting: our place among the cars at the start.
signal practice_start(slot: int, count: int)
## Something on the page changed (players, phase, standings, links, message).
signal changed
## Host: the event reached a point worth saving (after qualifying, at the end).
signal event_save
## Guest: the host has moved the room to another track (as the room holds it).
signal track_changed(room_track: Dictionary)
## Host: someone's come in while a meeting's being run: they aren't in it yet.
signal late_driver(called: String)

## The car byte: older versions know only the frontie, and draw the rest as touring cars.
const CAR_IDS := ["tc", "fwd", "mtc", "f1", "classic", "tc5", "hatch5", "tour5", "lmp12", "gt12", "gt12evo", "lmgt3", "mini"]
## (After the first five, the MTC's: older versions show those blue. Only ever add to
## the end, the same as LIVERIES in the website's carModel.ts.)
const LIVERY_IDS := ["blaze", "venom", "silver", "scarlet", "sunburst", "orange", "lime", "teal", "sky", "purple", "pink", "white",
	"riptide", "magma", "venom_pro", "nebula", "tiki", "glacier", "sunset", "midas",
	"b_splash", "b_blaze", "b_venom", "b_scarlet", "b_sunburst", "b_silver", "penlines",
	"speckle", "dart", "pinstripe", "aurora", "retro",
	"ember", "greenwood", "chequer", "nineties", "cobalt",
	"apex", "regatta", "hornet", "graphite", "heritage",
	"rally", "wasp", "tiger", "candy", "ivy",
	"ss_wildfire", "ss_glacier", "ss_copper", "ss_jade", "ss_crimson", "ss_solar",
	"vn_venom", "vn_riptide", "vn_magma", "vn_orchid", "vn_gunmetal", "vn_racer",
	"gc_blaze", "gc_venom", "gc_scarlet", "gc_sunburst", "gc_silver",
	"mh_blaze", "mh_venom", "mh_scarlet", "mh_sunburst", "mh_silver"]
const SEND_INTERVAL_MS := 1000.0 / 30.0
const COUNTDOWN_MS := 4000.0
## Host: the session browser hears of changes at most this often, and that
## we're still here at least this often (a write to the database each time).
const NEWS_MS := 5000.0
const STILL_HERE_MS := 60000.0
## An event's races: this long before the start the cars are put in their
## places and held there.
const LOCK_MS := 30000.0
## Finals: the beeps stop this long before the countdown ends, then the start
## comes after a random pause of this many more.
const FINAL_BEEPS_END_MS := 3000.0
## The gap to the next race (or the comfort break) starts this long after the
## announcer has finished with the last one: who's finished, "race over" and
## the finishing order. The host's own announcer says when that is; with it off,
## it's about this long.
const AFTER_TALK_MS := 5000.0
const RACE_OVER_MS := 5500.0
const RACE_OVER_CAR_MS := 550.0
const MOST_TALK_MS := 45000.0
const FINAL_PAUSE_MS := [3000.0, 5000.0]
## Rolling starts: the gap between cars leaving the queue, and time allowed
## for the last one to reach the line.
const RELEASE_MS := 1000.0
const ROLL_IN_MS := 15000.0
const PACKET_FLOATS := 14
## After those, when it was sent: tenths of a ms by the sender's clock (older versions neither send nor read it).
const PACKET_SENT := 4 + PACKET_FLOATS * 4
## What race meetings have in them, as of this version: 2, classes and computer drivers.
const MEETING := 2
## Which version of the cars this is, in the hello and the roster: add one, here and in the website's onlineRace.ts, whenever
## any class drives differently, one only the game has too. Everyone in a room has to have the same. (Not given: before 2, the new motors, 31 Dec 2026. 3: the 1:12 cars, which only the game has, later that day. 4: the touring cars' measured downforce, and less pull in bends, 1 Jan 2027. 5: the 1:12 cars, and the MTC's and Frontie's power out of a bend, 2 Jan 2027. 6: the touring cars' too, later that day. 7: the LMGT3, LMP12 and GT12s, later still.)
const DRIVES := 7
const NOT_SAME_CARS := "This room has a different version of the cars, which drive differently. Everyone needs the latest version: update the game, or reload the website's page."
## The classes added since then: a meeting has them only while everyone in the room does.
const NEW_CLASSES := ["pro", "hatch5", "tour5"]
const LAP_OPTIONS := [3, 5, 10, 15, 20, 30, 50, 100]
const MINUTE_OPTIONS := [2, 3, 5, 8, 10, 15, 20, 30, 45, 60]
## The 1:5 cars' tanks: how many minutes a full one lasts (0: no refuelling).
const FUEL_OPTIONS := [0, 5, 10, 15, 20, 30]
const PRACTICE_OPTIONS := [3, 5, 10, 15, 20, 30]
const GRIDS := ["room", "practice", "result", "reversed", "random"]

var connection: RoomConnection
var self_id := ""
var self_name := ""
var livery := "blaze"
## Driving the front-wheel drive car (sent with each packet, so others see its shell).
var car := "tc"
## The class being driven (a new meeting is for that one), and in a meeting's
## set-up, the one of ours we'd like to try.
var speed_class := "club"
var trying := ""
var track: Dictionary = {}

## id -> {id, name, livery, index, ready (null: their version can't say), out
## (left out of the next race, not an event's, for not being ready), at (how
## many track changes they've followed; null: their version can't)}
var players := {}
## The next race is wanted, but is waiting for drivers who aren't ready.
var waiting := false
var phase := "lobby" # lobby, countdown, racing, results
var laps := 5
var race_minutes := 0 # the next race's length, not an event's (0: it's over laps)
## Host: what order the next race's grid is in (GRIDS).
var grid_by := "room"
var fuel := 0 # refuelling, for the 1:5 cars (FUEL_OPTIONS): what the host has set (fuel_on(): whether it's in use)
var race_fuel := 0 # the same for the race being run
var pits_here := false # this track has somewhere to refuel (main.gd)
var practice_minutes := 5 # host: how long the next timed practice is
## The timed practice being run, or the last one until something else starts:
## {minutes, ends_at (local time), over, rows: [{id, name, laps, best}] fastest first}.
var practice = null
var standings: Array = [] # [{id, name, laps, finished, time, self}]
var message := ""
var connected := false
var link_info := {} # id -> {name, status}
var minutes := 0 # the race's length when timed (0: a number of laps)
var drivers: Array = [] # who's racing (empty: everyone)
var race_title := ""
var event = null # the race event (race_event.gd), or null
var break_ends_at := 0.0 # local time the event's comfort break ends (0: none)
var event_race := false # the current race is the event's next race
var _over_at := 0.0 # when the last race ended, while its announcements go on (0: they're done)
var _talked := false # the announcer has said something since
var next_at := 0.0 # local time the event's next race is due to start (0: not set)
var next_held := -1.0 # or, with the countdown on hold, the ms left on it
## The event race being run, or the last one run: its index in the event's
## races (-1: the race isn't one of an event's).
var race_index := -1
var count_to := 0.0 # local time the current race's countdown reaches 0
## The current race starts as qualifying does: cars leave a queue one a
## second (in grid order) and each car's run is timed from its own first
## crossing. Otherwise a grid start, timed from the start signal.
var rolling := false
var grid_size := 0 # cars in the current race

## Host: the computer drivers' cars as they are now: id -> pose (room_drivers.gd).
var live := {}

var _samples := {} # id -> CarStream
var _last_sent := -1.0e9
var _clock := -1.0 # see tick()
var _clock_offset := 0.0 # host clock minus ours (ms)
var _best_rtt := INF
var _last_ping := -1.0e9
var _start_at_host := 0.0
var _finish_times := {}
var _finish_laps := {} # laps at the finish
var _results: Array = [] # [{id, laps, time}] from the host
var _unfinished: Array = [] # a race over laps: whose time ran out
var flag_at := -1.0 # a race over laps: its winner's time (below 0: nobody's finished)
var _rng := RandomNumberGenerator.new()
var _self_race := {"laps": 0, "lastCross": -1.0}
var _lap_log := {} # id -> {laps, cross, best}: each car's best lap this race
var _standings_key := ""
var _removed := "" # why the host took us out of the room
## Host: who can race outdoors, from their hello: id -> {outdoor, web} (outdoor_rooms.gd).
var _abilities := {}
var _practice_order: Array = [] # host: the last practice's drivers, fastest first
var _result_order: Array = [] # host: the last race's, in finishing order
var _last_grid: Array = [] # host: the race being run
## How many times the host has changed the track: the room's count, and ours.
var room_track_no := 0
var track_no := 0
var changing_track := false # host: saving the change
var _fetching := 0 # guest: the change being fetched
var _start_msg := {} # host: the race being run, for anyone who comes in during it
var _late_start := {} # guest: that, until we know the host's clock
var _said := "" # host: what the session browser was last told
var _said_at := -1.0e9


func setup(conn: RoomConnection, my_id: String, my_name: String, room_track: Dictionary) -> void:
	connection = conn
	self_id = my_id
	self_name = my_name
	track = room_track
	connected = conn.role == "host"
	conn.link_opened.connect(_on_open)
	conn.link_closed.connect(_on_close)
	conn.control.connect(_on_control)
	conn.state.connect(_on_state)
	conn.error.connect(func(m: String) -> void:
		message = m
		changed.emit())
	conn.status.connect(_on_status)
	if conn.role == "host":
		players[self_id] = {"id": self_id, "name": self_name, "livery": livery, "index": conn.assign_index(self_id), "ready": false, "out": false, "at": 0}
		_publish_roster()


func is_host() -> bool:
	return connection != null and connection.role == "host"


## "Joe's room"
func room_name() -> String:
	return RoomList.room_name(self_name if is_host() else str(connection.room_info.get("hostName", "Host")))


## Host: what the session browser says about the room (room_list.gd).
func listing() -> Dictionary:
	var state := phase if event == null else str(event.stage)
	if event == null and phase == "countdown":
		state = "racing"
	elif event == null and phase == "lobby" and practice_on():
		state = "practice"
	return {"hostName": self_name, "trackName": str(track.get("name", "")).left(60), "outdoor": OutdoorRooms.is_outdoor_room(track),
		"players": sorted_players().size(), "state": state, "classes": event.config.classes if event != null else [speed_class]}


## Host, every frame: tells it when that changes, and that we're still here.
func _tell_browser(now: float) -> void:
	if now - _said_at < NEWS_MS:
		return
	var what := listing()
	var words := JSON.stringify([what, connection.password != ""])
	if words != _said or now - _said_at > STILL_HERE_MS:
		_said = words
		_said_at = now
		connection.announce(what)


## Host: what new guests need to come in ("": nothing). Those here already stay.
func set_password(to: String) -> void:
	if is_host():
		connection.password = RoomList.tidy_password(to)
		changed.emit()


## The people in the room, in car order (not the computer's drivers).
func sorted_players() -> Array:
	var list := players.values().filter(func(p) -> bool: return p.get("ai") != true)
	list.sort_custom(func(a, b) -> bool: return int(a.index) < int(b.index))
	return list


func set_laps(n: int) -> void:
	if is_host():
		laps = n
		_publish_roster()


## The next race's length (0: it's over laps).
func set_race_minutes(n: int) -> void:
	if is_host():
		race_minutes = n
		_publish_roster()


## Refuelling, on or off, and the tank's size.
func set_fuel(n: int) -> void:
	if is_host() and n in FUEL_OPTIONS:
		fuel = n
		_publish_roster()


## The tank everyone has just now (minutes, 0: no refuelling). It has to be the same for all of them, so
## there's none while anyone's here whose version doesn't know about it.
func fuel_on() -> int:
	return fuel if not is_host() or (pits_here and without_fuel().is_empty()) else 0


## Host: the names of those.
func without_fuel() -> Array:
	return sorted_players().filter(func(p) -> bool: return p.id != self_id and _abilities.get(p.id, {}).get("fuel") != true).map(func(p) -> String: return str(p.name))


## Host: whether there's anything to choose: 1:5 cars, on a track with pits.
func fuel_matters() -> bool:
	return pits_here and (event.config.classes if event != null else [speed_class]).any(func(c) -> bool: return CarPhysics.car_of(c) in CarSetup.BIG)


func set_grid(by: String) -> void:
	if is_host() and by in GRIDS:
		grid_by = by
		changed.emit()


func set_practice_minutes(n: int) -> void:
	if is_host():
		practice_minutes = n
		changed.emit()


# --- connection events ---------------------------------------------------------------

func _on_open(_peer_id: String) -> void:
	if not is_host():
		connected = true
		message = ""
		connection.send_control({"t": "hello", "name": self_name, "livery": livery, "ready": false, "tracks": true, "late": true, "meeting": MEETING, "classes": NEW_CLASSES, "drives": DRIVES, "fuel": true, "outdoor": OutdoorRooms.versions()})
		_ping()
		changed.emit()


func _on_close(peer_id: String) -> void:
	if not is_host():
		connected = false
		message = _removed if _removed != "" else "The host has left the room."
		changed.emit()
		return
	players.erase(peer_id)
	_abilities.erase(peer_id)
	_samples.erase(peer_id)
	_publish_roster()
	if event != null:
		if event.stage == "setup":
			_sync_entries()
		elif not (phase in ["countdown", "racing"] and event_race):
			RaceEvent.remove_driver(event, peer_id)
		_publish_event()
	if phase == "racing" and (not _finish_times.is_empty() or minutes > 0):
		if _racers().all(func(pid) -> bool: return _finish_times.has(pid)):
			_publish_results()
	_check_ready()


func _on_status(peer_id: String, status: String, peer_name: String) -> void:
	link_info[peer_id] = {"name": peer_name, "status": status}
	if status == "connected" and message.begins_with("Couldn't"):
		message = ""
	changed.emit()


func _on_control(from_id: String, msg: Dictionary) -> void:
	var host := is_host()
	match str(msg.get("t", "")):
		"hello":
			if not host:
				return
			_abilities[from_id] = {"classes": msg.classes if msg.get("classes") is Array else [], "outdoor": msg.get("outdoor"), "web": msg.get("web") == true, "fuel": msg.get("fuel") == true,
				"meeting": int(msg.meeting) if msg.get("meeting") is float or msg.get("meeting") is int else 0}
			if not _same_cars(msg):
				_turn_away(from_id, str(msg.get("name", "A driver")).left(24), "their cars aren't the same version as yours. Everyone needs the latest", NOT_SAME_CARS)
				return
			# (they're told before they join; this is for versions that don't
			# look, and for someone joining just as the room moves)
			if OutdoorRooms.cant_race(track, _abilities[from_id], "") != "":
				_turn_away(from_id, str(msg.get("name", "A driver")).left(24))
				return
			var lv := str(msg.get("livery", "blaze"))
			players[from_id] = {"id": from_id, "name": str(msg.get("name", "Driver")).substr(0, 24),
				"livery": lv if lv in LIVERY_IDS else "blaze", "index": connection.assign_index(from_id),
				"ready": false if msg.get("ready") is bool else null, "out": false,
				"at": (-1 if room_track_no > 0 else 0) if msg.get("tracks") == true else null}
			_publish_roster()
			if room_track_no > 0:
				# (they may have read the room just before it changed)
				connection.send_control({"t": "track", "n": room_track_no}, from_id)
			if event != null:
				_sync_entries()
				_publish_event()
				if not _knows_meetings(from_id):
					say("%s can only watch: they need the latest version for race meetings." % str(players[from_id].name))
				elif not event.stage in ["setup", "done"] and RaceEvent.entry(event, from_id) == null:
					late_driver.emit(str(players[from_id].name))
			if _busy() and msg.get("late") == true:
				connection.send_control(_start_msg.merged({"late": true}), from_id)
				if flag_at >= 0.0:
					connection.send_control({"t": "flag", "time": flag_at}, from_id)
			if practice != null:
				_publish_practice(from_id)
		"roster":
			if host:
				return
			if not _same_cars(msg): # (the host's an older version, which lets anyone in, or a newer one)
				_removed = NOT_SAME_CARS
				connection.drop(from_id)
				return
			players.clear()
			var entries: Array = []
			for p in msg.get("players", []):
				if p is Dictionary:
					var entry := {"id": str(p.get("id", "")), "name": str(p.get("name", "Driver")),
						"livery": str(p.get("livery", "blaze")), "index": int(p.get("index", 0)),
						"ready": p.get("ready") if p.get("ready") is bool else null, "out": p.get("out") == true, "ai": p.get("ai") == true,
						"at": int(p.at) if p.get("at") is float or p.get("at") is int else null}
					players[entry.id] = entry
					entries.append(entry)
			connection.set_indices(entries)
			var n := int(msg.get("laps", 0))
			if n > 0:
				laps = n
			waiting = msg.get("waiting") == true
			room_track_no = int(msg.trackNo) if msg.get("trackNo") is float else 0
			race_minutes = int(msg.minutes) if msg.get("minutes") is float else 0
			fuel = clampi(int(msg.fuel), 0, 60) if msg.get("fuel") is float else 0
			changed.emit()
		"ready":
			if host:
				_mark_ready(from_id, msg.get("on") == true)
		"track":
			if not host and msg.get("n") is float:
				_follow_track(int(msg.n))
		"on_track":
			if host and players.has(from_id) and msg.get("n") is float:
				players[from_id].at = int(msg.n)
				_publish_roster()
		"enter":
			if host and event != null and RaceEvent.enter(event, from_id, str(msg.get("cls", "")), msg.get("on") == true):
				_publish_event()
		"practice":
			if not host:
				_on_practice(msg)
		"lap":
			if host and players.has(from_id) and msg.get("time") is float:
				_record_practice(from_id, msg.time)
		"removed":
			if not host:
				_removed = str(msg.why).left(300) if msg.get("why") is String and msg.why != "" else "The host took you out of the room."
		"ping":
			if host:
				connection.send_control({"t": "pong", "t0": msg.get("t0"), "host": RoomConnection.now_ms()}, from_id)
		"pong":
			var now := RoomConnection.now_ms()
			var t0 := float(msg.get("t0", 0.0))
			var rtt := now - t0
			if rtt < _best_rtt * 1.2 or now - _last_ping > 10000.0:
				_best_rtt = minf(_best_rtt, rtt)
				_clock_offset = float(msg.get("host", 0.0)) - (t0 + rtt / 2.0)
			if not _late_start.is_empty():
				var late := _late_start
				_late_start = {}
				_on_control(from_id, late)
		"start":
			if host:
				return
			if msg.get("late") == true and _best_rtt == INF:
				_late_start = msg # (its times are by the host's clock)
				return
			_late_start = {}
			race_fuel = clampi(int(msg.fuel), 0, 60) if msg.get("fuel") is float else 0
			var grid: Array = msg.get("grid", []) if msg.get("grid") is Array else []
			var who: Array = msg.get("drivers") if msg.get("drivers") is Array else []
			_begin_race(float(msg.get("startAt", 0.0)), int(msg.get("laps", 5)), grid,
				int(msg.get("minutes", 0)) if msg.get("minutes") is float or msg.get("minutes") is int else 0,
				who.map(func(x) -> String: return str(x)), str(msg.get("title", "")), msg.get("rolling") == true,
				float(msg.countTo) if msg.get("countTo") is float or msg.get("countTo") is int else 0.0)
		"finish":
			# (one from before a restart doesn't count)
			if host and (event_race or RoomConnection.now_ms() >= _start_at_host):
				_record_finish(from_id, float(msg.get("time", NAN)), int(msg.get("laps", -1)) if msg.has("laps") else -1)
		"results":
			if host:
				return
			_late_start = {}
			var times = msg.get("times", {})
			if times is Dictionary:
				for id in times:
					_finish_times[str(id)] = float(times[id])
			_results = []
			_unfinished = msg.get("unfinished") if msg.get("unfinished") is Array else []
			if msg.get("results") is Array:
				for r in msg.results:
					if r is Dictionary:
						_results.append({"id": str(r.get("id", "")), "laps": int(r.get("laps", 0)), "time": float(r.get("time", 0.0))})
			phase = "results"
			standings = _compute_standings()
			changed.emit()
		"flag":
			if not host and _busy() and minutes == 0 and is_finite(float(msg.get("time", NAN))):
				flag_at = float(msg.time)
		"lobby":
			if not host:
				_late_start = {}
				_to_lobby()
		"event":
			if host:
				return
			event = msg.get("event") if msg.get("event") is Dictionary else null
			if event != null:
				_numbers(event)
				RaceEvent.upgrade(event)
				practice = null
			var left = msg.get("breakLeft")
			break_ends_at = RoomConnection.now_ms() + float(left) if (left is float or left is int) and float(left) > 0.0 else 0.0
			var gap = msg.get("nextLeft")
			next_at = 0.0
			next_held = -1.0
			if gap is float or gap is int:
				if msg.get("nextHeld") == true:
					next_held = float(gap)
				else:
					next_at = RoomConnection.now_ms() + float(gap)
			changed.emit()


func _on_state(from_id: String, packet: PackedByteArray) -> void:
	if packet.size() < 4 + PACKET_FLOATS * 4:
		return
	var f := packet.slice(4, 4 + PACKET_FLOATS * 4).to_float32_array()
	var s := {"x": f[0], "y": f[1], "heading": f[2], "vx": f[3], "vy": f[4],
		"yawRate": f[5], "steer": f[6], "wheelSpin": f[7], "laps": f[8], "lastCross": f[9], "finishTime": f[10],
		"z": f[11], "roll": f[12], "pitch": f[13]}
	for v in f:
		if not is_finite(v):
			return
	var player = players.get(from_id)
	var li := int(packet[1])
	if player != null and li < LIVERY_IDS.size():
		player.livery = LIVERY_IDS[li]
	if player != null:
		player.car = CAR_IDS[packet[2]] if packet[2] < CAR_IDS.size() else "tc"
	if not _samples.has(from_id):
		_samples[from_id] = CarStream.new()
	_samples[from_id].add(s, packet.decode_u32(PACKET_SENT) / 10.0 if packet.size() >= PACKET_SENT + 4 else -1.0, clock_ms())


## The last thing a player's car said ({}: nothing yet).
func _latest(id: String) -> Dictionary:
	return _samples[id].latest() if _samples.has(id) else {}


## Every frame, first: a clock that moves on by exactly what the frame does, so
## that cars do too (the time read during a frame is a little early or late).
func tick(delta: float) -> void:
	var now := RoomConnection.now_ms()
	_clock = now if _clock < 0.0 or absf(now - _clock) > 100.0 else _clock + delta * 1000.0
	_clock += (now - _clock) * 0.05


func clock_ms() -> float:
	var now := RoomConnection.now_ms()
	return _clock if absf(now - _clock) < 500.0 else now


# --- host actions ---------------------------------------------------------------------

func _publish_roster() -> void:
	connection.send_control({"t": "roster", "players": players.values(), "laps": laps, "minutes": race_minutes, "waiting": waiting, "trackNo": room_track_no, "drives": DRIVES, "fuel": fuel_on()})
	changed.emit()


# --- another track ----------------------------------------------------------------------

## Is this player still loading the track the room has moved to?
func is_loading(p: Dictionary) -> bool:
	return p.get("at") is int and int(p.at) != room_track_no


## Why the host can't change the track just now ("" when they can).
func cant_change_track() -> String:
	if not is_host() or event != null:
		return "The track can't be changed during a race meeting."
	if _busy():
		return "Stop the race first."
	if changing_track:
		return "Changing the track…"
	var old: Array = sorted_players().filter(func(p) -> bool: return p.at == null).map(func(p) -> String: return str(p.name))
	if not old.is_empty():
		return "%s would be left behind on this track: an older version of the game can't follow." % " and ".join(old)
	return ""


## Host: who in the room can't go to this track (as a room carries it), and
## why ("" when everyone can).
func who_cant_race(to: Dictionary) -> String:
	var why: PackedStringArray = []
	for p in sorted_players():
		if p.id != self_id:
			var reason := OutdoorRooms.cant_race(to, _abilities.get(p.id, {}), str(p.name))
			if reason != "":
				why.append(reason)
	return " ".join(why)


## Host: moves everyone to another track. Returns "" or what went wrong; our own
## car is for the caller to move.
func change_track(to: Dictionary) -> String:
	var why := cant_change_track()
	if why == "":
		why = who_cant_race(to)
	if why != "":
		return why
	changing_track = true
	waiting = false
	_publish_roster()
	var saved: bool = await connection.change_track(to)
	changing_track = false
	if not saved:
		changed.emit()
		return "Couldn't change the track: check your connection and try again."
	if phase == "results":
		back_to_lobby()
	track = to
	room_track_no += 1
	track_no = room_track_no
	practice = null
	_practice_order = []
	_samples.clear()
	for p in players.values():
		if p.ready is bool:
			p.ready = false
		p.out = false
	players[self_id].at = track_no
	for p in sorted_players(): # (someone who joined while it was being saved)
		if p.id != self_id and OutdoorRooms.cant_race(to, _abilities.get(p.id, {}), "") != "":
			_turn_away(p.id, str(p.name))
	connection.send_control({"t": "track", "n": room_track_no})
	_publish_roster()
	return ""


## Guest: the room's track has changed: fetches it, and says when we're on it.
func _follow_track(n: int) -> void:
	if n <= track_no or n == _fetching:
		return
	_fetching = n
	practice = null
	waiting = false
	_samples.clear()
	message = "The host has changed the track: loading it…"
	changed.emit()
	for attempt in 4:
		var room = await connection.load_room(connection.code)
		if _fetching != n or connection.closed: # (changed again meanwhile, or we've left)
			return
		if room != null and room.track is Dictionary and not room.track.is_empty():
			_fetching = 0
			track_no = n
			message = ""
			# (someone who joined just after a change has it already)
			var had: bool = JSON.stringify(room.track) == JSON.stringify(connection.room_info.get("track"))
			connection.room_info = room
			if not had:
				track_changed.emit(room.track)
			connection.send_control({"t": "on_track", "n": n})
			changed.emit()
			return
		await get_tree().create_timer(1.5).timeout
	_fetching = 0
	message = "Couldn't load the new track. Leave the room and join it again."
	changed.emit()


func start_race() -> void:
	if is_host():
		_run_race(_grid_order(sorted_players().filter(func(p) -> bool: return not p.out).map(func(p) -> String: return p.id)))


func _run_race(grid: Array) -> void:
	if grid.is_empty():
		return
	# (everyone in it by name: someone may come in while it's on)
	var who := grid
	var start_at := RoomConnection.now_ms() + COUNTDOWN_MS
	var over_laps := 0 if race_minutes > 0 else laps
	# (its title, or older versions would call a timed race "5 laps")
	var title := "Race" if race_minutes > 0 else ""
	event_race = false
	_last_grid = grid
	race_fuel = fuel_on()
	_start_msg = {"t": "start", "startAt": start_at, "laps": over_laps, "grid": grid, "drivers": who, "minutes": race_minutes, "title": title, "fuel": race_fuel}
	connection.send_control(_start_msg)
	_begin_race(start_at, over_laps, grid, race_minutes, who, title)


## These drivers in the order the host wants the grid in. Anyone who wasn't in
## that practice or race starts at the back.
func _grid_order(ids: Array) -> Array:
	var order: Array = []
	match grid_by:
		"practice":
			order = _practice_order
		"result":
			order = _result_order
		"reversed":
			order = _result_order.duplicate()
			order.reverse()
		"random":
			order = ids.duplicate()
			_rng.randomize()
			for i in range(order.size() - 1, 0, -1):
				var k := _rng.randi_range(0, i)
				var other = order[i]
				order[i] = order[k]
				order[k] = other
	return order.filter(func(id) -> bool: return ids.has(id)) + ids.filter(func(id) -> bool: return not order.has(id))


## Host: the race again from the start, with the same grid.
func restart_race() -> void:
	if is_host() and event == null and _busy():
		_run_race(_last_grid.filter(func(id) -> bool: return players.has(id)))


## Host: the race is over now; the result is the order they're in.
func finish_now() -> void:
	if is_host() and event == null and phase == "racing":
		_publish_results()


## Host: another race like the last one, once everyone's ready.
func race_again() -> void:
	if is_host() and event == null and phase == "results":
		back_to_lobby()
		ask_to_start()


# --- timed practice ----------------------------------------------------------------------

## Is a timed practice being run?
func practice_on() -> bool:
	return practice != null and not practice.over


## Seconds left of it.
func practice_left() -> float:
	return maxf(0.0, (practice.ends_at - RoomConnection.now_ms()) / 1000.0) if practice_on() else 0.0


## Host: everyone to the start, and the clock runs from now.
func start_practice() -> void:
	if not is_host() or event != null or _busy() or changing_track:
		return
	if phase != "lobby":
		back_to_lobby()
	waiting = false
	for p in players.values():
		if p.ready is bool:
			p.ready = false
		p.out = false
	_practice_order = []
	_begin_practice(practice_minutes, practice_minutes * 60000.0)
	_publish_practice("", true)
	_publish_roster()
	practice_start.emit(sorted_players().map(func(p) -> String: return p.id).find(self_id), players.size())


## Host: that's enough practice (the times stand).
func end_practice() -> void:
	if is_host() and practice_on():
		practice.ends_at = RoomConnection.now_ms()
		practice.over = true
		_publish_practice()
		changed.emit()


func _begin_practice(length: int, left: float) -> void:
	practice = {"minutes": length, "ends_at": RoomConnection.now_ms() + left, "over": left <= 0.0, "rows": []}


func _publish_practice(to := "", starting := false) -> void:
	connection.send_control({"t": "practice", "minutes": practice.minutes, "left": maxf(0.0, practice.ends_at - RoomConnection.now_ms()),
		"rows": practice.rows, "new": starting}, to)


func _on_practice(msg: Dictionary) -> void:
	var number := func(v) -> float: return float(v) if (v is float or v is int) and is_finite(float(v)) else 0.0
	var length := int(number.call(msg.get("minutes")))
	if length <= 0:
		return
	var until: float = practice.ends_at if practice != null and msg.get("new") != true else INF
	_begin_practice(length, number.call(msg.get("left")))
	# (messages take a moment: the end never moves later, or it could end twice)
	practice.ends_at = minf(practice.ends_at, until)
	practice.over = RoomConnection.now_ms() >= practice.ends_at
	for r in msg.get("rows") if msg.get("rows") is Array else []:
		if r is Dictionary:
			practice.rows.append({"id": str(r.get("id", "")), "name": str(r.get("name", "Driver")), "laps": int(number.call(r.get("laps"))), "best": number.call(r.get("best"))})
	changed.emit()
	if msg.get("new") == true:
		practice_start.emit(sorted_players().map(func(p) -> String: return p.id).find(self_id), players.size())


## We've done a lap (seconds). One begun before the time was up counts.
func practice_lap(time: float) -> void:
	if practice == null or phase != "lobby":
		return
	if is_host():
		_record_practice(self_id, time)
	elif RoomConnection.now_ms() - time * 1000.0 < practice.ends_at:
		connection.send_control({"t": "lap", "time": time})


func _record_practice(id: String, time: float) -> void:
	# (a second's grace: a guest's lap takes a moment to arrive)
	if practice == null or not is_finite(time) or time <= 0.0 or RoomConnection.now_ms() - time * 1000.0 > practice.ends_at + (0.0 if id == self_id else 1000.0):
		return
	var at: Array = practice.rows.filter(func(r) -> bool: return r.id == id)
	if at.is_empty():
		practice.rows.append({"id": id, "name": _name_of(id), "laps": 1, "best": time})
	else:
		at[0].laps += 1
		at[0].best = minf(at[0].best, time)
	practice.rows.sort_custom(func(a, b) -> bool: return a.best < b.best)
	_practice_order = practice.rows.map(func(r) -> String: return r.id)
	_publish_practice()
	changed.emit()


# --- who's ready ------------------------------------------------------------------------

func _busy() -> bool:
	return phase in ["countdown", "racing"]


## The drivers in the next race, as far as it's known who they are (empty: no
## race to get ready for).
func due_drivers() -> Array:
	if _busy():
		return []
	if event != null:
		var next = _next_due()
		return next.drivers.filter(func(id) -> bool: return players.has(id) and players[id].get("ai") != true) if next != null else []
	return sorted_players().filter(func(p) -> bool: return not p.out).map(func(p) -> String: return p.id)


## Those of them who haven't said they're ready.
func not_ready() -> Array:
	return due_drivers().map(func(id) -> Dictionary: return players[id]).filter(func(p) -> bool: return p.ready is bool and not p.ready)


## "Sam and Alex aren't ready" while the race waits for them ("" when it isn't).
func wait_text() -> String:
	var missing: Array = not_ready() if waiting else []
	if missing.is_empty():
		return ""
	if missing.size() > 2:
		return "%d drivers aren't ready" % missing.size()
	return "%s %s ready" % [" and ".join(missing.map(func(p) -> String: return str(p.name))), "isn't" if missing.size() == 1 else "aren't"]


## Are we asked whether we're ready? (Left out of a race, saying so gets us back in.)
func asks_ready() -> bool:
	var me = players.get(self_id)
	if _busy() or me == null or not me.ready is bool or is_loading(me):
		return false
	return due_drivers().has(self_id) if event != null else players.size() > 1


func self_ready() -> bool:
	var me = players.get(self_id)
	return me != null and me.ready is bool and me.ready


func set_ready(on: bool) -> void:
	if not asks_ready():
		return
	if is_host():
		_mark_ready(self_id, on)
	else:
		players[self_id].ready = on
		connection.send_control({"t": "ready", "on": on})
		changed.emit()


func _mark_ready(id: String, on: bool) -> void:
	var player = players.get(id)
	if player == null or _busy():
		return
	player.ready = on and not is_loading(player)
	if on:
		player.out = false
	_publish_roster()
	_check_ready()


## Host: starts the race, once everyone in it is ready.
func ask_to_start() -> void:
	if not is_host() or _busy() or event != null or changing_track:
		return
	waiting = true
	if not players[self_id].out:
		players[self_id].ready = true
	_publish_roster()
	_check_ready()


## Host: no longer wants the race it was waiting to start.
func stop_waiting() -> void:
	if is_host() and waiting and event == null:
		waiting = false
		_publish_roster()


## Host: a race that was waiting starts when there's nobody left to wait for.
func _check_ready() -> void:
	if not is_host() or not waiting or _busy() or not not_ready().is_empty():
		return
	waiting = false
	if event != null:
		next_at = RoomConnection.now_ms() + LOCK_MS
		next_held = -1.0
		start_event_race()
	else:
		start_race()
	_publish_roster()


## Host: the next race goes on without this driver (they stay in the room, and
## the event).
func leave_out(id: String) -> void:
	if not is_host() or _busy():
		return
	var next = _next_due()
	if event != null and next != null:
		next.drivers = next.drivers.filter(func(d) -> bool: return d != id)
		_publish_event()
	elif event == null:
		var player = players.get(id)
		if player != null:
			player.out = true
			if player.ready is bool:
				player.ready = false
		_publish_roster()
	_check_ready()


func leave_out_not_ready() -> void:
	for p in not_ready():
		leave_out(p.id)


## Host: takes a driver out of the room.
func remove_player(id: String) -> void:
	if not is_host() or id == self_id:
		return
	_drop(id, {"t": "removed"})


## Something for the room's page, for a while.
func say(text: String) -> void:
	message = text
	changed.emit()
	await get_tree().create_timer(20.0).timeout
	if message == text:
		message = ""
		changed.emit()


static func _same_cars(msg: Dictionary) -> bool:
	return (msg.get("drives") is float or msg.get("drives") is int) and int(msg.drives) == DRIVES


## Host: someone who can't race here: why, for us and for them (for one who can't race on the room's track, usually).
func _turn_away(id: String, called: String, ours := "outdoor tracks need the latest version of the game", theirs := "") -> void:
	say("%s couldn't join: %s." % [called, ours])
	_drop(id, {"t": "removed", "why": theirs if theirs != "" else "This room is on %s, an outdoor track. Outdoor tracks need the latest version of the RC Track Designer game." % str(track.get("name", ""))})


func _drop(id: String, last_words: Dictionary) -> void:
	connection.send_control(last_words, id)
	await get_tree().create_timer(0.3).timeout # (time for that to arrive)
	connection.drop(id)


## Host: gets the event's next race ready (its drivers race, the rest watch):
## cars to their places now, the start when the countdown ends.
func start_event_race() -> void:
	if not is_host() or event == null or phase in ["countdown", "racing"]:
		return
	var next = RaceEvent.next_race(event)
	if next == null:
		return
	var grid: Array = RaceBoard.start_order(event, next).filter(func(id) -> bool: return players.has(id) or RaceEvent.is_computer(event, id))
	if grid.all(func(id) -> bool: return RaceEvent.is_computer(event, id)):
		# Nobody in this race is still here: it counts as run.
		RaceEvent.record(event, RaceEvent.paper_results(event, next).filter(func(r) -> bool: return grid.has(r.id)))
		_after_event_race()
		return
	_seat_computers(grid.filter(func(id) -> bool: return RaceEvent.is_computer(event, id)), CarPhysics.car_of(next.cls))
	var zero := maxf(next_at, RoomConnection.now_ms() + LOCK_MS)
	var start_at := zero
	if next.kind == "final":
		start_at = zero - FINAL_BEEPS_END_MS + _rng.randf_range(FINAL_PAUSE_MS[0], FINAL_PAUSE_MS[1])
	var title := RaceEvent.race_title(next)
	event_race = true
	# Seeding and qualifying are run as at a club meeting: one car at a time.
	var roll: bool = next.kind in ["seed", "qual"]
	race_fuel = fuel_on()
	_start_msg = {"t": "start", "startAt": start_at, "laps": 0, "grid": grid, "drivers": grid,
		"minutes": int(next.minutes), "title": title, "rolling": roll, "countTo": zero, "fuel": race_fuel}
	connection.send_control(_start_msg)
	_begin_race(start_at, 0, grid, int(next.minutes), grid, title, roll, zero)


## Host: these computer drivers are the ones in the room now.
func _seat_computers(ids: Array, which := "tc") -> void:
	var before := players.size()
	for id in players.keys():
		if players[id].get("ai") == true:
			players.erase(id)
			_samples.erase(id)
			connection.free_index(id)
	live.clear()
	var paints: Array = [] # (the plain blue ones last: that's what most people have)
	for part in Liveries.stock_for(which):
		paints.append_array(part[1].keys())
	paints = Liveries.rivals(which) if not Liveries.rivals(which).is_empty() else paints.filter(func(p) -> bool: return p != "blaze") + ["blaze"]
	for id: String in ids:
		players[id] = {"id": id, "name": RaceEvent.entry_name(event, id), "livery": paints[(int(id.substr(2)) - 1) % paints.size()], "car": which, "index": connection.assign_index(id),
			"ready": null, "out": false, "at": room_track_no, "ai": true}
	if before != players.size() or not ids.is_empty():
		_publish_roster()


## Host: the current race's computer drivers, in grid order: [{id, slot, level}].
func computers() -> Array:
	var out: Array = []
	if is_host() and event != null and _busy():
		for i in drivers.size():
			var who = RaceEvent.entry(event, drivers[i])
			if who != null and who.has("ai") and players.has(who.id):
				out.append({"id": who.id, "slot": i, "level": who.ai, "name": who.name})
	return out


## Host: where a computer driver's car is, and its race: to everyone, and to
## ourselves as if it were another player's.
func send_computer(id: String, pose: Dictionary, race: Dictionary) -> void:
	if not players.has(id):
		return
	var packet := _packet(id, pose, race, players[id].livery, CAR_IDS.find(players[id].car))
	connection.send_state(packet)
	_on_state(id, packet)


## Host: a computer driver has finished.
func computer_finish(id: String, time: float, lap_count: int) -> void:
	if is_host() and _busy() and players.has(id):
		_record_finish(id, time, lap_count)


func back_to_lobby() -> void:
	if not is_host():
		return
	waiting = false
	connection.send_control({"t": "lobby"})
	var stopped := event_race and phase in ["countdown", "racing"]
	_to_lobby()
	if stopped:
		event_race = false
		_schedule_next() # the race is run again
		_publish_event()


func _to_lobby() -> void:
	_finish_times.clear()
	_finish_laps.clear()
	_results = []
	minutes = 0
	drivers = []
	race_title = ""
	rolling = false
	flag_at = -1.0
	phase = "lobby"
	standings = []
	changed.emit()
	lobby.emit()


func _begin_race(start_at_host: float, race_laps: int, grid: Array, race_minutes := 0, who: Array = [], title := "", roll := false, zero := 0.0) -> void:
	waiting = false
	practice = null
	for p in players.values():
		# Everyone says again for the next one.
		if p.ready is bool:
			p.ready = false
		p.out = false
	_start_at_host = start_at_host
	count_to = (zero if zero > 0.0 else start_at_host) - _clock_offset
	next_at = 0.0
	next_held = -1.0
	var next = RaceEvent.next_race(event) if event != null else null
	race_index = int(event.current) if next != null and title != "" and RaceEvent.race_title(next) == title else -1
	_lap_log.clear()
	_standings_key = ""
	_self_race = {"laps": 0, "lastCross": -1.0}
	rolling = roll and race_minutes > 0
	grid_size = grid.size()
	_finish_times.clear()
	_finish_laps.clear()
	_results = []
	_unfinished = []
	flag_at = -1.0
	minutes = race_minutes
	drivers = who
	race_title = title
	var slot := grid.find(self_id)
	if slot < 0 and drivers.is_empty():
		slot = 0
	if race_laps > 0:
		laps = race_laps
	phase = "countdown"
	standings = []
	changed.emit()
	race_start.emit(slot, start_at_host - _clock_offset, race_laps, race_minutes)


## Is this player in the current race (not watching)?
func is_racing(id: String) -> bool:
	return drivers.is_empty() or drivers.has(id)


## Who's racing and still in the room.
func _racers() -> Array:
	return players.keys().filter(func(pid) -> bool: return is_racing(pid) and (players[pid].get("ai") != true or drivers.has(pid)))


func _record_finish(id: String, time: float, lap_count := -1) -> void:
	if not is_finite(time) or _finish_times.has(id) or not is_racing(id):
		return
	_finish_times[id] = time
	_finish_laps[id] = lap_count if lap_count >= 0 or minutes > 0 else laps
	if is_host() and minutes == 0 and flag_at < 0.0:
		flag_at = time
		connection.send_control({"t": "flag", "time": time})
	if is_host() and _racers().all(func(pid) -> bool: return _finish_times.has(pid)):
		_publish_results()


func _publish_results() -> void:
	if phase == "results":
		return
	var msg := {"t": "results", "times": _finish_times.duplicate()}
	_results = _laps_and_times()
	msg["results"] = _results
	if minutes == 0:
		_unfinished = _results.map(func(r) -> String: return r.id).filter(func(id) -> bool: return not _finish_times.has(id))
		msg["unfinished"] = _unfinished
	if race_title != "":
		msg["title"] = race_title
	connection.send_control(msg)
	phase = "results"
	standings = _compute_standings()
	if event == null:
		_result_order = standings.map(func(r) -> String: return r.id)
	if event_race and event != null:
		event_race = false
		RaceEvent.record(event, _results)
		_after_event_race(_results.filter(func(r) -> bool: return int(r.laps) > 0).size())
	changed.emit()


## Laps plus time for everyone in the race: their finish, or (if they
## didn't finish) the last line crossing their car reported.
func _laps_and_times() -> Array:
	var out: Array = []
	for id in drivers if not drivers.is_empty() else players.keys():
		if _finish_times.has(id):
			out.append({"id": id, "laps": int(_finish_laps.get(id, 0)), "time": float(_finish_times[id])})
			continue
		var lap_count := 0
		var cross := 0.0
		if id == self_id:
			lap_count = int(_self_race.laps)
			cross = float(_self_race.lastCross)
		else:
			var last := _latest(id)
			if not last.is_empty():
				lap_count = int(last.laps)
				cross = float(last.lastCross)
		if lap_count <= 0 or cross < 0.0:
			lap_count = 0
			cross = 0.0
		out.append({"id": id, "laps": lap_count, "time": snappedf(cross, 0.001)})
	out.sort_custom(RaceEvent._better)
	return out



# --- the local car ---------------------------------------------------------------------

func mark_racing() -> void:
	if phase == "countdown":
		phase = "racing"
		changed.emit()


## This player crossed the line for the last lap (race time in seconds, and the
## laps done).
func finish(time: float, lap_count: int) -> void:
	if _finish_times.has(self_id):
		return
	if is_host():
		_record_finish(self_id, time, lap_count)
	else:
		_finish_times[self_id] = time
		_finish_laps[self_id] = lap_count
		connection.send_control({"t": "finish", "time": time, "laps": lap_count})


## Seconds the drivers still racing have, once the flag's out (or, in a timed
## race, the time is up); below 0 until then.
func end_left() -> float:
	if phase != "racing":
		return -1.0
	var since := (RoomConnection.now_ms() - (_start_at_host - _clock_offset)) / 1000.0
	var from := flag_at if minutes == 0 else minutes * 60.0 + _roll_allowance() / 1000.0
	return maxf(0.0, from + RaceEnd.WINDOW - since) if from >= 0.0 and since >= from else -1.0


func still_racing() -> int:
	return standings.filter(func(r) -> bool: return not r.finished).size()


## Host: cars across the line since the flag have finished. (Their own word
## for it comes too, unless their version doesn't know about the flag.)
func _watch_the_line() -> void:
	for id in _racers():
		var now := _latest(id)
		if phase != "racing" or _finish_times.has(id) or now.is_empty():
			continue
		# (packets have the time to about 0.0001 s)
		if int(now.laps) > 0 and float(now.lastCross) > flag_at + 0.001:
			_record_finish(id, snappedf(float(now.lastCross), 0.001), mini(int(now.laps), laps))


func _ping() -> void:
	_last_ping = RoomConnection.now_ms()
	connection.send_control({"t": "ping", "t0": _last_ping})


## Every frame: send our car (30 a second), keep the clock synced, update standings.
## pose: {x, y, heading, vx, vy, yawRate, steer, wheelSpin, z, roll, pitch}; race: {laps, lastCross}.
func update(pose: Dictionary, race: Dictionary) -> void:
	var now := RoomConnection.now_ms()
	if practice_on() and now >= practice.ends_at:
		practice.over = true
		changed.emit()
	if is_host():
		_tell_browser(now)
	elif connected and now - _last_ping > 2000.0:
		_ping()
	if _finish_laps.has(self_id): # (the slowing-down laps don't count)
		race = {"laps": _finish_laps[self_id], "lastCross": _finish_times[self_id]}
	if now - _last_sent >= SEND_INTERVAL_MS:
		# (from when it was due, or they'd be 3 frames apart as often as 2)
		_last_sent = maxf(_last_sent + SEND_INTERVAL_MS, now - SEND_INTERVAL_MS)
		connection.send_state(_packet(self_id, pose, race, livery, CAR_IDS.find(car)))
		_self_race = race
		_log_laps()
		if phase == "racing" or phase == "countdown":
			var rows := _compute_standings()
			var key := JSON.stringify(rows)
			if key != _standings_key:
				_standings_key = key
				standings = rows
				changed.emit()
	# Host: close the results once everyone's in, or a while after the winner
	# (a timed race: a while after the time is up).
	if is_host() and phase == "racing":
		if minutes == 0 and flag_at >= 0.0:
			_watch_the_line()
		if end_left() == 0.0:
			_publish_results()


func _packet(id: String, pose: Dictionary, race: Dictionary, its_livery: String, which_car: int) -> PackedByteArray:
	var floats := PackedFloat32Array([pose.x, pose.y, pose.heading, pose.vx, pose.vy, pose.yawRate,
		pose.steer, pose.wheelSpin, race.laps, race.lastCross, _finish_times.get(id, -1.0),
		pose.z, pose.roll, pose.pitch])
	var packet := PackedByteArray([maxi(0, connection.index_for(id)), maxi(0, LIVERY_IDS.find(its_livery)), maxi(0, which_car), 0])
	packet.append_array(floats.to_byte_array())
	packet.resize(PACKET_SENT + 4)
	packet.encode_u32(PACKET_SENT, int(clock_ms() * 10.0) & 0xFFFFFFFF)
	return packet


## Rolling starts: how much later than the start signal the last car's run can end.
func _roll_allowance() -> float:
	return (maxi(0, grid_size - 1) * RELEASE_MS + ROLL_IN_MS) if rolling else 0.0


## Each car's best lap, from when its state says it last crossed the line.
func _log_laps() -> void:
	if phase != "racing":
		return
	for id in players:
		if not is_racing(id):
			continue
		var now: Dictionary = _self_race if id == self_id else _latest(id)
		if now.is_empty():
			continue
		var done := int(now.laps)
		var cross := float(now.lastCross)
		var log_: Dictionary = _lap_log.get(id, {"laps": 0, "cross": 0.0, "best": -1.0})
		if done > int(log_.laps) and cross > float(log_.cross):
			var lap: float = (cross - log_.cross) / (done - log_.laps)
			log_.best = lap if log_.best < 0.0 else minf(log_.best, lap)
			log_.laps = done
			log_.cross = cross
		_lap_log[id] = log_


func _compute_standings() -> Array:
	if phase == "results" and not _results.is_empty():
		return _results.map(func(r) -> Dictionary:
			return {"id": r.id, "name": _name_of(r.id), "laps": r.laps, "finished": not _unfinished.has(r.id), "time": r.time, "self": r.id == self_id,
				"cross": r.time if r.laps > 0 else -1.0, "best": float(_lap_log.get(r.id, {}).get("best", -1.0))})
	var rows: Array = []
	for player in players.values():
		if not is_racing(player.id):
			continue
		var me: bool = player.id == self_id
		var latest = null if me or not _samples.has(player.id) else _latest(player.id)
		var lap_count: int = int(_self_race.laps) if me else (int(latest.laps) if latest != null else 0)
		var last_cross: float = float(_self_race.lastCross) if me else (float(latest.lastCross) if latest != null else -1.0)
		var time = _finish_times.get(player.id)
		if time == null and latest != null and float(latest.finishTime) >= 0.0:
			time = float(latest.finishTime)
		rows.append({"id": player.id, "name": player.name, "laps": lap_count, "finished": time != null,
			"time": time, "self": me, "lastCross": last_cross, "cross": last_cross, "best": float(_lap_log.get(player.id, {}).get("best", -1.0))})
	# Laps, then who got there first.
	for r in rows:
		if r.finished:
			r.laps = int(_finish_laps.get(r.id, r.laps if minutes > 0 else mini(r.laps, laps)))
			r.lastCross = float(r.time)
			r.cross = r.lastCross
	rows.sort_custom(func(a, b) -> bool:
		if a.laps != b.laps:
			return a.laps > b.laps
		var ca: float = INF if a.lastCross < 0.0 else a.lastCross
		var cb: float = INF if b.lastCross < 0.0 else b.lastCross
		return ca < cb)
	for r in rows:
		r.erase("lastCross")
	return rows


# --- remote cars --------------------------------------------------------------------------

## Every other player's car as it should be drawn now: [{id, name, livery, pose}].
func remote_cars() -> Array:
	var out: Array = []
	var now := clock_ms()
	for id in _samples:
		var player = players.get(id)
		if phase in ["countdown", "racing"] and not is_racing(id):
			continue # watching this race
		if not can_drive(id):
			continue # not their practice
		if player == null or now - _samples[id].heard > 3000.0:
			continue
		# (one we're driving: just where it is)
		var pose: Dictionary = live[id] if live.has(id) else _samples[id].pose(now)
		out.append({"id": id, "name": player.name, "livery": player.livery, "car": player.get("car", "tc"), "pose": pose})
	return out


func leave() -> void:
	if connection != null:
		await connection.leave()


func _name_of(id: String) -> String:
	if players.has(id):
		return str(players[id].name)
	return RaceEvent.entry_name(event, id) if event != null else "Driver"


# --- race event (host) -----------------------------------------------------------------------

## Starts setting up an event with everyone in the room.
func create_event(config: Dictionary = {}) -> void:
	if not is_host() or event != null or changing_track:
		return
	end_practice()
	practice = null
	config = config.duplicate()
	if not config.has("classes"):
		config["classes"] = [speed_class if speed_class in class_choices() else "club"]
	trying = ""
	event = RaceEvent.new_event(sorted_players().filter(func(p) -> bool: return _knows_meetings(p.id)).map(func(p) -> Dictionary: return {"id": p.id, "name": p.name}), config)
	event["id"] = load("res://scripts/firebase_client.gd").new_doc_id()
	event["trackName"] = str(track.get("name", ""))
	_publish_event()


func set_event_config(config: Dictionary) -> void:
	if not is_host() or event == null or event.stage != "setup":
		return
	config = config.duplicate()
	if config.get("classes") is Array:
		config.classes = config.classes.filter(func(c) -> bool: return c in class_choices())
	RaceEvent.set_config(event, config)
	_publish_event()


## The classes a meeting on this track can have.
func class_choices() -> Array:
	return RaceEvent.CLASS_NAMES.keys().filter(func(c) -> bool:
		if c in NEW_CLASSES and is_host() and not (event != null and event.config.classes.has(c)):
			return CarPhysics.suits_track(c, track) and _abilities.values().all(func(a) -> bool: return c in a.get("classes", []))
		return CarPhysics.suits_track(c, track))


## Has this player's version got classes and computer drivers in its meetings?
func _knows_meetings(id: String) -> bool:
	if id == self_id:
		return true
	var can: Dictionary = _abilities.get(id, {})
	return int(can.get("meeting", 0)) >= MEETING and (event == null or NEW_CLASSES.all(func(c) -> bool:
		return not event.config.classes.has(c) or c in can.get("classes", [])))


## We go in for a class, or come out of it (while it's being set up).
func event_enter(cls: String, on: bool) -> void:
	if event == null or event.stage != "setup":
		return
	if on:
		trying = cls
	if not is_host():
		connection.send_control({"t": "enter", "cls": cls, "on": on})
	elif RaceEvent.enter(event, self_id, cls, on):
		_publish_event()


## Host: puts another driver in for a class, or takes them out of it.
func event_enter_for(id: String, cls: String, on: bool) -> void:
	if is_host() and event != null and RaceEvent.enter(event, id, cls, on):
		_publish_event()


## Set-up: the class of ours to drive meanwhile.
func try_class(cls: String) -> void:
	trying = cls
	changed.emit()


## Host: how good a computer driver is, between its races.
func event_level(id: String, level: String) -> void:
	if is_host() and event != null and can_set_level(id) and RaceEvent.set_level(event, id, level):
		_publish_event()


func event_all_levels(level: String) -> void:
	if is_host() and event != null and not _busy():
		RaceEvent.set_all_levels(event, level)
		_publish_event()


func can_set_level(id: String) -> bool:
	return not (_busy() and event_race and drivers.has(id))


## The class everyone's car is for the meeting's race now, or ours is for our
## next one ("": whatever it is already).
func meeting_class() -> String:
	if event == null:
		return ""
	if _busy():
		return event.races[race_index].cls if race_index >= 0 else ""
	if event.stage == "setup":
		var me = RaceEvent.entry(event, self_id)
		if me == null or me.classes.is_empty():
			return ""
		return trying if trying in me.classes else str(me.classes[0])
	var next = _next_due()
	return next.cls if next != null and next.drivers.has(self_id) else ""


## The host's rules for a class's cars, while the meeting's on.
func limits(cls: String) -> Dictionary:
	return RaceEvent.limits_for(event, cls) if event != null and event.stage != "done" else {}


func event_allocate_random() -> void:
	if is_host() and event != null and RaceEvent.can_edit_heats(event):
		RaceEvent.allocate_random(event, _rng)
		RaceEvent._rebuild_qualifying(event)
		_publish_event()


func event_move(id: String, heat: int, from := -1) -> void:
	if is_host() and event != null and RaceEvent.move_driver(event, id, heat, from):
		_publish_event()


## Host: where a driver can be put in a meeting that's being run (race_event.gd).
func event_places(id: String) -> Array:
	if not is_host() or event == null or not _knows_meetings(id) or not players.has(id):
		return []
	return RaceEvent.places(event, id, _busy() and event_race)


## Host: puts a driver there. "" or why not.
func event_place(id: String, to: Dictionary) -> String:
	if not is_host() or event == null or not players.has(id):
		return "They've left the room."
	if not RaceEvent.place(event, id, str(players[id].name), to, _busy() and event_race):
		return "That's just started, or it's full."
	_publish_event()
	return ""


func event_start() -> void:
	if not is_host() or event == null or event.stage != "setup":
		return
	_rng.randomize()
	RaceEvent.start(event, _rng)
	if event.stage == "setup": # (nobody's in it)
		return
	_schedule_next()
	_publish_event()


## The comfort break is over (or the host starts the finals early). seconds:
## until the first of them (0: the usual gap).
func event_start_finals(seconds := 0.0) -> void:
	if not is_host() or event == null or event.stage != "break":
		return
	break_ends_at = 0.0
	RaceEvent.start_finals(event)
	_paper_races()
	if event.stage == "done":
		event_save.emit()
	_schedule_next(seconds)
	_publish_event()


## Host: the countdown to the event's next race starts (0: the usual gap),
## after a pause of after_ms.
func _schedule_next(seconds := 0.0, after_ms := 0.0) -> void:
	next_held = -1.0
	_over_at = 0.0
	next_at = 0.0
	if event != null and event.stage in ["seeding", "qualifying", "finals"] and RaceEvent.next_race(event) != null:
		next_at = RoomConnection.now_ms() + (seconds if seconds > 0.0 else float(event.config.gapSeconds)) * 1000.0 + after_ms


## Host, every frame: whether its announcer's talking. After a race, what's next
## waits until it has finished, and AFTER_TALK_MS more.
func announcing(on: bool) -> void:
	if _over_at <= 0.0 or event == null:
		return
	var now := RoomConnection.now_ms()
	if on:
		_talked = true
	elif now - _over_at < 1500.0: # (it takes a moment to start)
		return
	var done := not on or now - _over_at > MOST_TALK_MS
	if done:
		_over_at = 0.0
		if not _talked: # (it's off)
			return
	var next := now + AFTER_TALK_MS + float(event.config.gapSeconds) * 1000.0
	var ends: float = now + AFTER_TALK_MS + event.config.breakMinutes * 60000.0
	var late := maxf(next - next_at if next_at > 0.0 else 0.0, ends - break_ends_at if break_ends_at > 0.0 else 0.0)
	if not done and late < 1000.0: # (told to everyone a second at a time)
		return
	if next_at > 0.0:
		next_at = next
	if break_ends_at > 0.0:
		break_ends_at = ends
	_publish_event()


## Host: stops the countdown to the next race, or carries on with it.
func event_hold(on: bool) -> void:
	if not is_host() or event == null or waiting or _busy():
		return
	_over_at = 0.0
	if on and next_at > 0.0:
		next_held = maxf(LOCK_MS, next_at - RoomConnection.now_ms())
		next_at = 0.0
	elif not on and next_held >= 0.0:
		next_at = RoomConnection.now_ms() + next_held
		next_held = -1.0
	_publish_event()


## Host: no more waiting: cars to their places, and the start in 30 seconds.
func event_skip() -> void:
	if not is_host() or event == null or phase in ["countdown", "racing"]:
		return
	if due_drivers().has(self_id):
		players[self_id].ready = true
	_over_at = 0.0
	next_at = RoomConnection.now_ms() + LOCK_MS
	next_held = -1.0
	_ready_or_hold()


## Host: gets the event's next race going, or holds its countdown for drivers
## who aren't ready.
func _ready_or_hold() -> void:
	if not_ready().is_empty():
		waiting = false
		start_event_race()
	else:
		waiting = true
		next_held = LOCK_MS
		next_at = 0.0
		_publish_event()
	_publish_roster()


## Seconds to the event's next race, or null. (Never more than the gap, which
## waits for the announcer: see AFTER_TALK_MS.)
func next_left():
	var left = _next_ms()
	return null if left == null else minf(left / 1000.0, _most_gap())


func _next_ms():
	if next_held >= 0.0:
		return next_held
	return maxf(0.0, next_at - RoomConnection.now_ms()) if next_at > 0.0 else null


func _most_gap() -> float:
	return float(event.config.get("gapSeconds", INF)) if event != null else INF


## The event race that's next, between races (null: none, or it isn't known when).
func _next_due():
	if event == null or phase in ["countdown", "racing"] or not event.stage in ["seeding", "qualifying", "finals"]:
		return null
	return RaceEvent.next_race(event)


## Between an event's races the track is for the drivers in the next one.
func can_drive(id: String) -> bool:
	if phase in ["countdown", "racing"]:
		return is_racing(id)
	var next = _next_due()
	return next == null or not event.config.has("gapSeconds") or next.drivers.has(id)


## A car's number in the current (or last) race.
func _car_number(id: String) -> int:
	if race_index >= 0 and event != null and race_index < event.races.size():
		return RaceBoard.car_number(event.races[race_index], id)
	var ids: Array = drivers if not drivers.is_empty() else sorted_players().map(func(p) -> String: return p.id)
	return ids.find(id) + 1


## The current (or last) race's cars for the boards.
func _board_rows() -> Array:
	var cars: Array = standings.map(func(r) -> Dictionary:
		return {"id": r.id, "car": _car_number(r.id), "name": r.name, "laps": int(r.laps), "cross": float(r.cross), "best": float(r.best)})
	var known: bool = race_index >= 0 and event != null and race_index < event.races.size()
	# Once it's over: what they did, not what they were heading for.
	var total: float = minf(0.001, minutes) if phase == "results" else minutes * 60.0
	return RaceBoard.rows(cars, total, event if known else null, race_index)


static func _most_laps(rows: Array) -> int:
	return rows.reduce(func(most: int, r) -> int: return maxi(most, int(r.laps)), 0)


func _race_name() -> String:
	if minutes > 0 and event == null:
		return "%d minute race" % minutes
	return race_title if race_title != "" else "%d laps" % laps


## What the race information board and the TV show:
## {timer, number, round, laps, title, caption, rows}.
func board_state() -> Dictionary:
	var now := RoomConnection.now_ms()
	var out := {"timer": null, "number": 0, "round": 0, "laps": 0, "title": str(track.get("name", "")), "caption": "", "rows": []}
	var busy: bool = phase in ["countdown", "racing"]
	var shown = null # the event race the clock and number are for
	if busy:
		var start := _start_at_host - _clock_offset
		out.timer = (now - start) / 1000.0 if now >= start else ceilf(maxf(0.0, count_to - now) / 1000.0)
		if race_index >= 0 and event != null:
			shown = event.races[race_index]
		out.caption = _race_name()
		if phase == "countdown" and shown != null:
			out.rows = RaceBoard.line_up(event, shown)
		else:
			out.rows = _board_rows()
			out.laps = _most_laps(standings)
	else:
		shown = _next_due()
		out.timer = next_left()
		if out.timer != null:
			out.timer = ceilf(out.timer)
		var waiting: bool = out.timer == null or out.timer > 60.0 or next_held >= 0.0 or _next_ms() > _most_gap() * 1000.0
		if phase == "results" and (shown == null or waiting):
			out.rows = _board_rows()
			out.laps = _most_laps(standings)
			out.caption = "Result: " + _race_name()
		elif shown != null:
			out.rows = RaceBoard.line_up(event, shown)
			out.caption = "Next: " + RaceEvent.race_title(shown)
		elif practice != null:
			out.timer = ceilf(practice_left()) if practice_on() else null
			out.caption = "Practice · %d min" % practice.minutes if practice_on() else "Practice is over"
			out.rows = RaceBoard.rows(practice.rows.map(func(r) -> Dictionary:
				return {"id": r.id, "car": _car_number(r.id), "name": r.name, "laps": r.laps, "cross": -1.0, "best": r.best}), 0.0)
			out.laps = _most_laps(practice.rows)
		var wait := wait_text()
		if wait != "":
			out.caption = wait
		if event != null and event.stage == "break":
			out.timer = ceilf(maxf(0.0, break_ends_at - now) / 1000.0) if break_ends_at > 0.0 else null
			out.title = "Comfort break"
	if shown != null:
		out.number = RaceBoard.race_number(event, shown)
		out.round = RaceBoard.round_number(shown)
	return out


## What the announcer needs to know (see announcer.gd), or null outside an
## event's races.
func announcement():
	if event == null or not event.config.has("gapSeconds"):
		return null
	var now := RoomConnection.now_ms()
	var busy: bool = phase in ["countdown", "racing"]
	if busy and race_index < 0:
		return null
	var index: int = race_index if busy else int(event.current)
	var race: Dictionary = event.races[index] if index < event.races.size() else {}
	var out := {"id": "%s:%d" % [event.get("id", ""), index], "name": "", "kind": "heat", "gap": float(event.config.gapSeconds),
		"left": null, "since": null, "minutes": 0, "order": [], "standings": [], "finished": [], "over": null}
	if not race.is_empty():
		out.name = RaceBoard.spoken_name(race)
		out.kind = "final" if race.kind == "final" else "heat"
		out.minutes = int(race.minutes)
	if busy:
		if phase == "countdown":
			out.left = (count_to - now) / 1000.0
		out.since = (now - (_start_at_host - _clock_offset)) / 1000.0
		out.order = drivers.map(_car_number)
	elif next_at > 0.0 and _next_due() != null:
		out.left = (next_at - now) / 1000.0
	if race_index >= 0 and phase in ["racing", "results"]:
		out.standings = standings.map(func(r) -> int: return _car_number(r.id))
		out.finished = standings.filter(func(r) -> bool: return _finish_times.has(r.id) if phase == "results" else r.finished).map(func(r) -> int: return _car_number(r.id))
		if phase == "results":
			out.over = {"id": "%s:%d" % [event.get("id", ""), race_index],
				"order": standings.filter(func(r) -> bool: return int(r.laps) > 0).map(func(r) -> int: return _car_number(r.id))}
	return out


func end_event() -> void:
	if not is_host() or event == null:
		return
	event = null
	break_ends_at = 0.0
	_over_at = 0.0
	next_at = 0.0
	next_held = -1.0
	race_index = -1
	event_race = false
	waiting = false
	trying = ""
	_seat_computers([])
	connection.send_control({"t": "event", "event": null})
	_publish_roster()


## cars: how many the announcer will call (below 0: the race wasn't run).
func _after_event_race(cars := -1) -> void:
	_paper_races()
	var talk := RACE_OVER_MS + RACE_OVER_CAR_MS * cars + AFTER_TALK_MS if cars >= 0 else 0.0
	if event.stage == "break":
		if event.config.breakOn:
			break_ends_at = RoomConnection.now_ms() + event.config.breakMinutes * 60000.0 + talk
		event_save.emit()
	elif event.stage == "done":
		event_save.emit()
	_schedule_next(0.0, talk)
	if cars >= 0:
		_over_at = RoomConnection.now_ms()
		_talked = false
	_publish_event()


## Races with only computer drivers in them aren't run.
func _paper_races() -> void:
	while event.stage in ["seeding", "qualifying", "finals"]:
		var next = RaceEvent.next_race(event)
		if next == null or not RaceEvent.only_computers(event, next):
			return
		RaceEvent.record(event, RaceEvent.paper_results(event, next))


## In setup the entries follow who's in the room.
func _sync_entries() -> void:
	if event == null or event.stage != "setup":
		return
	for id in RaceEvent._people(event):
		if not players.has(id):
			RaceEvent.remove_driver(event, id)
	for p in sorted_players():
		if _knows_meetings(p.id):
			RaceEvent.add_person(event, p.id, str(p.name))


func _publish_event() -> void:
	var msg := {"t": "event", "event": event}
	if break_ends_at > 0.0:
		msg["breakLeft"] = maxf(0.0, break_ends_at - RoomConnection.now_ms())
	var gap = _next_ms()
	if gap != null:
		msg["nextLeft"] = gap
		msg["nextHeld"] = next_held >= 0.0
	for p in sorted_players():
		if p.id != self_id and _knows_meetings(p.id):
			connection.send_control(msg, p.id)
	changed.emit()


## Every frame (host): the comfort break runs out (the first final starts as
## it ends), and the next race gets ready 30 seconds before its start.
func update_event() -> void:
	if not is_host() or event == null:
		return
	var now := RoomConnection.now_ms()
	if event.stage == "break" and break_ends_at > 0.0:
		var left := (break_ends_at - now) / 1000.0
		if left <= float(event.config.gapSeconds):
			event_start_finals(maxf(LOCK_MS / 1000.0, left))
	if next_at > 0.0 and now >= next_at - LOCK_MS and not _busy():
		_ready_or_hold()


## JSON numbers arrive as floats: make the event's whole numbers ints again.
static func _numbers(v) -> void:
	if v is Dictionary:
		for k in v:
			if v[k] is float and k != "time" and v[k] == floorf(v[k]):
				v[k] = int(v[k])
			else:
				_numbers(v[k])
	elif v is Array:
		for x in v:
			_numbers(x)

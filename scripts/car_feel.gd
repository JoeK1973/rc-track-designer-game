## The test drivers' adjustments: how the car's physics can be nudged from the
## Test mode page (scripts/tester_page.gd), for each of the cars.
##
## FIELDS lists every slider. Its "tc", "fwd", "mtc", "f1", "classic", "tc5", "hatch5", "tour5", "lmp12", "gt12", "gt12evo", "lmgt3" and "mini" numbers are what the standard
## touring car, frontie, MTC, F1 car, Formula Classic, three 1:5 cars and 1:12 cars use, so with nothing moved the physics is exactly
## the standard one (tools/tester_test.gd checks that). Percentages scale what
## the setup sheet works out; the rest are the real numbers.
extends RefCounted

const CARS := ["tc", "pro", "fwd", "mtc", "f1", "classic", "tc5", "hatch5", "tour5", "lmp12", "gt12", "gt12evo", "lmgt3", "mini"]
const CAR_NAMES := {"tc": "Touring car", "pro": "Club Racer", "fwd": "Frontie", "mtc": "MTC", "f1": "F1 Modern", "classic": "Formula Classic", "tc5": "1:5 Touring", "hatch5": "1:5 4WD Hatch", "tour5": "1:5 4WD Touring", "lmp12": "LMP12", "gt12": "GT12", "gt12evo": "GT12 Evo", "lmgt3": "LMGT3", "mini": "Mini"}

const GROUPS := [
	["Weight", "How heavy it is, where the weight sits, and how hard it is to turn, roll and pitch (inertia)"],
	["Turning", "Steering, and how quickly the car rotates"],
	["Grip", "How much each end holds, on and off the power"],
	["Power", "Speed, acceleration and brakes"],
	["Suspension", "Springs, damping and body roll, on top of the setup sheet"],
	["Knocks", "Barriers and grass"],
]

## key, group, label, unit, min, max, step, tc, fwd, mtc, f1, classic, tc5, what more and less of it do.
## "cars" limits a slider to one car.
const FIELDS := [
	{"key": "mass", "group": 0, "label": "Weight of the car", "unit": "kg", "min": 0.9, "max": 2.0, "step": 0.01, "tc": 1.3, "pro": 1.3, "fwd": 1.3, "mtc": 1.2, "f1": 1.05, "classic": 0.95, "tc5": 10.5, "hatch5": 11.2, "tour5": 11.4, "lmp12": 0.87, "gt12": 0.96, "gt12evo": 0.8, "lmgt3": 0.9, "mini": 0.85,
		"up": "Slower to speed up, stop and change direction; harder to knock about.", "down": "Livelier everywhere, and easier to knock off line."},
	{"key": "front_weight", "group": 0, "label": "Weight on the front wheels", "unit": "%", "min": 38.0, "max": 70.0, "step": 0.5, "tc": 50.0, "pro": 45.0, "fwd": 61.0, "mtc": 61.0, "f1": 43.0, "classic": 43.0, "tc5": 47.0, "hatch5": 48.0, "tour5": 48.0, "lmp12": 45.0, "gt12": 45.0, "gt12evo": 45.0, "lmgt3": 45.0, "mini": 46.0,
		"up": "More bite at the front, and a lighter, looser rear.", "down": "More weight on the back: steadier rear, less bite at the front."},
	{"key": "cg_height", "group": 0, "label": "Height of the weight", "unit": "mm", "min": 12.0, "max": 40.0, "step": 0.25, "tc": 21.75, "pro": 19.25, "fwd": 21.75, "mtc": 21.75, "f1": 21.25, "classic": 22.75, "tc5": 45.0, "hatch5": 47.0, "tour5": 45.0, "lmp12": 16.125, "gt12": 17.125, "gt12evo": 17.125, "lmgt3": 17.25, "mini": 18.125,
		"up": "Rolls and pitches more, and tips over sooner.", "down": "Flatter and harder to tip over."},
	{"key": "inertia_yaw", "group": 0, "label": "Turning inertia (yaw)", "unit": "g·m²", "min": 4.0, "max": 30.0, "step": 0.1, "tc": 12.0, "pro": 20.0, "fwd": 12.0, "mtc": 8.5, "f1": 9.5, "classic": 10.5, "tc5": 390.0, "hatch5": 385.0, "tour5": 425.0, "lmp12": 4.6, "gt12": 5.3, "gt12evo": 4.5, "lmgt3": 4.9, "mini": 4.0,
		"up": "Slower to start turning, and slower to stop once it's rotating.", "down": "Darts into a turn and settles quickly."},
	{"key": "inertia_roll", "group": 0, "label": "Rolling inertia", "unit": "g·m²", "min": 2.0, "max": 12.0, "step": 0.1, "tc": 4.3, "pro": 7.4, "fwd": 4.3, "mtc": 3.0, "f1": 3.2, "classic": 3.4, "tc5": 76.0, "hatch5": 86.0, "tour5": 84.0, "lmp12": 1.9, "gt12": 2.2, "gt12evo": 1.9, "lmgt3": 2.1, "mini": 2.1,
		"up": "Leans over more slowly.", "down": "Leans over more quickly."},
	{"key": "inertia_pitch", "group": 0, "label": "Pitching inertia", "unit": "g·m²", "min": 7.0, "max": 40.0, "step": 0.5, "tc": 16.5, "pro": 14.0, "fwd": 16.5, "mtc": 11.5, "f1": 13.5, "classic": 14.5, "tc5": 380.0, "hatch5": 385.0, "tour5": 425.0, "lmp12": 7.2, "gt12": 8.1, "gt12evo": 6.9, "lmgt3": 7.6, "mini": 6.2,
		"up": "The nose rises and dives more slowly.", "down": "The nose rises and dives more quickly."},

	{"key": "yaw_damping", "group": 1, "label": "Resistance to rotating", "unit": "%", "min": 0.0, "max": 600.0, "step": 5.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "Calmer: it stops rotating sooner and is harder to spin.", "down": "Freer: it keeps rotating longer."},
	{"key": "steer_lock", "group": 1, "label": "Steering lock", "unit": "°", "min": 12.0, "max": 32.0, "step": 0.5, "tc": 21.5, "pro": 25.0, "fwd": 25.0, "mtc": 21.5, "f1": 30.0, "classic": 29.0, "tc5": 24.0, "hatch5": 24.0, "tour5": 24.0, "lmp12": 30.0, "gt12": 30.0, "gt12evo": 30.0, "lmgt3": 30.0, "mini": 28.0,
		"up": "Turns tighter at low speed.", "down": "Wider in slow corners."},
	{"key": "steer_fast", "group": 1, "label": "Steering at speed", "unit": "%", "min": 50.0, "max": 200.0, "step": 1.0, "tc": 110.0, "pro": 85.0, "fwd": 110.0, "mtc": 110.0, "f1": 104.0, "classic": 110.0, "tc5": 110.0, "hatch5": 110.0, "tour5": 110.0, "lmp12": 120.0, "gt12": 120.0, "gt12evo": 120.0, "lmgt3": 120.0, "mini": 145.0,
		"up": "More steering allowed when going fast.", "down": "Less steering when going fast, so it's easier to hold straight."},
	{"key": "servo_speed", "group": 1, "label": "Servo speed", "unit": "rad/s", "min": 2.0, "max": 40.0, "step": 0.5, "tc": 10.5, "pro": 10.5, "fwd": 30.0, "mtc": 10.5, "f1": 30.0, "classic": 30.0, "tc5": 8.0, "hatch5": 8.0, "tour5": 8.0, "lmp12": 10.5, "gt12": 10.5, "gt12evo": 10.5, "lmgt3": 10.5, "mini": 10.5,
		"up": "The wheels follow your hand sooner.", "down": "The wheels lag behind your hand."},
	{"key": "bite_front", "group": 1, "label": "Turn-in sharpness", "unit": "%", "min": 40.0, "max": 220.0, "step": 1.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "The front reacts sooner to the steering.", "down": "Softer, lazier turn-in."},
	{"key": "bite_rear", "group": 1, "label": "Rear tyre sharpness", "unit": "%", "min": 40.0, "max": 220.0, "step": 1.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "The back follows tightly.", "down": "The back drifts out a little before it holds."},

	{"key": "grip", "group": 2, "label": "Grip, all tyres", "unit": "%", "min": 40.0, "max": 160.0, "step": 1.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "Faster corners; it can also tip over sooner.", "down": "Slides sooner."},
	{"key": "grip_front", "group": 2, "label": "Front grip", "unit": "%", "min": 60.0, "max": 140.0, "step": 0.5, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "More steering.", "down": "Pushes wide more (understeer)."},
	{"key": "grip_rear", "group": 2, "label": "Rear grip", "unit": "%", "min": 60.0, "max": 140.0, "step": 0.5, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "The back is steadier.", "down": "The back slides out more (oversteer)."},
	{"key": "front_on", "group": 2, "label": "Front grip on power", "unit": "%", "min": -50.0, "max": 30.0, "step": 0.5, "tc": -4.0, "pro": 0.0, "fwd": -20.0, "mtc": -20.0, "f1": -4.5, "classic": -10.0, "tc5": -8.0, "hatch5": -8.0, "tour5": -8.0, "lmp12": 21.5, "gt12": 18.0, "gt12evo": 18.0, "lmgt3": 14.0, "mini": 27.0,
		"up": "Holds its line better when you accelerate.", "down": "Pushes wide when you accelerate."},
	{"key": "front_off", "group": 2, "label": "Front grip off power", "unit": "%", "min": -30.0, "max": 40.0, "step": 0.5, "tc": -3.0, "pro": 15.0, "fwd": 8.0, "mtc": 8.0, "f1": -4.5, "classic": -7.0, "tc5": -3.0, "hatch5": -3.0, "tour5": -3.0, "lmp12": 33.0, "gt12": 28.5, "gt12evo": 28.5, "lmgt3": 29.5, "mini": 8.0,
		"up": "Tucks in when you lift off or brake.", "down": "Stays calm when you lift off or brake."},
	{"key": "rear_on", "group": 2, "label": "Rear grip on power", "unit": "%", "min": -40.0, "max": 30.0, "step": 0.5, "tc": 4.0, "pro": 2.0, "fwd": 4.0, "mtc": 4.0, "f1": 5.0, "classic": 3.0, "tc5": 4.0, "hatch5": 3.0, "tour5": 3.0, "lmp12": 25.0, "gt12": 30.0, "gt12evo": 30.0, "lmgt3": 30.0, "mini": 27.0,
		"up": "The back stays planted when you accelerate.", "down": "The back steps out when you accelerate."},
	{"key": "rear_off", "group": 2, "label": "Rear grip off power", "unit": "%", "min": -40.0, "max": 30.0, "step": 0.5, "tc": 10.0, "pro": 30.0, "fwd": 3.5, "mtc": 0.0, "f1": 8.0, "classic": 7.0, "tc5": 6.0, "hatch5": 8.0, "tour5": 8.0, "lmp12": 33.5, "gt12": 48.0, "gt12evo": 48.0, "lmgt3": 46.0, "mini": 52.5,
		"up": "The back stays planted when you lift off.", "down": "The back swings round when you lift off."},
	{"key": "pull_front", "group": 2, "label": "Steering lost to power, front", "unit": "%", "min": 0.0, "max": 200.0, "step": 5.0, "tc": 60.0, "pro": 80.0, "fwd": 120.0, "mtc": 120.0, "f1": 45.0, "classic": 60.0, "tc5": 50.0, "hatch5": 60.0, "tour5": 60.0, "lmp12": 60.0, "gt12": 60.0, "gt12evo": 60.0, "lmgt3": 60.0, "mini": 60.0,
		"up": "Driving or braking takes more away from the steering.", "down": "It steers nearly as well on the power as off it."},
	{"key": "pull_rear", "group": 2, "label": "Hold lost to power, rear", "unit": "%", "min": 0.0, "max": 200.0, "step": 5.0, "tc": 60.0, "pro": 25.0, "fwd": 40.0, "mtc": 60.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 60.0, "tour5": 60.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "Driving or braking makes the back slide more easily.", "down": "The back holds whatever the throttle does."},
	{"key": "spin_grip", "group": 2, "label": "Grip while wheels spin", "unit": "%", "min": 20.0, "max": 100.0, "step": 1.0, "tc": 75.0, "pro": 75.0, "fwd": 75.0, "mtc": 75.0, "f1": 75.0, "classic": 75.0, "tc5": 75.0, "hatch5": 75.0, "tour5": 75.0, "lmp12": 75.0, "gt12": 75.0, "gt12evo": 75.0, "lmgt3": 75.0, "mini": 75.0,
		"up": "Spinning the wheels costs little cornering grip.", "down": "Spinning the wheels makes that end slide."},
	{"key": "lock_grip", "group": 2, "label": "Grip while the brakes lock", "unit": "%", "min": 20.0, "max": 100.0, "step": 1.0, "tc": 75.0, "pro": 75.0, "fwd": 75.0, "mtc": 75.0, "f1": 70.0, "classic": 75.0, "tc5": 80.0, "hatch5": 80.0, "tour5": 80.0, "lmp12": 75.0, "gt12": 75.0, "gt12evo": 75.0, "lmgt3": 75.0, "mini": 75.0, "cars": ["f1", "classic", "tc5", "hatch5", "tour5", "lmp12", "gt12", "gt12evo", "lmgt3", "mini"],
		"up": "Locked wheels still slow it well.", "down": "Locked wheels slide a long way."},
	{"key": "tyre_shape", "group": 2, "label": "How suddenly it lets go", "unit": "", "min": 1.05, "max": 1.8, "step": 0.01, "tc": 1.3, "pro": 1.2, "fwd": 1.19, "mtc": 1.3, "f1": 1.19, "classic": 1.3, "tc5": 1.3, "hatch5": 1.3, "tour5": 1.3, "lmp12": 1.15, "gt12": 1.15, "gt12evo": 1.15, "lmgt3": 1.15, "mini": 1.15,
		"up": "Grip falls away more once it slides: snappier.", "down": "Slides gently and progressively."},
	{"key": "load_loss", "group": 2, "label": "Grip lost to leaning", "unit": "%", "min": 0.0, "max": 90.0, "step": 1.0, "tc": 35.0, "pro": 35.0, "fwd": 35.0, "mtc": 35.0, "f1": 35.0, "classic": 35.0, "tc5": 35.0, "hatch5": 35.0, "tour5": 35.0, "lmp12": 35.0, "gt12": 35.0, "gt12evo": 35.0, "lmgt3": 35.0, "mini": 35.0,
		"up": "Weight moving to the outside tyres costs more grip, so springs and bars matter more.", "down": "Body roll hardly changes the grip."},

	{"key": "top_speed", "group": 3, "label": "Top speed", "unit": "%", "min": 40.0, "max": 180.0, "step": 1.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "Faster on the straights.", "down": "Slower on the straights."},
	{"key": "acceleration", "group": 3, "label": "Acceleration", "unit": "%", "min": 30.0, "max": 200.0, "step": 1.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "Pulls harder, and spins its wheels sooner.", "down": "Gentler out of corners."},
	{"key": "punch", "group": 3, "label": "Throttle response", "unit": "%", "min": 10.0, "max": 300.0, "step": 5.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "The power arrives at once.", "down": "The power builds up more slowly."},
	{"key": "brakes", "group": 3, "label": "Brake strength", "unit": "%", "min": 0.0, "max": 250.0, "step": 5.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "Stops harder.", "down": "Stops more gently."},
	{"key": "drag_brake", "group": 3, "label": "Slowing when you lift off", "unit": "%", "min": 0.0, "max": 400.0, "step": 5.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "Slows more as soon as you lift off.", "down": "Coasts further."},
	{"key": "brake_front", "group": 3, "label": "Brakes moved to the front", "unit": "%", "min": -50.0, "max": 50.0, "step": 1.0, "tc": 0.0, "pro": 10.0, "fwd": 0.0, "mtc": 0.0, "f1": 0.0, "classic": 0.0, "tc5": 0.0, "hatch5": 0.0, "tour5": 0.0, "lmp12": 0.0, "gt12": 0.0, "gt12evo": 0.0, "lmgt3": 0.0, "mini": 0.0, "cars": ["tc", "pro"],
		"up": "More of the braking on the front: steadier.", "down": "More on the back: it rotates under braking."},
	{"key": "drive_front", "group": 3, "label": "Drive to the front wheels", "unit": "%", "min": 0.0, "max": 100.0, "step": 1.0, "tc": 50.0, "pro": 50.0, "fwd": 100.0, "mtc": 100.0, "f1": 0.0, "classic": 0.0, "tc5": 0.0, "hatch5": 50.0, "tour5": 50.0, "lmp12": 0.0, "gt12": 0.0, "gt12evo": 0.0, "lmgt3": 0.0, "mini": 0.0, "cars": ["tc", "pro"],
		"up": "Pulled along by the front: pushes wide on power.", "down": "Pushed by the back: the tail can step out on power."},
	{"key": "spool", "group": 3, "label": "Held straight by the front spool", "unit": "%", "min": 0.0, "max": 100.0, "step": 1.0, "tc": 10.0, "pro": 0.0, "fwd": 0.0, "mtc": 0.0, "f1": 0.0, "classic": 0.0, "tc5": 0.0, "hatch5": 0.0, "tour5": 0.0, "lmp12": 0.0, "gt12": 0.0, "gt12evo": 0.0, "lmgt3": 0.0, "mini": 0.0, "cars": ["tc", "pro"],
		"up": "Off the throttle and on the brakes it wants to go straight on.", "down": "It turns in more when you lift or brake."},
	{"key": "rolling", "group": 3, "label": "Rolling resistance", "unit": "%", "min": 0.0, "max": 500.0, "step": 10.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "Loses speed sooner when coasting.", "down": "Rolls more freely."},
	{"key": "air_drag", "group": 3, "label": "Air resistance", "unit": "%", "min": 0.0, "max": 500.0, "step": 10.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "Slows more at high speed.", "down": "Slips through the air."},

	{"key": "down_front", "group": 3, "label": "Downforce, front", "unit": "%", "min": 0.0, "max": 500.0, "step": 10.0, "tc": 100.0, "pro": 100.0, "fwd": 0.0, "mtc": 0.0, "f1": 0.0, "classic": 0.0, "tc5": 0.0, "hatch5": 0.0, "tour5": 0.0, "lmp12": 0.0, "gt12": 0.0, "gt12evo": 0.0, "lmgt3": 0.0, "mini": 0.0, "cars": ["tc", "pro"],
		"up": "More steering the faster it goes.", "down": "Less steering at high speed."},
	{"key": "down_rear", "group": 3, "label": "Downforce, rear", "unit": "%", "min": 0.0, "max": 500.0, "step": 10.0, "tc": 100.0, "pro": 100.0, "fwd": 0.0, "mtc": 0.0, "f1": 0.0, "classic": 0.0, "tc5": 0.0, "hatch5": 0.0, "tour5": 0.0, "lmp12": 0.0, "gt12": 0.0, "gt12evo": 0.0, "lmgt3": 0.0, "mini": 0.0, "cars": ["tc", "pro"],
		"up": "The back holds on better the faster it goes.", "down": "The back is looser at high speed."},

	{"key": "spring_front", "group": 4, "label": "Front springs", "unit": "%", "min": 30.0, "max": 300.0, "step": 5.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "Stiffer front: sharper, with less grip in long corners.", "down": "Softer front: it leans and dives more."},
	{"key": "spring_rear", "group": 4, "label": "Rear springs", "unit": "%", "min": 30.0, "max": 300.0, "step": 5.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "Stiffer rear: it rotates more.", "down": "Softer rear: more hold at the back."},
	{"key": "damp_front", "group": 4, "label": "Front damping", "unit": "%", "min": 20.0, "max": 300.0, "step": 5.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "The front settles slowly and firmly.", "down": "The front bounces more."},
	{"key": "damp_rear", "group": 4, "label": "Rear damping", "unit": "%", "min": 20.0, "max": 300.0, "step": 5.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "The back settles slowly and firmly.", "down": "The back bounces more."},
	{"key": "bar_front", "group": 4, "label": "Front anti-roll bar", "unit": "%", "min": 0.0, "max": 500.0, "step": 10.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0, "cars": ["tc", "pro", "fwd", "mtc", "tc5", "hatch5", "tour5"],
		"up": "Leans less at the front, and pushes wide more.", "down": "Leans more at the front, with more steering."},
	{"key": "bar_rear", "group": 4, "label": "Rear anti-roll bar", "unit": "%", "min": 0.0, "max": 500.0, "step": 10.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0, "cars": ["tc", "pro", "fwd", "mtc", "tc5", "hatch5", "tour5"],
		"up": "Leans less at the back, and rotates more.", "down": "Leans more at the back, with more rear hold."},
	{"key": "side_spring", "group": 4, "label": "Side springs (T-plate)", "unit": "%", "min": 0.0, "max": 500.0, "step": 10.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0, "cars": ["f1", "classic", "lmp12", "gt12", "gt12evo", "lmgt3", "mini"],
		"up": "The pod leans less against the car: more steering, less rear hold.", "down": "The pod leans more: steadier, with more rear hold."},
	{"key": "side_damp", "group": 4, "label": "Side dampers (rubbing discs)", "unit": "%", "min": 0.0, "max": 400.0, "step": 10.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0, "cars": ["f1", "classic", "lmp12", "gt12", "gt12evo", "lmgt3", "mini"],
		"up": "The car leans over more slowly.", "down": "The car leans over at once."},
	{"key": "rc_front", "group": 4, "label": "Front roll centre", "unit": "mm", "min": -12.0, "max": 20.0, "step": 0.5, "tc": 0.0, "pro": 0.0, "fwd": 0.0, "mtc": 0.0, "f1": 0.0, "classic": 0.0, "tc5": 0.0, "hatch5": 0.0, "tour5": 0.0, "lmp12": 0.0, "gt12": 0.0, "gt12evo": 0.0, "lmgt3": 0.0, "mini": 0.0,
		"up": "Higher: the front leans less and reacts faster.", "down": "Lower: the front leans more."},
	{"key": "rc_rear", "group": 4, "label": "Rear roll centre", "unit": "mm", "min": -12.0, "max": 20.0, "step": 0.5, "tc": 0.0, "pro": 0.0, "fwd": 0.0, "mtc": 0.0, "f1": 0.0, "classic": 0.0, "tc5": 0.0, "hatch5": 0.0, "tour5": 0.0, "lmp12": 0.0, "gt12": 0.0, "gt12evo": 0.0, "lmgt3": 0.0, "mini": 0.0,
		"up": "Higher: the back leans less and reacts faster.", "down": "Lower: the back leans more."},
	{"key": "dive", "group": 4, "label": "Dive and squat", "unit": "%", "min": 0.0, "max": 100.0, "step": 1.0, "tc": 60.0, "pro": 60.0, "fwd": 60.0, "mtc": 60.0, "f1": 60.0, "classic": 60.0, "tc5": 60.0, "hatch5": 60.0, "tour5": 60.0, "lmp12": 60.0, "gt12": 60.0, "gt12evo": 60.0, "lmgt3": 60.0, "mini": 60.0,
		"up": "The nose dives under braking and rises under power more.", "down": "It stays level."},

	{"key": "bounce_light", "group": 5, "label": "Bounce off barriers, light touch", "unit": "%", "min": 0.0, "max": 100.0, "step": 1.0, "tc": 30.0, "pro": 30.0, "fwd": 30.0, "mtc": 30.0, "f1": 30.0, "classic": 30.0, "tc5": 30.0, "hatch5": 30.0, "tour5": 30.0, "lmp12": 30.0, "gt12": 30.0, "gt12evo": 30.0, "lmgt3": 30.0, "mini": 30.0,
		"up": "Springs away from a light touch.", "down": "A light touch just stops it."},
	{"key": "bounce_hard", "group": 5, "label": "Bounce off barriers, hard hit", "unit": "%", "min": 0.0, "max": 100.0, "step": 1.0, "tc": 10.0, "pro": 10.0, "fwd": 10.0, "mtc": 10.0, "f1": 10.0, "classic": 10.0, "tc5": 10.0, "hatch5": 10.0, "tour5": 10.0, "lmp12": 10.0, "gt12": 10.0, "gt12evo": 10.0, "lmgt3": 10.0, "mini": 10.0,
		"up": "Thrown back further by a big hit.", "down": "A big hit stops it dead."},
	{"key": "scrape", "group": 5, "label": "Barrier scraping", "unit": "%", "min": 0.0, "max": 500.0, "step": 10.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "Rubbing along a barrier slows it and pulls it round.", "down": "Slides along barriers."},
	{"key": "roll_hit", "group": 5, "label": "Roll from a knock", "unit": "%", "min": 0.0, "max": 300.0, "step": 10.0, "tc": 20.0, "pro": 20.0, "fwd": 20.0, "mtc": 20.0, "f1": 20.0, "classic": 20.0, "tc5": 20.0, "hatch5": 20.0, "tour5": 20.0, "lmp12": 20.0, "gt12": 20.0, "gt12evo": 20.0, "lmgt3": 20.0, "mini": 20.0,
		"up": "Knocks lean it over more.", "down": "Stays flat when it touches a barrier."},
	{"key": "grass_drag", "group": 5, "label": "Slowed by grass", "unit": "%", "min": 0.0, "max": 400.0, "step": 10.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "Grass slows it more.", "down": "Runs across grass more easily."},
	{"key": "grass_pull", "group": 5, "label": "Pulled in by thick grass", "unit": "%", "min": 0.0, "max": 400.0, "step": 10.0, "tc": 100.0, "pro": 100.0, "fwd": 100.0, "mtc": 100.0, "f1": 100.0, "classic": 100.0, "tc5": 100.0, "hatch5": 100.0, "tour5": 100.0, "lmp12": 100.0, "gt12": 100.0, "gt12evo": 100.0, "lmgt3": 100.0, "mini": 100.0,
		"up": "With one side's wheels in thick grass (St Anne's Park), it's drawn in harder.", "down": "Easier to steer back out."},
]


## Where the 1:5 cars, eight times the weight, need a slider to run from and to: [min, max, step].
const TC5_RANGES := {
	"mass": [7.0, 16.0, 0.1], "cg_height": [30.0, 80.0, 0.5], "inertia_yaw": [150.0, 900.0, 5.0],
	"inertia_roll": [30.0, 200.0, 1.0], "inertia_pitch": [150.0, 900.0, 5.0],
	"rc_front": [-20.0, 35.0, 0.5], "rc_rear": [-20.0, 35.0, 0.5],
}


## And the 1:12 cars, two thirds of a 1:10 one.
const TWELFTH_RANGES := {
	"mass": [0.6, 1.4, 0.01], "cg_height": [8.0, 30.0, 0.125], "inertia_yaw": [2.0, 15.0, 0.1],
	"inertia_roll": [0.6, 6.0, 0.1], "inertia_pitch": [2.0, 20.0, 0.1],
	"rear_off": [-40.0, 60.0, 0.5],
}


## And where the touring cars', for the quickest motors, do.
const TC_RANGES := {"top_speed": [40.0, 300.0, 1.0], "acceleration": [30.0, 300.0, 1.0], "brakes": [0.0, 300.0, 5.0]}


## A slider's [min, max, step] on that car.
static func limits(field: Dictionary, car: String) -> Array:
	if car in ["tc", "pro"] and TC_RANGES.has(field.key):
		return TC_RANGES[field.key]
	var own: Dictionary = {"tc5": TC5_RANGES, "hatch5": TC5_RANGES, "tour5": TC5_RANGES, "lmp12": TWELFTH_RANGES, "gt12": TWELFTH_RANGES, "gt12evo": TWELFTH_RANGES, "lmgt3": TWELFTH_RANGES, "mini": TWELFTH_RANGES}.get(car, {})
	return own.get(field.key, [field.min, field.max, field.step])


## Which standard cars a set of sliders was made on. 2: the frontie, F1 car and Formula
## Classic changed on 28 Dec 2026. 3: the 1:5 did, later that day. Add one, and to WAS, when
## a car changes again.
const BASE := 3
## Those cars before that. was: a slider's old standard number; by: how many times
## bigger the car's own is now, for the sliders in percent; plus: how much has been added to it,
## for the sliders that start from 0; base: the first BASE with the car as it is now.
## (Not the touring car, which spun when it braked: older sliders get its cure too.)
const WAS := {
	"fwd": {"base": 2, "was": {"steer_lock": 21.5, "servo_speed": 10.5, "rear_off": 0.0, "pull_rear": 60.0, "tyre_shape": 1.3},
		"by": {"grip": 1.06, "top_speed": 1.1, "acceleration": 1.2, "punch": 3.0}},
	"f1": {"base": 2, "was": {"mass": 1.1, "steer_lock": 21.5, "steer_fast": 110.0, "servo_speed": 10.5, "front_on": -8.0, "front_off": -8.0, "pull_front": 60.0, "lock_grip": 75.0, "tyre_shape": 1.3},
		"by": {"bite_front": 1.05, "bite_rear": 0.94, "grip": 1.15, "grip_rear": 1.04, "top_speed": 1.2, "acceleration": 1.25, "punch": 3.0, "brakes": 0.9, "drag_brake": 0.8, "rolling": 0.6, "grass_drag": 0.7}},
	"classic": {"base": 2, "was": {"mass": 1.2, "steer_lock": 21.5, "servo_speed": 10.5},
		"by": {"grip": 1.1, "top_speed": 1.15, "acceleration": 1.2, "punch": 2.4, "brakes": 0.8}},
	"tc5": {"base": 3, "was": {"pull_front": 60.0, "lock_grip": 75.0}, "plus": {"rc_rear": 3.0},
		"by": {"yaw_damping": 0.8, "grip_front": 1.21, "grip_rear": 1.25, "top_speed": 1.08, "acceleration": 1.25, "punch": 1.2, "drag_brake": 0.8, "rolling": 0.6}},
}


## Sliders from an older report or saved set, so the car drives as it did when they were
## made. (With nothing moved it's just the standard car, whatever that is now.)
static func from_older(values, car: String, base: int) -> Dictionary:
	if not (values is Dictionary) or values.is_empty() or not WAS.has(car) or base >= WAS[car].base:
		return values if values is Dictionary else {}
	var out: Dictionary = values.duplicate()
	for key: String in WAS[car].was:
		if not (out.get(key) is float or out.get(key) is int):
			out[key] = WAS[car].was[key]
	for key: String in WAS[car].by:
		var v = out.get(key, 100.0)
		out[key] = (float(v) if v is float or v is int else 100.0) / float(WAS[car].by[key])
	for key: String in WAS[car].get("plus", {}):
		var v = out.get(key, 0.0)
		out[key] = (float(v) if v is float or v is int else 0.0) - float(WAS[car].plus[key])
	return out


## The Club Racer (once Pro 17.5T): the touring car with Joe's own Test mode settings of 28 Dec 2026 (18.594 s
## at Cotswold), as sliders on the standard one. His speed and pull are in the class's own
## numbers (CarPhysics.SPEED_CLASSES).
const PRO := {
	"spool": 0.0, # (his rear grip off the power does its work)
	"front_weight": 45.0, "cg_height": 19.25, "inertia_yaw": 20.0, "inertia_roll": 7.4, "inertia_pitch": 14.0, "yaw_damping": 130.0,
	"steer_lock": 25.0, "steer_fast": 85.0, "bite_front": 95.0, "grip": 105.0, "grip_rear": 140.0, "front_on": 0.0,
	"front_off": 15.0, "rear_on": 2.0, "rear_off": 30.0, "pull_front": 80.0, "pull_rear": 25.0, "tyre_shape": 1.2,
	"punch": 130.0, "brakes": 145.0, "brake_front": 10.0,
}


## The numbers step_car and the collisions use straight from here (the rest
## go into CarSetup.Derived). These are the standard touring car's.
class Feel:
	var mass := 1.3
	var tyres_for := 0.0 # the weight (kg) its tyres' grip is for, if it carries more or less than that (0: its own)
	var inertia := 0.012
	var roll_inertia := 0.0043
	var pitch_inertia := 0.0165
	var max_steer := 21.5 * PI / 180.0
	var steer_fast := 1.1
	var servo_rate := 10.5
	var shape := 1.3
	var load_sensitivity := 0.35
	var share_front := 0.6
	var share_rear := 0.6
	var spin := 1.0
	var lock_grip := 0.75
	var drive_front := 0.5
	var brake_front := 0.0
	var spool := 0.0
	var down_front := 0.0
	var down_rear := 0.0
	var rolling := 0.35
	var drag := 0.012
	var pitch_share := 0.6
	var light_bounce := 0.8
	var hard_bounce := 0.45
	var layered := false ## knocks go through the shell, the gap behind it and then the bumper (CarPhysics._give); the two bounces are then how much speed the shell and what's behind it give back
	var nose_gap := 0.012 # from the shell to the bumper once it's slid on its posts, in the middle (m)
	var nose_ends := -0.005 # how much more that is at the bumper's ends
	var bumper_half := 0.052 # half as wide as the bumper
	var bumper_k := 100000.0 # how hard it is (N/m): a printed TPU or foam one
	var tail_gap := 0.028 # behind: in to the motor pod, or to posts that stick out at the back
	var side_gap := 0.018 # between the wheels: in to the side links
	var tyre_gap := 0.002 # beside a wheel: a foam tyre's just inside the shell
	var solid := 1.0 # how many times harder all of that is, and the pipe it's met by (the 1:5 cars weigh a dozen times as much)
	var crawl := 0.35 # below this (m/s) its tyres' slip is worked out as if it were going this fast
	var shell_give := 0.0 # how much of a barrier's twist the shell takes up, moving on its posts
	var clip_give := 0.0 ## how much the shell and tyres give where only its side catches the end of a barrier (CarPhysics.CLIP)
	var scrape := 1.0
	var roll_hit := 1.0
	var grass_drag := 1.0
	var grass_pull := 1.0


## The standard cars' (shared: never change them).
static var STANDARD: Feel = _standard("tc")
static var STANDARD_PRO: Feel = _standard("pro")
static var STANDARD_FWD: Feel = _standard("fwd")
static var STANDARD_MTC: Feel = _standard("mtc")
static var STANDARD_F1: Feel = _standard("f1")
static var STANDARD_CLASSIC: Feel = _standard("classic")
static var STANDARD_TC5: Feel = _standard("tc5")
static var STANDARD_HATCH5: Feel = _standard("hatch5")
static var STANDARD_TOUR5: Feel = _standard("tour5")
static var STANDARD_LMP12: Feel = _standard("lmp12")
static var STANDARD_GT12: Feel = _standard("gt12")
static var STANDARD_GT12EVO: Feel = _standard("gt12evo")
static var STANDARD_LMGT3: Feel = _standard("lmgt3")
static var STANDARD_MINI: Feel = _standard("mini")


static func _standard(car: String) -> Feel:
	if car == "pro":
		return make(PRO, "tc")
	var f := Feel.new()
	if car in ["fwd", "mtc"]:
		f.share_front = 1.2
	if car in ["tc", "fwd"]:
		f.drag = 0.0055 # a touring car shell: about 0.021 m2 from the front, with a drag coefficient near 0.43
	if not car in ["lmp12", "gt12", "gt12evo", "lmgt3", "mini"]:
		# Every car's the same in a crash (Jon's, 1 Jan 2027): a lexan shell on posts, with what's behind it taking a hard knock, so it's drawn
		# along a pipe or ends up nose on to it, and doesn't spin round off it.
		f.layered = true
		f.light_bounce = 0.3
		f.hard_bounce = 0.1
		f.roll_hit = 0.2
		f.shell_give = 0.5
		f.clip_give = 1.0
		# From his photos under touring cars, 190 mm wide: a TPU honeycomb bumper 170 mm across, with the shell 1 to 3 mm off it. The long rear
		# posts are 8 mm from the tail, and there's nothing between the wheels until the motor and the chassis. (How hard it is is an estimate.)
		f.nose_gap = 0.001
		f.nose_ends = 0.003
		f.bumper_half = 0.085
		f.bumper_k = 50000.0
		f.tail_gap = 0.008
		f.side_gap = 0.035
		f.tyre_gap = 0.003
	if car == "fwd": # a foam one, 160 mm across, 6 mm back in the middle and well back at its ends
		f.nose_gap = 0.0045
		f.nose_ends = 0.01
		f.bumper_half = 0.08
		f.bumper_k = 25000.0
	if car in ["f1", "classic"]: # (open wheels and a wing at the front: estimates)
		f.nose_ends = 0.0
		f.bumper_half = 0.07
		f.side_gap = 0.018
	if car in ["tc5", "hatch5", "tour5"]: # twice the size and a dozen times the weight, under a thick shell, with a big foam bumper (estimates)
		f.nose_gap = 0.01
		f.nose_ends = 0.01
		f.bumper_half = 0.16
		f.tail_gap = 0.03
		f.side_gap = 0.04
		f.tyre_gap = 0.006
		f.solid = 12.0
	if car == "tc":
		f.drag = 0.0058 # (measured with a full-size wing: see CarPhysics.AERO_REAR)
		f.spool = 0.1
		f.down_front = 1.0
		f.down_rear = 1.0
	if car == "fwd": # (from a test driver's report, 28 Dec 2026, as are the F1 car's and the Formula Classic's: see WAS)
		f.max_steer = 25.0 * PI / 180.0
		f.servo_rate = 30.0
		f.shape = 1.19
		f.share_rear = 0.4
	if car == "mtc": # smaller and lighter
		f.mass = 1.2
		f.inertia = 0.0085
		f.roll_inertia = 0.003
		f.pitch_inertia = 0.0115
	if car == "f1": # light, the weight in the middle, and only its back wheels drive
		f.mass = 1.05
		f.inertia = 0.0095
		f.roll_inertia = 0.0032
		f.pitch_inertia = 0.0135
		f.drive_front = 0.0
		f.share_rear = 1.0 # (its back tyres do all the pushing and stopping)
		f.max_steer = 30.0 * PI / 180.0
		f.steer_fast = 1.04
		f.servo_rate = 30.0
		f.shape = 1.19
		f.share_front = 0.45
		f.lock_grip = 0.7
		f.rolling = 0.21
		f.grass_drag = 0.7
	if car == "classic": # the same, lighter still
		f.mass = 0.95
		f.max_steer = 29.0 * PI / 180.0
		f.servo_rate = 30.0
		f.inertia = 0.0105
		f.roll_inertia = 0.0034
		f.pitch_inertia = 0.0145
		f.drive_front = 0.0
		f.share_rear = 1.0
	if car == "tc5": # 1:5, with an engine and a full tank; its back wheels drive
		f.mass = 10.5
		f.inertia = 0.39
		f.roll_inertia = 0.076
		f.pitch_inertia = 0.38
		f.max_steer = 24.0 * PI / 180.0
		f.servo_rate = 8.0
		f.drive_front = 0.0
		f.share_rear = 1.0
		f.rolling = 2.7
		f.share_front = 0.5
		f.lock_grip = 0.8
		f.drag = 0.028
	if car == "hatch5": # the same engine in a shorter, taller car; all four wheels drive
		f.mass = 11.2
		f.inertia = 0.385
		f.roll_inertia = 0.086
		f.pitch_inertia = 0.385
		f.max_steer = 24.0 * PI / 180.0
		f.servo_rate = 8.0
		f.rolling = 3.4
		f.lock_grip = 0.8
		f.drag = 0.036
	if car == "tour5": # and in a longer, lower one, with a splitter and a wing
		f.mass = 11.4
		f.inertia = 0.425
		f.roll_inertia = 0.084
		f.pitch_inertia = 0.425
		f.max_steer = 24.0 * PI / 180.0
		f.servo_rate = 8.0
		f.rolling = 3.4
		f.lock_grip = 0.8
		f.drag = 0.034
	if car in ["lmp12", "gt12", "gt12evo", "lmgt3", "mini"]: # 1:12, light and low, and its back wheels drive
		f.mass = 0.87
		f.inertia = 0.0046
		f.roll_inertia = 0.0019
		f.pitch_inertia = 0.0072
		f.drive_front = 0.0
		f.share_rear = 1.0
		f.rolling = 0.25
		f.drag = 0.01
		f.max_steer = 30.0 * PI / 180.0 # (Jon's, 29 Dec 2026)
		f.crawl = 1.5
		# A thin lexan shell, floating on plastic posts and body clips, takes the sting out of a knock.
		f.layered = true
		f.light_bounce = 0.3
		f.hard_bounce = 0.1
		f.roll_hit = 0.2
		f.shell_give = 0.5
		f.clip_give = 1.0
		f.scrape = 1.0
		f.steer_fast = 1.2
		f.shape = 1.15 # (foam doesn't let go: full lock turns it as hard as it goes)
	if car == "lmp12": # (the slipperiest body of them)
		f.nose_gap = 0.006
		f.drag = 0.003
	if car == "gt12": # a taller body on it, and 950 g at least
		f.mass = 0.96
		f.inertia = 0.0053
		f.roll_inertia = 0.0022
		f.pitch_inertia = 0.0081
		f.drag = 0.007 # (low and sleek: the LMP12 only pulls away a little on a straight, and wins in the corners. Jon's, 31 Dec 2026)
	if car == "gt12evo": # lighter
		f.mass = 0.8
		f.inertia = 0.0045
		f.roll_inertia = 0.0019
		f.pitch_inertia = 0.0069
		f.drag = 0.007
	if car == "lmgt3": # the same, with two cells to carry
		f.mass = 0.9
		f.inertia = 0.0049
		f.roll_inertia = 0.0021
		f.pitch_inertia = 0.0076
		f.drag = 0.007
	if car == "mini": # shorter and narrower, under a tall shell
		f.mass = 0.85
		# Measured from photos under Jon's (1 Jan 2027): the shell's all but on its bumper, 1.5 mm away, which is the play on its
		# posts, and 4.5 mm at the bumper's ends. The bumper is a hard plastic that hardly squashes (Jon's; the figure's an estimate).
		f.nose_gap = 0.0
		f.nose_ends = 0.003
		f.bumper_half = 0.069
		f.bumper_k = 400000.0
		f.max_steer = 28.0 * PI / 180.0 # (Jon's Mardave Assassin)
		f.steer_fast = 1.45 # (it hadn't the angle at speed: this is a third of the way to how the LMGT3 turns there. Jon's, 31 Dec 2026)
		f.inertia = 0.004
		f.roll_inertia = 0.0021
		f.pitch_inertia = 0.0062
		f.drag = 0.02 # (a short, upright box: with the LMGT3's motor and taller gears it's still slower on a straight. Jon's, 31 Dec 2026)
	return f


static func standard(car: String) -> Feel:
	match car:
		"pro": return STANDARD_PRO
		"fwd": return STANDARD_FWD
		"mtc": return STANDARD_MTC
		"f1": return STANDARD_F1
		"classic": return STANDARD_CLASSIC
		"tc5": return STANDARD_TC5
		"hatch5": return STANDARD_HATCH5
		"tour5": return STANDARD_TOUR5
		"lmp12": return STANDARD_LMP12
		"gt12": return STANDARD_GT12
		"gt12evo": return STANDARD_GT12EVO
		"lmgt3": return STANDARD_LMGT3
		"mini": return STANDARD_MINI
	return STANDARD


static func has_car(field: Dictionary, car: String) -> bool:
	return not field.has("cars") or (field.cars as Array).has(car)


static func field(key: String) -> Dictionary:
	for f: Dictionary in FIELDS:
		if f.key == key:
			return f
	return {}


## Keeps only real sliders that are in range and moved off the standard.
static func clean(values, car: String) -> Dictionary:
	var out := {}
	if not (values is Dictionary):
		return out
	for f: Dictionary in FIELDS:
		var v = values.get(f.key)
		if not (v is float or v is int) or not is_finite(float(v)) or not has_car(f, car):
			continue
		var range := limits(f, car)
		var n := clampf(float(v), range[0], range[1])
		if absf(n - float(f[car])) > float(range[2]) * 0.01:
			out[f.key] = n
	return out


## The car's Feel with these sliders moved. `values` holds only the ones that
## are; everything else stays exactly standard.
static func make(values: Dictionary, car: String) -> Feel:
	var f := _standard(car)
	for key: String in values:
		var v: float = values[key]
		match key:
			"mass": f.mass = v
			"inertia_yaw": f.inertia = v / 1000.0
			"inertia_roll": f.roll_inertia = v / 1000.0
			"inertia_pitch": f.pitch_inertia = v / 1000.0
			"steer_lock": f.max_steer = v * PI / 180.0
			"steer_fast": f.steer_fast = v / 100.0
			"servo_speed": f.servo_rate = v
			"tyre_shape": f.shape = v
			"load_loss": f.load_sensitivity = v / 100.0
			"pull_front": f.share_front = v / 100.0
			"pull_rear": f.share_rear = v / 100.0
			"spin_grip": f.spin = v / 75.0
			"lock_grip": f.lock_grip = v / 100.0
			"drive_front": f.drive_front = v / 100.0
			"brake_front": f.brake_front = v / 100.0
			"spool": f.spool = v / 100.0
			"down_front": f.down_front = v / 100.0
			"down_rear": f.down_rear = v / 100.0
			"rolling": f.rolling = standard(car).rolling * v / 100.0
			"air_drag": f.drag = standard(car).drag * v / 100.0
			"dive": f.pitch_share = v / 100.0
			"bounce_light": f.light_bounce = v / 100.0
			"bounce_hard": f.hard_bounce = v / 100.0
			"scrape": f.scrape = v / 100.0
			"roll_hit": f.roll_hit = v / 100.0
			"grass_drag": f.grass_drag = standard(car).grass_drag * v / 100.0
			"grass_pull": f.grass_pull = v / 100.0
	return f


## The most damping (N s/m a wheel) the car can take before the physics steps
## are too coarse for it and it shakes itself apart.
static func _most_damping(f: Feel, half_track: float, half_length: float) -> float:
	var step := 1.0 / 500.0
	return 0.8 * minf(f.mass / 4.0, minf(f.roll_inertia / (4.0 * half_track * half_track), f.pitch_inertia / (4.0 * half_length * half_length))) / step


## Puts the sliders that work on the setup's own numbers into `out` (a
## CarSetup.Derived already worked out from the setup sheet).
static func apply(out, values: Dictionary, car: String) -> void:
	out.feel = make(values, car) if not values.is_empty() else standard(car)
	if values.is_empty():
		return
	for key: String in values:
		var v: float = values[key]
		var part := v / 100.0
		var moved := v - float(field(key)[car])
		match key:
			"front_weight":
				# (its centre of mass moves; the wheels stay where they are drawn)
				var by: float = out.L * moved / 100.0
				out.a -= by
				out.b += by
				out.shift -= by
			"cg_height": out.h += moved / 1000.0
			"yaw_damping": out.yawDamping *= part
			"bite_front": out.cornerF *= part
			"bite_rear": out.cornerR *= part
			"grip": out.mu *= part
			"grip_front": out.gripF.mid *= part
			"grip_rear": out.gripR.mid *= part
			"front_on": out.gripF.on += moved / 100.0
			"front_off": out.gripF.off += moved / 100.0
			"rear_on": out.gripR.on += moved / 100.0
			"rear_off": out.gripR.off += moved / 100.0
			"top_speed": out.maxSpeedFactor *= part
			"acceleration": out.driveFactor *= part
			"punch": out.punchRate *= part
			"brakes":
				out.brakeDecel *= part
				out.brakeF *= part
				out.brakeR *= part
			"drag_brake":
				out.dragDecel *= part
				out.overrun *= part
			"spring_front": out.kWheelF *= part
			"spring_rear": out.kWheelR *= part
			"damp_front": out.cWheelF *= part
			"damp_rear": out.cWheelR *= part
			"bar_front": out.kBarF *= part
			"bar_rear": out.kBarR *= part
			"side_spring": out.kSide *= part
			"side_damp":
				out.cSide *= part
				out.rub *= part
			"rc_front": out.hrf += v / 1000.0
			"rc_rear": out.hrr += v / 1000.0
	var most := _most_damping(out.feel, maxf(out.tf, out.tr) / 2.0, maxf(out.a, out.b))
	out.cWheelF = minf(out.cWheelF, most)
	out.cWheelR = minf(out.cWheelR, most)

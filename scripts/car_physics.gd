## The car model for a 1/10 scale 4WD electric touring car (the website's
## components/drive/carPhysics.ts is a line-for-line port). Units are SI.
##
## A rigid body in 3D on four sprung wheels, so cars can pitch, roll, take
## off, land, tip over and end up on their roofs. The tyres use the same grip
## model as the old flat model (axle_grip, lateral_force, ...), fed with the
## loads the springs actually carry.
##
## Frames: world x and y are the track's (x right, y down in the designer)
## and world Z = x × y points down into the carpet; `z` and `vz` in the state
## are height and climb rate (up positive) for everyone else's convenience.
## The body frame is x forward, y right, z down. The orientation is a unit
## quaternion (body → world). Heading: the car faces (cos heading,
## sin heading); positive steer / yaw rate turns it towards increasing
## heading, which is to the driver's right. Roll is positive leaning right,
## pitch positive nose up.
##
## All arithmetic is on scalar floats (64-bit) so the website gives the
## same numbers; Vector3 would round to 32 bits.
extends RefCounted

const CarSetup = preload("res://scripts/car_setup.gd")
const CarFeel = preload("res://scripts/car_feel.gd")

## The only tracks the 1:5 cars race at (Joe's list, 30 Dec 2026).
const BIG_TRACKS := ["brookland", "cotswold", "craigavon", "crystal_palace", "mendip", "snetterton", "stannes", "wombwell"]

## Wheel speed (m/s) per motor kV: a 2S LiPo under load (7.7 V), the setup sheet's
## default 5.5:1 final drive and 64 mm tyres. A class's maxSpeed is the
## motor's no-load speed (the drive force falls to nothing there, like a
## motor's torque curve); the setup's FDR scales it (maxSpeedFactor).
const WHEEL_PER_KV := 1.0 / 5.5 / 60.0 * TAU * 0.032 # and for each volt
const SPEED_PER_KV := 7.7 * WHEEL_PER_KV
## drive: pull at a standstill per kg (m/s²) before grip limits it.
## steer: share of the steering lock the class gets; front: front tyre grip
## (beginner cars run a gentler dual rate and a safer, understeery setup).
##
## The motors are Hobbywing's, for every class they make one for (Jon's, 31 Dec 2026), but for the F1 Modern's, which is as it was: Mark's working on that car. kV and watts at their best:
## where the rules let any motor of the class's turns be run, it has the V10 G4R: LMP12 and GT12 13.5T 4100 and 297,
## Club Racer and GT12 Evo 17.5T 3150 and 213, Novice and the MTC 21.5T 2600 and 166. Modified has the
## V10 G3s (CarSetup.MODIFIED_MOTORS). The rest have the fixed-timing Justock G2.1: 17.5T 2450 and
## 157, 21.5T 2050 and 115, 25.5T 1600 and 86. They're rated at 7.4 V, and make more or less by the square of the volts.
## A motor's best is at half its top speed, so drive is 4 x watts x the share that gets to the wheels / (the car's
## kg x maxSpeed), with a volt cancelled out.
## volts: what the battery gives in a race, on average. Jon's LMGT3 takes about 700 mAh from two cells in 4 minutes at
## BMCC, which is 10.5 A, or 0.42 of the amps its motor's best is at. The Minis and the MTC take that share of theirs.
## In 8 minutes an LMP12 or GT12 takes 2500 to 3500 mAh, and an Evo 1800 to 2500 (Jon's, 31 Dec 2026). Touring
## cars take 1800 to 2500 mAh in 5 minutes, more with more grip: Club Racer has the middle of that (0.52 of its motor's amps), Beginner,
## Novice and the Frontie the same share of theirs, and Modified the most of it, as grip holds it back before its motor does.
## The volts are the cells' at half of what a heat takes, less what's lost in the pack and leads (11 milliohms, or 7 for one cell).
## board: the name its lap records go by, where it isn't the class's own: it got a new motor, so it started a new
## leaderboard. The old one's times stay stored, unseen. The same as the website's; firestore.rules lists them all.
const RATED := 7.4 * 7.4
const BELTS := 0.88 # the share of its power a car with belts and diffs gets to the wheels
const GEARS := 0.95 # and one with only a pinion and a spur gear
## (Joe renamed two on 31 Dec 2026: "club" was Club and is Novice, "pro" was Pro 17.5T and is Club Racer. The ids stay,
## as saved setups, replays and rooms go by them.)
## How much harder the Mini Sport and the LMGT3 (the same motor) pull in a straight line than the Clubman: half way to all their
## motor has, which made the Sport twitchy when slow (Jon's, 31 Dec 2026). In a bend they pull as it does (BENDS).
const MINI_PUNCH := 1.1
## The Clubman's pull at a standstill (m/s²), as it was settled by driving it at 58 W and 1200 kv: its kv only changes its top speed.
const CLUBMAN_PULL := 4.0 * 58.0 * GEARS * 8.15 / (RATED * 0.85 * 1200.0 / 60.0 * PI * 0.044 * 24.0 / 40.0)
const SPEED_CLASSES := {
	"beginner": {"label": "Beginner (25.5T)", "kv": 1600.0, "volts": 8.05, "maxSpeed": 1600.0 * 8.05 * WHEEL_PER_KV, "drive": 4.0 * 86.0 * BELTS * 8.05 / (RATED * 1.3 * 1600.0 * WHEEL_PER_KV), "steer": 0.88, "front": 0.92, "board": "beginner2"},
	"club": {"label": "Novice (21.5T)", "kv": 2600.0, "volts": 7.9, "maxSpeed": 2600.0 * 7.9 * WHEEL_PER_KV, "drive": 4.0 * 166.0 * BELTS * 7.9 / (RATED * 1.3 * 2600.0 * WHEEL_PER_KV), "steer": 1.0, "front": 1.0, "board": "club2"},
	# A touring car on a 17.5 turn motor, with its own handling (CarFeel.PRO), Joe's own: what most clubs run as "17.5 blinky".
	"pro": {"label": "Club Racer (17.5T)", "kv": 3150.0, "volts": 7.75, "maxSpeed": 3150.0 * 7.75 * WHEEL_PER_KV, "drive": 4.0 * 213.0 * BELTS * 7.75 / (RATED * 1.3 * 3150.0 * WHEEL_PER_KV), "steer": 1.0, "front": 1.0, "feel": "pro", "board": "pro2"},
	# Any motor (CarSetup.MODIFIED_MOTORS): these are the 5T's numbers, which it starts with.
	"modified": {"label": "Modified (Open)", "kv": 6500.0, "volts": 7.65, "maxSpeed": 6500.0 * 7.65 * WHEEL_PER_KV, "drive": 4.0 * 443.0 * BELTS * 7.65 / (RATED * 1.3 * 6500.0 * WHEEL_PER_KV), "steer": 1.0, "front": 1.0, "board": "modified2"},
	# The front-wheel drive "frontie": a 17.5 turn motor, which its speed controller holds to 17,500 rpm,
	# as the BRCA's 2026 rules have it (15,000 before that, with any gears).
	"frontie": {"label": "Frontie (17.5T)", "kv": 2450.0, "volts": 7.8, "maxSpeed": 2450.0 * 7.8 * WHEEL_PER_KV, "drive": 4.0 * 157.0 * BELTS * 7.8 / (RATED * 1.3 * 2450.0 * WHEEL_PER_KV), "steer": 1.0, "front": 1.0, "fwd": true, "car": "fwd", "most_revs": 17500.0, "board": "frontie2"},
	# The MTC: a small front-wheel drive car on 54.6 mm tyres, with a 21.5 turn motor (4.9:1).
	"mtc": {"label": "MTC (21.5T/17.5T)", "kv": 2600.0, "volts": 8.05, "maxSpeed": 2600.0 * 8.05 * WHEEL_PER_KV * 0.0273 / 0.032, "drive": 4.0 * 166.0 * BELTS * 8.05 / (RATED * 1.2 * 2600.0 * WHEEL_PER_KV * 0.0273 / 0.032), "steer": 1.0, "front": 1.0, "fwd": true, "car": "mtc", "board": "mtc2"},
	# The F1 car: light, rear-wheel drive, with a 21.5 turn motor (2.9:1).
	"f1": {"label": "F1 Modern (21.5T)", "kv": 1800.0, "maxSpeed": 1800.0 * SPEED_PER_KV * 1.944, "drive": 12.5, "steer": 1.0, "front": 1.0, "rwd": true, "car": "f1"},
	# The Formula Classic: rear-wheel drive, with a 21 turn brushed motor (4:1).
	"classic": {"label": "Formula Classic (21T Brushed)", "kv": 2700.0, "maxSpeed": 2700.0 * SPEED_PER_KV * 1.17875, "drive": 10.8, "steer": 1.0, "front": 1.0, "rwd": true, "car": "classic"},
	# The 1:5 touring car: rear-wheel drive, a 23 cc two-stroke at TOP_REVS (5.56:1), 8% quicker and a
	# quarter stronger than worked out, as its two test drivers wanted (28 Dec 2026).
	"tc5": {"label": "1:5 Touring (23cc Petrol)", "kv": 0.0, "maxSpeed": TOP_REVS / 60.0 / (63.0 / 34.0 * 72.0 / 24.0) * TAU * 0.0635 * 1.08, "drive": 15.625, "steer": 1.0, "front": 1.0, "rwd": true, "car": "tc5", "outdoor": true},
	# The 1:5 four-wheel drive car: the same engine (5.33:1) in a heavier, blunter car, and the belt
	# and second diff take a little of its pull. (Without the 8% of top speed the drivers added there.)
	"hatch5": {"label": "1:5 4WD Hatch (23cc Petrol)", "kv": 0.0, "maxSpeed": TOP_REVS / 60.0 / (40.0 / 24.0 * 48.0 / 15.0) * TAU * 0.0635, "drive": 13.3, "steer": 1.0, "front": 1.0, "car": "hatch5", "outdoor": true},
	# The 1:5 four-wheel drive touring car: the same engine and gears, longer, lower and a little slipperier.
	"tour5": {"label": "1:5 4WD Touring (23cc Petrol)", "kv": 0.0, "maxSpeed": TOP_REVS / 60.0 / (40.0 / 24.0 * 48.0 / 15.0) * TAU * 0.0635, "drive": 13.3, "steer": 1.0, "front": 1.0, "car": "tour5", "outdoor": true},
	# (The 1:12 cars pull hard from the first touch: a LiPo cell gives all it has at once. Jon's, 29 Dec 2026.)
	# The LMP12, the first of the 1:12 pan cars: with a 13.5 turn motor on one LiPo cell,
	# going 66.9 mm for each turn of it (41.5 mm tyres, 39/76 gears). trial: its handling isn't
	# settled and the website doesn't have it, so its laps aren't put on the leaderboards.
	"lmp12": {"label": "LMP12 (13.5T 1S)", "kv": 4100.0, "volts": 3.9, "maxSpeed": 4100.0 * 3.9 / 60.0 * PI * 0.0415 * 39.0 / 76.0, "drive": 4.0 * 297.0 * GEARS * 3.9 / (RATED * 0.87 * 4100.0 / 60.0 * PI * 0.0415 * 39.0 / 76.0), "steer": 1.0, "front": 1.0, "rwd": true, "car": "lmp12", "trial": true},
	# The GT12: the LMP12's motor and cell in a heavier car, on any tyres, 65.2 mm a turn.
	"gt12": {"label": "GT12 (13.5T 1S)", "kv": 4100.0, "volts": 3.9, "maxSpeed": 4100.0 * 3.9 / 60.0 * PI * 0.0415 * 38.0 / 76.0, "drive": 4.0 * 297.0 * GEARS * 3.9 / (RATED * 0.96 * 4100.0 / 60.0 * PI * 0.0415 * 38.0 / 76.0), "steer": 1.0, "front": 1.0, "rwd": true, "car": "gt12", "trial": true},
	# The GT12 Evo: 17.5 turns on one cell, on control tyres, 83.3 mm a turn.
	"gt12evo": {"label": "GT12 Evo (17.5T 1S)", "kv": 3150.0, "volts": 3.95, "maxSpeed": 3150.0 * 3.95 / 60.0 * PI * 0.0415 * 46.0 / 72.0, "drive": 4.0 * 213.0 * GEARS * 3.95 / (RATED * 0.8 * 3150.0 / 60.0 * PI * 0.0415 * 46.0 / 72.0), "steer": 1.0, "front": 1.0, "rwd": true, "car": "gt12evo", "trial": true},
	# The LMGT3 (as Hednesford run it): a fixed 25.5 turns on two cells, 39/76 gears (Jon's, 30 Dec 2026), 69.3 mm a turn.
	# It pulls as the Mini Sport does, with the same motor (Jon's, 31 Dec 2026).
	"lmgt3": {"label": "LMGT3 (25.5T 2S)", "kv": 1600.0, "volts": 8.15, "maxSpeed": 1600.0 * 8.15 / 60.0 * PI * 0.043 * 39.0 / 76.0, "drive": MINI_PUNCH * CLUBMAN_PULL, "steer": 1.0, "front": 1.0, "rwd": true, "car": "lmgt3", "trial": true},
	# The 1:12 Mini, as Mini Masters' Sport class: 25.5 turns on
	# two cells, on 32 pitch gears, 76.0 mm a turn (44 mm tyres), as most ran at the Mini Masters.
	# It pulls away a little harder than the Clubman (MINI_PUNCH), then goes on to more speed: with all its motor's pull (28 m/s²) it was
	# twitchy when slow and ran wide when quick, and the Clubman is how a Mini should drive (Jon's, 31 Dec 2026).
	"mini": {"label": "Mini Sport (25.5T 2S)", "kv": 1600.0, "volts": 8.15, "maxSpeed": 1600.0 * 8.15 / 60.0 * PI * 0.044 * 22.0 / 40.0, "drive": MINI_PUNCH * CLUBMAN_PULL, "steer": 1.0, "front": 1.0, "rwd": true, "car": "mini", "trial": true},
	# The Clubman class: the same car with 30.5 turns, and 2 teeth more on the pinion (82.9 mm a turn). 1300 kv
	# (Jon's, 1 Jan 2027): a Battcave 30.5T read 1314 on a motor analyser (8 V, no load, 32° of timing), and scaling
	# Hobbywing's 25.5T gives about 1340. It was 1200 before.
	"miniclub": {"label": "Mini Clubman (30.5T 2S)", "kv": 1300.0, "volts": 8.15, "maxSpeed": 1300.0 * 8.15 / 60.0 * PI * 0.044 * 24.0 / 40.0, "drive": CLUBMAN_PULL, "steer": 1.0, "front": 1.0, "rwd": true, "car": "mini", "trial": true},
}
## What each pulls with while it's turning: [pull at a standstill (m/s²), top speed (m/s)], as "drive" and "maxSpeed" are, which
## the setup's gears scale the same way. Hobbywing's motors pull up to four times what the cars' handling was settled with, and
## held flat out round a bend that took all their driven tyres had, so they went straight on. This is the pull they had
## then, so they steer as they did (Jon's, 31 Dec 2026); the motor's own comes in as they straighten up.
const BENDS := {
	"beginner": [13.67, 7.11],
	"club": [21.86, 11.85],
	"pro": [26.8, 17.51], # (0.63 of its motor's, Joe's choice, 1 Jan 2027. At 38.46, 0.9, it ran wide out of corners; Novice's 0.53 was a little weak)
	"modified": [12.17, 36.62],
	"frontie": [15.4, 13.11],
	"mtc": [11.21 / 0.93, 11.31 / 0.95], # (for its 21.5T, CarSetup.MOTORS)
	"lmp12": [17.3, 13.74],
	"gt12": [10.5, 12.77], # (this and the Evo's are what turns them as the LMGT3 does, whose shell they have: Jon's, 31 Dec 2026)
	"gt12evo": [9.6, 12.29],
	"lmgt3": [11.13, 12.77], # (the Mini Sport's: they have the same motor)
	"mini": [11.13, 12.77], # (the Clubman's, so it's the same in a bend)
	"miniclub": [11.13, 12.77],
}
## A touring car's air drag when BENDS was settled (N at 1 m/s). It has less now, which let it run on faster, and so wider, when
## it's held flat out round a bend: the difference comes off its pull there (Joe, 1 Jan 2027). It was 0.012; the rest makes up
## for the grip its front lost when the downforce was measured.
const BENDS_AIR := 0.015
## How far it's turned before that starts to count, and when it counts in full: [its wheels (of their lock), its tyres (of their grip)].
## The 1:12 cars' comes in over more of it, all of them as the LMGT3's does: over as little as the others' the power went away at every
## small correction, which felt like it was hesitating (Jon's, 1 Jan 2027). The Minis' is over a little less, or they surge with the steering held on.
const BENDS_FROM := [0.08, 0.3, 0.12, 0.4]
const BENDS_FROM_OWN := {"lmp12": [0.1, 0.8, 0.2, 0.9], "gt12": [0.1, 0.8, 0.2, 0.9], "gt12evo": [0.1, 0.8, 0.2, 0.9], "lmgt3": [0.1, 0.8, 0.2, 0.9],
	"mini": [0.1, 0.7, 0.15, 0.7], "miniclub": [0.1, 0.7, 0.15, 0.7]}
## And how long the front-wheel drive and touring cars take to let it back in as the driver straightens up (s): it came back in a tenth of a second,
## like a turbo cutting in (a player's, 1 Jan 2027). They turn as they did: their front tyres drive and steer, so with any more pull in
## the bend itself they'd run straight on. The touring cars had the same jump (Joe's, 2 Jan 2027).
const BENDS_BACK := {"mtc": 0.4, "frontie": 0.4, "beginner": 0.4, "club": 0.4, "pro": 0.4, "modified": 0.55}
const BENDS_IN := 0.1 # and it's held back over this long as they turn in
const BENDS_LEAST := 0.25 # and never less than this much of its standing pull, or past its old top speed it would have none

## How much a 1:12 car's steering does about the middle, against a straight line (slow_steer).
const SOFT_CENTRE := 0.4
const MINI_CENTRE := 0.36 # (the same turn for it as the LMGT3, being shorter)
## How much of a 1:12 car's steering a driver gets when it's slow (slow_steer).
const SLOW_STEER := {"lmp12": 0.7, "gt12": 0.7, "gt12evo": 0.7, "lmgt3": 0.7, "mini": 0.69} # (the Mini's shorter, so it needs less to turn as they do)
## At a crawl, what turns them as tightly as the real ones, outside edge to outside edge (Jon's, 29 Dec
## 2026): 1.2 m for the LMP12 and GTs (a Schumacher Eclipse 3 set to 30°), 1.24 m for the Mini (a
## Mardave Assassin set to 28°). Real wheels turn less than the angle they're set to.
const CRAWL_STEER := {"lmp12": 0.785, "gt12": 0.785, "gt12evo": 0.785, "lmgt3": 0.785, "mini": 0.75} # (the Mini a little more than the real one's, a third of the way to the LMGT3: Jon's, 31 Dec 2026)
## And at speed: the LMP12 has the most grip and was twitchy with as much as the others (Jon's, 30 Dec 2026).
const FAST_STEER := {"lmp12": 0.77, "gt12": 1.0, "gt12evo": 1.0, "lmgt3": 1.0, "mini": 1.05} # (with 1.2 the Mini was far too quick to answer, and hard to get straight: Jon's, 1 Jan 2027)
## The 1:5 cars' engine (rpm): where a class's top speed is, and ticking over.
const TOP_REVS := 19500.0
const IDLE_REVS := 3300.0
## What it pulls at some revs, against its best: a tuned pipe makes a two-stroke come
## alive around 10,000 and fall away quickly past 17,500.
const TORQUE := [[0.0, 0.3], [6000.0, 0.5], [9000.0, 0.72], [11000.0, 0.9], [13500.0, 1.0], [15500.0, 0.97], [17500.0, 0.82], [19500.0, 0.45], [21000.0, 0.0]]


## What a speed controller that holds the motor to so many revs lets through (0 to 1), at this share
## of the motor's own top speed: it all goes in the last hundredth.
static func under_limit(cls: Dictionary, share: float) -> float:
	return clampf((float(cls.most_revs) / (float(cls.kv) * float(cls.volts)) - share) / 0.01, 0.0, 1.0)


static func torque_at(revs: float) -> float:
	for i in range(1, TORQUE.size()):
		if revs < TORQUE[i][0]:
			var from: Array = TORQUE[i - 1]
			return from[1] + (TORQUE[i][1] - from[1]) * (revs - from[0]) / (TORQUE[i][0] - from[0])
	return 0.0


## The engine's revs at this speed: the wheels', or on the throttle at least where the
## clutch takes up. spin: how far its back wheels are spinning (0 to 1); bog: State.bog.
static func engine_revs(speed: float, throttle: float, max_speed: float, engage: float, spin := 0.0, bog := 1.0) -> float:
	var turning := absf(speed) / max_speed * TOP_REVS
	turning = maxf(turning, spin * throttle * 16500.0)
	if throttle > 0.0:
		return maxf(turning, IDLE_REVS + (engage * bog - IDLE_REVS) * minf(1.0, throttle * 2.5))
	return turning if turning > engage * 0.7 else IDLE_REVS


## Which car this class races (CarSetup.CARS): "tc", "fwd" (the frontie), "mtc", "f1", "classic", "tc5", "hatch5", "tour5", "lmp12", "gt12", "gt12evo", "lmgt3" or "mini".
static func car_of(speed_class: String) -> String:
	return SPEED_CLASSES[speed_class].get("car", "tc") if SPEED_CLASSES.has(speed_class) else "tc"


## Whose handling it has (CarSetup.Derived.of): its car's, or its own on the same car.
static func feel_of(speed_class: String) -> String:
	return SPEED_CLASSES[speed_class].get("feel", car_of(speed_class)) if SPEED_CLASSES.has(speed_class) else "tc"


## How far ahead of its centre of mass a class's car goes (m), where its weight isn't where
## its model has it. It's drawn, and sent to other players, that much further on.
static func ahead_of(speed_class: String, derived: CarSetup.Derived) -> float:
	return derived.of(feel_of(speed_class)).shift - derived.of(car_of(speed_class)).shift


## Whether this class can drive on a track (as main.gd has them): nobody runs a petrol
## car in a sports hall, and most outdoor clubs don't either, so the 1:5 cars are only for
## the tracks in BIG_TRACKS.
static func suits_track(speed_class: String, track) -> bool:
	if not SPEED_CLASSES.get(speed_class, {}).get("outdoor", false):
		return true
	var where = track.get("outdoor") if track is Dictionary else null
	if where is Dictionary: # (as an online room has it)
		return BIG_TRACKS.has(str(where.get("track", "")))
	return where is String and BIG_TRACKS.has(where.get_base_dir().get_file())


## The name a class's lap records go by.
static func board_of(speed_class: String) -> String:
	return SPEED_CLASSES.get(speed_class, {}).get("board", speed_class)


## The class to drive there: the one asked for, or Novice where it can't.
static func class_on(speed_class: String, track) -> String:
	return speed_class if suits_track(speed_class, track) else "club"


## Where the tyres touch, for the marks and dust, in the car's own frame (nose
## along +x, right +z): rear right, rear left, front right, front left.
static func wheel_places(s: CarSetup.Derived, car: String) -> Array:
	var own := car in ["mtc", "f1", "classic", "tc5", "hatch5", "tour5"] or CarSetup.TWELFTHS.has(car)
	var front := s.a if own else CAR_A + s.shift
	var rear := -s.b if own else -CAR_B + s.shift
	var half := s.tf / 2.0 if own else 0.082
	return [Vector3(rear, 0.0, half), Vector3(rear, 0.0, -half), Vector3(front, 0.0, half), Vector3(front, 0.0, -half)]


## What a driver's steering (-1 to 1) asks of the wheels. A 1:12 car's are gentle about the middle and
## go all the way at the end of it: enough that a transmitter needs about 50% of expo to feel as 80%
## did without. They'd go nearly twice as far when it's slow, so there it counts for less (Jon's, 29 Dec
## 2026). The computer drivers steer the wheels themselves.
static func slow_steer(speed_class: String, steer: float, speed: float) -> float:
	if not CarSetup.TWELFTHS.has(car_of(speed_class)):
		return steer
	var car := car_of(speed_class)
	var soft := MINI_CENTRE if car == "mini" else SOFT_CENTRE
	steer *= soft + (1.0 - soft) * absf(steer)
	var slow := lerpf(CRAWL_STEER[car], SLOW_STEER[car], _smooth(1.0, 3.0, absf(speed)))
	return steer * lerpf(slow, FAST_STEER[car], _smooth(4.0, 8.0, absf(speed)))


## Is this class front-wheel drive?
static func is_fwd(speed_class: String) -> bool:
	return SPEED_CLASSES.has(speed_class) and SPEED_CLASSES[speed_class].get("fwd", false)


# (Test mode can change these and some others below for your own car: the
# car's own numbers are in its CarFeel.Feel, which starts out the same.)
const MASS := 1.3 # ready to race, with battery
const INERTIA := 0.012 # yaw (kg m²): battery and motor sit near the middle
const ROLL_INERTIA := 0.0043
const PITCH_INERTIA := 0.0165
const CAR_A := 0.13
const CAR_B := 0.127
const WIDTH := 0.19
const LENGTH := 0.41
const WHEEL_RADIUS := 0.032
const TYRE_WIDTH := 0.026
const MAX_STEER := 21.5 * PI / 180.0
const MAX_STEER_INNER := 25.0 * PI / 180.0
const MAX_STEER_OUTER := 18.0 * PI / 180.0
const LOAD_SENSITIVITY := 0.35
const OPTIMUM_CAMBER := -0.4
const GEOMETRIC_PITCH := 0.4
const DRAG := 0.012
const ROLLING := 0.35
const HIT_RADIUS := 0.095 # the old flat model's hit circles (kept for reference)

const G := 9.81
## How much of a front-wheel drive car's pull comes out of its front grip
## (4WD shares the work, so it uses 0.6).
const FWD_SHARE := 1.2
## Pacejka shape factor: how rounded the lateral force curve is.
const SHAPE := 1.3

## Tyre squash once a wheel hangs at its droop stop (N/m, N s/m).
const TYRE_K := 20000.0
## How a foam tyre's sidewall folds (CarSetup.Derived.tuckAt): all the way by this many times
## the push it starts at, taking this long (s).
const TUCK_RANGE := 1.06
const TUCK_TIME := 0.02
const TUCK_GIVES := 0.6
const TUCK_LETS_GO := 0.12
const TYRE_C := 5.0
## Below this |cos(tilt)| the suspension no longer holds the car up: it's on
## its tyre sidewalls, side or roof. Blended over the next 0.2.
const UPRIGHT_LIMIT := 0.5
## Chassis, shell and sidewalls on the carpet: a stiff, well damped penalty
## spring per contact point, and sliding friction.
const GROUND_K := 8000.0
const GROUND_C := 40.0
const SHELL_FRICTION := 0.4
const TYRE_SIDE_FRICTION := 0.9
const MOST_REAR_BRAKE := 0.7 # of its grip, the most the back of a 4WD touring car brakes with
const SPOOL_SLIP := 110.0 # N for each unit of slip, the front tyres a spool drags round
## What the air presses on a touring car's ends (N at 1 m/s), from airflow tests of our own shell in OpenFOAM with a wing as
## big as EFRA's rules allow, 1 Jan 2027: 16 g on the front and 117 g on the back at 15 m/s, by the square of the speed. (An estimate: a model shell and a wing we drew, not a real one in a tunnel.)
const AERO_FRONT := 0.0007
const AERO_REAR := 0.0051
const LOCK_TIME := 0.06 # s for the F1 car's braked wheels to stop turning
const UNLOCK_TIME := 0.05 # and to roll again
const MOST_RUB := 40.0 # N s/m, a ground contact's sliding friction, for each time heavier than the touring car
const MOST_SPIN := 22.0 # rad/s, how fast the 1:5 car can tumble
const MOST_CLIMB := 4.0 # m/s, and be thrown up
const SLIDE_EPS := 0.05 # m/s: below this, friction fades to stop jitter
## Barriers: low beams and the taller fence (r 0.05), and posts/markers.
const STEP_RADIUS := 0.045 # outdoors: a step up, as high as the ground behind it
const BEAM_HEIGHT := 0.066
const FENCE_HEIGHT := 0.1
## The hall's walls, and outdoor tracks' fences, hoardings and water barriers: too tall to climb.
const TALL_HEIGHT := 3.0
## The barriers are thin PVC guttering and downpipe held down with velcro, and
## the car's bumper and shell flex too. A light knock is nearly all elastic, so
## the car springs off; a harder one (GIVE_SPEED is half way, m/s into the
## barrier) also shoves the barrier a few mm along its velcro and creases the
## shell, which soaks energy up. Plastic slides along plastic easily, tyre
## sidewalls less so.
const LIGHT_BOUNCE := 0.8
const HARD_BOUNCE := 0.45
const GIVE_SPEED := 2.5
const SHELL_SCRAPE := 0.10
## How far in from its side (a share of half its width) the end of a barrier has to catch a 1:12 car to stop it as squarely as it can.
const CLIP := 0.6
const TYRE_SCRAPE := 0.14
## How high up the car a knock pushes, as a share of the contact's height from
## the centre of mass. A light one is taken by the shell and rolls the car away
## from the barrier (well over true, so it shows); in a harder one
## (LIFT_SPEED is half way) the shell folds and the low bumper and chassis
## carry the load, which keeps cars from flipping at every big hit.
const LIGHT_LIFT := 2.6
const HARD_LIFT := 0.0
const LIFT_SPEED := 2.0
## Every car's knocks (Feel.layered) are worked out from what's really there, one thing behind another, so how far they're thrown
## back comes from how fast, how heavy, which way and which part of the car (Jon's, 1 Jan 2027): the 0.7 mm lexan shell slides on its posts (the holes
## are 0.5 to 2 mm oversize), bends until it meets what's behind it, and that squashes while the pipe shifts on its hook and loop.
## Distances in m, stiffness in N/m. The gaps in front, and the bumpers, are each car's (car_feel.gd): measured for
## the GTF over Jon's LMGT3 and the Mad Mini Max over his Mini. The stiffnesses are
## estimates, set so that an LMGT3 comes back about 5 cm from a square hit, and runs along a pipe it meets at a shallow angle (Jon's).
const POST_PLAY := 0.0015
const SHELL_K := 3000.0
const BUMPER_SQUASH := 0.012 # as far as it and the pipe go before they're solid
const ARMS_GAP := 0.020 # the nose's corners: back to the front arms and wheels
const ARMS_K := 40000.0
const SIDE_K := 60000.0
const TYRE_FOAM_K := 30000.0
const PIPE_K := 250000.0 # the pipe, moving a few mm on its hook and loop
const SOLID_K := 400000.0
const MOST_PARTS := 40 # to work a knock out in. If it'd need more, everything's softer.
const MOST_BOUNCE := 2.5 # m/s: a knock never gives a car more than it came with, or this (the springs giving back what they took)
## Lexan against PVC: sticking, and sliding (Jon's figures: lexan 0.2 to 0.45 and 0.2 to 0.4, PVC 0.4 to 0.5 and 0.23). Foam tyres grip more.
const PIPE_STICK := 0.35
const PIPE_SLIDE := 0.22
const TYRE_ON_PIPE := 1.4 # times that
## Tall walls (brick, boards) neither give nor slide like that.
const WALL_BOUNCE := 0.25
const WALL_FRICTION := 0.25
## Corner markers: rubber dishes 30 cm across and 10 mm high, flush with the
## carpet at the rim, a shallow parabola to the middle. Cars drive over them.
const BUMP_RADIUS := 0.15
const BUMP_HEIGHT := 0.010
## The flexible red and white strips: a low hump all along them. It's wider than
## the strip, as a wheel starts to climb before its middle is over the edge.
const STRIP_RADIUS := 0.06
const STRIP_HEIGHT := 0.012
static var FLAT := PackedFloat64Array([0.0, 0.0]) # ground_at off the markers (doubles, unlike Vector2)
## How far any collision sphere reaches from the car's centre (plus margin).
const CAR_REACH := 0.3

## Ground contact points on the body: [x, y, height above the carpet at
## rest] (the chassis plate's corners are added from the setup's ride height).
const BODY_POINTS := [
	[0.205, -0.05, 0.02], [0.205, 0.05, 0.02], # front bumper
	[-0.2, -0.06, 0.03], [-0.2, 0.06, 0.03], # rear bumper
]
const SHELL_POINTS := [
	[0.17, -0.09, 0.05], [0.17, 0.09, 0.05], [-0.17, -0.09, 0.05], [-0.17, 0.09, 0.05], # shoulders
	[0.0, -0.095, 0.06], [0.0, 0.095, 0.06], # sides
	[0.05, -0.06, 0.11], [0.05, 0.06, 0.11], [-0.07, -0.06, 0.11], [-0.07, 0.06, 0.11], # roof
	[-0.19, -0.08, 0.115], [-0.19, 0.08, 0.115], # wing
]


class State:
	var x := 0.0
	var y := 0.0
	var z := 0.0218 # centre of mass above the carpet
	var heading := 0.0 # yaw, unwrapped
	var vx := 0.0
	var vy := 0.0
	var vz := 0.0 # up positive
	## World angular velocity: about Z (down), which is the heading's rate
	## (positive turns right), and about the track's x and y axes.
	var yawRate := 0.0
	var wx := 0.0
	var wy := 0.0
	var qw := 1.0
	var qx := 0.0
	var qy := 0.0
	var qz := 0.0
	var roll := 0.0 # positive leaning right
	var pitch := 0.0 # positive nose up
	var upright := 1.0 # cos of the tilt: 1 on its wheels, -1 on its roof
	var wheels_down := 4
	## Each wheel's travel from its ride height (m, up positive): FL FR RL RR.
	var travel: Array = [0.0, 0.0, 0.0, 0.0]
	var placed := false
	var rest_h := 0.02175 # centre of mass height on its wheels at rest
	var base_z := 0.0 # the ground's height where it was last set on its wheels (outdoor tracks)
	var base_roll := 0.0 # and its slope there
	var base_pitch := 0.0
	var tipped := 0.0 # seconds on its side or roof
	## Collision spheres in the body frame: x, y, z (down), radius.
	var sph := PackedFloat64Array()
	var steer := 0.0
	var turned := 0.0 # how much of its motor's pull is held back for a bend (BENDS_BACK's cars)
	var steer_most := MAX_STEER # as far as the front wheels go at this speed (the outdoor computer drivers read it)
	var forwardSpeed := 0.0
	var wheelSpin := 0.0
	var impact := 0.0
	var slip := 0.0
	var charge := 1.0 # its battery's volts, against its class's usual ones (Battery.share)
	var throttle := 0.0
	var ax := 0.0
	var ay := 0.0
	# Last step's axle forces, for the load the suspension links carry.
	var fyF := 0.0
	var fyR := 0.0
	var fxT := 0.0
	## The F1 car's back wheels under braking: 0 rolling, 1 locked and sliding.
	var lock := 0.0
	## The 1:5 car's front wheels, the same (its lock is its back ones), and how
	## far its back wheels are spinning under power, 0 to 1.
	var lockF := 0.0
	var spin := 0.0
	## A 1:12 car's outside front tyre: 0 standing up, 1 with its sidewall folded under. (And a 1:5's semi slicks, gripping so hard they trip it up.)
	var tuck := 0.0
	## A 1:5 car's tyres: how warm they are (0 cold, 1 up to heat), and how dirty from the grass (0 to 1).
	var warm := 0.0
	var dirty := 0.0
	## A 1:5 4WD's clutch: how long it's been dragging the engine down (s), and the share of its revs that leaves.
	var dragged := 0.0
	var bog := 1.0
	## How far any of it is from its middle (Derived.reach).
	var reach := CAR_REACH
	## Its weight, inertia and so on (Test mode changes your own car's).
	var feel: CarFeel.Feel = CarFeel.STANDARD

	func _init(px := 0.0, py := 0.0, h := 0.0) -> void:
		x = px
		y = py
		heading = h


class AxleGrip:
	var peak := 0.0
	var stiffness := 0.0
	var outer := 0.0
	var inner := 0.0
	var own := 1.0 # what its tyres' grip is multiplied by (camber, and its set-up)
	var mu := 0.0


## Forces and torques (world frame, about the centre of mass) for one step.
class Acc:
	var fx := 0.0
	var fy := 0.0
	var fz := 0.0
	var tx := 0.0
	var ty := 0.0
	var tz := 0.0


static func create_state(x: float, y: float, heading: float) -> State:
	var c := State.new(x, y, heading)
	set_orientation(c, heading, 0.0, 0.0)
	c.sph = _spheres(null, 0.0, 0.1285, 0.1285, 0.162, 0.162, 0.02175, 0.00525, 0.005, 0.0055)
	return c


## Finds the ground under the car, for place(): its height, and its slope from
## where the wheels stand (pitch is nose up, roll right side down).
static func find_ground(car: State, terrain, s: CarSetup.Derived = null) -> void:
	var long := s.L / 2.0 if s != null and s.petrol else CAR_A
	var wide := s.tr if s != null and s.petrol else WIDTH
	var fx := cos(car.heading) * long
	var fy := sin(car.heading) * long
	var sx := -sin(car.heading) * wide / 2.0
	var sy := cos(car.heading) * wide / 2.0
	var front: float = (terrain.height_at(car.x + fx + sx, car.y + fy + sy) + terrain.height_at(car.x + fx - sx, car.y + fy - sy)) / 2.0
	var back: float = (terrain.height_at(car.x - fx + sx, car.y - fy + sy) + terrain.height_at(car.x - fx - sx, car.y - fy - sy)) / 2.0
	var side: float = (terrain.height_at(car.x + fx + sx, car.y + fy + sy) + terrain.height_at(car.x - fx + sx, car.y - fy + sy)) / 2.0
	car.base_z = (front + back) / 2.0
	car.base_pitch = atan((front - back) / (2.0 * long))
	car.base_roll = -atan((side - car.base_z) / (wide / 2.0))


## Puts the car on its wheels at its ride height (the first step does this).
static func place(car: State, s: CarSetup.Derived) -> void:
	car.z = s.h + car.base_z
	fit_size(car, s)
	car.vz = 0.0
	car.wx = 0.0
	car.wy = 0.0
	set_orientation(car, car.heading, car.base_roll, car.base_pitch)
	car.placed = true


## Its height, its collision spheres and how far they reach.
static func fit_size(car: State, s: CarSetup.Derived) -> void:
	car.rest_h = s.h
	car.reach = s.reach
	car.sph = _spheres(s, s.shift + s.ahead, s.a, s.b, s.tf, s.tr, s.h, (s.rideF + s.rideR) / 2.0, s.rideF, s.rideR)


## Someone else's 1:5 or 1:12 car, as big and heavy as it is (the others are near enough the touring car).
static func fit_remote(car: State, id: String) -> void:
	if not id in CarSetup.BIG and not CarSetup.TWELFTHS.has(id):
		return
	var part := CarSetup.baseline_part(id) # (worked out once)
	fit_size(car, part)
	car.feel = part.feel


## Sets the orientation from heading, roll and pitch (as a remote car's
## packet gives them).
static func set_orientation(car: State, heading: float, roll: float, pitch: float) -> void:
	var cy := cos(heading / 2.0)
	var sy := sin(heading / 2.0)
	var cp := cos(pitch / 2.0)
	var sp := sin(pitch / 2.0)
	var cr := cos(roll / 2.0)
	var sr := sin(roll / 2.0)
	car.qw = cr * cp * cy + sr * sp * sy
	car.qx = sr * cp * cy - cr * sp * sy
	car.qy = cr * sp * cy + sr * cp * sy
	car.qz = cr * cp * sy - sr * sp * cy
	car.heading = heading
	car.roll = roll
	car.pitch = pitch
	car.upright = cos(roll) * cos(pitch)


## Back on its wheels where it is, stopped (the marshal for a car on its
## side or roof). The next step sets it down at its ride height.
static func right_car(car: State) -> void:
	car.vx = 0.0
	car.vy = 0.0
	car.vz = 0.0
	car.yawRate = 0.0
	car.wx = 0.0
	car.wy = 0.0
	car.tipped = 0.0
	car.placed = false
	set_orientation(car, car.heading, 0.0, 0.0)


## Seconds a car can lie on its side or roof before a marshal rights it.
const TIPPED_SECONDS := 3.0


## Counts time on its side or roof; rights the car after TIPPED_SECONDS.
## True when it did.
static func update_tipped(car: State, dt: float) -> bool:
	if car.upright < UPRIGHT_LIMIT:
		car.tipped += dt
	else:
		car.tipped = 0.0
	if car.tipped < TIPPED_SECONDS:
		return false
	right_car(car)
	return true


## For drawing: the car model's orientation in Godot's frame (x along track
## x, y up, z along track y; the model's +x forward, +z right).
static func view_quat(car: State) -> Quaternion:
	return Quaternion(car.qx, -car.qz, car.qy, car.qw).normalized()


## For drawing: where the model's origin (the carpet under the centre of mass
## when at rest) is, in Godot's frame.
static func view_origin(car: State) -> Vector3:
	var R := _rot(car)
	var h := car.rest_h
	return Vector3(car.x + R[2] * h, car.z - R[8] * h, car.y + R[5] * h)


## s: the car (null: a standard touring car, until it is placed).
static func _spheres(s: CarSetup.Derived, at: float, a: float, b: float, tf: float, tr: float, h: float, ride: float, ride_f: float, ride_r: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var long := s.long if s != null else 1.0
	var wide := s.wide if s != null else 1.0
	var wheel := s.wheel if s != null else WHEEL_RADIUS
	var back := s.wheel_back if s != null else WHEEL_RADIUS
	var tyre := s.tyre if s != null else TYRE_WIDTH
	var tyre_back := s.tyre_back if s != null and s.tyre_back > 0.0 else tyre
	if s != null and s.petrol:
		# (the 1:5 car's: two rows of five, and two across the nose)
		for row: Array in [[0.375, 0.13], [0.19, 0.145], [0.0, 0.145], [-0.19, 0.145], [-0.375, 0.14]]:
			for side: float in [-1.0, 1.0]:
				out.append_array([float(row[0]) + at, float(row[1]) * side, h - 0.06, 0.055])
		out.append_array([0.4 + at, -0.055, h - 0.06, 0.055, 0.4 + at, 0.055, h - 0.06, 0.055])
	else:
		# The shell: two rows of three along the car, and the front bumper.
		for sx: float in [0.15, 0.0, -0.15]:
			for sy: float in [-0.045, 0.045]:
				out.append_array([sx * long + at, sy * wide, h - 0.055, 0.045])
		out.append_array([0.17 * long + at, 0.0, h - 0.025, 0.035])
	# The wheels, touching the outside of each tyre.
	var hub_f := h - ride - wheel + ride_f
	var hub_r := h - ride - back + ride_r
	var yf := tf / 2.0 + tyre / 2.0 - wheel
	var yr := tr / 2.0 + tyre_back / 2.0 - back
	out.append_array([a, -yf, hub_f, wheel, a, yf, hub_f, wheel])
	out.append_array([-b, -yr, hub_r, back, -b, yr, hub_r, back])
	return out


static func _sign(v: float) -> float:
	# Math.sign semantics (0 stays 0).
	return 1.0 if v > 0.0 else (-1.0 if v < 0.0 else 0.0)


static func _smooth(a: float, b: float, v: float) -> float:
	var t := clampf((v - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _mu_at(mu0: float, fz: float, nominal: float, feel: CarFeel.Feel) -> float:
	return mu0 * maxf(0.55, 1.0 - feel.load_sensitivity * (fz / nominal - 1.0))


## Grip of one axle with a given total load and lateral load transfer.
static func axle_grip(load: float, transfer: float, mu0: float, corner_per_wheel: float, camber_factor: float, feel: CarFeel.Feel) -> AxleGrip:
	var nominal := ((feel.tyres_for if feel.tyres_for > 0.0 else feel.mass) * G) / 4.0 # (loaded past it a tyre grips less for its load)
	var outer := load / 2.0 + absf(transfer)
	var inner := load / 2.0 - absf(transfer)
	if inner < 0.0:
		# Inside wheel in the air: all the load is on the outside tyre.
		outer = maxf(0.0, load)
		inner = 0.0
	var g := AxleGrip.new()
	g.peak = (_mu_at(mu0, outer, nominal, feel) * outer + _mu_at(mu0, inner, nominal, feel) * inner) * camber_factor
	g.stiffness = corner_per_wheel * (pow(maxf(0.0, outer) / nominal, 0.8) + pow(maxf(0.0, inner) / nominal, 0.8))
	g.outer = outer
	g.inner = inner
	g.mu = _mu_at(mu0, outer, nominal, feel)
	g.own = camber_factor
	return g


## A formula car's solid back axle: what each of its wheels carries (N, along the
## body). It heaves on the centre spring, and rolls against the side springs
## (the Classic's plate, and its rubbing discs).
static func _pan_axle(s: CarSetup.Derived, comp: Array, rate: Array, m: float) -> Array:
	var c := (float(comp[2]) + float(comp[3])) / 2.0
	var c_rate := (float(rate[2]) + float(rate[3])) / 2.0
	if c <= -0.01:
		return [0.0, 0.0]
	var pre := maxf(0.0, m * G * s.a / s.L - 2.0 * s.kWheelR * s.droopR)
	var f := pre + 2.0 * (s.kWheelR * c + s.cWheelR * c_rate if c > 0.0 else TYRE_K * c + TYRE_C * c_rate)
	if f <= 0.0:
		return [0.0, 0.0]
	var roll := (float(comp[2]) - float(comp[3])) / s.tr
	var rolling := (float(rate[2]) - float(rate[3])) / s.tr
	var turn := s.kSide * s.sideArm * (maxf(0.0, s.sideGap + s.sideArm * roll) - maxf(0.0, s.sideGap - s.sideArm * roll)) \
			+ s.cSide * (float(rate[2]) - float(rate[3])) / s.tr + s.rub * rolling / sqrt(rolling * rolling + 0.09)
	# (no more than lifts the inside wheel)
	var more := clampf(turn / s.tr, -f / 2.0, f / 2.0)
	return [f / 2.0 + more, f / 2.0 - more]


## Lateral force (N) for a slip angle, with a rounded peak and a gentle fall-off past it.
static func lateral_force(alpha: float, peak: float, stiffness: float, shape: float) -> float:
	if peak <= 1e-6:
		return 0.0
	var B := stiffness / (shape * peak)
	return -peak * sin(shape * atan(B * alpha))


## Grip factor for the loaded tyre's effective camber (deg).
static func camber_grip(effective_camber: float) -> float:
	var d := effective_camber - OPTIMUM_CAMBER
	return maxf(0.85, 1.0 - 0.01 * d * d)


static func _phase_grip(grip: CarSetup.PhaseGrip, on_power: float, off_power: float, extra: float) -> float:
	return maxf(0.6, grip.mid * (1.0 + on_power * grip.on + off_power * grip.off + extra))


static func _traction(grip: AxleGrip, lock: float) -> float:
	var inner_cap := grip.mu * grip.inner
	var outer_cap := grip.mu * grip.outer
	return 2.0 * inner_cap + lock * (outer_cap - inner_cap)


static func _remaining(peak: float, long_force: float, share: float) -> float:
	return sqrt(maxf(0.0, peak * peak - long_force * share * long_force * share))


## One end's wheels under the 1:5 car's discs: 0 rolling, 1 locked (see step_car's for
## the formula cars, which is the same).
static func _locking(lock: float, force: float, most: float, side: float, u: float, dt: float) -> float:
	var hold := sqrt(maxf(most * most - 0.49 * side * side, 0.1225 * most * most))
	if absf(u) > 0.3 and force > hold * (0.8 if lock > 0.5 else 1.0):
		return minf(1.0, lock + dt / LOCK_TIME)
	return maxf(0.0, lock - dt / UNLOCK_TIME)


# --- Rigid-body helpers -----------------------------------------------------------------

## The rotation matrix (body → world), row-major.
static func _rot(c: State) -> PackedFloat64Array:
	var w := c.qw
	var x := c.qx
	var y := c.qy
	var z := c.qz
	return PackedFloat64Array([
		1.0 - 2.0 * (y * y + z * z), 2.0 * (x * y - w * z), 2.0 * (x * z + w * y),
		2.0 * (x * y + w * z), 1.0 - 2.0 * (x * x + z * z), 2.0 * (y * z - w * x),
		2.0 * (x * z - w * y), 2.0 * (y * z + w * x), 1.0 - 2.0 * (x * x + y * y),
	])


## Inverse inertia (world frame) times a world vector.
static func _inv_inertia(feel: CarFeel.Feel, R: PackedFloat64Array, x: float, y: float, z: float) -> Array:
	var bx := (R[0] * x + R[3] * y + R[6] * z) / feel.roll_inertia
	var by := (R[1] * x + R[4] * y + R[7] * z) / feel.pitch_inertia
	var bz := (R[2] * x + R[5] * y + R[8] * z) / feel.inertia
	return [R[0] * bx + R[1] * by + R[2] * bz, R[3] * bx + R[4] * by + R[5] * bz, R[6] * bx + R[7] * by + R[8] * bz]


## 1/m plus the rotational part for an impulse along n at arm (a): how much
## the contact point's velocity along n changes per unit impulse.
static func _inv_mass_along(feel: CarFeel.Feel, R: PackedFloat64Array, ax: float, ay: float, az: float, nx: float, ny: float, nz: float) -> float:
	var cx := ay * nz - az * ny
	var cy := az * nx - ax * nz
	var cz := ax * ny - ay * nx
	var i := _inv_inertia(feel, R, cx, cy, cz)
	var wx: float = i[0]
	var wy: float = i[1]
	var wz: float = i[2]
	return 1.0 / feel.mass + (cx * wx + cy * wy + cz * wz)


## Applies impulse J (world, Z down) at arm a.
static func _apply_impulse(car: State, R: PackedFloat64Array, ax: float, ay: float, az: float, jx: float, jy: float, jz: float) -> void:
	car.vx += jx / car.feel.mass
	car.vy += jy / car.feel.mass
	car.vz -= jz / car.feel.mass
	var i := _inv_inertia(car.feel, R, ay * jz - az * jy, az * jx - ax * jz, ax * jy - ay * jx)
	car.wx += i[0]
	car.wy += i[1]
	car.yawRate += i[2]


static func _push(acc: Acc, ax: float, ay: float, az: float, fx: float, fy: float, fz: float) -> void:
	acc.fx += fx
	acc.fy += fy
	acc.fz += fz
	acc.tx += ay * fz - az * fy
	acc.ty += az * fx - ax * fz
	acc.tz += ax * fy - ay * fx


## Height of the carpet surface (m, up) at x, y with the corner markers and
## flexible strips (from _near_bumps), and how fast it rises under something
## moving at vx, vy: [h, dh/dt]. Where two overlap, the higher one counts.
static func ground_at(bumps: PackedFloat64Array, x: float, y: float, vx: float, vy: float) -> PackedFloat64Array:
	var top := 0.0
	var rise := 0.0
	for k in range(0, bumps.size(), 6):
		var dx := x - bumps[k]
		var dy := y - bumps[k + 1]
		var ex := bumps[k + 2]
		var ey := bumps[k + 3]
		if ex != 0.0 or ey != 0.0: # a strip: from the nearest place along it
			var t := clampf((dx * ex + dy * ey) / (ex * ex + ey * ey), 0.0, 1.0)
			dx -= ex * t
			dy -= ey * t
		var r2 := bumps[k + 4]
		var d2 := dx * dx + dy * dy
		if d2 < r2:
			var high := bumps[k + 5]
			var h := high * (1.0 - d2 / r2)
			if h > top:
				top = h
				rise = -2.0 * high / r2 * (dx * vx + dy * vy) # dh/dr / r
	if top == 0.0:
		return FLAT
	return PackedFloat64Array([top, rise])


## The corner markers and flexible strips near the car this step (empty when
## none are close): six numbers each, x, y, how far it runs from there (x, y),
## its half width squared and its height.
static func _near_bumps(car: State, colliders) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	if colliders == null:
		return out
	var bumps: PackedFloat64Array = colliders.bumps
	var reach := BUMP_RADIUS + car.reach + 0.05
	for k in range(0, bumps.size(), 2):
		if absf(bumps[k] - car.x) < reach and absf(bumps[k + 1] - car.y) < reach:
			out.append_array([bumps[k], bumps[k + 1], 0.0, 0.0, BUMP_RADIUS * BUMP_RADIUS, BUMP_HEIGHT])
	for k: int in colliders.near_strips(car.x, car.y):
		var s: PackedFloat64Array = colliders.strips
		out.append_array([s[k], s[k + 1], s[k + 2] - s[k], s[k + 3] - s[k + 1], STRIP_RADIUS * STRIP_RADIUS, STRIP_HEIGHT])
	return out


## A body point (body frame) against the carpet: returns the load it takes.
static func _ground_point(car: State, R: PackedFloat64Array, acc: Acc, bx: float, by: float, bz: float, scale: float, mu: float,
		bumps := PackedFloat64Array(), terrain = null) -> float:
	var ax := R[0] * bx + R[1] * by + R[2] * bz
	var ay := R[3] * bx + R[4] * by + R[5] * bz
	var az := R[6] * bx + R[7] * by + R[8] * bz
	var pvx := car.vx + car.wy * az - car.yawRate * ay
	var pvy := car.vy + car.yawRate * ax - car.wx * az
	var ground: PackedFloat64Array = FLAT
	if terrain != null:
		ground = terrain.ground(car.x + ax, car.y + ay, pvx, pvy)
	elif not bumps.is_empty():
		ground = ground_at(bumps, car.x + ax, car.y + ay, pvx, pvy)
	var pen := az - car.z + ground[0] # how far below the carpet
	if pen <= 0.0:
		return 0.0
	var pvz := -car.vz + car.wx * ay - car.wy * ax + ground[1]
	var n := maxf(0.0, (GROUND_K * pen + GROUND_C * pvz) * scale)
	if n <= 0.0:
		return 0.0
	var f := mu * n / maxf(sqrt(pvx * pvx + pvy * pvy), SLIDE_EPS)
	if scale > 1.0: # (a big car lands so hard that this could throw it back the other way)
		f = minf(f, scale * MOST_RUB)
	if terrain != null:
		# A slope pushes back across as well as up (the ground's normal).
		_push(acc, ax, ay, az, -pvx * f - n * ground[2], -pvy * f - n * ground[3], -n)
	else:
		_push(acc, ax, ay, az, -pvx * f, -pvy * f, -n)
	return n


static func _update_angles(car: State, R: PackedFloat64Array) -> void:
	var h := atan2(R[3], R[0])
	var d := h - car.heading
	car.heading += d - TAU * floor(d / TAU + 0.5)
	car.roll = atan2(R[7], R[8])
	car.pitch = asin(clampf(-R[6], -1.0, 1.0))
	car.upright = R[8]


## Thick grass with only one side's wheels in it (St Anne's Park): each caught
## wheel is held back by this share of the load on it, which swings the car
## round towards the grass, and the front ones are tugged that way by this share
## of the steering a tyre can use, as the servo saver gives. So it draws a car
## in, and the driver has to hold it off.
const GRASS_SNAG := 0.18
## Grass holds a 1:5 car's big wheels this much as hard at a crawl, and fully from this speed (m/s): it slows them, but they can
## drive off it (Joe, 1 Jan 2027: the 2WD couldn't move at all). Estimates.
const GRASS_CRAWL := 0.28
const GRASS_FULL := 8.0
const GRASS_TUG := 0.115


## One physics step. `colliders` is a TrackColliders (broad-phase grid over
## the track's segments and circles).
static func step_car(car: State, throttle_in_raw: float, brake_raw: float, steer_in: float,
		speed_class: String, dt: float, colliders, s: CarSetup.Derived) -> void:
	# Outdoor tracks: the ground's height and slope, and grass or asphalt.
	var terrain = colliders.terrain if colliders != null else null
	var cls: Dictionary = SPEED_CLASSES[speed_class]
	var fwd: bool = cls.get("fwd", false)
	var rwd: bool = cls.get("rwd", false)
	s = s.of(cls.get("feel", cls.get("car", "tc")))
	var touring := not fwd and not rwd and not s.petrol # the electric four-wheel drive ones
	var feel := s.feel
	car.feel = feel
	if not car.placed:
		if terrain != null:
			find_ground(car, terrain, s)
		place(car, s)
	var mu := s.mu
	var mu_r := s.mu
	var grass_drag := 0.0
	var front_bias := 1.0
	var spin_f := 0.75
	var spin_r := 0.75
	if terrain != null:
		# Grip under each axle, so two wheels on the grass or a kerb count.
		var hx := cos(car.heading)
		var hy := sin(car.heading)
		var fax := car.x + hx * s.a
		var fay := car.y + hy * s.a
		var rax := car.x - hx * s.b
		var ray := car.y - hy * s.b
		mu = s.mu * terrain.grip_at(fax, fay)
		mu_r = s.mu * terrain.grip_at(rax, ray)
		front_bias = terrain.front_grip_at(car.x, car.y)
		grass_drag = (terrain.drag_at(fax, fay) + terrain.drag_at(rax, ray)) / 2.0 * s.feel.grass_drag
		spin_f = terrain.spin_grip_at(fax, fay)
		spin_r = terrain.spin_grip_at(rax, ray)
	if s.petrol:
		# Its tyres: cold to start with, warmed by working, and dirty after the grass.
		var going := absf(car.forwardSpeed)
		var on_grass := grass_drag > 0.0
		grass_drag *= lerpf(GRASS_CRAWL, 1.0, minf(1.0, going / GRASS_FULL))
		car.warm += (1.0 - car.warm) * minf(1.5, sqrt(car.ax * car.ax + car.ay * car.ay) / 10.0) * dt / s.heats if going > 1.0 else 0.0
		if going > 0.5:
			car.dirty = minf(1.0, car.dirty + dt / 0.3) if on_grass else maxf(0.0, car.dirty - going * dt / s.cleans)
		var tyres := 1.0 - s.cold * (1.0 - car.warm) - s.dirt * car.dirty
		mu *= tyres
		mu_r *= tyres
	spin_f *= feel.spin
	spin_r *= feel.spin
	var m := feel.mass
	var R := _rot(car)
	var dZ := R[8]
	var fx := cos(car.heading)
	var fy := sin(car.heading)
	# Right-hand vector in track coordinates.
	var rx := -fy
	var ry := fx
	var acc := Acc.new()

	var u := car.vx * fx + car.vy * fy # forward speed

	# Inputs ----------------------------------------------------------------
	var throttle_in := clampf(throttle_in_raw, 0.0, 1.0)
	var brake := clampf(brake_raw, 0.0, 1.0)
	# ESC punch: throttle can only rise so fast; it drops instantly.
	car.throttle = throttle_in if throttle_in < car.throttle else minf(throttle_in, car.throttle + s.punchRate * dt)
	var throttle := car.throttle

	# Suspension --------------------------------------------------------------
	# Each wheel slides along the body's z axis from its droop stop. The
	# spring is preloaded so that at rest it sits `droop` up from the stop
	# carrying its share of the weight; past the stop only the tyre squashes.
	var L := s.L
	var blend := _smooth(UPRIGHT_LIMIT, UPRIGHT_LIMIT + 0.2, dZ)
	var ride := (s.rideF + s.rideR) / 2.0
	var comp: Array = [0.0, 0.0, 0.0, 0.0]
	var rate: Array = [0.0, 0.0, 0.0, 0.0]
	var arm: Array = [] # each hub's arm from the centre of mass, world frame
	var slope: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] # dh/dx, dh/dy under each wheel
	var bumps := _near_bumps(car, colliders)
	for i in 4:
		var is_front := i < 2
		var bx := s.a if is_front else -s.b
		var t := s.tf if is_front else s.tr
		var by := -t / 2.0 if i % 2 == 0 else t / 2.0
		var radius := s.wheel_back if s.backSized and not is_front else s.wheel
		var bz := s.h - ride - radius + (s.rideF if is_front else s.rideR) + (s.droopF if is_front else s.droopR)
		var ax := R[0] * bx + R[1] * by + R[2] * bz
		var ay := R[3] * bx + R[4] * by + R[5] * bz
		var az := R[6] * bx + R[7] * by + R[8] * bz
		arm.append_array([ax, ay, az])
		if dZ > UPRIGHT_LIMIT:
			# A corner marker under the tyre lifts it (and pushes the wheel up
			# as the car runs onto it).
			var ground: PackedFloat64Array = FLAT
			if terrain != null:
				ground = terrain.ground(car.x + ax, car.y + ay, car.vx - car.yawRate * ay, car.vy + car.yawRate * ax)
				slope[i * 2] = ground[2]
				slope[i * 2 + 1] = ground[3]
			elif not bumps.is_empty():
				ground = ground_at(bumps, car.x + ax, car.y + ay, car.vx - car.yawRate * ay, car.vy + car.yawRate * ax)
			comp[i] = (radius + az - car.z + ground[0]) / dZ
			rate[i] = (-car.vz + car.wx * ay - car.wy * ax + ground[1]) / dZ
		else:
			comp[i] = -1.0
	var axle: Array = _pan_axle(s, comp, rate, m) if s.pan else []
	var loads: Array = [0.0, 0.0, 0.0, 0.0]
	var down := 0
	for i in 4:
		var is_front := i < 2
		var droop := s.droopF if is_front else s.droopR
		var c: float = comp[i]
		var f := 0.0
		if s.pan and not is_front:
			f = axle[i - 2]
		elif c > -0.01:
			var k := s.kWheelF if is_front else s.kWheelR
			var pre := maxf(0.0, m * G * (s.b if is_front else s.a) / L / 2.0 - k * droop)
			if c > 0.0:
				var t := s.tf if is_front else s.tr
				var other: float = comp[i + 1] if i % 2 == 0 else comp[i - 1]
				var bar := (s.kBarF if is_front else s.kBarR) / (t * t) * (c - maxf(0.0, other))
				f = pre + k * c + (s.cWheelF if is_front else s.cWheelR) * float(rate[i]) + bar
			else:
				f = pre + s.heavy * TYRE_K * c + s.heavy * TYRE_C * float(rate[i])
		var n := maxf(0.0, f) * blend * dZ
		loads[i] = n
		# (one end of a solid axle can hang below where a wheel by itself would stop)
		car.travel[i] = clampf(c, -0.004 if not is_front and s.pan and float(axle[0]) > 0.0 else 0.0, droop + ride) - droop
		if n > 0.0:
			down += 1
			# On a slope the ground pushes back across as well as up.
			_push(acc, arm[i * 3], arm[i * 3 + 1], arm[i * 3 + 2], -n * float(slope[i * 2]), -n * float(slope[i * 2 + 1]), -n)
	car.wheels_down = down

	# Loads the links carry straight to the tyres (from last step's forces):
	# lateral force acts at the roll centres, drive and braking at a height
	# set by the anti geometry, so only the rest goes through the springs.
	var anti := s.antiDiveFactor if car.fxT < 0.0 or s.pan else 1.0
	var hp := s.h * (1.0 - feel.pitch_share * anti)
	var load_front: float = loads[0] + loads[1]
	var load_rear: float = loads[2] + loads[3]
	var long_shift := car.fxT * hp / L
	if load_front > 0.0 and load_rear > 0.0:
		var shift := clampf(long_shift, -load_rear, load_front)
		load_front -= shift
		load_rear += shift
	var lat_transfer_f: float = (float(loads[0]) - float(loads[1])) / 2.0 + car.fyF * s.hrf / s.tf
	var lat_transfer_r: float = (float(loads[2]) - float(loads[3])) / 2.0 + car.fyR * s.hrr / s.tr
	if s.offside != 0.0: # (weights on one side: that side's tyres carry more)
		lat_transfer_f -= load_front * s.offside / s.tf
		lat_transfer_r -= load_rear * s.offside / s.tr
	var ground := minf(1.0, (load_front + load_rear) / (m * G))

	# Steering ----------------------------------------------------------------
	# A speed-sensitive limit (like a transmitter's dual rate) keeps full lock
	# near the front tyres' peak slip, plus a servo-like slew rate.
	var front_now := axle_grip(load_front, lat_transfer_f, mu, s.cornerF, front_bias, feel)
	var peak_slip := (tan(PI / (2.0 * feel.shape)) * feel.shape * front_now.peak) / maxf(1.0, front_now.stiffness)
	var max_steer := feel.max_steer * s.steerLock * s.steerRate
	var steer_limit := minf(max_steer, (peak_slip * feel.steer_fast + (L * mu * G) / maxf(1.0, u * u)) * s.steerLock)
	if front_now.peak <= 1e-6:
		steer_limit = max_steer
	var target_steer := clampf(steer_in, -1.0, 1.0) * steer_limit * float(cls.steer)
	car.steer_most = steer_limit * float(cls.steer)
	var servo_rate := feel.servo_rate # 10.5 rad/s: a 0.10 s/60° servo
	car.steer += clampf(target_steer - car.steer, -servo_rate * dt, servo_rate * dt)
	var delta := car.steer
	var caught: Array = [] # how much more each wheel's in thick grass than the one across from it
	if terrain != null and terrain.thick and blend > 0.0 and feel.grass_pull > 0.0:
		var deep: Array = [0.0, 0.0, 0.0, 0.0]
		for i in 4:
			if float(loads[i]) > 0.0:
				deep[i] = terrain.thick_at(car.x + float(arm[i * 3]), car.y + float(arm[i * 3 + 1]))
		if float(deep[0]) != float(deep[1]) or float(deep[2]) != float(deep[3]):
			for i in 4:
				caught.append(maxf(0.0, float(deep[i]) - float(deep[i + 1 if i % 2 == 0 else i - 1])) * feel.grass_pull)
			delta += (float(caught[1]) - float(caught[0])) * GRASS_TUG * minf(steer_limit, peak_slip * feel.steer_fast) * _sign(u) * minf(1.0, absf(u))

	# Handling phase from the car's longitudinal acceleration.
	var on_power := clampf(car.ax / 3.0, 0.0, 1.0)
	var off_power := clampf(-car.ax / 3.0, 0.0, 1.0)

	# Camber: body roll tips the loaded tyre towards positive camber; caster
	# leans the steered front wheels into the corner.
	var roll_deg := absf(car.roll) * (180.0 / PI)
	var caster_gain := s.caster * absf(sin(delta)) * 0.5
	var camber_f := camber_grip(s.camberF + roll_deg * s.rollCamberF - caster_gain)
	var camber_r := camber_grip(s.camberR + roll_deg * s.rollCamberR)

	var front := axle_grip(load_front, lat_transfer_f, mu, s.cornerF, front_bias * camber_f * _phase_grip(s.gripF, on_power, off_power, 0.0) * float(cls.front), feel)
	var rear := axle_grip(load_rear, lat_transfer_r, mu_r, s.cornerR, camber_r * _phase_grip(s.gripR, on_power, off_power, brake * s.rearBrakeGrip), feel)

	# Longitudinal forces -------------------------------------------------------
	var max_speed: float = float(cls.maxSpeed) * s.maxSpeedFactor * car.charge
	var drive_front := 0.0
	var drive_rear := 0.0
	# (a one-way front diff lets go off the power)
	var front_lock := s.frontLock * minf(1.0, throttle * 10.0) if s.oneWay else s.frontLock
	var front_spin := 1.0
	var rear_spin := 1.0
	if throttle > 0.0:
		var headroom := maxf(0.0, 1.0 - maxf(0.0, u) / max_speed)
		if s.petrol:
			# Below the revs it takes up at, the clutch slips, and the engine stays there.
			var turning := maxf(0.0, u) / max_speed * TOP_REVS
			if s.bogs > 0.0:
				# A simple two-shoe clutch grabs and drags the engine below where it pulls; it picks up again with the car.
				car.dragged = car.dragged + dt if throttle > 0.15 and turning < s.engage else car.dragged * maxf(0.0, 1.0 - dt / 0.15)
				car.bog = 1.0 - s.bogs * throttle * (1.0 - minf(1.0, turning / s.engage)) * (1.0 - exp(-car.dragged / 0.1)) * exp(-car.dragged / 0.9)
			headroom = torque_at(turning) if turning > s.engage else torque_at(s.engage * car.bog) * s.grab
		elif cls.has("most_revs"):
			headroom *= under_limit(cls, maxf(0.0, u) / max_speed * car.charge) # (its revs, whatever the volts)
		var pull: float = throttle * float(cls.drive) * s.driveFactor * car.charge * m * headroom
		if BENDS.has(speed_class):
			# Turning: its wheels are turned, or it's leaning on its tyres.
			var bends: Array = BENDS[speed_class]
			var held: float = throttle * float(bends[0]) * s.driveFactor * car.charge * m * maxf(BENDS_LEAST, 1.0 - maxf(0.0, u) / (float(bends[1]) * s.maxSpeedFactor * car.charge))
			if touring:
				held = maxf(0.0, held - throttle * maxf(0.0, BENDS_AIR - feel.drag) * u * absf(u))
			var counts: Array = BENDS_FROM_OWN.get(speed_class, BENDS_FROM)
			# (In all but the formula cars, as the driver lets the steering go the power's back with it, not once the car's finished turning: Jon's, 1 Jan 2027.)
			var wheels := absf(car.steer) / maxf(1e-6, steer_limit)
			var held_at := wheels
			var lets_go := CarSetup.TWELFTHS.has(car_of(speed_class)) or BENDS_BACK.has(speed_class)
			if lets_go:
				held_at = minf(wheels, absf(steer_in)) if steer_in * car.steer >= 0.0 else 0.0
			var turning := maxf(_smooth(counts[0], counts[1], held_at),
				_smooth(counts[2], counts[3], absf(car.fyF + car.fyR) / maxf(1.0, front.peak + rear.peak)) * (_smooth(0.02, 0.2, held_at) if lets_go else 1.0))
			if BENDS_BACK.has(speed_class):
				car.turned = move_toward(car.turned, turning, dt / (BENDS_IN if turning > car.turned else float(BENDS_BACK[speed_class])))
				turning = car.turned
			pull = lerpf(pull, minf(pull, held), turning)
		var ahead := 1.0 if fwd else feel.drive_front
		if touring:
			# The belts turn all four wheels at one speed, so each end pulls by the weight that's on it: less at the
			# front as the weight moves back, which leaves its tyres more to steer with (Joe's corner exits, 1 Jan 2027).
			ahead = clampf(load_front / maxf(1e-9, load_front + load_rear) + feel.drive_front - 0.5, 0.0, 1.0)
		var demand := pull * ahead
		var demand_r := 0.0 if fwd else pull * (1.0 - ahead)
		# A diff sends drive to the wheel with least grip; locking lets the
		# loaded outside wheel use more of it.
		var cap_f := _traction(front, front_lock)
		var cap_r := _traction(rear, s.rearLock * (0.35 + 0.65 * throttle) if s.petrol else s.rearLock)
		if touring:
			# What one end can't hold goes to the other, and they only spin together.
			# (Each end's own share of grip counts for its pull as it does for its cornering.)
			cap_f *= front.own
			cap_r = maxf(0.0, cap_r * rear.own)
			var holds := maxf(1e-6, cap_f + cap_r)
			demand = pull * cap_f / holds if pull > holds else clampf(demand, pull - cap_r, cap_f)
			# (not a hair over what it holds by rounding, or it would count as spinning)
			demand_r = pull - demand if pull > holds else minf(pull - demand, cap_r)
		if s.belt:
			# Its belt turns both ends at one speed, so whatever one can't hold goes to the other,
			# and they only spin together.
			cap_r = maxf(0.0, _traction(rear, s.rearLock))
			var holds := maxf(1e-6, cap_f + cap_r)
			if pull > holds:
				demand = pull * cap_f / holds
			else:
				demand = clampf(pull * load_front / maxf(1e-9, load_front + load_rear), pull - cap_r, cap_f)
			# (not a hair over what it holds by rounding, as above)
			demand_r = pull - demand if pull > holds else minf(pull - demand, cap_r)
		drive_front = minf(demand, cap_f)
		drive_rear = minf(demand_r, maxf(0.0, cap_r))
		# Wheelspin uses up lateral grip.
		if demand > cap_f:
			front_spin = spin_f
		if not fwd and demand_r > cap_r:
			rear_spin = spin_r
	elif s.bogs > 0.0:
		car.dragged *= maxf(0.0, 1.0 - dt / 0.15)
		car.bog = 1.0
	if s.petrol:
		car.spin += (clampf(1.0 - (rear.peak + (front.peak if s.belt else 0.0)) / maxf(1.0, throttle * float(cls.drive) * s.driveFactor * m), 0.0, 1.0) * (1.0 if rear_spin < 1.0 else 0.0) - car.spin) * minf(1.0, dt / 0.05)
	var brake_force := 0.0
	var disc_f := 0.0
	var disc_r := 0.0
	if s.petrol:
		if absf(u) > 0.05:
			disc_f = brake * s.brakeF * m
			disc_r = brake * s.brakeR * m
			# Off the throttle the engine slows it, until the clutch lets go.
			if throttle == 0.0 and absf(u) / max_speed * TOP_REVS > s.engage * 0.7:
				disc_r += s.overrun * absf(u) / max_speed * m
		if s.belt and not s.oneWay: # (with a one-way the belt can't hold the front wheels: each end has its own discs, and only the back feels the engine)
			# One disc on the gears, one on each front hub, and the belt between: they stop all four
			# together, each end doing what it can hold, until all four lock.
			var total := disc_f + disc_r
			if s.brakeShift == 0.0:
				car.lock = _locking(car.lock, total, front.peak + rear.peak, absf(car.fyF) + absf(car.fyR), u, dt)
				car.lockF = car.lock
			else: # (the end its bias favours locks first)
				var share := clampf(front.peak / maxf(1e-9, front.peak + rear.peak) + s.brakeShift, 0.0, 1.0)
				car.lockF = _locking(car.lockF, total * share, front.peak, car.fyF, u, dt)
				car.lock = _locking(car.lock, total * (1.0 - share), rear.peak, car.fyR, u, dt)
			disc_f = clampf(total * clampf(load_front / maxf(1e-9, load_front + load_rear) + s.brakeShift, 0.0, 1.0), minf(total - 0.98 * rear.peak, 0.98 * front.peak), 0.98 * front.peak)
			disc_r = total - disc_f
		else:
			car.lockF = _locking(car.lockF, disc_f, front.peak, car.fyF, u, dt)
			car.lock = _locking(car.lock, disc_r, rear.peak, car.fyR, u, dt)
		disc_f = minf(disc_f, 0.98 * front.peak)
		disc_r = minf(disc_r, 0.98 * rear.peak)
		brake_force = disc_f + disc_r
	elif absf(u) > 0.05:
		if brake > 0.0:
			brake_force = brake * s.brakeDecel * m
		elif throttle == 0.0:
			brake_force = s.dragDecel * m # ESC drag brake
	var most_rear := 0.98 * rear.peak
	if touring:
		# Four-wheel drive: the belts tie both ends to the motor, and the spool ties the front
		# wheels to each other, so asked for too much the front pair stops turning first and
		# the car goes straight on. The back ones, with a diff between them, keep some hold.
		var share := clampf(load_front / maxf(1e-9, load_front + load_rear) + feel.brake_front, 0.0, 1.0)
		car.lockF = _locking(car.lockF, brake_force * share, front.peak, car.fyF, u, dt)
		most_rear = MOST_REAR_BRAKE * rear.peak
	if rwd and not s.petrol:
		# Asked for more than its back tyres can hold, cornering as they are,
		# they stop turning. Easing off lets them roll again.
		var most := rear.peak
		var hold := sqrt(maxf(most * most - 0.49 * car.fyR * car.fyR, 0.1225 * most * most))
		if absf(u) > 0.3 and brake_force > hold * (0.8 if car.lock > 0.5 else 1.0):
			car.lock = minf(1.0, car.lock + dt / LOCK_TIME)
		else:
			car.lock = maxf(0.0, car.lock - dt / UNLOCK_TIME)
	brake_force = minf(brake_force, 0.98 * ((0.0 if rwd else front.peak) + (0.0 if fwd else rear.peak)))
	var brake_sign := _sign(u)
	# Brakes on all four wheels, shared by axle load (the motor does the
	# braking, so a front-wheel drive car's are on the front only, a rear-wheel drive one's on the back).
	var brake_front := brake_force * (1.0 if fwd else (0.0 if rwd else clampf(load_front / maxf(1e-9, load_front + load_rear) + feel.brake_front, 0.0, 1.0)))
	if s.petrol:
		brake_front = disc_f
	var brake_rear := brake_force - brake_front
	if touring:
		brake_front = minf(brake_front, 0.98 * front.peak)
		brake_rear = minf(brake_rear, most_rear)
	var rolling := ((feel.rolling + s.toeDrag * absf(u) + grass_drag * m * G) * _sign(u) if absf(u) > 0.02 else 0.0) * ground
	var long_front := drive_front - brake_front * brake_sign - rolling / 2.0
	var long_rear := drive_rear - brake_rear * brake_sign - rolling / 2.0
	var drag := feel.drag * u * absf(u) # air, at the centre of mass

	# Slip at each axle's contact patch (the ground under the axle), in the
	# car's heading frame.
	var gfx := R[2] * s.h
	var gfy := R[5] * s.h
	var gfz := R[8] * s.h
	var pfx := R[0] * s.a + gfx
	var pfy := R[3] * s.a + gfy
	var pfz := R[6] * s.a + gfz
	var prx := -R[0] * s.b + gfx
	var pry := -R[3] * s.b + gfy
	var prz := -R[6] * s.b + gfz
	var vfx := car.vx + car.wy * pfz - car.yawRate * pfy
	var vfy := car.vy + car.yawRate * pfx - car.wx * pfz
	var vrx := car.vx + car.wy * prz - car.yawRate * pry
	var vry := car.vy + car.yawRate * prx - car.wx * prz
	var uf := vfx * fx + vfy * fy
	var vf := vfx * rx + vfy * ry
	var ur := vrx * fx + vry * fy
	var vr_lat := vrx * rx + vry * ry

	# Lateral tyre forces, using what's left after longitudinal force.
	var cd := cos(delta)
	var sd := sin(delta)
	var vf_long := uf * cd + vf * sd
	var vf_lat := -uf * sd + vf * cd
	# (At a crawl a light, sharp car's tyres would push it back harder than each step can follow.)
	var alpha_f := atan(vf_lat / maxf(absf(vf_long), feel.crawl))
	var alpha_r := atan(vr_lat / maxf(absf(ur), feel.crawl))
	var fy_front := lateral_force(alpha_f, _remaining(front.peak, long_front, feel.share_front) * front_spin, front.stiffness, feel.shape)
	var fy_rear := lateral_force(alpha_r, _remaining(rear.peak, long_rear, feel.share_rear) * rear_spin, rear.stiffness, feel.shape)
	car.slip = absf(vr_lat)
	if car.lockF > 0.0:
		# (the same at the front: no steering until they turn again)
		var skid_f := front.peak * feel.lock_grip / maxf(sqrt(vf_long * vf_long + vf_lat * vf_lat), 0.35)
		long_front = lerpf(long_front, -skid_f * vf_long, car.lockF)
		fy_front = lerpf(fy_front, -skid_f * vf_lat, car.lockF)
		car.slip = maxf(car.slip, 0.4 * car.lockF * absf(uf))
	if car.lock > 0.0:
		# Locked, a tyre only drags against the way it's going: it no longer
		# holds the back of the car in line.
		var skid := rear.peak * feel.lock_grip / maxf(sqrt(ur * ur + vr_lat * vr_lat), 0.35)
		long_rear = lerpf(long_rear, -skid * ur, car.lock)
		fy_rear = lerpf(fy_rear, -skid * vr_lat, car.lock)
		car.slip = maxf(car.slip, 0.4 * car.lock * absf(ur))

	# Heading-frame forces at each axle: lateral at the roll centre,
	# longitudinal at the anti-geometry height.
	var body_fx_f := long_front * cd - fy_front * sd
	var body_fy_f := long_front * sd + fy_front * cd
	if s.tuckBy > 0.0:
		# Pushed sideways hard enough, a foam tyre's sidewall folds under and trips the car up.
		# (Dragged past its best slip it grips less, but its sidewall's pushed as hard as ever.)
		var most_f := maxf(1e-6, _remaining(front.peak, long_front, feel.share_front) * front_spin)
		var push := most_f * sin(minf(PI / 2.0, feel.shape * atan(front.stiffness / (feel.shape * most_f) * absf(alpha_f)))) * absf(cd)
		# (once it's going it takes less to keep it going, until the driver eases off)
		var holds := s.tuckAt * (1.0 - TUCK_GIVES * car.tuck)
		var to := _smooth(holds, holds * TUCK_RANGE, push / (m * G))
		car.tuck += (to - car.tuck) * minf(1.0, dt / (TUCK_TIME if to > car.tuck else TUCK_LETS_GO))
		if car.tuck > 0.001:
			# The rim digs in, and the car goes over it.
			var over := s.tf / 2.0 * s.tuckBy * car.tuck * blend
			var by := m * G * _sign(fy_front)
			_push(acc, R[2] * over, R[5] * over, R[8] * over, by * rx, by * ry, 0.0)
			_push(acc, 0.0, 0.0, 0.0, -by * rx, -by * ry, 0.0)
	if load_front > 0.0:
		var zl := s.h - s.hrf
		_push(acc, R[0] * s.a + R[2] * zl, R[3] * s.a + R[5] * zl, R[6] * s.a + R[8] * zl, body_fy_f * rx, body_fy_f * ry, 0.0)
		var zp := s.h - hp
		_push(acc, R[0] * s.a + R[2] * zp, R[3] * s.a + R[5] * zp, R[6] * s.a + R[8] * zp, body_fx_f * fx, body_fx_f * fy, 0.0)
	else:
		body_fx_f = 0.0
		body_fy_f = 0.0
	if load_rear > 0.0:
		var zl := s.h - s.hrr
		_push(acc, -R[0] * s.b + R[2] * zl, -R[3] * s.b + R[5] * zl, -R[6] * s.b + R[8] * zl, fy_rear * rx, fy_rear * ry, 0.0)
		var zp := s.h - hp
		_push(acc, -R[0] * s.b + R[2] * zp, -R[3] * s.b + R[5] * zp, -R[6] * s.b + R[8] * zp, long_rear * fx, long_rear * fy, 0.0)
	else:
		fy_rear = 0.0
		long_rear = 0.0
	for i in caught.size():
		if float(caught[i]) > 0.0:
			var wx := car.vx - car.yawRate * float(arm[i * 3 + 1])
			var wy := car.vy + car.yawRate * float(arm[i * 3])
			var held_back := GRASS_SNAG * float(caught[i]) * float(loads[i]) / maxf(sqrt(wx * wx + wy * wy), 0.5)
			_push(acc, arm[i * 3], arm[i * 3 + 1], arm[i * 3 + 2], -held_back * wx, -held_back * wy, 0.0)
	car.fyF = body_fy_f
	car.fyR = fy_rear
	car.fxT = body_fx_f + long_rear
	acc.fx -= drag * fx
	acc.fy -= drag * fy
	acc.tz -= s.yawDamping * car.yawRate * ground
	if touring:
		if throttle <= 0.0 and feel.spool > 0.0 and load_front > 0.0:
			# Off the power the spool makes both front wheels turn at one speed, though the
			# outside one has further to go: they drag the car straight.
			var tied := minf(feel.spool * s.frontLock * front.peak, SPOOL_SLIP * absf(car.yawRate) * s.tf / 2.0 / maxf(1.0, absf(u)))
			acc.tz -= _sign(car.yawRate) * tied * s.tf * (1.0 - car.lockF) * ground
		if feel.down_front > 0.0 or feel.down_rear > 0.0:
			# The air presses the shell and its wing down, nearly all of it on the back.
			_push(acc, R[0] * s.a, R[3] * s.a, R[6] * s.a, 0.0, 0.0, AERO_FRONT * feel.down_front * u * u)
			_push(acc, -R[0] * s.b, -R[3] * s.b, -R[6] * s.b, 0.0, 0.0, AERO_REAR * feel.down_rear * u * u)
	if s.belt:
		# The oil in each gear diff resists its two wheels turning at different speeds, which
		# holds the car straighter.
		for end: Array in [[front_lock, front.peak, s.tf, car.lockF], [s.rearLock, rear.peak, s.tr, car.lock]]:
			var across := minf(0.25 * float(end[0]) * float(end[1]), 900.0 * float(end[0]) * absf(car.yawRate) * float(end[2]) / 2.0 / maxf(1.0, absf(u)))
			acc.tz -= _sign(car.yawRate) * across * float(end[2]) * (1.0 - float(end[3])) * ground
	elif s.petrol:
		# The diff's pads drag the inside back wheel round as fast as the outside one,
		# which holds the car straighter.
		var held := s.lsdOn * throttle if throttle > 0.0 else s.lsdOff * minf(1.0, 0.4 + brake)
		var across := minf(0.25 * held * rear.peak, 900.0 * absf(car.yawRate) * s.tr / 2.0 / maxf(1.0, absf(u)))
		acc.tz -= _sign(car.yawRate) * across * s.tr * ground
	if s.petrol or s.downF > 0.0:
		# And the air presses it down (the 1:5 cars and the 1:12 ones).
		var press := u * u
		_push(acc, R[0] * s.a, R[3] * s.a, R[6] * s.a, -s.wingDrag * u * absf(u) * fx, -s.wingDrag * u * absf(u) * fy, s.downF * press)
		_push(acc, -R[0] * s.b, -R[3] * s.b, -R[6] * s.b, 0.0, 0.0, s.downR * press)
	car.ax = (car.fxT - drag) / m
	car.ay = (body_fy_f + fy_rear) / m

	# Chassis, shell and tyre sidewalls on the carpet ---------------------------
	var plate := s.h - ride
	var at := s.shift + s.ahead # the middle of the body
	for px: float in [0.15, -0.15]:
		for py: float in [-0.07, 0.07]:
			_ground_point(car, R, acc, px * s.long + at, py * s.wide, plate, s.heavy, SHELL_FRICTION, bumps, terrain)
	for p: Array in BODY_POINTS:
		_ground_point(car, R, acc, float(p[0]) * s.long + at, float(p[1]) * s.wide, s.h - float(p[2]), s.heavy, SHELL_FRICTION, bumps, terrain)
	if dZ < 0.9:
		for p: Array in SHELL_POINTS:
			_ground_point(car, R, acc, float(p[0]) * s.long + at, float(p[1]) * s.wide, s.h - float(p[2]) * s.high, s.heavy, SHELL_FRICTION, bumps, terrain)
	if blend < 1.0:
		# The lowest point of each tyre's outer face.
		var len := sqrt(R[6] * R[6] + R[8] * R[8])
		var dx := R[6] / len if len > 1e-3 else 0.0
		var dz := R[8] / len if len > 1e-3 else 0.0
		for i in 4:
			var is_front := i < 2
			var t := s.tf if is_front else s.tr
			var by := (t / 2.0 + (s.tyre_back if s.tyre_back > 0.0 and not is_front else s.tyre) / 2.0) * (-1.0 if i % 2 == 0 else 1.0)
			var wheel := s.wheel if is_front else s.wheel_back
			var hub := s.h - ride - wheel + (s.rideF if is_front else s.rideR)
			_ground_point(car, R, acc, (s.a if is_front else -s.b) + wheel * dx, by, hub + wheel * dz, (1.0 - blend) * s.heavy, TYRE_SIDE_FRICTION, bumps, terrain)

	acc.fz += m * G

	# Integrate -------------------------------------------------------------------
	car.vx += acc.fx / m * dt
	car.vy += acc.fy / m * dt
	car.vz -= acc.fz / m * dt
	# Angular: in the body frame, with the gyroscopic term.
	var wz := car.yawRate
	var p := R[0] * car.wx + R[3] * car.wy + R[6] * wz
	var q := R[1] * car.wx + R[4] * car.wy + R[7] * wz
	var r := R[2] * car.wx + R[5] * car.wy + R[8] * wz
	var tbx := R[0] * acc.tx + R[3] * acc.ty + R[6] * acc.tz
	var tby := R[1] * acc.tx + R[4] * acc.ty + R[7] * acc.tz
	var tbz := R[2] * acc.tx + R[5] * acc.ty + R[8] * acc.tz
	var lx := feel.roll_inertia * p
	var ly := feel.pitch_inertia * q
	var lz := feel.inertia * r
	p += (tbx - (q * lz - r * ly)) / feel.roll_inertia * dt
	q += (tby - (r * lx - p * lz)) / feel.pitch_inertia * dt
	r += (tbz - (p * ly - q * lx)) / feel.inertia * dt
	if s.petrol:
		car.vz = minf(car.vz, MOST_CLIMB)
		var tumble := sqrt(p * p + q * q + r * r)
		if tumble > MOST_SPIN:
			p *= MOST_SPIN / tumble
			q *= MOST_SPIN / tumble
			r *= MOST_SPIN / tumble
	car.wx = R[0] * p + R[1] * q + R[2] * r
	car.wy = R[3] * p + R[4] * q + R[5] * r
	car.yawRate = R[6] * p + R[7] * q + R[8] * r

	# Brakes stop the car dead rather than reversing it; settle completely when
	# stopped on its wheels with no throttle so it doesn't creep.
	var forward := car.vx * fx + car.vy * fy
	if throttle == 0.0 and down == 4 and absf(forward) < 0.05 and sqrt(car.vx * car.vx + car.vy * car.vy) < 0.08:
		car.vx = 0.0
		car.vy = 0.0
		car.yawRate *= 0.5

	car.x += car.vx * dt
	car.y += car.vy * dt
	car.z += car.vz * dt
	_integrate_orientation(car, dt)
	resolve_collisions(car, colliders, dt)

	car.forwardSpeed = car.vx * cos(car.heading) + car.vy * sin(car.heading)
	car.wheelSpin += (car.forwardSpeed / s.wheel_back) * dt


## Whether it's still somewhere real. (If its sums ever run away they can't come back by themselves.)
static func is_sane(car: State) -> bool:
	return is_finite(car.x + car.y + car.z + car.vx + car.vy + car.vz + car.wx + car.wy + car.yawRate + car.qw + car.heading + car.forwardSpeed)


static func _integrate_orientation(car: State, dt: float) -> void:
	var wx := car.wx
	var wy := car.wy
	var wz := car.yawRate
	var qw := car.qw
	var qx := car.qx
	var qy := car.qy
	var qz := car.qz
	car.qw = qw - 0.5 * dt * (wx * qx + wy * qy + wz * qz)
	car.qx = qx + 0.5 * dt * (qw * wx + wy * qz - wz * qy)
	car.qy = qy + 0.5 * dt * (qw * wy + wz * qx - wx * qz)
	car.qz = qz + 0.5 * dt * (qw * wz + wx * qy - wy * qx)
	var n := sqrt(car.qw * car.qw + car.qx * car.qx + car.qy * car.qy + car.qz * car.qz)
	car.qw /= n
	car.qx /= n
	car.qy /= n
	car.qz /= n
	_update_angles(car, _rot(car))


# --- Barriers --------------------------------------------------------------------------------
# Each collision sphere against the barriers as solids: a segment is a
# rounded beam (its radius) BEAM_HEIGHT tall, or FENCE_HEIGHT for the fence;
# a circle is a post that tall. A sphere above the top can catch the edge and
# ride up, which is how cars climb barriers and tip.

static func barrier_height(radius: float) -> float:
	if absf(radius - 0.05) < 1e-6:
		return FENCE_HEIGHT
	# The hall's walls, and outdoor tracks' (see OutdoorTrack) tall walls and solids.
	if absf(radius - 0.04) < 1e-6 or radius >= 0.1:
		return TALL_HEIGHT
	return BEAM_HEIGHT


static func resolve_collisions(car: State, colliders, dt := 1.0 / 500.0) -> void:
	var candidates: PackedInt32Array = colliders.near(car.x, car.y)
	if candidates.is_empty():
		return
	var segs: PackedFloat64Array = colliders.segments
	var circs: PackedFloat64Array = colliders.circles
	var seg_count: int = colliders.seg_count
	var R := PackedFloat64Array()
	var touching: Array = [] # (Feel.layered: see _give)
	for ci in candidates.size():
		var idx: int = candidates[ci]
		var is_seg := idx < seg_count
		var k := idx * 5 if is_seg else (idx - seg_count) * 3
		var rb: float = segs[k + 4] if is_seg else circs[k + 2]
		var top := barrier_height(rb) if is_seg else BEAM_HEIGHT
		# Too far from the car's centre for any sphere to touch.
		var q := _closest(segs, circs, is_seg, k, car.x, car.y)
		var ddx: float = car.x - q[0]
		var ddy: float = car.y - q[1]
		if ddx * ddx + ddy * ddy > (car.reach + rb) * (car.reach + rb):
			continue
		if colliders.terrain != null and absf(rb - STEP_RADIUS) < 1e-6:
			top = colliders.terrain.height_at(q[0], q[1])
		if R.is_empty():
			R = _rot(car)
		var w := 0.0
		var max_pen := 0.0
		var mx := 0.0
		var my := 0.0
		var mz := 0.0
		var mnx := 0.0
		var mny := 0.0
		var mnz := 0.0
		var mmu := 0.0
		for si in car.sph.size() / 4:
			var sx := car.sph[si * 4]
			var sy := car.sph[si * 4 + 1]
			var sz := car.sph[si * 4 + 2]
			var sr := car.sph[si * 4 + 3]
			var ax := R[0] * sx + R[1] * sy + R[2] * sz
			var ay := R[3] * sx + R[4] * sy + R[5] * sz
			var az := R[6] * sx + R[7] * sy + R[8] * sz
			var cx := car.x + ax
			var cy := car.y + ay
			var hc := car.z - az # the sphere centre's height
			var p := _closest(segs, circs, is_seg, k, cx, cy)
			var dx: float = cx - float(p[0])
			var dy: float = cy - float(p[1])
			var d := sqrt(dx * dx + dy * dy)
			var hx := 0.0
			var hy := 0.0
			if d < 1e-6:
				hx = -cos(car.heading)
				hy = -sin(car.heading)
			else:
				hx = dx / d
				hy = dy / d
			var nx := 0.0
			var ny := 0.0
			var nz := 0.0
			var dist := 0.0
			if hc <= top:
				dist = d - rb
				nx = hx
				ny = hy
			elif d <= rb:
				dist = hc - top
				nz = -1.0
			else:
				var ex := d - rb
				var ez := hc - top
				dist = sqrt(ex * ex + ez * ez)
				nx = hx * ex / dist
				ny = hy * ex / dist
				nz = -ez / dist
			if dist >= sr:
				continue
			# Gather every sphere touching this barrier into one contact
			# (weighted by depth), so a square hit stays square instead of
			# whichever sphere is handled first twisting the car.
			var pen := sr - dist
			if car.feel.layered and hc <= top:
				if car.feel.clip_give > 0.0 and top < TALL_HEIGHT and (not is_seg or _at_end(segs, k, float(p[0]), float(p[1]))):
					var aside := _glance(car, ax - nx * sr, ay - ny * sr, nx, ny)
					nx = aside.x
					ny = aside.y
				_touch(touching, car, si, ax - nx * sr, ay - ny * sr, az, nx, ny, pen, top >= TALL_HEIGHT)
				continue
			w += pen
			max_pen = maxf(max_pen, pen)
			mx += (ax - nx * sr) * pen
			my += (ay - ny * sr) * pen
			mz += (az - nz * sr) * pen
			mnx += nx * pen
			mny += ny * pen
			mnz += nz * pen
			mmu += (SHELL_SCRAPE if si < car.sph.size() / 4 - 4 else TYRE_SCRAPE) * pen
		if w <= 0.0:
			continue
		var nl := sqrt(mnx * mnx + mny * mny + mnz * mnz)
		if nl < 1e-9:
			continue
		mnx /= nl
		mny /= nl
		mnz /= nl
		if car.feel.clip_give > 0.0 and top < TALL_HEIGHT and (not is_seg or _at_end(segs, k, float(q[0]), float(q[1]))):
			var turned := _glance(car, mx / w, my / w, mnx, mny)
			mnx = turned.x
			mny = turned.y
		car.x += mnx * max_pen
		car.y += mny * max_pen
		car.z -= mnz * max_pen
		_barrier_impulse(car, R, mx / w, my / w, mz / w, mnx, mny, mnz, mmu / w, top >= TALL_HEIGHT)
	if not touching.is_empty():
		_give(car, R, touching, dt)


## One place a car with layers touches a barrier (pushed along (nx, ny), pen deep): [sphere, arm x, y, z, nx, ny, pen, play, gap, stiffness
## behind it, how much of that's energy comes back, friction]. Where two pipes meet, a sphere that touches both the same way counts once.
static func _touch(touching: Array, car: State, si: int, ax: float, ay: float, az: float, nx: float, ny: float, pen: float, wall: bool) -> void:
	for i in touching.size():
		var t: Array = touching[i]
		if t[0] == si and t[4] * nx + t[5] * ny > 0.8:
			if t[6] >= pen:
				return
			touching.remove_at(i)
			break
	var n := car.sph.size() / 4
	var fx := cos(car.heading)
	var fy := sin(car.heading)
	var ahead := ax * fx + ay * fy
	var side := absf(ay * fx - ax * fy)
	var along := nx * fx + ny * fy # (below 0: its nose is being pushed back)
	var front: float = car.sph[(n - 4) * 4]
	var rear: float = car.sph[(n - 2) * 4]
	# What's behind the shell there: beside a wheel its tyre, between them the side links...
	var broad := 2.0 if car.feel.solid > 1.0 else 1.0
	var by_wheel := 1.0 - _smooth(0.016 * broad, 0.030 * broad, minf(absf(ahead - front), absf(ahead - rear)))
	var gap := lerpf(car.feel.side_gap, car.feel.tyre_gap, by_wheel)
	var k := lerpf(SIDE_K, TYRE_FOAM_K, by_wheel)
	# ... and at the ends the bumper, or the arms outside it, or the pod.
	var end := along * along
	if along < 0.0:
		var past := _smooth(car.feel.bumper_half, car.feel.bumper_half + 0.012, side)
		gap = lerpf(gap, lerpf(car.feel.nose_gap + car.feel.nose_ends * minf(1.0, side / car.feel.bumper_half), ARMS_GAP, past), end)
		k = lerpf(k, lerpf(car.feel.bumper_k, ARMS_K, past), end)
	else:
		gap = lerpf(gap, car.feel.tail_gap, end)
		k = lerpf(k, SIDE_K, end)
	var play := POST_PLAY
	var mu := 1.0
	if si >= n - 4: # (a tyre itself)
		play = 0.0
		gap = 0.0
		k = TYRE_FOAM_K
		mu = TYRE_ON_PIPE
	if not wall:
		k = k * PIPE_K / (k + PIPE_K)
	k *= car.feel.solid
	touching.append([si, ax, ay, az, nx, ny, pen, play, gap, k, car.feel.hard_bounce * car.feel.hard_bounce, mu * car.feel.scrape])


## Pushes a car with layers off what it's touching, over one step (in as many parts as it needs: it's all over in a few).
static func _give(car: State, R: PackedFloat64Array, touching: Array, dt: float) -> void:
	var m := car.feel.mass
	var soft := car.feel.light_bounce * car.feel.light_bounce
	var vx := car.vx
	var vy := car.vy
	var wx := car.wx
	var wy := car.wy
	var yaw := car.yawRate
	var fastest := 0.0
	var pens := PackedFloat64Array()
	var turns: Array = [] # how each turns it, pushed 1 N s off and along
	var shell_k := SHELL_K * car.feel.solid
	var solid_k := SOLID_K * car.feel.solid
	var stiff := 0.0 # all of them together, as hard as they might get, for each kg they move
	for t: Array in touching:
		var into: float = -((vx + wy * t[3] - yaw * t[2]) * t[4] + (vy + yaw * t[1] - wx * t[3]) * t[5])
		fastest = maxf(fastest, into)
		# How high it pushes: a light knock on the shell, a hard one down on the bumper.
		var lift := maxf(0.0, into) / LIFT_SPEED
		t[3] *= HARD_LIFT + (LIGHT_LIFT * car.feel.roll_hit - HARD_LIFT) / (1.0 + lift * lift)
		pens.append(float(t[6]) - into * dt) # (from where it was at the start of the step)
		var a := _inv_inertia(car.feel, R, -t[3] * t[5], t[3] * t[4], t[1] * t[5] - t[2] * t[4])
		var b := _inv_inertia(car.feel, R, -t[3] * t[4], -t[3] * t[5], t[1] * t[4] + t[2] * t[5])
		turns.append([a[0], a[1], a[2], b[0], b[1], b[2]])
		var far: float = float(t[6]) + maxf(0.0, into) * dt - float(t[7]) - float(t[8])
		stiff += (shell_k + (float(t[9]) if far > 0.0 else 0.0) + (solid_k if far > BUMPER_SQUASH else 0.0)) \
			* (1.0 / m + t[3] * (t[4] * a[1] - t[5] * a[0]) + (t[1] * t[5] - t[2] * t[4]) * a[2])
	car.impact = maxf(car.impact, fastest)
	# Small enough steps that what's pushing never overshoots: in a corner or a gap a lot of it pushes at once, and with
	# steps too big for that each one throws the car further than the last, until it's gone.
	var parts := mini(MOST_PARTS, maxi(clampi(ceili(fastest * 4.0), 2, 10), ceili(dt * sqrt(stiff))))
	var h := dt / parts
	var softer := minf(1.0, 1.0 / maxf(1e-9, stiff * h * h))
	var had := _knock_energy(car.feel, m, vx, vy, wx, wy, yaw)
	var dx := 0.0
	var dy := 0.0
	var turned := 0.0
	for part in parts:
		for i in touching.size():
			var t: Array = touching[i]
			var ax: float = t[1]
			var ay: float = t[2]
			var az: float = t[3]
			var nx: float = t[4]
			var ny: float = t[5]
			var px := vx + wy * az - yaw * ay
			var py := vy + yaw * ax - wx * az
			var into := -(px * nx + py * ny)
			pens[i] += into * h
			var deep: float = pens[i] - float(t[7])
			if deep <= 0.0:
				continue
			# The shell, then what's behind it, then nothing more gives.
			var shell := shell_k * deep
			var behind := 0.0
			deep -= float(t[8])
			if deep > 0.0:
				behind = float(t[9]) * deep + solid_k * maxf(0.0, deep - BUMPER_SQUASH)
			# Coming back out, they only give some of it back.
			var out := clampf(0.5 - into / 0.08, 0.0, 1.0)
			var j := (shell * lerpf(1.0, soft, out) + behind * lerpf(1.0, float(t[10]), out)) * h * softer
			# Rubbing along it (its tangent's (-ny, nx)).
			var turn: Array = turns[i]
			var vt := py * nx - px * ny
			var size := absf(vt)
			var mu: float = (PIPE_SLIDE + (PIPE_STICK - PIPE_SLIDE) / (1.0 + size * size / 0.01)) * float(t[11])
			var give: float = 1.0 / m + (ax * nx + ay * ny) * float(turn[5]) - az * (float(turn[3]) * nx + float(turn[4]) * ny)
			var jt := -signf(vt) * minf(size / give, mu * j)
			vx += (j * nx - jt * ny) / m
			vy += (j * ny + jt * nx) / m
			wx += j * float(turn[0]) + jt * float(turn[3])
			wy += j * float(turn[1]) + jt * float(turn[4])
			yaw += j * float(turn[2]) + jt * float(turn[5])
		dx += (vx - car.vx) * h
		dy += (vy - car.vy) * h
		turned += (yaw - car.yawRate) * h
	var has := _knock_energy(car.feel, m, vx, vy, wx, wy, yaw)
	var most := maxf(had, 0.5 * m * MOST_BOUNCE * MOST_BOUNCE)
	if has > most:
		var less := sqrt(most / has)
		vx *= less
		vy *= less
		wx *= less
		wy *= less
		yaw *= less
		dx *= less
		dy *= less
		turned *= less
	car.wx = 0.0
	car.wy = 0.0
	car.yawRate = turned
	_integrate_orientation(car, 1.0)
	car.vx = vx
	car.vy = vy
	car.wx = wx
	car.wy = wy
	car.yawRate = yaw
	car.x += dx
	car.y += dy


## How much energy it has, moving and turning (J), near enough.
static func _knock_energy(feel: CarFeel.Feel, m: float, vx: float, vy: float, wx: float, wy: float, yaw: float) -> float:
	return 0.5 * (m * (vx * vx + vy * vy) + feel.inertia * yaw * yaw + feel.pitch_inertia * (wx * wx + wy * wy))


## Whether that closest point is one of the barrier's ends.
static func _at_end(segs: PackedFloat64Array, k: int, x: float, y: float) -> bool:
	return minf(absf(x - segs[k]) + absf(y - segs[k + 1]), absf(x - segs[k + 2]) + absf(y - segs[k + 3])) < 1e-6


## Which way the end of a barrier pushes a car whose side catches it (contact (ax, ay) from its
## middle, pushing along (nx, ny)). The less of the car there is in the way, the more the shell and
## the foam give and let it slide by: it's pushed aside, not stopped. All of it from CLIP in.
static func _glance(car: State, ax: float, ay: float, nx: float, ny: float) -> Vector2:
	var fx := cos(car.heading)
	var fy := sin(car.heading)
	var along := nx * fx + ny * fy
	var across := ny * fx - nx * fy
	var side := ay * fx - ax * fy
	var wide := 0.0
	for i in car.sph.size() / 4:
		wide = maxf(wide, absf(car.sph[i * 4 + 1]) + car.sph[i * 4 + 3])
	var caught := clampf((wide - absf(side)) / (CLIP * wide), 0.0, 1.0)
	along *= lerpf(1.0, caught, car.feel.clip_give)
	# (and pushed out to the side it's on)
	across = -signf(side) * maxf(absf(across), 1e-3)
	var n := Vector2(along, across).normalized()
	return Vector2(n.x * fx - n.y * fy, n.x * fy + n.y * fx)


## The closest point (x, y) of a segment or circle centre to (px, py).
static func _closest(segs: PackedFloat64Array, circs: PackedFloat64Array, is_seg: bool, k: int, px: float, py: float) -> Array:
	if not is_seg:
		return [circs[k], circs[k + 1]]
	var ax := segs[k]
	var ay := segs[k + 1]
	var abx := segs[k + 2] - ax
	var aby := segs[k + 3] - ay
	var len_sq := abx * abx + aby * aby
	if len_sq < 1e-12:
		return [ax, ay]
	var t := clampf(((px - ax) * abx + (py - ay) * aby) / len_sq, 0.0, 1.0)
	return [ax + abx * t, ay + aby * t]


static func _barrier_impulse(car: State, R: PackedFloat64Array, ax: float, ay: float, az: float, nx: float, ny: float, nz: float, mu: float, wall: bool) -> void:
	if not wall and nz > -0.5: # (not landing on top of it)
		var into := ((car.vx - car.yawRate * ay) * nx + (car.vy + car.yawRate * ax) * ny) / LIFT_SPEED
		az *= HARD_LIFT + (LIGHT_LIFT * car.feel.roll_hit - HARD_LIFT) / (1.0 + into * into)
	if not wall and nz > -0.5 and car.feel.shell_give > 0.0: # (the shell gives, so less of it turns the car)
		ax *= 1.0 - car.feel.shell_give
		ay *= 1.0 - car.feel.shell_give
	var pvx := car.vx + car.wy * az - car.yawRate * ay
	var pvy := car.vy + car.yawRate * ax - car.wx * az
	var pvz := -car.vz + car.wx * ay - car.wy * ax
	var vn := pvx * nx + pvy * ny + pvz * nz
	if vn >= 0.0:
		return
	var hard := (vn / GIVE_SPEED) * (vn / GIVE_SPEED)
	var e := WALL_BOUNCE if wall else car.feel.hard_bounce + (car.feel.light_bounce - car.feel.hard_bounce) / (1.0 + hard)
	if wall:
		mu = WALL_FRICTION
	mu *= car.feel.scrape
	var j := -(1.0 + e) * vn / _inv_mass_along(car.feel, R, ax, ay, az, nx, ny, nz)
	var jx := j * nx
	var jy := j * ny
	var jz := j * nz
	# Scrape friction along the barrier.
	var tvx := pvx - vn * nx
	var tvy := pvy - vn * ny
	var tvz := pvz - vn * nz
	var vt := sqrt(tvx * tvx + tvy * tvy + tvz * tvz)
	if vt > 1e-9:
		var tx := tvx / vt
		var ty := tvy / vt
		var tz := tvz / vt
		var jt := minf(vt / _inv_mass_along(car.feel, R, ax, ay, az, tx, ty, tz), mu * j)
		jx -= jt * tx
		jy -= jt * ty
		jz -= jt * tz
	_apply_impulse(car, R, ax, ay, az, jx, jy, jz)
	car.impact = maxf(car.impact, -vn)


# --- Car against car ---------------------------------------------------------------------
# Two movable bodies: equal and opposite impulses at the contact between two
# of their collision spheres, from the relative velocity of the contact
# points (momentum is conserved), with the spin each impulse gives each car
# in all three axes: a wheel striking another car's side above its centre of
# mass can roll it over. Polycarbonate shells over foam bumpers give a soft
# knock: less bounce than a barrier, and the shells grip a little as
# they rub. The tyres (step_car) then fight the sideways slide.

const CAR_RESTITUTION := 0.2
const CAR_FRICTION := 0.3


## Resolves contact between cars a and b (same mass and inertia). With
## move_b false, b is someone else's car (online): only a is changed, by its
## share of the impulse, and a takes all of the push out of overlap.
static func collide_cars(a: State, b: State, move_b := true) -> void:
	var dx0 := a.x - b.x
	var dy0 := a.y - b.y
	var dz0 := a.z - b.z
	if dx0 * dx0 + dy0 * dy0 + dz0 * dz0 > (a.reach + b.reach) * (a.reach + b.reach): # further apart than any spheres can reach
		return
	var Ra := _rot(a)
	var Rb := _rot(b)
	var na := a.sph.size() / 4
	var nb := b.sph.size() / 4
	# Every touching pair of spheres goes into one contact, weighted by depth
	# (see resolve_collisions).
	var w := 0.0
	var max_pen := 0.0
	var mx := 0.0
	var my := 0.0
	var mz := 0.0
	var mnx := 0.0
	var mny := 0.0
	var mnz := 0.0
	for i in na:
		var sx := a.sph[i * 4]
		var sy := a.sph[i * 4 + 1]
		var sz := a.sph[i * 4 + 2]
		var ra := a.sph[i * 4 + 3]
		# Sphere centre (world, Z down).
		var acx := a.x + Ra[0] * sx + Ra[1] * sy + Ra[2] * sz
		var acy := a.y + Ra[3] * sx + Ra[4] * sy + Ra[5] * sz
		var acz := -a.z + Ra[6] * sx + Ra[7] * sy + Ra[8] * sz
		# (too far from the other car for any of its spheres: most aren't)
		var ox := acx - b.x
		var oy := acy - b.y
		var oz := acz + b.z
		if ox * ox + oy * oy + oz * oz > (ra + b.reach) * (ra + b.reach):
			continue
		for k in nb:
			var tx := b.sph[k * 4]
			var ty := b.sph[k * 4 + 1]
			var tz := b.sph[k * 4 + 2]
			var rb := b.sph[k * 4 + 3]
			var bcx := b.x + Rb[0] * tx + Rb[1] * ty + Rb[2] * tz
			var bcy := b.y + Rb[3] * tx + Rb[4] * ty + Rb[5] * tz
			var bcz := -b.z + Rb[6] * tx + Rb[7] * ty + Rb[8] * tz
			var nx := acx - bcx
			var ny := acy - bcy
			var nz := acz - bcz
			var dist := sqrt(nx * nx + ny * ny + nz * nz)
			var min_dist := ra + rb
			if dist >= min_dist:
				continue
			if dist < 1e-6:
				nx = cos(a.heading)
				ny = sin(a.heading)
				nz = 0.0
			else:
				nx /= dist
				ny /= dist
				nz /= dist
			var pen := min_dist - dist
			w += pen
			max_pen = maxf(max_pen, pen)
			# The contact point, between the two spheres' surfaces.
			mx += ((acx - nx * ra) + (bcx + nx * rb)) * 0.5 * pen
			my += ((acy - ny * ra) + (bcy + ny * rb)) * 0.5 * pen
			mz += ((acz - nz * ra) + (bcz + nz * rb)) * 0.5 * pen
			mnx += nx * pen
			mny += ny * pen
			mnz += nz * pen
	if w <= 0.0:
		return
	var nl := sqrt(mnx * mnx + mny * mny + mnz * mnz)
	if nl < 1e-9:
		return
	var nx := mnx / nl
	var ny := mny / nl
	var nz := mnz / nl
	var cx := mx / w
	var cy := my / w
	var cz := mz / w
	# Arms from each car's centre of mass to the contact.
	var rax := cx - a.x
	var ray := cy - a.y
	var raz := cz + a.z
	var rbx := cx - b.x
	var rby := cy - b.y
	var rbz := cz + b.z
	# Push apart (half each, or all on a).
	var share := 0.5 if move_b else 1.0
	a.x += nx * max_pen * share
	a.y += ny * max_pen * share
	a.z -= nz * max_pen * share
	if move_b:
		b.x -= nx * max_pen * 0.5
		b.y -= ny * max_pen * 0.5
		b.z += nz * max_pen * 0.5
	var rvx := (a.vx + a.wy * raz - a.yawRate * ray) - (b.vx + b.wy * rbz - b.yawRate * rby)
	var rvy := (a.vy + a.yawRate * rax - a.wx * raz) - (b.vy + b.yawRate * rbx - b.wx * rbz)
	var rvz := (-a.vz + a.wx * ray - a.wy * rax) - (-b.vz + b.wx * rby - b.wy * rbx)
	var vn := rvx * nx + rvy * ny + rvz * nz
	if vn >= 0.0:
		return
	var kn := _inv_mass_along(a.feel, Ra, rax, ray, raz, nx, ny, nz) + _inv_mass_along(b.feel, Rb, rbx, rby, rbz, nx, ny, nz)
	var j := (-(1.0 + CAR_RESTITUTION) * vn) / kn
	var ix := j * nx
	var iy := j * ny
	var iz := j * nz
	# Rubbing along the shells, limited by the knock.
	var tvx := rvx - vn * nx
	var tvy := rvy - vn * ny
	var tvz := rvz - vn * nz
	var vt := sqrt(tvx * tvx + tvy * tvy + tvz * tvz)
	if vt > 1e-9:
		var ux := tvx / vt
		var uy := tvy / vt
		var uz := tvz / vt
		var kt := _inv_mass_along(a.feel, Ra, rax, ray, raz, ux, uy, uz) + _inv_mass_along(b.feel, Rb, rbx, rby, rbz, ux, uy, uz)
		var jt := minf(vt / kt, CAR_FRICTION * j)
		ix -= jt * ux
		iy -= jt * uy
		iz -= jt * uz
	_apply_impulse(a, Ra, rax, ray, raz, ix, iy, iz)
	a.impact = maxf(a.impact, -vn)
	if move_b:
		_apply_impulse(b, Rb, rbx, rby, rbz, -ix, -iy, -iz)
		b.impact = maxf(b.impact, -vn)

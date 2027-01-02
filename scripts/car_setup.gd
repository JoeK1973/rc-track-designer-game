## Port of the physics part of components/drive/carSetup.ts: the default setup
## sheet and setup → physics parameters (deriveSetup). The sheet UI, help
## text and local storage are not ported (not in phase 1).
extends RefCounted

const CarFeel = preload("res://scripts/car_feel.gd")
const Battery = preload("res://scripts/battery.gd")

const DEFAULT_SETUP := {
	"name": "Baseline Carpet",
	"front": {
		"rideHeight": 5.0,
		"downstop": 5.5,
		"camber": -1.5,
		"toe": 0.0,
		"trackWidth": 188.0,
		"rollCentre": 3.0,
		"spring": 2.6,
		"shockOil": 450.0,
		"pistonHoles": 4.0,
		"shockPosition": "middle",
		"antiRollBar": 1.2,
		"axleShim": 0.0,
		"antiGeometry": 0.0,
	},
	"rear": {
		"rideHeight": 5.5,
		"downstop": 4.5,
		"camber": -2.0,
		"toe": 2.5,
		"trackWidth": 188.0,
		"rollCentre": 3.0,
		"spring": 2.4,
		"shockOil": 400.0,
		"pistonHoles": 4.0,
		"shockPosition": "middle",
		"antiRollBar": 1.1,
		"axleShim": 0.0,
		"antiGeometry": 2.0,
	},
	"caster": 4.0,
	"frontAxle": "gearDiff",
	"frontDiffOil": 10000.0,
	"rearDiffOil": 2000.0,
	"frontWeight": 50.0,
	"tyre": "medium", # (what the website and older versions have: see RUBBER)
	"shoreFront": 0.0, # how hard the tyres are (RUBBER; 0: what the class starts on, which for_class fills in)
	"shoreRear": 0.0,
	"shoreFor": "medium",
	"trackGrip": "medium",
	"fdr": 5.5,
	"gearPinion": 25.0, # the belt cars' gears, which make the final drive ratio (GEARBOXES)
	"gearSpur": 84.0,
	"mtcBase": 225.0, # the MTC's wheelbase (MTC_BASES)
	"motor": "21.5T", # the MTC's (MOTORS), and Modified has its own (MODIFIED_MOTORS); other classes keep these two
	"motorTiming": 40.0,
	"battery": 0.0, # mAh, and milliohms a cell (0: the class's own pack, new, which for_class fills in)
	"batteryIr": 0.0,
	"punch": 6.0,
	"brakeStrength": 85.0,
	"dragBrake": 18.0,
	"steeringRate": 100.0,
	"steeringAngle": 0.0, # (0: as far as the class's car usually goes, which for_class fills in)
	"steeringExpo": 0.0, # how the steering and the throttle answer near the middle (expo)
	"throttleExpo": 0.0,
	# The F1 car's own settings (see _derive_pan): it isn't built like a touring car.
	"pan": {
		"frontRide": 4.5,
		"frontDroop": 1.0,
		"kingpinSpring": 1.2,
		"kingpinOil": 30000.0,
		"frontCamber": -2.0,
		"frontToe": -0.5,
		"kingpinCaster": 6.0,
		"frontWidth": 190.0,
		"rearRide": 5.0,
		"rearDroop": 1.0,
		"centreSpring": 1.7,
		"centreOil": 30000.0,
		"sideSpring": 0.8,
		"sidePreload": 0.0,
		"sideOil": 12000.0,
		"podPivot": 1.0,
		"podAngle": 0.0,
		"rearWidth": 190.0,
		"axleDiff": 1000.0,
		"wheelbase": 260.0,
		"balance": 43.0,
		"frontTyre": "medium",
		"rearTyre": "medium",
		"rearWing": "middle",
		"ratio": 2.7,
		"panPinion": 30.0, # its gears, which make the ratio (F1_PINIONS)
		"panSpur": 81.0,
		"timing": 40.0,
		"rearBrake": 65.0,
		"rearDrag": 10.0,
	},
	# The Formula Classic's (see _derive_classic): an older, simpler kind of car.
	"classic": {
		"coilSpring": "medium",
		"coilRide": 5.0,
		"coilToe": -0.5,
		"axleHeight": 0.0,
		"tPlate": "standard",
		"rollScrew": 0.5,
		"discNut": "medium",
		"discGrease": "medium",
		"shockSpring": "medium",
		"shockPreload": 1.0,
		"shockOil": 400.0,
		"topDeck": "none",
		"ballDiff": 5.0,
		"pinion": 23.0,
		"tyreKind": "foam",
		"frontFoam": "medium",
		"rearFoam": "medium",
		"classicBrake": 65.0,
		"classicDrag": 10.0,
	},
	# The 1:5 touring car's (see _derive_big): big, heavy and petrol engined.
	"tc5": {
		"longBase": 520.0,
		"weightA": 0.0,
		"weightB": 0.0,
		"weightC": 0.0,
		"weightD": 0.0,
		"weightE": 0.0,
		"rideFront": 8.0,
		"rideRear": 8.0,
		"droopFront": 7.0,
		"droopRear": 8.0,
		"springFront": 8.0,
		"springRear": 7.5,
		"oilFront": 3000.0,
		"oilRear": 3000.0,
		"shockTopFront": 1.0, # (the holes ticked on his driver's sheet, here and below)
		"shockLowFront": 1.0,
		"shockTopRear": 2.0,
		"shockLowRear": 1.0,
		"barFront": 6.0,
		"barRear": 4.0,
		"barHoleFront": 3.0,
		"barHoleRear": 2.0,
		"camberFront": -2.0,
		"camberRear": -2.0,
		"toeFront": 0.0,
		"toeRear": 2.0,
		"casterFront": 6.0,
		"shimA": 4.0,
		"shimB": 6.0,
		"shimC": 6.0,
		"steerHole": 1.0,
		"spacerFront": 2.0,
		"spacerRear": 1.0,
		"plateRear": 0.0,
		"linkRear": 1.0,
		"hubRear": "center",
		"firstGear": 34.0,
		"secondGear": 24.0,
		"clutchSpring": "medium",
		"clutchShoes": "mixed",
		"diffPads": "medium",
		"diffRamp": 2.0,
		"diffFluid": "standard",
		"discBrake": 60.0,
		"brakeBias": 60.0,
		"tyreFront": "medium", # (what older versions have: see RUBBER)
		"tyreRear": "medium",
		"shoreFront": 42.0,
		"shoreRear": 42.0,
		"tread": "slick",
		"shoreFrontFor": "medium",
		"shoreRearFor": "medium",
		"wingAngle": "middle",
	},
	# The 1:5 four-wheel drive car's: the same kind of car on a belt, so most are the same.
	"hatch5": {
		"longBase": 510.0,
		"ballastFront": 0.0,
		"ballastRear": 0.0,
		"rideFront": 8.0,
		"rideRear": 8.0,
		"droopFront": 7.0,
		"droopRear": 8.0,
		"springFront": 8.0,
		"springRear": 7.5,
		"oilFront": 3000.0,
		"oilRear": 3000.0,
		"shockFront": "middle",
		"shockRear": "middle",
		"barFront": 5.5,
		"barRear": 4.5,
		"camberFront": -2.0,
		"camberRear": -2.0,
		"toeFront": 0.0,
		"toeRear": 2.0,
		"casterFront": 6.0,
		"rollFront": 1.0,
		"rollRear": 1.0,
		"firstGear": 24.0,
		"clutchSpring": "medium",
		"diffFront": 10000.0,
		"diffRear": 0.0, # (GREASE)
		"discBrake": 60.0,
		"brakeBias": 50.0,
		"tyreFront": "medium", # (what older versions have: see RUBBER)
		"tyreRear": "medium",
		"shoreFront": 42.0,
		"shoreRear": 42.0,
		"tread": "slick",
		"shoreFrontFor": "medium",
		"shoreRearFor": "medium",
		"wingAngle": "middle",
	},
	# The 1:5 four-wheel drive touring car's: the same chassis, longer.
	"tour5": {
		"longBase": 530.0,
		"ballastFront": 0.0,
		"ballastRear": 0.0,
		"rideFront": 8.0,
		"rideRear": 8.0,
		"droopFront": 7.0,
		"droopRear": 8.0,
		"springFront": 8.0,
		"springRear": 7.5,
		"oilFront": 3000.0,
		"oilRear": 3000.0,
		"shockFront": "middle",
		"shockRear": "middle",
		"barFront": 5.5,
		"barRear": 4.5,
		"camberFront": -2.0,
		"camberRear": -2.0,
		"toeFront": 0.0,
		"toeRear": 2.0,
		"casterFront": 6.0,
		"rollFront": 1.0,
		"rollRear": 1.0,
		"firstGear": 24.0,
		"clutchSpring": "medium",
		"diffFront": 10000.0,
		"diffRear": 0.0, # (GREASE)
		"discBrake": 60.0,
		"brakeBias": 50.0,
		"tyreFront": "medium", # (what older versions have: see RUBBER)
		"tyreRear": "medium",
		"shoreFront": 42.0,
		"shoreRear": 42.0,
		"tread": "slick",
		"shoreFrontFor": "medium",
		"shoreRearFor": "medium",
		"wingAngle": "middle",
	},
	# The 1:12 pan cars' (see _derive_twelfth; the others start from TWELFTHS): the F1 car's kind of suspension, smaller, on foam
	# tyres. Each is one of the F1 car's with "lmp" in front, but for the gearing.
	"lmp12": {
		"lmpFrontRide": 3.5,
		"lmpFrontDroop": 0.5,
		"lmpKingpinSpring": 1.0,
		"lmpKingpinOil": 30000.0,
		"lmpFrontCamber": -1.5,
		"lmpFrontToe": -1.0,
		"lmpKingpinCaster": 4.0,
		"lmpFrontWidth": 172.0,
		"lmpRearRide": 3.75,
		"lmpRearDroop": 1.0,
		"lmpCentreSpring": 1.3,
		"lmpCentreOil": 30000.0,
		"lmpSideSpring": 0.65,
		"lmpSidePreload": 0.0,
		"lmpSideOil": 12000.0,
		"lmpPodPivot": 1.0,
		"lmpPodAngle": 0.0,
		"lmpRearWidth": 172.0,
		"lmpAxleDiff": 1000000.0, # (a solid axle: diff_lock isn't asked)
		"lmpBalance": 45.0,
		"lmpFrontTyre": 35.0, # (shore: how hard the foam is, see SHORES)
		"lmpRearTyre": 35.0,
		"lmpFrontGlue": "none", # (round the front tyres' sidewalls)
		"lmpFrontSize": 40.5,
		"lmpRearSize": 41.5,
		"lmpPinion": 39.0,
		"lmpSpur": 76.0,
		"lmpTiming": 40.0,
		"lmpRearBrake": 50.0,
		"lmpRearDrag": 10.0,
	},
}

## What a new touring car starts with, against DEFAULT_SETUP (Joe's, 26 Dec 2026).
## The physics' numbers are measured from DEFAULT_SETUP, so that stays as it is.
## Keep the same as TOURING_BASELINE in the website's carSetup.ts.
const TOURING := ["beginner", "club", "pro", "modified"]
const TOURING_BASELINE := {
	"name": "Touring baseline",
	"rear": {"downstop": 5.5, "rollCentre": 2.0},
	"frontAxle": "spool",
	"fdr": 4.8,
	"punch": 10.0,
	"brakeStrength": 60.0,
	"dragBrake": 0.0,
}
## The final drive ratios they started at before the real motors: the touring cars' (5.5 until 26 Dec 2026), then the others'.
const OLD_STARTS := [4.8, 5.5]
## What each starts geared at: Club Racer's and Novice's are what Hobbywing's V10 G4R manual says for a small track (3.5 and
## 3.0 for a big one), and the Frontie's is the lowest the BRCA let it have.
const START_FDR := {"beginner": 3.5, "club": 3.5, "pro": 4.0, "modified": 7.5, "frontie": 4.5, "mtc": 4.9}


class PhaseGrip:
	var mid := 1.0
	var on := 0.0
	var off := 0.0

	func _init(m: float, o: float, f: float) -> void:
		mid = m
		on = o
		off = f


class Derived:
	## The same setup on the two front-wheel drive cars, the frontie and the MTC
	## (null on those themselves). of() picks a car's.
	var fwd: Derived
	var pro: Derived ## ... and on the Club Racer, a touring car that handles its own way
	var mtc: Derived
	var f1: Derived ## ... and on the F1 car, which drives its back wheels
	var classic: Derived ## ... and on the Formula Classic, which does too
	var tc5: Derived ## ... and on the 1:5 touring car
	var hatch5: Derived ## ... and on the 1:5 four-wheel drive one
	var tour5: Derived ## ... and on the 1:5 four-wheel drive touring car
	var lmp12: Derived ## ... and on the 1:12 pan cars: the LMP12,
	var gt12: Derived ## the GT12
	var gt12evo: Derived ## the GT12 Evo
	var lmgt3: Derived ## the LMGT3
	var mini: Derived ## and the Mini
	## The test drivers' numbers (standard unless Test mode changed them).
	var feel: CarFeel.Feel = CarFeel.STANDARD
	## How far the body sits ahead of where the 4WD car's does, from the centre of mass (m).
	var shift := 0.0
	## Its size (CARS): wheels (m), and its body against the touring car's, which
	## sits this far ahead of half way between its axles.
	var wheel := 0.032
	var wheel_back := 0.032 # the back ones, which are bigger on the F1 car
	var tyre := 0.026
	var tyre_back := 0.0 # its back ones, where they aren't as wide
	## Whether its suspension stands on the back wheels at their own size (the 1:12 cars). The F1 Modern's
	## stands on the front ones' size at both ends, here and on the website: Joe wants it left as it drives.
	var backSized := false
	var long := 1.0
	var wide := 1.0
	var ahead := 0.0
	var a := 0.0
	var b := 0.0
	var L := 0.0
	var h := 0.0
	var tf := 0.0
	var tr := 0.0
	var hrf := 0.0
	var hrr := 0.0
	var kRollF := 0.0
	var kRollR := 0.0
	var cRollF := 0.0
	var cRollR := 0.0
	var kPitch := 0.0
	var cPitch := 0.0
	var antiDiveFactor := 1.0
	var pitchUpMax := 0.0
	var pitchDownMax := 0.0
	var mu := 1.4
	var camberF := 0.0
	var camberR := 0.0
	var caster := 0.0
	var cornerF := 112.0
	var cornerR := 100.0
	var frontLock := 0.0
	var rearLock := 0.0
	var maxSpeedFactor := 1.0
	var driveFactor := 1.0
	var punchRate := 0.0
	var brakeDecel := 0.0
	var dragDecel := 0.0
	var steerRate := 1.0
	var steerLock := 1.0 # its steering angle as set, against its car's usual one
	var gripF: PhaseGrip
	var gripR: PhaseGrip
	var rearBrakeGrip := 0.0
	var yawDamping := 0.012
	var toeDrag := 0.0
	# The sprung wheels (3D model): per-wheel spring rate (N/m) and damping
	# (N s/m), anti-roll bar (N m/rad per axle), droop and ride height (m).
	var kWheelF := 450.0
	var kWheelR := 450.0
	var cWheelF := 13.0
	var cWheelR := 13.0
	var kBarF := 0.0
	var kBarR := 0.0
	var droopF := 0.0015
	var droopR := 0.002
	var rideF := 0.005
	var rideR := 0.0055
	## How much of the body's roll tips the tyres (degrees a degree).
	var rollCamberF := 0.7
	var rollCamberR := 0.7
	## The F1 car's back axle: solid, in a pod that heaves on the centre spring
	## (kWheelR, cWheelR and droopR, half of it a wheel) and rolls against two side
	## springs, sideArm (m) out and sideGap (m) off touching (+ squeezed at rest).
	var pan := false
	var kSide := 0.0
	var cSide := 0.0
	var sideArm := 0.05
	var sideGap := 0.0
	## The Formula Classic's rubbing discs: how hard they hold it against rolling (N·m), whatever the speed of it.
	var rub := 0.0
	## The 1:5 car. heavy: its weight against the touring car's, for how hard the ground
	## pushes back; high: its body's height, against the same; reach: how far any of it
	## is from its middle (m).
	var petrol := false
	var heavy := 1.0
	var high := 1.0
	var reach := 0.3
	## The 1:12 cars' front tyres: how hard they're pushed sideways (against the car's weight)
	## before the outside one's sidewall folds under, and how hard that trips the car up (against
	## its weight on half its track; 0: it never does).
	var tuckAt := INF
	var tuckBy := 0.0
	## Its engine and clutch: the revs (rpm) the clutch takes up at, and how hard it grabs.
	var engage := 12000.0
	var grab := 1.0
	## The four-wheel drive one: a belt ties its front and back wheels together, driving and braking.
	var belt := false
	## Its front diff's a one-way; and how far its clutch bogs the engine as it takes up (BOGS).
	var oneWay := false
	var offside := 0.0 # how far its weight is to the right (m), from where its brass weights are
	var bogs := 0.0
	## Its tyres (TREADS).
	var cold := 0.0
	var heats := 15.0
	var dirt := 0.0
	var cleans := 250.0
	## Its limited slip diff: 0 open … 1 locked, pulling and slowing.
	var lsdOn := 0.0
	var lsdOff := 0.0
	## Its disc brakes, front and rear (m/s² each).
	var brakeF := 0.0
	var brakeR := 0.0
	var brakeShift := 0.0 # how much of a 4WD's braking its bias moves to the front (below 0: the back)
	## What the air presses on each end (N at 1 m/s), and the wing's drag.
	var downF := 0.0
	var downR := 0.0
	var wingDrag := 0.0
	var overrun := 0.88 # how hard its engine slows it off the throttle (only Test mode moves it)

	func of(car: String) -> Derived:
		match car:
			"fwd": return fwd
			"pro": return pro
			"mtc": return mtc
			"f1": return f1
			"classic": return classic
			"tc5": return tc5
			"hatch5": return hatch5
			"tour5": return tour5
			"lmp12": return lmp12
			"gt12": return gt12
			"gt12evo": return gt12evo
			"lmgt3": return lmgt3
			"mini", "miniclub": return mini
		return self


const NOMINAL_LENGTH := 0.257
const TYRE_WIDTH := 0.026
const SHOCK_POSITION_RATE := {"upright": 1.12, "middle": 1.0, "inclined": 0.88}
const TYRE_GRIP := {"soft": 1.06, "medium": 1.0, "hard": 0.93}
## The rubber tyres, by how hard they are (Shore A), softest first: what's sold for each kind of car (Jon's list, 1 Jan 2027).
## The 1:5's 46 is an estimate: its maker calls it medium and gives no number.
## Each [front, rear] - usual: what it starts on, which its handling was settled on (28 is CWIC's control tyre for touring
## cars, and an MTC, with front-wheel drive, is usually run hard in front and soft behind: Jon's, 1 Jan 2027). soft, hard: the
## nearest to what those two were, before there were these.
## step: the grip each point harder gives up; bite: how much sharper each point makes that end; fades: what the softest are
## softer than (SOFT_FADES). (Estimates, set so that soft and hard have about the grip they had.)
## The Frontie starts on the control tyre (0), the slick that the BRCA (2027, as in 2026) and most clubs give everyone. Its maker gives no
## shore: control is what it's taken to be like (an estimate), for how the others compare.
const RUBBER := {
	"touring": {"shores": [24.0, 28.0, 30.0, 32.0, 34.0, 36.0], "usual": [28.0, 28.0], "soft": [24.0, 24.0], "hard": [34.0, 34.0], "step": 0.0115, "bite": 0.009, "fades": 30.0},
	"frontie": {"shores": [0.0, 24.0, 28.0, 30.0, 32.0, 34.0, 36.0], "control": 31.0, "usual": [0.0, 0.0], "soft": [24.0, 24.0], "hard": [36.0, 36.0], "step": 0.0115, "bite": 0.009, "fades": 30.0},
	"mtc": {"shores": [24.0, 28.0, 30.0, 32.0, 36.0, 40.0], "usual": [32.0, 24.0], "soft": [28.0, 24.0], "hard": [36.0, 30.0], "step": 0.0115, "bite": 0.009, "fades": 30.0},
	"big": {"shores": [36.0, 38.0, 42.0, 46.0], "usual": [42.0, 42.0], "soft": [36.0, 36.0], "hard": [46.0, 46.0], "step": 0.0095, "bite": 0.006, "fades": 42.0},
}
## The 1:5 cars' two kinds of tyre, in the same hardnesses (Joe's driver, 1 Jan 2027: a semi slick grips up much quicker, holds better when it's
## cold or dirty and is steadier; a slick steers more, steps out more, and is spoilt for a lap by going off; on a hot track with a lot
## of grip the semi slicks grip roll). The amounts are estimates. A warm, clean slick is what the cars' handling was settled on.
## grip: [front, rear] against that, by the track's grip; cold: what it lacks until it's warm; heats: how long it takes (s, about two
## thirds of the way); dirt: what it loses with its wheels covered in grass; cleans: how far it goes before that's worn off (m); held: how much more it's held in its turning;
## rolls: the push, against the car's weight, that trips it up on a high grip track, and how hard (Derived.tuckAt, tuckBy).
const TREADS := {
	"slick": {"grip": {"low": [1.0, 1.0], "medium": [1.0, 1.0], "high": [1.0, 1.0]}, "cold": {"low": 0.08, "medium": 0.05, "high": 0.03}, "heats": 15.0, "dirt": 0.12, "cleans": 250.0, "held": 1.0, "rolls": []},
	"semi": {"grip": {"low": [1.03, 1.06], "medium": [0.975, 1.005], "high": [0.975, 1.0]}, "cold": {"low": 0.03, "medium": 0.02, "high": 0.01}, "heats": 5.0, "dirt": 0.04, "cleans": 80.0, "held": 1.1, "rolls": [1.0, 0.5]},
}
## How long tyres take to warm up on each surface, against a medium one (a slippery track is taken to be a cold one).
const WARMS := {"low": 1.4, "medium": 1.0, "high": 0.7}
## The 1:5 2WD's diff (from its maker's guide and Joe's driver, 1 Jan 2027): how far it locks on ramps 1, 2 and 3. Rain and Wet are only run on ramp 1. Low
## Grip is the gentler A bell, Medium Grip the B bell, which on ramp 3 is as tight as it goes. (The order is theirs, the amounts are estimates.)
const DIFF_LOCKS := {"rain": [0.08], "wet": [0.14], "low": [0.24, 0.35, 0.46], "medium": [0.42, 0.55, 0.8]}
## The thicker of its two fluids drags a little whether it's pulling or not (an estimate).
const THICK_FLUID := 0.06
## The 4WD's back diff filled with ordinary grease, as most run it; taken to hold like this oil (an estimate).
const GREASE := 0.0
const GREASE_LIKE := 5000.0
## And its front one swapped for a one-way: both front wheels are driven together on the power, and turn freely off it (Joe).
const ONE_WAY := -1.0
## The 1:5 2WD's holes, shims and weights, from his driver's setup sheet (Joe, 1 Jan 2027). Where each is comes from the sheet; how much each does is an
## estimate, measured from the ones ticked there, which change nothing.
## The shocks: how stiff each hole makes the spring and the damping, upright being stiffest. At the front hole 1 is the most upright, at the back hole 6.
const SHOCK_TOPS := {"front": [1.0, 0.94, 0.88], "rear": [0.96, 1.0, 1.04, 1.08, 1.12, 1.16]}
const SHOCK_LOWS := [1.0, 1.12]
## The anti-roll bars' links: further out along the arm, more of the bar.
const BAR_HOLES := {"front": [0.76, 0.88, 1.0, 1.13], "rear": [0.87, 1.0, 1.14]}
## The weights: how far forward each is from the middle (% of the wheelbase), and across it (m, right +).
const WEIGHTS := {"weightA": [45.0, 0.0], "weightB": [20.0, 0.0], "weightC": [-15.0, 0.0], "weightD": [-20.0, 0.1], "weightE": [-20.0, -0.1]}


## How far (mm) the shims and holes of its upper arms and links move each end's roll centre.
static func roll_mm(s: Dictionary) -> Array:
	return [1.3 * (float(s.shimA) - 4.0 - (float(s.shimB) + float(s.shimC)) / 2.0 + 6.0),
		2.0 * float(s.plateRear) + (2.5 if float(s.linkRear) == 2.0 else 0.0) + float({"high": 3.0, "low": -3.0}.get(s.hubRear, 0.0))]


## How much the hardness matters on each surface, and what the softest lose by getting hot and squirming (for each point
## softer than usual, squared). With little grip soft is well worth having; with a lot, the softest go off and a harder
## tyre gives little away. (Estimates.)
const SHORE_MATTERS := {"low": 1.4, "medium": 1.0, "high": 0.5}
const SOFT_FADES := {"low": 0.0, "medium": 0.0002, "high": 0.0009}
const TRACK_GRIP := {"low": 0.84, "medium": 1.0, "high": 1.14}


static func default_setup() -> Dictionary:
	return DEFAULT_SETUP.duplicate(true)


## What a setup made before the real motors has to change to: {} for nothing, or
## {"from", "to"}, its final drive ratio then and now. A ratio that's still one
## the game used to start with moves to the class's new one. Anyone's own stays,
## unless it's below the least the class can have now.
static func new_gears(value, cls: String) -> Dictionary:
	if not START_FDR.has(cls) or not value is Dictionary or not (value.get("fdr") is float or value.get("fdr") is int):
		return {}
	var was := float(value.fdr)
	for old: float in OLD_STARTS:
		if absf(was - old) <= FDR_NEAR and (cls in TOURING or old == float(DEFAULT_SETUP.fdr)):
			return {"from": old, "to": START_FDR[cls]}
	if was < least_fdr(cls) - FDR_CLOSE:
		return {"from": was, "to": least_fdr(cls)}
	return {}


## The setup a class starts with, and goes back to with the sheet's Baseline button.
static func baseline(cls: String) -> Dictionary:
	var start = TOURING_BASELINE if cls in TOURING else null
	if START_FDR.has(cls):
		start = (TOURING_BASELINE if cls in TOURING else {}).merged({"fdr": START_FDR[cls]}, true)
	var out := for_class(start, cls)
	if cls in BIG:
		out.name = "Baseline Outdoor" # (it never sees carpet)
	return out


## Fills in anything missing with defaults (like normaliseSetup).
static func normalise(value) -> Dictionary:
	var base := default_setup()
	if not (value is Dictionary):
		return base
	for key in value:
		if key in ["front", "rear", "pan", "classic", "tc5", "hatch5", "tour5", "lmp12"]:
			if value[key] is Dictionary:
				for k in value[key]:
					base[key][k] = value[key][k]
		else:
			base[key] = value[key]
	return base


## The classes (CarPhysics.SPEED_CLASSES), which each have their own setup.
const CLASSES := {"beginner": "Beginner", "club": "Novice", "pro": "Club Racer", "modified": "Modified", "frontie": "Frontie", "mtc": "MTC", "f1": "F1 Modern", "classic": "Formula Classic", "tc5": "1:5 Touring", "hatch5": "1:5 4WD Hatch", "tour5": "1:5 4WD Touring", "lmp12": "LMP12", "gt12": "GT12", "gt12evo": "GT12 Evo", "lmgt3": "LMGT3", "mini": "Mini Sport", "miniclub": "Mini Clubman"}
## Those whose car has no rear diff, and no spool.
const FRONT_DRIVE := ["frontie", "mtc"]
## Those whose car has settings that are a part of their own, and these (the flat formula
## cars and the 1:5 one).
const PAN_SHARED := ["name", "trackGrip", "punch", "steeringRate", "steeringAngle", "steeringExpo", "throttleExpo", "battery", "batteryIr"]
const PAN := {"f1": "pan", "classic": "classic", "tc5": "tc5", "hatch5": "hatch5", "tour5": "tour5", "lmp12": "lmp12", "gt12": "lmp12", "gt12evo": "lmp12", "lmgt3": "lmp12", "mini": "lmp12", "miniclub": "lmp12"}
## The 1:5 petrol cars (their classes' ids and their cars' are the same).
const BIG := ["tc5", "hatch5", "tour5"]
## ... and the four-wheel drive ones, with a belt between the ends.
const BELTED := ["hatch5", "tour5"]
## How much of their brake bias gets past the belt, which shares the work between both ends (an estimate: Joe asked for the
## setting, 2 Jan 2027). At 50 they brake as they did before they had one.
const BELT_BIAS := 0.6
## The 1:12 pan cars' balance: the F1 car's kind, on foam tyres. With a solid axle they're
## steadier off the power and drive harder on it, and turn less (as _derive_pan_car has it
## for a change of diff, measured from what each starts with). They turn in hard, and harder
## still off the power (Jon's, 29 Dec 2026, on an 18 x 8 m carpet track).
## SOLID_GRIP is the LMGT3's, set so that it steers as the GT12 does with a solid axle, wider
## tyres behind and more pull at speed: more in front and less behind, for an axle that pushes
## it straight on, and more held in its turning ("yaw"), for what that does as it lifts.
const DIFF_GRIP := {"front": 0.17, "front_on": 0.18, "front_off": 0.285, "rear": 0.02, "rear_on": 0.3, "rear_off": 0.45}
## (The LMP12 has the most grip, so the back of it needs holding more as it lifts.)
const LMP12_GRIP := {"front": 0.133, "front_on": 0.215, "front_off": 0.33, "rear": -0.028, "rear_on": 0.25, "rear_off": 0.335}
const SOLID_GRIP := {"front": 0.205, "front_on": 0.14, "front_off": 0.295, "rear": -0.03, "rear_on": 0.3, "rear_off": 0.46}
const MINI_GRIP := {"front": 0.155, "front_on": 0.27, "front_off": 0.08, "rear": 0.336, "rear_on": 0.27, "rear_off": 0.525}
## The 1:12 pan cars, which are the same kind of car and share their settings (each class
## has a setup of its own). setup: what each starts with, where that isn't the LMP12's;
## fixed: the settings its rules leave no choice of (control tyres, a fixed-timing motor).
## low: how high its weight is above its underside (m); high: its body, against a touring
## car's; down: what the air presses on each end (N at 1 m/s); grip: its balance as it starts;
## damp: its damping against the F1 car's (front, back, side to side); tuck: the push that
## folds its front tyres (Derived.tuckAt) at 35 shore and 43 mm, with no glue;
## glue: how much harder all the glue makes that (GLUE_HOLD if it isn't given: the Mini's taller sidewalls gain the most);
## coast: the drag brake (%) it's like with none set; sized: the tyres (mm, front and back) its handling was settled on, if not what it starts on.
const TWELFTHS := {
	"lmp12": {"setup": {}, "fixed": [], "grip": LMP12_GRIP, "low": 0.0125, "high": 0.6, "down": [0.012, 0.022], "damp": [0.6, 0.7, 0.5], "tuck": 5.95},
	# The GTs steer as the LMGT3 does, whose shell they have: slowing as much off the power, which is most of what
	# turns it in, and about its rear grip, as Jon found in Test mode. Before that they ran up to a quarter wider (Jon's, 2 Jan 2027).
	"gt12": {"setup": {"lmpKingpinCaster": 6.0, "lmpFrontWidth": 165.0, "lmpRearWidth": 165.0, "lmpAxleDiff": 1000.0, "lmpPinion": 38.0, "lmpFrontTyre": 40.0}, "fixed": [], "grip": DIFF_GRIP, "rear": 0.792, "low": 0.0135, "high": 0.8, "down": [0.0035, 0.006], "damp": [0.6, 0.7, 0.5], "coast": 25.0, "tuck": 2.84},
	# The Evo is on the LMGT3's tyres, wide ones at the back, with a motor and battery of its own. It starts on a diff, as GT12 drivers tend
	# to (Jon's, 2 Jan 2027). Its gears are an estimate. They give the 83 mm a turn they did on the smaller tyres it had.
	"gt12evo": {"setup": {"lmpKingpinCaster": 6.0, "lmpAxleDiff": 1000.0, "lmpPinion": 44.0, "lmpSpur": 72.0, "lmpFrontSize": 43.0, "lmpRearSize": 43.0, "lmpFrontTyre": 38.0, "lmpRearTyre": 38.0}, "fixed": ["lmpFrontTyre", "lmpRearTyre"], "grip": DIFF_GRIP, "rear": 0.792, "low": 0.013625, "high": 0.8, "down": [0.0035, 0.006], "damp": [0.6, 0.7, 0.5], "coast": 25.0, "tuck": 4.2},
	# The LMGT3 has the Mini Sport's motor, and it's the next class up for a Mini driver: on and off the power, and on the
	# brakes, it does what the Mini's does (Jon's, 31 Dec 2026). rear: its back tyres grip that much, so that it turns in as the real one does (Jon's, 1 Jan 2027). Every 1:12 starts on 10% drag brake: on 20% this one all but stopped if it was lifted in a bend (Jon's, 2 Jan 2027).
	"lmgt3": {"setup": {"lmpTiming": 30.0, "lmpPinion": 39.0, "lmpSpur": 76.0, "lmpFrontSize": 43.0, "lmpRearSize": 43.0, "lmpFrontTyre": 38.0, "lmpRearTyre": 38.0, "lmpRearBrake": 40.0, "lmpRearDrag": 10.0}, "fixed": ["lmpFrontTyre", "lmpRearTyre", "lmpTiming"], "grip": SOLID_GRIP, "rear": 0.8, "low": 0.013625, "high": 0.8, "down": [0.0035, 0.006], "damp": [0.6, 0.7, 0.5], "tuck": 4.2, "coast": 25.0},
	# The Mini: 175 mm between its axles and 161 wide, with a solid axle, no dampers (its rules ban them: its side
	# bands and springs are all there is) and a fixed-timing motor. Both classes of it handle the same: only their motors and gears
	# differ. The lip on its nose and its big wing press it down about evenly, less than the sleeker GT shells do (Jon's, 31 Dec 2026).
	# rear: how well its back tyres grip, as he drives it (1 Jan 2027).
	"mini": {"setup": {"lmpTiming": 30.0, "lmpFrontCamber": -1.0, "lmpKingpinCaster": 5.0, "lmpFrontRide": 4.0, "lmpRearRide": 4.25, "lmpFrontWidth": 160.0, "lmpRearWidth": 161.0, "lmpKingpinSpring": 2.13, "lmpCentreSpring": 2.61, "lmpBalance": 46.0,
		"lmpFrontTyre": 45.0, "lmpRearTyre": 35.0, "lmpFrontSize": 44.0, "lmpRearSize": 44.0, "lmpFrontGlue": "half", "lmpRearBrake": 40.0, "lmpRearDrag": 10.0, "lmpPinion": 22.0, "lmpSpur": 40.0},
		"fixed": ["lmpAxleDiff", "lmpTiming", "lmpCentreOil", "lmpSideOil", "lmpSidePreload", "lmpPodAngle"],
		"grip": MINI_GRIP, "rear": 0.85, "low": 0.014, "high": 0.88, "down": [0.002, 0.0035], "damp": [0.6, 0.6, 0.35], "tuck": 4.0, "glue": 0.7, "coast": 25.0,
		"sized": [46.0, 48.0]}, # (the tyres its handling was settled on: what smaller ones change is told from these),
}


## The 1:12 cars' foam tyres, by how hard they are (shore), softest first: what Contact
## sell across the classes. The GT12 Evo and LMGT3 have control tyres, 38 at both ends.
const SHORES := [28.0, 30.0, 32.0, 35.0, 37.0, 38.0, 40.0, 42.0, 45.0, 47.0, 50.0]
## The grip each millimetre less of foam gives, its sidewalls flexing less (an estimate).
const THIN_GRIP := 0.002
## What each point harder does (estimates): grip lost, and how much sharper that end is, its
## foam giving less. Measured from the tyres its class starts on.
const SHORE_GRIP := 0.012
const SHORE_BITE := 0.01
## How much of the front tyres' sidewalls is glued: they're stiffer, so they react sooner and
## fold under later, for a little less grip.
const GLUE := {"none": 0.0, "half": 0.5, "full": 1.0}
const GLUE_GRIP := 0.025
const GLUE_BITE := 0.06
const GLUE_HOLD := 0.35
## A tyre as small as this (mm) has too little foam left to fold; it all does 3 mm bigger. How
## hard that trips the car up, against what holds it down (its weight on half its track).
const FOLD_LEAST := 40.0
## The biggest tyres any of them but the Mini runs (mm): as setup_fields.json has it.
const TALLEST := 43.0
const FOLD_TRIP := 0.8


## A foam tyre's shore: the nearest there is. (They were soft, medium and hard at first.)
static func shore_of(v) -> float:
	var wanted: float = {"soft": 32.0, "hard": 38.0}.get(v, 35.0) if not (v is float or v is int) else float(v)
	var best: float = SHORES[0]
	for shore: float in SHORES:
		if absf(shore - wanted) < absf(best - wanted):
			best = shore
	return best


## Which of RUBBER a class runs on ("": foam, or the formula cars' own).
static func rubber_of(cls: String) -> String:
	if cls in BIG:
		return "big"
	return cls if cls in FRONT_DRIVE else ("" if cls in PAN else "touring")


## How hard a tyre is: its shore, or what the control tyre's taken to be.
static func hardness(kind: String, shore: float) -> float:
	return shore if shore > 0.0 else float(RUBBER[kind].get("control", 0.0))


## The nearest of those tyres there is (0: what that end, 0 front or 1 rear, starts on).
static func rubber_shore(kind: String, end: int, v) -> float:
	var shores: Array = RUBBER[kind].shores
	if not (v is float or v is int) or not is_finite(float(v)) or float(v) <= 0.0:
		return RUBBER[kind].usual[end]
	var best: float = shores[0]
	for shore: float in shores:
		if absf(shore - float(v)) < absf(best - float(v)):
			best = shore
	return best


## A tyre's grip at that end against the one it starts on, on a surface (TRACK_GRIP).
static func rubber_grip(kind: String, end: int, shore: float, grip: String) -> float:
	return _shore_grip(kind, rubber_shore(kind, end, shore), grip) / _shore_grip(kind, RUBBER[kind].usual[end], grip)


static func _shore_grip(kind: String, shore: float, grip: String) -> float:
	var harder: float = hardness(kind, shore) - RUBBER[kind].fades
	var softer := maxf(0.0, -harder)
	return exp(-RUBBER[kind].step * harder * SHORE_MATTERS[grip]) * (1.0 - SOFT_FADES[grip] * softer * softer)


## How sharply that end answers, against the tyre it starts on.
static func rubber_bite(kind: String, end: int, shore: float) -> float:
	return 1.0 + RUBBER[kind].bite * (hardness(kind, rubber_shore(kind, end, shore)) - hardness(kind, RUBBER[kind].usual[end]))


## The tyres' shores and the old word for them have to agree. shores: {setting: which end}. was: the word when they were
## chosen. If it's another now, the setup is from before there were shores, or was changed where there are none (the website,
## older versions), and has the tyres that word meant.
static func _fit_tyre(s: Dictionary, kind: String, shores: Dictionary, word: String, was: String) -> void:
	var it: Dictionary = RUBBER[kind]
	var meant := {"soft": it.soft, "medium": it.usual, "hard": it.hard}
	var changed: bool = str(s[word]) != str(s[was]) and meant.has(str(s[word]))
	var harder := 0.0
	var soft := 0.0
	var hard := 0.0
	for key: String in shores:
		var end: int = shores[key]
		s[key] = rubber_shore(kind, end, meant[s[word]][end] if changed else s[key])
		var usual := hardness(kind, it.usual[end])
		harder += hardness(kind, s[key]) - usual
		soft += it.soft[end] - usual
		hard += it.hard[end] - usual
	s[word] = "soft" if harder < soft / 2.0 else ("hard" if harder > hard / 2.0 else "medium")
	s[was] = s[word]


static func _fit_tyres(s: Dictionary, cls: String) -> void:
	var kind := rubber_of(cls)
	if kind == "big":
		_fit_tyre(s[PAN[cls]], kind, {"shoreFront": 0}, "tyreFront", "shoreFrontFor")
		_fit_tyre(s[PAN[cls]], kind, {"shoreRear": 1}, "tyreRear", "shoreRearFor")
	elif kind != "":
		if kind != "mtc": # (their four are the same)
			s.shoreRear = s.shoreFront
		_fit_tyre(s, kind, {"shoreFront": 0, "shoreRear": 1}, "tyre", "shoreFor")


## The class whose car and settings this one has: the two Minis differ only in their motors and
## the gears they start with.
static func same_as(cls: String) -> String:
	return "mini" if cls == "miniclub" else cls


## The settings a 1:12 pan car starts with.
static func twelfth_baseline(cls: String) -> Dictionary:
	var out: Dictionary = DEFAULT_SETUP.lmp12.merged(TWELFTHS[same_as(cls)].setup, true)
	if cls == "miniclub": # (a slower motor, so geared 2 teeth taller)
		out.lmpPinion = 24.0
	return out


## A control's reading (-1 to 1) with its exponential (-100 to 100 %) on it, as on a transmitter: below 0 it does less near the
## middle, above 0 more, and all the way over it always does all it did. Only what a person drives with: computer
## drivers don't have it. Keep the same as the website's expo in carSetup.ts.
static func expo(v: float, percent: float) -> float:
	var much := clampf(percent / 100.0, -1.0, 1.0)
	var a := minf(absf(v), 1.0)
	var curve := a * a * a if much < 0.0 else 1.0 - (1.0 - a) ** 3
	return signf(v) * lerpf(a, curve, absf(much))


## The settings such a class shares with the rest (an engine has no speed controller, and the formula cars no choice of battery).
static func shared(cls: String) -> Array:
	return PAN_SHARED.filter(func(key: String) -> bool: return (not cls in BIG or key != "punch") and (Battery.fades(cls) or not key in ["battery", "batteryIr"]))


## What timing alone does, for the cars with one motor and open timing.
const TIMED := {"revs": 1.0, "pull": 1.0, "fixed": false}


## The MTC's motors: revs and pull against the 21.5T at 40° (which the class's
## numbers in car_physics.gd are for). They share a class, so each has to be worth choosing (Joe, 31 Dec 2026): the 17.5T
## is quicker out of corners, the 21.5T on full timing faster down a long straight. So these aren't Hobbywing's figures, by
## which the 21.5T won everywhere: they were set by timing launches and laps, each motor on its best gears. The 17.5T leads for
## about 25 m out of a slow corner.
## Keep the same as MOTORS in the website's carSetup.ts.
const MOTORS := {
	"21.5T": {"revs": 0.95, "pull": 0.93, "fixed": false},
	"17.5T": {"revs": 1.0, "pull": 1.15, "fixed": true},
}


## What Modified can have: Hobbywing's V10 G3s, as revs and pull against the 5T that the class's numbers
## are for (from their kV and watts). There's a 3.5T too, but it's only for one cell.
const MODIFIED_MOTORS := {
	"4.5T": {"revs": 7340.0 / 6500.0, "pull": 457.0 / 443.0 * 6500.0 / 7340.0, "fixed": true},
	"5T": {"revs": 1.0, "pull": 1.0, "fixed": true},
	"5.5T": {"revs": 5900.0 / 6500.0, "pull": 426.0 / 443.0 * 6500.0 / 5900.0, "fixed": true},
	"6T": {"revs": 5500.0 / 6500.0, "pull": 415.0 / 443.0 * 6500.0 / 5500.0, "fixed": true},
	"6.5T": {"revs": 5120.0 / 6500.0, "pull": 402.0 / 443.0 * 6500.0 / 5120.0, "fixed": true},
	"7T": {"revs": 4800.0 / 6500.0, "pull": 364.0 / 443.0 * 6500.0 / 4800.0, "fixed": true},
	"7.5T": {"revs": 4420.0 / 6500.0, "pull": 346.0 / 443.0 * 6500.0 / 4420.0, "fixed": true},
	"8.5T": {"revs": 3970.0 / 6500.0, "pull": 298.0 / 443.0 * 6500.0 / 3970.0, "fixed": true},
	"10.5T": {"revs": 4500.0 / 6500.0, "pull": 260.0 / 443.0 * 6500.0 / 4500.0, "fixed": true},
}


## The Frontie's motor, a Justock G2.1, has fixed timing: motor analysers put it between 41 and 46° (Jon's,
## 31 Dec 2026). Its kV and watts are measured at that, so it's only for the sheet to show.
const FRONTIE_TIMING := 45.0


## The motors a class can choose from ({}: it has just the one).
static func motors_for(cls: String) -> Dictionary:
	return {"mtc": MOTORS, "modified": MODIFIED_MOTORS}.get(cls, {})


## [revs, pull]. Timing gives revs for pull, and past about 55° costs more than it gives.
static func motor_of(setup: Dictionary) -> Array:
	if MODIFIED_MOTORS.has(setup.motor):
		return _motor(MODIFIED_MOTORS[setup.motor], 0.0)
	return _motor(MOTORS.get(setup.motor, MOTORS["21.5T"]), float(setup.motorTiming))


static func _motor(motor: Dictionary, timing: float) -> Array:
	var more: float = 0.0 if motor.fixed else (timing - float(DEFAULT_SETUP.motorTiming)) / 10.0
	return [motor.revs * (1.0 + 0.08 * more), motor.pull * (1.0 - 0.02 * more - 0.015 * pow(maxf(0.0, more), 2.0))]


## The belt cars' gears. inside: the internal ratio, from the pulleys between the spur gear and
## the diffs; spur: the one it starts with (the touring car's and Frontie's
## are 36 and 22 teeth, 1.636364 on a real one's gear chart; the MTC's is Jon's, 30 Dec 2026; the gears are our own,
## about the size of the 85 he runs on an MTC: hardly anyone runs 110).
## Final drive ratio = spur / pinion x inside.
const GEARBOXES := {
	"beginner": {"inside": 36.0 / 22.0, "spur": 85},
	"club": {"inside": 36.0 / 22.0, "spur": 85},
	"pro": {"inside": 36.0 / 22.0, "spur": 85},
	"modified": {"inside": 36.0 / 22.0, "spur": 85},
	"frontie": {"inside": 36.0 / 22.0, "spur": 84},
	"mtc": {"inside": 1.636, "spur": 84},
}
## The MTC's wheelbases (mm; Jon's, 30 Dec 2026). What it handles like is measured at 225.
const MTC_BASES := [210.0, 225.0, 237.0]


## The one nearest to that.
static func mtc_base(v) -> float:
	var best: float = DEFAULT_SETUP.mtcBase
	if (v is float or v is int) and is_finite(float(v)):
		for base: float in MTC_BASES:
			if absf(base - float(v)) < absf(best - float(v)):
				best = base
	return best


## The fewest and most teeth (as setup_fields.json has them), and the ratios they may make.
const PINIONS := [18, 45]
const SPURS := [70, 100]
const FDRS := [3.5, 9.0]
## The lowest the rules let some have: the BRCA's for the Frontie, and a little under CWIC's 4.81 for the MTC (Jon's, 31 Dec 2026).
const LEAST_FDR := {"frontie": 4.5, "mtc": 4.5}
## The F1 Modern's, which has no pulleys: its ratio (2 to 4) is spur / pinion.
const F1_PINIONS := [23, 38]
const F1_SPURS := [76, 92]
## Two final drive ratios this close are the same one, to the two places the sheet shows.
const FDR_CLOSE := 0.005
## Finding gears for a ratio, this close will do if they're nearer the usual size (0.3% of the speed).
const FDR_NEAR := 0.015


static func least_fdr(cls: String) -> float:
	return float(LEAST_FDR.get(cls, FDRS[0]))


## The final drive ratio a class's gears make.
static func geared(pinion: float, spur: float, cls: String) -> float:
	return spur / pinion * float(GEARBOXES[cls].inside)


## The gears and the ratio have to agree. "fdr" is what the car drives by, and all that the website,
## older versions and older setups have: gears that don't make it are changed for the nearest that do.
static func _fit_gears(s: Dictionary, cls: String) -> void:
	if cls == "f1":
		_fit(s.pan, "panPinion", "panSpur", "ratio", 1.0, F1_PINIONS, F1_SPURS, DEFAULT_SETUP.pan.panSpur)
	if not GEARBOXES.has(cls):
		s.gearPinion = DEFAULT_SETUP.gearPinion
		s.gearSpur = DEFAULT_SETUP.gearSpur
		return
	s.fdr = maxf(float(s.fdr), least_fdr(cls))
	_fit(s, "gearPinion", "gearSpur", "fdr", GEARBOXES[cls].inside, PINIONS, SPURS, GEARBOXES[cls].spur, FDR_NEAR, least_fdr(cls))


## pinion, spur, ratio: what they're called in s. usual: the spur it starts with.
static func _fit(s: Dictionary, pinion: String, spur: String, ratio: String, inside: float, pinions: Array, spurs: Array, usual: float, near := FDR_CLOSE, least := 0.0) -> void:
	var wanted := float(s[ratio])
	if _teeth(s[pinion], pinions) and _teeth(s[spur], spurs) and absf(float(s[spur]) / float(s[pinion]) * inside - wanted) <= FDR_CLOSE:
		return
	var best := INF
	for big: int in range(spurs[0], spurs[1] + 1):
		for small: int in range(pinions[0], pinions[1] + 1):
			# (of those that make it, the spur nearest its usual one)
			var off := absf(float(big) / float(small) * inside - wanted)
			if float(big) / float(small) * inside < least - FDR_CLOSE:
				continue
			var score := (0.0 if off <= near else off * 1000.0) + absf(big - usual) * 0.001 + off * 0.01
			if score < best:
				best = score
				s[pinion] = float(small)
				s[spur] = float(big)
	var made := float(s[spur]) / float(s[pinion]) * inside
	if absf(made - wanted) > FDR_CLOSE:
		s[ratio] = made


static func _teeth(v, between: Array) -> bool:
	return (v is float or v is int) and float(v) >= between[0] and float(v) <= between[1]


## A setup as that class can have it; its "car" says which. The front-wheel drive
## cars have no rear diff, and their rules don't allow a spool.
static func for_class(value, cls: String) -> Dictionary:
	var s := normalise(value)
	if cls in PAN:
		var own := default_setup()
		own[PAN[cls]] = s[PAN[cls]]
		if same_as(cls) in TWELFTHS:
			var its := twelfth_baseline(cls)
			if value is Dictionary and value.get("lmp12") is Dictionary:
				for key: String in value.lmp12:
					if its.has(key) and not key in TWELFTHS[same_as(cls)].fixed:
						its[key] = shore_of(value.lmp12[key]) if key in ["lmpFrontTyre", "lmpRearTyre"] else value.lmp12[key]
			if same_as(cls) != "mini": # (a setup from before they were kept to this)
				for key: String in ["lmpFrontSize", "lmpRearSize"]:
					its[key] = minf(float(its[key]), TALLEST)
			own.lmp12 = its
		for key: String in shared(cls):
			own[key] = s[key]
		s = own
	else:
		for part: String in PAN.values():
			s[part] = DEFAULT_SETUP[part].duplicate()
	s.car = cls
	if cls in FRONT_DRIVE:
		s.frontAxle = "gearDiff"
		s.rearDiffOil = DEFAULT_SETUP.rearDiffOil
	if cls in BIG:
		if value is Dictionary and value.get(cls) is Dictionary and not value[cls].has("tread"):
			s[cls].erase("tread") # (from before there were two kinds: see modern_big)
		modern_big(s[cls], cls)
		if not TREADS.has(str(s[cls].get("tread"))):
			s[cls].tread = "slick"
		if cls == "tc5":
			if not DIFF_LOCKS.has(str(s.tc5.diffPads)):
				s.tc5.diffPads = "medium"
			s.tc5.diffRamp = clampf(roundf(float(s.tc5.diffRamp)), 1.0, DIFF_LOCKS[s.tc5.diffPads].size())
	s.mtcBase = mtc_base(s.mtcBase) if cls == "mtc" else DEFAULT_SETUP.mtcBase
	_fit_gears(s, cls)
	_fit_tyres(s, cls)
	if not motors_for(cls).has(s.motor):
		s.motor = "5T" if cls == "modified" else DEFAULT_SETUP.motor
	var own_timing: bool = cls == "mtc" and not MOTORS[s.motor].fixed and (s.motorTiming is float or s.motorTiming is int)
	s.motorTiming = clampf(float(s.motorTiming), 0.0, 60.0) if own_timing else (FRONTIE_TIMING if cls == "frontie" else DEFAULT_SETUP.motorTiming)
	var pack := Battery.fitted(cls, s.battery, s.batteryIr)
	s.battery = pack[0]
	s.batteryIr = pack[1]
	# (setups from before it could be set have the car's usual angle)
	if not (s.steeringAngle is float or s.steeringAngle is int) or not is_finite(float(s.steeringAngle)) or float(s.steeringAngle) <= 0.0:
		s.steeringAngle = steering_angle(cls)
	return s


## How far a class's front wheels usually turn (degrees).
static func steering_angle(cls: String) -> float:
	var car := same_as(cls) if same_as(cls) in CarFeel.CARS else ("fwd" if cls == "frontie" else "tc")
	return snappedf(rad_to_deg(CarFeel.standard(car).max_steer), 0.1)


## A setup as a race meeting's rules let it be raced (race_event.gd's limits):
## the sheet itself isn't changed. The website's heldTo is the same.
static func held_to(setup: Dictionary, cls: String, limits: Dictionary) -> Dictionary:
	var least = limits.get("minFdr")
	if (least is float or least is int) and not cls in PAN and float(setup.fdr) < float(least) - FDR_CLOSE:
		setup = setup.duplicate(true)
		setup.fdr = float(least)
	if cls == "classic" and limits.get("tyres") in ["foam", "rubber"] and setup.classic.tyreKind != limits.tyres:
		setup = setup.duplicate(true)
		setup.classic.tyreKind = limits.tyres
	return setup


## Every class at the baseline.
## A class's car as it comes, worked out once (for a replay's sound).
static var _baseline_parts := {}


static func baseline_part(cls: String) -> Derived:
	if not _baseline_parts.has(cls):
		_baseline_parts[cls] = derive_all(baselines())[cls].of(cls)
	return _baseline_parts[cls]


static func baselines() -> Dictionary:
	var out := {}
	for cls: String in CLASSES:
		out[cls] = baseline(cls)
	return out


## Whether a saved setup can be for that class. Those from before each class had
## its own don't say, so they can be for any (with a spool, only the 4WD ones;
## never the formula cars or the 1:5 ones, whose settings are their own).
static func suits(saved: Dictionary, cls: String) -> bool:
	if CLASSES.has(saved.get("car")):
		return saved.car == cls
	return not cls in PAN and (not cls in FRONT_DRIVE or saved.get("frontAxle") != "spool")


## A setting (data/setup_fields.json) as that class's car has it: some have other choices (its "own" part).
static func field_for(field: Dictionary, cls: String) -> Dictionary:
	return field.merged(field.own[same_as(cls)], true) if field.has("own") and field.own.has(same_as(cls)) else field


## Where a setting (data/setup_fields.json) is kept in a setup: "" is the top.
static func parts(field: Dictionary) -> Array:
	for part: String in PAN.values():
		if field.get(part, false):
			return [part]
	return ["front", "rear"] if field.get("axle", false) else [""]


## The final drive ratio, as a touring car's (the formula cars have no belt or
## gearbox between, so their own numbers are about half).
static func ratio_of(setup: Dictionary, cls: String) -> float:
	if cls == "tc5":
		return tc5_ratio(setup.tc5)
	if cls in BELTED:
		return belt_ratio(setup[cls])
	if same_as(cls) in TWELFTHS:
		return 2.0 * lmp12_ratio(setup.lmp12)
	if cls == "classic":
		return float(DEFAULT_SETUP.fdr) * float(DEFAULT_SETUP.classic.pinion) / float(setup.classic.pinion)
	if cls in PAN:
		return float(DEFAULT_SETUP.fdr) * float(setup.pan.ratio) / float(DEFAULT_SETUP.pan.ratio)
	return float(setup.fdr)


## A 1:12 pan car's gearing, spur over pinion, as it would be on its standard rear tyres
## (smaller ones gear it down). How far it goes for a turn of its motor is lmp12_rollout.
static func lmp12_ratio(s: Dictionary) -> float:
	return float(s.lmpSpur) / float(s.lmpPinion) * float(DEFAULT_SETUP.lmp12.lmpRearSize) / float(s.lmpRearSize)


## The ratio of a car with no pulleys, as its own drivers would say it: spur / pinion.
static func plain_ratio(setup: Dictionary, cls: String) -> float:
	if cls == "f1":
		return float(setup.pan.ratio)
	if cls == "classic":
		return CLASSIC_SPUR / float(setup.classic.pinion)
	return float(setup.lmp12.lmpSpur) / float(setup.lmp12.lmpPinion)


## mm a turn of the motor: 66.9 as the LMP12 comes.
static func lmp12_rollout(s: Dictionary) -> float:
	return PI * float(s.lmpRearSize) * float(s.lmpPinion) / float(s.lmpSpur)


## The same for any car with no belts: the 1:12s and the two formula cars. mm a turn of the motor.
static func rollout_of(setup: Dictionary, cls: String) -> float:
	match cls:
		"f1":
			return TAU * 1000.0 * float(CARS.f1.wheel_back) / float(setup.pan.ratio)
		"classic":
			return TAU * 1000.0 * float(CARS.classic.wheel) * float(setup.classic.pinion) / CLASSIC_SPUR
	return lmp12_rollout(setup.lmp12) if same_as(cls) in TWELFTHS else 0.0


## The Formula Classic's spur gear, which doesn't change.
const CLASSIC_SPUR := 93.0


## The 1:5 car's two pairs of gears, engine to wheels.
static func tc5_ratio(s: Dictionary) -> float:
	return 63.0 / float(s.firstGear) * 72.0 / float(s.secondGear)


## The four-wheel drive ones' (only the first pinion changes).
static func belt_ratio(s: Dictionary) -> float:
	return 40.0 / float(s.firstGear) * 48.0 / 15.0


static func log10(v: float) -> float:
	return log(v) / log(10.0)


## The same for a 1:5 car's, whose front one goes up to 2 million: past 63,000 each step tightens it less.
static func big_lock(cst: float) -> float:
	var oil := GREASE_LIKE if cst == GREASE else cst
	var lock := (log10(maxf(100.0, oil)) - 2.7) / 2.6
	return maxf(0.02, lock) if lock < 0.8 else minf(0.98, 0.8 + (log10(oil) - 4.78) * 0.12)


## Brings a 1:5 car's settings from before 1 Jan 2027 up to date, so that it drives as it did (as near as there's a setting for). Its shock oil
## went from 200 to 1,000; it was for a smaller shock. before: what comes before each key ("tc5." in a test report).
static func modern_big(s: Dictionary, car: String, before := "") -> void:
	for end: Array in [["oilFront", 500.0], ["oilRear", 450.0]]:
		var v = s.get(before + end[0])
		if not (v is float or v is int) or not is_finite(float(v)):
			continue
		# (1,000 is a setting now too: only a whole setup, which has its kind of tyre if it's a new one, says which it is)
		if float(v) < 1000.0 or (float(v) == 1000.0 and before == "" and not s.has("tread")):
			s[before + end[0]] = clampf(snappedf(float(v) * 3000.0 / end[1], 500.0), 1000.0, 8000.0)
	for key: String in ["shoreFront", "shoreRear"]:
		if _same_number(s.get(before + key), 50.0): # (there's no 50 now)
			s[before + key] = 46.0
	var camber = s.get(before + "camberFront")
	if camber is float or camber is int:
		s[before + "camberFront"] = clampf(float(camber), -2.0, 2.0)
	if car == "tc5" and str(s.get(before + "diffPads")) == "high":
		s[before + "diffPads"] = "medium"
		s[before + "diffRamp"] = 3.0
	if car == "tc5":
		_modern_holes(s, before)
	if car in BELTED:
		s.erase(before + "clutchShoes") # (two plain shoes)


## The 2WD's settings from before it had its real holes, shims and weights: the nearest to what they did.
static func _modern_holes(s: Dictionary, before: String) -> void:
	var was := {}
	for key: String in ["shockFront", "shockRear", "rollFront", "rollRear", "ballastFront", "ballastRear"]:
		if s.has(before + key):
			was[key] = s[before + key]
			s.erase(before + key)
	var now := {}
	match str(was.get("shockFront")):
		"upright": now.shockLowFront = 2.0
		"inclined": now.shockTopFront = 3.0
	match str(was.get("shockRear")):
		"upright": now.shockTopRear = 5.0
		"inclined": now.shockTopRear = 1.0
	var n := func(key: String, usual: float) -> float: return float(was[key]) if was.get(key) is float or was.get(key) is int else usual
	var roll: float = n.call("rollFront", 1.0)
	if roll != 1.0:
		now.shimA = 3.0 if roll < 1.0 else 6.0
	if roll > 2.0:
		now.shimB = 4.0 if roll < 3.0 else 3.0
		now.shimC = now.shimB
	roll = n.call("rollRear", 1.0)
	if roll < 1.0:
		now.hubRear = "low"
	elif roll > 1.0:
		now.plateRear = 1.0 if roll < 2.0 or roll == 2.5 else 2.0
		if roll > 2.0:
			now.hubRear = "high"
	if was.has("ballastFront"):
		now.weightA = clampf(snappedf(n.call("ballastFront", 0.0), 50.0), 0.0, 300.0)
	if was.has("ballastRear"): # (half on each side)
		now.weightD = clampf(ceilf(n.call("ballastRear", 0.0) / 100.0) * 50.0, 0.0, 150.0)
		now.weightE = now.weightD
	for key: String in now:
		s[before + key] = now[key]
	for each: Array in [["barFront", [5.5, 6.0]], ["barRear", [3.5, 4.0, 4.5]], ["casterFront", [6.0, 8.0, 10.0]]]: # (the ones there really are)
		var v = s.get(before + each[0])
		if (v is float or v is int) and is_finite(float(v)):
			var best: float = each[1][0]
			for real: float in each[1]:
				if absf(real - float(v)) < absf(best - float(v)):
					best = real
			s[before + each[0]] = best


static func _same_number(v, to: float) -> bool:
	return (v is float or v is int) and float(v) == to


## Diff oil → locking (0 open … 1 locked), log scale.
static func diff_lock(cst: float) -> float:
	return minf(0.9, maxf(0.02, (log10(maxf(100.0, cst)) - 2.7) / 2.6))


static func droop_of(axle: Dictionary) -> float:
	return maxf(0.2, 12.0 - float(axle.rideHeight) - float(axle.downstop))


static func damping(axle: Dictionary) -> float:
	return (float(axle.shockOil) / 450.0) * pow(4.0 / float(axle.pistonHoles), 1.5) * float(SHOCK_POSITION_RATE[axle.shockPosition])


static func _sum(list: Array) -> float:
	var s := 0.0
	for v in list:
		s += v
	return s


static func _clamp_grip(v: float) -> float:
	return minf(1.25, maxf(0.75, 1.0 + v))


## The front-wheel drive car carries its motor and gearbox in the nose: this
## much more of its weight (%) is on the front wheels.
const FWD_FRONT_WEIGHT := 11.0
## What a touring car's front tyres lose on the power besides the weight coming off them and the pull they do, which step_car works
## out for itself. It was 12%, which counted much of that twice, and pushed it wide out of corners (Joe, 1 Jan 2027).
const TC_FRONT_ON := -0.04
## How much more the back of a touring car holds off the power (lifting and braking), so
## it goes in straight: the frontie's and the others' are their own.
const TC_REAR_OFF := 0.1
## How the cars differ. length: wheelbase (m); nose: extra weight on the front
## (%); narrower: than the setup sheet's touring car (mm); wheel and tyre: the
## wheels' radius and width (m); long, wide and ahead: see Derived; grip, bite
## and yaw: its tyres and how it settles, against the touring car's; punch: how much
## quicker its power comes in; wheel_back: its back wheels' radius, if not the same. For the
## computer drivers, brake: the hardest they plan to (m/s²); pedal: and press; indoors:
## the grip they count on in the hall, where using all of it had them in the barriers.
const CARS := {
	"tc": {"length": NOMINAL_LENGTH, "nose": 0.0, "narrower": 0.0, "wheel": 0.032, "tyre": TYRE_WIDTH, "long": 1.0, "wide": 1.0, "ahead": 0.0, "grip": 1.0, "bite": 1.0, "yaw": 1.0},
	"fwd": {"length": NOMINAL_LENGTH, "nose": FWD_FRONT_WEIGHT, "narrower": 0.0, "wheel": 0.032, "tyre": TYRE_WIDTH, "long": 1.0, "wide": 1.0, "ahead": 0.0, "grip": 1.06, "bite": 1.0, "yaw": 1.0, "punch": 3.0, "indoors": 1.0},
	"mtc": {"length": 0.225, "nose": FWD_FRONT_WEIGHT, "narrower": 25.0, "wheel": 0.0273, "tyre": 0.0242, "long": 0.88, "wide": 0.91, "ahead": 0.0215, "grip": 0.94, "bite": 0.92, "yaw": 0.75},
	"f1": {"length": 0.26, "nose": -7.0, "narrower": -2.0, "wheel": 0.0295, "wheel_back": 0.031, "tyre": 0.036, "long": 1.08, "wide": 1.0, "ahead": 0.018, "grip": 1.104, "bite": 0.95, "yaw": 1.1, "punch": 3.0, "brake": 5.5, "pedal": 0.5, "indoors": 0.96},
	"classic": {"length": NOMINAL_LENGTH, "nose": -7.0, "narrower": -4.0, "wheel": 0.0275, "tyre": 0.035, "long": 1.06, "wide": 1.0, "ahead": 0.012, "grip": 1.023, "bite": 0.9, "yaw": 1.05, "punch": 2.4, "brake": 5.0, "pedal": 0.48, "indoors": 0.93},
	"tc5": {"length": 0.52, "nose": -3.0, "narrower": 0.0, "wheel": 0.0635, "tyre": 0.064, "long": 2.15, "wide": 2.1, "ahead": 0.0, "grip": 0.78, "bite": 0.9, "yaw": 0.8, "brake": 7.0, "pedal": 0.7},
	"hatch5": {"length": 0.51, "nose": -2.0, "narrower": 0.0, "wheel": 0.0635, "tyre": 0.064, "long": 1.92, "wide": 2.1, "ahead": 0.0187, "grip": 0.78, "bite": 0.9, "yaw": 0.8, "brake": 7.0, "pedal": 0.7},
	"tour5": {"length": 0.53, "nose": -2.0, "narrower": 0.0, "wheel": 0.0635, "tyre": 0.064, "long": 2.17, "wide": 2.1, "ahead": 0.017, "grip": 0.78, "bite": 0.9, "yaw": 0.8, "brake": 7.0, "pedal": 0.7},
	"lmp12": {"length": 0.2, "nose": -5.0, "narrower": 16.0, "wheel": 0.02025, "wheel_back": 0.02075, "tyre": 0.026, "tyre_back": 0.039, "long": 0.79, "wide": 0.9, "ahead": 0.0025, "grip": 2.253, "bite": 1.747, "yaw": 12.19, "punch": 3.0, "brake": 8.5, "pedal": 0.43, "indoors": 1.3},
	"gt12": {"length": 0.2, "nose": -5.0, "narrower": 16.0, "wheel": 0.02025, "wheel_back": 0.02075, "tyre": 0.026, "long": 0.84, "wide": 0.9, "ahead": 0.001, "grip": 1.68, "bite": 1.648, "yaw": 8.64, "punch": 3.0, "brake": 6.5, "pedal": 0.43, "indoors": 1.25},
	"gt12evo": {"length": 0.2, "nose": -5.0, "narrower": 16.0, "wheel": 0.0215, "tyre": 0.026, "tyre_back": 0.039, "long": 0.84, "wide": 0.9, "ahead": 0.001, "grip": 1.68, "bite": 1.648, "yaw": 7.824, "punch": 3.0, "brake": 6.5, "pedal": 0.43, "indoors": 1.25},
	"lmgt3": {"length": 0.2, "nose": -5.0, "narrower": 16.0, "wheel": 0.0215, "tyre": 0.026, "tyre_back": 0.039, "long": 0.84, "wide": 0.9, "ahead": 0.001, "grip": 1.737, "bite": 1.648, "yaw": 9.96, "punch": 3.0, "brake": 6.5, "pedal": 0.43, "indoors": 1.25},
	"mini": {"length": 0.175, "nose": -4.0, "narrower": 27.0, "wheel": 0.022, "wheel_back": 0.022, "tyre": 0.024, "long": 0.71, "wide": 0.85, "ahead": 0.004, "grip": 1.948, "bite": 1.947, "yaw": 5.0, "punch": 3.0, "brake": 6.5, "pedal": 0.43, "feather": true, "indoors": 1.03},
}
const FWD_GRIP := {"front": 0.0, "front_on": -0.2, "front_off": 0.08, "rear": 0.03, "rear_on": 0.04, "rear_off": 0.0}
const FWD_REAR_OFF := 0.035 # the frontie's own (the MTC keeps the one above)
## The F1 car. The kingpin springs hold nearly all its roll, so its front tyres
## lose most to leaning: they're the grippier for it. Its one brake is the
## motor, on the back wheels: full strength is more than they can hold.
const F1_GRIP := {"front": 0.06, "front_on": -0.045, "front_off": -0.045, "rear": 0.06, "rear_on": 0.05, "rear_off": 0.08}
const F1_BRAKES := 18.0 # m/s², at 100%
## The rest of its feel: its back tyres' hold, how sharp each end is, and its drag brake (m/s², at 100%).
const F1_FEEL := {"rear": 1.04, "front_bite": 117.6, "rear_bite": 94.0, "drag": 9.6}
## The 1:12 pan cars', which are worked out the same way (_derive_twelfth).
const TWELFTH_FEEL := {"rear": 1.0, "front_bite": 112.0, "rear_bite": 100.0, "drag": 18.0}
## What each 1% more drag brake takes from the back's hold off the power: it's on the back wheels
## alone, so it's what turns the car in on a lift (Jon's, 29 Dec 2026).
const DRAG_TURN := 0.0006
const TWELFTH_BRAKES := 30.0
const TWELFTH_BRAKE_HOLD := 0.3 # what their back tyres gain on the brakes, or they'd spin
## The Formula Classic: the same kind of car, a little looser and lazier.
const CLASSIC_BRAKES := 16.0
const CLASSIC_GRIP := {"front": 0.05, "front_on": -0.1, "front_off": -0.07, "rear": 0.06, "rear_on": 0.03, "rear_off": 0.07}
## The 1:5 car: rear-wheel drive on wide rear tyres, with a brake on every wheel.
# front_by, rear_by: what its two test drivers added to every tyre (28 Dec 2026). Without it, it spun under
# power and locked its front wheels.
const TC5_GRIP := {"front_by": 1.21, "rear_by": 1.25, "front": 0.0, "front_on": -0.08, "front_off": -0.03, "rear": 0.05, "rear_on": 0.04, "rear_off": 0.06}
const TC5_BRAKES := 22.0 # m/s², both ends together, at 100%
## The 1:5 four-wheel drive cars, on the same tyres. All four pull, so the front pushes wide a
## little more on the power and the back steps out less.
const BELT_GRIP := {"front_by": 1.21, "rear_by": 1.25, "front": 0.0, "front_on": -0.08, "front_off": -0.03, "rear": 0.04, "rear_on": 0.03, "rear_off": 0.08}
## What the four-wheel drive ones' plastic parts give (Joe, 1 Jan 2027: simpler cars with a lot more plastic, which lean more and flex). The amounts
## are estimates. spring, bar: how much of their stiffness gets to the wheels; bite: how sharply the tyres are turned.
const FLEX := {"spring": 0.7, "bar": 0.4, "bite": 0.93}
## And how far their two-shoe clutch pulls the engine's revs down as it first bites (a share of them, at a standstill: an estimate).
const BOGS := 0.5
## How the three are built. high and reach: see Derived; low: how high its weight is with no
## ride height (m); track: front and rear (m); down: what the air presses on each end.
const BIG_BUILT := {
	"tc5": {"high": 2.2, "reach": 0.55, "low": 0.037, "track": [0.33, 0.322], "down": [0.011, 0.022]},
	"hatch5": {"high": 2.45, "reach": 0.52, "low": 0.039, "track": [0.33, 0.33], "down": [0.007, 0.017]},
	"tour5": {"high": 2.3, "reach": 0.56, "low": 0.037, "track": [0.33, 0.33], "down": [0.01, 0.02]},
}


## tuned: Test mode's sliders, {"tc": {key: value}, "fwd": {...}, "mtc": {...}, "f1": {...}, "classic": {...}, "tc5": {...}, "hatch5": {...}, "tour5": {...}, "lmp12": {...} and so on} (see CarFeel).
static func derive(setup: Dictionary, tuned := {}) -> Derived:
	var out := _derive(setup, "tc")
	out.pro = _derive(setup, "tc")
	CarFeel.apply(out.pro, CarFeel.PRO, "tc")
	out.fwd = _derive(setup, "fwd")
	out.mtc = _derive(setup, "mtc")
	out.f1 = _derive_pan(setup)
	out.classic = _derive_classic(setup)
	out.tc5 = _derive_big(setup, "tc5")
	out.hatch5 = _derive_big(setup, "hatch5")
	out.tour5 = _derive_big(setup, "tour5")
	out.lmp12 = _derive_twelfth(setup, "lmp12")
	out.gt12 = _derive_twelfth(setup, "gt12")
	out.gt12evo = _derive_twelfth(setup, "gt12evo")
	out.lmgt3 = _derive_twelfth(setup, "lmgt3")
	out.mini = _derive_twelfth(setup, "mini")
	for car: String in CarFeel.CARS:
		CarFeel.apply(out.of(car), tuned.get(car, {}), car)
		if float(setup.steeringAngle) > 0.0:
			out.of(car).steerLock = deg_to_rad(float(setup.steeringAngle)) / CarFeel.standard(car).max_steer
			if absf(out.of(car).steerLock - 1.0) < 1e-6:
				out.of(car).steerLock = 1.0
	var cls := str(setup.get("car", ""))
	if Battery.fades(cls):
		for car: String in CarFeel.CARS:
			var part := out.of(car)
			var was: float = part.feel.mass
			var by := Battery.carried(cls, float(setup.get("battery", 0.0)), was, part.h)
			part.h += by[1]
			if by[0] <= 0.0:
				continue
			# A heavier battery: the same motor and brakes have more to move, and the same tyres more to hold.
			part.feel = CarFeel.make(tuned.get(car, {}).merged({"mass": was + by[0]}, true), car)
			part.feel.tyres_for = was
			var slower: float = was / (was + by[0])
			part.driveFactor *= slower
			part.brakeDecel *= slower
			part.dragDecel *= slower
	return out


## What each class drives with: {class: Derived}.
static func derive_all(setups: Dictionary, tuned := {}) -> Dictionary:
	var out := {}
	for cls: String in CLASSES:
		out[cls] = derive(setups[cls], tuned)
	return out


static func _derive(setup: Dictionary, car: String) -> Derived:
	var fwd := car in ["fwd", "mtc"]
	var size: Dictionary = CARS[car]
	var s := setup
	var d := DEFAULT_SETUP
	var out := Derived.new()
	var front: Dictionary = s.front
	var rear: Dictionary = s.rear

	# --- Physical core -------------------------------------------------------
	# (all of the MTC is longer or shorter: its weight and body stay as far along it)
	var base := mtc_base(s.get("mtcBase")) / 1000.0 if car == "mtc" else float(size.length)
	var longer := base / float(size.length)
	var L := base + (float(front.axleShim) + float(rear.axleShim)) / 1000.0
	# The CG stays put in the chassis; ballast sets where it is.
	var front_weight := float(s.frontWeight) + float(size.nose)
	var a := base * (1.0 - front_weight / 100.0) + float(front.axleShim) / 1000.0
	var b := L - a
	var ride_avg := (float(front.rideHeight) + float(rear.rideHeight)) / 2.0
	var h := 0.0165 + ride_avg / 1000.0
	var tf := (float(front.trackWidth) - float(size.narrower)) / 1000.0 - float(size.tyre)
	var tr := (float(rear.trackWidth) - float(size.narrower)) / 1000.0 - float(size.tyre)
	var hrf := 0.004 + (float(front.rollCentre) - 1.0) * 0.0025 + (float(front.rideHeight) - 5.0) / 1000.0
	var hrr := 0.006 + (float(rear.rollCentre) - 1.0) * 0.0025 + (float(rear.rideHeight) - 5.0) / 1000.0
	var spring_roll := func(axle: Dictionary, t: float) -> float:
		return 1.7 * (float(axle.spring) / 2.6) * float(SHOCK_POSITION_RATE[axle.shockPosition]) * pow(t / 0.162, 2.0)
	var bar_roll := func(axle: Dictionary) -> float:
		return 1.3 * pow(float(axle.antiRollBar) / 1.2, 4.0) if float(axle.antiRollBar) > 0.0 else 0.0
	out.kRollF = spring_roll.call(front, tf) + bar_roll.call(front)
	out.kRollR = spring_roll.call(rear, tr) + bar_roll.call(rear)
	out.cRollF = 0.07 * damping(front)
	out.cRollR = 0.07 * damping(rear)
	var spring_avg := (float(front.spring) * float(SHOCK_POSITION_RATE[front.shockPosition]) + float(rear.spring) * float(SHOCK_POSITION_RATE[rear.shockPosition])) / 2.0
	out.kPitch = 13.0 * (spring_avg / 2.5)
	out.cPitch = 0.4 * ((damping(front) + damping(rear)) / 2.0)
	var droop_f := droop_of(front)
	var droop_r := droop_of(rear)
	# Nose-up travel is limited by front droop and rear bottoming; nose-down by
	# rear droop and front bottoming.
	out.pitchUpMax = minf(droop_f / 1000.0 / a, maxf(0.5, float(rear.rideHeight) - 1.5) / 1000.0 / b)
	out.pitchDownMax = minf(droop_r / 1000.0 / b, maxf(0.5, float(front.rideHeight) - 1.5) / 1000.0 / a)
	out.shift = -base * float(size.nose) / 100.0 if car != "tc" else 0.0
	out.wheel = size.wheel
	out.wheel_back = size.get("wheel_back", size.wheel)
	out.tyre = size.tyre
	out.long = float(size.long) * longer
	out.wide = size.wide
	out.ahead = float(size.ahead) * longer
	out.L = L
	out.a = a
	out.b = b
	out.h = h
	out.tf = tf
	out.tr = tr
	out.hrf = hrf
	out.hrr = hrr

	# --- Handling modifiers (fractions, relative to the default setup) ------
	var f_mid: Array = []
	var f_on: Array = []
	var f_off: Array = []
	var r_mid: Array = []
	var r_on: Array = []
	var r_off: Array = []
	var response := 0.0
	var yaw := 0.0
	var dfront: Dictionary = d.front
	var drear: Dictionary = d.rear

	# A longer car is lazier to turn in and settles sooner (an estimate, per 10 mm).
	var d_long := (base - float(size.length)) * 100.0
	response -= 0.06 * d_long
	yaw += 0.1 * d_long

	# Droop (downstops and ride height).
	var d_droop_f := droop_of(front) - droop_of(dfront)
	var d_droop_r := droop_of(rear) - droop_of(drear)
	f_on.append(0.035 * d_droop_f)
	f_off.append(-0.035 * d_droop_f)
	response -= 0.03 * d_droop_f
	r_on.append(-0.03 * d_droop_r)
	r_off.append(-0.03 * d_droop_r)

	# Ride height: lower = quicker; rake (front lower than rear) = more turn-in.
	var d_ride := (float(front.rideHeight) + float(rear.rideHeight) - float(dfront.rideHeight) - float(drear.rideHeight)) / 2.0
	response -= 0.04 * d_ride
	f_mid.append(-0.02 * d_ride)
	r_mid.append(-0.02 * d_ride)
	var d_rake := float(rear.rideHeight) - float(front.rideHeight) - (float(drear.rideHeight) - float(dfront.rideHeight))
	f_mid.append(0.02 * d_rake)
	r_on.append(-0.025 * d_rake)

	# Springs (the roll stiffness split itself is physical).
	var d_spring_f := float(front.spring) - float(dfront.spring)
	var d_spring_r := float(rear.spring) - float(drear.spring)
	f_on.append(0.08 * d_spring_f)
	response += 0.15 * d_spring_f
	r_on.append(0.05 * d_spring_r)
	response += 0.05 * d_spring_r

	# Damping: harder = less grip, quicker; softer = more grip.
	var d_damp_f := damping(front) - damping(dfront)
	var d_damp_r := damping(rear) - damping(drear)
	f_mid.append(-0.04 * d_damp_f)
	r_mid.append(-0.04 * d_damp_r)
	response += 0.05 * (d_damp_f + d_damp_r)
	yaw += 0.15 * (d_damp_f + d_damp_r)

	# Shock position.
	var pos := func(p: String) -> float:
		return 1.0 if p == "upright" else (-1.0 if p == "inclined" else 0.0)
	var d_pos_f: float = pos.call(front.shockPosition) - pos.call(dfront.shockPosition)
	var d_pos_r: float = pos.call(rear.shockPosition) - pos.call(drear.shockPosition)
	f_on.append(0.07 * d_pos_f)
	f_mid.append(-0.02 * d_pos_f)
	r_mid.append(0.025 * d_pos_r)

	# Track width: wider front = less steering (scrub); wider rear = more stable.
	var d_track_f := float(front.trackWidth) - float(dfront.trackWidth)
	var d_track_r := float(rear.trackWidth) - float(drear.trackWidth)
	f_mid.append(-0.012 * d_track_f)
	response -= 0.02 * d_track_f
	r_mid.append(0.01 * d_track_r)

	# Caster.
	var d_caster := float(s.caster) - float(d.caster)
	f_off.append(-0.02 * d_caster)
	f_on.append(0.015 * d_caster)
	yaw += 0.06 * d_caster

	# Toe.
	var d_toe_f := float(front.toe) - float(dfront.toe)
	var d_toe_r := float(rear.toe) - float(drear.toe)
	f_off.append(-0.03 * d_toe_f)
	response -= 0.06 * d_toe_f
	yaw += 0.08 * d_toe_f
	r_mid.append(0.03 * d_toe_r)
	yaw += 0.05 * d_toe_r

	# Anti-dive / anti-squat.
	var d_anti_dive := float(front.antiGeometry) - float(dfront.antiGeometry)
	var d_anti_squat := float(rear.antiGeometry) - float(drear.antiGeometry)
	f_off.append(-0.015 * d_anti_dive)
	response += 0.02 * d_anti_dive
	r_on.append(0.03 * d_anti_squat)
	response -= 0.02 * d_anti_squat

	# Diffs.
	var front_lock := 1.0 if s.frontAxle == "spool" and not fwd else diff_lock(float(s.frontDiffOil))
	var default_front_lock := 1.0 if d.frontAxle == "spool" else diff_lock(float(d.frontDiffOil))
	var rear_lock := diff_lock(float(d.rearDiffOil if fwd else s.rearDiffOil)) # (front-wheel drive cars haven't got one)
	var d_lock_f := front_lock - default_front_lock
	var d_lock_r := rear_lock - diff_lock(float(d.rearDiffOil))
	f_on.append(0.1 * d_lock_f)
	f_off.append(-0.1 * d_lock_f)
	var rear_brake_grip := -0.04 * d_lock_f
	r_off.append(0.08 * d_lock_r)
	r_on.append(0.04 * d_lock_r)
	yaw += 0.3 * d_lock_r

	# Club carpet grip: a touring car corners at about 2.1 g (with club
	# punch, an expert's 8.7 s on Frome Track 4 needs about that).
	var rubber: String = {"mtc": "mtc", "fwd": "frontie"}.get(car, "touring")
	var tyre_f := rubber_grip(rubber, 0, float(s.shoreFront), s.trackGrip)
	var tyre_r := rubber_grip(rubber, 1, float(s.shoreRear), s.trackGrip)
	var tyres := sqrt(tyre_f * tyre_r) # (the car's; each end then has its own share of it)
	var mu := 2.5 * tyres * float(TRACK_GRIP[s.trackGrip]) * float(size.grip)
	var speed_factor := float(d.fdr) / float(s.fdr)

	out.antiDiveFactor = maxf(0.5, 1.0 - 0.08 * float(front.antiGeometry))
	out.mu = mu
	out.camberF = float(front.camber)
	out.camberR = float(rear.camber)
	out.caster = float(s.caster)
	out.cornerF = 112.0 * minf(1.4, maxf(0.65, 1.0 + response)) * float(size.bite)
	out.cornerR = 100.0 * float(size.bite) * rubber_bite(rubber, 1, float(s.shoreRear))
	out.cornerF *= rubber_bite(rubber, 0, float(s.shoreFront))
	out.frontLock = front_lock
	out.rearLock = rear_lock
	var motor := motor_of(s) if car == "mtc" or (car == "tc" and MODIFIED_MOTORS.has(s.motor)) else [1.0, 1.0]
	out.maxSpeedFactor = speed_factor * motor[0]
	out.driveFactor = motor[1] / speed_factor
	out.punchRate = (2.0 + float(s.punch) * 1.6) * float(size.get("punch", 1.0))
	out.brakeDecel = 12.0 * (float(s.brakeStrength) / 100.0)
	out.dragDecel = 12.0 * (float(s.dragBrake) / 100.0)
	out.steerRate = float(s.steeringRate) / 100.0
	# Off-power (lifting or braking) the car stays settled: at carpet grip a
	# front that bit harder here snapped the car round on a lift.
	# On power the front pulls the car wide, as a real one does on exit.
	out.gripF = PhaseGrip.new(_clamp_grip(_sum(f_mid)), TC_FRONT_ON + _sum(f_on), -0.03 + _sum(f_off))
	# The rear carries a little extra grip so the baseline car is stable.
	# On power it squats onto the rear, which calms the steering a little.
	out.gripR = PhaseGrip.new(_clamp_grip(0.025 + _sum(r_mid)), 0.04 + _sum(r_on), (TC_REAR_OFF if car == "tc" else 0.025) + _sum(r_off))
	if fwd:
		# Its front tyres pull as well as steer, so it pushes wide on power by
		# itself; off it, the nose bites and it tucks in, the rear following.
		out.gripF = PhaseGrip.new(_clamp_grip(FWD_GRIP.front + _sum(f_mid)), FWD_GRIP.front_on + _sum(f_on), FWD_GRIP.front_off + _sum(f_off))
		out.gripR = PhaseGrip.new(_clamp_grip(FWD_GRIP.rear + _sum(r_mid)), FWD_GRIP.rear_on + _sum(r_on), (FWD_REAR_OFF if car == "fwd" else FWD_GRIP.rear_off) + _sum(r_off))
	out.gripF.mid *= tyre_f / tyres
	out.gripR.mid *= tyre_r / tyres
	out.rearBrakeGrip = rear_brake_grip
	out.yawDamping = 0.012 * minf(3.0, maxf(0.2, 1.0 + yaw)) * float(size.yaw)
	out.toeDrag = 0.035 * maxf(0.0, float(rear.toe))
	var wheel_rate := func(axle: Dictionary) -> float:
		return 450.0 * (float(axle.spring) / 2.6) * float(SHOCK_POSITION_RATE[axle.shockPosition])
	out.kWheelF = wheel_rate.call(front)
	out.kWheelR = wheel_rate.call(rear)
	out.cWheelF = 13.0 * damping(front)
	out.cWheelR = 13.0 * damping(rear)
	out.kBarF = bar_roll.call(front)
	out.kBarR = bar_roll.call(rear)
	out.droopF = droop_f / 1000.0
	out.droopR = droop_r / 1000.0
	out.rideF = float(front.rideHeight) / 1000.0
	out.rideR = float(rear.rideHeight) / 1000.0
	return out


## Damper oil against the baseline's: 1 is twice as thick.
static func _thicker(oil, base) -> float:
	return log(maxf(100.0, float(oil)) / float(base)) / log(2.0)


## The F1 car: a flat chassis with no wishbones. Each front wheel slides up its
## kingpin on a small spring. The back axle is solid, in a pod with the motor:
## a centre spring and damper tube hold it as the car squats and dives, and two
## side springs and tubes as it rolls. So its rear tyres stay flat on the
## ground, with no camber or toe to set, and there are no anti-roll bars.
## Keep the same as derivePan in the website's carSetup.ts.
static func _derive_pan(setup: Dictionary) -> Derived:
	var s: Dictionary = DEFAULT_SETUP.pan.duplicate()
	s.merge(setup.get("pan", {}), true)
	return _derive_pan_car(setup, s, DEFAULT_SETUP.pan, "f1", F1_GRIP, F1_FEEL, F1_BRAKES, 0.0165)


## A 1:12 pan car (TWELFTHS): it's worked out as the F1 car is, from its own numbers.
static func _derive_twelfth(setup: Dictionary, car: String) -> Derived:
	var kind: Dictionary = TWELFTHS[car]
	var cls := str(setup.get("car", car)) # (the Clubman Mini's numbers in car_physics.gd are for its own gears)
	var base := twelfth_baseline(cls if same_as(cls) == car else car)
	var own := base.duplicate()
	own.merge(setup.get("lmp12", {}), true)
	var s := _twelfth_as_pan(own, car)
	var out := _derive_pan_car(setup, s, _twelfth_as_pan(base, car), car, kind.grip, TWELFTH_FEEL, TWELFTH_BRAKES, float(kind.low))
	out.gripR.mid *= float(kind.get("rear", 1.0))
	# Smaller and lighter: less for its springs' damping to hold.
	out.cWheelF *= float(kind.damp[0])
	out.cWheelR *= float(kind.damp[1])
	out.cSide *= float(kind.damp[2])
	out.sideArm = 0.045
	out.wheel = float(own.lmpFrontSize) / 2000.0
	out.wheel_back = float(own.lmpRearSize) / 2000.0
	out.backSized = true
	# Less foam flexes less: sharper, and it bites a little harder as it turns in.
	var sized: Array = kind.get("sized", [base.lmpFrontSize, base.lmpRearSize])
	var worn_f := float(sized[0]) - float(own.lmpFrontSize)
	var worn_r := float(sized[1]) - float(own.lmpRearSize)
	out.gripF.mid *= 1.0 + THIN_GRIP * worn_f
	out.gripR.mid *= 1.0 + THIN_GRIP * worn_r
	out.cornerF *= 1.0 + 0.025 * worn_f
	out.cornerR *= 1.0 + 0.025 * worn_r
	# Harder foam holds less and reacts sooner.
	var harder_f := shore_of(own.lmpFrontTyre) - float(base.lmpFrontTyre)
	var harder_r := shore_of(own.lmpRearTyre) - float(base.lmpRearTyre)
	out.gripF.mid *= exp(-SHORE_GRIP * harder_f)
	out.gripR.mid *= exp(-SHORE_GRIP * harder_r)
	out.cornerF *= 1.0 + SHORE_BITE * harder_f
	out.cornerR *= 1.0 + SHORE_BITE * harder_r
	# Glue on the front sidewalls, and what it takes to fold them under.
	var glue: float = GLUE.get(own.lmpFrontGlue, 0.0)
	var glued := glue - float(GLUE[base.lmpFrontGlue])
	out.gripF.mid *= 1.0 - GLUE_GRIP * glued
	out.cornerF *= 1.0 + GLUE_BITE * glued
	var tall := float(own.lmpFrontSize) - FOLD_LEAST
	out.tuckBy = FOLD_TRIP * clampf(tall / 3.0, 0.0, 1.0)
	out.tuckAt = float(kind.tuck) * exp(0.04 * (shore_of(own.lmpFrontTyre) - 35.0)) * (1.0 + float(kind.get("glue", GLUE_HOLD)) * glue) / (1.0 + 0.06 * (tall - 3.0)) / float(TRACK_GRIP[setup.trackGrip])
	out.gripR.off -= DRAG_TURN * (float(own.lmpRearDrag) - float(base.lmpRearDrag))
	# What its motor and gears slow it by with no drag brake set, which turns it in too.
	out.dragDecel += float(TWELFTH_FEEL.drag) * float(kind.get("coast", 0.0)) / 100.0
	out.rearBrakeGrip = TWELFTH_BRAKE_HOLD
	out.heavy = 0.67
	out.high = kind.high
	out.downF = kind.down[0]
	out.downR = kind.down[1]
	return out


## Its settings by the F1 car's names, with those it hasn't got as they don't matter.
static func _twelfth_as_pan(own: Dictionary, car: String) -> Dictionary:
	var s := {"wheelbase": 1000.0 * float(CARS[car].length), "rearWing": "middle", "ratio": lmp12_ratio(own)}
	for key: String in DEFAULT_SETUP.pan:
		var its := "lmp" + key[0].to_upper() + key.substr(1)
		if own.has(its):
			s[key] = own[its]
	s.frontTyre = "medium" # (its foams go by their shore instead, in _derive_twelfth)
	s.rearTyre = "medium"
	return s


## s: the car's settings, d: the same at its baseline; low: how high its weight is above
## its underside (m).
static func _derive_pan_car(setup: Dictionary, s: Dictionary, d: Dictionary, car: String, own_grip: Dictionary, feel: Dictionary, brakes: float, low: float) -> Derived:
	var out := Derived.new()
	var size: Dictionary = CARS[car]

	# --- Physical core -------------------------------------------------------
	var long := float(size.length)
	var longer := float(s.wheelbase) / 1000.0 - long # (the front end moves)
	var ride := (float(s.frontRide) + float(s.rearRide)) / 2.0
	out.pan = true
	out.a = long * (1.0 - float(s.balance) / 100.0) + longer
	out.b = long * float(s.balance) / 100.0
	out.L = out.a + out.b
	out.h = low + ride / 1000.0
	out.tf = float(s.frontWidth) / 1000.0 - float(size.tyre)
	out.tyre_back = size.get("tyre_back", 0.0)
	out.tr = float(s.rearWidth) / 1000.0 - float(size.get("tyre_back", size.tyre))
	out.hrf = 0.002 # (wheels that slide straight up and down: near the ground)
	out.hrr = 0.005 + float(s.podPivot) / 1000.0 + (float(s.rearRide) - float(d.rearRide)) / 1000.0
	out.shift = long * (50.0 - float(s.balance)) / 100.0
	out.wheel = size.wheel
	out.wheel_back = size.get("wheel_back", size.wheel)
	out.tyre = size.tyre
	out.long = size.long
	out.wide = size.wide
	out.ahead = size.ahead
	out.rideF = float(s.frontRide) / 1000.0
	out.rideR = float(s.rearRide) / 1000.0
	out.kWheelF = 1000.0 * float(s.kingpinSpring)
	out.kWheelR = 360.0 * float(s.centreSpring) # (it's a little ahead of the axle; half each)
	out.cWheelF = 14.0 * sqrt(float(s.kingpinOil) / 30000.0)
	out.cWheelR = 13.0 * sqrt(float(s.centreOil) / 30000.0)
	out.kSide = 1000.0 * float(s.sideSpring)
	out.cSide = 0.05 * sqrt(float(s.sideOil) / 12000.0)
	out.sideGap = float(s.sidePreload) / 1000.0
	# The springs only push: past where they go slack there's no more droop.
	var weight: float = CarFeel.standard(car).mass * 9.81 / out.L / 2.0
	out.droopF = minf(maxf(0.2, float(s.frontDroop)) / 1000.0, 0.98 * weight * out.b / out.kWheelF)
	out.droopR = minf(maxf(0.2, float(s.rearDroop)) / 1000.0, 0.98 * weight * out.a / out.kWheelR)
	out.rollCamberF = 1.0
	out.rollCamberR = 0.0
	out.antiDiveFactor = 1.0 - 0.1 * float(s.podAngle)
	out.camberF = float(s.frontCamber)
	out.camberR = 0.0
	out.caster = float(s.kingpinCaster)

	# --- Handling modifiers (fractions, relative to the default setup) ------
	var f_mid := 0.0
	var f_on := 0.0
	var f_off := 0.0
	var r_mid := 0.0
	var r_on := 0.0
	var r_off := 0.0
	var response := 0.0
	var yaw := 0.0
	var d_ride := ride - (float(d.frontRide) + float(d.rearRide)) / 2.0
	response -= 0.04 * d_ride
	f_mid -= 0.02 * d_ride
	r_mid -= 0.02 * d_ride
	var d_rake := float(s.rearRide) - float(s.frontRide) - (float(d.rearRide) - float(d.frontRide))
	f_mid += 0.02 * d_rake
	r_on -= 0.02 * d_rake
	var d_droop_f := float(s.frontDroop) - float(d.frontDroop)
	f_on += 0.02 * d_droop_f
	response -= 0.03 * d_droop_f
	var d_droop_r := float(s.rearDroop) - float(d.rearDroop)
	r_mid += 0.01 * d_droop_r
	r_off += 0.025 * d_droop_r
	response += 0.12 * (float(s.kingpinSpring) - float(d.kingpinSpring))
	var d_kingpin := _thicker(s.kingpinOil, d.kingpinOil)
	response -= 0.06 * d_kingpin
	yaw += 0.08 * d_kingpin
	var d_centre := float(s.centreSpring) - float(d.centreSpring)
	response -= 0.08 * d_centre
	r_mid -= 0.015 * d_centre
	r_off += 0.015 * _thicker(s.centreOil, d.centreOil)
	var d_side := _thicker(s.sideOil, d.sideOil)
	r_off += 0.025 * d_side
	r_mid -= 0.01 * d_side
	f_mid -= 0.03 * (float(s.frontCamber) - float(d.frontCamber))
	var d_caster := float(s.kingpinCaster) - float(d.kingpinCaster)
	f_mid += 0.006 * d_caster
	f_off -= 0.01 * d_caster
	yaw += 0.03 * d_caster
	var d_toe := float(s.frontToe) - float(d.frontToe)
	f_off -= 0.03 * d_toe
	response -= 0.06 * d_toe
	yaw += 0.08 * d_toe
	var d_front := float(s.frontWidth) - float(d.frontWidth)
	f_mid -= 0.012 * d_front
	response -= 0.02 * d_front
	r_mid += 0.01 * (float(s.rearWidth) - float(d.rearWidth))
	r_mid -= 0.012 * (float(s.podPivot) - float(d.podPivot))
	f_on += 0.02 * float(s.podAngle)
	r_on -= 0.01 * float(s.podAngle)
	r_mid += 0.012 * float({"low": -1.0, "high": 1.0}.get(s.rearWing, 0.0))
	response -= 0.03 * (float(s.wheelbase) - float(d.wheelbase))
	yaw += 0.04 * (float(s.wheelbase) - float(d.wheelbase))
	var locked := float(s.axleDiff) >= 1000000.0
	out.rearLock = 1.0 if locked else diff_lock(float(s.axleDiff))
	var d_lock: float = out.rearLock - (1.0 if float(d.axleDiff) >= 1000000.0 else diff_lock(float(d.axleDiff)))
	r_off += 0.08 * d_lock
	r_on += 0.04 * d_lock
	f_mid -= 0.05 * d_lock
	yaw += 0.3 * d_lock

	out.mu = 2.5 * float(TRACK_GRIP[setup.trackGrip]) * float(size.grip)
	out.gripF = PhaseGrip.new(_clamp_grip(own_grip.front + f_mid) * float(TYRE_GRIP[s.frontTyre]), own_grip.front_on + f_on, own_grip.front_off + f_off)
	out.gripR = PhaseGrip.new(_clamp_grip(own_grip.rear + r_mid) * float(TYRE_GRIP[s.rearTyre]) * float(feel.rear), own_grip.rear_on + r_on, own_grip.rear_off + r_off)
	out.cornerF = float(feel.front_bite) * minf(1.4, maxf(0.65, 1.0 + response)) * float(size.bite)
	out.cornerR = float(feel.rear_bite) * float(size.bite)
	out.yawDamping = 0.012 * minf(3.0, maxf(0.2, 1.0 + yaw)) * float(size.yaw)
	var speed_factor := float(d.ratio) / float(s.ratio)
	# (against the timing it starts with, which its motor's kV is for: some are fixed at 30°)
	var motor := _motor(TIMED, float(DEFAULT_SETUP.motorTiming) + float(s.timing) - float(d.timing))
	out.maxSpeedFactor = speed_factor * float(motor[0])
	out.driveFactor = float(motor[1]) / speed_factor
	out.punchRate = (2.0 + float(setup.punch) * 1.6) * float(size.get("punch", 1.0))
	out.brakeDecel = brakes * float(s.rearBrake) / 100.0
	out.dragDecel = float(feel.drag) * float(s.rearDrag) / 100.0
	out.steerRate = float(setup.steeringRate) / 100.0
	return out


const SPRINGS := {"soft": 0, "medium": 1, "hard": 2}


## The Formula Classic: like the F1 car, each front wheel slides on its kingpin on
## a small spring, and the motor and solid back axle share a pod. But the pod is on
## a springy plate, which twists as the car leans; one shock takes the squat and
## dive; and two discs rubbing together, not oil, slow the roll.
## Keep the same as deriveClassic in the website's carSetup.ts.
static func _derive_classic(setup: Dictionary) -> Derived:
	var out := Derived.new()
	var size: Dictionary = CARS.classic
	var d: Dictionary = DEFAULT_SETUP.classic
	var s: Dictionary = d.duplicate()
	s.merge(setup.get("classic", {}), true)
	var coil: int = SPRINGS.get(s.coilSpring, 1)
	var shock: int = SPRINGS.get(s.shockSpring, 1)
	var grease: int = SPRINGS.get(s.discGrease, 1)
	var nut: int = {"loose": 0, "tight": 2}.get(s.discNut, 1)
	var plate: int = {"soft": 0, "stiff": 2}.get(s.tPlate, 1)
	var deck: int = {"glass": 1, "carbon": 2}.get(s.topDeck, 0)
	var rubber: bool = s.tyreKind == "rubber"

	# --- Physical core -------------------------------------------------------
	var front := 50.0 + float(size.nose) # % of the weight
	var ride_r := 5.5 + float(s.axleHeight)
	var ride := (float(s.coilRide) + ride_r) / 2.0
	out.pan = true
	out.L = float(size.length)
	out.a = out.L * (1.0 - front / 100.0)
	out.b = out.L * front / 100.0
	out.h = 0.0175 + ride / 1000.0
	out.tf = 0.161 # (190 mm wide on 29 mm tyres)
	out.tr = 0.154 # (194 mm wide on 40 mm ones)
	out.hrf = 0.002
	out.hrr = 0.006 + float(s.axleHeight) / 1000.0
	out.shift = out.L * (50.0 - front) / 100.0
	out.wheel = size.wheel
	out.wheel_back = size.get("wheel_back", size.wheel)
	out.tyre = size.tyre
	out.long = size.long
	out.wide = size.wide
	out.ahead = size.ahead
	out.rideF = float(s.coilRide) / 1000.0
	out.rideR = ride_r / 1000.0
	out.kWheelF = [900.0, 1200.0, 1600.0][coil]
	out.kWheelR = [420.0, 540.0, 690.0][shock] + [30.0, 70.0, 130.0][plate] # (the plate bends too; half each)
	out.cWheelF = 11.0
	out.cWheelR = 12.0 * sqrt(float(s.shockOil) / 400.0)
	# The plate's twist, both ways: slacker screws let it lean further.
	out.kSide = [260.0, 380.0, 540.0][plate] * (1.5 / (1.0 + float(s.rollScrew))) * [1.0, 1.12, 1.25][deck]
	out.cSide = 0.012
	out.sideGap = 0.05 # (always touching)
	out.rub = [0.012, 0.03, 0.05][nut] * [0.7, 1.0, 1.35][grease]
	var weight: float = CarFeel.STANDARD_CLASSIC.mass * 9.81 / out.L / 2.0
	out.droopF = minf(0.001, 0.98 * weight * out.b / out.kWheelF)
	out.droopR = minf((1.6 - 0.3 * float(s.shockPreload)) / 1000.0, 0.98 * weight * out.a / out.kWheelR)
	out.rollCamberF = 1.0
	out.rollCamberR = 0.0
	out.antiDiveFactor = 1.0
	out.camberF = -1.5
	out.camberR = 0.0
	out.caster = 4.0

	# --- Handling modifiers (fractions, relative to the default setup) ------
	var d_coil := coil - 1.0
	var d_ride := ride - 5.25
	var d_rake := ride_r - float(s.coilRide) - 0.5
	var d_screw := float(s.rollScrew) - float(d.rollScrew)
	var d_plate := plate - 1.0
	var d_rub := nut - 1.0 + (grease - 1.0) * 0.6
	var d_shock := shock - 1.0
	var d_load := float(s.shockPreload) - float(d.shockPreload)
	var d_oil := _thicker(s.shockOil, d.shockOil)
	var d_toe := float(s.coilToe) - float(d.coilToe)
	var d_diff := float(s.ballDiff) - float(d.ballDiff)
	var slip := maxf(0.0, 3.0 - float(s.ballDiff)) # (too loose)
	var f_mid := -0.015 * d_ride + 0.012 * d_rake - 0.015 * d_coil - 0.012 * deck - 0.006 * d_diff
	var f_on := -0.006 * deck
	var f_off := -0.03 * d_toe
	var r_mid := -0.015 * d_ride + 0.012 * d_screw - 0.012 * d_plate - 0.008 * d_rub + 0.004 * deck - 0.01 * d_shock
	var r_on := -0.012 * d_rake - 0.012 * d_shock - 0.004 * d_diff
	var r_off := 0.02 * d_rub + 0.02 * d_oil - 0.012 * d_load + 0.01 * d_diff
	var response := -0.04 * d_ride + 0.06 * d_coil - 0.05 * d_rub - 0.04 * d_shock + 0.02 * d_load - 0.06 * d_toe + 0.04 * d_plate - 0.04 * d_screw + 0.03 * deck + (0.1 if rubber else 0.0)
	var yaw := 0.1 * d_rub + 0.08 * d_toe + 0.05 * d_diff + 0.05 * deck
	out.rearLock = minf(0.9, 0.1 + 0.09 * float(s.ballDiff))

	out.mu = 2.5 * float(TRACK_GRIP[setup.trackGrip]) * float(size.grip) * (0.91 if rubber else 1.0)
	out.gripF = PhaseGrip.new(_clamp_grip(CLASSIC_GRIP.front + f_mid) * float(TYRE_GRIP[s.frontFoam]), CLASSIC_GRIP.front_on + f_on, CLASSIC_GRIP.front_off + f_off)
	out.gripR = PhaseGrip.new(_clamp_grip(CLASSIC_GRIP.rear + r_mid) * float(TYRE_GRIP[s.rearFoam]), CLASSIC_GRIP.rear_on + r_on, CLASSIC_GRIP.rear_off + r_off)
	out.cornerF = 108.0 * minf(1.4, maxf(0.65, 1.0 + response)) * float(size.bite)
	out.cornerR = 100.0 * float(size.bite)
	out.yawDamping = 0.012 * minf(3.0, maxf(0.2, 1.0 + yaw)) * float(size.yaw)
	var speed_factor := float(s.pinion) / float(d.pinion)
	out.maxSpeedFactor = speed_factor
	out.driveFactor = (1.0 - 0.06 * slip) / speed_factor
	out.punchRate = (2.0 + float(setup.punch) * 1.6) * float(size.get("punch", 1.0))
	out.brakeDecel = CLASSIC_BRAKES * float(s.classicBrake) / 100.0
	out.dragDecel = 12.0 * float(s.classicDrag) / 100.0
	out.steerRate = float(setup.steeringRate) / 100.0
	return out


## The 1:5 touring car: wishbones all round like the 1:10 one, but about 10.5 kg, with
## a petrol engine and centrifugal clutch, two pairs of gears and a limited slip diff
## driving the back wheels, and a hydraulic disc brake on every wheel.
## And the 1:5 four-wheel drive ones ("hatch5", "tour5"): the same but for a gear diff at each
## end, a belt between them, and brakes that work through it.
static func _derive_big(setup: Dictionary, car: String) -> Derived:
	var out := Derived.new()
	var belt := car in BELTED
	var size: Dictionary = CARS[car]
	var built: Dictionary = BIG_BUILT[car]
	var tyres: Dictionary = BELT_GRIP if belt else TC5_GRIP
	var d: Dictionary = DEFAULT_SETUP[car]
	var s: Dictionary = d.duplicate()
	s.merge(setup.get(car, {}), true)

	# --- Physical core -------------------------------------------------------
	var mass: float = CarFeel.standard(car).mass
	var ride := (float(s.rideFront) + float(s.rideRear)) / 2.0
	out.petrol = true
	out.belt = belt
	out.heavy = mass / CarFeel.STANDARD.mass
	out.high = built.high
	out.reach = built.reach
	out.L = float(s.longBase) / 1000.0 # (each end moves half of it)
	# Brass weights (g) go on the plate just behind the front wheels and just ahead of the back ones.
	var ballast := 0.0
	var front := 50.0 + float(size.nose)
	if belt:
		ballast = float(s.ballastFront) + float(s.ballastRear)
		front += (float(s.ballastFront) - float(s.ballastRear)) / 1000.0 / mass * 35.0
	else:
		for key: String in WEIGHTS:
			ballast += float(s[key])
			front += float(s[key]) / 1000.0 / mass * float(WEIGHTS[key][0])
			out.offside += float(s[key]) / 1000.0 / mass * float(WEIGHTS[key][1])
	out.a = out.L * (1.0 - front / 100.0)
	out.b = out.L * front / 100.0
	out.shift = out.L * (50.0 - front) / 100.0
	out.h = float(built.low) + ride / 1000.0 - ballast / 1000.0 / mass * 0.03
	out.tf = built.track[0]
	out.tr = built.track[1]
	var rolls := [(float(s.rollFront) - 1.0) * 4.0, (float(s.rollRear) - 1.0) * 4.0] if belt else roll_mm(s)
	out.hrf = 0.014 + rolls[0] / 1000.0 + (float(s.rideFront) - 8.0) / 1000.0
	out.hrr = 0.021 + rolls[1] / 1000.0 + (float(s.rideRear) - 8.0) / 1000.0
	out.wheel = size.wheel
	out.wheel_back = size.get("wheel_back", size.wheel)
	out.tyre = size.tyre
	out.long = size.long
	out.wide = size.wide
	out.ahead = size.ahead
	out.rideF = float(s.rideFront) / 1000.0
	out.rideR = float(s.rideRear) / 1000.0
	out.droopF = float(s.droopFront) / 1000.0
	out.droopR = float(s.droopRear) / 1000.0
	var place_f: float = SHOCK_POSITION_RATE[s.shockFront] if belt else SHOCK_TOPS.front[int(s.shockTopFront) - 1] * SHOCK_LOWS[int(s.shockLowFront) - 1]
	var place_r: float = SHOCK_POSITION_RATE[s.shockRear] if belt else SHOCK_TOPS.rear[int(s.shockTopRear) - 1] * SHOCK_LOWS[int(s.shockLowRear) - 1]
	out.kWheelF = 265.0 * float(s.springFront) * place_f
	out.kWheelR = 265.0 * float(s.springRear) * place_r
	out.cWheelF = 75.0 * float(s.oilFront) / 3000.0 * place_f
	out.cWheelR = 75.0 * float(s.oilRear) / 3000.0 * place_r
	out.kBarF = 0.045 * pow(float(s.barFront), 4.0)
	out.kBarR = 0.045 * pow(float(s.barRear), 4.0)
	if belt: # (its plastic arms, hubs and mounts give)
		out.kWheelF *= FLEX.spring
		out.kWheelR *= FLEX.spring
		out.kBarF *= FLEX.bar
		out.kBarR *= FLEX.bar
	else:
		out.kBarF *= BAR_HOLES.front[int(s.barHoleFront) - 1]
		out.kBarR *= BAR_HOLES.rear[int(s.barHoleRear) - 1]
		out.tf += (float(s.spacerFront) - float(d.spacerFront)) * 0.002 # (one each side)
		out.tr += (float(s.spacerRear) - float(d.spacerRear)) * 0.002
		# (the back of the upper arm lower than its front holds the nose up under braking)
		out.antiDiveFactor = clampf(1.0 - 0.08 * (float(s.shimB) - float(s.shimC)), 0.5, 1.3)
	out.rollCamberF = 0.7 - 0.015 * rolls[0] # (steeper upper arms lean the tyre in more as it rolls)
	out.rollCamberR = 0.6 - 0.015 * rolls[1]
	if belt:
		out.rollCamberF = 0.7
		out.rollCamberR = 0.6
	out.camberF = float(s.camberFront)
	out.camberR = float(s.camberRear)
	out.caster = float(s.casterFront)
	# The air: the body's lip at the front, the wing at the back.
	var wing: float = {"low": 0.55, "high": 1.5}.get(s.wingAngle, 1.0)
	out.downF = built.down[0]
	out.downR = float(built.down[1]) * wing
	out.wingDrag = 0.006 * (wing - 1.0)

	# --- Handling modifiers (fractions, relative to the default setup) ------
	var d_ride := ride - 8.0
	var d_rake := float(s.rideRear) - float(s.rideFront)
	var d_droop_f := float(s.droopFront) - float(d.droopFront)
	var d_droop_r := float(s.droopRear) - float(d.droopRear)
	var d_spring_f := float(s.springFront) - float(d.springFront)
	var d_spring_r := float(s.springRear) - float(d.springRear)
	var d_oil_f := _thicker(s.oilFront, d.oilFront)
	var d_oil_r := _thicker(s.oilRear, d.oilRear)
	var d_toe_f := float(s.toeFront) - float(d.toeFront)
	var d_toe_r := float(s.toeRear) - float(d.toeRear)
	var d_caster := float(s.casterFront) - float(d.casterFront)
	var d_long := (float(s.longBase) - float(d.longBase)) / 10.0
	var f_mid := -0.008 * d_ride + 0.008 * d_rake - 0.012 * d_oil_f + 0.004 * d_caster
	var f_on := 0.008 * d_droop_f + 0.015 * d_spring_f
	var f_off := -0.008 * d_droop_f - 0.02 * d_toe_f - 0.008 * d_caster
	var r_mid := -0.008 * d_ride - 0.012 * d_oil_r + 0.02 * d_toe_r
	var r_on := -0.01 * d_rake - 0.008 * d_droop_r - 0.01 * d_spring_r
	var r_off := -0.008 * d_droop_r
	var response := -0.02 * d_ride + 0.04 * d_spring_f + 0.01 * d_spring_r - 0.01 * d_droop_f + 0.04 * d_oil_f - 0.05 * d_toe_f - 0.03 * d_long
	var yaw := 0.08 * (d_oil_f + d_oil_r) + 0.06 * d_toe_f + 0.05 * d_toe_r + 0.03 * d_caster + 0.06 * d_long
	if not belt: # (the track rod further along the steering arm turns the wheels less, and more gently)
		response -= 0.03 * (float(s.steerHole) - 1.0)
	if belt:
		# (the diffs' oil, as on the touring car)
		out.oneWay = float(s.diffFront) == ONE_WAY
		out.frontLock = 0.98 if out.oneWay else big_lock(float(s.diffFront))
		out.rearLock = big_lock(float(s.diffRear))
		var d_lock_f: float = out.frontLock - big_lock(float(d.diffFront))
		var d_lock_r: float = out.rearLock - big_lock(float(d.diffRear))
		f_on += 0.1 * d_lock_f
		f_off -= 0.1 * (-big_lock(float(d.diffFront)) if out.oneWay else d_lock_f)
		r_on += 0.04 * d_lock_r
		r_off += 0.08 * d_lock_r
		yaw += 0.3 * d_lock_r
	out.mu = 2.5 * float(TRACK_GRIP[setup.trackGrip]) * float(size.grip)
	var tread: Dictionary = TREADS[s.tread]
	var tread_grip: Array = tread.grip[setup.trackGrip]
	out.cold = tread.cold[setup.trackGrip]
	out.heats = tread.heats * WARMS[setup.trackGrip]
	out.dirt = tread.dirt
	out.cleans = tread.cleans
	if setup.trackGrip == "high" and not tread.rolls.is_empty():
		out.tuckAt = tread.rolls[0]
		out.tuckBy = tread.rolls[1]
	out.gripF = PhaseGrip.new(_clamp_grip(tyres.front + f_mid) * tyres.front_by * tread_grip[0] * rubber_grip("big", 0, float(s.shoreFront), setup.trackGrip), tyres.front_on + f_on, tyres.front_off + f_off)
	out.gripR = PhaseGrip.new(_clamp_grip(tyres.rear + r_mid) * tyres.rear_by * tread_grip[1] * rubber_grip("big", 1, float(s.shoreRear), setup.trackGrip), tyres.rear_on + r_on, tyres.rear_off + r_off)
	out.cornerF = 112.0 * out.heavy * minf(1.4, maxf(0.65, 1.0 + response)) * float(size.bite)
	out.cornerR = 112.0 * out.heavy * float(size.bite) * rubber_bite("big", 1, float(s.shoreRear))
	out.cornerF *= rubber_bite("big", 0, float(s.shoreFront))
	if belt: # (and take up some of the steering before the tyres get it)
		out.cornerF *= FLEX.bite
		out.cornerR *= FLEX.bite
	out.yawDamping = 0.4 * minf(3.0, maxf(0.2, 1.0 + yaw)) * float(size.yaw) * float(tread.held)
	out.toeDrag = 0.15 * maxf(0.0, float(s.toeRear))

	# --- Engine, clutch, diff and brakes ------------------------------------
	var speed_factor := belt_ratio(d) / belt_ratio(s) if belt else tc5_ratio(d) / tc5_ratio(s)
	out.maxSpeedFactor = speed_factor
	out.driveFactor = 1.0 / speed_factor
	out.engage = {"low": 10000.0, "high": 13500.0}.get(s.clutchSpring, 12000.0)
	var aluminium: bool = not belt and s.clutchShoes == "aluminium"
	out.bogs = BOGS if belt else 0.0
	out.grab = 1.0 if aluminium else 0.86
	out.punchRate = 16.8 if aluminium else 8.4
	var stop := TC5_BRAKES * float(s.discBrake) / 100.0
	out.brakeDecel = stop
	out.dragDecel = 0.0
	out.steerRate = float(setup.steeringRate) / 100.0 * (1.0 if belt else 1.0 - 0.05 * (float(s.steerHole) - 1.0))
	out.brakeF = stop * clampf(float(s.brakeBias), 0.0, 100.0) / 100.0
	out.brakeR = stop - out.brakeF
	if belt: # (which wheels do the stopping is partly up to the belt: see step_car)
		out.brakeShift = BELT_BIAS * (out.brakeF - out.brakeR) / maxf(1e-6, 2.0 * stop)
		return out
	var ramps: Array = DIFF_LOCKS.get(s.diffPads, DIFF_LOCKS.medium)
	var thick := THICK_FLUID if s.diffFluid == "thick" else 0.0
	out.lsdOn = minf(0.95, float(ramps[clampi(int(s.diffRamp), 1, ramps.size()) - 1]) + thick)
	out.lsdOff = 0.6 * (out.lsdOn - thick) + thick
	out.rearLock = out.lsdOn
	return out

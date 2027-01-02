# The 1:5 touring car

A 1:5 two-wheel drive touring car for the "1:5 Touring (23cc petrol)" class: our own generic shell
and chassis, shaped by eye and measurement from Joe's photos of his car. No maker's names or
stickers, and nothing copied from a manual. The photos, recordings and the scripts that measured them are in
`Downloads/RC-Sim/tc5` on Joe's PC, not in the repo. It's made the same way as the F1 car: see
`tools/f1/README.md` for what each step does.

- `shell/`: the shell, its wheels and the ten liveries (`paint.py`, also the template).
- `build_tc5_chassis.py` (Blender, `-- <chassis.glb>`): engine, tuned pipe, tank, gears, limited slip
  diff, wishbones, coil-over shocks, and a disc and caliper at every wheel.
- `sound/make_bank.py`: cuts single turns of the real engine out of two recordings, at ten speeds, pulling and
  slowing, into `assets/audio/petrol.bin` (the website has a copy in `public/audio/`).

What they make: `assets/models/tc5_car.glb` (also the website's `public/models/` and
`public/models/light/`), `tc5_car_hi.glb`, `tc5_chassis.glb`, `assets/textures/livery/tc5_*.jpg` and
`assets/livery_template/tc5/`. Its own five liveries are `TC5_OWN` in `scripts/liveries.gd`.

**Handling:** `_derive_tc5` in `car_setup.gd` and `deriveTc5` in the website's `carSetup.ts`, and `petrol` in
`car_physics.gd` and `carPhysics.ts` (keep the same):

- 10.5 kg, 520 mm wheelbase (500, 505, 510 or 520 on the sheet), about 95 km/h on the standard gears. Its grip, power, speed and a few smaller numbers were raised on 28 Dec 2026 from two test drivers' reports: the changes both had made (`TC5_GRIP` in `car_setup.gd`, `WAS` in `car_feel.gd`).
- The engine pulls by its revs (`TORQUE`), through a clutch that takes up at 10,000 to 13,500 rpm.
- **Diff** (from a racer's guide, 1 Jan 2027): Rain, Wet, Low Grip and Medium Grip, each a set of pads and friction discs, with ramps 1 to 3 on the last two.
  The order is theirs; how tightly each holds (`DIFF_LOCKS`), and what the thicker fluid adds (`THICK_FLUID`), are estimates. The old "high" became Medium Grip on ramp 3.
- **Tyres** (all three 1:5 cars): Slick or Semi Slick, each in every shore. A racer's words: semi slicks come in sooner, grip better when it's cold or dirty and feel steadier, but grip roll when there's
  a lot of grip; slicks steer more, and a trip over the grass spoils them for about a lap. The amounts (`TREADS`) are estimates.
- **Shock oil** is 1,000 to 8,000 cSt and the front camber -2 to +2 degrees (Joe).
- **Holes, shims and weights** (1 Jan 2027, from two pages of a racer's setup sheet): the shocks' top and bottom holes, the bars' holes, shims A, B and C under the front upper arm, the steering arm's holes, wheel spacers,
  the rear lower plate, the rear upper link's holes at each end, and weights A to E. Which there are, and the standard ones, come from the sheet. How much each does (`SHOCK_TOPS`, `SHOCK_LOWS`, `BAR_HOLES`, `WEIGHTS`, `roll_mm`) is an estimate.
  The standard ones change nothing, so the car drives as it did. Left out until we know what they do: the 0, 1 or 2 mm at the front lower ball joint, the rear hub's +1, +2, +3 spacer, the front arm's inside or outside ball joint,
  four holes by the front arm's mounts, and the shock pistons' holes.
- **Grass** slows all three 1:5 cars but lets go at a crawl (`GRASS_CRAWL`, `GRASS_FULL` in `car_physics.gd`; estimates): the 2WD couldn't get off it at all (Joe, 1 Jan 2027).
- `scripts/setup_diagram.gd` draws the car beside its setup sheet and lights up the part being changed, the 4WDs' too: our own drawing, not to scale. A new setting needs its place in `HOLES` or `PARTS` there.
- Older setups are brought up to date by `modern_big` in `car_setup.gd`.
- Disc brakes on all four wheels, shared out by the bias. Either end can lock (`_locking`).
- A crash of something this heavy could throw it about faster and faster, so `MOST_RUB`, `MOST_SPIN` and `MOST_CLIMB` limit that.

**Sound:** `scripts/petrol_voice.gd` and the website's `public/audio/petrol-voice.js` (keep the same).

**Computer drivers:** the racing line is moved over to give it room (`widened` in `ai_driver.gd`, `widenedLine` in
`racingLine.ts`), and they feed the throttle in. It waits for a heat in pairs, not threes (`start_spots.gd`).

**Outdoor tracks only** (Joe: a petrol car indoors is wrong). `"outdoor": true` on the class; `CarPhysics.class_on` gives Club
instead indoors, and the player's own choice (`picked_class` in `main.gd`) comes back outdoors. The website has only indoor
tracks, so it doesn't have this car: its branch `tc5` isn't merged. For the same reason it has no lap record board.

Test: `tools/tc5_test.gd` (add `-- --liveries-dir=<...>/tc5_test_liveries`).

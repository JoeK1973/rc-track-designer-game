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
- The diff's pads (wet, low, medium, high) and ramp (1 to 3) set how tightly it holds the back wheels together.
- Disc brakes on all four wheels, shared out by the bias. Either end can lock (`_locking`).
- A crash of something this heavy could throw it about faster and faster, so `MOST_RUB`, `MOST_SPIN` and `MOST_CLIMB` limit that.

**Sound:** `scripts/petrol_voice.gd` and the website's `public/audio/petrol-voice.js` (keep the same).

**Computer drivers:** the racing line is moved over to give it room (`widened` in `ai_driver.gd`, `widenedLine` in
`racingLine.ts`), and they feed the throttle in. It waits for a heat in pairs, not threes (`start_spots.gd`).

**Outdoor tracks only** (Joe: a petrol car indoors is wrong). `"outdoor": true` on the class; `CarPhysics.class_on` gives Club
instead indoors, and the player's own choice (`picked_class` in `main.gd`) comes back outdoors. The website has only indoor
tracks, so it doesn't have this car: its branch `tc5` isn't merged. For the same reason it has no lap record board.

Test: `tools/tc5_test.gd` (add `-- --liveries-dir=<...>/tc5_test_liveries`).

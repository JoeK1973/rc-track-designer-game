# The F1 car ("F1 Modern")

A 1:10 open-wheel car for the "F1 Modern" class (260 mm wheelbase, 190 mm wide, rear-wheel
drive, one 21.5T motor): our own generic shell and chassis, shaped by eye and
measurement from Joe's photos of his car. No maker's names or stickers. The photos and
the scripts that measured them are in `Downloads/RC-Sim/f1-modern` on Joe's PC, not in
the repo.

1. `shell/shell.py` (Python with numpy) works out the body as a dense mesh:
   `python shell.py 0.7` writes `../work/shell.npz`.
2. `shell/build.sh` runs `asm.py` in Blender 5.3 twice: it makes the mesh lighter one half
   at a time (so both sides match), gives it an inside, adds the wings, driver, posts and
   wheels (`parts.py`), lays it all out on the paint sheet (`layout.py`) and saves the
   game's model and the detailed one.
3. `shell/paint.py <detailed.glb> <folder> [liveries|template]` paints the stock liveries and
   the template (its `.psd` files are gzipped for the game).
4. `build_f1_chassis.py` (Blender) builds the chassis with the MTC builder's parts:
   `blender -b --factory-startup -P build_f1_chassis.py -- <chassis.glb>`. It works as a real
   one does, in our own design: kingpins with a spring under each hub, two threaded links a side;
   a pod on a ball and two side links, a centre spring ahead of the ball (so squat squeezes it),
   a side spring each side level with it, one centre tube and two side tubes. `Pod` (the motor and
   the back axle) turns about that ball as the back wheels move (`pose_wheels`).
   Joe's rules (26 Dec 2026): a battery's terminals are both at one short end; a brushless motor's
   leads and sensor plug are at the endbell, the opposite end to its shaft.
5. `shell/shot.py` takes pictures of the lot.

What they make:

- `assets/models/f1_car.glb` (about 17,000 triangles with its wheels): every F1 car in the
  game, and the website's (`public/models/` and, as it's light already, `public/models/light/`).
- `assets/models/f1_car_hi.glb` and `f1_chassis.glb`: your own car on a monitor at High and
  Ultra, and the Livery Viewer.
- `assets/textures/livery/f1_<livery>.jpg`: the five every car has and its own five (`F1_OWN` in
  `scripts/liveries.gd`), and the painting template in `assets/livery_template/f1/`.

The nodes `WheelFR/FL/RR/RL` mark the axles, which must match `CarSetup.derive().f1`;
`Wheel` is the front wheel and `WheelRear` the wider back one. `tools/f1_test.gd` checks them.

Handling: it's a flat pan car, not a touring car, so it has its own setup and physics:

- Front: each wheel slides on its kingpin on a small spring (`kingpinSpring`), with oil as its damping.
- Back: a solid axle in a pod with the motor. One centre spring and tube hold it as the car squats and
  dives; two side springs and tubes as it rolls. No camber or toe at the back, and no anti-roll bars.
- Only the back wheels brake. Asked for more than they can hold they lock (`State.lock`) and slide the way
  the car's going, so it spins if it's turning. Computer drivers press gently (`brake` and `pedal` in `CARS`).

Its settings are the setup's `pan` ones, plus `PAN_SHARED`: `_derive_pan` in `car_setup.gd` turns them into
physics (`derivePan` in the website's `carSetup.ts`: keep the same), and `_pan_axle` in `car_physics.gd` is the
back axle. The sheet's text is in `carSetup.ts` (`pan: true`, and `PAN_HELP`): `tools/export_setup_fields.mjs`
copies it here. `F1_GRIP` and `F1_BRAKES` are the baseline's grip and full brake; `STANDARD_F1` and the "f1"
numbers in `car_feel.gd` are Test mode's.

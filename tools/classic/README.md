# The Formula Classic

A 1:10 open-wheel car of an older kind for the "Formula Classic" class (257 mm wheelbase, rear-wheel
drive, a 21 turn brushed motor): our own generic shell and chassis, shaped by eye and measurement
from Joe's photos of his car. No maker's names or stickers, and nothing copied from a manual. The
photos and the scripts that measured them are in `Downloads/RC-Sim/f1-classic` on Joe's PC, not in
the repo. It's made the same way as the F1 car: see `tools/f1/README.md` for what each step does.

1. `shell/shell.py 0.7` writes `../work/shell.npz` (Python with numpy).
2. `shell/build.sh` (Blender 5.3) makes the game's model and the detailed one.
3. `shell/paint.py <detailed.glb> <folder> [liveries|template]` paints the liveries and the template.
4. `build_classic_chassis.py` (Blender, `-- <chassis.glb>`) builds the chassis from the MTC builder's
   parts. `Pod` (the motor and the back axle) turns about the plate it hangs on (`pose_wheels`).
5. `shell/shot.py` takes pictures of the lot.

What they make: `assets/models/classic_car.glb` (also the website's `public/models/` and
`public/models/light/`), `classic_car_hi.glb`, `classic_chassis.glb`, `assets/textures/livery/classic_*.jpg`
and `assets/livery_template/classic/`. Its own five liveries are `CLASSIC_OWN` in `scripts/liveries.gd`.

Handling: it shares the F1 car's route through the physics (`pan`, `_pan_axle`, back wheels that lock), with
its own numbers and setup sheet (`_derive_classic` in `car_setup.gd`, `deriveClassic` in the website's
`carSetup.ts`: keep the same):

- The pod is on a springy T-shaped plate, which twists as the car leans (`kSide`, always touching).
- Two rubbing discs slow the roll. They push back much the same however fast it rolls (`rub`), unlike oil.
- One shock takes the squat and dive. The front arms are moulded, so there's no camber or caster to set.
- The brushed motor's can is sealed: gearing is by pinion (22 to 32 teeth on a 104 tooth spur), with no timing.

Its settings are the setup's `classic` ones, plus `PAN_SHARED`; the sheet's text is in `carSetup.ts`
(`classic: true`, and `CLASSIC_HELP`). Test: `tools/classic_test.gd`.

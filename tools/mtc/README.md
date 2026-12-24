# The small front-wheel drive car ("MTC")

A 1:10 M-chassis hatchback for the "MTC" class (225 mm wheelbase; a 21.5T motor with open timing or a 17.5T, chosen on the setup sheet): our own
generic shell and chassis. The full models, paint schemes and their sources are
in Downloads/RC-Sim (the shell's own folder) on Joe's PC, not in the repo.

1. `build_mtc_chassis.py` (Blender 5.3) builds the chassis, a shorter version of
   the front-wheel drive one in `tools/4wd_tc/`.
2. `to_game.py` (Blender) turns the shell and chassis into the game's models:
   metres, facing forwards, on the physics' axles, with the paint left out.

What they make:

- `assets/models/mtc_car.glb` (about 29,000 triangles): every MTC in the game,
  and the website's (`public/models/`).
- `assets/models/mtc_car_hi.glb` and `mtc_chassis.glb`: your own car on a monitor
  at High and Ultra, and the Livery Viewer.
- `assets/textures/livery/mtc_<livery>.jpg` (the MTC has 20, listed in
  `scripts/liveries.gd`; the website has them too), and the painting template in
  `assets/livery_template/mtc/` (its `.psd` files are gzipped).

The nodes `WheelFR/FL/RR/RL` mark the axles, which must match
`CarSetup.derive().mtc`; `Wheel` is its own smaller wheel. `tools/mtc_test.gd`
checks them. The car's sizes and handling are `CARS` in `car_setup.gd` and
`STANDARD_MTC` in `car_feel.gd`, and `CARS` in the website's `carSetup.ts` and
`BODIES` in its `carPhysics.ts`: keep them the same.

## Its second shell

The frontie's body brought to the MTC's size: same chassis, wheels and handling, only
the look differs. A livery says which shell the car wears: the second one's ids start
with `b_` (`MTC_B` in `scripts/liveries.gd`), and a player's own designs for it go in
`Liveries/MTC 2`. It's laid out like the frontie, so it uses the frontie's stock
liveries and template.

1. `shell2_cut.py` (Blender 5.3) makes the frontie's cleaned shape (`shell.blend`, in
   `Downloads/RC-Sim/frontie-shell` on Joe's PC) lighter and sorts it into its parts.
2. `shell2_build.py` (Python: numpy, scipy, shapely) resizes it, cuts the windows out as
   glass, trims the wheel arches, and adds the clear wing, posts and clips. It makes
   `mtc_b_car.glb` (the website's too) and `mtc_b_car_hi.glb`.
3. `paint_shell2.py` paints the "Splash" livery, `mtc_b_splash.jpg` (the website's too).

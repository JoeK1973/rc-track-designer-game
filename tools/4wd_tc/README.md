# 4WD touring car chassis

The game's own 1:10 belt-driven touring car: a generic design, not a copy of
any maker's car. The wheelbase, track, wheel size, belts and gears are usual
sizes for the class.

    blender --background --python tools/4wd_tc/build_4wd_tc.py -- <out folder> glb render

(Blender 5.3.) `glb` writes the model, `render` the pictures (`view=cover` for
just one). The full model is about 100,000 triangles, so the game uses two
lighter ones, with the faces nobody can see left out:

- `level=car glb`: `assets/models/4wd_tc_car.glb` (about 20,000), under your
  own car's detailed body (`_fit_chassis` in `scripts/car_visual.gd`), on a
  monitor at High and Ultra, and in the Livery Viewer. The hubs and steering
  link are nodes of their own so they can follow the wheels. The body's flat
  floor was split off into a `Floor` node of `touring_car_hi.glb`, and isn't
  drawn.
- `level=table glb`: `assets/models/4wd_tc_table.glb` (about 7,000), on a
  stand on up to three pit tables a track (`scripts/pit_clutter.gd`).

- `frontie level=car glb`: `assets/models/frontie_chassis.glb` (about 19,000),
  the front-wheel drive car's, under your own Frontie in the same places. It
  shares most of the parts, with the motor and battery moved forward, one belt
  to a front differential and nothing driving the back wheels.

The flat parts' outlines are in `PARTS`, near the top of the script.

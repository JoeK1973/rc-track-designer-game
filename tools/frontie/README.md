# The front-wheel drive "frontie" shell

A 17.5T hatchback body for the "Frontie" class, made from a shape-only model
(no colours, about 120 MB, not in the repo) that Joe supplied.

1. `convert_frontie.py` (Blender 5.3) cuts out the wheels and the underside,
   smooths off the badge, sets it on the physics' wheelbase, makes the light
   (about 30,000 triangles) and detailed (about 200,000) bodies, and lays both
   out flat for painting.
2. `paint_frontie.py` (numpy, Pillow, scipy) paints the five stock liveries.

What they make:

- `assets/models/frontie_car.glb`: every frontie in the game, and the
  website's (`public/models/`).
- `assets/models/frontie_car_hi.glb`: your own car on a monitor at High and
  Ultra, and the Livery Viewer. Its flat floor is a node of its own (`Floor`).
- `assets/textures/livery/frontie_<livery>.jpg`.

The nodes `WheelFR/FL/RR/RL` mark the axles, which must match
`CarSetup.derive().fwd` (`tools/frontie_test.gd` checks it). Painted designs
made for the touring car don't fit this shell, so it shows Blue blaze instead.

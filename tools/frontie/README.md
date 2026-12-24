# The front-wheel drive "frontie" shell

A 17.5T hatchback body for the "Frontie" class, made from a shape-only model
(no colours, about 120 MB, not in the repo) that Joe supplied.

1. `convert_frontie.py` (Blender 5.3) cuts out the wheels and the underside,
   smooths off the badge, sets it on the physics' wheelbase, makes the light
   (about 30,000 triangles) and detailed (about 200,000) bodies, and lays both
   out flat for painting, in whole panels (`views_of`). The body posts, their
   clips and the torn scraps under the back bumper aren't on the sheet: they're
   the plain black `Underside` material (`fittings`). `again` lays out and
   bakes the cleaned shape (`shell.blend`) without needing the source.
2. `paint_frontie.py` (numpy, Pillow, scipy) paints the five stock liveries. `paint_pen.py`
   (opencv and shapely too) paints "Pen lines", from photos of a real one.
3. `make_template.py` (the same, with opencv and psd-tools) makes the painting
   template and the painted example in `assets/livery_template/frontie/`. Run
   it again if the shell's layout changes. The `.psd` files are gzipped: the
   game unpacks them ("Get the template" in the Livery Viewer).

What they make:

- `assets/models/frontie_car.glb`: every frontie in the game, and the
  website's (`public/models/`).
- `assets/models/frontie_car_hi.glb`: your own car on a monitor at High and
  Ultra, and the Livery Viewer. Its flat floor is a node of its own (`Floor`).
- `assets/textures/livery/frontie_<livery>.jpg`.

The nodes `WheelFR/FL/RR/RL` mark the axles, which must match
`CarSetup.derive().fwd` (`tools/frontie_test.gd` checks it). Painted designs
for this shell go in the `Frontie` folder inside Liveries; the touring car's
don't fit it, nor its own the touring car (`Liveries.fits`).

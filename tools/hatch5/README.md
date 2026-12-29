# The 1:5 four-wheel drive hatchback

A small 1:5 petrol car for the "1:5 4WD Hatch (23cc petrol)" class: our own generic hatchback shell and
chassis, shaped by eye from Joe's photos. No maker's names, stickers or manual text. The photos and pictures are in
`Downloads/RC-Sim/hatch5` on Joe's PC, not in the repo. It's made like the 1:5 touring car: see `tools/tc5/README.md`.

- `shell/`: the shell and wheels (`build.sh`), and the ten liveries and template (`paint.py`).
- `build_hatch5_chassis.py` (Blender, `-- <chassis.glb>`).

What they make: `assets/models/hatch5_car.glb`, `hatch5_car_hi.glb`, `hatch5_chassis.glb`,
`assets/textures/livery/hatch5_*.jpg`, `assets/livery_template/hatch5/`. Its own five liveries are `HATCH5_OWN` in
`scripts/liveries.gd`.

**Handling:** it shares the 1:5 touring car's route (`_derive_big` in `car_setup.gd`, `petrol` in `car_physics.gd`)
and its engine and sound, with these differences:

- 11.2 kg, 510 mm wheelbase, about 91 km/h (the 2WD does 95).
- One belt joins an oil-filled diff at each end, with no centre diff. So power goes to whichever end grips, and the
  brakes slow all four wheels alike: there's no front/rear bias, and hard enough all four lock together.
- The diff oils on the baseline sheet (10,000 front, 5,000 rear) are placeholders until Joe has real ones.

Outdoor tracks only, and not Southend, like the other 1:5 car (`CarSetup.BIG`). Game only.

Test: `tools/hatch5_test.gd`.

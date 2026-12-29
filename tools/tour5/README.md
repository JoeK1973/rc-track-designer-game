# The 1:5 four-wheel drive touring car

The "1:5 4WD Touring (23cc petrol)" class: one car with six bodies. The bodies are our own designs, shaped by eye after
the kinds of shell in Joe's photos, with no maker's names, badges or stickers. The photos and pictures are in
`Downloads/RC-Sim/touring5` on Joe's PC, not in the repo.

- `shell/`: the six bodies. `bodies.py` has each one's numbers (roof, nose, arches, tail) and `regions.py` its windows, lamps
  and grilles. `build.sh <body>...` makes the models, liveries and template: street, gt, coupe, saloon, fastback, eighties.
- `build_tour5_chassis.py` (Blender, `-- <chassis.glb>`): the hatchback's chassis (`tools/hatch5/`) let out by 20 mm, with
  bumpers and body posts of its own.

What they make: `assets/models/tour5_<body>_car.glb`, `..._car_hi.glb`, `tour5_chassis.glb`,
`assets/textures/livery/tour5_*.jpg`, `assets/livery_template/tour5_<body>/`.

**Bodies:** the livery says which body a car has, as with the MTC's two shells (`TOUR5_OWN`, `tour5_body`, `body_for` in
`scripts/liveries.gd`), so nothing new goes online: only the livery's number. Each body has a folder for players' own designs.
Computer drivers have the bodies you haven't (`rivals`). To add one: its numbers here, then `TOUR5_OWN`, `SHELLS`, `FOLDERS`
and `FILES`, `MODELS`, `PAINTS` and `LIVERY_BASES` in `car_visual.gd`, and its liveries at the END of `LIVERY_IDS`.
The bodies differ only in looks: every one drives and hits things the same.

**Handling:** the hatchback's route (`_derive_big`, `BELTED` in `car_setup.gd`): a belt, an oil-filled diff at each end, all
four brakes together. 11.4 kg, 530 mm wheelbase, about 91 km/h, a little lower and with a little more downforce. The
diff oils on the baseline sheet (10,000 front, 5,000 rear) are placeholders until Joe has real ones.

Outdoor tracks only, and not Southend (`CarSetup.BIG`). Game only.

Test: `tools/tour5_test.gd`.

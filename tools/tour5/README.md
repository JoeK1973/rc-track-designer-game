# The 1:5 four-wheel drive touring car

The "1:5 4WD Touring (23cc petrol)" class: one car with seven bodies. The bodies are our own designs, shaped by eye after
the kinds of shell in Joe's photos, with no maker's names, badges or stickers. The photos and pictures are in
`Downloads/RC-Sim/touring5` on Joe's PC, not in the repo.

- `shell/`: the bodies. `bodies.py` has each one's numbers (roof, nose, arches, tail) and `regions.py` its windows, lamps
  and grilles. `build.sh <body>...` makes the models, liveries and template: sport, street, gt, coupe, saloon, fastback, eighties.
- **Sports saloon** (`sport`), the first one measured instead of judged by eye: the places Joe's three photos were taken from were worked
  out, then points on the shell measured from two photos at once. `sport_body.py` is its shape (tables of heights and widths),
  `sport.py` its windows, lamps, grilles, bonnet pocket, lamp recesses and corner blocks, `shell2.py` puts them together and
  `sport_paint.py` its details and liveries. `flames.json` is the outline of the flames, traced off his own shell's paint; the maker's name on it is left out.
  Joe (29 Dec 2026): a rear wing like the Masters saloon's, a deep bonnet scoop, lamps in a sculpted recess, the corner intakes
  standing proud of the bumper, sculpted doors, and low side sills. He is replacing the other six the same way, one at a time.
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

# The 1:5 four-wheel drive touring car

The "1:5 4WD Touring (23cc petrol)" class: one car that can have many bodies, so far two: the Sports saloon and the Sports coupé.
It has no maker's names, badges or stickers. The photos and pictures are in
`Downloads/RC-Sim/touring5` on Joe's PC, not in the repo.

- `shell/`: the body. `build.sh sport` (or `vee`) makes its models, liveries and template.
- **Sports saloon** (`sport`), measured from photos: the places Joe's three photos were taken from were worked
  out, then points on the shell measured from two photos at once. `sport_body.py` is its shape (tables of heights and widths),
  `sport.py` its windows, lamps, grilles, bonnet pocket, lamp recesses and corner blocks, `shell2.py` puts them together and
  `sport_paint.py` its details and liveries. `flames.json` is the outline of the flames, traced off his own shell's paint; the maker's name on it is left out.
  Joe (29 Dec 2026): a rear wing with two planes, a deep bonnet scoop, lamps in a sculpted recess, the corner intakes
  standing proud of the bumper, sculpted doors, and low side sills. Six earlier bodies, judged by eye, were taken out the same day at his request (they're in the history before that commit). He sends photos of the next ones, one shell at a time.
- **Sports coupé** (`vee`, liveries `vn_`), measured the same way from five photos: `vee_body.py` is its shape, `vee.py` its windows, lamps, grilles and
  pipes, `vee_paint.py` its details and liveries (Venom is his own shell's paint without the makers' names). About 870 mm long, shorter than the saloon. Joe's corrections (29 Dec 2026): a sharp raised V from the point under
  the grille up to the screen pillars; low grilles each side of its point, with round spotlights and intakes beside them; the roof standing higher out of the
  body (the waist is low); rear arches like the Escort Cosworth's: a nearly level shelf from the tail lamps
  forward into the door, a crisp shoulder (`SHOULDER`, along the line Joe drew on his photo), an upright face below it and a half circle cut in that for the wheel. Never a round flare wrapped over the wheel.
  The chassis's bumpers were cut back to fit inside it: check that nothing comes through when adding a shorter body.
- `build_tour5_chassis.py` (Blender, `-- <chassis.glb>`): the hatchback's chassis (`tools/hatch5/`) let out by 20 mm, with
  bumpers and body posts of its own.

What they make: `assets/models/tour5_<body>_car.glb`, `..._car_hi.glb`, `tour5_chassis.glb`,
`assets/textures/livery/tour5_*.jpg`, `assets/livery_template/tour5_<body>/`.

**Bodies:** the livery says which body a car has, as with the MTC's two shells (`TOUR5_OWN`, `tour5_body`, `body_for` in
`scripts/liveries.gd`), so nothing new goes online: only the livery's number. Each body has a folder for players' own designs.
Computer drivers have the bodies and liveries you haven't (`rivals`): six liveries each, so a full grid is all different. To add one: its numbers here, then `TOUR5_OWN`, `SHELLS`, `FOLDERS`
and `FILES`, `MODELS`, `PAINTS` and `LIVERY_BASES` in `car_visual.gd`, and its liveries at the END of `LIVERY_IDS`.
The bodies differ only in looks: every one drives and hits things the same.

**Handling:** the hatchback's route (`_derive_big`, `BELTED` in `car_setup.gd`): a belt, an oil-filled diff at each end, all
four brakes together. 11.4 kg, 530 mm wheelbase, about 91 km/h, a little lower and with a little more downforce. The
diff oils on the baseline sheet (10,000 front, 5,000 rear) are placeholders until Joe has real ones.

Outdoor tracks only, and not Southend (`CarSetup.BIG`). Game only.

Test: `tools/tour5_test.gd`.

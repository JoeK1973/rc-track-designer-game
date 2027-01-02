# The GT12, GT12 Evo and LMGT3

Four more 1:12 cars, like the LMP12 (`tools/lmp12/README.md`), each with a choice of bodies:

- **GT12 (13.5T 1S):** 13.5 turns on one cell, any tyres, 950 g at least. Its gearing, 38/76 for 65.2 mm a turn, is an estimate.
- **GT12 Evo (17.5T 1S):** 17.5 turns on one cell, control tyres (38 shore), 800 g at least. Its gearing, 46/72 for 83.3 mm
  a turn, is an estimate.
- **LMGT3 (25.5T 2S):** as run at Hednesford: a fixed-timing 25.5 turns on two cells, control tyres (38 shore), 730 g at least,
  172 mm at most. It starts on 39/76, 69.3 mm a turn (Jon's; the club suggests 40/77).
- **Mini Sport (25.5T 2S) and Mini Clubman (30.5T 2S):** `tools/mini/README.md`.

Ready to race they're taken to weigh 960, 860, 900 and 850 g. That, their grip and how hard they pull are estimates and need driving.

`TWELFTHS` in `car_setup.gd` has what differs: where each starts, and the settings its rules leave no choice of (the Evo's
and LMGT3's tyres, and the LMGT3's timing), which aren't on its setup sheet.

**Steering:** the GT12, the Evo and the LMGT3 are meant to steer alike, as only their motors and tyres differ: `DIFF_GRIP` and `SOLID_GRIP`, and their `grip`, `yaw` and `tuck`, are set so that at the same speed, power and steering the three turn alike (the LMGT3's numbers differ to make up for its solid axle and wide rear tyres). Change them together.

**Knocks** (every 1:12 car, the LMP12 and Minis too; Jon's, 1 Jan 2027): worked out layer by layer (`_give` in `car_physics.gd`), not from a set bounce. The shell
slides 1.5 mm on its posts and bends across the gap, then the bumper squashes while the pipe shifts on its hook and loop. The gap is 12 mm
in the middle of the nose and 7 at the bumper's ends: the GTF over Jon's LMGT3, its holes over the posts. The LMP12's 6 and the Mini's 10 are
estimates, and so is every stiffness. Outside the bumper it's back to the arms, beside a wheel it's the tyre. Lexan slides on PVC at 0.22 and
sticks at 0.35. What Jon says a real one does, which they're set by: an LMGT3 comes back about 5 cm from a square hit at speed, off the
throttle; the pipe gives and springs back; and at a shallow angle a car's drawn in and runs along the pipe.

**Sizes:** to the BRCA's 2026 rules: the GT12 165 mm over its wheels and wing on 26 mm tyres, the Evo 172 mm on 26 mm, both over 80 mm at the roof. The BRCA leaves the LMGT3's to the club: 172 mm, 26 mm tyres in front and 39 behind.

**Bodies:** each car has two to pick from, and more are coming.

- **GTF:** Phat Bodies' shell, with the owner's permission (Jon's, 1 Jan 2027). `python tools/gt12/gtf.py` makes it from
  `gtf_shell.npz`, the real shell's shape measured from photos of one with a ruler in them, to about half a millimetre. A bare
  shell springs out at the bottom, so each is drawn in to its class's width. Its creases are softer than the real one's. No car
  maker's names or badges go on it.
- **Coupe:** our own, about 350 mm long with its wing, in the proportions 1:12 GT shells share, a little different on each car.
  `python tools/gt12/stand_in.py` makes them and paints both bodies, with the LMP12's wheels and colours. `shell.py` has the shape: a curve round the car at every
  point along it, with the windows, lights, vents and wheel openings cut out.

**Another body:** the livery says which body a car has, so each body has liveries of its own. Add it to `EXTRA_BODIES` in
`liveries.gd`, its colours to `LIVERY_BASES` in `car_visual.gd` and to the END of `LIVERY_IDS` in `online_race.gd`, its model as
`<car>_<body>_car.glb`, then make the cards again (`tools/make_card_pictures.gd`).

Test: `tools/gt12_test.gd`.

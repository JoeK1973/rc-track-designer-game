# The GT12, GT12 Evo and LMGT3

Four more 1:12 cars, like the LMP12 (`tools/lmp12/README.md`), each with a body of our own:

- **GT12 (13.5T 1S):** 13.5 turns on one cell, any tyres, 950 g at least. Its gearing, 38/76 for 67.5 mm a turn, is an estimate.
- **GT12 Evo (17.5T 1S):** 17.5 turns on one cell, control tyres (38 shore), 800 g at least. Its gearing, 46/72 for 86.3 mm
  a turn, is an estimate.
- **LMGT3 (25.5T 2S):** as run at Hednesford: a fixed-timing 25.5 turns on two cells, control tyres (38 shore), 730 g at least,
  172 mm at most, and their suggested 40/77, 70.2 mm a turn.
- **Mini (25.5T 2S):** `tools/mini/README.md`.

Ready to race they're taken to weigh 960, 860, 900 and 850 g. That, their grip and how hard they pull are estimates and need driving.

`TWELFTHS` in `car_setup.gd` has what differs: where each starts, and the settings its rules leave no choice of (the Evo's
and LMGT3's tyres, and the LMGT3's timing), which aren't on its setup sheet.

**Bodies:** stand-ins of our own, about 350 mm long, which `python tools/gt12/stand_in.py` makes with the LMP12's wheels and paint.

Test: `tools/gt12_test.gd`.

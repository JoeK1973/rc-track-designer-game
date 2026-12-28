# The GT12 and the LMGT3

Two more 1:12 pan cars, the LMP12 (`tools/lmp12/README.md`) with GT bodies: 200 mm wheelbase, 172 mm wide, 43 mm tyres.

- **GT12 (17.5T 1S):** the BRCA's GT12 Evo: 17.5 turns on one cell, control tyres, 800 g at least. (The older GT12
  is 13.5 turns, 950 g and any tyres.) Its gearing, 46/72 for 86.3 mm a turn, is an estimate.
- **LMGT3 (25.5T 2S):** as run at Hednesford: a fixed-timing 25.5 turns on two cells, control tyres, 730 g at least,
  172 mm at most, and their suggested 40/77, 70.2 mm a turn.

Ready to race they're taken to weigh 860 and 900 g. That, their grip and how hard they pull are estimates and need driving.

`TWELFTHS` in `car_setup.gd` has what differs: where each starts, and the settings its rules leave no choice of (tyres on
both, and the LMGT3's timing), which aren't on its setup sheet.

**Bodies:** stand-ins of our own, about 350 mm long, which `python tools/gt12/stand_in.py` makes with the LMP12's wheels and paint.

Test: `tools/gt12_test.gd`.

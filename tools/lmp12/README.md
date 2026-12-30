# The LMP12

A 1:12 pan car for the "LMP12 (13.5T 1S)" class: 200 mm wheelbase, 172 mm wide, 870 g, foam tyres (40.5 mm front and 26 wide, 41.5 rear and 39 wide)
and 39/76 gears, a 66.9 mm rollout (figures from Jon's car). Those are measured; the rest (grip, springs,
inertia, the air pressing it down, how hard it pulls) is estimated, and needs driving and tuning.

**Body and chassis:** our own designs, their sizes and layout measured from Jon's photos of his cars (30 Dec 2026; the
photos aren't in the repo, and there are no makers' shapes, names or labels). Both need only numpy and Pillow, not Blender.

- `python tools/lmp12/stand_in.py` makes the body, `assets/models/lmp12_car.glb` (325 x 172 mm, 57 at the roof, 78 at the side
  dams), its detailed one, `lmp12_car_hi.glb` (open at the back, with clips on its posts), and the five plain colours,
  `assets/textures/livery/lmp12_*.jpg`. There are no paint jobs or template yet: when it has them, add it to `FOLDERS` and `FILES` in `liveries.gd`.
- `python tools/lmp12/chassis.py` makes the LMP12's, LMGT3's, GT12's and GT12 Evo's chassis, `assets/models/<car>_chassis.glb`: the
  same car with each class's gears, axle and wheels. The GT12's narrower back axle is worked out from the others', not from photos.
  Its rear pod turns about its ball as the back wheels move, and its track rods as they steer (`car_visual.gd`).

The Mini has no chassis of its own yet, as it's a different car.

**Handling:** the 1:12 pan cars (this, the GT12 and the LMGT3: `tools/gt12/README.md`) are worked out as the F1 car is
(`_derive_pan_car` in `car_setup.gd`, whose results for the F1 car are unchanged), from `LMP12_GRIP`, `SOLID_GRIP` or `DIFF_GRIP`, `TWELFTH_FEEL`, `TWELFTH_BRAKES`, `TWELFTHS`
and their lines in `CARS`. They share their settings, the `lmp12` part of a setup, each named after the F1 car's with
"lmp" in front; each class still has a setup and a baseline of its own. `car_feel.gd` has Test mode's numbers.

The foam tyres go by their shore (`SHORES`, 28 to 50, as Contact sell them), 35 at both ends on the LMP12. What each
point does to the grip and the feel (`SHORE_GRIP`, `SHORE_BITE`) is an estimate.

All of them turn in hard, tuck in at once off the power and take off hard, as their drivers have it (Jon, 29 Dec 2026): LMGT3
goes through the sweeper of an 18 x 8 m carpet track flat out. Their back tyres hold more on the brakes
(`TWELFTH_BRAKE_HOLD`), or that would spin them.

**Servos:** the same 0.10 s/60° servo in the LMP12, GT12, GT12 Evo and LMGT3: on one cell, the speed controller's BEC steps the voltage up to 6 V for it.

**Traction roll:** pushed sideways hard enough (`Derived.tuckAt`), the outside front tyre's sidewall folds under and trips the
car up. Softer foam and bigger tyres fold sooner, glue on the sidewalls (`GLUE`) later, and under 40 mm there's too little
foam to. `TWELFTHS` has where each class starts (`tuck`): the LMP12 never does it on 35s.

The front and rear tyres have a diameter each; only the rears change the rollout. The LMP12 and LMGT3 start with a solid
rear axle, the GT12 with a diff.

**The website doesn't have it:**

- Its setup sheet fields and `lmp12Help` were put straight into `data/setup_fields.json`. `tools/export_setup_fields.mjs`
  writes that file from the website's `carSetup.ts`, so running it takes them out until the website has them too.
- `"trial": true` on each class keeps its laps off the leaderboards. Take it out once the handling is settled and the website knows the class.
- Online their car numbers are 6, 7 and 8 (`CAR_IDS`): older versions, and the website, draw it as a touring car.

Test: `tools/lmp12_test.gd`.

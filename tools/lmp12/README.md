# The LMP12

A 1:12 pan car for the "LMP12 (13.5T 1S)" class: 200 mm wheelbase, 172 mm wide, 870 g, 43 mm foam tyres
and 39/76 gears, a 69.3 mm rollout (figures from Jon's car). Those are measured; the rest (grip, springs,
inertia, the air pressing it down, how hard it pulls) is estimated, and needs driving and tuning.

**Body:** a stand-in. `python tools/lmp12/stand_in.py` (numpy and Pillow, no Blender) makes
`assets/models/lmp12_car.glb` and the five plain colours, `assets/textures/livery/lmp12_*.jpg`. It's our own
simple shape, to EFRA's 1:12 limits and the size real shells are (325 x 173 mm, 55 mm at the roof, 72 mm side dams),
with no detailed model, chassis, paint jobs or template yet. When it has them, take it out of `STAND_INS` in
`car_visual.gd`, add it to `CHASSIS` there and to `FOLDERS` and `FILES` in `liveries.gd`.

**Handling:** the 1:12 pan cars (this, the GT12 and the LMGT3: `tools/gt12/README.md`) are worked out as the F1 car is
(`_derive_pan_car` in `car_setup.gd`, whose results for the F1 car are unchanged), from `SOLID_GRIP` or `DIFF_GRIP`, `TWELFTH_FEEL`, `TWELFTH_BRAKES`, `TWELFTHS`
and their lines in `CARS`. They share their settings, the `lmp12` part of a setup, each named after the F1 car's with
"lmp" in front; each class still has a setup and a baseline of its own. `car_feel.gd` has Test mode's numbers.

The foam tyres go by their shore (`SHORES`, 28 to 50, as Contact sell them), 35 at both ends on the LMP12. What each
point does to the grip and the feel (`SHORE_GRIP`, `SHORE_BITE`) is an estimate.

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

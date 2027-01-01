# The 1:12 Mini

One car, two classes, to Mini Masters' rules (https://rcvision.co.uk/mini-masters-rules): 175 mm between the
axles, 161 mm wide at most, 840 g at least, a solid axle, 32 pitch gears (24/40 at most) and no dampers.

- **Mini Sport** (`mini`): 25.5 turns on two cells, 1600 kv and 86 W (Hobbywing's), 22/40 gears, 76.0 mm a turn.
- **Mini Clubman** (`miniclub`): 30.5 turns, 1200 kv, 24/40. Surpass's table stops at 25.5 turns; scaling it gives about 1350,
  but the real Clubmans were further behind the Sports than that makes them. An estimate until we have a rated figure.

Its settings, handling and body are `mini`'s in `TWELFTHS` and `CARS` (`car_setup.gd`; `same_as` says a Clubman is a Mini). The
settings its rules don't allow aren't on its sheet, and `setup_fields.json` gives the rest its own choices ("own").

It starts on 45 shore fronts with half their sidewalls glued, and 35 shore rears, both 44 mm, with no drag brake.
Its handling was settled on 46 and 48 mm tyres (`sized`), so what smaller ones change is worked out from those.
A driver who races one runs 41.5 to 44.5 mm, and 43 at most at the Forest of Dean, where there's most grip: on high grip, 46 mm
fronts of 40 shore roll it without glue, and 43s don't. It has 28° of steering, turns in 1.24 m at a crawl and has a
0.10 s/60° servo.

**Handling** (from driving it, 30 Dec 2026):

- It turns tighter than the LMGT3, most of all in slow corners, as it's shorter.
- Off the power it slows a lot with no drag brake set (`coast`), which is what turns it into a tight corner. The computer
  drivers keep a little power on to hold its speed (`feather`).
- How hard it pulls and brakes are estimates.

**Bodies:** two to pick from, as the GTs have (`tools/gt12/README.md` says how to add more).

- **Mad Mini Max:** Phat Bodies' shell, with the owner's permission (Jon's, 1 Jan 2027). `mad_mini_max_shape.py` has its shape, measured from
  114 photos of a real one with a tape measure in them, to about half a millimetre, and `mad_mini_max.py` makes the model and its paint
  (`python tools/mini/mad_mini_max.py`). A shell gives, so its back wings are pushed out 1.8 mm to cover tyres as wide as the rules allow. The real
  one's stickers are left off, and no car maker's names or badges go on it. Its back lights are ours: a real one has them only as shapes.
- **Hatch:** a small hatchback of our own, 162 mm wide, from `stand_in.py`.

It has no chassis of its own yet.

Test: `tools/gt12_test.gd`.

# The 1:12 Mini

The "Mini (25.5T 2S)" class, to Mini Masters' Sport rules (https://rcvision.co.uk/mini-masters-rules): 175 mm between the
axles, 161 mm wide at most, 840 g at least, a solid axle, 32 pitch gears (24/40 at most) and no dampers. It's one of the 1:12
cars in `TWELFTHS` (`car_setup.gd`); the settings its rules don't allow aren't on its sheet, and `setup_fields.json` gives the
rest its own choices ("own").

It starts on 45 shore fronts with half their sidewalls glued, at 46 mm, and 35 shore rears at 48 mm; 22/46 gears, 72.1 mm a
turn. It has 28° of steering, turns in 1.24 m at a crawl and a 0.10 s/60° servo. How hard it pulls is an estimate. Its handling is as the first version's was on 40.5/41.5 mm tyres, which Jon found nearer to the real car on 46/48 (30 Dec 2026).

`stand_in.py` makes its body, a small hatchback of our own, 162 mm wide.

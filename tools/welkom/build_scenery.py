"""Welkom RC Arena's scenery, tracks/welkom/welkom.glb, from shape.py and photos of it. It's indoors: the hall's walls
and roof only show from inside, so the sun still gets in and lights it evenly.

    python tools/welkom/build_scenery.py      (after tools/make_racing_lines.gd)
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "outdoor_kit"))
from draw import *

MATERIALS.update({"Red infield": dict(c=(.62, .045, .03), t=S + "painted_tarmac.png", m=2.0, r=.8), "Kerb orange": dict(c=(.84, .20, .02), r=.75), "Wall white": dict(c=(.74, .74, .73), t=S + "wall_paint.png", m=3.0, r=.9), "Roof inside": dict(c=(.16, .165, .18), t=S + "roof_sheets.png", m=1.6, r=.8), "Truss": dict(c=(.035, .036, .04), r=.7), "White steel": dict(c=(.80, .80, .79), r=.5), "Walk green": dict(c=(.05, .30, .07), t=S + "painted_tarmac.png", m=2.0, r=.9), "Shop light": dict(c=(.70, .76, .80), r=.3), "Stock": dict(c=(.18, .24, .34), r=.7)})
T = Track("welkom"); at, t = T.at, T.t; L = T.lap; floor = Polygon(at(t.WALLS[0])); x0, z0, x1, z1 = floor.bounds; hz = T.size[1] - .5
T.ground(floor, (.085, .087, .092), .32, 2.2)
T.paint(floor.difference(L.edge), "Red infield"); T.islands("Red infield"); T.lines(.22); T.kerbs(("Kerb orange", "Kerb yellow"), .45)
T.boards(t.BOARDS[:-2], ("Kerb red", "Kerb white"), 1.0, .05, .06); T.boards(t.BOARDS[-2:], ("Kerb orange", "Kerb yellow"), 1.2, .14, .16)
T.start_line(checks=.32); T.boxes(.6, .34, .05)
sx0, sz0, sx1, sz1 = t.stand(); hall = box(x0 - 3.0, z0 - 1.0, x1 + 3.0, hz)
flat("Paving", "Walk green", hall.difference(floor), .003)
T.hall(x0 - 3.0, z0 - 1.0, x1 + 3.0, hz, 7.0, "Wall white", "Roof inside", "Truss", 1.4, 10)
T.banners([(x0 - 2.6, z0 - .93), (x1 + 2.6, z0 - .93)], 2.0, .9, 5.4); T.banners([(x0 - 2.6, z0 - .93), (x1 + 2.6, z0 - .93)], 2.2, 3.2, 8.2)
for x in (x0 - 2.93, x1 + 2.93): T.banners([(x, z0), (x, hz - 1)], 2.2, .9, 5.4); T.banners([(x, z0), (x, hz - 1)], 1.9, 3.4, 7.5)
T.boards([[(20, 18), (1544, 18), (1544, 742), (20, 742), (20, 18)]], ("Kerb white", "Kerb red"), 1.6, .10, .12)
T.fence([(x0, z1 + .5), (x1, z1 + .5)], .95, 2.0, "White steel", 0, (.5, 1.0))
# The stand: a white balcony over the shop's glass front, a row of plain flags along it and stairs down at both ends.
T.stand("White steel", "White steel", "White steel", 8, None, rail=(.35, .7, 1.05)); w = sx1 - sx0
for i in range(18): X = sx0 + w * (i + .5) / 18; block("Rostrum", banner(), X, sz0 - .05, t.DECK - 1.15, w / 18 - .08, .02, .85, 0, True)
for s in (-1, 1):
    for i in range(16): X = (sx0 if s < 0 else sx1) + s * (.15 + i * .29); block("Rostrum", "White steel", X, sz0 + .8, t.DECK * (15 - i) / 16, .29, 1.2, .05, 0, True)
    for z in (sz0 + .2, sz0 + 1.4): e = (sx0 if s < 0 else sx1); pole((e, t.DECK + 1.0, z), (e + s * 4.6, 1.0, z), .04, "White steel", "Rostrum"); [block("Rostrum", "White steel", e + s * (.1 + k * 1.1), z, max(0, t.DECK * (1 - k * .24)), .05, .05, 1.0) for k in range(5)]
g = sz1 + .1; block("Shop", "Shop light", (sx0 + sx1) / 2, g + 3.0, .02, w + 8, .1, 2.9)
for i in range(24): block("Shop", "Stock", sx0 - 3 + i * (w + 6) / 23, g + 2.7, .5, .75, .3, rng.uniform(1.2, 2.2))
for x in np.linspace(sx0 - 4, sx1 + 4, 14): block("Shop", "Truss", x, g, 0, .08, .08, 3.0)
for y in (0, 2.95): block("Shop", "Truss", (sx0 + sx1) / 2, g, y, w + 8, .1, .1)
block("Shop", "White steel", (sx0 + sx1) / 2, g - 1.2, .75, w - 1, .6, .06, 0, True); block("Shop", "Wall white", (sx0 + sx1) / 2, g - 1.2, 0, w - 1.2, .1, .75)
for i in range(16): block("Shop", "Dark steel", sx0 + 1 + i * (w - 2) / 15, g - .6, 0, .42, .42, .46)
flat("Ground", "Concrete", Point(40, 25).buffer(300).difference(hall), -.02)
T.save()

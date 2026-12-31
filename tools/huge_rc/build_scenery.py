"""Huge RC Circuit's scenery, tracks/huge_rc/huge_rc.glb, from shape.py and photos and a film of it. It's indoors: the
hall's walls and roof only show from inside, so the sun still gets in and lights it evenly.

    python tools/huge_rc/build_scenery.py      (after tools/make_racing_lines.gd)
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "outdoor_kit"))
from draw import *

MATERIALS.update({"Pale paint": dict(c=(.52, .56, .54), t=S + "painted_tarmac.png", m=2.2, r=.85), "Dark paint": dict(c=(.115, .115, .125), t=S + "painted_tarmac.png", m=2.2, r=.9), "Wall sheet": dict(c=(.46, .47, .46), t=S + "roof_sheets.png", m=1.8, r=.7), "Roof inside": dict(c=(.56, .57, .58), t=S + "roof_sheets.png", m=1.6, r=.7), "Truss": dict(c=(.30, .31, .33), r=.6), "Stand yellow": dict(c=(.86, .66, .16), t=S + "wall_paint.png", m=2.4, r=.85), "Stand trim": dict(c=(.90, .60, .02), r=.6), "Window blue": dict(c=(.05, .12, .26), r=.2), "Rail white": dict(c=(.82, .82, .80), r=.6), "Old floor": dict(c=(.50, .49, .46), t=S + "concrete.png", m=2.4, r=.9), "Door orange": dict(c=(.74, .30, .07), r=.8)})
T = Track("huge_rc"); at, t = T.at, T.t; L = T.lap; floor = Polygon(at(t.WALLS[0])); x0, z0, x1, z1 = floor.bounds; hz = T.size[1] - .5
T.ground(floor, (.20, .20, .205), .30, 2.0)
T.paint(floor.difference(L.edge), "Dark paint"); T.islands("Dark paint", (0, 2, 3, 5)); T.islands("Pale paint", (1, 4)); T.lines(.07, edge=False)
dark = [Polygon(at([(600, 290), (740, 370), (770, 400), (728, 442), (590, 432), (606, 365)])), Polygon(at([(400, 640), (466, 560), (520, 572), (516, 698), (330, 698)]))]
flat("Islands", "Dark paint", unary_union(dark).intersection(L.edge), .0035)
T.kerbs(long=.42); T.boards(t.BOARDS, ("Rail white",), 2.4, .08, .07); T.start_line(checks=.24); T.boxes(.6, .32, .05)
for i in range(6): q = at([(520, 574 + i * 20)])[0]; block("Kerbs", ("Kerb red", "Kerb white")[i % 2], q[0], q[1], 0, .22, .22, .05)
for i in range(7): q = box(*at([(1060, 598)])[0], *at([(1088, 696)])[0]); flat("Track_lines", "Kerb red", box(q.bounds[0], q.bounds[1] + i * .55, q.bounds[2], q.bounds[1] + i * .55 + .28), .0085)
hall = box(x0 - 1.2, z0 - 1.2, x1 + 1.2, hz); flat("Paving", "Old floor", hall.difference(floor), .003)
# The hall: ribbed walls that stop short of the roof, which is a low arch, 7 m at the sides and 10 in the middle.
T.hall(x0 - 1.2, z0 - 1.2, x1 + 1.2, hz, 7.0, "Wall sheet", "Roof inside", "Truss", 3.0, 10, openings=0.0)
for u in range(11):  # the clear strips across the roof, which are what's bright in there
    X = x0 - 1.0 + (x1 - x0 + 2.0) * (u + .5) / 11
    for i in range(16): a, b = i / 16, (i + 1) / 16; Z = lambda q: z0 - 1.2 + (hz - z0 + 1.2) * q; Y = lambda q: 6.97 + 3.0 * (1 - (2 * q - 1) ** 2); face("Hall", "Lamp", [(X - .35, Y(a), Z(a)), (X + .35, Y(a), Z(a)), (X + .35, Y(b), Z(b)), (X - .35, Y(b), Z(b))])
face("Hall", "Lamp", [(x0 - 1, 1.2, z0 - 1.12), (x1 + 1, 1.2, z0 - 1.12), (x1 + 1, 2.7, z0 - 1.12), (x0 - 1, 2.7, z0 - 1.12)])  # (daylight under the banners)
T.banners([(x0 - .6, z0 - 1.05), (x1 + .6, z0 - 1.05)], 2.6, 2.8, 5.6)
for x in (x0 - 1.1, x1 + 1.1): T.banners([(x, z0), (x, z1 + 4)], 2.4, 3.0, 5.2); T.banners([(x, z0), (x, z1 + 4)], 1.8, .7, 5.2)
rim = [(x0 - .05, z1), (x0 - .05, z0 - .05), (x1 + .05, z0 - .05), (x1 + .05, z1)]; T.wall(rim, .55, "Rail white", .10); T.banners([(p[0] + (.07 if p[0] < 20 else -.07), p[1] + (.07 if p[1] < 20 else 0)) for p in rim], .42, .08, 3.4)
T.wall([(x0, z1 + .06), (x1, z1 + .06)], .30, "Rail white", .10)
# The stand's side: two storeys of yellow offices the length of the hall, with the drivers' balcony built out from it.
T.stand("Old floor", "Truss", "Stand trim", 6, None, rail=(.35, .7, 1.05)); sx0, sz0, sx1, sz1 = t.stand(); g = sz1 + .1
block("Offices", "Stand yellow", (x0 + x1) / 2, g + 3.0, 0, x1 - x0 + 1.6, 6, 6.4); block("Offices", "Stand trim", (x0 + x1) / 2, g - .1, t.DECK - .15, x1 - x0 + 1.6, .3, .5, 0, True)
for i in range(18):
    X = x0 + 1.8 + i * (x1 - x0 - 3.6) / 17
    if i % 5 != 2: block("Offices", "Window blue", X, g - .01, 1.0, 2.0, .06, 1.2)
    else: block("Offices", "Door orange", X, g - .01, 0, 2.4, .06, 2.4)
    block("Offices", "Window blue", X, g - .01, t.DECK + 1.0, 2.0, .06, 1.2)
T.banners([(sx0, sz0 - .04), (sx1, sz0 - .04)], .95, t.DECK + .05, 4.4); T.banners([(x0 + 1, g - .3), (sx0 - .6, g - .3)], .8, t.DECK + .1, 4.0); T.banners([(sx1 + .6, g - .3), (x1 - 1, g - .3)], .8, t.DECK + .1, 4.0)
for s in (-1, 1):
    for i in range(14): X = (sx0 if s < 0 else sx1) + s * (.15 + i * .28); block("Rostrum", "Truss", X, sz1 - .7, t.DECK * (13 - i) / 14, .28, 1.0, .05, 0, True)
flat("Ground", "Concrete", Point(39, 23).buffer(300).difference(hall), -.02)
T.save()

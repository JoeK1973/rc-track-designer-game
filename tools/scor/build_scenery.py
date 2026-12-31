"""SCOR Raceway's scenery, tracks/scor/scor.glb, from shape.py, the satellite picture and Jon's photos of it.

    python tools/scor/build_scenery.py      (after tools/make_racing_lines.gd)
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "outdoor_kit"))
from draw import *

MATERIALS.update({"Rail": dict(c=(.84, .84, .82), r=.5), "Rail end": dict(c=(.05, .05, .055), r=.7), "Disc white": dict(c=(.82, .82, .80), t=S + "painted_tarmac.png", m=.5, r=.6), "Disc yellow": dict(c=(.86, .66, .04), r=.6), "Disc red": dict(c=(.66, .07, .06), r=.6), "Grey timber": dict(c=(.36, .39, .44), t=S + "wall_paint.png", m=.9, r=.9), "Lattice": dict(c=(.84, .85, .86), r=.7), "Stand roof": dict(c=(.60, .60, .57), r=.85), "Lamp yellow": dict(c=(.80, .58, .05), r=.5), "Path": dict(c=(.70, .68, .63), t=S + "concrete.png", m=2.4, r=.92), "Shade": dict(c=(.72, .66, .54), r=.9),
                  "Tent blue": dict(c=(.05, .14, .42), r=.8), "Tent red": dict(c=(.50, .06, .07), r=.8), "Tent white": dict(c=(.86, .86, .85), r=.8), "Tent black": dict(c=(.08, .085, .10), r=.8)})
T = Track("scor"); at, t = T.at, T.t; L = T.lap; rim = at(t.WALLS[0]); yard = Polygon(rim); x0, z0, x1, z1 = yard.bounds
T.ground(yard, (.215, .21, .215), .30, 1.8, .9)
# The plastic rails, in lengths with black ends, and the rows of discs.
for p in t.PIPES.values():
    p = at(p)
    for u, v in zip(p, p[1:]):
        d = v - u; far = np.hypot(*d); n = max(1, round(far / 5.1)); turn = np.arctan2(d[1], d[0])
        for i in range(n):
            m = u + d * (i + .5) / n; block("Timbers", "Rail", m[0], m[1], 0, far / n - .16, .13, .10, turn)
            for e in (i / n * far + .06, (i + 1) / n * far - .06): q = u + d / far * e; block("Timbers", "Rail end", q[0], q[1], 0, .12, .14, .105, turn)
YELLOW = {"warc": (7,), "wb": (12,), "nd": (0, 5, 9, 15), "ring": (0,), "hook": (8,), "sd": (2, 5), "se": (2,), "cd": (0,), "big": (8, 9, 17), "warm": (3, 4)}; RED = {"earc": (1, 3, 5, 7, 8), "cd": (1, 3, 6, 8), "big": (12,), "wb": (13, 14)}
for k, c in t.CHAINS.items():
    p = [q for q in at(c)] if k != "warm" else [q for q, _ in T.run(at(c)[1:-1], .42)]
    for i, q in enumerate(p):
        if yard.contains(Point(q)): mat = "Disc yellow" if i in YELLOW.get(k, ()) else "Disc red" if i in RED.get(k, ()) else "Disc white"; flat("Discs", mat, Point(q).buffer(t.DISC, 10), .0085 + .0006 * (i % 3)); flat("Discs", "Rail end", Point(q).buffer(.022, 4), .0115)
T.start_line(wide=.05)
# A concrete footing and chain link round it, with plain banners on the inside of the ends.
T.wall(rim, .12, "Concrete", .22); T.fence(rim, 1.15, 2.6, "Steel", .13, (.05, 1.0), .1, thick=.035)
inside = np.array(yard.buffer(-.10, join_style="mitre").exterior.coords); T.banners([(x1 - .16, z0 + 2.0), (x1 - .16, z1 - 2.2)], .75, .25, 2.4); T.banners([(x0 + .16, z0 + 2.0), (x0 + .16, z1 - 2.2)], .75, .25, 2.4); T.banners([(x0 + 10, z0 + .16), (x0 + 16, z0 + .16)], .8, .25, 6.0, mats=("Kerb white",)); T.banners([(x0 + 21, z0 + .16), (x0 + 27, z0 + .16)], .8, .25, 6.0, mats=("Kerb white",))
for x in (x0 + 2, x0 + 12, x0 + 23, x1 - 2): T.lamp(x, z0 - .5, 6.5, "Lamp yellow", 1)
for x in (x0 - .5, x1 + .5): T.lamp(x, (z0 + z1) / 2, 6.5, "Lamp yellow", 1, 1.57)
# The drivers' stand: grey timber under a pale roof, white lattice in front, and stairs at the west end.
sx0, sz0, sx1, sz1 = t.stand(); T.stand("Grey timber", "Grey timber", None, 6, "flat", 2.7, (1.0,)); w = sx1 - sx0
for i in range(int(w / .16)): X = sx0 + .08 + i * .16; block("Rostrum", "Lattice", X, sz0 + .02, .1, .035, .03, t.DECK - .3)
for y in np.arange(.2, t.DECK - .2, .16): block("Rostrum", "Lattice", (sx0 + sx1) / 2, sz0 + .02, y, w, .03, .035)
for i in range(4): X = sx0 + w * (i + .5) / 4; block("Rostrum", banner(), X, sz0 - .03, .5, 1.8, .03, .8, 0, True)
for i in range(12): X = sx0 - .15 - i * .29; block("Rostrum", "Grey timber", X, sz1 - .9, t.DECK * (11 - i) / 12, .29, 1.2, .05, 0, True)
for z in (sz1 - 1.5, sz1 - .3): pole((sx0, t.DECK + 1.0, z), (sx0 - 3.5, 1.0, z), .05, "Grey timber", "Rostrum"); [block("Rostrum", "Grey timber", sx0 - .1 - k * 1.1, z, max(0, t.DECK - .75 * k), .09, .09, 1.0) for k in range(4)]
# South: a concrete yard with shade sails over the pits. North: tents on the grass, big pines, the road and its hedge.
yard2 = box(x0 - 1, z1 + .1, x1 + 3, z1 + 9); flat("Paving", "Path", yard2.difference(yard), .004); path = LineString([(x1 + 3.5, -30), (x1 + 3.5, z1 - 1), (x1 - 4, z1 + 9)]).buffer(.8); flat("Paving", "Path", path.difference(unary_union([yard, yard2])), .006)
for i, x in enumerate(np.arange(x0 + 3, x1, 9)):
    c = (x + 3.5, z1 + 12.5); [pole((c[0] + a, 0, c[1] + b), (c[0] + a, 3.0, c[1] + b), .06, "Steel") for a in (-4, 4) for b in (-3, 3)]
    for s in (-1, 1): q = [(c[0] - 4.3, 2.9, c[1] + s * 3.4), (c[0] + 4.3, 2.9, c[1] + s * 3.4), (c[0] + 4.3, 3.8, c[1]), (c[0] - 4.3, 3.8, c[1])]; outer("Buildings", "Shade", q, (c[0], 0, c[1])); outer("Buildings", "Shade", [(a, b - .05, e) for a, b, e in q], (c[0], 9, c[1]))
    for k in (-2, 0, 2): block("Buildings", "Tent white", c[0] + k, c[1], .72, 1.6, .75, .04, 0, True); block("Buildings", "Dark steel", c[0] + k, c[1], 0, .08, .5, .72)
for i in range(9):
    c = (x0 + 1 + i * 4.3, z0 - 5.4 - (i % 2) * .8); m = ("Tent blue", "Tent white", "Tent blue", "Tent red", "Tent black")[i % 5]; [pole((c[0] + a, 0, c[1] + b), (c[0] + a, 2.1, c[1] + b), .025, "Dark steel") for a in (-1.4, 1.4) for b in (-1.4, 1.4)]
    k = [(c[0] + a * 1.5, 2.05, c[1] + b * 1.5) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for a, b in zip(k, k[1:] + k[:1]): q = [a, b, (c[0], 3.0, c[1]), (c[0], 3.0, c[1])]; outer("Tents", m, q, (c[0], 1.5, c[1])); outer("Tents", m, [(e, y - .04, g) for e, y, g in q], (c[0], 9, c[1]))
    block("Tents", "Tent white", c[0], c[1], .72, 1.8, .75, .04, 0, True)
road = LineString([(-60, z0 + 26), (-30, z0 - 2), (-8, z0 - 14.5), (16, z0 - 17), (62, z0 - 17), (68, z0 - 12), (69, 70)]).buffer(3.6); flat("Roads", "Road", road, .012)
fleet = cars(); [park(fleet[(i * 5 + 2) % len(fleet)], x0 + 4 + i * 5.4, z0 - 14.4, 0) for i in range(7)]
near = unary_union([yard, yard2]); T.far_ground(near.buffer(.03), "Lawn grass", hills=((330, 26, 200, 340),))
for x, z, h in ((x0 - 4, z0 - 2.6, 12), (x0 + 6.5, z0 - 2.4, 13), (x0 + 14, z0 - 3.0, 12), (x0 + 21, z0 - 2.2, 14), (x0 + 30, z0 - 2.6, 15), (x1 + 2, z0 - 3.5, 12), (x0 - 6, z0 + 6, 11), (x0 - 5, z1 - 3, 11), (x1 + 6.5, z0 + 5, 11)): tree(x, z, h, 7.5, "Leaves pine", 230, .55, .30, .42)
clear = unary_union([road.buffer(1), near.buffer(3), path.buffer(1)]); T.wood(box(-30, z0 - 34, 66, z0 - 21.5), 60, (4, 8), (4, 6), ("Leaves park", "Leaves pine"), 44, .8, clear); T.wood(box(-32, 10, x0 - 6, 52), 26, (5, 9), (4, 6.5), ("Leaves park", "Leaves pine"), 44, .9, clear); T.wood(box(-20, z1 + 20, 64, z1 + 34), 36, (4, 8), (4, 6), ("Leaves park", "Leaves dark"), 44, .9, clear)
for i in range(6): x = -30 + i * 26; block("Buildings", ("Tent white", "Shade", "Path")[i % 3], x, z0 - 62, 0, 22, 18, 7 + (i % 3)); block("Buildings", "Glass", x, z0 - 62, 2.5, 22.1, 18.1, 1.4)
T.save()

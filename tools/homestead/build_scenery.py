"""Homestead's scenery, tracks/homestead/homestead.glb, from shape.py and video and photos of it.

    python tools/homestead/build_scenery.py      (numpy, shapely, mapbox_earcut)

Run it after tools/make_racing_lines.gd: the rubbered line is laid along the racing line.
"""
import json, os, sys
import numpy as np
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "outdoor_kit"))
from kit import *
from shape import *

S = "stalbans/stalbans_"
MATERIALS.update({
    "Asphalt": dict(c=(.83, .81, .82), t=S + "pale_tarmac.png", n=S + "asphalt_normal.png", m=2.2, r=.95),
    "Old concrete": dict(c=(.86, .85, .83), t=S + "pale_tarmac.png", m=4.0, r=.95),
    "Island green": dict(c=(.05, .44, .31), t=S + "painted_tarmac.png", m=2.4, r=.8),
    "Board green": dict(c=(.03, .33, .22), t=S + "painted_tarmac.png", m=.8, r=.75),
    "Board red": dict(c=(.62, .05, .05), t=S + "painted_tarmac.png", m=.8, r=.75),
    "Red paint": dict(c=(.66, .06, .06), t=S + "painted_tarmac.png", m=.8, r=.8),
    "White line": dict(c=(.88, .88, .86), t=S + "painted_tarmac.png", m=.8, r=.8),
    "Yellow paint": dict(c=(.72, .55, .06), t=S + "painted_tarmac.png", m=.8, r=.8),
    "Rubber hose": dict(c=(.035, .035, .04), r=.8),
    "Dry grass": dict(c=(1.0, .76, .52), t=S + "grass_albedo.png", m=3.0, r=1.0),
    "Dirt": dict(c=(.74, .70, .62), t=S + "pale_tarmac.png", m=3.4, r=1.0),
    "Stand steel": dict(c=(.34, .35, .37), r=.6),
    "Stand floor": dict(c=(.60, .61, .64), t=S + "pale_tarmac.png", m=1.6, r=.85),
    "Stand roof": dict(c=(.86, .87, .88), t=S + "roof_sheets.png", m=1.4, r=.6),
    "Shed teal": dict(c=(.10, .52, .50), t=S + "roof_sheets.png", m=1.6, r=.7),
    "Shed white": dict(c=(.84, .85, .85), t=S + "roof_sheets.png", m=1.6, r=.7),
    "Container red": dict(c=(.45, .13, .08), t=S + "roof_sheets.png", m=1.0, r=.7),
    "Galvanised": dict(c=(.62, .64, .66), r=.45),
    "Fence mesh": dict(c=(.75, .77, .78), t=S + "fence_mesh.png", leaf=True, m=.6),
    "Palm": dict(c=(.16, .27, .08), r=.9),
    "Leaves scrub": dict(c=(.74, .80, .52), t=S + "leaves_bright.png", leaf=True),
    "Far trees": dict(c=(1.0, 1.0, .85), t=S + "foliage_mass.png", m=9.0, r=1.0),
    "Grandstand": dict(c=(.62, .66, .72), r=.8),
})
for i in range(5):  # (the dark line, laid in bands, each darker than the one it's on)
    k = .70 - .115 * i
    MATERIALS["Rubbered asphalt %d" % i] = dict(c=(k * .97, k * .97, k), t=S + "pale_tarmac.png", n=S + "asphalt_normal.png", m=2.2, r=.92)
BANNERS = [(.75, .75, .72), (.10, .10, .12), (.62, .08, .08), (.08, .22, .45), (.80, .62, .10), (.10, .42, .40)]
for i, c in enumerate(BANNERS):
    MATERIALS["Banner %d" % i] = dict(c=c, r=.7)

M = lambda P: at(P)  # px to m


def timber(points, mat, wide, high, metres=False):
    """A board along each stretch, its top and both sides."""
    p = np.asarray(points, float) if metres else at(points)
    for a, b in zip(p, p[1:]):
        d = b - a; long = np.hypot(*d); mid = (a + b) / 2
        block("Timbers", mat(mid) if callable(mat) else mat, mid[0], mid[1], 0, long + .002, wide, high, np.arctan2(d[1], d[0]))


def track():
    outside, inside = (Polygon(at(p)) for p in lap_edges())
    lap = outside.difference(inside)
    pad = Polygon(at(PAD))
    boards = Polygon(at(OUTER_BOARDS[0]))
    pit = Polygon(at(np.vstack([smooth(PIT_IN), smooth(PIT_OUT)[::-1]]))).buffer(0)
    pit = pit.union(Polygon(at([(794, 445), (793, 505), (773, 505), (773, 488)]))).difference(lap)
    flat("Asphalt", "Asphalt", boards)
    flat("Old_concrete", "Old concrete", pad.difference(boards))
    aprons = unary_union([LineString(at(smooth(p))).buffer(w, cap_style="flat") for p, w in APRONS]).difference(lap)
    aprons = aprons.intersection(boards).difference(pit)
    infield = boards.difference(unary_union([lap, pit, aprons]))
    flat("Islands", "Island green", infield, .003)
    # Rubber, along the racing line.
    path = os.path.join(TRACKS, "..", "assets", "lines", "homestead.json")
    p = np.array(json.load(open(path))["points"]); ring = LineString(np.vstack([p, p[:1]]))
    for i, w in enumerate((2.25, 1.95, 1.62, 1.28, .85)):
        flat("Rubber", "Rubbered asphalt %d" % i, ring.buffer(w).intersection(lap).simplify(.01), .001 * (i + 1))
    # White lines on the lap's edges; the one round the first corner is dashed.
    dashed = Polygon(at([(890, 130), (1000, 130), (1000, 222), (986, 222), (890, 150)]))
    edge = unary_union([Polygon(at(q)).exterior for q in lap_edges()]).buffer(.05)
    pit_line = LineString(at(smooth(PIT_OUT))).buffer(.05)
    flat("Track_lines", "White line", unary_union([edge.difference(dashed), pit_line]).intersection(boards), .007)
    arc = LineString(at(smooth(OUTSIDE[4:14])))
    for d in np.arange(0, arc.length, 1.55):
        c = LineString([arc.interpolate(d + k) for k in (0, .5, 1.05)]).buffer(.06, cap_style="flat").intersection(dashed)
        if not c.is_empty: flat("Track_lines", "White line", c, .007)
    # The painted kerbs: white, with red bars across and a red strip along the back.
    flat("Kerbs", "White line", aprons, .008)
    for q, w in APRONS:
        l = LineString(at(smooth(q)))
        bars = []
        for d in np.arange(.2, l.length - .1, .85 if l.length > 3 else .4):
            a, b = np.array(l.interpolate(d - .05).coords[0]), np.array(l.interpolate(d + .05).coords[0])
            n = b - a; n = np.array([-n[1], n[0]]) / np.hypot(*n); m = (a + b) / 2
            bars.append(LineString([m - n * w, m + n * w]).buffer(.075, cap_style="flat"))
        flat("Kerbs", "Red paint", unary_union(bars).intersection(aprons), .010)
    for x, y in DASHES:
        (a, b) = at([(x, y)])[0]; flat("Track_lines", "White line", box(a - .29, b - .035, a + .29, b + .035), .009)
    # The timing loop: a thin line where it was cut in, chequers over the middle of it, and its lead outside the boards.
    a, b = at(START); d = (b - a) / np.hypot(*(b - a)); n = np.array([-d[1], d[0]]); s = .15
    flat("Track_lines", "Rubber hose", LineString([a, b]).buffer(.012, cap_style="flat"), .0075)
    for i in range(14):
        for j in range(3):
            c = a + d * (np.hypot(*(b - a)) - .45 - s * (i + .5)) + n * s * (j - 1)
            if (i + j) % 2: flat("Track_lines", "White line", Polygon([c + d * s / 2 * u + n * s / 2 * v for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]), .009)
    flat("Track_lines", "White line", LineString(at([(902.5, 613), (902.5, 655)])).buffer(.05, cap_style="flat"), .004)
    red = aprons.buffer(.12)
    paint = lambda m: "Board red" if red.contains(Point(m)) else "Board green"
    for b in INNER_BOARDS:
        l = LineString(at(b)); n = max(2, round(l.length / .9) + 1)  # (short ones, so the red ends where the kerb does)
        s = sorted(set(np.linspace(0, l.length, n)) | {l.project(Point(q)) for q in at(b)})
        timber([l.interpolate(d).coords[0] for d in s], paint, .09, .09, True)
    for b in OUTER_BOARDS:
        timber(b, "Board green", .03, .285)
    for h in HOSES:
        q = at(smooth(h))
        for a, b in zip(q, q[1:]):
            limb("Lane_hoses", np.array([a[0], .05, a[1]]), np.array([b[0], .05, b[1]]), .05, .05, 8, "Rubber hose")
    return pad


def fence(points, high=1.8):
    p = at(points)
    for a, b in zip(p, p[1:]):
        long = np.hypot(*(b - a)); n = max(1, round(long / 3))
        face("Track_fence", "Fence mesh", [(a[0], .04, a[1]), (b[0], .04, b[1]), (b[0], high, b[1]), (a[0], high, a[1])], [(0, high / .6), (long / .6, high / .6), (long / .6, 0), (0, 0)])
        for i in range(n + 1):
            q = a + (b - a) * i / n; pole(q[0], q[1], 0, high + .05, .025)
        pole2((a[0], high, a[1]), (b[0], high, b[1]), .02)


def pole(x, z, y0, y1, r, mat="Galvanised", node="Track_fence"):
    limb(node, np.array([x, y0, z]), np.array([x, y1, z]), r, r, 6, mat)


def pole2(a, b, r, mat="Galvanised", node="Track_fence"):
    limb(node, np.array(a, float), np.array(b, float), r, r, 6, mat)


def stand():
    """The drivers' stand: a steel deck 2.44 m (8 ft) up, a rail with a shelf, and a roof on posts."""
    (x0, z0), (x1, z1) = at([STAND[:2], STAND[2:]]); deck = 2.44; w, d = x1 - x0, z1 - z0; cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    N = "Rostrum"
    for i in range(12):
        q = z0 + d * (i + .5) / 12; block(N, "Stand floor", cx, q, deck - .05, w, d / 12 - .012, .05, 0, True)
    block(N, "Stand steel", cx, z0 + .03, deck - .30, w, .06, .25, 0, True); block(N, "Stand steel", cx, z1 - .03, deck - .30, w, .06, .25, 0, True)
    block(N, "Shed teal", cx, z0 + .10, 0, w, .04, deck - .30)
    block(N, "Stand floor", cx, z0 - .12, deck + .92, w, .30, .04, 0, True)  # (the shelf along the front)
    block(N, "Stand steel", cx, z0 + .02, deck, w, .03, .92)
    for x in np.linspace(x0 + .06, x1 - .06, 4):
        for z in (z0 + .06, z1 - .06):
            pole(x, z, 0, deck + (2.75 if z < cz else 2.45), .045, "Stand steel", N)
    for h in (.5, 1.0):
        pole2((x0, deck + h, z1), (x1, deck + h, z1), .02, "Stand steel", N); pole2((x0, deck + h, z0), (x0, deck + h, z1), .02, "Stand steel", N)
    a, b = deck + 2.85, deck + 2.45
    face(N, "Stand roof", [(x0 - .3, b, z1 + .5), (x1 + .3, b, z1 + .5), (x1 + .3, a, z0 - .9), (x0 - .3, a, z0 - .9)])
    face(N, "Stand steel", [(x0 - .3, a - .05, z0 - .9), (x1 + .3, a - .05, z0 - .9), (x1 + .3, b - .05, z1 + .5), (x0 - .3, b - .05, z1 + .5)])
    block(N, "Stand steel", cx, z0 - .9, a - .16, w + .6, .05, .2, 0, True)
    for x in np.linspace(x0, x1, 7):
        face(N, "Stand steel", [(x - .03, a - .18, z0 - .85), (x + .03, a - .18, z0 - .85), (x + .03, b - .16, z1 + .45), (x - .03, b - .16, z1 + .45)])
    # The way up, at the east end.
    for i in range(12):
        block(N, "Shed teal", x1 + .15 + i * .29, z1 - .75, deck * (1 - (i + 1) / 13) - .04, .30, 1.1, .04, 0, True)
    for z in (z1 - 1.3, z1 - .2):
        pole2((x1, deck + .95, z), (x1 + 3.5, .95, z), .02, "Stand steel", N); pole2((x1, deck - .05, z), (x1 + 3.5, 0, z), .035, "Stand steel", N); pole(x1 + 3.5, z, 0, .95, .02, "Stand steel", N)
    for i, (p, q, r, s) in enumerate(SHEDS):
        (a, b), (c, e) = at([(p, q), (r, s)]); h = 2.6 + i * 1.6
        block("Buildings", "Shed teal", (a + c) / 2, (b + e) / 2, 0, c - a, e - b, 1.3); block("Buildings", "Shed white", (a + c) / 2, (b + e) / 2, 1.3, c - a, e - b, h - 1.3)
        block("Buildings", "Window", (a + c) / 2, b - .01, h - 1.25, (c - a) * .45, .04, .7)


def barriers():
    """Crowd barriers on the pit side of the board, and the podium on the infield."""
    for i in range(3):
        a, z = at([(640 + i * 28, 620.5)])[0]; long = 2.2
        for h in (.12, 1.05): pole2((a, h, z), (a + long, h, z), .018)
        for k in range(15): pole(a + long * k / 14, z, .12, 1.05, .008 if 0 < k < 14 else .018)
        for k in (.25, 1.95): pole2((a + k, .02, z - .22), (a + k, .02, z + .22), .015)
    x, z = at([(779, 600)])[0]
    for o, h in ((-.75, .42), (0, .62), (.75, .34)):
        block("Podium", "White line", x + o, z, .003, .74, .6, h)


def palm(x, z, high):
    base = np.array([x, -.1, z]); lean = rng.normal(0, .35, 2); top = np.array([x + lean[0], high, z + lean[1]]); mid = (base + top) / 2 + [lean[1] * .3, 0, lean[0] * .3]
    limb("Tree_trunks", base, mid, .19, .15, 8); limb("Tree_trunks", mid, top, .15, .13, 8)
    for i in range(22):
        a = i * 2.4 + rng.normal(0, .15); up = 1.0 - i / 22 * 1.5; long = rng.uniform(1.9, 2.5); out = np.array([np.cos(a), 0, np.sin(a)]); side = np.array([-out[2], 0, out[0]])
        q = [top + out * long * t + np.array([0, long * (up * t * .55 - t * t * .62), 0]) for t in (0, .3, .6, .85, 1.0)]
        wide = [.06, .34, .36, .22, .02]
        for k in range(4):
            for s in (-1, 1):
                e0, e1 = q[k] + side * s * wide[k] - [0, wide[k] * .45, 0], q[k + 1] + side * s * wide[k + 1] - [0, wide[k + 1] * .45, 0]
                f = [q[k], q[k + 1], e1, e0]
                face("Palms", "Palm", f); face("Palms", "Palm", f[::-1])


def surroundings(pad):
    X = lambda x, y: tuple(at([(x, y)])[0])
    near = box(-45, -40, 100, 95); far = box(-150, -150, 220, 200)
    east = LineString(at([(1150, -900), (1148, -190), (1150, 200), (1150, 900), (1144, 2000)])).buffer(3.4, cap_style="flat")
    street = LineString(at([(-1900, -205), (-300, -190), (300, -192), (700, -186), (930, -180), (1060, -120), (1130, -20), (1150, 90)])).buffer(3.6, cap_style="flat")
    cross = LineString(at([(1150, -196), (1500, -200), (3200, -205)])).buffer(3.0, cap_style="flat")
    roads = unary_union([east, street, cross])
    dirt = Polygon(at([(120, 664), (1000, 664), (1010, 1000), (985, 1500), (640, 1500), (430, 1130), (180, 860)])).difference(pad)
    scrub = Polygon(at([(1205, -140), (3000, -140), (3000, 2300), (1205, 2300)])); scrub2 = Polygon(at([(1205, -260), (3000, -260), (3000, -1700), (1205, -1700)]))
    lot = Polygon(at([(-1000, -260), (1000, -260), (1010, -800), (-1000, -800)]))  # (the speedway's car park, over the street)
    roads = roads.difference(pad)
    flat("Roads", "Road", roads); flat("Roads", "Dirt", dirt.difference(roads))
    grass = near.difference(unary_union([pad, roads, dirt]))
    flat("Ground_near", "Dry grass", grass)
    flat("Ground", "Dirt", lot.difference(unary_union([near, roads])))
    flat("Ground", "Dry grass", far.difference(unary_union([near, roads, dirt, lot, pad])))
    flat("Fields", "Dry grass", Point(35, 25).buffer(520).difference(far), -.05)
    fence([(1031, -70), (1033, 661), (840, 661)]); fence([(655, 661), (700, 661)]); fence([(503, 661), (180, 660), (110, 655)])
    # Banners on the fence down the east side: plain colours, nobody's name.
    for i, y in enumerate(np.linspace(60, 610, 13)):
        x, z = at([(1030.2, y)])[0]; block("Banners", "Banner %d" % rng.integers(6), x, z, .55, .02, rng.uniform(1.6, 2.6), .75, 0, True)
    # The bay markings between the pit lane and the stand.
    for i in range(9):
        x = 520 + i * 14; flat("Track_lines", "White line", LineString(at([(x, 652), (x, 672)])).buffer(.05, cap_style="flat"), .004)
    flat("Track_lines", "Yellow paint", LineString(at([(512, 649), (668, 648)])).buffer(.05, cap_style="flat"), .004)
    # Containers and the pits' lot to the south; cars and trailers to the west.
    for x, y, c, t in [(890, 905, "Container red", 0), (892, 935, "Container red", 0), (850, 1010, "Shed teal", np.pi / 2), (880, 1010, "Shed white", np.pi / 2), (910, 1010, "Shed teal", np.pi / 2), (860, 1240, "Shed white", np.pi / 2)]:
        a, b = at([(x, y)])[0]; block("Buildings", c, a, b, 0, 12.2 if "red" in c else 6.1, 2.44, 2.6, t)
    fleet = cars()
    for i, (x, y, t) in enumerate([(98, 298, 0), (80, 395, .12), (95, 345, .05), (60, 250, 0), (700, 860, .4), (735, 880, .4), (770, 890, .4), (560, 900, 1.2), (380, 800, .8)]):
        a, b = at([(x, y)])[0]; park(fleet[i % len(fleet)], a, b, t + (np.pi if i % 3 == 0 else 0))
    for i in range(16):
        a, b = at([(-650 + i * 62 + rng.normal(0, 6), -330 - (i % 2) * 190)])[0]; park(fleet[(i * 5 + 3) % len(fleet)], a, b, np.pi / 2)
    for x, y, c, t in [(-20, 210, "Shed white", 1.3), (-60, 330, "Shed white", 1.3), (20, 130, "Container red", 1.4)]:
        a, b = at([(x, y)])[0]; block("Buildings", c, a, b, .45, 5.2, 2.2, 2.0, t)
    # Tall scrub over the road, thinner further back, palms in it.
    for area, n in ((scrub, 520), (scrub2, 150)):
        x0, z0, x1, z1 = area.bounds
        while n:
            x, z = x0 + (x1 - x0) * rng.uniform(0, 1) ** 2.4 + 1, rng.uniform(max(z0, -70), min(z1, 130)) if z1 > 0 else z1 - (z1 - z0) * rng.uniform(0, 1) ** 2
            if area.contains(Point(x, z)):
                clump(x, z, rng.uniform(1.0, 2.3), rng.uniform(2.6, 5.0), "Leaves scrub" if rng.uniform() < .8 else "Leaves dark", 24, .5); n -= 1
    for x, z, h in [(98, -8, 8), (104, 20, 7), (109, 23, 9), (113, 22, 6.5), (121, 45, 8), (92, 61, 7.5), (150, 5, 8), (-24, -6, 9), (-29, 4, 8), (-33, 13, 7), (-27, 21, 8.5), (-38, -14, 8), (-20, 58, 8), (-12, 70, 9), (62, 78, 8)]:
        palm(x, z, h + rng.uniform(-.5, .5))
    for x, z in [(-26, 34), (-34, 40), (-22, 44), (-40, 28), (94, 92), (40, 92), (30, 96), (118, 70)]:
        tree(x, z, rng.uniform(5, 7.5), rng.uniform(4.5, 6.5), "Leaves oak", 240, .5)
    # The speedway's grandstand, a long way off, and the tree line round the horizon.
    for i in range(9):
        block("Buildings", "Grandstand", -165 + i * 7, 150, 0, 7.4, 150, 2.4 + i * 2.2, 0)
    an = np.linspace(0, 2 * np.pi, 121)
    for R, lift in ((330, 7.0), (420, 10.0)):
        h = lift * (.8 + .16 * np.sin(an * 17 + R) + .12 * np.sin(an * 41)); h[-1] = h[0]
        for i in range(120):
            A, B = [(35 + np.cos(an[k]) * R, 25 + np.sin(an[k]) * R) for k in (i, i + 1)]
            face("Hills", "Far trees", [(A[0], -1, A[1]), (B[0], -1, B[1]), (B[0], h[i + 1], B[1]), (A[0], h[i], A[1])])


if __name__ == "__main__":
    surroundings(track()); stand(); barriers()
    write(os.path.join(TRACKS, "homestead", "homestead.glb"))

"""Hongyu's scenery, tracks/hongyu/hongyu.glb, from shape.py and photos of it.

    python tools/hongyu/build_scenery.py      (numpy, opencv, shapely, mapbox_earcut)

Run it after tools/make_racing_lines.gd: the rubbered line is laid along the racing line.
"""
import json, os, sys
import numpy as np
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "outdoor_kit"))
from kit import *
from shape import *
from build_data import BOXES, KERB_HIGH, KERB_WIDE, LINE_X, stand

S = "stalbans/stalbans_"
MATERIALS.update({
    "Asphalt": dict(c=(.33, .32, .32), t=S + "pale_tarmac.png", n=S + "asphalt_normal.png", m=2.2, r=.93),
    "Island blue": dict(c=(.20, .47, .66), t=S + "painted_tarmac.png", m=2.4, r=.8),
    "Kerb red": dict(c=(.62, .05, .06), r=.75), "Kerb white": dict(c=(.86, .86, .84), r=.75), "Kerb teeth": dict(c=(.84, .76, .62), r=.8),
    "White line": dict(c=(.88, .88, .86), t=S + "painted_tarmac.png", m=.8, r=.8),
    "Rubber board": dict(c=(.10, .105, .115), r=.85), "Board joint": dict(c=(.50, .52, .55), r=.6),
    "Granite": dict(c=(.74, .73, .71), t=S + "concrete.png", m=1.2, r=.9), "Paving": dict(c=(.72, .70, .67), t=S + "concrete.png", m=1.8, r=.92), "Paving dark": dict(c=(.24, .24, .25), r=.9),
    "Lawn grass": dict(c=(.76, .84, .40), t=S + "grass_albedo.png", m=3.0, r=1.0), "City lawns": dict(c=(.55, .62, .50), t=S + "grass_albedo.png", m=9.0, r=1.0),
    "Steel grey": dict(c=(.20, .21, .23), r=.55), "Galvanised": dict(c=(.60, .62, .64), r=.45), "Facade": dict(c=(.30, .31, .33), r=.7), "Glass": dict(c=(.10, .15, .18), r=.12), "Glass light": dict(c=(.24, .34, .38), r=.15),
    "Awning": dict(c=(.42, .43, .45), r=.8), "Deck": dict(c=(.42, .42, .43), t=S + "concrete.png", m=1.5, r=.9),
    "Roof dark green": dict(c=(.10, .30, .22), t=S + "roof_sheets.png", m=1.4, r=.65), "Roof green": dict(c=(.22, .62, .30), t=S + "roof_sheets.png", m=1.4, r=.65), "Roof lime": dict(c=(.55, .70, .25), t=S + "roof_sheets.png", m=1.4, r=.65),
    "Tower glass": dict(c=(.26, .40, .52), r=.18), "Tower dark": dict(c=(.17, .22, .29), r=.2), "Tower pale": dict(c=(.66, .66, .64), r=.8), "Tower stone": dict(c=(.60, .54, .46), r=.85), "Tower band": dict(c=(.74, .77, .80), r=.6), "Tower window": dict(c=(.20, .25, .30), r=.25),
    "Screen": dict(c=(.05, .055, .065), r=.4), "Lamp": dict(c=(.92, .92, .88), r=.3), "Tent": dict(c=(.82, .56, .58), r=.8),
    "Leaves park": dict(c=(.86, .92, .54), t=S + "leaves_bright.png", leaf=True), "Leaves park dark": dict(c=(.72, .84, .52), t="cotswold/cotswold_leaves_broadleaf.png", leaf=True),
    "Far trees": dict(c=(.95, 1.0, .72), t=S + "foliage_mass.png", m=9.0, r=1.0),
})
BANNERS = [(.05, .06, .08), (.05, .06, .16), (.62, .07, .08), (.08, .48, .47), (.74, .34, .10), (.80, .80, .78), (.06, .24, .50), (.55, .62, .14)]
for i, c in enumerate(BANNERS): MATERIALS["Banner %d" % i] = dict(c=c, r=.65)
for i in range(6):
    k = .33 - .036 * (i + 1); MATERIALS["Rubbered asphalt %d" % i] = dict(c=(k, k * .99, k), t=S + "pale_tarmac.png", n=S + "asphalt_normal.png", m=2.2, r=.86)
banner = lambda: "Banner %d" % rng.integers(len(BANNERS))
pole = lambda a, b, r, mat="Galvanised", node="Posts", n=6: limb(node, np.array(a, float), np.array(b, float), r, r, n, mat)


def track():
    outside, inside = map(Polygon, lap_edges()); lap = outside.difference(inside); rail = Polygon(at(RAIL))
    flat("Asphalt", "Asphalt", rail)
    p = np.array(json.load(open(os.path.join(TRACKS, "..", "assets", "lines", "hongyu.json")))["points"]); line = LineString(np.vstack([p, p[:1]]))
    for i, w in enumerate((2.6, 2.2, 1.85, 1.5, 1.15, .75)): flat("Rubber", "Rubbered asphalt %d" % i, line.buffer(w).intersection(lap).simplify(.01), .001 * (i + 1))
    curb = rail.difference(rail.buffer(-.55, join_style="mitre")).difference(lap)  # (pale stone along the foot of the rail)
    pit = Polygon(at([(300, 936), (690, 942), (897, 941), (940, 958), (1507, 966), (1507, 1000), (300, 1000)])).union(Polygon(at([(300, 880), (345, 905), (390, 960), (380, 1000), (300, 1000)])))
    flat("Islands", "Granite", curb.difference(pit), .004)
    flat("Islands", "Island blue", rail.difference(unary_union([lap, curb, pit.difference(inside)])), .003)
    edge = unary_union([outside.exterior, inside.exterior]).buffer(.055).difference(pit.buffer(-.08)); flat("Track_lines", "White line", edge.intersection(rail), .008)
    flat("Track_lines", "White line", LineString(at([(687, 941), (897, 939.5)])).buffer(.055), .008)
    for x, y in BOXES:  # ([ ] round where the car stands)
        for s in (-1, 1): flat("Track_lines", "White line", box(x - .60, y + s * .33 - .035, x + .60, y + s * .33 + .035), .009)
        for sx in (-1, 1):
            for s in (-1, 1): flat("Track_lines", "White line", box(x + sx * .60 - .035, min(y + s * .33, y + s * .13), x + sx * .60 + .035, max(y + s * .33, y + s * .13)), .009)
    y0, y1 = at([(1100, 216)])[0][1], at([(1100, 348)])[0][1]; flat("Track_lines", "White line", box(LINE_X - .05, y0, LINE_X + .05, y1), .009)
    for k in KERBS: kerb(smooth(at(k)), lap)
    for b in BOARDS:
        for u, v in zip(at(b), at(b)[1:]):
            d = v - u; long = np.hypot(*d); turn = np.arctan2(d[1], d[0]); m = (u + v) / 2; block("Timbers", "Rubber board", m[0], m[1], 0, long, .10, .10, turn)
            for s in np.arange(2.4, long - .3, 2.4): q = u + d / long * s; block("Timbers", "Board joint", q[0], q[1], 0, .42, .115, .108, turn)
    x, z = at([(1052, 408)])[0]  # (white block letters stand here; ours are plain blocks)
    for i in range(6): block("Podium", "White line", x + i * 1.55, z, 0, 1.15, .45, .75)
    return rail, pit


def kerb(p, lap):
    """Rubber kerbs, a red one and a white one in turn, sloping up from the lap's edge, with pale teeth along the back."""
    l = LineString(p); n = max(2, round(l.length / .42)); mid = np.array(l.interpolate(.5, normalized=True).coords[0]); d = np.array(l.interpolate(.52, normalized=True).coords[0]) - mid
    side = np.array([-d[1], d[0]]) / np.hypot(*d); side = -side if lap.contains(Point(mid + side * .2)) else side; flip = side @ np.array([-d[1], d[0]]) < 0
    def at_(s):
        a, b = (np.array(l.interpolate(np.clip(s + o, 0, l.length)).coords[0]) for o in (-.12, .12)); w = b - a; w /= np.hypot(*w); return np.array(l.interpolate(s).coords[0]), np.array([-w[1], w[0]]) * (-1 if flip else 1)
    for i in range(n):
        (a, na), (b, nb) = at_(l.length * i / n), at_(l.length * (i + 1) / n - .012); mat = "Kerb red" if i % 2 else "Kerb white"
        P = lambda q, m, o, y: (q[0] + m[0] * o, y, q[1] + m[1] * o)
        for o0, y0, o1, y1, mm in ((0, .009, .30, KERB_HIGH, mat), (.30, KERB_HIGH, .43, KERB_HIGH, mat), (.43, KERB_HIGH, KERB_WIDE, .004, "Kerb teeth")):
            q = [P(a, na, o0, y0), P(b, nb, o0, y0), P(b, nb, o1, y1), P(a, na, o1, y1)]; face("Kerbs", mm, q if np.cross(np.subtract(q[1], q[0]), np.subtract(q[3], q[0]))[1] > 0 else [q[1], q[0], q[3], q[2]])


def boards(a, b, y, high, long, node="Banners", gap=.05):
    a, b = np.array(a, float), np.array(b, float); d = b - a; n = max(1, round(np.hypot(*d) / long)); turn = np.arctan2(d[1], d[0])
    for i in range(n): m = a + d * (i + .5) / n; block(node, banner(), m[0], m[1], y, np.hypot(*d) / n - gap, .03, high, turn, True)


def around(rail, pit):
    r = at(RAIL)
    for a, b in zip(r, r[1:]):
        d = b - a; long = np.hypot(*d); n = np.array([-d[1], d[0]]) / long; n = -n if rail.contains(Point((a + b) / 2 + n * .3)) else n; low = (a[1] + b[1]) / 2 > 45 and abs(d[1]) < 1
        if not low or a[0] > 68: boards(a + n * .04, b + n * .04, .12, .80, 4.0)
        else: block("Banners", "Banner 0", *((a + b) / 2 + n * .04), .05, long, .03, .32, np.arctan2(d[1], d[0]))
        for i in range(int(long / 2) + 1): q = a + d / long * i * 2 + n * .08; pole((q[0], 0, q[1]), (q[0], 1.05 if not low else .4, q[1]), .025, "Steel grey", "Banners")
        if not low: pole((*(a + n * .08)[:1], 1.05, (a + n * .08)[1]), ((b + n * .08)[0], 1.05, (b + n * .08)[1]), .025, "Steel grey", "Banners")
    x0, z0, x1, z1 = r[:, 0].min(), r[:, 1].min(), r[:, 0].max(), r[:, 1].max()
    pave = box(x0 - 11, z0 - 5.6, x1 + 5, z1 + 26); flat("Paving", "Paving", pave.difference(rail))
    for i in range(330):  # (dark slabs among the pale ones)
        q = np.array([rng.uniform(x0 - 10.5, x1 + 4.5), rng.uniform(z0 - 5.3, z1 + 1)]); c = box(q[0] - .13, q[1] - .24, q[0] + .13, q[1] + .24)
        if not rail.buffer(.3).intersects(c): flat("Paving", "Paving dark", c, .004)
    # The park north of it, behind a railing and tall banners on posts.
    lawn = box(x0 - 30, z0 - 60, x1 + 30, z0 - 5.6); flat("Ground_near", "Lawn grass", lawn)
    lot = box(x0 - 45, z0 - 5.6, x0 - 11, z1 + 40); flat("Roads", "Road", lot); flat("Roads", "Paving", box(x1 + 5, z0 - 5.6, x1 + 45, z1 + 26))
    flat("Ground", "City lawns", box(-160, -160, 260, 220).difference(unary_union([lawn, lot, pave, box(x1 + 5, z0 - 5.6, x1 + 45, z1 + 26)]))); flat("Fields", "City lawns", Point(50, 30).buffer(620).difference(box(-160, -160, 260, 220)), -.05)
    z = z0 - 5.4
    for x in np.arange(x0 - 10, x1 + 4, .16): block("Railing", "Steel grey", x, z, .08, .02, .02, .95)
    for h in (.08, 1.03): block("Railing", "Steel grey", (x0 + x1) / 2 - 3, z, h, x1 - x0 + 14, .05, .05)
    posts = np.arange(x0 - 2, x1 + 2, 4.2)
    for x in posts: pole((x, 0, z - .5), (x, 7.4, z - .5), .06)
    boards((posts[0], z - .42), (posts[-1], z - .42), 4.1, 1.9, 8.4, "Tall_banners")
    for x in (x0 + 8, x0 + 34, x0 + 60, x1 - 2): floodlight(x, z - 2.5)
    # West: banners before the car park, a shelter and the big screen on the corner.
    w = x0 - 10.6
    for q in np.arange(z0 + 4, z1 + 2, 4.2): pole((w, 0, q), (w, 6.0, q), .06)
    boards((w + .07, z0 + 4), (w + .07, z1 + 1), 3.2, 1.7, 8.4, "Tall_banners")
    c = at([(217, 194)])[0]; block("Big_screen", "Screen", c[0], c[1], 3.4, 10.5, .8, 5.4, -.86); block("Big_screen", "Steel grey", c[0] + .3, c[1] + .35, 3.2, 10.8, .5, 5.8, -.86)
    for o in (-3.4, 3.4): block("Big_screen", "Steel grey", c[0] + np.cos(-.86) * o, c[1] + np.sin(-.86) * o, 0, .4, .4, 3.4)
    c = at([(283, 400)])[0]; block("Buildings", "Glass light", c[0], c[1], 0, 4.6, 8.6, 2.5); block("Buildings", "Tower band", c[0], c[1], 2.5, 5.0, 9.0, .15)
    fleet = cars()
    for i in range(18): park(fleet[(i * 5) % len(fleet)], w - 4.2, z0 + 3 + i * 2.6, 0 if i % 3 else np.pi)
    for i in range(18): park(fleet[(i * 3 + 1) % len(fleet)], w - 17, z0 + 1 + i * 2.7, np.pi)
    south(x0, x1, z1); east(x1, z0, z1)
    for _ in range(150):
        x, q = rng.uniform(x0 - 40, x1 + 42), z0 - rng.uniform(26, 62); clump(x, q, rng.uniform(3, 7), rng.uniform(3.5, 6), rng.choice(["Leaves park", "Leaves park dark"]), 34, .75)
    for i in range(15): tree(x0 - 6 + i * 6.8 + rng.normal(0, .8), z0 - rng.uniform(11, 19), rng.uniform(4, 6), rng.uniform(3, 4.6), "Leaves park", 130, .42, .09, .4)
    for x, q in ((x1 + 9, z0 - 6), (x1 + 15, z0 - 9), (x1 + 21, z0 - 5), (x1 + 30, z0 - 8), (x0 - 40, z1 + 10), (x0 - 41, z0 + 22)): tree(x, q, 8.5, 7, "Leaves park", 330, .5)
    city()


def floodlight(x, z):
    pole((x, 0, z), (x, 14, z), .13); block("Posts", "Steel grey", x, z, 13.4, 1.9, .12, .9)
    for i in range(3):
        for j in range(2): block("Posts", "Lamp", x - .62 + i * .62, z + .16, 13.45 + j * .42, .42, .2, .3, 0, True)


def roof(x0, x1, z0, z1, h, rise):
    """Green sheets in stripes, light and dark."""
    for i, (a, b) in enumerate(zip(np.arange(x0, x1, 3.0), np.arange(x0, x1, 3.0) + 3.0)):
        b = min(b, x1); m = ["Roof dark green", "Roof green", "Roof dark green", "Roof lime", "Roof green"][i % 5]
        face("Buildings", m, [(a, h + rise, z1), (b, h + rise, z1), (b, h, z0), (a, h, z0)]); face("Buildings", "Steel grey", [(a, h - .12, z0), (b, h - .12, z0), (b, h + rise - .12, z1), (a, h + rise - .12, z1)])
    block("Buildings", "Steel grey", (x0 + x1) / 2, z0, h - .45, x1 - x0 + .4, .15, .5, 0, True)


def south(x0, x1, z1):
    """The clubhouse: pits under awnings, glass above, and the drivers' deck built out over the pits."""
    sx0, sz0, sx1, sz1 = stand(); h = 3.4; f = sz1 + .2  # (f: the front of the building)
    a, b = x0 + 2, x1 + 1; block("Buildings", "Facade", (a + b) / 2, f + 6, 0, b - a, 12, 6.9)
    for x in np.arange(a + 1.2, b - 1, 3.6):
        block("Buildings", "Glass", x + 1.6, f - .02, .3, 3.0, .05, 2.5)
        if not sx0 - 1.6 < x + 1.6 < sx1 + 1.6: block("Buildings", "Glass light", x + 1.6, f - .02, 3.8, 3.0, .05, 2.5); face("Buildings", "Awning", [(x + .1, 2.75, f - 1.9), (x + 3.2, 2.75, f - 1.9), (x + 3.2, 3.25, f), (x + .1, 3.25, f)]); face("Buildings", "Awning", [(x + .1, 3.22, f), (x + 3.2, 3.22, f), (x + 3.2, 2.72, f - 1.9), (x + .1, 2.72, f - 1.9)])
        block("Buildings", "Steel grey", x - .1, f - .06, 0, .22, .22, 6.9)
    roof(a - .6, sx0 - 1.2, f - 1.4, f + 13, 7.1, 1.3); roof(sx1 + 1.2, b + .6, f - 1.4, f + 13, 7.1, 1.3); roof(sx0 - 1.2, sx1 + 1.2, sz0 - .6, f + 13, 8.2, 1.6)
    N = "Rostrum"; w, cx = sx1 - sx0, (sx0 + sx1) / 2
    block(N, "Deck", cx, (sz0 + sz1) / 2, h - .3, w, sz1 - sz0, .3, 0, True)
    for x in np.linspace(sx0 + .1, sx1 - .1, 6):
        for z in (sz0 + .1, sz1 - .1): block(N, "Steel grey", x, z, 0, .2, .2, h - .3)
    for x in (sx0 + .1, sx0 + w * .28, sx1 - w * .28, sx1 - .1): block(N, "Steel grey", x, sz1 - .1, h, .2, .2, 4.9)
    for x in (sx0 + .1, sx1 - .1): block(N, "Steel grey", x, sz0 + .1, h, .2, .2, 4.7)
    boards((sx0, sz0 - .03), (sx1, sz0 - .03), h - .3, 1.0, 4.6, N)
    for k in (.80, 1.05): block(N, "Steel grey", cx, sz0, h + k, w, .06, .05, 0, True)
    block(N, "Glass", cx, sz1 + .1, h, w, .05, 2.6)
    for z in np.arange(f - 1.4, f - .4, 1.0):
        for x in np.arange(a + 2, b - 2, 2.6): block("Buildings", "Steel grey", x, z, .70, 1.8, .7, .05, 0, True); block("Buildings", "Steel grey", x, z, 0, .1, .5, .7)


def east(x1, z0, z1):
    """The pavilion beyond the far end: glass, under a striped green roof, and two sunshades."""
    x, q0, q1 = x1 + 6.5, z0 + 6, z1 - 3; block("Buildings", "Glass", x + 8, (q0 + q1) / 2, 0, 16, q1 - q0, 5.4)
    for q in np.arange(q0, q1 + .1, 2.8): block("Buildings", "Steel grey", x - .05, q, 0, .25, .22, 5.6); block("Buildings", "Glass light", x - .03, min(q + 1.4, q1 - 1), .3, .04, 2.2, 2.2)
    boards((x - .22, q0 + 1), (x - .22, q1 - 1), 3.7, 1.7, 7.4, "Tall_banners")
    for i, (a, b) in enumerate(zip(np.arange(q0 - 1.5, q1 + 1, 3.0), np.arange(q0 - 1.5, q1 + 1, 3.0) + 3.0)):
        m = ["Roof dark green", "Roof green", "Roof lime", "Roof green", "Roof dark green"][i % 5]
        face("Buildings", m, [(x - 2, 5.7, a), (x - 2, 5.7, b), (x + 9, 8.2, b), (x + 9, 8.2, a)]); face("Buildings", "Steel grey", [(x - 2, 5.6, b), (x - 2, 5.6, a), (x + 9, 8.1, a), (x + 9, 8.1, b)])
    block("Buildings", "Steel grey", x - 2, (q0 + q1) / 2, 5.25, .15, q1 - q0 + 3, .5, 0, True)
    for q in (z1 - 5, z1 - 1.6):
        c = (x1 + 3.3, q)
        for u in (-1.4, 1.4):
            for v in (-1.4, 1.4): pole((c[0] + u, 0, c[1] + v), (c[0] + u, 2.2, c[1] + v), .025)
        for u in ((-1.5, -1.5, 1.5, -1.5), (1.5, -1.5, 1.5, 1.5), (1.5, 1.5, -1.5, 1.5), (-1.5, 1.5, -1.5, -1.5)):
            t = [(c[0] + u[0], 2.15, c[1] + u[1]), (c[0] + u[2], 2.15, c[1] + u[3]), (c[0], 3.1, c[1]), (c[0], 3.1, c[1])]; face("Buildings", "Tent", t); face("Buildings", "Tent", [t[1], t[0], t[2], t[3]])


def tower(x, z, w, d, h, mat, turn=0.0, floors=None):
    block("City", mat, x, z, 0, w, d, h, turn); n = int(h / 7.5); band = "Tower band" if mat.startswith("Tower g") or mat.startswith("Tower d") else "Tower window"
    for i in range(1, n): block("City", band, x, z, i * 7.5, w + .3, d + .3, .55 if band == "Tower band" else 2.6, turn, True)


def city():
    for x, z, w, d, h, m, t in [(215, 18, 34, 30, 165, "Tower glass", .1), (232, 62, 26, 34, 190, "Tower dark", .05), (206, 78, 18, 18, 120, "Tower pale", 0), (246, -14, 30, 26, 140, "Tower dark", .2), (268, 28, 22, 22, 210, "Tower glass", 0), (285, 96, 20, 24, 110, "Tower pale", 0), (300, 60, 20, 20, 118, "Tower stone", 0),
                                (190, -52, 60, 26, 34, "Tower glass", .15), (225, -78, 24, 24, 96, "Tower stone", .1), (252, -96, 22, 22, 104, "Tower stone", 0), (180, 150, 34, 30, 150, "Tower glass", .4), (140, 182, 28, 28, 172, "Tower dark", .3), (96, 196, 24, 22, 98, "Tower pale", 0), (60, 214, 26, 22, 112, "Tower stone", 0), (18, 190, 30, 26, 132, "Tower glass", -.2),
                                (-150, 120, 24, 22, 92, "Tower pale", 0), (-190, 70, 22, 26, 86, "Tower stone", 0), (-170, -40, 28, 24, 100, "Tower pale", .1), (-60, -260, 24, 22, 78, "Tower stone", 0), (-20, -285, 22, 22, 84, "Tower stone", 0), (40, -300, 26, 24, 90, "Tower pale", 0), (75, -290, 22, 22, 96, "Tower stone", 0), (130, -280, 26, 24, 82, "Tower pale", 0)]:
        tower(x, z, w, d, h, m, t)
    an = np.linspace(0, 2 * np.pi, 121)
    for R, lift in ((150, 9), (330, 14)):
        h = lift * (.8 + .16 * np.sin(an * 13 + R) + .12 * np.sin(an * 37)); h[-1] = h[0]
        for i in range(120):
            if R == 150 and -.75 < (an[i] + np.pi) % (2 * np.pi) - np.pi < 1.9: continue  # (town on that side)
            A, B = [(50 + np.cos(an[k]) * R, 28 + np.sin(an[k]) * R) for k in (i, i + 1)]; face("Hills", "Far trees", [(A[0], -1, A[1]), (B[0], -1, B[1]), (B[0], h[i + 1], B[1]), (A[0], h[i], A[1])])


if __name__ == "__main__":
    around(*track()); write(os.path.join(TRACKS, "hongyu", "hongyu.glb"))

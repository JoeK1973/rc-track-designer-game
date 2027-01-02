"""The scenery of TRC's two tracks, from shape.py and drone videos of them.

    python tools/trc/build_scenery.py [new] [old]      (numpy, shapely, mapbox_earcut)

Run it after tools/make_racing_lines.gd: the rubbered line is laid along the racing line.
"""
import json, os, sys
import numpy as np
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "outdoor_kit"))
import kit
from kit import *
from shape import *

S = "stalbans/stalbans_"
MATERIALS.update({
    "Asphalt": dict(c=(.42, .41, .415), t=S + "pale_tarmac.png", n=S + "asphalt_normal.png", m=2.2, r=.93),
    "Island blue": dict(c=(.12, .42, .58), t=S + "painted_tarmac.png", m=2.4, r=.8),
    "Red paint": dict(c=(.52, .05, .08), t=S + "painted_tarmac.png", m=.8, r=.8),
    "White line": dict(c=(.88, .88, .86), t=S + "painted_tarmac.png", m=.8, r=.8),
    "Yellow line": dict(c=(.72, .55, .06), t=S + "painted_tarmac.png", m=.8, r=.8),
    "Batten": dict(c=(.62, .52, .30), t=S + "planks.png", m=.5, r=.85),
    "Batten white": dict(c=(.84, .84, .82), t=S + "painted_tarmac.png", m=.5, r=.85),
    "Crack filler": dict(c=(.07, .07, .075), r=.85),
    "Concrete": dict(c=(.62, .60, .56), t=S + "concrete.png", m=2.5, r=.95),
    "Dirt": dict(c=(.56, .48, .38), t=S + "pale_tarmac.png", m=3.4, r=1.0),
    "Wild grass": dict(c=(.62, .78, .36), t=S + "grass_albedo.png", m=3.0, r=1.0),
    "Hillside": dict(c=(.70, .84, .56), t=S + "foliage_mass.png", m=7.0, r=1.0),
    "Mountains": dict(c=(.30, .40, .42), r=1.0),
    "Cabin": dict(c=(.80, .80, .77), t=S + "roof_sheets.png", m=1.2, r=.75),
    "Cabin orange": dict(c=(.72, .40, .07), t=S + "roof_sheets.png", m=1.0, r=.75),
    "Green roof": dict(c=(.13, .38, .28), t=S + "roof_sheets.png", m=1.4, r=.7),
    "Rusty roof": dict(c=(.48, .26, .19), t=S + "roof_sheets.png", m=1.4, r=.85),
    "Tin roof": dict(c=(.66, .68, .68), t=S + "roof_sheets.png", m=1.4, r=.65),
    "Scaffold blue": dict(c=(.20, .42, .50), r=.6),
    "Deck": dict(c=(.48, .43, .36), t=S + "planks.png", m=.9, r=.9),
    "Galvanised": dict(c=(.62, .64, .66), r=.45),
    "Lamp": dict(c=(.9, .9, .86), r=.3),
    "Leaves wood": dict(c=(.62, .74, .44), t="cotswold/cotswold_leaves_broadleaf.png", leaf=True),
})
BANNERS = [(.80, .80, .77), (.09, .09, .11), (.60, .07, .10), (.08, .22, .45), (.80, .66, .08), (.62, .20, .32), (.78, .78, .80)]
for i, c in enumerate(BANNERS):
    MATERIALS["Banner %d" % i] = dict(c=c, r=.7)


def bands(dark):
    for i in range(5):
        k = .42 - dark * (i + 1); MATERIALS["Rubbered asphalt %d" % i] = dict(c=(k, k * .985, k * 1.0), t=S + "pale_tarmac.png", n=S + "asphalt_normal.png", m=2.2, r=.88)


def pole(a, b, r, mat, node, sides=6):
    limb(node, np.array(a, float), np.array(b, float), r, r, sides, mat)


def along(p, step):
    l = LineString(p); n = max(1, round(l.length / step)); return [np.array(l.interpolate(i / n, normalized=True).coords[0]) for i in range(n + 1)]


def markings(t):
    outside, inside = lap(t); ring = outside.difference(inside); ground = Polygon(t.at(t.GROUND))
    flat("Asphalt", "Asphalt", ground)
    p = np.array(json.load(open(os.path.join(TRACKS, "..", "assets", "lines", t.folder + ".json")))["points"]); line = LineString(close(p))
    for i, w in enumerate((2.1, 1.75, 1.4, 1.05, .7)):
        flat("Rubber", "Rubbered asphalt %d" % i, line.buffer(w).intersection(ring).simplify(.01), .001 * (i + 1))
    if t is New:
        kerbs = unary_union([LineString(smooth(t.at(k))).buffer(w, cap_style="flat") for k, w in t.KERBS]).difference(ring)
        rings = [Point(t.at([(x, y)])[0]) for x, y, r in t.RINGS]
        annuli = [q.buffer(r + .1).difference(q.buffer(r * .42)) for q, (_, _, r) in zip(rings, t.RINGS)]
        kerbs = unary_union([kerbs] + annuli).intersection(ground)
        plain = unary_union([Polygon(t.at([(4, -.2), (62, -.2), (62, .8), (4, .8)])), Polygon(t.at([(-.2, 3), (.7, 3), (.7, 14), (-.2, 14)])), Polygon(t.at([(63.4, 2), (64.2, 2), (64.2, 10), (63.4, 10)])), Polygon(t.at([(-.2, -.2), (4, -.2), (4, 1), (1.3, 1.5), (1, 3), (-.2, 3)])), Polygon(t.at([(62, -.2), (64.2, -.2), (64.2, 2), (63, 2), (62, .8)]))])
        flat("Islands", "Island blue", ground.difference(unary_union([ring, kerbs, plain, Polygon(t.at([(16.5, 23.8), (22.5, 24.2), (40.7, 25.5), (46, 26.3), (52, 26), (62, 24.2), (62, 26), (46.5, 28), (40.9, 29), (22.5, 29), (22.5, 25.4)]))])), .003)
        edges = unary_union([outside.exterior, inside.exterior]).buffer(.05)
        flat("Track_lines", "White line", edges.intersection(ground).difference(plain), .007); flat("Kerbs", "White line", kerbs, .008)
        bars = []
        for k, w in t.KERBS:
            l = LineString(smooth(t.at(k)))
            for d in np.arange(.25, l.length, .62):
                a, b = (np.array(l.interpolate(d + o).coords[0]) for o in (-.05, .05)); n = b - a; n = np.array([-n[1], n[0]]) / np.hypot(*n); m = (a + b) / 2
                bars.append(LineString([m - n * w, m + n * w]).buffer(.155, cap_style="flat"))
        flat("Kerbs", "Red paint", unary_union(bars).intersection(kerbs), .010)
        for q, (_, _, r) in zip(rings, t.RINGS): wheel(q, r * .5, r, 6)
        for x, y in t.at(t.DASHES): flat("Track_lines", "White line", box(x - .6, y - .05, x + .6, y + .05), .008)
        flat("Track_lines", "White line", LineString(smooth(t.at([(18, 21.6), (18.1, 22.8), (18.9, 23.4), (20.5, 23.7)]))).buffer(.05), .008)
        flat("Track_lines", "Yellow line", LineString(t.at([(20, 23.9), (31, 25.6), (40.5, 26.4), (45, 26.6)])).buffer(.05), .008)
    else:
        for x, y, r in t.ROUND:
            q = Point(t.at([(x, y)])[0]); k = r * .0725 / 2
            flat("Track_lines", "White line", q.buffer(k + .06).difference(q.buffer(k - .02)), .006); hole = k * (.45 if r > 22 else .2)
            flat("Kerbs", "White line", q.buffer(k * .85).difference(q.buffer(hole)), .008); wheel(q, hole, k * .85, 6 if r > 22 else 3)
        for l, w in t.LONG:
            c = LineString(smooth(t.at(l))); k = w * .0725 / 2; flat("Track_lines", "White line", c.buffer(k + .10).difference(c.buffer(k + .03)), .006); flat("Kerbs", "White line", c.buffer(k), .008)
            for d in np.arange(.2, c.length, .55):
                a, b = (np.array(c.interpolate(d + o).coords[0]) for o in (-.05, .05)); n = b - a; n = np.array([-n[1], n[0]]) / np.hypot(*n); m = (a + b) / 2
                flat("Kerbs", "Red paint", LineString([m - n * k, m + n * k]).buffer(.135, cap_style="flat").intersection(c.buffer(k)), .010)
        x0, y0, x1, y1 = ground.bounds  # (filled cracks, here and there)
        for _ in range(34):
            q = np.array([rng.uniform(x0, x1), rng.uniform(y0, y1)]); a = rng.choice([0, np.pi / 2]) + rng.normal(0, .3); pts = [q]
            for _ in range(rng.integers(4, 10)): a += rng.normal(0, .5); pts.append(pts[-1] + np.array([np.cos(a), np.sin(a)]) * rng.uniform(.4, .9))
            flat("Track_lines", "Crack filler", LineString(pts).buffer(rng.uniform(.018, .04)).intersection(ground), .0055)
    # The chequered line.
    a, b, way, _ = start(t); d = (b - a) / np.hypot(*(b - a)); n = np.array([-d[1], d[0]]); long = np.hypot(*(b - a)); s = .16
    for i in range(int(long / s)):
        for j in range(2):
            c = a + d * s * (i + .5) + n * s * (j - .5); q = [c + d * s / 2 * u + n * s / 2 * v for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            flat("Track_lines", "White line" if (i + j) % 2 else "Crack filler", Polygon(q), .009)
    for bat in t.BATTENS:
        q = t.at(bat); mat = "Batten" if t is New else "Batten white"
        for u, v in zip(q, q[1:]):
            m, w = (u + v) / 2, v - u; block("Timbers", mat, m[0], m[1], 0, np.hypot(*w), .07, .045, np.arctan2(w[1], w[0]))
        if t is Old:
            for u in q: limb("Timbers", np.array([u[0], 0, u[1]]), np.array([u[0], .05, u[1]]), .11, .11, 10, mat); flat("Timbers", mat, Point(u).buffer(.11, 4), .05)
    return ground


def wheel(q, r0, r1, n):
    ring = q.buffer(r1).difference(q.buffer(r0)); c = np.array(q.coords[0])
    for i in range(n):
        a = [2 * np.pi * (i + f) / n for f in (0, .16, .34, .5)]
        flat("Kerbs", "Red paint", Polygon([c] + [c + 2 * r1 * np.array([np.cos(k), np.sin(k)]) for k in a]).intersection(ring), .010)


def walls(t):
    """The banners all round, on a low white wall, and lights on poles behind the long one."""
    for w in t.WALLS:
        q = t.at(w)
        for a, b in zip(q, q[1:]):
            for u, v in zip(along([a, b], 2.4), along([a, b], 2.4)[1:]):
                m, d = (u + v) / 2, v - u; turn = np.arctan2(d[1], d[0]); long = np.hypot(*d)
                block("Banners", "Batten white", m[0], m[1], 0, long, .05, 1.0, turn)
                n = np.array([-d[1], d[0]]) / long
                for s in (-1, 1): c = m + n * s * .035; block("Banners", "Banner %d" % rng.integers(7), c[0], c[1], .12, long - .06, .015, .72, turn)
    y = max(p[1] for w in t.WALLS for p in t.at(w)) + .6
    for x in np.arange(5, t.SIZE[0] - 2, 11.0):
        pole((x, 0, y), (x, 5.2, y), .05, "Galvanised", "Lights"); pole((x, 5.2, y), (x, 5.35, y - 1.3), .03, "Galvanised", "Lights"); block("Lights", "Lamp", x, y - 1.4, 5.28, .45, .25, .08, 0, True)


def cabin(x, z, wide, deep, floors=2, mat="Cabin", roof="Green roof", face_=1):
    """Site cabins, one on another, their windows looking down the page (face_ 1) or up it."""
    block("Buildings", mat, x, z, 0, wide, deep, 2.6 * floors)
    h = 2.6 * floors; a, b = h + .55, h + .1; w, d = wide / 2 + .15, deep / 2 + .25
    face("Buildings", roof, [(x - w, b, z + d), (x + w, b, z + d), (x + w, a, z), (x - w, a, z)]); face("Buildings", roof, [(x + w, b, z - d), (x - w, b, z - d), (x - w, a, z), (x + w, a, z)])
    for f in range(floors):
        for i in np.arange(-wide / 2 + 1.2, wide / 2 - .6, 2.4):
            block("Buildings", "Window", x + i, z + face_ * (deep / 2 + .01), 2.6 * f + 1.0, 1.0, .03, .95)


def lean_to(x0, z0, x1, z1, deep, roof, high=2.7):
    """A pit shelter behind the wall: a tin roof on posts, with tables under it. From x0, z0 to x1, z1 along its front."""
    a, b = np.array([x0, z0], float), np.array([x1, z1], float); d = (b - a) / np.hypot(*(b - a)); n = np.array([d[1], -d[0]])  # (behind)
    P = lambda s, o, h: (*(a + d * s + n * o),)[:1] + (h,) + (*(a + d * s + n * o),)[1:]
    long = np.hypot(*(b - a)); q = [P(-.2, -.3, high), P(long + .2, -.3, high), P(long + .2, deep, high - .5), P(-.2, deep, high - .5)]
    face("Buildings", roof, q); face("Buildings", "Scaffold blue", [(x, y - .04, z) for x, y, z in q[::-1]])
    for s in np.linspace(0, long, max(2, round(long / 3) + 1)):
        for o, h in ((0, high), (deep - .1, high - .5)): u = P(s, o, 0); pole(u, (u[0], h, u[2]), .035, "Scaffold blue", "Buildings")
    m = a + d * long / 2 + n * deep * .5; block("Buildings", "Deck", m[0], m[1], .72, long * .94, .75, .04, np.arctan2(d[1], d[0]), True)
    m = a + d * long / 2 + n * deep; block("Buildings", "Cabin", m[0], m[1], 0, long, .06, high - .5, np.arctan2(d[1], d[0]))


def rostrum(t):
    x0, z0, x1, z1 = stand(t); h = t.DECK; N = "Rostrum"; cx, cz = (x0 + x1) / 2, (z0 + z1) / 2; w, d = x1 - x0, z1 - z0
    for i in range(10): block(N, "Deck", cx, z0 + d * (i + .5) / 10, h - .05, w, d / 10 - .015, .05, 0, True)
    for z in (z0, z1): block(N, "Scaffold blue", cx, z, h - .28, w, .06, .24, 0, True)
    posts = np.linspace(x0, x1, 8)
    for x in posts:
        pole((x, 0, z1), (x, h + 1.05, z1), .035, "Scaffold blue", N); pole((x, 0, z0), (x, h + 2.6, z0), .035, "Scaffold blue", N)
    for k in (.55, 1.05): pole((x0, h + k, z1), (x1, h + k, z1), .025, "Scaffold blue", N)
    for u, v in zip(posts, posts[1:]):
        block(N, "Banner %d" % rng.integers(7), (u + v) / 2, z1 + .04, h - .05, v - u - .05, .02, .62); pole((u, 0, z1), (v, h - .2, z1), .018, "Scaffold blue", N)
    block(N, "Deck", cx, z1 + .12, h + 1.05, w, .26, .035, 0, True)
    face(N, "Rusty roof" if t is Old else "Tin roof", [(x0 - .2, h + 2.55, cz - .1), (x1 + .2, h + 2.55, cz - .1), (x1 + .2, h + 2.7, z0 - 2.4), (x0 - .2, h + 2.7, z0 - 2.4)])
    face(N, "Scaffold blue", [(x0 - .2, h + 2.66, z0 - 2.4), (x1 + .2, h + 2.66, z0 - 2.4), (x1 + .2, h + 2.51, cz - .1), (x0 - .2, h + 2.51, cz - .1)])
    for x in np.linspace(x0 + 1, x1 - 1, 5): block(N, "Deck", x, cz - .3, .70, 2.6, .8, .04, 0, True); block(N, "Cabin", x, cz - .3, 0, .08, .6, .70)
    for i in range(9): block(N, "Scaffold blue", x1 + .15 + i * .26, z0 + .5, h * (1 - (i + 1) / 10) - .04, .26, .9, .04, 0, True)


def surroundings(t, ground):
    W, H = t.SIZE; near = box(-14, -14, W + 14, H + 12)
    other = box(-60, 6, -1.2, H - 7) if t is New else box(W - 1.5, 3, W + 62, H - 4)  # (the other track, next door)
    if t is New: other = box(-58, 9.5, 1.85, 35.9)
    lot = Polygon([(-30, -13), (W + 8, -13), (W + 14, -40), (-30, -40)])
    yard = ground.buffer(3.2, join_style="mitre").union(box(20, -14, W - 6, 8))
    flat("Tarmac_next_door", "Asphalt", other.difference(ground)); flat("Roads", "Concrete", yard.difference(unary_union([ground, other]))); flat("Roads", "Dirt", lot.difference(yard))
    far = box(-130, -120, W + 130, H + 120)
    flat("Ground_near", "Wild grass", near.difference(unary_union([yard, ground, other, lot]))); flat("Ground", "Wild grass", far.difference(unary_union([near, yard, ground, other, lot])))
    flat("Fields", "Hillside", Point(W / 2, H / 2).buffer(420).difference(far), -.05)
    ox0, oy0, ox1, oy1 = other.bounds
    for _ in range(16):  # (its markers)
        q = Point(rng.uniform(ox0 + 5, ox1 - 5), rng.uniform(oy0 + 6, oy1 - 6)); flat("Tarmac_next_door", "White line", q.buffer(.75).difference(q.buffer(.3)), .006); r = rng.uniform(0, 3); c = np.array(q.coords[0]); v = np.array([np.cos(r), np.sin(r)]) * rng.uniform(2, 6)
        flat("Tarmac_next_door", "Batten white" if t is New else "Island blue", LineString([c + v * .15, c + v]).buffer(.05 if t is New else .5), .004)
    if t is New:
        for x, w, f in ((47.5, 6.0, 2), (54.2, 6.0, 2), (60.7, 5.6, 2)): cabin(x, .3 if x < 50 else (1.0 if x < 57 else 1.9), w, 2.5, f)
        q = t.at([(0, 19.9), (13, 23.6), (22.3, 26.2)]); lean_to(*q[0], *q[1], 3.0, "Rusty roof"); lean_to(*q[1], *q[2], 3.0, "Tin roof"); cabin(20.5, -1.8, 5, 2.4, 2)
        for z, m in ((9, "Cabin"), (15.5, "Cabin"), (22, "Cabin orange"), (28.5, "Cabin"), (34, "Cabin orange")):
            block("Buildings", m, W + .9, z, 0, 2.4, 6, 2.6); block("Buildings", "Green roof", W + .9, z, 2.6, 2.7, 6.2, .12)
    else:
        q = t.at([(30, 1062), (90, 965), (322, 662)]); lean_to(q[0][0] + .3, q[0][1] - .4, q[2][0], q[2][1] - .5, 4.2, "Tin roof"); q = t.at([(745, 275), (1085, 35)]); lean_to(q[0][0], q[0][1] - .5, q[1][0] - .4, q[1][1] - .5, 3.0, "Tin roof")
        block("Buildings", "Cabin orange", 33, .1, 0, 12, 2.4, 2.6); block("Buildings", "Rusty roof", 33, .1, 2.6, 12.2, 2.6, 2.5); cabin(52, -1, 6, 2.4, 2)
        for y in (17, 23, 29): block("Buildings", "Cabin orange", -.5, y, 0, 2.4, 6, 2.6); face("Buildings", "Tin roof", [(-2, 2.7, y + 3.2), (2.0, 3.0, y + 3.2), (2.0, 3.0, y - 3.2), (-2, 2.7, y - 3.2)])
        for x in np.arange(5, 26, 6.1): block("Buildings", "Cabin orange", x, H + .6, 0, 6, 2.4, 2.6); face("Buildings", "Green roof", [(x - 3.1, 2.7, H + 2), (x + 3.1, 2.7, H + 2), (x + 3.1, 3.0, H - .8), (x - 3.1, 3.0, H - .8)])
    fleet = cars()
    for i in range(14):
        x = 2 + i * 3.1 + rng.normal(0, .15); park(fleet[(i * 3) % len(fleet)], x, -17 + rng.normal(0, .3), np.pi / 2 + rng.normal(0, .04))
    for i in range(5): park(fleet[(i * 3 + 1) % len(fleet)], 52 + i * 3.0, -22, np.pi / 2)
    # Woods all round, close up on the south side.
    keep = unary_union([yard.buffer(1.5), ground, other.buffer(2), lot.buffer(1), box(-4, H - 1.2, 28, H + 3) if t is Old else Point(-99, -99).buffer(.1)])
    def wood(x, z, big):
        if not keep.contains(Point(x, z)): clump(x, z, rng.uniform(4, 7) * big, rng.uniform(3.4, 5.2) * big, rng.choice(["Leaves wood", "Leaves wood", "Leaves dark", "Leaves bamboo"]), 60, .55 * big)
    for x in np.arange(-24, W + 26, 2.9):
        for back in (1.6, 5.4, 9.8): wood(x + rng.normal(0, .7), H + back + rng.normal(0, .6), 1.0 + back * .03)
        wood(x, -43 + rng.normal(0, 1.5), 1.3)
    for z in np.arange(-38, H + 12, 3.4):
        for back in (5.5, 10): wood(W + back + rng.normal(0, .7), z, 1.1); wood(-back - 1 + rng.normal(0, .7), z, 1.1)
    for x, z in ((-4, -9), (12, -8.5), (46, -10), (66, -8), (-9, 4)): tree(x, z, rng.uniform(7, 10), rng.uniform(6, 8.5), "Leaves oak", 380, .55)
    an = np.linspace(0, 2 * np.pi, 121)
    for R, lift, mat, seed in ((150, 13, "Hillside", 1), (230, 30, "Hillside", 2), (400, 88, "Mountains", 3)):
        h = lift * (.62 + .22 * np.sin(an * 3 + seed) + .12 * np.sin(an * 7 + seed * 2.3) + .06 * np.sin(an * 19 + seed)); h[-1] = h[0]; h = np.maximum(h, lift * .25)
        for i in range(120):
            A, B = [(W / 2 + np.cos(an[k]) * R, H / 2 + np.sin(an[k]) * R) for k in (i, i + 1)]
            face("Hills", mat, [(A[0], -2, A[1]), (B[0], -2, B[1]), (B[0], h[i + 1], B[1]), (A[0], h[i], A[1])])


if __name__ == "__main__":
    for t, k in ((New, "new"), (Old, "old")):
        if len(sys.argv) > 1 and k not in sys.argv: continue
        kit.parts.clear(); kit.BORROWED.clear(); bands(.046 if t is New else .024)
        ground = markings(t); walls(t); rostrum(t); surroundings(t, ground)
        if t is New:
            a, b = t.at(t.PIT_WALL); m, d = (a + b) / 2, b - a; block("Timbers", "Island blue", m[0], m[1], 0, np.hypot(*d), .05, .28, np.arctan2(d[1], d[0]))
        write(os.path.join(TRACKS, t.folder, t.folder + ".glb"))

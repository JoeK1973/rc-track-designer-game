"""Tamiya Raceway's scenery, tracks/tamiya_raceway/tamiya_raceway.glb, from shape.py, the satellite picture and photos of it.

    python tools/tamiya_raceway/build_scenery.py      (after tools/make_racing_lines.gd)
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "outdoor_kit"))
from draw import *

MATERIALS.update({"Mint paint": dict(c=(.15, .46, .37), t=S + "painted_tarmac.png", m=2.4, r=.85), "Grey timber": dict(c=(.40, .42, .45), t=S + "wall_paint.png", m=.9, r=.9), "Stand roof": dict(c=(.24, .19, .16), t=S + "roof_sheets.png", m=.7, r=.95), "Pipe": dict(c=(.86, .86, .84), r=.55), "Dirt": dict(c=(.52, .43, .30), t=S + "pale_tarmac.png", m=2.4, r=1.0), "Old tarmac": dict(c=(.40, .37, .34), t=S + "pale_tarmac.png", m=3.0, r=.95), "Dry grass": dict(c=(.74, .66, .38), t=S + "grass_albedo.png", m=6.0, r=1.0), "House": dict(c=(.72, .60, .46), t=S + "wall_paint.png", m=3, r=.9), "Tiles": dict(c=(.42, .22, .14), t=S + "roof_sheets.png", m=1.0, r=.85), "Marquee": dict(c=(.9, .9, .88), r=.8)})
T = Track("tamiya_raceway"); at, t = T.at, T.t; L = T.lap; ring = Polygon(at(t.WALLS[0])[[0, 1, 2]].tolist() + at([(150, 822)]).tolist()); x0, z0, x1, z1 = ring.bounds
T.ground(ring, (.21, .205, .215), .26, 2.0)
T.islands("Mint paint", range(3)); T.lines(.13, edge=False)
for i in L.islands[8:9]: flat("Islands", "White line", i, .009)
T.kerbs(("Kerb white", "Kerb dark"), .30)
for (x, y), r in (((838, 243), 20), ((350, 526), 22), ((360, 672), 22), ((988, 376), 14)):  # corner markers: segments, white, dark and yellow
    c, r = at((x, y))[0], r * .0364; an = np.linspace(0, 2 * np.pi, 13)
    for i in range(12): flat("Kerbs", ("Kerb white", "Kerb dark", "Kerb white", "Kerb yellow")[i % 4], Polygon([c, c + r * np.array([np.cos(an[i]), np.sin(an[i])]), c + r * np.array([np.cos(an[i + 1]), np.sin(an[i + 1])])]).intersection(ring), .0095)
for b in t.BOARDS:  # white pipes with yellow ends
    a, c = at(b); pole((a[0], .055, a[1]), (c[0], .055, c[1]), .055, "Pipe", "Timbers", 10); d = (c - a) / np.hypot(*(c - a)) * .35
    for p, q in ((a, a + d), (c - d, c)): pole((p[0], .057, p[1]), (q[0], .057, q[1]), .06, "Kerb yellow", "Timbers", 10)
T.boards(t.BEAMS, ("Kerb white",), 3.5, .32, .16)
for o in (0, .62): a, b = L.across(L.at_line + (o, 0), 0.0); flat("Track_lines", "White line", LineString([a, b]).buffer(.045), .0085)
for b in grid_boxes(t, L): flat("Track_lines", "White line", box(b[0] - .02, b[1] - .2, b[0] + .05, b[1] + .2), .0085); flat("Track_lines", "White line", box(b[0] - .28, b[1] - .035, b[0] + .02, b[1] + .035), .0085)
# A low black fence round it, its banners plain; and what's outside: old tarmac all round.
apron = box(x0 - 14, z0 - 7.5, x1 + 9, z1 + 13); flat("Paving", "Old tarmac", apron.difference(ring), .003)
sx0, sz0, sx1, sz1 = t.stand(); gap = (sx0 - .3, sx1 + .3)
round_ = [[(gap[0], z1), (x0, z1), (x0, z0), (x1, z0), (x1, z1), (gap[1], z1)]]
for r in round_: T.fence(r, .95, 2.4, "Dark steel", .12, (.08, 1.0)); T.banners([(p[0] + (-.05 if p[0] < x0 + 1 else .05 if p[0] > x1 - 1 else 0), p[1] + (-.05 if p[1] < z0 + 1 else .05)) for p in r], .72, .10, 3.0)
T.stand("Grey timber", "Grey timber", None, 8, "pitched", 2.6, (.95,), under="Grey timber")
w, cx, d = sx1 - sx0, (sx0 + sx1) / 2, sz1 - sz0; block("Rostrum", "Grey timber", cx, sz0 + .03, t.DECK, w, .06, .92); T.banners([(sx0 + .4, sz0 - .02), (sx1 - .4, sz0 - .02)], .8, 1.0, 4.4)
for s in (-1, 1):  # a ramp up to either end, with a rail
    a, b = (sx0, sx0 - 12) if s < 0 else (sx1, sx1 + 7); q = [(a, t.DECK, sz0 + 1.2), (b, .02, sz0 + 1.2), (b, .02, sz1 - .6), (a, t.DECK, sz1 - .6)]; face("Rostrum", "Grey timber", q[::-1] if s > 0 else q); outer("Rostrum", "Grey timber", [(a, 0, sz0 + 1.2), (b, 0, sz0 + 1.2), (b, .02, sz0 + 1.2), (a, t.DECK, sz0 + 1.2)], (cx, 1, sz1))
    for i in range(6): X = a + (b - a) * i / 5; Y = t.DECK * (1 - i / 5); block("Rostrum", "Grey timber", X, sz0 + 1.2, Y, .09, .09, .95)
    pole((a, t.DECK + .95, sz0 + 1.2), (b, .97, sz0 + 1.2), .05, "Grey timber", "Rostrum")
# West: the pits under a timber pergola, with tables. North: a white marquee.
px, pz0, pz1 = x0 - 3.2, z0 + 6, z1 + 6
for z in np.linspace(pz0, pz1, 7):
    for x in (px, px - 4, px - 8): block("Pergola", "Grey timber", x, z, 0, .22, .22, 2.7)
    block("Pergola", "Grey timber", px - 4, z, 2.7, 9.4, .14, .26, 0, True)
for x in np.arange(px - 8.4, px + .6, .55): block("Pergola", "Grey timber", x, (pz0 + pz1) / 2, 2.96, .07, pz1 - pz0 + 1.2, .14, 0, True)
for x in (px - 2, px - 6):
    for z in np.arange(pz0 + 1.6, pz1 - 1, 2.6): block("Pergola", "Marquee", x, z, .72, .75, 1.9, .04, 0, True); block("Pergola", "Dark steel", x, z, 0, .5, .08, .72)
m0, m1, q0, q1 = x0 + 14, x1 - 6, z0 - 7.0, z0 - 1.6; my = (q0 + q1) / 2
for X in np.arange(m0, m1 + .1, 3.4): [pole((X, 0, z), (X, 2.4, z), .04, "Marquee", "Marquee") for z in (q0, q1)]
for a, b in ((q0, my), (q1, my)): outer("Marquee", "Marquee", [(m0 - .3, 2.4, a), (m1 + .3, 2.4, a), (m1 + .3, 3.9, b), (m0 - .3, 3.9, b)], (m0, -9, my)); face("Marquee", "Marquee", [(x, y - .04, z) for x, y, z in ([(m0 - .3, 2.4, a), (m1 + .3, 2.4, a), (m1 + .3, 3.9, b), (m0 - .3, 3.9, b)] if a == q0 else [(m1 + .3, 2.4, a), (m0 - .3, 2.4, a), (m0 - .3, 3.9, b), (m1 + .3, 3.9, b)])])
for X in np.arange(m0 + 1.5, m1 - 1, 2.8): block("Marquee", "Marquee", X, my, .72, 2.0, .8, .04, 0, True); block("Marquee", "Dark steel", X, my, 0, .08, .5, .72)
# The dirt track behind the stand, between scaffold boards.
dirt = box(sx0 - 8, sz1 + 1.8, sx1 + 8, sz1 + 15); flat("Dirt", "Dirt", dirt, .012); D = lambda x, y: at([(x, y)])[0]
for l in (((600, 990), (606, 1140), (740, 1140)), ((730, 1064), (870, 1066)), ((850, 1070), (852, 1120), (836, 1230)), ((530, 1230), (1205, 1236)), ((994, 990), (994, 1150)), ((1016, 1134), (1190, 1144)), ((1176, 1064), (1260, 1084), (1268, 1156))):
    T.wall([D(*p) for p in l], .14, "Old timber", .08, node="Dirt")
near = unary_union([apron, dirt]); T.far_ground(near.buffer(.03), "Dry grass", hills=((170, 24, 0, 360), (300, 46, 180, 360)))
T.wood(box(x0 - 34, z0 - 20, x0 - 15, z1 + 20), 34, (5, 9), (4, 7), ("Leaves park", "Leaves dark"), 46, .8); T.wood(box(x0 - 10, z1 + 19, x1 + 24, z1 + 34), 46, (4, 8), (4, 6), ("Leaves dark", "Leaves park"), 46, .8); T.wood(box(x1 + 13, z0 - 16, x1 + 30, z1 + 14), 26, (4, 8), (4, 6), ("Leaves pine", "Leaves park"), 46, .8)
for x, z in ((x0 - 17, z0 + 4), (x0 - 18, z0 + 13), (x0 - 16, z1 + 2), (x0 + 6, z1 + 21), (x1 + 13, z1 - 4)): tree(x, z, 7.5, 7, "Leaves park", 260, .5, .22, .32)
block("Buildings", "House", 32, z0 - 52, 0, 92, 34, 9.5); [block("Buildings", "Glass", 32, z0 - 52, 2 + k * 4, 92.2, 34.2, 1.6) for k in range(2)]
for i in range(16):  # homes on the hill
    a = np.radians(8 + i * 11); R = 88 + (i % 3) * 13; x, z = 30 + np.cos(a) * R, 22 + np.sin(a) * R; w = rng.uniform(10, 14); block("Buildings", "House", x, z, 0, w, 10, 6.2)
    for s in (-1, 1): outer("Buildings", "Tiles", [(x - w / 2 - .5, 6.0, z + s * 5.6), (x + w / 2 + .5, 6.0, z + s * 5.6), (x + w / 2 + .5, 8.6, z), (x - w / 2 - .5, 8.6, z)], (x, 0, z))
    for s in (-1, 1): outer("Buildings", "House", [(x + s * w / 2, 6.2, z + 5), (x + s * w / 2, 6.2, z - 5), (x + s * w / 2, 8.5, z), (x + s * w / 2, 8.5, z)], (x, 6.5, z))
T.save()

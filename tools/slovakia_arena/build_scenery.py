"""The scenery of the outdoor track at Slovakia's RC arena, tracks/slovakia_arena/slovakia_arena.glb, from shape.py and Jon's three drone pictures
of it (1 Jan 2027; for looking at only).

    python tools/slovakia_arena/build_scenery.py      (after tools/make_racing_lines.gd)
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "outdoor_kit"))
from draw import *

MATERIALS.update({"Turf": dict(c=(.05, .24, .06), t=S + "painted_tarmac.png", m=1.6, r=.95), "Island grass": dict(c=(.74, .74, .38), t=S + "grass_albedo.png", m=2.4, r=1.0), "Hall wall": dict(c=(.72, .75, .80), t=S + "roof_sheets.png", m=1.6, r=.55), "Hall roof": dict(c=(.66, .68, .72), t=S + "roof_sheets.png", m=2.0, r=.5),
    "Old roof": dict(c=(.50, .51, .50), t=S + "concrete.png", m=3.0, r=.9), "Blue steel": dict(c=(.03, .10, .42), r=.5), "Dark brick": dict(c=(.10, .11, .13), t=S + "concrete.png", m=1.0, r=.9), "Office": dict(c=(.80, .80, .78), t=S + "wall_paint.png", m=3, r=.85), "White cloth": dict(c=(.86, .87, .88), r=.7),
    "Flag red": dict(c=(.62, .05, .09), r=.7), "Flag orange": dict(c=(.85, .32, .04), r=.7), "Leaves yellow": dict(c=(1.0, .95, .40), t=S + "leaves_bright.png", leaf=True), "Leaves copper": dict(c=(.42, .22, .18), t=C + "leaves_broadleaf.png", leaf=True)})
T = Track("slovakia_arena"); at, t = T.at, T.t; L = T.lap; one = lambda x, y: at((x, y))[0]
fence = at(t.FENCE); cloth = at(t.BANNERS); pit = t.loop_of(t.PIT); wide = L.edge.buffer(.05)
yard = Polygon(at([(-500, 1036), (2110, 1036), (2110, 1130), (-500, 1130)])); garden = Polygon(at([(-60, 560), (35, 562), *t.FENCE[1:], (2400, 600), (2304, 830), (2110, 1020), (2110, 1040), (-60, 1040), (-60, 700)]))
T.ground(unary_union([wide, pit]), (.40, .40, .41), .28)
flat("Lawns", "Island grass", garden.difference(unary_union([wide, pit, yard])), .004)
for i in L.islands: flat("Islands", "Island grass", i, .004)
land = unary_union([garden, *L.islands]).difference(unary_union([L.edge.difference(unary_union(L.islands)), yard]))
for p in t.TURF: flat("Islands", "Turf", Polygon(at(p)).intersection(land), .007)
flat("Islands", "Turf", L.islands[2], .007)
T.lines(.13, lift=.0085); T.kerbs(long=.50, lift=.004); T.start_line(wide=.12)
W = lambda p, w=.13: flat("Track_lines", "White line", LineString(at(p)).buffer(w / 2, cap_style="flat"), .009)
boxes = grid_boxes(t, L); f = np.array([np.cos(L.way), np.sin(L.way)]); r = np.array([-f[1], f[0]])
for i, b in enumerate(boxes): flat("Track_lines", "White line", Polygon([b + f * .30, b + r * .22, b - r * .22]), .009)
for a, b in (((588, 819), (706, 821)), ((588, 829), (706, 831)), ((721, 945), (709, 1037)), ((732, 945), (720, 1037))): W([a, b], .06)  # over the timing loops
dash = lambda p, on, off: [flat("Track_lines", "White line", substring(l, s, s + on).buffer(.05, cap_style="flat"), .009) for l in [LineString(at(p))] for s in np.arange(0, l.length, on + off)]
dash([(843, 570), (794, 668)], .55, .35); dash([(1645, 897), (1640, 935), (1622, 975), (1595, 1005), (1565, 1023)], .5, .35); dash([(1675, 895), (1697, 930), (1730, 960), (1770, 980), (1812, 990)], .5, .35)
# The pit lane: a low board with posts on it, white lines, a row of boxes, and brick paving along the building.
T.boards(t.BOARDS, ("Kerb white",), 1.2, .14, .14); W([*t.PIT[:9], t.PIT[9]]); dash([(925, 1076), (1275, 1073)], .45, .48)
for p, _ in T.run(at(t.BOARDS[0]), 2.4): pole((p[0], .1, p[1]), (p[0], .55, p[1]), .025, "Dark steel")
flat("Paving", "Brick paving", yard.difference(unary_union([pit, wide])), .008); flat("Paving", "Paving", Polygon(at([(907, 1092), (1286, 1090), (1286, 1130), (907, 1130)])), .009)
side = LineString(cloth).buffer(-3.0, single_sided=True); side = side if side.centroid.x > cloth[:, 0].mean() else LineString(cloth).buffer(3.0, single_sided=True)
path = LineString(fence).buffer(2.4, single_sided=True); path = path if path.centroid.y > LineString(fence).centroid.y else LineString(fence).buffer(-2.4, single_sided=True)
flat("Paving", "Brick paving", unary_union([path, side]).difference(unary_union([wide, yard])), .007)
# The long fence with its cloths, flags over it, and cloths hung round the far end.
T.fence(fence, 1.15, 2.4, "Dark steel", 0, (1.0, .5)); T.banners(fence + (0, -.05), .85, .15, 3.0, .04, ("White cloth", "Banner 1", "Banner 2")); T.fence(cloth, 1.1, 2.2, "Steel", .16, (1.0, .1)); T.banners(cloth, .8, .2, 2.2, .03, ("White cloth",))
for i, (x, y) in enumerate(((105, 470), (230, 370), (380, 265), (545, 170), (740, 160), (935, 165), (1133, 170), (1327, 178), (1522, 185), (1725, 200), (1925, 208), (2140, 220))):
    p = one(x, y) + (0, .35); pole((p[0], 0, p[1]), (p[0], 4.4, p[1]), .03, "Dark steel"); m = "Flag orange" if i in (0, 3, 6, 9) else "Flag red"
    for s in (0, 1): q = [(p[0], 2.2, p[1]), (p[0] + .75, 2.5, p[1] + .1), (p[0] + .6, 4.2, p[1] + .1), (p[0], 4.4, p[1])]; face("Banners", m, [q[1], q[0], q[3], q[2]] if s else q)
# The building the drivers stand on: a gallery along all of its front, over open bays, the stand in its middle, and the halls behind.
sx0, sz0, sx1, sz1 = t.stand(); g0, g1 = one(2005, 0)[0], one(60, 0)[0]; h = t.DECK; deep = 2.2; back = sz0 - .2
T.stand("Concrete", "Blue steel", "White cloth", 6, None, rail=(.35, .70, 1.05))
for a, b in ((g0, sx0), (sx1, g1)):
    n = max(2, round((b - a) / 5.6)); c = (a + b) / 2; z = sz1 - .35 - deep / 2; block("Buildings", "Paving", c, z, h - .25, b - a, deep, .25, 0, True); block("Buildings", "White cloth", c, sz1 - .33, h - .2, b - a, .04, .75, 0, True)
    for k in (.80, 1.05): block("Buildings", "Blue steel", c, sz1 - .36, h + k, b - a, .05, .05, 0, True)
    for x in np.linspace(a + .1, b - .1, n + 1): block("Buildings", "Blue steel", x, sz1 - .4, 0, .16, .16, h + 1.05)
block("Buildings", "Dark brick", (g0 + g1) / 2, back - .6, 0, g1 - g0, .3, h - .25); block("Buildings", "Hall wall", (g0 + g1) / 2, back - .6, h - .25, g1 - g0, .3, 4.0)
for x in np.arange(g0 + 4, g1 - 3, 7.5): block("Buildings", "Glass", x, back - .42, .9, 2.6, .06, 1.6)
for i in range(16): block("Buildings", "Blue steel", g0 - .15 - i * .28, sz1 - 1.1, h * (15 - i) / 16, .28, 1.0, .05, 0, True)  # (the stairs at its end)
block("Buildings", "Hall wall", (sx0 + sx1) / 2, back - .4, h - .25, sx1 - sx0, .3, 4.2); block("Buildings", "Hall roof", (sx0 + sx1) / 2, sz0 + 1.0, h + 3.4, sx1 - sx0 + .6, 3.0, .1, 0, True)
for x in np.linspace(sx0 + 3, sx1 - 3, 4): block("Buildings", "Glass", x, back - .22, h + .2, 2.6, .06, 2.0)
d, z0 = 34, back - .7
for i in range(14):
    u, v = i / 14, (i + 1) / 14; Z = lambda q: z0 + .4 - (d + .8) * q; Y = lambda q: 7.3 + 2.6 * (1 - (2 * q - 1) ** 2)
    face("Buildings", "Old roof", [(g0 - .4, Y(u), Z(u)), (g1 + .4, Y(u), Z(u)), (g1 + .4, Y(v), Z(v)), (g0 - .4, Y(v), Z(v))])
    for x, s in ((g0, -1), (g1, 1)): q = [(x, 0, Z(u)), (x, 0, Z(v)), (x, Y(v), Z(v)), (x, Y(u), Z(u))]; face("Buildings", "Hall wall", q if s > 0 else [q[1], q[0], q[3], q[2]])
# The arched hall over the brick path from the straight's far end: its face is a path, a strip of gravel and a row of firs away from the fence.
a, b = one(-60, 632), one(560, 191); d = b - a; u = d / np.hypot(*d); n = np.array([u[1], -u[0]]); n = n if n[1] > 0 else -n; o = a + n * 4.6 - u * 3; far, deep = 62, 34
P = lambda s, q, y: (o[0] + u[0] * s + n[0] * q, y, o[1] + u[1] * s + n[1] * q); way = np.arctan2(u[1], u[0]); core = np.array(P(far / 2, deep / 2, 2))
for i in range(16):
    p, q = i / 16, (i + 1) / 16; Y = lambda k: 5.2 + 4.2 * (1 - (2 * k - 1) ** 2); outer("Buildings", "Hall roof", [P(0, p * deep, Y(p)), P(0, q * deep, Y(q)), P(far, q * deep, Y(q)), P(far, p * deep, Y(p))], core)
    for s in (0, far): outer("Buildings", "Hall wall", [P(s, p * deep, 0), P(s, q * deep, 0), P(s, q * deep, Y(q)), P(s, p * deep, Y(p))], core)
for q in (0, deep): outer("Buildings", "Hall wall", [P(0, q, 0), P(far, q, 0), P(far, q, 5.2), P(0, q, 5.2)], core)
for s in np.arange(4, far, 4): c = P(s, -.05, 0); block("Buildings", "Dark steel", c[0], c[2], 0, .15, .15, 5.2, way)
flat("Paving", "Gravel", Polygon([P(s, q, 0)[::2] for s, q in ((0, -1.9), (far, -1.9), (far, 0), (0, 0))]).difference(unary_union([wide, path])), .006)
for s in np.arange(5, 32, 2.6):  # slim firs along it
    c = P(s, -.8, 0); [leaf("Tree_foliage", "Leaves pine", np.array([c[0], k, c[2]]) + rng.normal(0, .10, 3) * (1, 0, 1), rng.normal(0, 1, 3) * (1, .2, 1), .28 * (1.25 - k / 2.6)) for k in np.linspace(.25, 2.3, 22)]
# Shrubs on the bank behind the straight, and the hedge of firs round the end of the last bend.
for x, y, w, m in ((1340, 105, 2.4, "Leaves yellow"), (1510, 95, 3.6, "Leaves yellow"), (1605, 120, 2.4, "Leaves copper"), (1710, 100, 4.6, "Leaves light"), (1930, 110, 3.8, "Leaves yellow"), (1960, 150, 2.6, "Leaves copper"), (2110, 130, 3.0, "Leaves yellow"), (1230, 90, 3.4, "Leaves pine"), (1430, 125, 2.0, "Leaves copper"), (2230, 130, 4.2, "Leaves pine"), (1017, 72, 1.5, "Leaves pine")):
    p = one(x, y) + (0, 1.2); clump(p[0], p[1], rng.uniform(1.3, 2.0), w, m, int(46 * w), .34)
for p, _ in T.run(at([(1350, -30), (1700, -35), (2300, 20)]), 1.1): clump(p[0], p[1], rng.uniform(2.6, 3.6), 1.5, "Leaves pine", 26, .42)
for p, _ in T.run(at([(2112, 1008), (2200, 940), (2290, 840), (2350, 740), (2395, 620), (2410, 480)]), .75): clump(p[0], p[1], rng.uniform(1.7, 2.0), .95, "Leaves pine", 26, .26)
# Round about: an office block across the end, the car park with a white motorhome's worth of cars, a house and wooded hills.
x1 = g1 + 2; block("Buildings", "Office", x1 + 12, one(0, 560)[1] - 12, 0, 12, 44, 7.0); [block("Buildings", "Glass", x1 + 12, one(0, 560)[1] - 12, 1.3 + k * 3.2, 12.2, 42, 1.4) for k in range(2)]; block("Buildings", "Dark brick", x1 + 12, one(0, 560)[1] - 12, 0, 12.1, 44.1, 1.2)
hx, hz = -14.0, 52.0; block("Buildings", "Office", hx, hz, 0, 12, 9, 6); kit.MATERIALS["Tiles"] = dict(c=(.45, .17, .10), t=S + "roof_sheets.png", m=1.0, r=.85)
for s in (-1, 1): q = [(hx - 6.6, 5.8, hz + s * 5.1), (hx + 6.6, 5.8, hz + s * 5.1), (hx + 6.6, 9.4, hz), (hx - 6.6, 9.4, hz)]; face("Buildings", "Tiles", q if s > 0 else [q[1], q[0], q[3], q[2]])
gable = [(hx + 6, 6, hz + 4.5), (hx + 6, 6, hz - 4.5), (hx + 6, 9.2, hz), (hx + 6, 9.2, hz)]; face("Buildings", "Office", gable)
lot = box(g0 - 26, sz1 - 40, g0 - 5, sz1 + 2.2); flat("Roads", "Road", lot, .004); fleet = cars(); [park(fleet[(i * 4 + 1) % len(fleet)], g0 - 16, sz1 - 6 - i * 3.0, 0) for i in range(7)]
T.far_ground(unary_union([garden, yard, path, side]).buffer(.04), "Far lawns", hills=((135, 34, 20, 175), (150, 26, 175, 235), (240, 70, 0, 360)))
hall = Polygon([P(s, q, 0)[::2] for s, q in ((-1, -3), (far + 1, -3), (far + 1, deep + 1), (-1, deep + 1))]); solid = unary_union([garden.buffer(3.5), yard.buffer(1), path.buffer(3), side, hall.buffer(3), box(g0 - 27, sz1 - 42, x1 + 20, sz1 + 2), box(x1 + 4, -40, x1 + 20, 40), box(hx - 9, hz - 8, hx + 9, hz + 8)])
T.wood(box(-20, 46, 44, 78), 95, (7, 13), (4, 7), ("Leaves light", "Leaves park", "Leaves pine"), 46, 1.0, solid); T.wood(box(-34, 4, -4, 60), 45, (6, 12), (4, 7), ("Leaves light", "Leaves pine"), 46, 1.0, solid); T.wood(box(x1 + 20, 20, x1 + 46, 74), 40, (6, 12), (4, 7), ("Leaves light", "Leaves park"), 46, 1.0, solid)
T.save()

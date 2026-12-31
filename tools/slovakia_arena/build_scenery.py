"""Hudy Arena's outdoor track's scenery, tracks/slovakia_arena/slovakia_arena.glb, from shape.py, the satellite picture and a film of it.

    python tools/slovakia_arena/build_scenery.py      (after tools/make_racing_lines.gd)
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "outdoor_kit"))
from draw import *

MATERIALS.update({"Turf": dict(c=(.05, .24, .06), t=S + "painted_tarmac.png", m=1.6, r=.95), "Island grass": dict(c=(.74, .74, .38), t=S + "grass_albedo.png", m=2.4, r=1.0), "Hall wall": dict(c=(.72, .75, .80), t=S + "roof_sheets.png", m=1.6, r=.55), "Hall roof": dict(c=(.66, .68, .72), t=S + "roof_sheets.png", m=2.0, r=.5), "Blue steel": dict(c=(.03, .10, .42), r=.5), "Hatch": dict(c=(.8, .8, .78), r=.8), "Office": dict(c=(.80, .80, .78), t=S + "wall_paint.png", m=3, r=.85), "Stand roof": dict(c=(.72, .74, .78), t=S + "roof_sheets.png", m=1.6, r=.5)})
T = Track("slovakia_arena"); at, t = T.at, T.t; L = T.lap; rim = at(t.WALLS[0]); x0, x1 = at((-40, 0))[0][0], at((1740, 0))[0][0]; zn = at((0, 20))[0][1]
pit = t.loop_of(t.PIT); garden = Polygon(np.vstack([rim, at(t.WALLS[1])[1:]])); hatch = Polygon(at([(405, 112), (520, 100), (495, 140), (478, 190), (462, 185), (440, 140)]))
wide = L.edge.buffer(.05); T.ground(unary_union([wide, pit, hatch.buffer(.02)]), (.40, .40, .41), .28)
flat("Lawns", "Island grass", garden.difference(unary_union([wide, pit, hatch])), .004)
flat("Islands", "Island grass", L.islands[0], .004); flat("Islands", "Concrete", L.islands[1], .004)
for p in t.TURF: flat("Islands", "Turf", Polygon(at(p)).buffer(.35).buffer(-.1).difference(T.tarmac), .007)
T.lines(.13, lift=.0085); T.kerbs(long=.50, lift=.004); T.start_line(wide=.12)
for i in range(6): a = at([(415 + i * 14, 112 + i * 2)])[0]; flat("Track_lines", "White line", LineString([a, a + (1.6, 2.4)]).buffer(.05).intersection(hatch), .009)
boxes = grid_boxes(t, L); f = np.array([np.cos(L.way), np.sin(L.way)]); r = np.array([-f[1], f[0]])
for i, b in enumerate(boxes): flat("Track_lines", "White line", Polygon([b + f * .30, b + r * .22, b - r * .22]), .009)
for p, w in (((1200, 240), -90), ((1147, 110), 180)):  # pairs of lines over the timing loops
    a, b = L.across(at(p)[0], np.radians(w)); n = np.array([np.cos(np.radians(w)), np.sin(np.radians(w))]) * .12; [flat("Track_lines", "White line", LineString([a + n * s, b + n * s]).buffer(.025), .009) for s in (-1, 1)]
# The pit lane by the hall: a low red and white board with posts on it, brick paving, and the straight's hedge of small firs.
T.boards(t.BOARDS, ("Kerb red", "Kerb white"), 1.2, .14, .14)
for p, _ in T.run(at(t.BOARDS[0]), 2.4): pole((p[0], .1, p[1]), (p[0], 1.0, p[1]), .03, "Dark steel")
hall0, hall1 = at((280, 0))[0][0], at((1530, 0))[0][0]; brick = box(hall0 - 4, zn - .4, hall1 + 6, pit.bounds[1] + .3).difference(unary_union([pit, wide])); flat("Paving", "Brick paving", brick, .008)
path = LineString(at([(-60, 640), (-30, 420), (-20, 160), (60, 60), (300, 30)])).buffer(1.1).difference(unary_union([wide, brick])); flat("Paving", "Brick paving", path, .007)
sx0, sz0, sx1, sz1 = t.stand(); T.stand("Concrete", "Blue steel", None, 6, None, rail=(.35, .70, 1.05))
for s in (-1, 1):  # (stairs down either end of the gallery)
    for i in range(18): X = (sx0 if s < 0 else sx1) + s * (.15 + i * .28); block("Rostrum", "Blue steel", X, sz1 - .7, t.DECK * (17 - i) / 18, .28, 1.0, .05, 0, True)
# The hall behind, clad in pale sheets, with a door and windows, and a canopy over the gallery.
d = 38; block("Buildings", "Hall wall", (hall0 + hall1) / 2, sz0 - d / 2, 0, hall1 - hall0, d, 8.0)
for i in range(14):
    u, v = i / 14, (i + 1) / 14; Z = lambda q: sz0 + .5 - (d + 1) * q; Y = lambda q: 8.0 + 2.6 * (1 - (2 * q - 1) ** 2)
    face("Buildings", "Hall roof", [(hall0 - .4, Y(u), Z(u)), (hall1 + .4, Y(u), Z(u)), (hall1 + .4, Y(v), Z(v)), (hall0 - .4, Y(v), Z(v))])
    for x, s in ((hall0, -1), (hall1, 1)): q = [(x, 7.9, Z(u)), (x, 7.9, Z(v)), (x, Y(v), Z(v)), (x, Y(u), Z(u))]; face("Buildings", "Hall wall", q if s > 0 else [q[1], q[0], q[3], q[2]])
for x in np.arange(hall0 + 3, hall1 - 2, 6): block("Buildings", "Blue steel", x, sz0 + .02, 0, .25, .12, 8.0)
for x in (sx0 + 3, sx1 - 3): block("Buildings", "Blue steel", x, sz0 + .05, t.DECK, 2.6, .1, 2.8); block("Buildings", "Glass", x, sz0 + .12, t.DECK + 1.3, 2.2, .06, 1.1)
for x in np.linspace(hall0 + 5, hall1 - 5, 6): block("Buildings", "Glass", x, sz0 + .04, .6, 3.2, .08, 1.8)
block("Buildings", "Stand roof", (sx0 + sx1) / 2, sz0 + 1.6, t.DECK + 4.2, sx1 - sx0 + 2, 3.4, .1, 0, True)
# The long arched hall that cuts the corner beyond the straight.
a, b = at([(1185, 712), (1580, 420)]); d = b - a; way = np.arctan2(d[1], d[0]); u, n = d / np.hypot(*d), np.array([-d[1], d[0]]) / np.hypot(*d); o = a + n * 1.0 - u * 26; far, deep = np.hypot(*d) + 28, 32
P = lambda s, q, y: (o[0] + u[0] * s + n[0] * q, y, o[1] + u[1] * s + n[1] * q)
core = np.array(P(far / 2, deep / 2, 2))
for i in range(16):
    p, q = i / 16, (i + 1) / 16; Y = lambda k: 4.6 + 4.6 * (1 - (2 * k - 1) ** 2); outer("Buildings", "Hall roof", [P(0, p * deep, Y(p)), P(0, q * deep, Y(q)), P(far, q * deep, Y(q)), P(far, p * deep, Y(p))], core)
    for s, turn in ((0, 0), (far, 1)): c = [P(s, p * deep, 0), P(s, q * deep, 0), P(s, q * deep, Y(q)), P(s, p * deep, Y(p))]; outer("Buildings", "Hall wall", c, core)
for q in (0, deep): c = [P(0, q, 0), P(far, q, 0), P(far, q, 4.6), P(0, q, 4.6)]; outer("Buildings", "Hall wall", c, core)
for s in np.arange(4, far, 4): c = P(s, -.05, 0); block("Buildings", "Dark steel", c[0], c[2], 0, .15, .15, 4.6, way)
for s in np.arange(far - 26, far - 2, 3.2):  # slim firs along it
    c = P(s, -.55, 0); q = Point(c[0], c[2])
    if q.distance(L.edge) > .5: [leaf("Tree_foliage", "Leaves pine", np.array([c[0], k, c[2]]) + rng.normal(0, .10, 3) * (1, 0, 1), rng.normal(0, 1, 3) * (1, .2, 1), .28 * (1.25 - k / 2.6)) for k in np.linspace(.25, 2.3, 22)]
hedge = [p for p in at([(-20, 672), (200, 664), (700, 700), (1060, 727)])]
T.wall(hedge, 1.2, "Hedge", .9); T.fence([p + (0, 1.0) for p in hedge], 2.2, 3.0, "Dark steel", .25, (1.0,))
for p, _ in T.run([p + (0, 1.9) for p in hedge], 2.1): clump(p[0], p[1], rng.uniform(1.6, 3.2), rng.uniform(1.6, 2.4), rng.choice(["Leaves light", "Leaves pine", "Leaves park"]), 26, .5)
# Round about: the office block, the car park, a house over the hedge and wooded hills on all sides.
block("Buildings", "Office", x1 + 26, 0, 0, 26, 52, 9); [block("Buildings", "Glass", x1 + 26, 0, 1.4 + k * 3.2, 26.2, 52.2, 1.5) for k in range(2)]; block("Buildings", "Hall wall", hall1 + 12, sz0 - 22, 0, 18, 40, 6.5)
hx, hz = at((-90, 1050))[0]; block("Buildings", "Office", hx, hz, 0, 12, 9, 6); kit.MATERIALS["Tiles"] = dict(c=(.45, .17, .10), t=S + "roof_sheets.png", m=1.0, r=.85)
for s in (-1, 1): q = [(hx - 6.6, 5.8, hz + s * 5.1), (hx + 6.6, 5.8, hz + s * 5.1), (hx + 6.6, 9.4, hz), (hx - 6.6, 9.4, hz)]; face("Buildings", "Tiles", q if s > 0 else [q[1], q[0], q[3], q[2]])
gable = [(hx + 6, 6, hz + 4.5), (hx + 6, 6, hz - 4.5), (hx + 6, 9.2, hz), (hx + 6, 9.2, hz)]; face("Buildings", "Office", gable)
lot = box(hall0 - 24, sz0 - 40, hall0 - 1, zn + 2); flat("Roads", "Road", lot, .004); fleet = cars(); [park(fleet[(i * 4 + 1) % len(fleet)], hall0 - 17, sz0 - 6 - i * 3.0, 0) for i in range(7)]
T.far_ground(garden.buffer(.04), "Far lawns", hills=((135, 34, 20, 175), (150, 26, 175, 235), (240, 70, 0, 360)))
solid = unary_union([garden.buffer(2.5), Polygon([(P(s, q, 0)[0], P(s, q, 0)[2]) for s, q in ((-1, -1), (far + 1, -1), (far + 1, deep + 1), (-1, deep + 1))]).buffer(2), box(hall0 - 25, sz0 - 42, hall1 + 24, zn + 3), box(hx - 9, hz - 8, hx + 9, hz + 8)])
T.wood(box(-20, rim[0][1] + 4, 70, rim[0][1] + 40), 95, (7, 13), (4, 7), ("Leaves light", "Leaves park", "Leaves pine"), 46, 1.0, solid); T.wood(box(-34, -6, x0 - 3, 60), 45, (6, 12), (4, 7), ("Leaves light", "Leaves pine"), 46, 1.0, solid); T.wood(box(x1 + 2, 26, x1 + 34, 74), 40, (6, 12), (4, 7), ("Leaves light", "Leaves park"), 46, 1.0, solid)
T.save()

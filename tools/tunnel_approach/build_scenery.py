"""Tunnel Approach's scenery, tracks/tunnel_approach/tunnel_approach.glb, from shape.py and films of it. The flyover
overhead only shows from underneath, so the sun still gets in.

    python tools/tunnel_approach/build_scenery.py      (after tools/make_racing_lines.gd)
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "outdoor_kit"))
from draw import *

MATERIALS.update({"Brown carpet": dict(c=(.30, .15, .065), t=S + "painted_tarmac.png", m=1.2, r=1.0), "Pale brick": dict(c=(.74, .66, .50), r=.9), "Rail yellow": dict(c=(.82, .58, .10), r=.55), "Kerb stone": dict(c=(.66, .62, .54), t=S + "wall_paint.png", m=1.0, r=.9), "Flyover": dict(c=(.60, .58, .53), t=S + "wall_paint.png", m=4.0, r=.95), "Tile": dict(c=(.40, .36, .32), t=S + "concrete.png", m=.8, r=.9), "Planter red": dict(c=(.40, .08, .06), t=S + "wall_paint.png", m=1.6, r=.85), "Lamp green": dict(c=(.06, .30, .16), r=.6)})
T = Track("tunnel_approach"); at, t = T.at, T.t; L = T.lap; rim = np.array(L.edge.exterior.coords); yard = L.edge
T.ground(yard.buffer(.3), (.215, .215, .205), .26, 1.6, .8)
for i in L.islands[:4]:  # loose islands: brown carpet with bricks laid round
    flat("Islands", "Brown carpet", i, .03); n = max(6, round(i.exterior.length / .22))
    for k in range(n): a, b = (np.array(i.exterior.interpolate(e / n, normalized=True).coords[0]) for e in (k, k + 1)); d = b - a; m = (a + b) / 2; block("Timbers", "Pale brick" if k % 4 else "Kerb white", m[0], m[1], 0, np.hypot(*d) - .015, .09, .06, np.arctan2(d[1], d[0]))
for b in t.BARS: T.boards([b], ("Brown carpet",), .6, .11, .07); T.boards([b], ("Pale brick",), .6, .06, .075)
T.start_line(wide=.05)
# A raised kerb all round with a yellow railing on it, paving beyond, and benches.
T.wall(np.array(yard.buffer(.16).exterior.coords)[::3].tolist() + [np.array(yard.buffer(.16).exterior.coords)[0]], .22, "Kerb stone", .22)
ring = Polygon(np.array(yard.buffer(.34).simplify(.05).exterior.coords)); r = np.array([p for p, _ in T.run(ring.exterior.coords, 1.6)]); T.fence(r, .92, 1.7, "Rail yellow", 0, (.5, 1.0), .22, thick=.028)
pave = yard.buffer(5.2); flat("Paving", "Tile", pave.difference(yard.buffer(.2)), .02)
c = np.array(yard.centroid.coords[0])
for a in np.radians([200, 228, 256, 290, 318]):
    p = c + np.array([np.cos(a), np.sin(a)]) * 11.4; block("Benches", "Grey paint", p[0], p[1], .42, 1.6, .5, .07, a + np.pi / 2, True); [block("Benches", "Grey paint", p[0] - np.sin(a) * o, p[1] + np.cos(a) * o, 0, .12, .45, .42, a + np.pi / 2) for o in (-.6, .6)]
for i in range(3): block("Buildings", "Planter red", c[0] - 13.6, c[1] - 1 + i * 0, .0, 1.2, 9, 1.0) if i == 0 else None
for i in range(5): block("Buildings", "Kerb stone", c[0] - 12.4 + i * .32, c[1] + 5.2, 0, .32, 2.4, 1.0 - i * .2)
# The flyover: two rows of round columns, and beams side by side with a deck on them, curving over.
N = "Deck_over"; path = [np.array([c[0] - 46 + s, c[1] + 1.5 + .0052 * (s - 46) ** 2]) for s in np.arange(0, 93, 6.0)]
way = [np.arctan2(*(b - a)[::-1]) for a, b in zip(path, path[1:])]; way = [way[0]] + [(a + b) / 2 for a, b in zip(way, way[1:])] + [way[-1]]; off = lambda i, o: path[i] + np.array([-np.sin(way[i]), np.cos(way[i])]) * o
for i in range(len(path) - 1):
    for k in range(13):
        o0, o1 = -9.1 + k * 1.4, -9.1 + k * 1.4 + .95; a, b, e, f = off(i, o0), off(i + 1, o0), off(i + 1, o1), off(i, o1)
        face(N, "Flyover", [(a[0], 5.4, a[1]), (b[0], 5.4, b[1]), (e[0], 5.4, e[1]), (f[0], 5.4, f[1])])
        for u, v, s in ((a, b, 1), (f, e, -1)): q = [(u[0], 5.4, u[1]), (v[0], 5.4, v[1]), (v[0], 6.3, v[1]), (u[0], 6.3, u[1])]; outer(N, "Flyover", q, ((a + f) / 2)[[0, 0, 1]] * (1, 0, 1) + (0, 5.8, 0))
        g, h = off(i, o0 + 1.4), off(i + 1, o0 + 1.4); face(N, "Flyover", [(a[0], 6.3, a[1]), (b[0], 6.3, b[1]), (h[0], 6.3, h[1]), (g[0], 6.3, g[1])])
    for s in (-1, 1):  # the parapets
        a, b = off(i, s * 9.6), off(i + 1, s * 9.6); outer(N, "Flyover", [(a[0], 5.9, a[1]), (b[0], 5.9, b[1]), (b[0], 7.9, b[1]), (a[0], 7.9, a[1])], (path[i][0], 6.5, path[i][1]))
for x, z in ((-11.6, -5.2), (11.4, -5.0), (-12.5, 9.5), (12.6, 9.5)): pole((c[0] + x, 0, c[1] + z), (c[0] + x, 5.5, c[1] + z), .85, "Flyover", "Columns", 20)
T.stand("Kerb stone", "Rail yellow", None, 2, None, rail=(.5, .9), under="Kerb stone")
for x, z in ((-4.5, -11.5), (4.5, -11.3), (10.5, -8.6), (-10.5, -9.5)): T.lamp(c[0] + x, c[1] + z, 4.6, "Lamp green", 2)
# Palms and shrubs in the garden, the roads either side of it and the city beyond.
for i in range(26): a = np.radians(186 + i * 6.4); R = 14.5 + (i % 3) * 2.2; T.palm(c[0] + np.cos(a) * R, c[1] + np.sin(a) * R, rng.uniform(5.5, 8.5))
g = yard.buffer(26); T.wood(g.difference(yard.buffer(9)).intersection(box(-40, -40, 80, c[1] - 6)), 60, (1.2, 2.6), (2.0, 3.2), ("Leaves park", "Leaves dark"), 26, .5); T.wood(g.difference(yard.buffer(8)).intersection(box(-40, c[1] + 10, 80, 90)), 36, (1.2, 3.5), (2.0, 3.6), ("Leaves park", "Leaves dark"), 26, .55)
roads = unary_union([box(-150, c[1] - 47, 190, c[1] - 31), box(-150, c[1] + 33, 190, c[1] + 45)]); flat("Roads", "Road", roads, .012); T.far_ground(pave.buffer(-.02), "Lawn grass")
fleet = cars(); [park(fleet[(i * 5 + 1) % len(fleet)], c[0] - 28 + i * 8.5, c[1] - 35 - (i % 2) * 4, 0) for i in range(8)]
for i, (w, d, h) in enumerate(((26, 24, 96), (30, 24, 128), (24, 24, 88), (34, 26, 140), (26, 22, 104), (28, 24, 118), (24, 24, 92), (30, 26, 132))): x, z = -110 + i * 34, -86 - (i % 2) * 14; block("City", ("Flyover", "Paving", "Grey paint")[i % 3], x, z, 0, w, d, h); [block("City", "Glass", x, z, 2.5 + k * 5, w + .3, d + .3, 2.4, 0, True) for k in range(int(h / 5))]
for i in range(6): x = -80 + i * 40; block("City", ("Paving", "Grey paint")[i % 2], x, c[1] + 74, 0, 28, 24, 90 + (i * 37) % 50); [block("City", "Glass", x, c[1] + 74, 2.5 + k * 5, 28.3, 24.3, 2.4, 0, True) for k in range(16)]
T.save()

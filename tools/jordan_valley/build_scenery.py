"""Jordan Valley's scenery, tracks/jordan_valley/jordan_valley.glb, from shape.py, the satellite picture and a film of it.

    python tools/jordan_valley/build_scenery.py      (after tools/make_racing_lines.gd)
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "outdoor_kit"))
from draw import *

MATERIALS.update({"Teal paint": dict(c=(.13, .33, .31), t=S + "painted_tarmac.png", m=2.4, r=.85), "Sand wall": dict(c=(.80, .68, .46), t=S + "wall_paint.png", m=1.6, r=.9), "Canopy": dict(c=(.78, .74, .64), r=.75), "Lamp green": dict(c=(.10, .30, .24), r=.6), "Stand roof": dict(c=(.72, .73, .74), t=S + "roof_sheets.png", m=1.4, r=.6)})
T = Track("jordan_valley"); at, t = T.at, T.t; wall = Polygon(at(t.WALLS[0])); x0, z0, x1, z1 = wall.bounds
T.ground(wall, (.29, .265, .26), .28)
pit = Polygon(at([(520, 145), (520, 194), (960, 194), (960, 145)])); T.paint(wall.difference(T.lap.edge).difference(pit), "Teal paint"); T.islands("Teal paint"); T.lines(.12)
T.kerbs(long=.55); T.start_line(); T.boxes()
for a, b in (((545, 150), (645, 190)), ((835, 150), (945, 190))):  # hatched either side of the pit area
    q = box(*at(a)[0], *at(b)[0]); flat("Track_lines", "White line", q.exterior.buffer(.05), .0085)
    for i in range(7): x = q.bounds[0] + .3 + i * .6; flat("Track_lines", "White line", LineString([(x, q.bounds[3]), (x + .7, q.bounds[1])]).buffer(.05).intersection(q), .0085)
T.boards(t.BEAMS, ("Yellow board", "Black board"), .40, .12, .10)
ring = [(x0 - .1, z0), (x0 - .1, z1 + .1), (x1 + .1, z1 + .1), (x1 + .1, z0)]
T.wall([(x0 - .1, z0), (at((540, 145))[0][0], z0)], .5, "Sand wall", .25); T.wall([(at((950, 145))[0][0], z0), (x1 + .1, z0)], .5, "Sand wall", .25); T.wall(ring, .85, "Sand wall", .25)
T.fence(ring, 2.2, 2.4, "Steel", .16, (.42, 1.0), .85)
for x in np.linspace(x0 + 3, x1 - 3, 5): T.lamp(x, z1 + 1.2, 10, "Lamp green")
for z in (z0 + 6, z1 - 6): T.lamp(x0 - 1.4, z, 10, "Lamp green", turn=1.57); T.lamp(x1 + 1.4, z, 10, "Lamp green", turn=1.57)
# The pits: brick paving, then a terrace under a roof of five round vaults, where the drivers stand.
sx0, sz0, sx1, sz1 = t.stand(); pave = box(x0 - 2, z0 - 7.5, x1 + 2, z0 - .12); flat("Paving", "Brick paving", pave.difference(wall).union(pit), .006)
T.stand("Concrete", "Lamp green", "Canopy", 6, None, under="Sand wall", stairs=1)
back = sz0 - 9; block("Rostrum", "Concrete", (sx0 + sx1) / 2, (back + sz0) / 2, 0, sx1 - sx0 + 6, sz0 - back, t.DECK, 0)
for i in range(5):
    w = (sx1 - sx0 + 5) / 5; cx = sx0 - 2.5 + w * (i + .5); an = np.linspace(0, np.pi, 11)
    for a, b in zip(an, an[1:]):
        p = [(cx - np.cos(k) * w / 2, t.DECK + 3.0 + np.sin(k) * 1.0) for k in (a, b)]
        for flip in (0, 1): q = [(p[0][0], p[0][1] - .08 * flip, sz1 + 1.0), (p[1][0], p[1][1] - .08 * flip, sz1 + 1.0), (p[1][0], p[1][1] - .08 * flip, back), (p[0][0], p[0][1] - .08 * flip, back)]; face("Buildings", "Stand roof", q[::-1] if flip else q)
    for z in (sz1 - .3, back + .3): block("Buildings", "Lamp green", cx - w / 2, z, t.DECK, .16, .16, 3.1); block("Buildings", "Lamp green", cx + w / 2, z, t.DECK, .16, .16, 3.1)
for x in np.arange(sx0 + 1, sx1, 2.4): block("Buildings", "Grey paint", x, sz0 - 2.5, t.DECK + .7, 1.8, .7, .05, 0, True); block("Buildings", "Dark steel", x, sz0 - 2.5, t.DECK, .1, .5, .7)
block("Buildings", "White paint", x0 - 13, (z0 + z1) / 2 - 8, 0, 18, 46, 7.5); block("Buildings", "Stand roof", x0 - 13, (z0 + z1) / 2 - 8, 7.5, 18.6, 46.6, .3)
near = unary_union([wall, pave]); T.far_ground(near.buffer(.05), "Far lawns", hills=((120, 26, 0, 200), (230, 60, 20, 190), (330, 45, 200, 360)))
T.wood(box(x0 - 20, z1 + 2.5, x1 + 26, z1 + 26), 90, (6, 12), (4, 7), cards=46, size=.95); T.wood(box(x1 + 3, z0 - 20, x1 + 22, z1 + 4), 45, (6, 11), (4, 7), cards=46, size=.95); T.wood(box(x0 + 4, back - 22, x1 + 2, back - 5), 30, (5, 9), (4, 6), cards=46)
for x, z in ((x1 + 4, z0 - 6), (x1 + 6, z1 + 5), (x0 + 12, z1 + 4), (x0 + 34, z1 + 4.5)): tree(x, z, 9.5, 7.5, "Leaves park", 260, .55)
for i, (w, d, h) in enumerate(((24, 20, 92), (22, 22, 104), (26, 20, 88), (20, 24, 110), (24, 22, 96), (26, 26, 80))): x, z = -120 + i * 44, -150 - (i % 3) * 22; block("City", "Paving", x, z, 0, w, d, h); [block("City", "Glass", x, z, 3 + k * 6.5, w + .3, d + .3, 2.2, 0, True) for k in range(int(h / 6.5))]
T.save()

"""Tin Shui Wai's scenery, tracks/tin_shui_wai/tin_shui_wai.glb, from shape.py, the satellite picture and films of it.

    python tools/tin_shui_wai/build_scenery.py      (after tools/make_racing_lines.gd)
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "outdoor_kit"))
from draw import *

MATERIALS.update({"Green paint": dict(c=(.09, .42, .14), t=S + "painted_tarmac.png", m=2.4, r=.85), "Fence sheet": dict(c=(.34, .30, .26), t=S + "roof_sheets.png", m=1.6, r=.45), "Pale wall": dict(c=(.90, .87, .80), t=S + "wall_paint.png", m=2.2, r=.85), "Stone": dict(c=(.42, .39, .35), t=S + "concrete.png", m=.6, r=.95), "Pale line": dict(c=(.88, .84, .70), t=S + "painted_tarmac.png", m=.8, r=.8), "Stand roof": dict(c=(.80, .79, .76), r=.7)})
T = Track("tin_shui_wai"); at, t = T.at, T.t; fence, front = at(t.WALLS[0]), at(t.WALLS[1]); yard = Polygon(np.vstack([fence, front[::-1]]))
T.ground(yard, (.40, .34, .29), .26, 1.6, .8)
T.paint(yard.difference(T.lap.edge), "Green paint"); T.islands("Green paint"); T.lines(.07, "Pale line"); T.start_line("Pale line", .06); T.boxes(mat="Pale line")
for k in T.lap.kerbs():  # rough stones set round the end
    for i in range(int(k.length / .17)):
        q = np.array(k.interpolate((i + .5) * .17).coords[0]); c = Point(q).buffer(.12); q = q + (0, -.09); block("Kerbs", "Stone", q[0], q[1], 0, rng.uniform(.13, .19), rng.uniform(.10, .15), rng.uniform(.025, .05), rng.uniform(0, 3))
T.boards(t.BEAMS, ("Yellow board", "Black board"), .30, .08, .08)
# The fence: a white footing and ribbed metal sheets between posts, 2.4 m high.
T.wall(fence, .45, "White paint", .20); T.wall(fence, 2.0, "Fence sheet", .05, .47)
for p, _ in T.run(fence, 1.5): pole((p[0], 0, p[1]), (p[0], 2.55, p[1]), .05, "Dark steel", "Fence")
for p, _ in T.run(fence, 1.5): block("Fence", "Dark steel", p[0], p[1], .30, .16, .24, .12)
# The building's curved white walls with steel rails on them, a walk behind, and rooms under a flat roof at either end.
T.wall(front, 1.0, "Pale wall", .22); T.fence(front, .55, 1.6, "Steel", 0, (.45, 1.0), 1.0, "Fence", thick=.028)
sx0, sz0, sx1, sz1 = t.stand(); back = sz1 + 9; walk = box(front[0][0] - 2, front[0][1], front[-1][0] + 3, back).difference(yard); flat("Paving", "Paving", walk, .02)
T.stand("Concrete", "Steel", None, 4, None, rail=(.5, .95), under="Pale wall")
for a, b in ((0, 8), (9, 15)):
    c = front[a:b + 1] if a == 0 else front[a:]; m = c[len(c) // 2]; out = 2.6 * (-1 if a == 0 else 1); q = (m + (front[0] if a == 0 else front[-1]) + (front[8] if a == 0 else front[9])) / 3 + (out * 1.2, 3.4)
    block("Buildings", "Pale wall", q[0], q[1], 0, 6.5, 6.0, 3.1, .5 if a == 0 else -.5); block("Buildings", "Stand roof", q[0], q[1], 3.1, 8.6, 7.6, .35, .5 if a == 0 else -.5, True); block("Buildings", "Glass", q[0], q[1] - .2, .9, 5.2, 5.75, 1.3, .5 if a == 0 else -.5)
for i in range(5): x = sx0 - 2 + i * (sx1 - sx0 + 4) / 4; block("Buildings", "Pale wall", x, sz1 + 4.5, 0, .35, .35, 3.0)
block("Buildings", "Stand roof", (sx0 + sx1) / 2, sz1 + 5.5, 3.0, sx1 - sx0 + 7, 5.0, .3, 0, True); block("Buildings", "Pale wall", (sx0 + sx1) / 2, sz1 + 8.2, 0, sx1 - sx0 + 7, .2, 3.0)
for x, z in ((8, fence[0][1] - .8), (22, fence[1][1] - .7), (36, fence[3][1] - .8)): T.lamp(x, z, 7, "Dark steel", 1)
T.lamp(front[0][0] - 1.5, front[0][1] + 3, 7, "Dark steel", 1); T.lamp(front[-1][0] + 1.5, front[-1][1] + 3, 7, "Dark steel", 1)
# The footbridge and road over the fence, and trees all round.
z = fence[0][1] - 14; block("Buildings", "Pale wall", 6, z + 1, 4.6, 7, 34, .5, .4, True); block("Buildings", "Glass", 6, z + 1, 5.1, 6.6, 34, 2.0, .4); block("Buildings", "Stand roof", 6, z + 1, 7.1, 7.6, 35, .3, .4, True)
for k in (-12, 8): block("Buildings", "Pale wall", 6 - np.sin(.4) * k, z + 1 + np.cos(.4) * k, 0, 1.2, 1.2, 4.6)
road = box(-60, z - 14, 110, z - 4); flat("Roads", "Road", road, .01); T.far_ground(unary_union([yard, walk]).buffer(.04), "Far lawns", hills=((190, 18, 0, 360), (330, 40, 150, 260)))
clear = unary_union([yard.buffer(3.0), walk.buffer(1), road.buffer(1.5), box(0, z - 18, 12, z + 16)])
T.wood(box(-10, z - 3, 58, fence[0][1] - 1), 42, (5, 8.5), (3.5, 5.5), cards=46, clear=clear); T.wood(box(front[-1][0] + 1, z, front[-1][0] + 26, back + 14), 55, (6, 10), (4, 6.5), cards=46, clear=clear); T.wood(box(-24, 0, front[0][0] - 1, back + 14), 40, (5, 9), (4, 6), cards=46, clear=clear); T.wood(box(-10, back + 1, 60, back + 18), 50, (5, 9), (4, 6), cards=46)
for i, (w, d, h) in enumerate(((26, 22, 112), (24, 22, 108), (26, 22, 116), (24, 24, 104), (26, 22, 112))): x, q = -90 + i * 52, -120 - (i % 2) * 26; block("City", "Pale wall", x, q, 0, w, d, h); [block("City", "Glass", x, q, 3 + k * 6.0, w + .3, d + .3, 1.8, 0, True) for k in range(int(h / 6.0))]
T.save()

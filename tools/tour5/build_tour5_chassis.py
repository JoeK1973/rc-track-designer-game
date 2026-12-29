# Builds the 1:5 four-wheel drive touring car's chassis: the hatchback's (tools/hatch5/), our own design, let out to a
# 530 mm wheelbase. The plate, belt, belt tunnel and side tubes are 20 mm longer just ahead of the engine; everything
# else keeps its shape. The bumpers and body posts are its own, for the longer shells;
# the rear one is small enough for the shortest of them (the Sports coupe's tail).
#   blender -b --factory-startup -P tools/tour5/build_tour5_chassis.py -- <out.glb>
import os
ME5 = os.path.dirname(os.path.abspath(__file__)); H5 = os.path.join(ME5, "..", "hatch5", "build_hatch5_chassis.py")
SRC5 = open(H5).read(); A5, Z5 = SRC5.split("LAY_F, LAY_R = -30., 30.\n"); __file__ = H5
exec(A5)
LONGER, X0, X1 = 20., 100., 122.                                    # how much, and where it's let in
def bumpers():
    group("chassis"); f = AXLE + 10; q = lambda x: x - LONGER/2     # (these are where they end up; the stretch adds the rest)
    prism("foam", rounded([(q(420), 0), (q(414), 66), (q(398), 108), (q(376), 136), (q(358), 136), (q(366), 96), (q(376), 0), (q(366), -96), (q(358), -136), (q(376), -136), (q(398), -108), (q(414), -66)], 8, 3), [], 30, 62)
    prism("plastic", rounded([(q(418), 0), (q(410), 66), (q(386), 108), (q(350), 122), (322, 56), (322, -56), (q(350), -122), (q(386), -108), (q(410), -66)], 8, 3), [], 18, 29)
    for s in (1, -1):
        cyl("wire", (q(338), s*60, 22), (q(338), s*60, 124), 4.6, 12); cyl("wire", (-378+LONGER/2, s*60, 66), (-378+LONGER/2, s*60, 164), 4.6, 12)
        side("silver", [(-308, 86), (-308, 100), (-380, 88), (-380, 74)], [], s*32, 6); cyl("alloy_grey", (-308, s*32, 20), (-370, s*32, 76), 3.6, 10)
    box("silver", -370, -358, -76, 76, 74, 88, 3); box("foam", -384, -370, -84, 84, 62, 96, 5); cyl("silver", (-368, -60, 92), (-368, 60, 92), 4, 10)
BODY5, LAST5 = Z5.split("exec(", 1)
exec("LAY_F, LAY_R = -30., 30.\n" + BODY5)
for g, p in GROUPS.items():
    for q in p.v:
        if g[0] == "chassis" and q.z < 34 and abs(q.x) < 180 and abs(q.y) > 124: q.y = math.copysign(124+(abs(q.y)-124)*.45, q.y)      # the side tubes, in from the narrower doors
        q.x += LONGER*min(1., max(0., (q.x-X0)/(X1-X0))) - LONGER/2
SHIFT_CAR = 10.6
exec("exec(" + LAST5)

# Builds the 1:5 four-wheel drive car's chassis: our own design of the usual large-scale kind. The 2WD
# touring car's plate, arms, shocks and two-stroke engine (tools/tc5/build_tc5_chassis.py), with what makes
# this one four-wheel drive: a gear diff at each end, tied by one toothed belt that runs down a tunnel beside the
# middle of the plate; drive shafts to the front wheels; a cable-worked disc on each front hub, and a disc on the
# gear shaft, which the belt shares out to all four.
#   blender -b --factory-startup -P tools/hatch5/build_hatch5_chassis.py -- <out.glb>
# Millimetres: x forward (0 = middle of the wheelbase), y left, z up from the ground.
import os, sys, math
ME = os.path.dirname(os.path.abspath(__file__)); __file__ = os.path.join(ME, "..", "tc5", "build_tc5_chassis.py")
SRC = open(__file__).read(); FIRST, REST = SRC.split("\nLAY_F, LAY_R = ")
old = "AXLE, HUB, KING_F, KING_R, SHIFT_CAR, ARM = 260., 63.5, 135., 132., 15.6, 45."; assert old in FIRST
exec(FIRST.replace(old, "AXLE, HUB, KING_F, KING_R, SHIFT_CAR, ARM = 255., 63.5, 134., 134., 10.2, 45."))
mat("belt", (.03, .03, .033), .8); mat("plastic", (.024, .024, .027), .5)
YB, RP = -29., 41.                                             # where the belt runs, and its pulleys' radius
Y = R(-90, 'X')
def bumpers():
    group("chassis")
    prism("foam", rounded([(384, 0), (378, 70), (360, 112), (338, 132), (322, 132), (334, 90), (342, 0), (334, -90), (322, -132), (338, -132), (360, -112), (378, -70)], 8, 3), [], 28, 58); prism("plastic", rounded([(376, 0), (370, 66), (350, 106), (326, 122), (322, 56), (322, -56), (326, -122), (350, -106), (370, -66)], 8, 3), [], 18, 27)
    for s in (1, -1):
        cyl("wire", (270, s*42, 60), (270, s*42, 132), 4.4, 12)                                          # the bonnet's posts
        side("silver", [(-308, 86), (-308, 100), (-349, 88), (-349, 74)], [], s*32, 6); cyl("alloy_grey", (-308, s*32, 20), (-344, s*32, 76), 3.6, 10)
        for x in (128, -128):                                                                             # brackets out to the pegs in the sills
            prism("plastic", rounded([(x-16, s*108), (x+16, s*108), (x+6, s*164), (x-6, s*164)][::s], 3, 2), [disc(x, s*128, 5, 12)], 14, 20); box("plastic", x-7, x+7, min(s*158, s*168), max(s*158, s*168), 14, 34, 2)
    box("silver", -350, -340, -88, 88, 74, 88, 3); box("foam", -361, -350, -92, 92, 60, 92, 5)
def hub(front):
    """left: an upright; the front ones have a drilled disc and a caliper pulled by a cable"""
    king = KING_F if front else KING_R; x = AXLE if front else -AXLE; group("HubFL" if front else "HubRL")
    prism("plastic", rounded([(x-15, 34), (x+15, 34), (x+20, 52), (x+20, 76), (x+13, 97), (x-13, 97), (x-20, 76), (x-20, 52)], 5, 3), [disc(x, HUB, 11, 18)], -king-1, -king+12, XZ); tube("dark_steel", (x, king-13, HUB), (x, king+3, HUB), 15, 11, 24)
    cyl("steel", (x, king-14, HUB), (x, king+40, HUB), 5, 14); lathe("blue", [(5, 0), (17, 0), (17, 4), (12, 6), (12, 14), (5, 14)], T(x, king+3, HUB) @ R(-90, 'X'), 24); cyl("dark_steel", (x, king-26, HUB), (x, king-13, HUB), 9, 16)
    if not front: return
    g = [disc(x+r*math.cos(a), HUB+r*math.sin(a), 2.3, 8) for r, k, o in ((33, 14, 0), (26.5, 14, .22)) for a in (o+2*math.pi*i/k for i in range(k))]
    prism("steel", disc(x, HUB, 39, 44), [disc(x, HUB, 15, 20)] + g, -king-11.5, -king-8.5, XZ)
    a = math.pi*.86; m = T(x+34*math.cos(a), 0, HUB+34*math.sin(a)) @ R(-math.degrees(a)+90, 'Y')
    for y0, y1 in ((king+1, king+8), (king+12, king+19)): box("plastic", -17, 17, y0, y1, -11, 9, 3, m)
    box("plastic", -17, 17, king+1, king+19, 6.5, 11, 3, m); box("alloy_grey", -3, 3, king-6, king+1, -4, 22, 1.5, m); ball("brass", m @ Vector((0, king-3, 20)), 3.4, 10)        # the cam's lever, where the cable pulls
    prism("plastic", rounded([(x-14, king-10), (x-14, king+1), (x-ARM-6, king-3), (x-ARM-6, king-14)], 3, 2), [], 66, 72); ball("steel", (x-ARM, king-8, 76), 5, 12)
def diff(x, gear):
    """a gear diff in its housing: the belt's pulley on one side, and at the back the big gear that drives it"""
    group("chassis"); a = T(x, YB, HUB) @ Y
    prism("plastic", cog(RP, 42, 2.2), [disc(0, 0, 19, 24)] + [disc(29*math.cos(k*math.pi/3), 29*math.sin(k*math.pi/3), 5.5, 12) for k in range(6)], -5.5, 5.5, a)
    for z in (-6.6, 5.6): prism("plastic", disc(0, 0, RP+2.5, 44), [disc(0, 0, 31, 36)], z, z+1, a)
    if gear: prism("gear", cog(46, 48, 2.4), [disc(0, 0, 20, 24)] + [disc(33*math.cos(k*math.pi/4), 33*math.sin(k*math.pi/4), 6, 12) for k in range(8)], -4.5, 4.5, T(x, -12, HUB) @ Y)
    lathe("alloy_grey", [(0, -34), (13, -34), (13, -28), (25, -26), (25, 14), (20, 22), (13, 24), (13, 31), (0, 31)], T(x, 0, HUB) @ Y, 34)
    for i in range(4): k = i*math.pi/2; cyl("dark_steel", (x+19*math.cos(k), 14, HUB+19*math.sin(k)), (x+19*math.cos(k), 24, HUB+19*math.sin(k)), 2.6, 8)
    for s in (1, -1):
        cyl("dark_steel", (x, s*32, HUB), (x, s*46, HUB), 9, 16); cyl("steel", (x, s*42, HUB), (x, s*(KING_F-20), HUB), 4.4, 12); cyl("dark_steel", (x, s*(KING_F-28), HUB), (x, s*(KING_F-14), HUB), 7.6, 14)
        lathe("plastic", [(9, 0), (12, 3), (9, 6), (11.5, 9), (8, 12), (10, 15), (5, 19)], T(x, s*44, HUB) @ R(-90*s, 'X'), 16)       # a rubber boot
def belt():
    """round both pulleys, drawn together by a pair of rollers at each end so it can lie flat in its tunnel"""
    group("chassis"); w = 6.; up, dn = 72., 38.; path = []; r = RP+1.2
    path += [(AXLE+r*math.cos(t), HUB+r*math.sin(t)) for t in (math.radians(d) for d in range(118, -119, -12))]
    path += [(196, dn+1), (188, dn), (-188, dn), (-196, dn+1)] + [(-AXLE-r*math.cos(t), HUB-r*math.sin(t)) for t in (math.radians(d) for d in range(118, -119, -12))] + [(-196, up-1), (-188, up), (188, up), (196, up-1)]
    n = len(path); out = []; inn = []
    for i, p in enumerate(path):
        a, b = path[i-1], path[(i+1) % n]; d = Vector((b[0]-a[0], b[1]-a[1])).normalized(); q = Vector((-d[1], d[0])); out.append(tuple(Vector(p)+q*1.1)); inn.append(tuple(Vector(p)-q*1.1))
    v = [(x, YB+s*w, z) for s in (1, -1) for ring in (out, inn) for x, z in ring]; f = []
    for i in range(n): j = (i+1) % n; f += [(i, j, 2*n+j, 2*n+i), (n+j, n+i, 3*n+i, 3*n+j), (j, i, n+i, n+j), (2*n+i, 2*n+j, 3*n+j, 3*n+i)]
    GROUPS.setdefault(("chassis", "belt"), Part()).add([Vector(q) for q in v], [list(q) for q in f] + [list(q)[::-1] for q in f])
    for x in (192, -192):
        for z, o in ((up, 7.5), (dn, -7.5)): cyl("alloy_grey", (x, YB-8, z+o), (x, YB+8, z+o), 6, 16); cyl("steel", (x, YB-12, z+o), (x, YB+12, z+o), 2.4, 8)
        for y in (YB-11, YB+11): side("plastic", [(x-13, P1), (x-9, 88), (x+9, 88), (x+13, P1)], [disc(x, 55, 5, 12)], y, 4, 3)
    for z0, z1 in ((dn-5, dn+5), (up-5, up+5)):                       # the two channels, with a lid down the top one
        for y in (YB-9, YB+9): box("plastic", -150, 176, y-1.2, y+1.2, z0, z1, .8)
    box("plastic", -150, 176, YB-10.2, YB+10.2, up+4.4, up+6.6, 1)
    for x in (-140, -30, 70, 165):
        for y in (YB-12, YB+12): box("plastic", x-4, x+4, y-2, y+2, P1, up+6, 1)
def gears():
    """engine to back axle: a pair of gears to a shaft, whose steel pinion turns the gear on the diff"""
    group("chassis"); lx, lz = -192., 54. ; lx, lz = -194., 68.
    for y, m in ((22, "plastic"),): side(m, [(-128, P1), (-128, 46), (-150, 92), (-206, 92), (-212, 60), (-212, P1)], [disc(lx, lz, 9, 18), rounded([(-140, 22), (-196, 22), (-190, 46), (-146, 46)], 5, 2)], y, 7, 6)
    side("plastic", [(-176, P1), (-180, 88), (-210, 88), (-214, P1)], [disc(lx, lz, 9, 18)], -46, 6, 5)
    cyl("steel", (lx, -64, lz), (lx, 32, lz), 5, 14)
    g = [disc(23*math.cos(a), 23*math.sin(a), 5.6, 12) for a in (i*math.pi/3 for i in range(6))]; prism("plastic", cog(33.5, 40, 2.), g + [disc(0, 0, 6, 12)], -6, 6, T(lx, 8, lz) @ Y); prism("gear", cog(15.4, 15, 3.), [], -6, 6, T(lx, -12, lz) @ Y)
    h = [disc(r*math.cos(a), r*math.sin(a), 2.2, 8) for r, k, o in ((27, 12, 0), (21, 12, .26)) for a in (o+2*math.pi*i/k for i in range(k))]
    prism("steel", disc(0, 0, 32, 40), [disc(0, 0, 8, 16)] + h, -1.5, 1.5, T(lx, -57, lz) @ Y); lathe("blue", [(5, -5), (11, -5), (11, 5), (5, 5)], T(lx, -57, lz) @ Y, 20)                # the brake, outside the frame
    for y in (-63, -51): box("plastic", lx+14, lx+34, y-3, y+3, lz-14, lz+14, 2)
    cyl("steel", (lx+30, -72, lz+8), (lx+30, -44, lz+8), 2.6, 10); box("alloy_grey", lx+27, lx+33, -74, -70, lz+6, lz+30, 1.5)
def radio():
    """the steering servo, and one for the throttle and brakes: rods back to the gear shaft's disc, cables to the front ones"""
    group("chassis"); servo(150, -62, False); top = Vector((168, -62, 78)); rod((168, -80, 80), (-164, -80, 94), 10, 10); ball("brass", (168, -80, 80), 4, 10); box("alloy_grey", 164, 172, -84, -58, 76, 80, 1.5)
    box("silver", 176, 184, -84, -40, P1, 66, 2)
    for s in (1, -1): wire("wire", [(184, -62+s*6, 62), (206, -58+s*8, 74) if s < 0 else (204, -46, 100), (214, s*54, 104), (AXLE-46, s*(KING_F-22), 100), (AXLE-38, s*(KING_F-6), 92)], 2.1, 7)
    wire("steel", [(150, -50, 80), (90, -48, 92), (10, -8, 104), (-34, 44, 112)], 1.1, 6)
bodies = REST.split("\n", 1)[1]; first, last = bodies.split("for g, h in ((", 1)
LAY_F, LAY_R = -30., 30.
plates(); bumpers(); bulkheads(AXLE, 48, 116, LAY_F); bulkheads(-AXLE, 48, 122, LAY_R)
both(corner, AXLE, KING_F, 116, LAY_F, "spring_r", False); both(corner, -AXLE, KING_R, 122, LAY_R, "spring", True)
bar(AXLE, -1, 3); bar(-AXLE, 1, 2.2); steering(); radio(); engine(); diff(AXLE, False); diff(-AXLE, True); belt(); gears(); tank_radio(); hub(True); hub(False)
exec("for g, h in ((" + last)

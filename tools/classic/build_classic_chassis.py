# Builds the 1:10 Formula Classic's chassis: our own design of the usual old kind. A long,
# narrow carbon plate, moulded arms with kingpins at the front, and at the back a moulded box with
# the motor and a solid axle, joined on by a springy T-shaped plate. One shock takes the bumps, and
# discs that rub together slow its roll.
#   blender -b --factory-startup -P tools/classic/build_classic_chassis.py -- <out.glb>
# The shapes (prism, lathe, rod, ...) are the MTC chassis builder's.
# Millimetres: x forward (0 = middle of the wheelbase), y left, z up from the ground.
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__)); TARGET = os.path.abspath(sys.argv[sys.argv.index("--")+1]); sys.argv = sys.argv[:sys.argv.index("--")] + ["--", ".", "level=car"]
__file__ = os.path.join(HERE, "..", "mtc", "build_mtc_chassis.py")
exec(open(__file__).read().split("\ndef chassis():")[0])
import bmesh
AXLE, HUB_F, HUB_R, KING_F, KING_R, SHIFT_CAR, ARM = 128.5, 29.5, 31., 66., 62., 17.99, 28.7
mat("red", (.62, .02, .015), .35, .2); mat("purple", (.012, .13, .5), .32, .85); mat("wire", (.02, .02, .022), .5); mat("gear", (.035, .035, .038), .5)
mat("alloy_grey", (.45, .46, .48), .3, .9); mat("brass", (.75, .47, .14), .3, .9); mat("copper", (.6, .22, .08), .4, .8); mat("mark", (.85, .85, .85), .5); mat("cell", (.42, .07, .03), .45)
mat("spring", (.55, .62, .02), .35, .2); mat("disc", (.82, .82, .8), .5); mat("mount", (.27, .12, .42), .35, .8); mat("servo_band", (.72, .2, .015), .35, .6); mat("case_can", (.6, .61, .63), .25, .95)
GLOSSY = ("steel", "alloy", "can", "case_can", "dark_steel", "purple", "alloy_grey", "brass", "copper", "mount", "servo_band")

def top_screw(x, y, z, r=2.5): cyl("steel", (x, y, z), (x, y, z+1.5), r, 12); cyl("dark_steel", (x, y, z+1.5), (x, y, z+1.52), r*.5, 6)
def post(x, y, z0, z1, m="alloy"): cyl("dark_steel" if m == "alloy" else m, (x, y, z0), (x, y, z1), 2.9, 12)

seg = lambda n: max(6, n if n < 14 else round(n*.8))      # rounder than the other cars', as there's less of it
def ball(m, c, r, n=10): lathe(m, [(r*math.sin(math.pi*i/6), -r*math.cos(math.pi*i/6)) for i in range(7)], T(*c), n)
def curve(pts, k=3):
    """more points along a wire, so it bends smoothly"""
    P = [Vector(p) for p in pts]; P = [P[0]] + P + [P[-1]]; o = []
    for a, b, c, d in zip(P, P[1:], P[2:], P[3:]): o += [.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3) for t in (i/k for i in range(k))]
    return o + [P[-1]]
def wire(m, pts, r, n): sweep(m, curve(pts), r, n)
def cog(r, teeth): return [((r if k % 4 < 2 else r-1.1)*math.cos(math.pi*k/2/teeth), (r if k % 4 < 2 else r-1.1)*math.sin(math.pi*k/2/teeth)) for k in range(4*teeth)]
def coil(m, x, y, z0, z1, r=4.2, n=4, w=.8):
    k = n*9; sweep(m, [(x+r*math.cos(2*math.pi*i/9), y+r*math.sin(2*math.pi*i/9), z0+w+(z1-z0-2*w)*i/k) for i in range(k+1)], w, 5)
# How it works (see the README): the T-plate bends up and down for the shock and twists for roll, about PIVOT.
PIVOT = (-60., 0., 7.); MX, MZ = -101., 33.; P0, P1 = 7.4, 9.8      # (the main plate's bottom and top)
FACE = -29.                                                       # the motor's face, on the right
def plates():
    group("chassis")
    half = [(166, 8), (160, 12), (112, 13), (96, 16), (62, 19.5), (30, 25), (-62, 25), (-66, 21), (-66, 14), (-30, 13), (-26, 9)]
    prism("carbon", rounded(mirrored(half), 3, 3), [slot(40, 58, 0, 4), slot(-10, 12, 0, 6)], P0, P1)
    # the T-plate, under it
    prism("carbon", rounded(mirrored([(-18, 13), (-28, 13), (-34, 6.5), (-74, 6.5), (-80, 27), (-94, 27), (-94, 8)]), 3, 3), [], P0-2.1, P0-.1)
    for y in (0, 9, -9): cyl("dark_steel", (-23, y, P1), (-23, y, P1+1.6), 2.6, 12)
    # brackets out to the body posts, and a second pair behind the battery
    for s in (1, -1):
        prism("plastic", rounded([(-3, s*17), (-3, s*46), (-6.6, s*50), (-10.4, s*46), (-10.4, s*17)][::s], 2, 2), [disc(-6.7, s*37, 2, 10), disc(-6.7, s*30, 2, 10)], P1, P1+4.4)
        cyl("plastic", (-6.6, s*46.2, P1-1), (-6.6, s*46.2, 27), 4.2, 14); cyl("plastic", (-6.6, s*46.2, 27), (-6.6, s*46.2, 42), 2.4, 12)
        for z in (14, 18, 22): cyl("dark_steel", (-6.6, s*50.2, z), (-6.6, s*50.5, z), 1.1, 8)
        cyl("plastic", (-4, s*23, P1), (-4, s*23, 37), 3.4, 14); top_screw(-4, s*23, 39.6, 2.6)
        cyl("plastic", (-61, s*22, P1), (-61, s*22, 31.6), 3.2, 14)
        prism("carbon", rounded([(-55, s*14), (-55, s*40), (-57, s*47), (-65, s*47), (-67, s*40), (-68, s*14)][::s], 3, 3), [slot(-62, -60, s*42.5, 1.6)], 31.6, 33.6); top_screw(-61, s*22, 33.6, 2.6); cyl("plastic", (-61, s*42.5, P1+6), (-61, s*42.5, 31.6), 3.4, 12)
    prism("plastic", rounded([(-57, -47), (-57, 47), (-65, 47), (-65, -47)], 2, 2), [], P1, P1+6) if 0 else None
    # the bridge that carries the front of the shock
    prism("alloy_grey", rounded(mirrored([(19, 5), (18, 12), (5, 20), (1, 27), (-8, 27.6), (-9, 19), (0, 15), (9, 8), (9, 4)]), 3, 3), [disc(-4, s*23, 1.8, 8) for s in (1, -1)] + [disc(4, s*17.4, 2.4, 12) for s in (1, -1)] + [disc(11.4, s*11.6, 2.4, 12) for s in (1, -1)], 37, 39.6)
    cyl("steel", (13.6, 0, 39.6), (13.6, 0, 47), 1.6, 10); cyl("plastic", (13.6, 0, 39.6), (13.6, 0, 42.6), 4, 14)
    # the post for the rubbing discs
    cyl("steel", (-62, 0, P1), (-62, 0, 56.4), 1.6, 10); cyl("alloy_grey", (-62, 0, P1), (-62, 0, 34), 3.6, 14)
def nose():
    group("chassis")
    prism("plastic", rounded(mirrored([(196, 8), (184, 7), (174, 5.4), (158, 10), (150, 12)]), 2, 2), [rounded(mirrored([(172, 2.6), (160, 4.6)]), 1, 2)], P1, 17.6)
    cyl("plastic", (181, 0, 12), (181, 0, 24), 4.4, 14); cyl("plastic", (181, 0, 24), (181, 0, 44), 2.4, 12)
    for y in (4.6, -4.6): top_screw(190, y, 17.6, 1.8)
def front():
    group("front")
    prism("plastic", rounded(mirrored([(158, 11), (106, 11)]), 3, 3), [], P1, 13.4); box("plastic", 109, 157, -8.4, 8.4, 13.4, 40, 1.5)
    prism("plastic", rounded(mirrored([(154, 9.6), (110, 9.6)]), 4, 3), [], 40, 43.6)
    for x in (118, 146): cyl("steel", (x, 0, 43.6), (x, 0, 46), 4.4, 6); cyl("dark_steel", (x, 0, 46), (x, 0, 46.1), 2, 6)
    for s in (1, -1):
        prism("plastic", rounded([(154, s*10), (138, s*58), (135, s*71.4), (122, s*71.4), (117, s*56), (108, s*10)][::s], 2, 2), [rounded([(145, s*18), (133, s*52), (124, s*52), (117, s*18)][::s], 3, 3)], 13.6, 17.4)
        prism("plastic", rounded([(145, s*18), (133, s*52), (124, s*52), (117, s*18)][::s], 3, 3), [], 13.8, 15)
def front_arm():
    """left: a moulded V on top, fixed (no camber or caster to set); the kingpin's spring sits on the lower arm"""
    group("front"); y = KING_F; k = Vector((AXLE, y, 41))
    for x0 in (149, 115): sweep("plastic", [(x0, 7, 42), (x0+(AXLE-x0)*.5, 34, 41.4), (AXLE+(x0-AXLE)*.12, 62, 41)], 2.5, 7)
    prism("plastic", rounded([(135.5, 57), (135.5, 71), (121.5, 71), (121.5, 57)], 3, 3), [], 39, 43.4); cyl("dark_steel", (AXLE, 68, 43.4), (AXLE, 68, 43.5), 1.6, 8)
    cyl("steel", (AXLE, y, 12.4), (AXLE, y, 44.6), 1.6, 12); cyl("dark_steel", (AXLE, y, 12.4), (AXLE, y, 13.6), 3, 12); coil("alloy_grey", AXLE, y, 17.4, 23.6, 3.4, 3, .6)
def front_hub():
    group("HubFL"); y = KING_F
    box("plastic", 122.5, 134.5, y-5, y+6, 23.8, 36, 2); cyl("steel", (AXLE, y+6, HUB_F), (AXLE, y+18, HUB_F), 2.4, 12); cyl("plastic", (AXLE, y+6, HUB_F), (AXLE, y+10, HUB_F), 4.4, 14)
    prism("plastic", [(125, y-4), (125, y+2), (AXLE-ARM-3, y-1), (AXLE-ARM-3, y-7)], [], 24, 27.4); ball("steel", (AXLE-ARM, y-4, 30), 2.4, 10)
def steering():
    """the servo stands up, its round spring-loaded horn facing forward"""
    group("servo"); x0, x1 = 78, 96; box("plastic", 72, 76, -14, 14, P1, 24, 1); box("plastic", 74, 98, 11.4, 14, P1, 20, 1); box("plastic", 74, 98, -14, -11.4, P1, 20, 1)
    box("case", x0-3, x0+4, -10.2, 10.2, 11, 51, 1); box("servo_band", x0+4, x0+13, -10.4, 10.4, 11, 51, 1); box("case", x0+13, x1+3, -10.2, 10.2, 11, 51, 1); cyl("case", (x1+3, 0, 33), (x1+5.4, 0, 33), 5.6, 16)
    group("SteerLink"); M = T(0, 0, 33) @ R(90, 'Y')
    lathe("case", [(0, 101.6), (7.4, 101.6), (9.2, 102.4), (9.2, 104.2), (7, 104.4), (7, 106), (9.2, 106.2), (9.2, 108), (4, 108.6), (0, 108.6)], M, 28); lathe("steel", [(7.2, 104.3), (8, 105.1), (7.2, 105.9)], M, 28); cyl("steel", (108.6, 0, 33), (110, 0, 33), 2.4, 10)
    for s in (1, -1):
        p, q = Vector((AXLE-ARM, s*5.4, 27)), Vector((AXLE-ARM, s*(KING_F-4), 30.4)); ball("steel", p, 2.4, 10); rod(p, q, 13, 13); cyl("alloy_grey", p.lerp(q, .44), p.lerp(q, .56), 2.3, 6)
BX0, BX1, BY, BZ = -54.5, -11.5, 47, 28.6      # a short pack, across the car
def plusminus(x, y, z, plus, m="mark"):
    box(m, x-2.6, x+2.6, y-.55, y+.55, z, z+.12)
    if plus: box(m, x-.55, x+.55, y-2.6, y+2.6, z, z+.12)
def battery():
    group("battery"); e = -33.      # both sockets are in the step at one short end (the right)
    box("battery", BX0, BX1, e, BY, P1, BZ, 1.6); box("case", BX0, BX1, -BY, e, P1, BZ-1.8, 1.6); box("cell", BX0+1.4, BX1-1.4, -14, BY-1.4, BZ, BZ+.08); box("label", BX0+1.4, BX1-1.4, -20, -15.4, BZ, BZ+.08)
    for i, x in enumerate((BX0+8, BX1-8)):
        plusminus(x, -27, BZ, i == 0); tube("brass", (x, -40, BZ-5), (x, -40, BZ-1.4), 3.6, 2.3, 18); m = ("red", "wire")[i]; cyl("brass", (x, -40, BZ-4), (x, -40, BZ+1), 2, 12); box(m, x-3.4, x+3.4, -44, -36, BZ+.2, BZ+5.8, 1.2)
    group("strap"); box("strap", BX0-.7, BX1+.7, 29, 38, BZ+.1, BZ+.7); box("strap", BX1, BX1+.7, 29, 38, P1, BZ+.1); box("strap", BX0-.7, BX0, 29, 38, P1, BZ+.1)
    group("wires"); r = 1.7
    wire("red", [(BX0+11, -40, BZ+3), (BX0+16, -39.6, BZ+3.6), (-30, -36, BZ+3), (-14, -29, BZ+2), (2, -19, 27), (12, -12, 22), (18, -9, 19)], r, 7); wire("wire", [(BX1-4.8, -40, BZ+3), (BX1+1, -38, BZ+3), (-2, -30, 26), (8, -20, 20), (18, -13, 17)], r, 7)
def electrics():
    group("esc"); x0, x1 = 17, 41; box("case", x0, x1, -14, 14, P1, 22, 1.5); box("alloy_grey", x0+1.5, x1-1.5, -11, 11, 22, 24, .6)
    for i in range(7): box("alloy_grey", x0+1.5, x1-1.5, -10.6+i*3.3, -9.2+i*3.3, 24, 30)
    group("receiver"); box("case", 49, 69, -15, 6, P1, 22, 1.2); box("label", 51, 67, -13, 4, 22, 22.1); box("strap", 43, 48, -17, 7, P1, 21, 1.5); cyl("plastic", (62, 14, P1), (62, 14, 12), 2.6, 10); cyl("plastic", (62, 14, 12), (62, 14, 40), 1, 8)      # (and the lap timing chip)
    box("case", 10, 20, -23, -16, P1, 16, 1); box("brass", 13, 17, -20.6, -18.4, 16, 17)      # the switch
    group("wires")
    for i, m in enumerate(("red", "wire", "red")): wire(m, [(76, 2-i*2.4, 40), (71, 3-i*3, 43), (66, 5-i*4, 36), (63, 1-i*3, 28), (61, -1-i*3, 22)], 1., 6)
    wire("wire", [(41, 4, 16), (46, 8.6, 20), (53, 8.4, 17), (57, 6, 15)], 1.2, 6)
def pod():
    group("Pod"); x = -AXLE
    # the moulded box: a floor, two sides, a front and a back
    prism("plastic", rounded(mirrored([(-72, 20), (-74, 33), (-140, 33), (-142, 30)]), 2, 2), [], P0, 11)
    for y in (0, 14, -14): cyl("dark_steel", (-87, y, P0-3.3), (-87, y, P0-2.1), 3, 10)
    box("plastic", -76, -72.6, -30, 30, 11, 29, 1); box("plastic", -142, -138.6, -30, 30, 11, 36, 1)
    for z in (15, 19.5, 24): box("case", -72.6, -72, -24, 24, z, z+2)
    m = T(0, 34, 0) @ XZ
    o = [(-142, P0), (-73, P0), (-73, 30), (-80, 34), (-88, 34), (-90, 26), (-112, 26), (-116, 44), (-140, 44), (-142, 38)]
    prism("plastic", o, [disc(x, HUB_R, 7, 20)] + [slot(-110, -82, z, .9) for z in (13, 17, 21)], -2.4, 2.4, m)      # low by the motor, for its leads
    m = T(0, -32, 0) @ XZ
    o = [(-142, P0), (-73, P0), (-73, 31), (-78, 45), (-88, 53.4), (-106, 53.4), (-118, 45), (-140, 44), (-142, 38)]
    prism("mount", o, [disc(x, HUB_R, 7, 20), disc(MX, MZ, 8.4, 18)] + [disc(MX+12.5*math.cos(a), MZ+12.5*math.sin(a), 1.9, 8) for a in (.5, .5+math.pi)] + [slot(-90, -80, z, .9) for z in (12, 16, 20)], -2, 2, m)
    for s, r1 in ((1, 34), (-1, 32)): tube("purple", (x, s*(r1-2.9), HUB_R), (x, s*(r1+2.9), HUB_R), 7.4, 5.2, 20); tube("steel", (x, s*(r1-3), HUB_R), (x, s*(r1+3), HUB_R), 5.2, 3.1, 18)
    # the upper plate: the rubbing discs' and the back of the shock
    for y in (13, -13): cyl("plastic", (-79, y, 11), (-79, y, 38), 3.2, 12); top_screw(-79, y, 40.4, 2.4)
    prism("carbon", rounded(mirrored([(-37, 4), (-42, 5.6), (-52, 13), (-58, 17), (-85, 17), (-85.4, 8)]), 4, 3), [disc(-62, 0, 4.6, 16)], 38, 40.4)
    cyl("steel", (-42, 0, 40.4), (-42, 0, 47), 1.6, 10); cyl("plastic", (-42, 0, 40.4), (-42, 0, 42.6), 3.4, 12)
    cyl("disc", (-62, 0, 40.4), (-62, 0, 42), 13, 36); cyl("disc", (-62, 0, 36.4), (-62, 0, 38), 13, 36)
    group("chassis"); cyl("alloy_grey", (-62, 0, 42), (-62, 0, 43.2), 5, 16); coil("dark_steel", -62, 0, 43.2, 50, 3.2, 4, .5); cyl("alloy_grey", (-62, 0, 50), (-62, 0, 53.4), 3.4, 6)
    shock(); motor(); drive(); stay()
def shock():
    a, b = Vector((-42, 0, 46.4)), Vector((13.6, 0, 46.4)); q = lambda t: a.lerp(b, t)
    group("Pod"); ball("dark_steel", a, 3, 10); cyl("plastic", q(.03), q(.13), 3.6, 12); cyl("purple", q(.12), q(.3), 7, 24); cyl("purple", q(.3), q(.62), 5.8, 24); cyl("purple", q(.32), q(.37), 8, 24); cyl("case", q(.62), q(.65), 5, 16)
    group("chassis"); cyl("steel", q(.6), q(.95), 1.5, 10); ball("dark_steel", b, 3, 10); cyl("plastic", q(.86), q(.97), 3.6, 12); cyl("case", q(.84), q(.87), 7.6, 20)
    k = 6*11; sweep("spring", [q(.375+.46*i/k) + Vector((0, 6.9*math.cos(2*math.pi*i/11), 6.9*math.sin(2*math.pi*i/11))) for i in range(k+1)], .95, 6)
def motor():
    """a plain silver can with a clip-on heat sink: the shaft at the right, the two brushes and their leads at the other end"""
    group("Pod"); M = T(MX, FACE-1, MZ) @ R(-90, 'X')      # z runs along it from the shaft end, x forward, -y up
    lathe("case_can", [(0, -.4), (6.4, -.4), (6.4, .4), (15, .4), (17.8, 2.2), (17.8, 49.4), (16.6, 50.6)], M, 36)
    lathe("case", [(16.6, 50.6), (16.2, 52.4), (9, 53.6), (5, 53.6), (5, 57), (0, 57)], M, 28)
    for a in (-35, 145):
        with at(M @ R(a, 'Z')): box("case", 12, 17.95, -5.5, 5.5, 40, 46.6)      # the openings by the brushes
    for i in range(17):
        a = -205+i*230/16
        with at(M @ R(a, 'Z')): box("purple", 17.6, 22.8, -.7, .7, 8, 35)
    for i in range(24):
        a = -210+i*240/23
        with at(M @ R(a, 'Z')): box("purple", 17.5, 19.2, -2, 2, 8, 35)
    for i, (dx, m) in enumerate(((9, "red"), (-9, "wire"))):
        box("brass", MX+dx-2, MX+dx+2, 22, 25.6, MZ+3, MZ+9, .4); group("wires")
        wire(m, [(MX+dx, 25, MZ+7), (MX+dx+4, 28.4, MZ+13), (MX+dx+14, 27.6-i*3, 47.6), (-72, 22.4-i*3.4, 47), (-50, 16.4-i*3.4, 48), (-24, 13.6-i*3.6, 45), (-4, 12.6-i*3.6, 35), (8, 9-i*4, 26), (17, 8-i*5, 18.4)], 1.8, 7); group("Pod")
def drive():
    group("Pod"); x = -AXLE
    cyl("steel", (MX, FACE, MZ), (MX, -49, MZ), 1.6, 8); g = cog(7.4, 20); prism("brass", g, [], -3, 3, T(MX, -44.4, MZ) @ R(90, 'X')); cyl("brass", (MX, -41.6, MZ), (MX, -37, MZ), 4.6, 14)
    R2 = math.hypot(MX-x, MZ-HUB_R)-7.4+.9; g = cog(R2, 60); prism("gear", g, [disc(0, 0, 8.6, 20)] + [disc(13*math.cos(a), 13*math.sin(a), 1.7, 8) for a in (i*math.pi/5 for i in range(10))], -1.8, 1.8, T(x, -44.4, HUB_R) @ R(90, 'X'))
    cyl("steel", (x, -80, HUB_R), (x, 80, HUB_R), 3.1, 16); cyl("plastic", (x, 38, HUB_R), (x, 56, HUB_R), 5.4, 16)
    lathe("purple", [(3.1, 36), (8, 36), (8, 40.4), (12.6, 40.4), (12.6, 42.4)], T(x, 0, HUB_R) @ R(90, 'X'), 24); lathe("purple", [(12.6, 46.4), (12.6, 48.4), (9, 49), (6.6, 51), (6.6, 57), (3.1, 57)], T(x, 0, HUB_R) @ R(90, 'X'), 24)
def stay():
    group("Pod"); box("plastic", -146, -142, -17, 17, 24, 40, 1)
    for s in (1, -1): cyl("dark_steel", (-147.4, s*12, 31), (-146, s*12, 31), 3, 10); prism("plastic", rounded([(-143, 24), (-146, 24), (-168, 46), (-168, 57), (-160, 57), (-158, 47), (-143, 37)], 2, 2), [], -1.3, 1.3, T(0, s*9, 0) @ XZ)
    box("plastic", -168, -160, -9, 9, 53, 56)
def rear_hub():
    group("HubRL"); lathe("purple", [(3.1, 56.4), (8.4, 56.4), (8.4, 60), (3.1, 60)], T(-AXLE, 0, HUB_R) @ R(-90, 'X'), 20)
plates(); nose(); front(); both(front_arm); steering(); battery(); electrics(); pod()
front_hub(); rear_hub()
for g, h in (("HubFL", "HubFR"), ("HubRL", "HubRR")):
    for (n, m), p in list(GROUPS.items()):
        if n == g: q = GROUPS.setdefault((h, m), Part()); q.add([(v.x, -v.y, v.z) for v in p.v], [list(reversed(f)) for f in p.f])

# ---------------------------------------------------------------- one mesh a node, colours on the corners
LIFT = {"carbon": (.03, .03, .032), "plastic": (.02, .02, .022), "case": (.026, .026, .029)}
mat("tc_paint", (1, 1, 1), .5); mat("tc_metal", (1, 1, 1), .35, .85); nodes = {}; total = 0
for (g, m), p in GROUPS.items(): nodes.setdefault(g if g.startswith("Hub") or g in ("SteerLink", "Pod") else "Chassis", []).append((m, p))
for g, ps in nodes.items():
    v, fs, cols, mi = [], [], [], []
    for m, p in ps:
        o = len(v); v += [((q.x+SHIFT_CAR)*.001, q.y*.001, q.z*.001) for q in p.v]; fs += [[o+i for i in f] for f in p.f]
        cols += [LIFT.get(m, tuple(MATS[m].diffuse_color)[:3])]*len(p.f); mi += [int(m in GLOSSY)]*len(p.f)
    me = bpy.data.meshes.new(g); me.from_pydata(v, [], fs)
    for k in ("tc_paint", "tc_metal"): me.materials.append(MATS[k])
    me.polygons.foreach_set("material_index", mi); ca = me.color_attributes.new("Color", 'FLOAT_COLOR', 'CORNER')
    for pl, col in zip(me.polygons, cols):
        for k in pl.loop_indices: ca.data[k].color = (*col, 1)
    b = bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-6); bmesh.ops.dissolve_degenerate(b, edges=b.edges, dist=1e-6); b.to_mesh(me); b.free()
    me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(50)); o = bpy.data.objects.new(g, me); scene.collection.objects.link(o)
    if g == "Pod": c = Vector((PIVOT[0]+SHIFT_CAR, PIVOT[1], PIVOT[2]))*.001; me.transform(Matrix.Translation(-c)); o.location = c      # it turns where the T-plate bends
    me.calc_loop_triangles(); total += len(me.loop_triangles); print("NODE", g, len(me.loop_triangles))
print("TRIANGLES", total)
bpy.ops.export_scene.gltf(filepath=TARGET, export_format='GLB', export_apply=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False)

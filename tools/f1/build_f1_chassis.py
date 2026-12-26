# Builds the 1:10 F1 car's chassis: our own design of the usual kind (a narrow
# carbon plate, front wheels that slide on their kingpins, and a pod at the back with
# the motor and a solid axle, sprung by one centre spring and two side springs).
#   blender -b --factory-startup -P tools/f1/build_f1_chassis.py -- <out.glb>
# The shapes (prism, lathe, rod, ...) are the MTC chassis builder's.
# Millimetres: x forward (0 = middle of the wheelbase), y left, z up from the ground.
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__)); TARGET = os.path.abspath(sys.argv[sys.argv.index("--")+1]); sys.argv = sys.argv[:sys.argv.index("--")] + ["--", ".", "level=car"]
__file__ = os.path.join(HERE, "..", "mtc", "build_mtc_chassis.py")
exec(open(__file__).read().split("\ndef chassis():")[0])
import bmesh
AXLE, HUB_F, HUB_R, KING_F, KING_R, SHIFT_CAR, ARM = 130., 30.5, 32.3, 66., 62., 18.2, 28.7
mat("red", (.62, .02, .015), .35, .2); mat("purple", (.16, .05, .3), .32, .85); mat("wire", (.02, .02, .022), .5); mat("gear", (.035, .035, .038), .5)
mat("alloy_grey", (.16, .165, .175), .35, .85); mat("brass", (.75, .47, .14), .3, .9); mat("copper", (.6, .22, .08), .4, .8); mat("mark", (.85, .85, .85), .5); mat("cell", (.05, .2, .42), .45)
mat("spring", (.62, .02, .015), .35, .2); mat("spring_side", (.8, .62, .08), .35, .2)
GLOSSY = ("steel", "alloy", "can", "dark_steel", "purple", "alloy_grey", "brass", "copper")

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
def damper(a, b, r, rod_group, body_group):
    """a friction tube, full of thick oil: the outer one on the pod (a), the inner on the plate (b)"""
    a, b = Vector(a), Vector(b)
    group(body_group); ball("steel", a, 2.8, 10); cyl("plastic", a.lerp(b, .05), a.lerp(b, .16), r*.8, 12); cyl("purple", a.lerp(b, .16), a.lerp(b, .22), r+.5, 16); cyl("dark_steel", a.lerp(b, .22), a.lerp(b, .64), r, 16)
    group(rod_group); cyl("alloy_grey", a.lerp(b, .6), a.lerp(b, .84), r-1, 14); cyl("plastic", a.lerp(b, .84), a.lerp(b, .95), r*.8, 12); ball("steel", b, 2.8, 10)

# How it works (see the README): a flat plate; front wheels that slide on their kingpins;
# a pod with the motor and a solid axle, on a ball at PIVOT and two side links.
PIVOT = (-82., 0., 11.); SPRING_X = -66.; MX, MZ = -109.5, 26.; FACE = -33.   # (the motor's face, on the right)
def plates():
    group("chassis")
    half = [(150, 8), (146, 13), (112, 13), (92, 16), (72, 15), (58, 22), (44, 42), (28, 56), (8, 62), (-46, 62), (-60, 56), (-74, 46), (-89, 42), (-89, 25), (-77, 21), (-75, 12)]
    holes = [slot(-6, 6, 0, 5), slot(24, 44, 0, 5)] + [slot(-38, -14, s*57, 1.7) for s in (1, -1)] + [slot(2, 20, s*54, 2.2) for s in (1, -1)] + [slot(-50, -12, s*20, 7) for s in (1, -1)]
    prism("carbon", rounded(mirrored(half), 5, 3), holes, 4.8, 7.3)
    prism("carbon", rounded(mirrored([(214, 7), (198, 11), (176, 7.5), (150, 9), (142, 12)]), 3, 2), [slot(180, 188, 0, 2.4)], 7.3, 9.6)      # out to the front wing
    for x, y in ((207, 0), (197, 0), (147, 5), (147, -5)): top_screw(x, y, 9.6)
    cyl("purple", (171, 0, 9.6), (171, 0, 40), 2.4, 14); cyl("plastic", (171, 0, 9.6), (171, 0, 17), 5, 14)
    # the arch over the battery: it carries the body posts and the front of the centre tube
    br = rounded(mirrored([(-9, 7), (-14, 20), (-15, 54.5), (-25.5, 54.5), (-26, 20), (-22, 7)]), 3, 2)
    prism("carbon", br, [slot(-20.2, -20.2+.1, s*26, 2.6) for s in (1, -1)], 33.5, 35.8)
    for s in (1, -1):
        cyl("purple", (-20.2, s*51.3, 7.3), (-20.2, s*51.3, 33.5), 3., 14); top_screw(-20.2, s*51.3, 35.8); cyl("purple", (-20.2, s*42.4, 35.8), (-20.2, s*42.4, 42), 2.4, 14); cyl("plastic", (-20.2, s*42.4, 35.8), (-20.2, s*42.4, 38), 4.4, 14)
        cyl("purple", (-62, s*46, 7.3), (-62, s*46, 33.4), 2.8, 14); cyl("steel", (-62, s*46, 33.4), (-62, s*46, 36), 1.5, 8)      # where the side tubes end
        # side springs' and centre spring's seats
        cyl("plastic", (PIVOT[0], s*33, 7.3), (PIVOT[0], s*33, 9), 5.4, 16)
    cyl("plastic", (SPRING_X, 0, 7.3), (SPRING_X, 0, 9), 5.8, 16); box("plastic", -13, -5, -4, 4, 35.8, 38.4, 1)
    # the pod's ball and its block
    box("purple", -76.5, -71.5, -11, 11, 7.3, 14.5); cyl("steel", (-76.5, 0, 11), PIVOT, 1.6, 8); ball("steel", PIVOT, 3.1, 12)
    for y in (8, -8): top_screw(-74, y, 14.5, 2)

def front():
    group("front")
    for i, (z0, z1) in enumerate(((7.3, 8.3), (8.3, 10.3), (10.3, 12.2))): prism(("alloy_grey", "plastic", "alloy_grey")[i], rounded(mirrored([(141, 12), (113, 12)]), 3, 2), [], z0, z1)      # ride height spacers
    low = [(144, 9), (139, 24), (136.5, 60), (134, 71.5), (126, 71.5), (123.5, 60), (118, 24), (108, 12)]
    prism("carbon", rounded(mirrored(low), 3, 2), [disc(130, 0, 5, 14)] + [rounded([(134, s*18), (131.5, s*54), (128, s*54), (123, s*24), (122, s*18)], 2, 2) for s in (1, -1)], 12.2, 14.7)      # one lower arm, right across
    for x in (117, 139):
        for s in (1, -1): cyl("purple", (x, s*7.5, 14.7), (x, s*7.5, 33), 2.9, 12); top_screw(x, s*7.5, 35.4)
    prism("carbon", rounded(mirrored([(144, 7), (139, 14), (128, 16), (109, 14), (107, 6)]), 3, 2), [slot(123, 133, 0, 3)], 33, 35.4)
def front_arm():
    """left: two threaded links hold the kingpin's top (camber and caster), its spring sits on the arm"""
    group("front"); y = KING_F; k = Vector((AXLE, y, 40))
    cyl("steel", (AXLE, y, 9.8), (AXLE, y, 41), 1.6, 12); cyl("dark_steel", (AXLE, y, 9.8), (AXLE, y, 10.8), 3, 12); cyl("dark_steel", (AXLE, y, 14.7), (AXLE, y, 16.2), 4, 14); coil("spring", AXLE, y, 16, 25, 3.5, 3, .65)
    ball("plastic", k, 4.2, 12); a, b = Vector((134, 14, 38.6)), Vector((110, 12, 38.6))
    for p in (a, b): cyl("steel", (p.x, p.y, 35.4), p, 1.5, 8)
    rod(a, k+Vector((0, -2, 0)), 11, 9); rod(b, k+Vector((-2, -2, 0)), 13, 11)
    for p in (a, b): d = (k-p); cyl("purple", p+d*.42, p+d*.62, 2.5, 6)
def front_hub():
    group("HubFL"); y = KING_F
    box("alloy_grey", 124.5, 135.5, y-5, y+5.5, 25, 36, 1.5); cyl("dark_steel", (130, y+5.5, HUB_F), (130, y+13, HUB_F), 4.2, 14); cyl("steel", (130, y+13, HUB_F), (130, y+17, HUB_F), 2.4, 10)
    prism("alloy_grey", [(126, y-4.5), (126, y+2.5), (AXLE-ARM-3, y+2), (AXLE-ARM-3, y-4)], [], 25, 27.6); ball("steel", (AXLE-ARM, y-1, 30), 2.4, 10)
def steering():
    group("servo"); x0, x1 = 58, 92
    box("case", x0, x1, -9.6, 9.6, 9, 24, 1); box("alloy_grey", x0, x1, -9.8, 9.8, 13, 19, 1); box("case", x0-5, x1+5, -9, 9, 20, 22.2, 1); cyl("case", (84, 0, 24), (84, 0, 27), 6.5, 18)
    for x in (x0-2.6, x1+2.6):
        for y in (6, -6): cyl("purple", (x, y, 7.3), (x, y, 20), 2.3, 10); top_screw(x, y, 22.2, 2)
    group("SteerLink"); box("plastic", 80, 104, -4.2, 4.2, 28, 30.4, 1); cyl("steel", (84, 0, 30.4), (84, 0, 31.8), 2.6, 10)
    for s in (1, -1):
        p, q = Vector((AXLE-ARM, s*3.6, 33)), Vector((AXLE-ARM, s*(KING_F-1), 30.4)); ball("steel", p, 2.3, 10); rod(p, q, 12, 12); cyl("purple", p.lerp(q, .42), p.lerp(q, .58), 2.4, 6)
BX0, BX1, BY, BZ = -54., -7.5, 47.5, 25.8      # a short pack, across the car
def plusminus(x, y, z, plus, m="mark"):
    box(m, x-2.6, x+2.6, y-.55, y+.55, z, z+.12)
    if plus: box(m, x-.55, x+.55, y-2.6, y+2.6, z, z+.12)
def battery():
    group("battery"); e = 34.      # both sockets are in the step at one short end (the left)
    box("battery", BX0, BX1, -BY, e, 7.3, BZ, 1.6); box("case", BX0, BX1, e, BY, 7.3, BZ-1.6, 1.6); box("case", BX0+14, BX1-14, e, BY-.4, BZ-1.6, BZ-.6, 1)
    prism("cell", [(BX0+1.2, -BY+1.2), (BX1-1.2, -BY+1.2), (BX1-1.2, 2), (BX0+1.2, -16)], [], BZ, BZ+.08); prism("label", [(BX0+1.2, -14.4), (BX1-1.2, 3.6), (BX1-1.2, 6), (BX0+1.2, -12)], [], BZ, BZ+.09)
    prism("cell", [(BX0, -BY+3), (BX0, 4), (BX0-.1, 4), (BX0-.1, -BY+3)], [], 9, BZ-1.5)
    for i, x in enumerate((BX0+8, BX1-8)):
        tube("brass", (x, 41, BZ-6), (x, 41, BZ-1.2), 3.6, 2.3, 18); cyl("brass", (x, 41, BZ-6), (x, 41, BZ-4), 2.4, 12); plusminus(x, 30.6, BZ, i == 0)
        m = ("red", "wire")[i]; cyl("brass", (x, 41, BZ-4), (x, 41, BZ+1), 2., 12); box(m, x-3.6, x+3.6, 37, 45, BZ+.4, BZ+6, 1.2)      # low, right-angled plugs
    group("strap")
    for y in (-30, 9): box("strap", BX0-.7, BX1+.7, y-4.5, y+4.5, BZ+.1, BZ+.7); box("strap", BX1, BX1+.7, y-4.5, y+4.5, 7.3, BZ+.1); box("strap", BX0-.7, BX0, y-4.5, y+4.5, 7.3, BZ+.1)
    for s in (1, -1): box("plastic", BX1+.2, BX1+5, s*36-6, s*36+6, 7.3, 13, 1)
    group("wires"); r = 1.7
    wire("red", [(BX0+8, 44, BZ+3), (BX0+9, 47.5, BZ+3.4), (BX0+15, 50.5, BZ+2.5), (-30, 50.6, 23), (-20, 57, 18), (-8, 54, 14), (4, 45, 13), (10, 38, 13)], r, 7)
    wire("wire", [(BX1-5, 41, BZ+3), (BX1+1, 41, BZ+2.6), (0, 38, 22), (6, 34, 16), (10, 33, 13)], r, 7)
def electrics():
    group("esc"); x0, x1, y0, y1 = 10, 42, 11, 39; box("case", x0, x1, y0, y1, 7.3, 17, 1.5); fx, fy = 26, 25
    prism("case", [(fx-12.5, fy-12.5), (fx+12.5, fy-12.5), (fx+12.5, fy+12.5), (fx-12.5, fy+12.5)], [disc(fx, fy, 11.2, 24)], 17, 25); cyl("case", (fx, fy, 17.3), (fx, fy, 24.4), 4.4, 16)
    for i in range(7):
        with at(T(fx, fy, 21) @ R(360*i/7, 'Z') @ R(32, 'X')): box("plastic", 4, 10.8, -2.6, 2.6, -.35, .35)
    for i, y in enumerate((15, 20, 25)): box("brass", 5.5, 10, y-1.6, y+1.6, 13.5, 14.6)
    group("receiver"); box("case", 12, 36, -36, -18, 7.3, 19, 1.2); box("label", 15, 33, -33.5, -20.5, 19, 19.1); box("strap", 0, 9, -38, -24, 7.3, 13, 1)      # (and the lap timing chip)
    cyl("plastic", (40, -30, 7.3), (40, -30, 11), 3, 12); cyl("plastic", (40, -30, 11), (40, -30, 19), 1.2, 8)
    group("wires")
    wire("wire", [(58, -5, 14), (50, -8, 15), (42, -16, 16), (36, -24, 15)], 1.2, 6); wire("wire", [(24, 11, 12), (22, 2, 11), (23, -10, 12), (24, -18, 14)], 1.2, 6)
def pod():
    group("Pod")
    lower = [(-83, 6), (-91, 8), (-94, 40), (-102, 50), (-112, 50), (-116, 41), (-146, 38), (-153, 30), (-153, 12), (-146, 8)]
    prism("carbon", rounded(mirrored(lower), 3, 2), [rounded([(-126, -14), (-98, -26), (-98, 26), (-126, 14)], 3, 2)], 4.8, 7.3)
    box("purple", -91, -84.6, -8, 8, 7.3, 14.5); cyl("purple", (-84.6, 0, 11), (-83.2, 0, 11), 4.2, 14)
    # the top of all three springs: the centre one is ahead of the ball, so it's squeezed as the car squats;
    # the side ones are level with the ball, so they only work as it leans
    prism("carbon", rounded(mirrored([(SPRING_X+7, 5), (-73, 9), (-76, 24), (-76, 39.5), (-89.5, 39.5), (-89.5, 27), (-87, 12)]), 3, 2), [], 23, 25.2)
    coil("spring", SPRING_X, 0, 9, 22, 4.6, 5, .95); cyl("steel", (SPRING_X, 0, 9), (SPRING_X, 0, 31), 1.5, 8); cyl("purple", (SPRING_X, 0, 25.2), (SPRING_X, 0, 28.6), 4.6, 12); cyl("purple", (SPRING_X, 0, 21.6), (SPRING_X, 0, 23), 5.6, 14)
    for s in (1, -1): coil("spring_side", PIVOT[0], s*33, 9, 20.6, 4, 5, .75); cyl("purple", (PIVOT[0], s*33, 20.4), (PIVOT[0], s*33, 23), 5, 14); cyl("steel", (PIVOT[0], s*33, 25.2), (PIVOT[0], s*33, 29), 1.5, 8); cyl("purple", (PIVOT[0], s*33, 25.2), (PIVOT[0], s*33, 27), 3.2, 6)
    # the two uprights
    for s in (1, -1):
        m = T(0, s*36, 0) @ XZ; x = -AXLE
        o = [(-149, 7.3), (-84.5, 7.3), (-84.5, 23), (-89, 23.2), (-84, 39.8), (-93, 40), (-96, 30)] if s > 0 else [(-149, 7.3), (-84.5, 7.3), (-84.5, 23), (-88, 23.2), (-84, 39.8), (-93, 40), (-100, 43), (-112, 42)]
        o += [(x+11.5*math.cos(math.radians(q)), HUB_R+11.5*math.sin(math.radians(q))) for q in range(30, 216, 18)]
        hs = [disc(x, HUB_R, 7, 20), rounded([(-141, 11.5), (-122, 11.5), (-126, 18.5), (-137, 18.5)], 2, 2)]
        if s > 0: hs += [rounded([(-117, 12), (-92, 12), (-96, 26), (-115, 27)], 3, 2)]      # open, so the motor's leads can come out
        else: hs += [disc(MX, MZ, 8.4, 18)] + [disc(MX+dx, MZ+dz, 1.9, 8) for dx, dz in ((12.5, 0),)]
        prism("alloy_grey", o, hs, -2, 2, m)
        tube("purple", (x, s*33.6, HUB_R), (x, s*38.4, HUB_R), 7.4, 5.2, 20); tube("steel", (x, s*33.4, HUB_R), (x, s*38.6, HUB_R), 5.2, 3.1, 18)      # the ride height ring and the bearing
        cyl("steel", (-108, s*47, 7.3), (-108, s*47, 9), 2.6, 10); ball("steel", (-108, s*47, 10.8), 2.6, 10); top_screw(-88.5, s*36, 42.2, 2)
    prism("carbon", rounded(mirrored([(-81.5, 10), (-83, 39), (-94, 39), (-94, 30), (-90, 24), (-90, 10)]), 2, 2), [], 40, 42.2)
    for y in (0, 14, -14): cyl("steel", (-86.5, y, 42.2), (-86.5, y, 45), 1.5, 8)
    damper((-86.5, 0, 45.), (-9, 0, 41), 4, "chassis", "Pod")
    for s in (1, -1): damper((-86.5, s*14, 44.8), (-62, s*46, 36.5), 3.3, "chassis", "Pod")
    group("chassis"); cyl("steel", (-9, 0, 38), (-9, 0, 41), 1.5, 8)
    for s in (1, -1): a, b = Vector((-40, s*55.5, 10.6)), Vector((-108, s*47, 10.8)); cyl("steel", (-40, s*55.5, 7.3), a, 1.6, 8); rod(a, b, 10, 10); cyl("plastic", a.lerp(b, .15), a.lerp(b, .85), 2.6, 8)      # the side links
    motor(); group("Pod"); x = -AXLE
    g = cog(14.8, 34)
    prism("gear", g, [disc(0, 0, 4, 14)] + [disc(9*math.cos(a), 9*math.sin(a), 2, 8) for a in (i*math.pi/3 for i in range(6))], -2, 2, T(x, -40.8, HUB_R) @ R(90, 'X'))
    cyl("steel", (x, -79, HUB_R), (x, 79, HUB_R), 3.1, 16)
    # the wing's stay
    for s in (1, -1): prism("carbon", rounded([(-140, 7.3), (-152, 7.3), (-170, 34), (-170, 45), (-157, 45), (-155, 36)], 3, 2), [], -1.1, 1.1, T(0, s*10, 0) @ XZ); cyl("steel", (-164, s*11, 41.5), (-164, s*12.6, 41.5), 2.2, 10); box("purple", -151, -141, s*14-2.8, s*14+2.8, 7.3, 14)
    cyl("purple", (-164, -9, 41.5), (-164, 9, 41.5), 2.4, 12); cyl("purple", (-150, -9, 20), (-150, 9, 20), 2.2, 12)
def motor():
    """its shaft comes out of the right-hand end; the leads and the sensor plug are on the endbell, at the other"""
    group("Pod"); M = T(MX, FACE-1, MZ) @ R(-90, 'X')      # z runs along it from the shaft end, x forward, -y up
    lathe("case", [(0, 0), (15.5, 0), (17.9, 2.2), (17.9, 9), (17.2, 9.6)], M, 32); lathe("can", [(17.2, 9.6), (17.2, 34)], M, 32); lathe("case", [(17.2, 34), (17.9, 34.6), (17.9, 38)], M, 32)
    for i in range(12):
        with at(M @ R(30*i, 'Z')): box("case", 16.8, 17.9, -1.3, 1.3, 9, 35)
    lathe("copper", [(14.6, 38), (15.6, 40), (14.6, 42.5)], M, 24)      # the windings, seen through the endbell
    for i in range(6):
        with at(M @ R(60*i+30, 'Z')): box("case", 14.4, 17.9, -4.4, 4.4, 37.8, 43)
    lathe("case", [(14, 42.6), (17.9, 42.6), (17.9, 50), (15.6, 52), (6.6, 52), (6.6, 53.4), (0, 53.4)], M, 32); lathe("steel", [(5, 53.45), (3, 53.5), (0, 53.5)], M, 14)
    for a in (40, 160, 280): q = math.radians(a); cyl("steel", M @ Vector((13*math.cos(q), 13*math.sin(q), 51.8)), M @ Vector((13*math.cos(q), 13*math.sin(q), 53)), 1.6, 8)
    for i, a in enumerate((8, 28, 47)):
        with at(M @ R(-a, 'Z')): box("brass", 17.6, 20.4, -2.4, 2.4, 42.8, 49)
        q = math.radians(a); c = lambda r, y: (MX+r*math.cos(q), y, MZ+r*math.sin(q)); y = FACE+45
        group("wires"); w = 13.5+i*4.1; wire("wire", [c(19.8, y), (-84.5, y+.6, 28.6+i*4.), (-77, y+3+i*1.5, 29+i*2.4), (-64, w, 30.4), (-50, w, 29.7), (-26, w, 29.7), (-8, w-1, 29), (0, w-2, 21), (5, 15+i*5, 14.6), (8, 15+i*5, 14.6)], 1.65, 7); group("Pod")
    # the sensor lead, from its socket low on the endbell
    box("plastic", MX+3, MX+13, 18.6, 21.6, 15, 20, .6); box("label", MX+4, MX+12, 21.6, 24.6, 15.6, 19.4)
    group("wires"); wire("wire", [(MX+8, 24.4, 17.5), (MX+11, 28, 18), (-93, 29, 20), (-88, 28.4, 29), (-72, 27, 30.5), (-56, 25.6, 29.3), (-26, 25.6, 29.3), (-10, 27, 28.6), (0, 29, 20), (8, 30, 15), (12, 30, 13)], 1.25, 6)
    # the pinion
    group("Pod"); cyl("steel", (MX, FACE, MZ), (MX, -44, MZ), 1.6, 8); g = cog(7.1, 16); prism("steel", g, [], -2.2, 2.2, T(MX, -40.8, MZ) @ R(90, 'X')); cyl("steel", (MX, -38.4, MZ), (MX, -42, MZ), 4, 12)
def rear_hub():
    group("HubRL"); lathe("purple", [(3.1, 43.5), (9.6, 43.5), (9.6, 48), (6.2, 51), (6.2, 58), (3.1, 58)], T(-AXLE, 0, HUB_R) @ R(-90, 'X'), 24); cyl("steel", (-AXLE-9.6, 46, HUB_R), (-AXLE-10.4, 46, HUB_R), 1.6, 8)
plates(); front(); both(front_arm); steering(); battery(); electrics(); pod()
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
    if g == "Pod": c = Vector((PIVOT[0]+SHIFT_CAR, PIVOT[1], PIVOT[2]))*.001; me.transform(Matrix.Translation(-c)); o.location = c      # it turns about its ball
    me.calc_loop_triangles(); total += len(me.loop_triangles); print("NODE", g, len(me.loop_triangles))
print("TRIANGLES", total)
bpy.ops.export_scene.gltf(filepath=TARGET, export_format='GLB', export_apply=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False)

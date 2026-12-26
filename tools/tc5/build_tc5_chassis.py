# Builds the 1:5 touring car's chassis: our own design of the usual large-scale kind. A cut-out
# alloy plate, double wishbones and big coil-over shocks at all four corners, a two-stroke petrol
# engine with a tuned pipe, two pairs of gears to a small limited slip diff, and hydraulic disc
# brakes on every wheel, fed by two master cylinders (front and rear, so their balance can be set).
#   blender -b --factory-startup -P tools/tc5/build_tc5_chassis.py -- <out.glb>
# The shapes (prism, lathe, rod, ...) are the MTC chassis builder's.
# Millimetres: x forward (0 = middle of the wheelbase), y left, z up from the ground.
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__)); TARGET = os.path.abspath(sys.argv[sys.argv.index("--")+1]); sys.argv = sys.argv[:sys.argv.index("--")] + ["--", ".", "level=car"]
__file__ = os.path.join(HERE, "..", "mtc", "build_mtc_chassis.py")
exec(open(__file__).read().split("\ndef chassis():")[0])
import bmesh
AXLE, HUB, KING_F, KING_R, SHIFT_CAR, ARM = 260., 63.5, 135., 132., 15.6, 45.
mat("silver", (.62, .63, .65), .32, .9); mat("alloy_grey", (.42, .43, .45), .32, .9); mat("blue", (.01, .13, .5), .3, .85); mat("wire", (.018, .018, .02), .5); mat("red", (.55, .02, .015), .4); mat("gear", (.3, .31, .33), .35, .9)
mat("brass", (.75, .47, .14), .3, .9); mat("tank", (.74, .74, .7), .45); mat("fuel", (.7, .28, .16), .4); mat("sponge", (.42, .05, .03), .95); mat("spring", (.75, .55, .02), .35, .2); mat("spring_r", (.62, .04, .03), .35, .2); mat("cast", (.3, .31, .32), .55, .7); mat("pipe", (.72, .72, .73), .2, .95); mat("servo_c", (.02, .02, .023), .4); mat("cells", (.05, .2, .45), .4)
GLOSSY = ("steel", "alloy", "can", "dark_steel", "silver", "alloy_grey", "blue", "brass", "gear", "cast", "pipe")
def top_screw(x, y, z, r=2.5): cyl("steel", (x, y, z), (x, y, z+1.5), r, 12); cyl("dark_steel", (x, y, z+1.5), (x, y, z+1.52), r*.5, 6)
def post(x, y, z0, z1, m="alloy"): cyl("dark_steel" if m == "alloy" else m, (x, y, z0), (x, y, z1), 2.9, 12)

seg = lambda n: max(6, n if n < 14 else round(n*.85))      # rounder than the other cars', as there's less of it
def ball(m, c, r, n=10): lathe(m, [(r*math.sin(math.pi*i/6), -r*math.cos(math.pi*i/6)) for i in range(7)], T(*c), n)
def curve(pts, k=3):
    """more points along a wire, so it bends smoothly"""
    P = [Vector(p) for p in pts]; P = [P[0]] + P + [P[-1]]; o = []
    for a, b, c, d in zip(P, P[1:], P[2:], P[3:]): o += [.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3) for t in (i/k for i in range(k))]
    return o + [P[-1]]
def wire(m, pts, r, n): sweep(m, curve(pts), r, n)

def cog(r, teeth, d=1.8): return [((r if k % 4 < 2 else r-d)*math.cos(math.pi*k/2/teeth), (r if k % 4 < 2 else r-d)*math.sin(math.pi*k/2/teeth)) for k in range(4*teeth)]
def bolt(p, d, r=3.): p, d = Vector(p), Vector(d).normalized(); cyl("dark_steel", p, p+d*2.6, r, 10)
P0, P1 = 8., 12.
SIDE = T(0, 0, 0) @ XZ                                             # (a, b) -> x, z; thickness along -y
def side(m, pts, holes, y, t, r=3): prism(m, rounded(pts, r, 2), holes, -t/2, t/2, T(0, y, 0) @ XZ)
def ACROSS(x): return T(x, 0, 0) @ YZ
def plates():
    group("chassis")
    half = [(352, 52), (318, 60), (212, 60), (188, 78), (150, 124), (-150, 124), (-196, 80), (-214, 62), (-326, 62), (-345, 50)]
    holes = [rounded(h, 6, 3) for h in ([(140, 30), (176, 30), (150, 100), (128, 104), (118, 60)], [(140, -30), (176, -30), (150, -100), (128, -104), (118, -60)], [(16, 60), (30, 108), (92, 108), (92, 60)], [(16, -60), (30, -108), (92, -108), (92, -60)],
        [(20, -36), (20, 36), (100, 22), (100, -22)], [(-130, -40), (-130, -106), (-20, -106), (-36, -40)], [(-150, 60), (-150, 100), (-188, 66), (-184, 50)], [(300, 30), (330, 24), (330, -24), (300, -30)], [(-300, 30), (-326, 24), (-326, -24), (-300, -30)])]
    prism("silver", rounded(mirrored(half), 10, 3), holes, P0, P1)
    for x, y in ((205, 44), (205, -44), (140, 114), (140, -114), (-140, 114), (-140, -114), (0, 114), (0, -114), (-206, 50), (-206, -50), (10, 40), (10, -40)): top_screw(x, y, P1, 3.4)
    for s in (1, -1):                                              # tubes and stays down each side
        sweep("wire", curve([(168, s*122, 24), (150, s*150, 24), (110, s*160, 24), (0, s*162, 24), (-110, s*160, 24), (-150, s*150, 24), (-176, s*120, 24)], 3), 5.5, 10)
        for x in (110, 0, -110): cyl("alloy_grey", (x, s*118, 16), (x, s*160, 24), 4, 10)
        cyl("alloy_grey", (190, s*40, 100), (40, s*96, P1), 3.2, 10)                       # braces from the front bulkhead down to the plate
        cyl("alloy_grey", (-205, s*42, 104), (-110, s*108 if s < 0 else 104, P1), 3.2, 10)
def bumpers():
    group("chassis")
    prism("foam", rounded([(436, 0), (428, 70), (404, 116), (376, 146), (358, 146), (366, 100), (376, 0), (366, -100), (358, -146), (376, -146), (404, -116), (428, -70)], 8, 3), [], 28, 62); prism("wire", rounded([(420, 0), (412, 66), (388, 112), (360, 130), (330, 60), (330, -60), (360, -130), (388, -112), (412, -66)], 8, 3), [], 20, 27)
    for s in (1, -1):
        cyl("wire", (333, s*66, 20), (333, s*66, 122), 4.6, 12); cyl("wire", (-372, s*66, 60), (-372, s*66, 162), 4.6, 12)
        side("silver", [(-318, 86), (-318, 100), (-384, 88), (-384, 74)], [], s*32, 6); cyl("alloy_grey", (-318, s*32, 20), (-376, s*32, 76), 3.6, 10)
    box("silver", -386, -374, -112, 112, 74, 88, 3); box("foam", -404, -386, -128, 128, 62, 100, 5); cyl("silver", (-372, -66, 92), (-372, 66, 92), 4, 10)
def bulkheads(x0, w, top, lay):
    """two alloy sides that hold the arms, tied together, and the shocks' bridge on top"""
    for s in (1, -1):
        side("silver", [(x0+w, P1), (x0+w, 48), (x0+22, 70), (x0+22, top), (x0-22, top), (x0-22, 70), (x0-w, 48), (x0-w, P1)], [disc(x0, HUB, 13, 20), disc(x0+w-12, 27, 5, 10), disc(x0-w+12, 27, 5, 10), rounded([(x0+13, 86), (x0-13, 86), (x0-11, top-10), (x0+11, top-10)], 3, 2)], s*38, 6, 5)
        for dx in (w-8, 8-w): bolt((x0+dx, s*41, 38), (0, s, 0))
    for z in (top-6, 84): cyl("alloy_grey", (x0+16, -36, z), (x0+16, 36, z), 3.4, 10); cyl("alloy_grey", (x0-16, -36, z), (x0-16, 36, z), 3.4, 10)
    prism("silver", rounded([(-78, 4), (-78, 18), (-40, 24), (40, 24), (78, 18), (78, 4), (40, -4), (-40, -4)], 6, 3), [disc(s*y, 11, 2.2, 8) for s in (1, -1) for y in (60, 72)] + [rounded([(-28, 4), (28, 4), (26, 16), (-26, 16)], 4, 2)], -4, 4, T(0, 0, top) @ ACROSS(x0+lay))
    for s in (1, -1): cyl("alloy_grey", (x0, s*34, top-4), (x0+lay, s*34, top+4), 5, 10)
def corner(x0, king, top, lay, spring, front):
    """left: one corner's arms and shock"""
    group("chassis"); f = 1 if front else -1
    prism("silver", rounded([(x0+44, 44), (x0+30, 46), (x0+12, king-14), (x0+10, king-2), (x0-10, king-2), (x0-12, king-14), (x0-30, 46), (x0-44, 44), (x0-44, 54), (x0-22, king-2), (x0, king+4), (x0+22, king-2), (x0+44, 54)], 4, 2) if 0 else around((x0+38, 47, 7), (x0-38, 47, 7), (x0, king-8, 11)), [rounded([(x0+27, 56), (x0-27, 56), (x0-7, king-24), (x0+7, king-24)], 5, 2)], 31, 39)
    cyl("steel", (x0+46, 47, 35), (x0-46, 47, 35), 3, 10); ball("steel", (x0, king-6, 41), 6, 12)
    prism("alloy_grey", rounded([(x0+22, 43), (x0+7, king-18), (x0+7, king-6), (x0-7, king-6), (x0-7, king-18), (x0-22, 43), (x0-13, 43), (x0, king-30), (x0+13, 43)], 3, 2), [], 92, 98); cyl("steel", (x0+24, 45, 95), (x0-24, 45, 95), 2.6, 10); ball("steel", (x0, king-6, 90), 5.4, 12)
    a, b = Vector((x0+lay+f*12, 100, 44)), Vector((x0+lay+f*12, 66, top+11)); q = lambda t: a.lerp(b, t); d = (b-a).normalized()
    ball("dark_steel", a, 5, 10); cyl("alloy_grey", q(.02), q(.14), 6, 14); cyl("steel", q(.12), q(.5), 2.6, 10); cyl("wire", q(.4), q(.9), 9.4, 22); cyl("alloy_grey", q(.88), q(.98), 10.4, 22); cyl("alloy_grey", q(.13), q(.17), 13.5, 22); cyl("alloy_grey", q(.72), q(.77), 13.5, 22); ball("dark_steel", b, 4.6, 10); cyl("dark_steel", (a.x, 100, 38), a, 3, 8); cyl("dark_steel", b, (x0+lay, b.y, b.z), 3, 8)
    u = d.orthogonal().normalized(); w = d.cross(u); n = 7; k = n*12; sweep(spring, [q(.18+.54*i/k) + 12*(u*math.cos(2*math.pi*i/12) + w*math.sin(2*math.pi*i/12)) for i in range(k+1)], 1.6, 6)
    # the anti-roll bar's end, down to the arm
    rod((x0-f*18, 74, 40), (x0-f*52, 74, 78), 9, 9)
def bar(x0, f, r):
    group("chassis"); x = x0-f*52; sweep("steel", curve([(x, -74, 78), (x+f*0, -58, 79), (x, -46, 80), (x, 0, 80), (x, 46, 80), (x, 58, 79), (x, 74, 78)], 2), r, 10)
    for s in (1, -1): box("alloy_grey", x-7, x+7, s*40-5, s*40+5, 72, 88, 2); side("silver", [(x0-f*22, 76), (x0-f*22, 84), (x, 84), (x, 76)], [], s*38, 5)
def hub(front):
    """left: an alloy upright with a drilled disc and its caliper. The wheel goes over them"""
    king = KING_F if front else KING_R; x = AXLE if front else -AXLE; f = 1 if front else -1; group("HubFL" if front else "HubRL")
    prism("silver", rounded([(x-15, 34), (x+15, 34), (x+20, 52), (x+20, 76), (x+13, 97), (x-13, 97), (x-20, 76), (x-20, 52)], 5, 3), [disc(x, HUB, 11, 18)], -king-1, -king+12, XZ); tube("dark_steel", (x, king-13, HUB), (x, king+3, HUB), 15, 11, 24)
    cyl("steel", (x, king-14, HUB), (x, king+40, HUB), 5, 14); lathe("blue", [(5, 0), (17, 0), (17, 4), (12, 6), (12, 14), (5, 14)], T(x, king+3, HUB) @ R(-90, 'X'), 24)
    g = [disc(x+r*math.cos(a), HUB+r*math.sin(a), 2.3, 8) for r, k, o in ((33, 14, 0), (26.5, 14, .22)) for a in (o+2*math.pi*i/k for i in range(k))]
    prism("steel", disc(x, HUB, 39, 44), [disc(x, HUB, 15, 20)] + g, -king-11.5, -king-8.5, XZ)
    # the caliper, behind the axle in front and ahead of it at the back, with its two pistons, bleed screw and hose
    a = math.pi*(.86 if front else .14); cx, cz = x+34*math.cos(a), HUB+34*math.sin(a); m = T(cx, 0, cz) @ R(-math.degrees(a)+90, 'Y')
    for y0, y1 in ((king+1, king+8), (king+12, king+19)): box("alloy_grey", -17, 17, y0, y1, -11, 9, 3, m)
    box("alloy_grey", -17, 17, king+1, king+19, 6.5, 11, 3, m)
    for dx in (-8, 8): cyl("blue", m @ Vector((dx, king+1, -1)), m @ Vector((dx, king-2, -1)), 5.4, 16); cyl("dark_steel", m @ Vector((dx, king+19, -1)), m @ Vector((dx, king+20.4, -1)), 4, 12)
    cyl("brass", m @ Vector((0, king+6, 10)), m @ Vector((0, king+6, 16)), 2, 8)
    if front: prism("silver", rounded([(x-14, king-10), (x-14, king+1), (x-ARM-6, king-3), (x-ARM-6, king-14)], 3, 2), [], 66, 72); ball("steel", (x-ARM, king-8, 76), 5, 12)
    else: cyl("dark_steel", (x, king-26, HUB), (x, king-13, HUB), 9, 16)
def steering():
    group("SteerLink"); x = AXLE-ARM
    box("silver", x-7, x+7, -34, 34, 72.5, 79, 3)
    for s in (1, -1): p, q = Vector((x, s*28, 76)), Vector((x, s*(KING_F-8), 76)); ball("steel", p, 4.6, 12); rod(p, q, 16, 16); cyl("blue", p.lerp(q, .42), p.lerp(q, .58), 4.4, 6)
    group("chassis"); servo(172, 26, True); cyl("alloy_grey", (190, 8, 84), (190, 8, 90), 13, 20); box("alloy_grey", 184, 214, 4, 12, 86, 90, 2)
def servo(x, y, steer):
    """a big servo, its shaft up: middle of the case at x, y"""
    box("servo_c", x-30, x+30, y-15, y+15, P1+2, 58, 2); box("servo_c", x-38, x+38, y-15, y+15, 46, 50, 2); box("servo_c", x-30, x+30, y-15, y+15, 58.4, 72, 3); box("blue", x-30.4, x+30.4, y-15.4, y+15.4, 24, 44, 2); cyl("brass", (x+18, y, 72), (x+18, y, 77), 4.4, 14); cyl("alloy_grey", (x+18, y, 74), (x+18, y, 79), 11, 20)
def brakes():
    """one servo pushes two master cylinders, one an axle: the bar between them sets the balance"""
    group("chassis"); servo(150, -52, False); x = 100
    box("silver", 60, 112, -36, 6, 58, 63, 3)
    for z in (P1,): [cyl("alloy_grey", (xx, yy, z), (xx, yy, 58), 3.4, 10) for xx, yy in ((66, -30), (66, 0), (106, 0))]
    for y, c in ((-6, "blue"), (-26, "blue")):
        cyl("alloy_grey", (64, y, 73), (100, y, 73), 8, 18); cyl("steel", (100, y, 73), (122, y, 73), 2.6, 10); cyl("silver", (74, y, 80), (74, y, 94), 7.4, 18); cyl(c, (74, y, 94), (74, y, 98), 8.2, 18); cyl("brass", (58, y, 73), (64, y, 73), 3.6, 6)
    box("silver", 119, 127, -36, 4, 69, 77, 2); ball("brass", (123, -16, 73), 5.4, 12); rod((123, -16, 73), (168, -44, 78), 12, 12); cyl("brass", (123, 4, 73), (123, 12, 73), 5, 12)
    for i, (y, x1) in enumerate(((-6, 1), (-26, -1))):                   # hoses: to the front, and back
        for s in (1, -1):
            if x1 > 0: wire("wire", [(58, y, 73), (44, y+s*8, 70), (56, s*62, 66), (140, s*92, 64), (205, s*96, 78), (AXLE-36, s*(KING_F-6), 92), (AXLE-34, s*(KING_F+4), 84)], 2.1, 7)
            else: wire("wire", [(58, y, 73), (40, y+s*6, 66), (10, s*112 if s < 0 else 118, 40), (-90, s*120, 34), (-170, s*106, 60), (-AXLE+40, s*(KING_R-10), 92), (-AXLE+34, s*(KING_R+4), 84)], 2.1, 7)
def engine():
    """a two-stroke lying across the car: crankcase, finned cylinder under a fan cover, pull start outside, carburettor and air filter in front"""
    group("chassis"); x, y, z = -78., 62., 62.
    for s in (-1, 1): box("silver", x-34, x+34, y+s*26-4, y+s*26+4, P1, 40, 3)
    with at(T(x, y, z) @ R(-90, 'X')):
        lathe("cast", [(0, -34), (20, -34), (30, -28), (32, -10), (32, 12), (30, 20), (0, 20)], n=30)
        lathe("servo_c", [(0, 20), (43, 20), (45, 24), (45, 46), (40, 51), (0, 51)], n=40)                     # the fan cover
        lathe("red", [(0, 51), (33, 51), (33, 57), (27, 60), (0, 60)], n=36)
        for i in range(12):
            with at(R(i*30, 'Z')): box("servo_c", 14, 29, -2.2, 2.2, 59, 60.6, 1)
        cyl("wire", (24, 30, 44), (34, 44, 44), 5, 12)
        lathe("alloy_grey", [(0, -36), (27, -36), (27, -52), (24, -54), (0, -54)], n=36)                       # the clutch bell
        prism("gear", cog(17, 33, 1.5), [], -64, -54); cyl("steel", (0, 0, -54), (0, 0, -70), 5, 12)
    with at(T(x, y, z) @ R(-14, 'Y')):                                  # the cylinder, leaning back a little
        box("cast", -22, 22, -20, 20, 22, 36, 5)
        for i in range(9): box("alloy_grey", -29, 29, -26, 24, 38+i*6.2, 40.6+i*6.2, 6)
        cyl("cast", (0, 0, 34), (0, 0, 92), 21, 26); cyl("servo_c", (0, 0, 91), (0, 0, 104), 5, 12); ball("servo_c", (0, 0, 106), 7.4, 12); box("servo_c", -33, -30, -26, 30, 30, 92, 1); box("servo_c", -30, 24, 26, 30, 26, 92, 2)
        wire("wire", [(0, 0, 106), (-10, 16, 112), (-24, 32, 96), (-22, 36, 64), (-10, 36, 44)], 2.6, 8)
        box("cast", 28, 34, -14, 14, 42, 66, 2); box("silver", 34, 58, -14, 14, 42, 70, 4); cyl("brass", (46, -15, 60), (46, -20, 60), 6, 16); cyl("silver", (46, 14, 58), (46, 19, 58), 8, 16)      # inlet and carburettor
        cyl("servo_c", (58, 0, 56), (62, 0, 56), 25, 28); lathe("sponge", [(0, 0), (27, 0), (29, 4), (27, 30), (21, 36), (0, 38)], T(62, 0, 56) @ R(90, 'Y'), 28)
    # the pipe: out of the cylinder's side, round in front of the gears and back down the right
    wire("pipe", [(x-8, y-26, z+52), (x-6, y-44, z+52), (x+4, y-62, z+48), (x+18, y-92, z+38), (x+20, y-122, z+28), (x+8, y-140, z+22), (x-14, y-146, z+20)], 9, 16)
    cyl("blue", (x-10, y-146, z+20), (x-22, y-146.4, z+20), 11.4, 20)
    prof = [(0, 0), (9.4, 0), (10, 10), (22, 62), (22.6, 88), (21, 96), (8, 136), (7, 140), (0, 140)]; m, _ = aim((x-20, y-146, z+20), (x-168, y-150, z+30)); lathe("pipe", prof, m, 34)
    for t in (36, 62, 88): lathe("silver", [(10+12*min(1, (t-10)/52), t-1), (10.9+12*min(1, (t-10)/52), t), (10+12*min(1, (t-10)/52), t+1)], m, 34)
    wire("pipe", [m @ Vector((0, 0, 136)), m @ Vector((0, 0, 150)), m @ Vector((-2, 0, 166)), m @ Vector((-10, 3, 182))], 5, 12); cyl("wire", (x-90, y-148, P1), (x-90, y-148, z+4), 4, 12)
def drive():
    group("chassis"); lx, lz = -166., 70.; Y = R(-90, 'X')
    for s in (22, -34): side("silver", [(-128, P1), (-128, 46), (-150, 92), (-184, 92), (-206, 60), (-206, P1)], [disc(lx, lz, 9, 18), rounded([(-140, 22), (-192, 22), (-188, 46), (-146, 46)], 5, 2)], s, 6, 6)
    cyl("steel", (lx, -44, lz), (lx, 32, lz), 5, 14); g = [disc(20*math.cos(a), 20*math.sin(a), 5.6, 12) for a in (i*math.pi/3 for i in range(6))]
    prism("gear", cog(34, 63, 1.6), g + [disc(0, 0, 6, 12)], -5, 5, T(lx, 3, lz) @ Y); prism("gear", cog(15.4, 24, 1.8), [], -7, 7, T(lx, -14, lz) @ Y)
    c = [disc(33*math.cos(a), 33*math.sin(a), 6, 12) for a in (i*math.pi/4 for i in range(8))]; prism("gear", cog(46, 72, 1.8), [disc(0, 0, 20, 24)] + c, -4.5, 4.5, T(-AXLE, -14, HUB) @ Y)
    lathe("alloy_grey", [(0, -26), (13, -26), (13, -20), (25, -18), (25, -8), (22, -8), (22, 12), (25, 14), (25, 24), (13, 26), (13, 31), (0, 31)], T(-AXLE, 0, HUB) @ Y, 34)      # the limited slip diff
    for i in range(6):
        a = i*math.pi/3; cyl("dark_steel", (-AXLE+18*math.cos(a), 24, HUB+18*math.sin(a)), (-AXLE+18*math.cos(a), 26, HUB+18*math.sin(a)), 2.6, 8)
    for s in (1, -1): cyl("dark_steel", (-AXLE, s*28, HUB), (-AXLE, s*44, HUB), 9, 16); cyl("steel", (-AXLE, s*42, HUB), (-AXLE, s*(KING_R-20), HUB), 4.4, 12); cyl("dark_steel", (-AXLE, s*(KING_R-28), HUB), (-AXLE, s*(KING_R-14), HUB), 7.6, 14)
def tank_radio():
    group("chassis"); x0, x1, y0, y1 = -4, 44, -112, -46      # the fuel tank, on the right
    prism("tank", rounded([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], 10, 4), [], 42, 104); prism("fuel", rounded([(x0+.4, y0+.4), (x1-.4, y0+.4), (x1-.4, y1-.4), (x0+.4, y1-.4)], 10, 4), [], 18, 42)
    cyl("servo_c", (20, -80, 104), (20, -80, 120), 15, 26); cyl("tank", (20, -80, 104), (20, -80, 108), 19, 26); box("wire", x0-1, x1+1, -84, -76, 17, 104.8, 1); wire("tank", [(4, -52, 100), (-4, -30, 112), (-10, 0, 118), (-22, 30, 116), (-34, 46, 112)], 2.4, 8)
    box("servo_c", 14, 100, 44, 106, P1+2, 52, 5); box("wire", 18, 96, 48, 102, 52, 55, 4)                                             # the receiver's box and its battery
    for xx, yy in ((22, 52), (92, 52), (22, 98), (92, 98)): cyl("dark_steel", (xx, yy, 55), (xx, yy, 56.6), 2.6, 8)
    box("cells", 108, 140, 40, 108, P1+2, 34, 4); box("wire", 107.5, 140.5, 70, 80, P1+1, 34.8, 1); cyl("wire", (30, 90, 55), (30, 90, 170), 1.4, 6)
    wire("red", [(128, 44, 30), (120, 36, 44), (104, 40, 48), (98, 46, 46)], 1.6, 6); wire("wire", [(142, 26, 40), (124, 30, 56), (100, 44, 58), (86, 54, 56)], 1.8, 6); wire("wire", [(124, -50, 40), (112, -30, 30), (90, 10, 24), (70, 42, 34)], 1.8, 6)
LAY_F, LAY_R = -30., 30.
plates(); bumpers(); bulkheads(AXLE, 48, 116, LAY_F); bulkheads(-AXLE, 48, 122, LAY_R)
both(corner, AXLE, KING_F, 116, LAY_F, "spring", False); both(corner, -AXLE, KING_R, 122, LAY_R, "spring_r", True)
bar(AXLE, -1, 3); bar(-AXLE, 1, 2.2); steering(); brakes(); engine(); drive(); tank_radio(); hub(True); hub(False)
for g, h in (("HubFL", "HubFR"), ("HubRL", "HubRR")):
    for (n, m), p in list(GROUPS.items()):
        if n == g: q = GROUPS.setdefault((h, m), Part()); q.add([(v.x, -v.y, v.z) for v in p.v], [list(reversed(f)) for f in p.f])

# ---------------------------------------------------------------- one mesh a node, colours on the corners
LIFT = {"foam": (.05, .05, .052), "wire": (.022, .022, .024), "servo_c": (.028, .028, .031)}
mat("tc_paint", (1, 1, 1), .5); mat("tc_metal", (1, 1, 1), .35, .85); nodes = {}; total = 0
for (g, m), p in GROUPS.items(): nodes.setdefault(g if g.startswith("Hub") or g in ("SteerLink",) else "Chassis", []).append((m, p))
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
    me.calc_loop_triangles(); total += len(me.loop_triangles); print("NODE", g, len(me.loop_triangles))
print("TRIANGLES", total)
bpy.ops.export_scene.gltf(filepath=TARGET, export_format='GLB', export_apply=True, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_animations=False)

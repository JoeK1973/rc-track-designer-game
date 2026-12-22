# Builds the game's 4WD touring car chassis: our own design, a belt-driven
# 1:10 car with the usual sizes for the class.
#   blender --background --python tools/4wd_tc/build_4wd_tc.py -- <out folder> [glb] [render] [level=car|table]
# level=car and level=table make the game's two lighter ones (4wd_tc_car.glb,
# 4wd_tc_table.glb): fewer sides, no threads or teeth, colours on the corners.
# "frontie" with level=car makes frontie_chassis.glb, the front-wheel drive car's:
# the same corners on its own plate and deck, the motor ahead of the layshaft,
# one belt forward, and rear wheels that just roll.
# Millimetres while building: x forward (0 = middle of the wheelbase), y left,
# z up from the top of the chassis plate.
import bpy, sys, os, json, math
from mathutils import Vector, Matrix, geometry

HERE = os.path.dirname(os.path.abspath(__file__))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["."]
OUT = ARGS[0]
LEVEL = next((a[6:] for a in ARGS if a.startswith("level=")), "full")
CAR, TABLE, LITE = LEVEL == "car", LEVEL == "table", LEVEL != "full"
FWD = "frontie" in ARGS
def seg(n):
    """how many sides something round gets"""
    return n if not LITE else max(6, min(16, round(n*.5))) if CAR else max(5, min(16, round(n*.3)))

AXLE = 128.45          # half the wheelbase
AXLE_Z = 23.6          # axle above the plate's top
TYRE_R = 31.5
GROUND = AXLE_Z - TYRE_R
PLATE = 2.5
STAND = 45.0            # the table one sits on a car stand this high
if TABLE: GROUND = -PLATE - STAND
KING_F, KING_R = (65.9, 68.4) if FWD else (69.4, 69.4)   # outer lower balls
SHIFT = -26.72 if FWD else 0.   # the frontie's wheels sit further back (convert_frontie.py)
BULK_R, BULK_F = 20.5 - 152.9, 283.9 - 152.9   # middle of each pair of housings
DIFF_Z = 18.35
LAY = (151.7 - 152.9, 21.7)                    # layshaft x, z
MOTOR = (124.5 - 152.9, 17.6)
TURN = Matrix.Identity(4)
if FWD:   # the same motor mount, turned to face forwards
    TURN = Matrix.Translation((LAY[0] - 11, 0, 0)) @ Matrix.Scale(-1, 4, (1, 0, 0))
    LAY0, MOTOR0 = LAY, MOTOR; LAY = (-11., LAY[1]); MOTOR = (LAY[0] + LAY0[0] - MOTOR[0], MOTOR[1])

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

MATS = {}
def mat(name, col, rough=.5, metal=0., coat=0.):
    m = bpy.data.materials.new(name);
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1); b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal; b.inputs["Coat Weight"].default_value = coat
    m.diffuse_color = (*col, 1); MATS[name] = m
mat("carbon", (.012, .012, .013), .4, 0, .15)
mat("plastic", (.014, .014, .015), .55)
mat("alloy", (.55, .02, .02), .3, .9)
mat("steel", (.55, .56, .58), .28, 1)
mat("dark_steel", (.06, .06, .065), .35, .9)
mat("foam", (.13, .13, .135), .95)
mat("rubber", (.012, .012, .012), .45)
mat("wheel", (.85, .85, .85), .35)
mat("belt", (.02, .02, .02), .8)
mat("spur", (.42, .43, .44), .5)
mat("spring_front", (.75, .55, .02), .35, .3)
mat("spring_rear", (.8, .8, .78), .35, .3)
mat("battery", (.05, .055, .07), .4)
mat("label", (.62, .66, .7), .5)
mat("strap", (.5, .06, .04), .8)
mat("case", (.02, .02, .022), .42)
mat("can", (.33, .33, .35), .3, .9)

# ---------------------------------------------------------------- shapes
class Part:
    """collects geometry of one material"""
    def __init__(s): s.v, s.f, s.smooth = [], [], []
    def add(s, v, f, smooth=False, m=None):
        o = len(s.v); s.v += [(m @ Vector(p)) if m else Vector(p) for p in v]
        flip = m is not None and m.to_3x3().determinant() < 0
        for q in f:
            s.f.append([o + i for i in (reversed(q) if flip else q)]); s.smooth.append(smooth)

GROUPS = {}
CUR = ["chassis"]; XF = [Matrix.Identity(4)]
def part(material): return GROUPS.setdefault((CUR[0], material), Part())
def group(n): CUR[0] = n
def T(x=0, y=0, z=0): return Matrix.Translation((x, y, z))
def R(deg, axis): return Matrix.Rotation(math.radians(deg), 4, axis)
MIRROR = Matrix.Scale(-1, 4, (0, 1, 0))
class at:
    """everything inside is moved by m"""
    def __init__(s, m): s.m = m
    def __enter__(s): XF.append(XF[-1] @ s.m)
    def __exit__(s, *a): XF.pop()
def both(fn, *a):
    """the left side, and its mirror image on the right"""
    fn(*a)
    with at(MIRROR): fn(*a)
def aim(p, q):
    """turns +z to point from p to q, starting at p"""
    d = Vector(q) - Vector(p)
    return T(*p) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4(), d.length

def area(c): return sum(a[0]*b[1] - b[0]*a[1] for a, b in zip(c, c[1:] + c[:1])) / 2
def prism(material, outer, holes, z0, z1, m=Matrix.Identity(4)):
    """a flat outline with holes, made thick from z0 to z1"""
    o = [tuple(p) for p in outer]; o = o if area(o) > 0 else o[::-1]
    H = [[tuple(p) for p in h] for h in holes]; H = [h if area(h) < 0 else h[::-1] for h in H]
    loops = [o] + H; flat = [p for l in loops for p in l]; n = len(flat)
    tri = geometry.tessellate_polygon([[Vector((*p, 0)) for p in l] for l in loops]); f = []
    for t in tri:
        a, b, c = (flat[i] for i in t)
        up = (b[0]-a[0])*(c[1]-a[1]) - (b[1]-a[1])*(c[0]-a[0]) > 0
        t = tuple(t) if up else tuple(reversed(t))
        f.append([i + n for i in t]); f.append(list(reversed(t)))
    k = 0
    for l in loops:
        for i in range(len(l)):
            j = (i + 1) % len(l); f.append([k+i, k+j, k+j+n, k+i+n])
        k += len(l)
    part(material).add([(*p, z0) for p in flat] + [(*p, z1) for p in flat], f, False, XF[-1] @ m)
def thin(c, tol):
    """drops the points of a closed outline that hardly change its shape"""
    def dp(p):
        if len(p) < 3: return p
        a, b = Vector(p[0]), Vector(p[-1]); d = b-a; L = d.length
        far, k = max((abs((Vector(q)-a).cross(d))/L if L > 1e-9 else (Vector(q)-a).length, i) for i, q in enumerate(p))
        return dp(p[:k+1])[:-1] + dp(p[k:]) if far > tol and 0 < k < len(p)-1 else [p[0], p[-1]]
    c = [tuple(p) for p in c]; k = max(range(len(c)), key=lambda i: (Vector(c[i])-Vector(c[0])).length)
    return dp(c[:k+1])[:-1] + dp(c[k:] + c[:1])[:-1]
def traced(material, name, z0, z1, m=Matrix.Identity(4)):
    o, H = PARTS[name]["o"], PARTS[name]["h"]
    if LITE:
        size = lambda h: max(max(p[i] for p in h)-min(p[i] for p in h) for i in (0, 1))
        tol, least = (.2, 6.0) if CAR else (1.1, 14); o = thin(o, tol); H = [thin(h, tol) for h in H if size(h) > least]
        H = [h for h in H if len(h) > 2]
    prism(material, o, H, z0, z1, m)
XZ = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))    # (a,b,h) -> x=a, z=b, y=-h
YZ = Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))     # (a,b,h) -> y=a, z=b, x=h

def box(material, x0, x1, y0, y1, z0, z1, r=0., m=Matrix.Identity(4)):
    if r:
        c = []
        for (cx, cy, a0) in ((x1-r, y1-r, 0), (x0+r, y1-r, 90), (x0+r, y0+r, 180), (x1-r, y0+r, 270)):
            c += [(cx + r*math.cos(math.radians(a0+t)), cy + r*math.sin(math.radians(a0+t))) for t in ((0, 30, 60, 90) if not LITE else (0, 90))]
        return prism(material, c, [], z0, z1, m)
    prism(material, [(x0, y0), (x1, y0), (x1, y1), (x0, y1)], [], z0, z1, m)
def lathe(material, prof, m=Matrix.Identity(4), n=24, smooth=True):
    """(radius, height) points turned about z"""
    if area([tuple(p) for p in prof]) < -1e-6: prof = prof[::-1]    # so its faces point outwards
    v, f = [], []; n = seg(n)
    if TABLE:
        big = max(p[0] for p in prof); n = 16 if big > 25 else 10 if big > 14 else 7 if big > 6 else 5
        if big < 1.4: return
        # plain steps only, and nothing of the inside
        def dp(p):
            if len(p) < 3: return p
            a, b = Vector(p[0]), Vector(p[-1]); d = b-a; L = d.length
            far, k = max((abs((Vector(q)-a).cross(d))/L if L > 1e-9 else (Vector(q)-a).length, i) for i, q in enumerate(p))
            return dp(p[:k+1])[:-1] + dp(p[k:]) if far > big*.1 and 0 < k < len(p)-1 else [p[0], p[-1]]
        prof = dp([tuple(p) for p in prof])
    # split at every corner so edges stay crisp
    for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
        if abs(r0-r1) + abs(z0-z1) < 1e-6: continue
        o = len(v)
        for r, z in ((r0, z0), (r1, z1)):
            v += [(r*math.cos(2*math.pi*i/n), r*math.sin(2*math.pi*i/n), z) for i in range(n)]
        for i in range(n):
            j = (i+1) % n
            if r0 < 1e-6: q = [o+i, o+n+j, o+n+i]
            elif r1 < 1e-6: q = [o+i, o+j, o+n+i]
            else: q = [o+i, o+j, o+n+j, o+n+i]
            f.append(q)
    part(material).add(v, f, smooth, XF[-1] @ m)
def band(material, prof, m, n):
    """a turned shape with exactly these points and n sides"""
    v = [(r*math.cos(2*math.pi*i/n), r*math.sin(2*math.pi*i/n), z) for r, z in prof for i in range(n)]; f = []
    for a, (p, q) in enumerate(zip(prof, prof[1:])):
        for i in range(n):
            j = (i+1) % n; g = [a*n+i, a*n+j, a*n+n+j, a*n+n+i]
            if p[0] == 0: g = [a*n, a*n+n+j, a*n+n+i]
            if q[0] == 0: g = [a*n+i, a*n+j, a*n+n]
            f.append(g)
    part(material).add(v, f, True, XF[-1] @ m)
def cyl(material, p, q, r, n=16, r2=None):
    m, L = aim(p, q); r2 = r if r2 is None else r2
    lathe(material, [(0, 0), (r, 0), (r2, L), (0, L)], m, n)
def tube(material, p, q, r, ri, n=20):
    m, L = aim(p, q); lathe(material, [(ri, 0), (r, 0), (r, L), (ri, L), (ri, 0)], m, n)
def ball(material, c, r, n=14):
    if TABLE: return
    k = 4 if CAR else 8
    prof = [(r*math.sin(math.pi*i/k), -r*math.cos(math.pi*i/k)) for i in range(k+1)]; lathe(material, prof, T(*c), n)
def hexbar(material, p, q, af, bore=0.):
    m, L = aim(p, q); R0 = af/math.sqrt(3); c = [(R0*math.cos(math.pi*i/3), R0*math.sin(math.pi*i/3)) for i in range(6)]
    h = [[(bore*math.cos(-math.pi*i/8), bore*math.sin(-math.pi*i/8)) for i in range(16)]] if bore and not LITE else []
    prism(material, c, h, 0, L, m)
def sweep(material, pts, r, n=8, closed=False):
    """round wire along points"""
    P = [Vector(p) for p in pts]; v, f = [], []; up = None
    for i, p in enumerate(P):
        d = (P[min(i+1, len(P)-1)] - P[max(i-1, 0)]).normalized()
        if up is None: up = d.orthogonal().normalized()
        up = (up - d*up.dot(d)).normalized(); s = d.cross(up)
        v += [p + (up*math.cos(2*math.pi*k/n) + s*math.sin(2*math.pi*k/n))*r for k in range(n)]
        if i:
            for k in range(n): f.append([(i-1)*n+k, (i-1)*n+(k+1) % n, i*n+(k+1) % n, i*n+k])
    f.append(list(range(n))[::-1]); f.append([(len(P)-1)*n+k for k in range(n)])
    part(material).add(v, f, True, XF[-1])
def screw(p, d, length=8., head=2.77, material="dark_steel"):
    """button head at p, pointing along d"""
    if TABLE: return
    p = Vector(p); d = Vector(d).normalized(); m, _ = aim(p, p - d)
    if CAR: return lathe(material, [(0, 1.5), (1.6, 1.5), (head, 0)], m, 12)
    lathe(material, [(1.0, .6), (1.0, 1.55), (1.7, 1.55), (2.4, 1.05), (head, .35), (head, 0), (1.45, 0), (1.45, -length), (0, -length)], m, 14)
    lathe(material, [(0, .6), (1.0, .6)], m, 6, False)
def nut(p, d, af=5.5, h=2.4, material="steel"):
    if TABLE: return
    p = Vector(p); hexbar(material, p, p + Vector(d).normalized()*h, af, 1.5)
def stud(base, top, material="steel", r=2.4):
    """ball stud: hex collar at base, ball at top"""
    if TABLE: return
    base, top = Vector(base), Vector(top); d = (top-base).normalized()
    hexbar(material, base, base + d*1.6, 5.5); cyl(material, base + d*1.6, top, 1.3, 10); ball(material, top, r)
def cup(p, along, material="plastic", r=3.7, body=3.4, L=14.):
    """ball cup on a rod: socket at p, sleeve towards `along`"""
    p, along = Vector(p), Vector(along); d = (along-p).normalized()
    m, _ = aim(p, along); side = Vector((0, 0, 1)) - d*d.z
    ax = side.normalized(); cyl(material, p - ax*2.6, p + ax*2.6, r, 16)
    lathe(material, [(0, 2.6), (body*.8, 2.6), (body, 5), (body, L), (0, L)], m, 14)
def rod(a, b, La=14., Lb=14.):
    """adjustable link between two balls"""
    if TABLE: return cyl("plastic", a, b, 2.4, 5)
    a, b = Vector(a), Vector(b); d = (b-a).normalized(); cup(a, b, L=La); cup(b, a, L=Lb)
    cyl("dark_steel", a + d*(La-1), b - d*(Lb-1), 1.5, 12); mid = (a + d*La + b - d*Lb)/2
    hexbar("dark_steel", mid - d*2.6, mid + d*2.6, 4.6)
def arc(cx, cy, r, a0, a1, n=8):
    if LITE: n = max(2, round(n*(.5 if CAR else .3)))
    return [(cx + r*math.cos(math.radians(a0+(a1-a0)*i/n)), cy + r*math.sin(math.radians(a0+(a1-a0)*i/n))) for i in range(n+1)]
def circ(cx, cy, r, n=16):
    n = seg(n); return [(cx + r*math.cos(2*math.pi*i/n), cy + r*math.sin(2*math.pi*i/n)) for i in range(n)]

# ---------------------------------------------------------------- the flat parts
def rounded(pts, r, n=5):
    """a polygon with its corners rounded"""
    out = []; N = len(pts)
    for i in range(N):
        p, a, b = Vector(pts[i]), Vector(pts[i-1]), Vector(pts[(i+1) % N]); u, v = (a-p), (b-p)
        k = min(r, u.length*.45, v.length*.45); q0, q1 = p+u.normalized()*k, p+v.normalized()*k
        for t in range(n+1): t /= n; out.append(tuple(q0*(1-t)**2 + p*2*t*(1-t) + q1*t*t))
    return out
def mirrored(half): return half + [(x, -y) for x, y in reversed(half) if abs(y) > 1e-6]
def disc(x, y, r, n=20): return [(x + r*math.cos(2*math.pi*i/n), y + r*math.sin(2*math.pi*i/n)) for i in range(n)]
def around(*discs):
    """the tight outline round some discs (x, y, radius)"""
    P = sorted({(round(x, 4), round(y, 4)) for d in discs for x, y in disc(*d, 28)}); H = []
    for run in (P, P[::-1]):
        h = []
        for p in run:
            while len(h) > 1 and (h[-1][0]-h[-2][0])*(p[1]-h[-2][1]) - (h[-1][1]-h[-2][1])*(p[0]-h[-2][0]) <= 0: h.pop()
            h.append(p)
        H += h[:-1]
    return H
def slot(x0, x1, y, r): return [(x1 + r*math.cos(math.radians(a)), y + r*math.sin(math.radians(a))) for a in range(-90, 91, 30)] + [(x0 + r*math.cos(math.radians(a)), y + r*math.sin(math.radians(a))) for a in range(90, 271, 30)]
FARM = (AXLE+.2, KING_F+.6); RARM = (-AXLE-.2, KING_R)
PARTS = {
    # a waisted plate, the same both sides, with a window under the motor
    "plate": {"o": rounded(mirrored([(167, 20), (160, 27), (118, 24), (92, 27), (64, 60), (-64, 60), (-90, 27), (-116, 24), (-150, 27), (-157, 20)]), 9),
              "h": [rounded([(MOTOR[0]-9, 14), (MOTOR[0]+9, 14), (MOTOR[0]+9, 50), (MOTOR[0]-9, 50)], 4)] + [slot(x, x+15, y, 2.4) for x in (74, -92) for y in (11, -11)] + [disc(x, y, 2.6) for x in (-58, 57) for y in (-51, 51)] + [slot(-30, 30, 6.5, 2.2)]},
    # two rails, one each side of the belts and the spur gear, and two bridges
    "deck": {"o": rounded([(-119, 17), (-104, 17), (-88, 11.5), (88, 11.5), (104, 17), (119, 17), (119, -17), (100, -17), (78, -23), (-66, -23), (-90, -17), (-119, -17)], 5),
             "h": [rounded(w, 3) for w in ([(-47, 5.8), (55, 5.8), (55, -17), (-47, -17)], [(66, 5.8), (90, 6.5), (100, 5), (100, -5), (90, -10), (66, -17)], [(-60, 5.8), (-60, -17), (-90, -10), (-102, -5), (-102, 5), (-90, 6.5)])]},
    # a plain tower with a row of shock holes: across, up
    "tower": {"o": rounded([(-20, -6), (20, -6), (24, 8), (45, 20), (45, 31), (26, 34), (12, 26), (-12, 26), (-26, 34), (-45, 31), (-45, 20), (-24, 8)], 5),
              "h": [disc(s*x, 27.6 - abs(x-34)*.12, 1.7) for s in (1, -1) for x in (29, 39.5)] + [rounded([(-13, 5), (13, 5), (10, 19), (-10, 19)], 4)]},
    "farm": {"o": around((111, 12.2, 6), (153, 12.2, 6), (140.2, 55, 7.5), (*FARM, 6.4)), "h": [rounded([(119, 20), (145, 20), (138, 44), (129, 50)], 4)]},
    "rarm": {"o": around((-152.9, 13.3, 6), (-99.1, 10.6, 6), (-140.7, 61.5, 7.5), (*RARM, 6.4)), "h": [rounded([(-145, 21), (-108, 19), (-127, 50), (-137, 50)], 4)]},
    "servo": {"o": rounded([(45, -3), (60, -3), (60, 57), (45, 57)], 4), "h": [slot(52, 53, 28, 3)]},
    "foam": {"o": rounded([(30.5-29*(y/80)**2*(1 if abs(y) < 79 else 1.02), y) for y in range(-80, 81, 10)] + [(-7, 76), (-13, 48), (-13, -48), (-7, -76)], 5, 3), "h": []},
    "strap": {"o": around((0, 13.0, 5), (0, -13.0, 5)), "h": []},
    "fsteer": {"o": around((0, -4, 4.4), (0, 4, 4.4), (19.5, -9.61, 4.2)), "h": []},
    "rsteer": {"o": around((0, -4, 4.4), (0, 4, 4.4), (13.25, 10.25, 4.2)), "h": []},
    "link": {"o": around((0, 12.05, 4.2), (0, -12.05, 4.2), (9, 5, 4.2), (9, -5, 4.2)), "h": [disc(9, 5, 1.5, 10), disc(9, -5, 1.5, 10), disc(0, 0, 1.5, 10)]},
}
if FWD:
    # wide where the weight is, then a narrow tail
    PARTS["plate"] = {"o": rounded(mirrored([(167, 20), (160, 27), (118, 24), (94, 28), (70, 60), (-34, 60), (-78, 34), (-112, 24), (-150, 27), (-157, 20)]), 9),
        "h": [rounded([(MOTOR[0]-9, 14), (MOTOR[0]+9, 14), (MOTOR[0]+9, 50), (MOTOR[0]-9, 50)], 4)] + [slot(74, 89, y, 2.4) for y in (11, -11)] + [disc(x, y, 2.6) for x in (-32, 62) for y in (-51, 51)]
             + [rounded([(-104, -14), (-66, -20), (-66, 20), (-104, 14)], 5)]}
    # over the belt only, ending on two posts behind the layshaft
    PARTS["deck"] = {"o": rounded([(-42, 18), (-28, 18), (-14, 11.5), (88, 11.5), (104, 17), (119, 17), (119, -17), (100, -17), (78, -23), (-28, -23), (-42, -18)], 5),
        "h": [rounded(w, 3) for w in ([(-26, 5.8), (55, 5.8), (55, -17), (-26, -17)], [(66, 5.8), (90, 6.5), (100, 5), (100, -5), (90, -10), (66, -17)])]}
    PARTS["brace"] = {"o": rounded(mirrored([(-109, 17), (-154, 17)][::-1]), 5), "h": [rounded([(-118, -6), (-118, 6), (-146, 6), (-146, -6)], 3)]}
# ---------------------------------------------------------------- plate, deck
def chassis():
    group("chassis"); traced("carbon", "plate", -PLATE, 0)
    group("top_deck"); traced("carbon", "deck", 29.05, 31.05)
    if FWD:
        traced("carbon", "brace", 29.05, 31.05)
        for y in (13, -13): cyl("alloy", (-35, y, 0), (-35, y, 29.05), 3.2, 14); screw((-35, y, 31.05), (0, 0, -1), 10)
    for x in (41.0-152.9, 263.4-152.9):
        for y in (12.15, -12.15): screw((x, y, 31.05), (0, 0, -1), 10)
    if not FWD: screw((-53.5, 3.3, 31.05), (0, 0, -1), 8)

# ---------------------------------------------------------------- housings
def housing(cx):
    """one side's gearbox housing"""
    half = [(20.5, 0), (20.5, 6), (15, 11), (15, 22), (24.4, 25.5), (24.4, 29.05)]
    prism("plastic", half + [(-a, b) for a, b in reversed(half)], [circ(0, DIFF_Z, 9.2, 32)], -16.3, -9.0, XZ)
    with at(T(0, 0, 0)):
        for s in (-1, 1):
            for a in (13.7, 20.5):   # the four screw towers
                cyl("plastic", (s*a, 12.4, 22), (s*a, 12.4, 29.05), 3.9, 14)
            cyl("plastic", (s*20.5, 12.4, 19.7), (s*23.4, 12.4, 19.7), 1.9, 12)
    # bearing in its adjuster ring, and the drive cup
    with at(T(0, 0, DIFF_Z)):
        tube("plastic", (0, 8.6, 0), (0, 16.6, 0), 9.3, 7.5, 28)
        for i in range(0 if LITE else 26):
            with at(R(i*360/26, 'Y')): box("plastic", -.7, .7, 14.6, 16.6, 9.1, 10.3)
        tube("steel", (0, 10, 0), (0, 14, 0), 7.5, 5, 28)
def cups(r=5.0):
    y0, y1 = 9, 24.5
    for s in (0, 180):
        with at(R(s, 'Z')):
            m = R(-90, 'X'); lathe("dark_steel", [(0, y0), (r, y0), (r, y1), (3.7, y1), (3.7, 15), (0, 15)], m, 24)
def pulley(y, pd, teeth, fence, w=4.2, spokes=0):
    """toothed belt pulley with fences, axis y"""
    r = pd/2; c = []
    if LITE:
        lathe("plastic", [(5, w/2+.7), (fence, w/2+.7), (fence, w/2), (r, w/2), (r, -w/2), (fence, -w/2), (fence, -w/2-.7), (5, -w/2-.7)][::-1], T(0, y, 0) @ R(-90, 'X'), 36); return
    for i in range(teeth):
        a = 2*math.pi*i/teeth
        for da, rr in ((-.28, r-.9), (-.2, r+.1), (.2, r+.1), (.28, r-.9)): c.append((rr*math.cos(a+da*2*math.pi/teeth), rr*math.sin(a+da*2*math.pi/teeth)))
    H = [circ(0, 0, 5.1, 20)] if not spokes else [circ(0, 0, 5.1, 20)] + [
        arc(0, 0, r-3, 360*i/spokes+7, 360*(i+1)/spokes-7, 5) + arc(0, 0, 7.6, 360*(i+1)/spokes-20, 360*i/spokes+20, 3) for i in range(spokes)]
    prism("plastic", c, H, -y-w/2, -y+w/2, XZ)
    for s in (-1, 1):
        yy = -y + s*(w/2+.35); hs = [circ(0, 0, r-3, 32)] + [circ((r-.3)*math.cos(2*math.pi*(i+.5)/teeth), (r-.3)*math.sin(2*math.pi*(i+.5)/teeth), .55, 6) for i in range(teeth)] if not spokes else [circ(0, 0, r-2.6, 32)]
        prism("plastic", circ(0, 0, fence, 44), hs, yy-.35, yy+.35, XZ)
FRONT_BELT, REAR_BELT = -4.2, .8
def rear_block():
    """what carries the frontie's rear suspension: no gearbox, so just two walls and two cross pieces"""
    group("rear_housing"); half = [(20.5, 0), (20.5, 6), (17, 11), (17, 22), (24.4, 25.5), (24.4, 29.05)]
    with at(T(BULK_R, 0, 0)):
        prism("plastic", half + [(-a, b) for a, b in reversed(half)], [rounded([(-11, 7), (11, 7), (11, 21), (-11, 21)], 3)], -16.3, -10, XZ)
        prism("plastic", half + [(-a, b) for a, b in reversed(half)], [rounded([(-11, 7), (11, 7), (11, 21), (-11, 21)], 3)], 10, 16.3, XZ)
        for x in (-18.5, 14.5): box("plastic", x, x+4, -10, 10, 0, 29.05)
def gearbox():
    if FWD: rear_block()
    for name, cx in (("rear_housing", BULK_R), ("front_housing", BULK_F))[FWD:]:
        group(name)
        with at(T(cx, 0, 0)): both(housing, cx)
    group("front_diff" if FWD else "rear_diff")
    with at(T(BULK_F if FWD else BULK_R, 0, DIFF_Z)):
        pulley(FRONT_BELT if FWD else REAR_BELT, 34.4, 36, 18.3); cups()
        cyl("plastic", (0, -6.4, 0), (0, 6.6, 0), 13.2, 36); tube("plastic", (0, -9.4, 0), (0, 9.4, 0), 7, 5, 28)
        for i in range(4):
            with at(R(45+90*i, 'Y')): cyl("plastic", (9.6, -7.6, 0), (9.6, 7.6, 0), 2.9, 14); cyl("dark_steel", (9.6, -7.7, 0), (9.6, -7.5, 0), 2.1, 6)
    group("front_spool")
    if not FWD:
      with at(T(BULK_F, 0, DIFF_Z)):
        pulley(FRONT_BELT, 34.4, 36, 18.3, spokes=8); cups(); tube("plastic", (0, -9.4, 0), (0, 9.4, 0), 6.6, 5, 28)
    group("layshaft")
    with at(T(LAY[0], 0, LAY[1])):
        pulley(FRONT_BELT, 21.0, 22, 12.0); FWD or pulley(REAR_BELT, 21.0, 22, 12.0)
        cyl("steel", (0, -13.5, 0), (0, 10, 0), 2.4, 14); cyl("plastic", (0, -9.6, 0), (0, -6, 0), 12.6, 32)
        # spur gear
        n, r = (76 if not LITE else 38 if CAR else 14), 19.2; c = []
        for i in range(n):
            a = 2*math.pi*i/n; p = 2*math.pi/n
            for da, rr in ((-.27, r-1.15), (-.1, r), (.1, r), (.27, r-1.15)): c.append((rr*math.cos(a+da*p), rr*math.sin(a+da*p)))
        hs = [] if TABLE else [circ(0, 0, 3.6)] + [circ(13.7*math.cos(math.radians(45*i)), 13.7*math.sin(math.radians(45*i)), 3.05, 18) for i in range(8)]
        prism("spur", c, hs, 9.8, 13.2, XZ)
        for i in range(3):
            a = math.radians(120*i+20); screw((7.2*math.cos(a), -13.2, 7.2*math.sin(a)), (0, 1, 0), 5, 2.3)
        nut((0, -13.4, 0), (0, -1, 0), 5, 1.6, "dark_steel")
    group("belts")
    FWD or belt((BULK_R, DIFF_Z), 17.2, (LAY[0], LAY[1]), 10.5, REAR_BELT); belt((LAY[0], LAY[1]), 10.5, (BULK_F, DIFF_Z), 17.2, FRONT_BELT)
def belt(a, ra, b, rb, y):
    """3 mm pitch toothed belt round two pulleys (a behind b)"""
    a, b = Vector(a), Vector(b); d = b-a; L = d.length; t = d/L; n = Vector((-t.y, t.x)); s = (ra-rb)/L; c = math.sqrt(1-s*s)
    up = n*c + t*s; dn = -n*c + t*s; path = []
    a0 = math.atan2(up.y, up.x); a1 = math.atan2(dn.y, dn.x)
    if a1 < a0: a1 += 2*math.pi
    path += [(a.x+ra*math.cos(a0+(a1-a0)*i/40), a.y+ra*math.sin(a0+(a1-a0)*i/40)) for i in range(41)]
    b0 = a1; b1 = a0 + 2*math.pi
    path += [(b.x+rb*math.cos(b0+(b1-b0)*i/40), b.y+rb*math.sin(b0+(b1-b0)*i/40)) for i in range(41)]
    P = [Vector(p) for p in path]; seg = [(P[(i+1) % len(P)]-P[i]).length for i in range(len(P))]; tot = sum(seg); N = round(tot/3.0)
    BELTS.append((round(tot, 1), N)); q = []
    if LITE: N = 28 if CAR else 14
    for k in range(N*4 if not LITE else N):
        x = tot*k/N if LITE else tot*k/(N*4); i = 0
        while x > seg[i]: x -= seg[i]; i += 1
        e = (P[(i+1) % len(P)]-P[i]).normalized(); q.append((P[i]+e*x, Vector((-e.y, e.x)), k % 4))
    out = [tuple(p - m*.75) for p, m, _ in q]; inn = [tuple(p + m*(.4 if LITE else .95 if k in (0, 1) else .05)) for p, m, k in q]
    v = [(p[0], y-1.5, p[1]) for p in out] + [(p[0], y+1.5, p[1]) for p in out] + [(p[0], y-1.5, p[1]) for p in inn] + [(p[0], y+1.5, p[1]) for p in inn]; n = len(q); f = []
    for i in range(n):
        j = (i+1) % n; f += [[i, i+n, j+n, j], [i+2*n, j+2*n, j+3*n, i+3*n], [i, j, j+2*n, i+2*n], [i+n, i+3*n, j+3*n, j+n]]
    part("belt").add(v, f, False, XF[-1])
BELTS = []

# ---------------------------------------------------------------- towers and mounts
def tower_mounts():
    group("shock_towers")
    for x in (-4.3-152.9, 307.7-152.9):
        traced("carbon", "tower", x, x+3, T(0, 0, 15.75) @ YZ); s = 1 if x > 0 else -1; face = x+3 if x > 0 else x
        for y in (12.25, -12.25): screw((face, y, 15.85), (-s, 0, 0), 10)
def link_mount(cx, s):
    """the raised block that carries an upper link's inner ball"""
    x = cx+4.3; box("plastic", x-5, x+5, 8.5, 23.4, 29.05, 33, 1.5)
    stud((x, 19.3, 33), (x, 19.3, 37)); screw((x, 11.7, 33), (0, 0, -1))
def mounts():
    group("upper_mounts")
    for cx in (BULK_R, BULK_F): both(link_mount, cx, 1)

# ---------------------------------------------------------------- suspension
def front_corner():
    group("front_arms"); traced("plastic", "farm", 5.4, 9.0); K = (AXLE+1.6, KING_F+.6)
    for x in (263.9-152.9, 305.9-152.9): pivot(x, 12.2)
    x, y = 293.1-152.9, 54.7; clamp(x, y, 1)
    outer_socket(AXLE, K[1])
    screw((255.6-152.9, 28., 11.2), (0, 0, -1), 9, 1.6)
def rear_corner():
    group("rear_arms"); traced("plastic", "rarm", 5.4, 9.0)
    for x, y in ((-152.9, 13.3), (53.8-152.9, 10.6)): pivot(x, y)
    clamp(-140.7, 61.5, -1); outer_socket(-AXLE-.2, KING_R)
def pivot(x, y):
    lathe("plastic", [(3.0, 11.2), (3.9, 11.2), (3.9, 9), (5.2, 9), (5.2, 4.8), (3.0, 4.8)], T(x, y, 0), 20)
    ball("steel", (x, y, 8), 2.75); hexbar("steel", (x, y, 0), (x, y, 3.6), 7); cyl("steel", (x, y, 3.6), (x, y, 7), 2, 12)
def outer_socket(x, y):
    lathe("plastic", [(3.2, 11.6), (4.6, 11.6), (6.3, 10.2), (6.3, 5.4), (4.8, 4.6), (3.2, 4.6)], T(x, y, 0), 24)
    ball("steel", (x, y, 8.4), 3.2); screw((x, y, 4.4), (0, 0, 1), 9)
def clamp(x, y, s):
    """the block under each lower arm that carries the shock's bottom ball"""
    box("plastic", x-3.1, x+3.1, y-6, y+6, 0.2, 6, 1.6)
    for dy in (-3.2, 3.2): screw((x, y+dy, 9), (0, 0, -1), 8, 2.3)
    stud((x+s*3.1, y-1.5, 3), (x+s*8.2, y-1.5, 3))
def upper_arm(cx, w=1):
    """an adjustable upper link, for camber"""
    group("upper_arms"); a = Vector((cx+4.3, 19.3, 37)); b = Vector((cx+4.3, (KING_F if cx > 0 else KING_R)-1.6, 40.6)); rod(a, b, 15, 15)
    cyl("steel", b, b - Vector((0, 0, 5.5)), 1.5, 10); cyl("plastic", b - Vector((0, 0, 5.6)), b - Vector((0, 0, 3.2)), 3, 14)
def hub(front):
    """upright with its bearings, wheel hex, axle and driveshaft; drawn at the axle's centre"""
    s = -1 if front else 1
    lathe("plastic", [(5, -7.5), (7.6, -7.5), (7.9, -3), (7.9, 6.5), (7.2, 7.6), (5, 7.6)], R(-90, 'X'), 28)
    cyl("plastic", (0, -.8, 6), (0, -.8, 13.4), 4.0, 18, 3.6); cyl("plastic", (0, 0, -6), (0, 0, -11.6), 3.8, 18)
    pad = 1.1 if front else 4.6
    for sx in (-1, 1): box("plastic", sx*5.6-.8, sx*5.6+.8, -5.5, 6.8, -9.6, 9.6)
    prism("plastic", arc(s*9.2, 2.8+4, 3.6, 0, 180) + arc(s*9.2, 2.8-4, 3.6, 180, 360), [], pad-7.6, pad)
    tube("steel", (0, 7.0, 0), (0, 7.8, 0), 5, 3, 24); tube("steel", (0, -8, 0), (0, -7.4, 0), 5, 3, 24)
    cyl("steel", (0, 7.8, 0), (0, 8.4, 0), 4.6, 20); hexbar("plastic", (0, 8.4, 0), (0, 12.6, 0), 12, 2.6); cyl("steel", (0, 8, 0), (0, 21.8 if not CAR else 14, 0), 1.95, 14)
    if front or not FWD: cyl("dark_steel", (0, -13.5, 0), (0, -7.5, 0), 4.2, 20)
def corner(front):
    KING_Y = KING_F if front else KING_R; x = AXLE if front else -AXLE; s = 1 if front else -1; name = "front" if front else "rear"
    toe = 0. if front else 2.4; camber = 1.5 if front else 1.2
    with at(T(x, KING_Y, AXLE_Z) @ R(toe, 'Z') @ R(camber, 'X')):
        group(name+"_hubs" if not CAR else "Hub"+("F" if front else "R")+("R" if XF[-1].determinant() < 0 else "L")); hub(front)
        z = 1.1 if front else 4.6; q = Matrix(((-1, 0, 0, 0), (0, -1, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1))) @ MIRROR if front else MIRROR
        m = T(-9.2 if front else 9.2, 2.8, 0) @ q
        traced("carbon", "fsteer" if front else "rsteer", z, z+2, m)
        for dy in (-4, 4): screw((-9.2 if front else 9.2, 2.8+dy, z+2), (0, 0, -1))
        e = m @ Vector((19.5, -9.61, 0)) if front else m @ Vector((13.25, 10.25, 0))
        nut((e.x, e.y, z+2), (0, 0, 1)); cyl("plastic", (e.x, e.y, z-3), (e.x, e.y, z), 3, 14); stud((e.x, e.y, z-3), (e.x, e.y, z-7.4)); cyl("steel", (e.x, e.y, z+2), (e.x, e.y, z+5.4), 1.4, 10)
        group("wheels"); wheel()
    if FWD and not front: return
    # driveshaft from the cup to the hub, with its cross pin
    group(name+"_driveshafts"); cx = BULK_F if front else BULK_R
    a, b = Vector((cx, 20.5, DIFF_Z)), Vector((x, KING_Y-10, AXLE_Z)); d = (b-a).normalized()
    ball("steel", a, 3.4); cyl("steel", a - Vector((4.8, 0, 0)), a + Vector((4.8, 0, 0)), 1.0, 10); cyl("steel", a, b, 1.75, 14); lathe("dark_steel", [(0, 0), (3, 0), (4.3, 3), (4.3, 9), (0, 9)], aim(b - d*6, b)[0], 20)
    return
def wheel():
    """foam-free rubber tyre on a dish wheel; the wheel's own middle is 12.6 mm outside the hub's"""
    m = T(0, 12.6, 0) @ R(-90, 'X'); r, w = TYRE_R, 13.0; ri = 26.3
    if TABLE:
        v, f = [], []; n = 18; ring = [("rubber", (ri, -w)), ("rubber", (r-1.5, -w)), ("rubber", (r, -w+4)), ("rubber", (r, w-4)), ("rubber", (r-1.5, w)), ("rubber", (ri, w))]
        band("rubber", [p for _, p in ring], m, n); band("wheel", [(ri, w), (24, w-1), (0, w-3)], m, n); band("dark_steel", [(0, -w+6), (ri, -w)], m, n); return
    lathe("rubber", [(ri, -w+.5), (ri+1.2, -w), (r-3.2, -w+.4), (r-1.2, -w+1.6), (r-.3, -w+3.6), (r, -w+7), (r, w-7), (r-.3, w-3.6), (r-1.2, w-1.6), (r-3.2, w-.4), (ri+1.2, w), (ri, w-.5)], m, 56)
    lathe("wheel", [(ri, w-.5), (ri-.4, w-.2), (24.6, w-.6), (17, w-1.2), (9, w-2.6), (6.3, w-3.2), (6.0, w-6.4), (2, w-6.4)], m, 56)
    lathe("wheel", [(2, w-8), (8, w-8), (8, w-9.6), (10, w-4.6), (24.2, w-2.6), (24.6, -w+1), (ri, -w+.4)], m, 56)
    for i in range(6):
        with at(m @ R(60*i, 'Z')): box("wheel", 7, 24.6, -.8, .8, w-9, w-2.6)
    a = T(0, 12.6 + w - 6.4, 0) @ R(-90, 'X'); lathe("steel", [(4.4, 0), (4.4, .9), (3.4, 1.1), (3.4, 4.2), (2, 4.4)], a, 6, False)
def shock(top, bottom, spring):
    group("shocks"); m, L = aim(bottom, top); P = lambda mat_, prof, n=24: lathe(mat_, prof, m, n)
    side = Vector((1, 0, 0)); b, t = Vector(bottom), Vector(top)
    cyl("plastic", b - side*2.2, b + side*2.2, 3.5, 16); P("plastic", [(0, 1.5), (2.7, 1.5), (2.7, 9), (0, 9)], 14)
    P("steel", [(1.5, 8), (1.5, L-22)], 12)
    P("plastic", [(1.6, 9), (6, 9), (8.6, 10.4), (8.6, 11.6), (1.6, 11.6)])                       # spring seat
    P("plastic", [(1.6, L-25.6), (5, L-25.6), (5.2, L-22.4), (6.6, L-22.2), (6.6, L-9.2), (7.1, L-9), (7.1, L-8)])   # body
    for i in range(0 if LITE else 9): P("plastic", [(6.6, L-21.6+i*1.1), (7.0, L-21.2+i*1.1), (6.6, L-20.8+i*1.1)])
    P("alloy", [(6.8, L-15.6), (8.7, L-15.6), (8.9, L-15.2), (8.9, L-13), (8.7, L-12.6), (6.8, L-12.6)], 40)        # spring adjuster
    c = [((7.7 if i % 2 else 7.2)*math.cos(math.radians(12*i)), (7.7 if i % 2 else 7.2)*math.sin(math.radians(12*i))) for i in range(30)]
    if LITE: c = circ(0, 0, 7.5, 24)
    prism("plastic", c, [], L-9, L-4.6, m); P("plastic", [(0, L-3.4), (4, L-3.4), (7.0, L-4.6)])
    prism("plastic", arc(0, 0, 4.1, 0, 180) + [(-4.1, -5), (4.1, -5)], [circ(0, 0, 2.4)], -2.4, 2.4, T(*t) @ (m.to_3x3().to_4x4()) @ Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1))))
    ball("steel", t, 2.75); n = 5.2; N = 52 if CAR else 110; z0, z1 = 12.2, L-16.2; pts = []
    if TABLE: return P(spring, [(7.8, z0-.5), (7.8, z1)], 24)
    for i in range(N+1):
        a = 2*math.pi*n*i/N; f = min(1, max(0, (i/N*n-.75)/(n-1.5))); pts.append(m @ Vector((7.5*math.cos(a), 7.5*math.sin(a), z0+(z1-z0)*f + .5*math.sin(0))))
    sweep(spring, pts, .68, 4 if CAR else 7)
def shocks():
    for s, x in ((1, 300.5-152.9), (-1, 5.6-152.9)):
        ty = 33.6 if s > 0 else 35.6; top = (x, ty, 41.0); low = (301.3-152.9, 53.2, 3) if s > 0 else (-140.7-8.2, 60, 3); both(shock, top, low, "spring_front" if s > 0 else "spring_rear")
        face = 310.7-152.9 if s > 0 else -4.3-152.9; group("shock_towers")
        for y in (ty, -ty): screw((face, y, 41), (-s, 0, 0), 9); cyl("plastic", (face-s*3, y, 41), (x+s*2.4, y, 41), 2.6, 12)

# ---------------------------------------------------------------- steering
POST = 227.3-152.9
def bell():
    lathe("plastic", [(2.2, 21), (4, 21), (5.6, 20.4), (5.6, 13.4), (4, 13), (2.2, 13)], T(POST, 12.0, 0), 24)
    tube("steel", (POST, 12, 20.6), (POST, 12, 21.2), 4, 2, 20); hexbar("dark_steel", (POST, 12, 2.4), (POST, 12, 13), 5.5); screw((POST, 12, 21.2), (0, 0, -1), 6)
    prism("plastic", arc(POST, 12, 4.4, 60, 300) + arc(POST+21.9, 12, 3.3, -90, 90), [circ(POST+21.9, 12, 1.5, 10)], 13.2, 17)
def steering():
    group("steering"); both(bell); group("SteerLink")
    m = T(POST+21.9, 0, 0); traced("carbon", "link", 17.4, 19.9, m)
    for y in (12.05, -12.05): screw((POST+21.9, y, 19.9), (0, 0, -1), 8)
    hs = sorted(PARTS["link"]["h"], key=lambda h: max(p[0] for p in h) - min(p[0] for p in h))[:3]; c = [(sum(p[0] for p in h)/len(h), sum(p[1] for p in h)/len(h)) for h in hs]
    c.sort(); (dx, dy), t1, t2 = c[0], *sorted(c[1:], key=lambda p: p[1])
    stud((POST+21.9+dx, dy, 19.9), (POST+21.9+dx, dy, 25.6)); draglink = Vector((POST+21.9+dx, dy, 25.6))
    inner = []
    for a, b in (t1, t2): p = (POST+21.9+a, b); nut((*p, 19.9), (0, 0, 1)); stud((*p, 17.4), (*p, 13)); inner.append(Vector((*p, 13)))
    # servo and its carbon mount
    group("servo"); traced("carbon", "servo", 0.2, 2.4)
    for y in (52.5, 4.4): prism("plastic", [(-3, 2.4), (3, 2.4), (3, 14.5)] + arc(0, 14.5, 3, 0, 180) + [(-3, 14.5)], [circ(0, 14.5, 1.5, 10)], -2.6, 2.6, T(205.7-152.9, y, 0) @ YZ); screw((205.7-152.9+5.2, y, 14.5), (-1, 0, 0), 7)
    X = 205.7-152.9; box("case", X-15, X+15, 8.4, 48.6, 3, 23, .8); box("case", X+2.8, X+5.2, 1.6, 55.4, 3.6, 22.4, .6)
    X += 8; sy = 38.4; cyl("case", (X+7, sy, 13), (X+9, sy, 13), 6, 24); cyl("plastic", (X+9, sy, 13), (X+14, sy, 13), 4.6, 24)
    prism("plastic", arc(sy, 13, 4.4, 180, 360) + arc(sy, 30, 4.6, 0, 180), [circ(sy+a, 30+b, 1.35, 10) for a, b in ((0, 0), (2.8, 1.4), (-2.8, 1.4), (1.8, -2.9), (-1.8, -2.9))], X+11, X+14.6, YZ)
    screw((X+14.6, sy, 13), (-1, 0, 0), 5); hb = Vector((X+19, sy, 30)); stud((X+14.6, sy, 30), hb); group("SteerLink"); rod(hb, draglink, 9.5, 9.5)
    for s, i in ((1, inner[1]), (-1, inner[0])): rod(i, Vector((HUB_BALLS[True].x, s*HUB_BALLS[True].y, HUB_BALLS[True].z)), 13, 13)
    group("rear_links")
    for s in (1, -1): p = Vector((50.6-152.9, s*12.4, 15.6)); stud((42.2-152.9, s*12.4, 15.6), p); rod(p, Vector((HUB_BALLS[False].x, s*HUB_BALLS[False].y, HUB_BALLS[False].z)), 14, 14)
HUB_BALLS = {}
for fr in (True, False):
    x = AXLE if fr else -AXLE; M = T(x, KING_F if fr else KING_R, AXLE_Z) @ R(0 if fr else 2.4, 'Z') @ R(1.5 if fr else 1.2, 'X')
    HUB_BALLS[fr] = M @ (Vector((-9.2-19.5, 2.8-9.61, -6.3)) if fr else Vector((9.2+13.25, 2.8-10.25, -2.8)))

# ---------------------------------------------------------------- motor, electronics
def power():
    group("motor_mount"); mx, mz = MOTOR0 if FWD else MOTOR; lx, lz = LAY0 if FWD else LAY; y = .6
    o = [(mx-24, 0), (mx+46, 0), (mx+46, 6.5), (mx+41, 8), (lx+8.4, 13)] + arc(lx, lz, 6.4, -20, 175, 8) + [(mx+20.4, 13.5)] + arc(mx, mz, 20.4, -20, -188, 12) + [(mx-20.6, 29.05), (mx-27.4, 29.05), (mx-27.6, 20), (mx-25, 11)]
    hs = [arc(mx-9.5, 3.6, 1.5, 90, 270, 4) + arc(mx-3.5, 3.6, 1.5, -90, 90, 4), arc(mx+4, 3.6, 1.5, 90, 270, 4) + arc(mx+10, 3.6, 1.5, -90, 90, 4), circ(mx+36, 6, 0.1, 3)]
    prism("alloy", o, hs[:2], -y-4.4, -y, XZ)
    # layshaft strut
    a, b, c = (lx, lz), (lx-9, 5), (lx+12.5, 5); y2 = 8.6
    prism("alloy", arc(*a, 4.6, 20, 160, 6) + arc(*b, 4.6, 160, 270, 5) + arc(*c, 4.6, 270, 380, 5), [[(lx, lz-7.4), (lx-5, 7.4), (lx+7, 7.4)][::-1]], -y2-3.4, -y2, XZ)
    for p in (b, c): cyl("alloy", (p[0], y+4, p[1]), (p[0], y2, p[1]), 3, 14); screw((p[0], y2+3.4, p[1]), (0, -1, 0), 8)
    cyl("steel", (lx, y, lz), (lx, y2, lz), 2.4, 14); screw((lx, y2+3.4, lz), (0, -1, 0), 6)
    group("motor")
    with at(T(mx, 12.4, mz)):
        lathe("case", [(3.4, -.1), (15, -.1), (17.4, .8), (17.9, 2.4), (17.9, 11), (17.5, 11.4)], R(-90, 'X'), 40)
        lathe("can", [(17.6, 11.4), (17.6, 34)], R(-90, 'X'), 40); lathe("case", [(17.9, 34), (17.9, 42.4), (15.5, 44.4), (6.2, 44.4), (6.2, 45.8), (0, 45.8)], R(-90, 'X'), 40)
        cyl("steel", (0, -27, 0), (0, 0, 0), 1.6, 12)
        for i in (0, 1, 2):
            with at(R(-38+38*i-20, 'Y')): box("steel", -3, 3, 45, 49, 11, 12.2)
        box("case", -9, 9, 9, 31, 16.4, 18.8, 1.5)
        r, n = 9.3, 36; c = []
        for i in range(n):
            q = 2*math.pi*i/n; p = 2*math.pi/n
            for da, rr in ((-.27, r-1.1), (-.1, r), (.1, r), (.27, r-1.1)): c.append((rr*math.cos(q+da*p), rr*math.sin(q+da*p)))
        prism("steel", c, [circ(0, 0, 1.6, 12)], 22.2, 26.4, XZ); cyl("steel", (0, -22.2, 0), (0, -17, 0), 4.2, 18)
    group("esc"); x0, x1, y0, y1 = 157.5-152.9, 188.5-152.9, 15.5, 42.5
    box("case", x0, x1, y0-.5, y1, .4, 17, 1.4); fx, fy = (x0+x1)/2, (y0+y1)/2
    prism("case", [(fx-12.5, fy-12.5), (fx+12.5, fy-12.5), (fx+12.5, fy+12.5), (fx-12.5, fy+12.5)], [circ(fx, fy, 11.4, 30)], 17, 27)
    cyl("case", (fx, fy, 17.4), (fx, fy, 26), 4.6, 20)
    for i in range(7):
        with at(T(fx, fy, 21.6) @ R(360*i/7, 'Z') @ R(32, 'X')): box("case", 4, 11, -2.6, 2.6, -.35, .35)
def receiver():
    group("receiver"); box("case", 62-152.9, 92-152.9, 22, 43, .4, 11.5, 1); box("label", 65-152.9, 89-152.9, 25, 40, 11.5, 11.6)
    p = (58-152.9, 24); cyl("plastic", (*p, 0), (*p, 5), 3.2, 16); cyl("plastic", (*p, 5), (*p, 26), 1.35, 12)
BATT = 20 if FWD else 0      # further forward, for grip
def lipo():
    group("battery"); x0, x1, y0, y1 = 100.4-152.9+BATT, 196.6-152.9+BATT, -61, -14.6
    box("battery", x0, x1, y0, y1, .3, 23, 2.2); box("label", x0+26, x1-36, y0+5, y1-5, 23, 23.08)
    for y in (-53, -45.5, -30, -22.5): cyl("steel", (x1-6, y, 22.9), (x1-6, y, 23.15), 2.1, 18)
    group("battery_mounts")
    for x in (x0+14, x1-24):
        for z0, z1, ya, yb in ((23.05, 23.7, y0-.7, y1+.7), (0, 23.1, y0-.7, y0), (0, 23.1, y1, y1+.7)): box("strap", x-6, x+6, ya, yb, z0, z1)
    for x in (118-152.9+BATT, 185-152.9+BATT): box("plastic", x-10.5, x+10.5, -14.3, -7.4, 0, 4.4, .8); cyl("label", (x, -10.8, 4.4), (x, -10.8, 4.5), 1.5, 10)

# ---------------------------------------------------------------- bumper, body posts
def post(x, y, z0, z1):
    cyl("plastic", (x, y, z0), (x, y, z1), 2.95, 18); n = 0 if LITE else int((z1-z0-6)/4.2)
    for i in range(n): cyl("dark_steel", (x+2.7, y, z1-4-4.2*i), (x+3.0, y, z1-4-4.2*i), .75, 8)
    h = z1-9; prism("plastic", arc(x, y+2.6, 5.4, 0, 180) + arc(x, y-2.6, 5.4, 180, 360), [arc(x, y+2.2, 3.3, 0, 180, 6) + arc(x, y-2.2, 3.3, 180, 360, 6)], h, h+1.7)
REAR_POST = 66
def bumper():
    group("bumper"); bx = 332.4-152.9; m = T(bx, 0, 0); traced("foam", "foam", 2, 14.2, m)
    brace = rounded(mirrored([(7, 26), (7, 42), (-7, 42), (-9, 24), (-20, 19)]), 4)
    prism("plastic", brace, [rounded([(-10, -8), (1, -8), (1, 8), (-10, 8)], 3)] + [rounded([(-5, s*13), (1, s*13), (1, s*27), (-3, s*27)][::s], 2) for s in (1, -1)], 14.8, 18.2, m)
    traced("carbon", "strap", 0, 2, T(bx-14.9, 0, 18.6)); pl = rounded(mirrored([(12, 30), (4, 52), (-6, 46), (-10, 19), (-19, 18)]), 5)
    prism("plastic", pl, [], 0.1, 2, m)
    for y in (13.0, -13.0): cyl("plastic", (bx-14.9, y, 0), (bx-14.9, y, 18.6), 3.4, 18); screw((bx-14.9, y, 20.6), (0, 0, -1), 10)
    group("body_posts")
    if FWD: return frontie_posts(bx)
    for y in (35, -35):
        cyl("plastic", (bx, y, 18.2), (bx, y, 28.5), 4.8, 24, 4.4); box("plastic", bx-7.4, bx-2, y-2.6, y+2.6, 18.2, 27.5); post(bx, y, 28, 54 if not CAR else 50.5)
        # the rear ones stand on brackets behind the tower
        x, q = -166.5, y*24/35; box("plastic", x-3.6, -157.2, q-4.5, q+4.5, 30, 37, 1.2); post(x, q, 34, 73.5 if not CAR else REAR_POST)
def frontie_posts(bx):
    """two up to the bonnet, and two straight back to the bumper, as the shell's clips are"""
    for s in (1, -1):
        x, y = 177.8, s*32; box("plastic", x-7, x+6, y-6, y+6, 18.2, 24, 1.5); cyl("plastic", (x, y, 24), (x, y, 72), 2.95, 18)
        a, b = (-157, s*13, 26), (-168, s*54, 44); cyl("plastic", a, b, 3.2, 12); ball("plastic", b, 4.4)
        cyl("plastic", (-164, s*54, 44), (-187, s*54, 44), 2.95, 18); cyl("plastic", (-157, s*13, 26), (-150, s*13, 26), 3.2, 12)
    cyl("plastic", (-168, 54, 44), (-168, -54, 44), 2.6, 12)
def antiroll():
    group("antiroll_bars")
    for s, cx, r in ((1, 314.5-152.9, .6), (-1, -8-152.9, .65)):
        ax = 293.1-152.9+4 if s > 0 else -140.7-4; pts = [(cx, y, 9.4) for y in (-20, 20)]
        P = [(ax-s*1, -46, 9.8), (cx-s*3, -26, 9.6), (cx, -21, 9.4), (cx, 21, 9.4), (cx-s*3, 26, 9.6), (ax-s*1, 46, 9.8)]; sweep("steel", P, r, 8)
        for y in (46, -46): cyl("plastic", (ax-s*1, y, 8.4), (ax-s*1, y, 11.4), 2.1, 12)

chassis(); gearbox(); tower_mounts(); mounts()
both(front_corner); both(rear_corner); both(upper_arm, BULK_R); both(upper_arm, BULK_F)
both(corner, True); both(corner, False); shocks(); steering(); lipo(); receiver()
with at(TURN): power()
bumper(); antiroll()
if TABLE:
    group("stand"); box("foam", -75, 75, -36, 36, -PLATE-STAND, -PLATE-STAND+8); box("foam", -55, 55, -24, 24, -PLATE-STAND+8, -PLATE)

# ---------------------------------------------------------------- make the objects
root = bpy.data.objects.new("4wd_tc", None); scene.collection.objects.link(root)
tris = {}
if LITE:
    # the game's: one mesh a node, colours on the corners, two materials
    # (painted and metal) or, on the table, one
    GLOSSY = ("steel", "alloy", "can", "dark_steel"); LIFT = {"carbon": (.028, .028, .03), "plastic": (.02, .02, .022), "case": (.026, .026, .029), "rubber": (.018, .018, .018)}
    mat("tc_paint", (1, 1, 1), .5); mat("tc_metal", (1, 1, 1), .35, .85); nodes = {}
    for (g, m), p in GROUPS.items():
        if CAR and g == "wheels": continue
        nodes.setdefault(g if CAR and (g.startswith("Hub") or g == "SteerLink") else "Chassis", []).append((m, p))
    # faces buried in other parts, never seen from outside, are left out
    from mathutils.bvhtree import BVHTree
    av, af = [], []
    for ps in nodes.values():
        for m, p in ps: o = len(av); av += p.v; af += [[o+i for i in f] for f in p.f]
    tree = BVHTree.FromPolygons(av, af); DIRS = []
    for i in range(64):   # spread evenly over a ball; the table's is never seen from below
        z = 1-2*(i+.5)/64; a = i*2.399963; q = math.sqrt(1-z*z); d = Vector((q*math.cos(a), q*math.sin(a), z))
        if CAR or z > -.05: DIRS.append(d)
    def seen(c):
        n = geometry.normal(c) if len(c) > 2 else Vector(); mid = sum(c, Vector())/len(c)
        if n.length < .5: return False
        hits = total = 0
        for q in [mid] + [mid.lerp(w, .8) for w in (c if len(c) < 5 else c[::max(1, len(c)//4)])]:
            for d in DIRS:
                if d.dot(n) > .05:
                    total += 1; hits += tree.ray_cast(q + n*.02, d)[0] is None
                    if CAR and hits: return True
        return hits > total*.05
    for g, ps in nodes.items():
        for m, p in ps:
            p.f = [f for f in p.f if len(f) > 8 or seen([p.v[i] for i in f])]
        v, fs, cols, mi = [], [], [], []
        for m, p in ps:
            o = len(v); v += [((q.x+SHIFT)*.001, q.y*.001, (q.z-GROUND)*.001) for q in p.v]; fs += [[o+i for i in f] for f in p.f]
            col = LIFT.get(m, tuple(MATS[m].diffuse_color)[:3]); cols += [col]*len(p.f); mi += [int(CAR and m in GLOSSY)]*len(p.f)
        me = bpy.data.meshes.new(g); me.from_pydata(v, [], fs); me.materials.append(MATS["tc_paint"])
        if CAR: me.materials.append(MATS["tc_metal"])
        me.polygons.foreach_set("material_index", mi); ca = me.color_attributes.new("Color", 'FLOAT_COLOR', 'CORNER')
        for pl, col in zip(me.polygons, cols):
            for k in pl.loop_indices: ca.data[k].color = (*col, 1)
        import bmesh; b = bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-6)
        bmesh.ops.dissolve_degenerate(b, edges=b.edges, dist=1e-6); b.to_mesh(me); b.free()
        me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(50)); o = bpy.data.objects.new(g, me); scene.collection.objects.link(o); o.parent = root
        me.calc_loop_triangles(); tris[g] = len(me.loop_triangles)
    by = {}
    for (g, m), p in GROUPS.items(): by[g] = by.get(g, 0)+sum(len(f)-2 for f in p.f)
    print("TRI BY GROUP", sorted(by.items(), key=lambda t: -t[1])[:30])
for (g, m), p in ({} if LITE else GROUPS).items():
    me = bpy.data.meshes.new(g+"_"+m); me.from_pydata([((v.x+SHIFT)*.001, v.y*.001, (v.z-GROUND)*.001) for v in p.v], [], p.f)
    me.materials.append(MATS[m]); me.validate(); me.update()
    import bmesh; b = bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-6); b.to_mesh(me); b.free(); me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(32))
    o = bpy.data.objects.new(g+"_"+m, me); scene.collection.objects.link(o); o.parent = root
    tris[g] = tris.get(g, 0) + sum(len(f)-2 for f in p.f)
print("BELTS (length mm, teeth):", BELTS); print("TRIANGLES", sum(tris.values()), sorted(tris.items(), key=lambda t: -t[1])[:12])
xs = [v for p in GROUPS.values() for v in p.v]; print("SIZE", [round(max(v[i] for v in xs)-min(v[i] for v in xs), 1) for i in range(3)])

if "glb" in ARGS:
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "frontie_chassis.glb" if FWD else "4wd_tc.glb" if not LITE else "4wd_tc_%s.glb" % LEVEL), export_format='GLB', export_apply=True,
        **(dict(export_vertex_color='ACTIVE', export_all_vertex_colors=False) if LITE else {}))
if "render" in ARGS:
    w = bpy.data.worlds.new("w"); scene.world = w; w.node_tree.nodes["Background"].inputs[0].default_value = (1, 1, 1, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .55
    bpy.ops.mesh.primitive_plane_add(size=6); fl = bpy.context.object; mat("floor", (.8, .8, .8), .6); fl.data.materials.append(MATS["floor"])
    for loc, e, s in (((.5, -.6, .9), 14, .7), ((-.7, .5, .8), 9, .8), ((.2, .9, .5), 6, .5)):
        l = bpy.data.lights.new("a", 'AREA'); l.energy = e; l.size = s; o = bpy.data.objects.new("a", l); o.location = loc; o.rotation_euler = (Vector((0, 0, 0))-Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); scene.collection.objects.link(o)
    c = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", c); scene.collection.objects.link(co); scene.camera = co
    scene.render.engine = 'CYCLES'
    for n in ("tc_paint", "tc_metal") if LITE else ():
        t = MATS[n].node_tree; a = t.nodes.new("ShaderNodeVertexColor"); a.layer_name = "Color"; t.links.new(a.outputs[0], t.nodes["Principled BSDF"].inputs["Base Color"])
    scene.cycles.samples = 48; scene.cycles.use_denoising = True; scene.view_settings.view_transform = 'AgX'; scene.view_settings.exposure = -.25
    try:
        pr = bpy.context.preferences.addons['cycles'].preferences
        for k in ('OPTIX', 'CUDA', 'HIP', 'ONEAPI'):
            try: pr.compute_device_type = k; pr.get_devices()
            except Exception: continue
            if any(d.type == k for d in pr.devices):
                for d in pr.devices: d.use = d.type == k
                scene.cycles.device = 'GPU'; print("rendering on", k); break
    except Exception as ex: print("CPU render", ex)
    scene.render.resolution_x, scene.render.resolution_y = 1500, 900
    wheels = [o for o in scene.objects if o.name.startswith("wheels")]
    for name, pos, tgt, lens, show in (("cover", (.62, .43, .2), (.02, 0, .025), 60, 1), ("open", (.36, -.42, .4), (.0, 0, .02), 50, 0), ("rear", (-.5, .4, .3), (0, 0, .02), 55, 1), ("top", (.0001, 0, 1.0), (0, 0, .0), 82, 0), ("front_close", (.36, .22, .16), (.12, .01, .03), 60, 0), ("mid_close", (.06, .34, .2), (-.01, 0, .02), 60, 0)):
        if len([a for a in ARGS if a.startswith("view=")]) and "view="+name not in ARGS: continue
        for o in wheels: o.hide_render = not show
        co.location = pos; d = Vector(tgt)-Vector(pos); co.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler(); c.lens = lens
        scene.render.filepath = os.path.join(OUT, ("r_" if not LITE else "r_"+LEVEL+"_")+name+".png"); bpy.ops.render.render(write_still=True)

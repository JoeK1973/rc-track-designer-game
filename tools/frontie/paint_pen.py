"""The frontie's "Pen lines" livery: white, with red and orange lines and black edging
drawn on by hand, from Joe's photos of a real one (its stickers left off).

    python tools/frontie/paint_pen.py <folder with position.npy and ao.npy> <out.jpg>

The sheet and its maps: see paint_frontie.py. The lights are paint_shell2.py's.
Needs numpy, scipy, shapely, opencv and pillow.
"""
import os, sys
import numpy as np, cv2
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, "../mtc")]
import paint_frontie as pf
import paint_shell2 as lights
from scipy.interpolate import PchipInterpolator
X, Y, Z, AX, IN = pf.X, pf.Y, pf.Z, pf.AX, pf.IN; soft, over, C = pf.soft, pf.over, lights.C
WHITE, RED, ORANGE, BLACK = C("f3f4f5"), C("d3031f"), C("f96400"), C("16171b")
rng = np.random.default_rng(11)
SIDES = pf.SIDE & (AX > .09); ROOF = IN["top"] & (Z > .2); BONNET = (IN["top"] | IN["front"]) & (Y < -.2) & (Z > .125); NOSE = IN["front"] & (Y < -.3); TAIL = IN["back"] & (Y > .33)


def pen(c, colour, a, b, pts, where, w=.0021, wobble=.0009):
    """one stroke of a marker through some points: a little unsteady, thinner at its ends"""
    p = np.array(pts, float); d = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]; n = max(12, int(d[-1]/.004)); t = np.linspace(0, d[-1], n)
    q = np.c_[PchipInterpolator(d, p[:, 0])(t), PchipInterpolator(d, p[:, 1])(t)]; k = max(3, n//7); knots = np.linspace(0, 1, k); u = t/d[-1]
    along = np.gradient(q, axis=0); along /= np.linalg.norm(along, axis=1)[:, None]; across = np.c_[-along[:, 1], along[:, 0]]
    q = q+across*PchipInterpolator(knots, rng.normal(0, wobble, k))(u)[:, None]; h = w*(.45+.55*np.clip(np.minimum(u, 1-u)*d[-1]/.012, 0, 1)**.6)*PchipInterpolator(knots, rng.uniform(.82, 1.18, k))(u)
    return over(c, colour, pf.poly(a, b, np.r_[q+across*h[:, None], (q-across*h[:, None])[::-1]], where))


def ring(pts, out):
    """a window's outline, a little way outside it, as points to draw through"""
    import shapely
    g = shapely.Polygon(pts).buffer(out, join_style="round"); return np.array(g.exterior.coords)


def paint():
    c = np.ones((pf.N, pf.N, 3), np.float32)*np.array(WHITE, np.float32); S, F, T = pf.S, pf.F, pf.T
    side = lambda c, col, pts, **k: pen(c, col, Y, Z, [S(*p) for p in pts], SIDES, **k)
    roof = lambda c, col, pts, **k: pen(c, col, Y, X, pts, ROOF, **k)
    nose = lambda c, col, pts, **k: pen(c, col, AX, Z, [F(*p) for p in pts], NOSE, **k)
    tail = lambda c, col, pts, **k: pen(c, col, X, Z, pts, TAIL, **k)
    # the louvres on the bonnet, only their shadows
    for i in range(5):
        y = -.318+.0165*i; m = np.clip((.017-.0012*abs(i-2)*2-np.abs(AX-.158+.002*i))/.002, 0, 1)*(IN["top"] & (Z > .13)); c = over(c, C("aeb3ba"), m*np.exp(-((Y-y-(AX-.150)*.35)/.0032)**2)*.8)
    # windows, each edged in black
    windows = [[(541, 191), (541, 157), (622, 114), (702, 89), (792, 74), (868, 69), (845, 162), (700, 178)], [(912, 158), (915, 71), (1000, 77), (1055, 90), (1089, 102), (1088, 138), (1000, 146)]]
    c = over(c, (.045, .052, .062), pf.glass)
    for w in windows: c = pen(c, BLACK, Y, Z, ring([S(*p) for p in w], .0042), SIDES, w=.0016, wobble=.0007)
    for w in ([(418, 162), (705, 186), (690, 280), (684, 405)], [(1153, 192), (1285, 185), (1300, 215), (1325, 285), (1345, 360), (1347, 405)]):
        o = [T(*p) for p in w]; o = o+[(y, -x) for y, x in o[::-1]]; o = o if w[0][0] < 1000 else o+[T(1153, 405)]
        c = pen(c, BLACK, Y, X, ring(o, .0045), IN["top"] & (Z > .17), w=.0016, wobble=.0007)
    # along under the windows, in two goes, and the sills
    c = side(c, RED, [(536, 214), (640, 205), (760, 193), (868, 178)], w=.0032); c = side(c, RED, [(846, 188), (960, 176), (1060, 164), (1136, 148)], w=.0032)
    c = side(c, ORANGE, [(612, 197), (740, 184), (850, 170)]); c = side(c, ORANGE, [(884, 171), (1000, 158), (1112, 142)])
    c = side(c, RED, [(1146, 178), (1186, 158)], w=.0024); c = side(c, ORANGE, [(1158, 184), (1184, 171)], w=.0015)
    c = side(c, RED, [(560, 362), (760, 356), (1010, 352)], w=.0018); c = side(c, ORANGE, [(600, 372), (700, 368)], w=.0015); c = side(c, ORANGE, [(820, 364), (960, 360)], w=.0015)
    c = side(c, BLACK, [(532, 392), (800, 390), (1090, 386)], w=.0015)
    # quick flicks behind the front wheel and ahead of the back one
    for i, (x0, x1) in enumerate(((524, 612), (520, 580), (526, 634), (522, 590), (528, 616), (524, 572))): c = side(c, (RED, ORANGE)[i % 3 == 1], [(x0, 262+13*i), (x1, 257+13*i)], w=.0016)
    for i, (x0, x1) in enumerate(((1030, 1088), (1000, 1084), (1036, 1092), (1010, 1080), (1044, 1090))): c = side(c, (RED, ORANGE)[i % 3 == 2], [(x0, 268+13*i), (x1, 261+13*i)], w=.0016)
    c = side(c, BLACK, [(778, 236), (806, 240), (842, 232)], w=.0014); c = side(c, ORANGE, [(784, 214), (836, 209)], w=.0014)
    # the wheel arches
    arc = lambda px, r, a, b: [(px+r*np.cos(t), 354-r*np.sin(t)) for t in np.radians(np.linspace(a, b, 9))]
    c = side(c, BLACK, arc(362, 143, 172, 12), w=.0015); c = side(c, BLACK, arc(1238, 143, 168, 10), w=.0015)
    c = side(c, RED, arc(362, 158, 158, 62), w=.0025); c = side(c, ORANGE, arc(362, 173, 128, 70), w=.0018)
    wings = IN["top"] & (Y < -.12) & (Z > .10) & (AX > .16)                              # (the arches' tops are on the top view)
    c = pen(c, RED, Y, AX, [(-.385, .200), (-.330, .217), (-.260, .226), (-.185, .224)], wings, w=.0026); c = pen(c, ORANGE, Y, AX, [(-.325, .203), (-.260, .211), (-.200, .210)], wings, w=.0019)
    # the roof: two lines down each side, one across the front with flicks behind it, and the number
    for s in (1, -1):
        c = roof(c, RED, [(-.022, s*.134), (.10, s*.133), (.262, s*.127)], w=.0030); c = roof(c, ORANGE, [(-.004, s*.119), (.10, s*.117), (.235, s*.113)], w=.0019)
    c = pen(c, RED, X, Y, [(-.136, -.024), (-.07, -.033), (0, -.036), (.07, -.033), (.136, -.024)], ROOF, w=.0026)
    for i, (x, l) in enumerate(((-.052, .012), (-.036, .046), (-.027, .030), (-.016, .064), (-.007, .038), (.004, .052), (.013, .022), (.022, .040), (.046, .010))): c = roof(c, (RED, ORANGE)[i % 2], [(-.030, x), (-.030+l, x-.10*l)], w=.0016)
    c = roof(c, RED, [(.205, .068), (.262, .072)], w=.0016); c = roof(c, ORANGE, [(.236, .058), (.262, .060)], w=.0016)
    n = lambda c, p, q: pen(c, RED, X, Y, [(-.056+.93*u-.37*v, .205+.37*u+.93*v) for u, v in (p, q)], ROOF, w=.0019, wobble=.0005)
    for p, q in (((-.030, -.018), (-.024, .018)), ((-.014, -.018), (-.008, .018)), ((-.038, -.007), (-.002, -.005)), ((-.036, .007), (.001, .009)), ((.018, -.016), (.023, .017)), ((.037, -.016), (.042, .017))): c = n(c, p, q)
    # the bonnet: under the windscreen, and flicks up from the grille
    c = pen(c, RED, X, Y, [(-.150, -.243), (-.09, -.258), (0, -.265), (.09, -.258), (.150, -.243)], BONNET, w=.0022); c = pen(c, ORANGE, X, Y, [(-.02, -.274), (.05, -.272), (.105, -.264)], BONNET, w=.0019)
    for s in (1, -1):
        for i, (x, l) in enumerate(((.050, .030), (.057, .058), (.063, .040), (.070, .082), (.077, .046), (.084, .026))): c = pen(c, (RED, ORANGE)[i % 2], Y, X, [(-.440, s*x), (-.392+l, s*(x+.12*l))], BONNET, w=.0015)
    # the nose: along the top of the grille and lights, and round the splitter
    c = nose(c, RED, [(212, 444), (330, 470), (446, 491), (560, 500), (752, 506)], w=.0024, wobble=.0004); c = nose(c, ORANGE, [(500, 484), (610, 490)], w=.0016)
    c = nose(c, ORANGE, [(300, 722), (450, 746)], w=.0017); c = nose(c, ORANGE, [(560, 712), (690, 716)], w=.0017)
    low = (IN["front"] | pf.SIDE) & (Y < -.36); c = over(c, RED, soft(.0022-np.abs(Z-.0475-.0012*np.sin(X*60)))*low); c = over(c, BLACK, soft(.0012-np.abs(Z-.0545))*low)
    # the back: round where the badge was, the bumper, and black along the creases
    c = tail(c, BLACK, [(-.112, .2060), (0, .2005), (.112, .2060)], w=.0015); c = tail(c, BLACK, [(-.090, .2110), (-.03, .2060), (.04, .2080), (.085, .2115)], w=.0013)
    c = tail(c, BLACK, [(.098, .1800), (0, .1765), (-.098, .1800)], w=.0015); c = tail(c, RED, [(.088, .1745), (0, .1705), (-.092, .1745)], w=.0018); c = tail(c, ORANGE, [(.072, .1680), (-.076, .1685)], w=.0018); c = tail(c, RED, [(.092, .1830), (.074, .1815)], w=.0026)
    c = tail(c, ORANGE, [(.072, .1575), (-.076, .1580)], w=.0018); c = tail(c, RED, [(.096, .1560), (.05, .1535), (-.082, .1510)], w=.0034)
    c = tail(c, BLACK, [(.125, .1440), (0, .1400), (-.125, .1440)], w=.0014)
    c = tail(c, RED, [(.082, .1230), (0, .1215), (-.112, .1245)], w=.0024); c = tail(c, ORANGE, [(.075, .1290), (.040, .1275)], w=.0017); c = tail(c, ORANGE, [(.100, .1140), (0, .1120), (-.080, .1135)], w=.0016); c = tail(c, RED, [(.142, .1240), (.128, .1230)], w=.0022); c = tail(c, RED, [(-.130, .1235), (-.144, .1245)], w=.0022)
    # what isn't pen: the wing, as on the frontie's others, the grilles and the lights
    c = over(c, pf.DARK, pf.WINGS.astype(np.float32)); c = over(c, C("08090a"), pf.grille)
    c = lights.tails(lights.lamps(c)); return np.clip(c*pf.shading()[..., None], 0, 1)


if __name__ == "__main__":
    img = paint(); cv2.imwrite(sys.argv[2], (img[..., ::-1]*255+.5).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92]); print(sys.argv[2])

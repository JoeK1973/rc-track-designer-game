"""The MTC's second shell's own paint job: metallic teal with orange splashes, drawn
from Joe's photos of a real one (his car's name, badges and number left off).

    python tools/mtc/paint_shell2.py <folder with position.npy and ao.npy> <out.jpg>

The sheet and its maps are the frontie's: see tools/frontie/paint_frontie.py.
Needs numpy, scipy, opencv and pillow.
"""
import os, sys
import numpy as np, cv2
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../frontie"))
import paint_frontie as pf
X, Y, Z, AX, IN, N = pf.X, pf.Y, pf.Z, pf.AX, pf.IN, pf.N; soft, over = pf.soft, pf.over
C = lambda h: tuple(int(h[i:i+2], 16)/255 for i in (0, 2, 4))
TEAL, INK, ORANGE, DEEP, YELLOW, WHITE = C("007f7a"), C("15191c"), C("f0552b"), C("d23c1c"), C("f4d03a"), C("fbfaf6")
PPU = N/pf.UNIT; rng = np.random.default_rng(7)


class Art:
    """a sticker, drawn big in its own units (x right, y up, about -1.4 to 1.4), then laid on the car"""
    def __init__(self, scale): self.k = 4*PPU*scale; self.r = 1.5; n = int(2*self.r*self.k); self.rgb = np.zeros((n, n, 3), np.float32); self.a = np.zeros((n, n), np.float32); self.scale = scale
    def px(self, p): p = np.asarray(p, float); return np.round(np.c_[(p[:, 0]+self.r)*self.k, (self.r-p[:, 1])*self.k]*16).astype(np.int32)
    def fill(self, p):
        m = np.zeros(self.a.shape, np.uint8); cv2.fillPoly(m, [self.px(p)], 255, cv2.LINE_AA, 4); return m.astype(np.float32)/255
    def put(self, m, colour): self.rgb = over(self.rgb, colour, m); self.a = self.a+(1-self.a)*m
    def fat(self, m, w):
        r = max(1, int(round(w*self.k))); return cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2*r+1, 2*r+1)))
    def onto(self, img, u, v, at, where, tilt=0., squash=1.):
        """u, v: where each spot of the sheet is; at: the sticker's middle"""
        n = self.a.shape[0]//4; rgba = cv2.resize(np.dstack([self.rgb*self.a[..., None], self.a]), (n, n), interpolation=cv2.INTER_AREA); c, s = np.cos(tilt), np.sin(tilt); a, b = (u-at[0])/self.scale, (v-at[1])/self.scale
        a, b = a*c+b*s, (-a*s+b*c)/squash; q = cv2.remap(rgba, ((a+self.r)/(2*self.r)*n-.5).astype(np.float32), ((self.r-b)/(2*self.r)*n-.5).astype(np.float32), cv2.INTER_LINEAR, borderValue=0)*where[..., None]
        return img*(1-q[..., 3:])+q[..., :3]


# the smear's brush strokes: from, to, how thick
SMEAR = [((-.95, .12), (.55, .42), .13), ((-.72, .24), (1.0, .58), .11), ((-.40, .36), (.44, .64), .06), ((-.80, .0), (1.10, .28), .15), ((-.84, -.12), (.98, .04), .13),
    ((-1.06, -.28), (.62, -.05), .13), ((-.94, -.60), (.36, -.26), .11), ((-.78, -.42), (.14, -.20), .13), ((-.60, -.52), (.04, -.50), .05)]


def lens(a, b, bow, w, n=24, full=.8):
    """a brush stroke from a to b, thick in the middle"""
    a, b = np.array(a, float), np.array(b, float); d = b-a; q = np.array([-d[1], d[0]]); t = np.linspace(0, 1, n)[:, None]; mid = a+d*t+q*bow*4*t*(1-t); h = q/np.linalg.norm(q)*w*(4*t*(1-t))**full; return np.r_[mid+h, (mid-h)[::-1]]
def dot(x, y, r, long=1., turn=0.):
    t = np.linspace(0, 2*np.pi, 40); p = np.c_[r*long*np.cos(t), r*np.sin(t)]; c, s = np.cos(turn), np.sin(turn); return p@np.array([[c, s], [-s, c]])+(x, y)


def smear(scale):
    a = Art(scale); shape = np.maximum.reduce([a.fill(lens(*q[:2], .035*(-1)**i, q[2], 60, .5)) for i, q in enumerate(SMEAR)])
    shape = np.clip((cv2.GaussianBlur(shape, (0, 0), .012*a.k)-.5)*8+.5, 0, 1); moved = lambda dx, dy: cv2.warpAffine(shape, np.float32([[1, 0, dx*a.k], [0, 1, -dy*a.k]]), shape.shape[::-1]); s = moved(.022, -.03)
    for q in (lens((-1.0, .50), (-.30, .46), .07, .012), lens((.55, .78), (1.12, .52), .16, .011), lens((-.6, -.72), (.12, -.68), -.06, .012), lens((.5, -.20), (1.12, -.16), -.10, .011), lens((-1.22, .16), (-1.14, -.36), -.16, .011)): a.put(a.fill(q), INK)
    for x0, y0, x1, y1, w, c in ((-.10, -.50, .12, -.92, .024, INK), (.10, -.42, .34, -.86, .030, ORANGE), (-.30, -.58, -.24, -.98, .022, YELLOW), (.30, -.28, .60, -.60, .020, INK), (-.46, -.60, -.52, -.86, .024, ORANGE)):
        q = np.r_[lens((x0, y0), (x1, y1), 0, w)]; end = dot(x1, y1, w*1.5)
        m = np.maximum(a.fill(q), a.fill(end)); a.put(a.fat(m, .010), INK); a.put(m, c)
    for x, y, r, c in ((-.62, .56, .045, YELLOW), (-.42, .68, .030, ORANGE), (-.22, .54, .036, YELLOW), (-.05, .74, .050, YELLOW), (.12, .60, .030, INK), (.20, .82, .038, ORANGE), (.66, .72, .032, YELLOW), (.86, .84, .024, INK), (1.20, .44, .030, ORANGE),
            (.46, -.42, .042, YELLOW), (.62, -.30, .030, ORANGE), (.74, -.44, .036, YELLOW), (.18, -.62, .034, YELLOW), (-.02, -.80, .036, ORANGE), (-.16, -.94, .046, YELLOW), (-.40, -.80, .030, INK), (-.70, -.78, .036, YELLOW), (-1.22, .02, .028, YELLOW), (.92, -.26, .026, INK), (-1.18, -.50, .034, ORANGE)):
        m = a.fill(dot(x, y, r, 1.35, rng.uniform(-.6, .9))); a.put(a.fat(m, .012), INK); a.put(m, c)
    a.put(a.fat(s, .022), INK); a.put(a.fat(shape, .020), INK); a.put(shape, ORANGE)
    # darker underneath, and the highlights
    low = np.clip(shape-moved(.02, .07), 0, 1); a.put(low*.75, DEEP)
    for q in (lens((-.74, .235), (-.06, .285), .05, .026), lens((-.92, .045), (-.50, .10), .03, .018), lens((.10, .385), (.30, .53), .05, .020), lens((.46, .405), (.86, .54), -.06, .020), lens((-.62, -.30), (-.02, -.02), .10, .026), lens((.84, .285), (1.0, .295), .03, .012), lens((-.86, -.255), (-.62, -.23), .04, .015)):
        a.put(a.fill(q)*shape, WHITE)
    for q in (lens((-.40, .10), (.34, .16), .05, .010), lens((-.52, -.36), (-.12, -.30), .05, .010), lens((.20, .02), (.70, .20), -.08, .010)): a.put(a.fill(q)*shape, INK)
    return a


def splat(scale, seed):
    """a round splat: a blob, arms with drops on their ends, and drops thrown clear"""
    g = np.random.default_rng(seed); a = Art(scale); m = a.fill(dot(0, 0, .44, 1.12, g.uniform(0, 3))); n = 17
    for i in range(n):
        t = 2*np.pi*(i+g.uniform(-.32, .32))/n; r = g.choice([.62, .74, .86, 1.0])*g.uniform(.92, 1.08); d, q = np.array([np.cos(t), np.sin(t)]), np.array([-np.sin(t), np.cos(t)]); w = g.uniform(.055, .10)
        m = np.maximum(m, a.fill([q*w*1.9+d*.36, q*w*.42+d*.60*r, q*w*.30+d*r, -q*w*.30+d*r, -q*w*.42+d*.60*r, -q*w*1.9+d*.36])); m = np.maximum(m, a.fill(dot(*(d*r), w*g.uniform(.55, .95), 1.3, t)))
        if g.random() < .75: m = np.maximum(m, a.fill(dot(*(d*(r+g.uniform(.12, .30))), g.uniform(.018, .045), 1.4, t)))
    s = .035*a.k; m = np.clip((cv2.GaussianBlur(m, (0, 0), s)-.42)*6, 0, 1); body = cv2.GaussianBlur(m, (0, 0), .11*a.k)
    a.put(m, C("ff9a2e")); a.put(m*np.clip((body-.50)*4, 0, 1), C("f4622c")); a.put(m*np.clip((body-.90)*8, 0, 1)*.6, C("e8502a"))
    for x, y in g.uniform(-.34, .34, (9, 2)): a.put(m*a.fill(dot(x, y, g.uniform(.02, .05), 1.5, g.uniform(0, 3))), C("ffb648"))
    return a


def paint():
    grain = rng.normal(0, 1, (N, N)).astype(np.float32); grain = .6*grain+1.6*cv2.GaussianBlur(grain, (0, 0), 1.); broad = cv2.resize(rng.normal(0, 1, (24, 24)).astype(np.float32), (N, N), interpolation=cv2.INTER_CUBIC)
    c = np.ones((N, N, 3), np.float32)*np.array(TEAL, np.float32); c = c*(1+.045*grain+.02*broad)[..., None]; c[..., 1] += .010*np.clip(grain, 0, 3)                                # (flakes)
    ridge = lambda d, w: np.exp(-(d/w)**2)
    # the louvres on the bonnet's corners, and the slot behind each front wheel
    top = IN["top"] & (Z > .13)
    for i in range(5):
        y = -.318+.0165*i; run = (AX-.150)*.35; half = .017-.0012*abs(i-2)*2; m = np.clip((half-np.abs(AX-.158+.002*i))/.002, 0, 1)*top; d = Y-y-run
        c = over(c, tuple(.30*v for v in TEAL), m*ridge(d, .0032)*.85); c = over(c, C("6fd0c6"), m*ridge(d-.0052, .0016)*.55)
    c = over(c, INK, soft(.0042-np.abs(Y+.171))*soft(.036-np.abs(Z-.134))*(AX > .12)*(IN["left"] | IN["right"]))
    # the splashes
    big, side = smear(.108), smear(.118)
    c = big.onto(c, X, Y, (-.004, -.318), (IN["top"] | IN["front"]) & (Y < -.20) & (Z > .125), .16)
    c = side.onto(c, Y, Z, (.180, .180), (AX > .10) & (Y > 0) & ~(IN["top"] & (Z > .215)), .72, .82)
    c = splat(.040, 3).onto(c, X, Y, (.137, -.262), IN["top"] & (Z > .15)); c = splat(.036, 11).onto(c, X, Y, (-.128, -.036), IN["top"] & (Z > .2)); c = splat(.052, 5).onto(c, X, Y, (.066, .236), IN["top"] & (Z > .2))
    # windows (their glass is its own, so this only shows round it), the black strip over the windscreen
    c = over(c, C("0a0b0d"), pf.top([(640, 100), (640, 440), (684, 440), (690, 280), (701, 215), (705, 182), (640, 176)])*(Y < .0))
    # grilles and lights
    c = over(c, C("08090a"), pf.grille);
    c = over(c, C("9aa3ab"), pf.front([(286, 676), (470, 682), (492, 700), (470, 712), (300, 694)])*.55)
    c = splat(.046, 21).onto(c, X, Z, (-.082, .092), IN["front"] & (Y < -.36))
    c = lamps(c); c = tails(c); return np.clip(c*np.where(IN["top"] & (Y > .29), np.maximum(pf.shading(), .86), pf.shading())[..., None]**.9, 0, 1)


def lamps(c):
    f = Y < -.30; at = lambda px, py: pf.F(px, py); lamp = pf.lamp; edge = np.clip(cv2.dilate(lamp, np.ones((7, 7), np.uint8))-lamp, 0, 1)*f
    c = over(c, C("0b0d12"), np.maximum(edge, lamp)); c = over(c, C("1c2f5c"), lamp*np.clip((Z-.128)*30, 0, 1)*.6)
    for (px, py), r in (((335, 505), .0105), ((392, 521), .0105)):
        x, z = at(px, py); d = np.hypot((AX-x)*.92, Z-z); m = lamp*f; c = over(c, C("c9d6e6"), m*soft(r-d)); c = over(c, C("15315f"), m*soft(r*.80-d)); c = over(c, C("8fb4e8"), m*soft(r*.50-d)); c = over(c, (1, 1, 1), m*soft(r*.24-np.hypot((AX-x-.002)*.92, Z-z-.002)))
    x, z = at(262, 482); c = over(c, C("f08a24"), lamp*np.clip(1-np.hypot(AX-x, (Z-z)*1.3)/.020, 0, 1)**.7); x, z = at(446, 541); return over(c, C("dfe7ef"), lamp*np.clip(1-np.hypot(AX-x, Z-z)/.012, 0, 1)*.8)


def tails(c):
    t = pf.tail; er = lambda n: cv2.erode(t, np.ones((n, n), np.uint8)); edge = cv2.dilate(t, np.ones((7, 7), np.uint8))
    c = over(c, C("0c0a0b"), edge*(Y > .33)); c = over(c, C("d4142a"), er(3)); c = over(c, C("ff5a62"), np.clip(er(7)-er(11), 0, 1)*.8); c = over(c, C("17090c"), er(19))
    stripe = np.clip((np.abs(np.mod((Z-.2*AX)/.011, 1)-.5)-.36)/.05, 0, 1); return over(c, C("b9c0c8"), er(27)*stripe*.6)


if __name__ == "__main__":
    img = paint(); cv2.imwrite(sys.argv[2], (img[..., ::-1]*255+.5).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92]); print(sys.argv[2])

"""What most tracks' scenery has: the tarmac with its rubbered line, painted islands, lines, kerbs, boards, a drivers'
stand, fences, lamps and halls. For tracks shaped by lap.py; the parts underneath are kit.py's. x east, z south, y up.
"""
import json, os, sys
import numpy as np
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import substring, unary_union
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
from kit import *
from lap import Lap, box_way, grid_boxes, shape_of

S, C = "stalbans/stalbans_", "cotswold/cotswold_"
MATERIALS.update({
    "Kerb red": dict(c=(.62, .05, .06), r=.75), "Kerb white": dict(c=(.86, .86, .84), r=.75), "Kerb yellow": dict(c=(.86, .58, .06), r=.75), "Kerb dark": dict(c=(.13, .14, .15), r=.8),
    "White line": dict(c=(.86, .86, .84), t=S + "painted_tarmac.png", m=.8, r=.8), "Black board": dict(c=(.06, .065, .07), r=.8), "Yellow board": dict(c=(.82, .56, .05), r=.75),
    "Concrete": dict(c=(.66, .65, .62), t=S + "concrete.png", m=1.8, r=.92), "Paving": dict(c=(.72, .70, .67), t=S + "concrete.png", m=1.2, r=.92), "Brick paving": dict(c=(.52, .30, .25), t=S + "concrete.png", m=1.0, r=.95),
    "Steel": dict(c=(.58, .60, .62), r=.45), "Dark steel": dict(c=(.10, .105, .12), r=.6), "Glass": dict(c=(.10, .15, .18), r=.12), "White paint": dict(c=(.86, .86, .85), r=.7), "Grey paint": dict(c=(.55, .56, .57), r=.8), "Lamp": dict(c=(.95, .95, .92), r=.3),
    "Lawn grass": dict(c=(.72, .80, .40), t=S + "grass_albedo.png", m=3.0, r=1.0), "Far lawns": dict(c=(.56, .64, .42), t=S + "grass_albedo.png", m=9.0, r=1.0), "Leaves park": dict(c=(.84, .90, .56), t=S + "leaves_bright.png", leaf=True),
    "Leaves pine": dict(c=(.46, .56, .36), t=C + "leaves_broadleaf.png", leaf=True), "Far trees": dict(c=(.86, .92, .66), t=S + "foliage_mass.png", m=9.0, r=1.0), "Hedge": dict(c=(.60, .72, .42), t=S + "foliage_mass.png", m=1.6, r=1.0),
})
BANNERS = [(.05, .06, .08), (.05, .10, .30), (.62, .07, .08), (.08, .48, .47), (.74, .34, .10), (.80, .80, .78), (.06, .24, .50), (.40, .60, .12)]
for i, c in enumerate(BANNERS): MATERIALS["Banner %d" % i] = dict(c=c, r=.65)
banner = lambda: "Banner %d" % rng.integers(len(BANNERS))
pole = lambda a, b, r, mat="Steel", node="Posts", n=6: limb(node, np.array(a, float), np.array(b, float), r, r, n, mat)


def outer(node, mat, q, middle):
    """A face turned to look away from middle."""
    q = np.asarray(q, float); face(node, mat, q if np.cross(q[1] - q[0], q[3] - q[0]) @ (q.mean(0) - middle) > 0 else q[[1, 0, 3, 2]])


class Track:
    def __init__(self, name):
        self.name, self.t = name, shape_of(name); self.at = self.t.at; self.lap = Lap(self.t); L = self.lap
        self.tarmac = L.edge.difference(unary_union(L.islands)); self.walls = [LineString(self.at(w)) for w in self.t.WALLS]; self.size = self.t.SIZE

    def ground(self, apron, colour=(.33, .32, .32), rubber=.30, tile=2.2, width=1.0):
        """The tarmac over apron, and the darker line the cars have rubbered in."""
        MATERIALS["Asphalt"] = dict(c=colour, t=S + "pale_tarmac.png", n=S + "asphalt_normal.png", m=tile, r=.93); flat("Asphalt", "Asphalt", apron)
        p = np.array(json.load(open(os.path.join(TRACKS, "..", "assets", "lines", self.name + ".json")))["points"]); line = LineString(np.vstack([p, p[:1]]))
        for i, w in enumerate((1.5, 1.25, 1.0, .8, .6, .4)):
            k = 1 - rubber * (i + 1) / 6; m = "Rubbered asphalt %d" % i; MATERIALS[m] = dict(MATERIALS["Asphalt"], c=tuple(c * k for c in colour), r=.93 - .012 * i); flat("Rubber", m, line.buffer(w * width).intersection(self.lap.lap).simplify(.01), .001 * (i + 1))

    def paint(self, shape, mat, lift=.003, node="Islands"): flat(node, mat, shape, lift)

    def islands(self, mat, which=None, lift=.003):
        for i in (self.lap.islands if which is None else [self.lap.islands[k] for k in which]): flat("Islands", mat, i, lift)

    def lines(self, wide=.10, mat="White line", edge=True, islands=True, lift=.008):
        rings = ([self.lap.edge.exterior] if edge else []) + ([i.exterior for i in self.lap.islands] if islands else []); flat("Track_lines", mat, unary_union([r.buffer(wide / 2) for r in rings]), lift)

    def kerbs(self, mats=("Kerb red", "Kerb white"), long=.42, lift=.004):
        """Blocks of one colour and then the other, along the edges of the lap that have kerbs."""
        y = self.lap.high * .7 + lift + .003; done = Polygon()
        for k in self.lap.kerbs():
            n = max(2, round(k.length / long))
            for i in range(n):
                b = substring(k, k.length * i / n, k.length * (i + 1) / n).buffer(self.lap.wide, cap_style="flat").difference(self.tarmac).difference(done); g = max(getattr(b, "geoms", [b]), key=lambda s: s.area, default=None)
                if g is not None and not g.is_empty: flat("Kerbs", mats[i % len(mats)], g.simplify(.005), y); done = done.union(g)

    def boards(self, lines, mats=("Kerb white",), long=2.4, wide=.10, high=.10, node="Timbers"):
        for l in lines:
            p = self.at(l)
            for u, v in zip(p, p[1:]):
                d = v - u; far = np.hypot(*d); n = max(1, round(far / long)); turn = np.arctan2(d[1], d[0])
                for i in range(n): m = u + d * (i + .5) / n; block(node, mats[i % len(mats)], m[0], m[1], 0, far / n - .01, wide, high, turn)

    def start_line(self, mat="White line", wide=.10, checks=0):
        a, b = self.lap.across(self.lap.at_line, self.lap.way); f = np.array([np.cos(self.lap.way), np.sin(self.lap.way)])
        if not checks: flat("Track_lines", mat, LineString([a, b]).buffer(wide / 2, cap_style="flat"), .0085); return
        n = round(np.hypot(*(b - a)) / checks); d = (b - a) / n; w = np.hypot(*d)
        for i in range(n):
            for j in range(3): flat("Track_lines", "White line" if (i + j) % 2 else "Black board", Polygon([a + d * i + f * w * j, a + d * (i + 1) + f * w * j, a + d * (i + 1) + f * w * (j + 1), a + d * i + f * w * (j + 1)]), .0085)

    def boxes(self, long=.55, wide=.30, line=.04, mat="White line"):
        """The grid's marks: an open bracket round where each car's nose goes."""
        way = box_way(self.t); f, r = np.array([np.cos(way), np.sin(way)]), np.array([-np.sin(way), np.cos(way)])
        for b in grid_boxes(self.t, self.lap):
            n = b + f * .28
            for p, q in ((n + r * wide / 2, n - r * wide / 2), (n + r * wide / 2, n + r * wide / 2 - f * long * .4), (n - r * wide / 2, n - r * wide / 2 - f * long * .4)): flat("Track_lines", mat, LineString([p, q]).buffer(line / 2, cap_style="square"), .0085)

    def run(self, line, step):
        """Points every step along a line, each with the way it's going."""
        l = LineString(line); n = max(1, round(l.length / step)); out = []
        for i in range(n + 1): s = l.length * i / n; a, b = (np.array(l.interpolate(np.clip(s + e, 0, l.length)).coords[0]) for e in (-.05, .05)); out.append((np.array(l.interpolate(s).coords[0]), np.arctan2(*(b - a)[::-1])))
        return out

    def wall(self, line, high, mat, thick=.12, base=0.0, node="Walls"):
        p = np.asarray(line, float)
        for u, v in zip(p, p[1:]): d = v - u; m = (u + v) / 2; block(node, mat, m[0], m[1], base, np.hypot(*d) + thick, thick, high, np.arctan2(d[1], d[0]))

    def fence(self, line, high=1.1, post=2.4, mat="Steel", bars=.30, rails=(1.0,), base=0.0, node="Fence", thin=.008, thick=.03):
        """Posts, rails and thin uprights (or none: bars=0)."""
        p = np.asarray(line, float)
        for u, v in zip(p, p[1:]):
            d = v - u; far = np.hypot(*d); n = max(1, round(far / post))
            for i in range(n + 1): q = u + d * i / n; pole((q[0], base, q[1]), (q[0], base + high, q[1]), thick, mat, node)
            for r in rails: pole((u[0], base + high * r, u[1]), (v[0], base + high * r, v[1]), thick * .8, mat, node)
            if bars:
                for i in range(int(far / bars)): q = u + d * (i + .5) * bars / far; block(node, mat, q[0], q[1], base, thin, thin, high * max(rails), np.arctan2(d[1], d[0]))

    def banners(self, line, high=.8, base=.1, long=3.0, gap=.05, mats=None, node="Banners"):
        p = np.asarray(line, float)
        for u, v in zip(p, p[1:]):
            d = v - u; far = np.hypot(*d); n = max(1, round(far / long)); turn = np.arctan2(d[1], d[0])
            for i in range(n): m = u + d * (i + .5) / n; block(node, mats[i % len(mats)] if mats else banner(), m[0], m[1], base, far / n - gap, .03, high, turn, True)

    def stand(self, floor="Concrete", frame="Steel", front=None, posts=6, roof=None, roof_high=2.9, rail=(.55, 1.05), under=None, stairs=0):
        """The drivers' stand on its rectangle: a deck on posts (or solid, under=material) with a rail along the front."""
        x0, z0, x1, z1 = self.t.stand(); h = self.t.DECK; N = "Rostrum"; w, d, cx, cz = x1 - x0, z1 - z0, (x0 + x1) / 2, (z0 + z1) / 2; f = round(np.sin(np.radians(self.t.STAND_FACES))); fz = z1 if f > 0 else z0  # (it faces along z on all of these)
        block(N, floor, cx, cz, h - .2, w, d, .2, 0, True)
        if under: block(N, under, cx, cz, 0, w - .1, d - .1, h - .2)
        for x in np.linspace(x0 + .1, x1 - .1, posts):
            for z in (z0 + .1, z1 - .1):
                if not under: block(N, frame, x, z, 0, .14, .14, h - .2)
                if roof: block(N, frame, x, z, h, .12, .12, roof_high)
        for k in rail: block(N, frame, cx, fz - f * .06, h + k, w, .06, .06, 0, True)
        for x in np.linspace(x0 + .05, x1 - .05, max(2, round(w / 1.6))): block(N, frame, x, fz - f * .06, h, .06, .06, rail[-1])
        if front: block(N, front, cx, fz - f * .02, h - .2, w, .03, .75, 0, True)
        if stairs:
            n = max(2, round(h / .2)); sx = x0 if stairs < 0 else x1
            for i in range(n): block(N, floor, sx + stairs * (.14 + i * .28), cz, 0, .28, 1.2, h * (n - i) / (n + 1))
        if roof == "pitched":
            y, o, up = h + roof_high, .7, d * .28
            for s in (-1, 1): q = [(x0 - o, y - .15, cz + s * (d / 2 + o)), (x1 + o, y - .15, cz + s * (d / 2 + o)), (x1 + o, y + up, cz), (x0 - o, y + up, cz)]; q = q if s > 0 else [q[1], q[0], q[3], q[2]]; face(N, "Stand roof", q); face(N, frame, [(a, b - .08, c) for a, b, c in (q[1], q[0], q[3], q[2])])
        elif roof == "flat": block(N, "Stand roof", cx, cz, h + roof_high, w + 1.0, d + 1.2, .12, 0, True)

    def lamp(self, x, z, high=9.0, mat="Steel", heads=2, turn=0.0):
        pole((x, 0, z), (x, high, z), .07, mat); c, s = np.cos(turn), np.sin(turn)
        for i in range(heads): o = (i - (heads - 1) / 2) * .8; block("Posts", mat, x + c * o, z + s * o, high, .7, .4, .10, turn, True); block("Posts", "Lamp", x + c * o, z + s * o, high - .03, .6, .3, .03, turn, True)

    def far_ground(self, near, mat="Far lawns", reach=620, hills=(), node="Ground"):
        x, z = self.size[0] / 2, self.size[1] / 2; flat(node, mat, box(x - 170, z - 170, x + 170, z + 170).difference(near)); flat("Fields", mat, Point(x, z).buffer(reach).difference(box(x - 170, z - 170, x + 170, z + 170)), -.05); an = np.linspace(0, 2 * np.pi, 121)
        for R, lift, a0, a1 in hills:  # (how far, how high, and between which angles, in degrees)
            h = lift * (.75 + .18 * np.sin(an * 13 + R) + .10 * np.sin(an * 37 + R)); h[-1] = h[0]
            for i in range(120):
                if not a0 <= np.degrees(an[i]) <= a1: continue
                A, B = [(x + np.cos(an[k]) * R, z + np.sin(an[k]) * R) for k in (i, i + 1)]; face("Hills", "Far trees", [(A[0], -1, A[1]), (B[0], -1, B[1]), (B[0], h[i + 1], B[1]), (A[0], h[i], A[1])])

    def wood(self, area, n, high=(5, 9), wide=(3.5, 6), mats=("Leaves park", "Leaves dark"), cards=40, size=.8, clear=None):
        """A stand of n trees over a shape, only their leaves."""
        x0, z0, x1, z1 = area.bounds; k = 0; tries = 0
        while k < n and tries < n * 60:
            tries += 1; p = np.array([rng.uniform(x0, x1), rng.uniform(z0, z1)])
            if area.contains(Point(p)) and not (clear is not None and clear.intersects(Point(p).buffer(1.0))): clump(p[0], p[1], rng.uniform(*high), rng.uniform(*wide), rng.choice(mats), cards, size); k += 1

    def palm(self, x, z, high=7.0, n=16):
        """A trunk, and leaves arching out of its top."""
        pole((x, 0, z), (x + .2, high, z), .13, "Bark", "Tree_trunks", 7)
        for i in range(n):
            a = i / n * 2 * np.pi + rng.uniform(-.2, .2); r = rng.uniform(1.4, 2.0); o = np.array([np.cos(a), 0, np.sin(a)])
            for k in (.25, .5, .75, 1.0): leaf("Tree_foliage", "Leaves dark", np.array([x + .2, high + .5 - k * k * rng.uniform(.8, 1.7), z]) + o * r * k, o + [0, 1.2, 0], .30)

    def hall(self, x0, z0, x1, z1, high, wall, roof, frame, rise=0.0, bays=8, lights="Lamp", openings=0.0, node="Hall"):
        """A hall seen from inside: its walls and roof only show, and only throw light away, from within."""
        q = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]; at_ = lambda u: high + rise * (1 - (2 * u - 1) ** 2)  # (an arched roof across z)
        for (ax, az), (bx, bz) in zip(q, q[1:] + q[:1]):
            face(node, wall, [(ax, 0, az), (bx, 0, bz), (bx, high - openings, bz), (ax, high - openings, az)])
        for x, s in ((x0, 1), (x1, -1)):  # the gables
            for i in range(12):
                u, v = i / 12, (i + 1) / 12; a, b = (z0 + (z1 - z0) * u), (z0 + (z1 - z0) * v); p = [(x, high - openings, a), (x, high - openings, b), (x, at_(v), b), (x, at_(u), a)]
                face(node, wall, p if s < 0 else [p[1], p[0], p[3], p[2]])
        for i in range(16):
            u, v = i / 16, (i + 1) / 16; a, b = z0 + (z1 - z0) * u, z0 + (z1 - z0) * v; face(node, roof, [(x0, at_(u), a), (x1, at_(u), a), (x1, at_(v), b), (x0, at_(v), b)])
        for k in range(bays + 1):
            x = x0 + .25 + (x1 - x0 - .5) * k / bays
            for z in (z0 + .2, z1 - .2): block(node, frame, x, z, 0, .25, .25, high)
            for i in range(16):
                u, v = i / 16, (i + 1) / 16; a, b = z0 + (z1 - z0) * u, z0 + (z1 - z0) * v
                for drop in (.12, .85): pole((x, at_(u) - drop, a), (x, at_(v) - drop, b), .05, frame, node, 4)
                pole((x, at_(u) - (.12 if i % 2 else .85), a), (x, at_(v) - (.85 if i % 2 else .12), b), .03, frame, node, 4)
            if k < bays and lights:
                for u in (.2, .4, .6, .8): block(node, lights, x + (x1 - x0) / bays / 2, z0 + (z1 - z0) * u, at_(u) - .55, (x1 - x0) / bays * .7, .16, .06, 0, True)

    def save(self): write(os.path.join(TRACKS, self.name, self.name + ".glb"))

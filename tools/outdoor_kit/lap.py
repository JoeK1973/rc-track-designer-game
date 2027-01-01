"""A track's lap and driving data from its traced shape (tools/<name>/shape.py), for tracks with separate islands:

    python tools/outdoor_kit/lap.py jordan_valley       (numpy, opencv, shapely)

writes track.json, height.bin, surface.bin and field.bin in tracks/<name>/. A shape gives, in the points of the
picture it was traced from (at() turns those into metres, x across and y down the picture):
  EDGE, ISLANDS: the lap's outer edge and the islands, as loops. LINKS: lines joining islands where the lap
  doesn't go between them: what's left has to be one way round. The real tracks have nothing there to stop a car, so the game
  lays a barrier along each (track.json's barriers, drawn by scripts/outdoor_layout.gd), as clubs do with loose pipe.
  KERBS: (x, y, radius in m) discs; an edge inside one has a kerb. WALLS, BOARDS, BEAMS: what a car hits.
"""
import importlib.util, json, os, sys
import numpy as np, cv2
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import linemerge, unary_union

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
GRID, FINE = 0.05, 4
STEP = GRID / FINE


def shape_of(name):
    spec = importlib.util.spec_from_file_location("shape_" + name, os.path.join(ROOT, "tools", name, "shape.py")); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m); return m


def smooth(p, times=2):
    p = np.asarray(p, float); loop = np.allclose(p[0], p[-1])
    for _ in range(times):
        a, b = p[:-1], p[1:]; q = np.stack([a * .8 + b * .2, a * .2 + b * .8], 1).reshape(-1, 2)
        p = np.vstack([q, q[:1]]) if loop else np.vstack([p[:1], q[1:-1], p[-1:]])
    return p


def longer(p, by):
    """The line with both ends drawn out, so that it reaches into what it links."""
    a, b = p[0] - p[1], p[-1] - p[-2]; return np.vstack([p[:1] + a / np.hypot(*a) * by, p[1:-1], p[-1:] + b / np.hypot(*b) * by])


def loop(t, p):
    p = t.at(p)
    if getattr(t, "EVEN", 0):  # a machine's tracing: its wobbles evened out over EVEN metres
        l = LineString(np.vstack([p, p[:1]])); n = int(l.length / .06); q = np.array([l.interpolate(i / n, normalized=True).coords[0] for i in range(n)]); k = np.fft.fftfreq(n, l.length / n); f = np.exp(-2 * (np.pi * k * t.EVEN) ** 2)
        return Polygon(np.c_[np.fft.ifft(np.fft.fft(q[:, 0]) * f).real, np.fft.ifft(np.fft.fft(q[:, 1]) * f).real]).simplify(.01).buffer(0)
    return Polygon(smooth(np.vstack([p, p[:1]]), getattr(t, "SMOOTH", 2))).buffer(0)


class Lap:
    def __init__(self, t):
        self.t = t; self.edge = loop(t, t.EDGE); self.islands = [loop(t, i) for i in t.ISLANDS]
        self.way = np.radians(t.START[2]); self.at_line = t.at(t.START[:2])[0]
        links = [LineString(longer(t.at(l), .35)).buffer(.03) for l in t.LINKS]
        left = self.edge.difference(unary_union(self.islands + links)); left = [g for g in getattr(left, "geoms", [left]) if g.contains(Point(self.at_line))]
        assert left, "the start line isn't on the lap"
        self.lap = left[0]; holes = [h for h in self.lap.interiors if Polygon(h).area > .05]
        assert len(holes) == 1, "%d holes in the lap at %s: it needs exactly one" % (len(holes), [np.round(Polygon(h).centroid.coords[0], 1).tolist() for h in holes])
        self.outside, self.inside = Polygon(self.lap.exterior), Polygon(holes[0]); self.lap = self.outside.difference(self.inside)
        self.wide, self.high = getattr(t, "KERB_WIDE", .30), getattr(t, "KERB_HIGH", .008)

    def kerbs(self):
        """The stretches of edge with kerbs, as lines."""
        near = unary_union([Point(t).buffer(r) for t, r in ((self.t.at((x, y))[0], r) for x, y, r in self.t.KERBS)] or [Polygon()]); out = []
        for ring in [self.edge.exterior] + [i.exterior for i in self.islands]:
            c = ring.intersection(near); c = linemerge(c) if c.geom_type == "MultiLineString" else c
            out += [g for g in getattr(c, "geoms", [c]) if g.geom_type == "LineString" and g.length > .3]
        return out

    def across(self, p, way, far=12.0):
        """From one edge of the lap to the other through p, square to the way round: its left first."""
        n = np.array([np.sin(way), -np.cos(way)]); g = LineString([np.array(p) + n * far, np.array(p) - n * far]).intersection(self.outside.difference(self.inside))
        g = min(getattr(g, "geoms", [g]), key=lambda s: s.distance(Point(p))); return np.array(g.coords[0]), np.array(g.coords[-1])


def box_way(t): return np.radians(getattr(t, "BOXES_FROM", t.START)[2])


def grid_boxes(t, lap):
    """BOXES: (how many, m from the line to pole, m from one to the next, m either side of the middle). BOXES_FROM: where
    they're counted back from, and which way they face, if that isn't the timing line."""
    n, back, gap, side = t.BOXES; way = box_way(t); f = np.array([np.cos(way), np.sin(way)]); r = np.array([-f[1], f[0]]); mid = np.array(lap.t.at(getattr(t, "BOXES_FROM", t.START)[:2])[0])
    return [mid - f * (back + gap * i) + r * side * (1 if i % 2 == 0 else -1) for i in range(n)]


def make(name):
    t = shape_of(name); lap = Lap(t); out = os.path.join(ROOT, "tracks", name); os.makedirs(out, exist_ok=True)
    nx, ny = round(t.SIZE[0] / GRID), round(t.SIZE[1] / GRID); sample = lambda a: a[FINE // 2::FINE, FINE // 2::FINE]
    pts = lambda c: np.round((np.asarray(c) / STEP + FINE // 2) * 16).astype(np.int32)
    def filled(s):
        m = np.zeros((ny * FINE, nx * FINE), np.uint8)
        for g in getattr(s, "geoms", [s]):
            if g.geom_type == "Polygon": cv2.fillPoly(m, [pts(g.exterior.coords)] + [pts(i.coords) for i in g.interiors], 1, shift=4)
        return m
    d = lambda m: cv2.distanceTransform(m, cv2.DIST_L2, cv2.DIST_MASK_PRECISE) * STEP
    ring = filled(lap.outside) & (1 - filled(lap.inside)); field = np.where(ring > 0, d(ring) - STEP / 2, STEP / 2 - d(1 - ring))
    track = filled(lap.edge.difference(unary_union(lap.islands))); near = np.ones_like(ring)
    for k in lap.kerbs(): cv2.polylines(near, [pts(k.coords)], False, 0, 1, cv2.LINE_8, 4)
    off = d(1 - track) * (track == 0); by = d(near); kerb = (by < lap.wide) & (track == 0)
    high = lap.high * np.clip(np.minimum(off / (lap.wide * .55), (lap.wide - off) / .06), 0, 1) * np.clip((lap.wide - by) / .06, 0, 1) * kerb
    surface = np.where(kerb, 2, 1)
    if hasattr(t, "grass"):
        g = filled(t.grass(lap)); surface = np.where((g > 0) & (surface == 1) & (track == 0), 0, surface)
    sample(cv2.blur(high.astype(np.float32), (FINE, FINE))).astype("<f4").tofile(os.path.join(out, "height.bin")); sample(surface).astype(np.uint8).tofile(os.path.join(out, "surface.bin")); sample(field).astype("<f4").tofile(os.path.join(out, "field.bin"))
    r = lambda v: [round(float(x), 4) for x in v]; walls = []
    for lines, radius in ((t.WALLS, .04), (t.BOARDS, .05), (getattr(t, "BEAMS", []), .06), (getattr(t, "POSTS", []), .15)):
        for w in lines: p = t.at(w); walls += [r([*a, *b, radius]) for a, b in zip(p, p[1:])]
    links = [t.at(l) for l in t.LINKS]; walls += [r([*a, *b, .06]) for p in links for a, b in zip(p, p[1:])]
    e = np.array(t.SIZE) - .3; p = [(.3, .3), (e[0], .3), tuple(e), (.3, e[1]), (.3, .3)]; walls += [r([*a, *b, .1]) for a, b in zip(p, p[1:])]
    a, b = lap.across(lap.at_line, lap.way); boxes = grid_boxes(t, lap); x0, y0, x1, y1 = t.stand(); face = np.radians(t.STAND_FACES); f = np.array([np.cos(face), np.sin(face)])
    eye = np.array([(x0 + x1) / 2, (y0 + y1) / 2]) + f * (abs(f @ [(x1 - x0) / 2, (y1 - y0) / 2]) - .4)
    o = lambda s: [[round(float(x), 2), round(float(y), 2)] for x, y in s.simplify(.02).exterior.coords]
    json.dump({"name": t.NAME, "outdoor": {"dir": "res://tracks/" + name, "glb": name + ".glb", "glb_scale": 1.0, "glb_offset": [0.0, 0.0, 0.0], "grid": GRID, "nx": nx, "ny": ny, "kerb_bumps": False},
               "trackLength": t.SIZE[0], "trackWidth": t.SIZE[1], "club": t.CLUB, "start_line": {"a": r(a), "b": r(b), "dir": round(lap.way, 6)}, "start": {"pos": r((a + b) / 2 - np.array([np.cos(lap.way), np.sin(lap.way)]) * .5), "heading": round(lap.way, 6)},
               "release_back": 0.0, "grid_ahead": False, "rostrum": {"pos": r(eye), "facing": round(face, 6), "deck": t.DECK, "eye_raise": 0.0}, "boards": {}, "grid": [r([*b, box_way(t)]) for b in boxes], "colliders": walls, **({"barriers": [{"pts": r(p.reshape(-1))} for p in links]} if links else {}), "outline": [o(lap.outside), o(lap.inside)]},
              open(os.path.join(out, "track.json"), "w", newline="\n"))
    s = sample(field); v = lambda p: s[int(round(p[1] / GRID)), int(round(p[0] / GRID))]; hit = min((LineString([w[:2], w[2:4]]).distance(lap.lap) - w[4], w) for w in walls)
    print("%s: %d x %d cells, lap %.0f m2, line %.1f m across, boxes clear by %.2f m, %d walls (nearest the lap %.2f m: %s)" % (name, nx, ny, lap.lap.area, np.hypot(*(b - a)), min(v(p) for p in boxes), len(walls), hit[0], hit[1][:4]))


if __name__ == "__main__":
    for n in sys.argv[1:]: make(n)

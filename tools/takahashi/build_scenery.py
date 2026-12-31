"""Takahashi's scenery, tracks/takahashi/takahashi.glb, from shape.py and photos of it.

    python tools/takahashi/build_scenery.py      (numpy, shapely, mapbox_earcut)

In the track's frame: x east, z south, y up, the grass and the tarmac at 0. The textures and the
parked cars are St Albans' and Cotswold's. Same seed, same scenery.
"""
import json, os, struct
import numpy as np
import mapbox_earcut as earcut
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
from build_data import BOXES, CLOSED, KERB_HIGH, KERB_WIDE, START
from shape import *

TRACKS = os.path.join(os.path.dirname(__file__), "..", "..", "tracks")
rng = np.random.default_rng(20261230)

# --- Materials: colour, texture, m a tile, and the rest of the glTF material.
S, C = "stalbans/stalbans_", "cotswold/cotswold_"
MATERIALS = {
    "Asphalt": dict(c=(.50, .49, .50), t=S + "asphalt.png", n=S + "asphalt_normal.png", m=1.5, r=.95),
    "Grass": dict(c=(.66, .76, .36), t=S + "grass_albedo.png", n=S + "grass_normal.png", m=2.6, r=.95),
    "Meadow": dict(c=(.60, .74, .34), t=S + "grass_albedo.png", m=8.0, r=1.0),
    "Rough grass": dict(c=(.74, .74, .36), t=S + "grass_albedo.png", m=3.4, r=1.0),
    "Woodland floor": dict(c=(.40, .36, .22), t=S + "grass_albedo.png", m=3.4, r=1.0),
    "Bank": dict(c=(.62, .80, .36), t=S + "grass_albedo.png", m=6.0, r=1.0),
    "Road": dict(c=(.46, .455, .45), t=S + "pale_tarmac.png", m=3.0, r=.92),
    "Gravel": dict(c=(.66, .60, .50), t=S + "pale_tarmac.png", m=2.0, r=1.0),
    "Kerb white": dict(c=(.86, .85, .81), t=S + "painted_tarmac.png", m=.9, r=.85),
    "Kerb red": dict(c=(.70, .07, .08), t=S + "painted_tarmac.png", m=.9, r=.8),
    "Worn line": dict(c=(.62, .61, .58), t=S + "pale_tarmac.png", m=.8, r=.9),
    "White line": dict(c=(.82, .82, .79), t=S + "painted_tarmac.png", m=1.2, r=.85),
    "Old timber": dict(c=(.62, .55, .46), t=S + "planks.png", m=.6, r=.9),
    "Block": dict(c=(.62, .40, .28), t=S + "concrete.png", m=.5, r=.95),
    "Rock": dict(c=(.62, .60, .56), t=S + "concrete.png", m=.9, r=1.0),
    "Bark": dict(c=(.72, .66, .60), t=S + "bark.png", m=.8, r=.95),
    "Hedge inside": dict(c=(.80, .95, .62), t=S + "foliage_mass.png", m=1.1, r=1.0),
    "Wood inside": dict(c=(.42, .50, .34), t=S + "foliage_mass.png", m=3.0, r=1.0),
    "Leaves oak": dict(c=(1.0, 1.0, .86), t=C + "leaves_broadleaf.png", leaf=True),
    "Leaves light": dict(c=(.80, .84, .66), t=S + "leaves_bright.png", leaf=True),
    "Leaves dark": dict(c=(.72, .78, .62), t=C + "leaves_broadleaf.png", leaf=True),
    "Leaves bamboo": dict(c=(.60, .74, .44), t=S + "leaves_bright.png", leaf=True),
    "Wall": dict(c=(.84, .81, .75), t=S + "wall_paint.png", m=2.0, r=.9),
    "Roof": dict(c=(.30, .31, .34), t=S + "roof_sheets.png", m=2.0, r=.8),
    "Window": dict(c=(.10, .12, .15), r=.2),
    "River": dict(c=(.24, .22, .16), r=.15),
    "Far hills": dict(c=(.30, .42, .44), r=1.0),
}
parts = {}  # node -> material -> [positions, normals, uvs, triangles]


def add(node, mat, p, n, uv, tri):
    g = parts.setdefault(node, {}).setdefault(mat, [[], [], [], [], 0])
    g[0].append(np.asarray(p, float)); g[1].append(np.asarray(n, float)); g[2].append(np.asarray(uv, float))
    g[3].append(np.asarray(tri, int).reshape(-1, 3) + g[4]); g[4] += len(p)


def flat(node, mat, shape, y=0.0):
    """A shapely shape lying on the ground."""
    m = MATERIALS[mat].get("m", 1.0)
    for g in getattr(shape, "geoms", [shape]):
        if g.geom_type != "Polygon" or g.area < 1e-5:
            continue
        rings = [np.array(r.coords)[:-1] for r in [g.exterior] + list(g.interiors)]
        v = np.vstack(rings)
        t = earcut.triangulate_float64(v, np.cumsum([len(r) for r in rings]).astype(np.uint32)).reshape(-1, 3).astype(int)
        a, b, c = v[t[:, 0]], v[t[:, 1]], v[t[:, 2]]
        area = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
        t[area > 0] = t[area > 0][:, ::-1]  # (facing up)
        add(node, mat, np.c_[v[:, 0], np.full(len(v), y), v[:, 1]], np.tile([0, 1.0, 0], (len(v), 1)), v / m, t)


def face(node, mat, q, uv=None):
    """Four corners, anticlockwise from the front."""
    q = np.asarray(q, float)
    n = np.cross(q[1] - q[0], q[3] - q[0]); n /= max(np.linalg.norm(n), 1e-9)
    if uv is None:
        m = MATERIALS[mat].get("m", 1.0)
        w, h = np.linalg.norm(q[1] - q[0]) / m, np.linalg.norm(q[3] - q[0]) / m
        uv = [(0, h), (w, h), (w, 0), (0, 0)]
    add(node, mat, q, np.tile(n, (4, 1)), uv, [(0, 1, 2), (0, 2, 3)])


def block(node, mat, x, z, y0, wide, deep, high, turn=0.0, bottom=False):
    """A box: wide along x, deep along z, turned about its middle."""
    c, s = np.cos(turn), np.sin(turn)
    P = lambda a, y, b: (x + a * c - b * s, y, z + a * s + b * c)
    w, d, y1 = wide / 2, deep / 2, y0 + high
    face(node, mat, [P(-w, y1, d), P(w, y1, d), P(w, y1, -d), P(-w, y1, -d)])
    face(node, mat, [P(-w, y0, d), P(w, y0, d), P(w, y1, d), P(-w, y1, d)])
    face(node, mat, [P(w, y0, -d), P(-w, y0, -d), P(-w, y1, -d), P(w, y1, -d)])
    face(node, mat, [P(w, y0, d), P(w, y0, -d), P(w, y1, -d), P(w, y1, d)])
    face(node, mat, [P(-w, y0, -d), P(-w, y0, d), P(-w, y1, d), P(-w, y1, -d)])
    if bottom:
        face(node, mat, [P(-w, y0, -d), P(w, y0, -d), P(w, y0, d), P(-w, y0, d)])


# --- Kerbs and paint ------------------------------------------------------------------

def stretch(p, a, b):
    """The part of a line from a to b (m along it), with which way it goes at each point."""
    d = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    s = np.unique(np.r_[a, d[(d > a + 1e-3) & (d < b - 1e-3)], b])
    q = np.c_[np.interp(s, d, p[:, 0]), np.interp(s, d, p[:, 1])]
    way = np.array([(np.array([np.interp(min(t + .03, d[-1]), d, p[:, k]) for k in (0, 1)]) - np.array([np.interp(max(t - .03, 0), d, p[:, k]) for k in (0, 1)])) for t in s])
    way /= np.maximum(np.linalg.norm(way, axis=1), 1e-9)[:, None]
    return q, way, s


def kerb(points, colours, long=0.6):
    """Blocks of kerb, end to end, in turn of each colour. A small gap shows each joint."""
    p = smooth(points)
    total = np.hypot(*np.diff(p, axis=0).T).sum()
    count = max(1, round(total / long))
    low, top = KERB_WIDE / 2, KERB_WIDE / 2 - 0.03
    for i in range(count):
        mat = colours[i % len(colours)]
        q, way, s = stretch(p, total * i / count + 0.004, total * (i + 1) / count - 0.004)
        side = np.c_[-way[:, 1], way[:, 0]]
        rows = [(-low, -.004), (-top, KERB_HIGH), (top, KERB_HIGH), (low, -.004)]
        L = [np.c_[q[:, 0] + side[:, 0] * o, np.full(len(q), y), q[:, 1] + side[:, 1] * o] for o, y in rows]
        m = MATERIALS[mat]["m"]
        for j, (a, b) in enumerate(zip(L, L[1:])):
            n = np.zeros((len(q), 3)); k = (j - 1) * .64
            n[:, 0], n[:, 1], n[:, 2] = side[:, 0] * k, np.sqrt(1 - k * k), side[:, 1] * k
            t = []
            for e in range(len(q) - 1):
                t += [(e, e + 1, len(q) + e + 1), (e, len(q) + e + 1, len(q) + e)]
            t = np.array(t)
            v = np.vstack([a, b]); f = np.cross(v[t[0][1]] - v[t[0][0]], v[t[0][2]] - v[t[0][0]])
            if f @ n[0] < 0:
                t = t[:, ::-1]
            add("Kerbs", mat, v, np.vstack([n, n]), np.vstack([np.c_[s / m, np.full(len(s), j * .1)], np.c_[s / m, np.full(len(s), j * .1 + .1)]]), t)
        for e, out in ((0, -1), (-1, 1)):
            r = [l[e] for l in L]
            face("Kerbs", mat, r if out > 0 else r[::-1])


def line(points, wide, mat="Worn line", y=0.003, rounded=True):
    p = smooth(points) if rounded else at(points)
    flat("Track_lines", mat, LineString(p).buffer(wide / 2, cap_style="flat"), y)


RED_WHITE = ["Kerb white", "Kerb red"]
WHITE = ["Kerb white"]
PLAIN = {"island1_w", "tee_n", "tee_s", "slab_w1", "slab_w2", "comma_n"}

# Digits as strokes on a 2 by 4 grid, to paint in the grid boxes.
DIGITS = {"0": [[(0, 0), (2, 0), (2, 4), (0, 4), (0, 0)]], "1": [[(1, 0), (1, 4)]], "2": [[(0, 0), (2, 0), (2, 2), (0, 2), (0, 4), (2, 4)]], "3": [[(0, 0), (2, 0), (2, 4), (0, 4)], [(0, 2), (2, 2)]],
          "4": [[(0, 0), (0, 2), (2, 2)], [(2, 0), (2, 4)]], "5": [[(2, 0), (0, 0), (0, 2), (2, 2), (2, 4), (0, 4)]], "6": [[(2, 0), (0, 0), (0, 4), (2, 4), (2, 2), (0, 2)]],
          "7": [[(0, 0), (2, 0), (1, 4)]], "8": [[(0, 0), (2, 0), (2, 4), (0, 4), (0, 0)], [(0, 2), (2, 2)]], "9": [[(2, 2), (0, 2), (0, 0), (2, 0), (2, 4), (0, 4)]]}


def track():
    tarmac = Polygon(at(TARMAC)).buffer(0)
    islands = unary_union([Polygon(smooth(g + [g[0]], 1)) for g in GRASS.values()])
    flat("Asphalt", "Asphalt", tarmac.difference(islands))
    flat("Islands", "Grass", islands)
    for name, k in KERBS.items():
        if name == "comma":  # (its inside, facing the small island, is all white)
            kerb(k[:27], RED_WHITE, .5); kerb(k[26:], WHITE)
        elif name == "northeast":
            kerb(k[:29], RED_WHITE, .5); kerb(k[28:], WHITE)
        elif name == "west3":
            kerb(k[:5], RED_WHITE); kerb(k[4:], WHITE)
        elif name == "island5":
            kerb(k, RED_WHITE, .4)
        else:
            kerb(k, WHITE if name in PLAIN else RED_WHITE)
    for k in PIT_BARS:
        kerb(k, WHITE, 1.8)
    for name, p in PAINT.items():
        line(p, .07 if name == "four_comma" else (.13 if name in ("outer", "arc_nw", "arc_n") else .10))
    line(START, .05, "White line", rounded=False); line(CLOSED, .05, "White line", rounded=False)
    for i, b in enumerate(BOXES):
        x, z = at(b)
        strokes = [[(-.17, .13), (-.17, 0), (.17, 0), (.17, .13)]]
        text = str(i + 1)
        for j, d in enumerate(text):
            left = (j - (len(text) - 1) / 2) * .13 - .045
            strokes += [[(left + u * .045, .10 + v * .045) for u, v in s] for s in DIGITS[d]]
        for s in strokes:
            flat("Track_lines", "White line", LineString([(x + u, z + v) for u, v in s]).buffer(.018, cap_style="square", join_style="mitre"), .003)
    return tarmac


# --- Trees and hedges -----------------------------------------------------------------

def limb(node, a, b, ra, rb, sides=6):
    d = b - a; d /= np.linalg.norm(d)
    u = np.cross(d, [0, 0, 1.0] if abs(d[2]) < .9 else [1.0, 0, 0]); u /= np.linalg.norm(u); w = np.cross(d, u)
    an = np.linspace(0, 2 * np.pi, sides + 1); ring = np.cos(an)[:, None] * u + np.sin(an)[:, None] * w
    long = np.linalg.norm(b - a)
    tri = [t for i in range(sides) for t in ((i, sides + 1 + i, i + 1), (i + 1, sides + 1 + i, sides + 2 + i))]
    v = np.vstack([a + ring * ra, b + ring * rb]); t = np.array(tri)
    if np.cross(v[t[0][1]] - v[t[0][0]], v[t[0][2]] - v[t[0][0]]) @ ring[0] < 0:
        t = t[:, ::-1]
    add(node, "Bark", v, np.vstack([ring, ring]), np.vstack([np.c_[an / 6.28, np.zeros(sides + 1)], np.c_[an / 6.28, np.full(sides + 1, long / .8)]]), t)


def leaf(node, mat, at_, out, size):
    """A card of leaves, shaded as if it were part of a round crown."""
    out = out / max(np.linalg.norm(out), 1e-6)
    f = out + rng.normal(0, .55, 3); f /= np.linalg.norm(f)
    u = np.cross(f, rng.normal(0, 1, 3)); u /= np.linalg.norm(u); w = np.cross(f, u)
    q = np.array([at_ - u * size - w * size, at_ + u * size - w * size, at_ + u * size + w * size, at_ - u * size + w * size]) 
    n = out * .8 + np.array([0, .5, 0]); n /= np.linalg.norm(n)
    add(node, mat, q, np.tile(n, (4, 1)), [(0, 1), (1, 1), (1, 0), (0, 0)], [(0, 1, 2), (0, 2, 3)])


def tree(x, z, high, wide, mat="Leaves oak", cards=260, size=.85, trunk=.24, bare=.28):
    """A broad tree: a trunk, limbs going up and out, and leaves round their ends."""
    base = np.array([x, -.1, z]); fork = np.array([x + rng.normal(0, .15), high * bare, z + rng.normal(0, .15)])
    limb("Tree_trunks", base, fork, trunk * 1.25, trunk * .85, 8)
    ends = []
    for i in range(7):
        a = i / 7 * 2 * np.pi + rng.normal(0, .25); r = wide * rng.uniform(.38, .62)
        mid = fork + np.array([np.cos(a) * r * .5, high * rng.uniform(.20, .32), np.sin(a) * r * .5])
        end = np.array([x + np.cos(a) * r, high * rng.uniform(.62, .84), z + np.sin(a) * r])
        limb("Tree_trunks", fork, mid, trunk * .55, trunk * .32); limb("Tree_trunks", mid, end, trunk * .32, trunk * .10, 5)
        ends += [mid, end]
        for _ in range(2):
            e = mid + (end - mid) * rng.uniform(.2, .7) + rng.normal(0, 1, 3) * wide * .16; e[1] = max(e[1], high * .42)
            limb("Tree_trunks", mid + (end - mid) * .3, e, trunk * .16, trunk * .05, 4); ends.append(e)
    middle = np.array([x, high * .60, z])
    for _ in range(cards):
        d = rng.normal(0, 1, 3); d /= np.linalg.norm(d)
        r = rng.uniform(.55, 1.0) ** .5
        p = middle + d * r * np.array([wide * .5, high * .40, wide * .5]) * (1 + .16 * np.sin(5 * np.arctan2(d[2], d[0]) + x))
        if p[1] < high * .30:
            p[1] = high * .30 + rng.uniform(0, high * .1)
        leaf("Tree_foliage", mat, p, p - middle, size * rng.uniform(.75, 1.25))


def clump(x, z, high, wide, mat, cards, size):
    """A tree in the wood, or a stand of bamboo: only its leaves show."""
    for _ in range(cards):
        a, t = rng.uniform(0, 2 * np.pi), rng.uniform(0, 1) ** .8
        r = wide * .5 * np.sqrt(max(.08, 1 - t ** 3)) * rng.uniform(.75, 1.05)
        p = np.array([x + np.cos(a) * r, .3 + t * high, z + np.sin(a) * r])
        leaf("Tree_foliage", mat, p, np.array([np.cos(a), .2 + t, np.sin(a)]), size * rng.uniform(.8, 1.3))


def hedge(corners):
    c = at(corners); high = .95
    g = Polygon(c).buffer(-.12).buffer(.12)
    ring = np.array(g.segmentize(.5).exterior.coords)[:-1]
    inner = g.buffer(-.08)
    flat("Hedge", "Hedge inside", inner, high)
    ring2 = [np.array(inner.exterior.interpolate(inner.exterior.project(Point(p))).coords[0]) for p in ring]
    ccw = Polygon(ring).exterior.is_ccw
    for i in range(len(ring)):
        a, b, a2, b2 = ring[i], ring[(i + 1) % len(ring)], ring2[i], ring2[(i + 1) % len(ring)]
        q = [(a[0], 0, a[1]), (b[0], 0, b[1]), (b2[0], high, b2[1]), (a2[0], high, a2[1])]
        face("Hedge", "Hedge inside", [q[1], q[0], q[3], q[2]] if ccw else q)
    lo, hi = ring.min(0), ring.max(0)
    mid = ring.mean(0)
    n = 0
    while n < 130:
        p = rng.uniform(lo, hi)
        if g.contains(Point(p)):
            leaf("Hedge", "Leaves dark", np.array([p[0], high - .02, p[1]]), np.array([0, 1.0, 0]), .15 * rng.uniform(.7, 1.2)); n += 1
    for _ in range(170):
        p = np.array(g.exterior.interpolate(rng.uniform(0, 1), normalized=True).coords[0]); o = p - mid
        leaf("Hedge", "Leaves dark", np.array([p[0], rng.uniform(.10, high), p[1]]), np.array([o[0], .2, o[1]]), .15 * rng.uniform(.7, 1.2))


# --- What's borrowed: St Albans' parked cars ----------------------------------------------

def read_glb(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n]); data = b[28 + n:]
    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
        k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]; t = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
        size = np.dtype(t).itemsize * k; step = v.get("byteStride", size); at_ = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        raw = np.frombuffer(data, np.uint8, (a["count"] - 1) * step + size, at_)
        return np.lib.stride_tricks.as_strided(raw, (a["count"], size), (step, 1)).copy().view(t).reshape(a["count"], k)
    return j, acc


def cars():
    """[each car's pieces: (material, positions, normals, triangles)], standing at 0, 0 and pointing along x."""
    j, acc = read_glb(os.path.join(TRACKS, "stalbans", "stalbans.glb"))
    got = []
    for node in j["nodes"]:
        if not node["name"].startswith("Parked_cars"):
            continue
        for p in j["meshes"][node["mesh"]]["primitives"]:
            m = j["materials"][p["material"]]; got.append((m, acc(p["attributes"]["POSITION"]).astype(float), acc(p["attributes"]["NORMAL"]).astype(float), acc(p["indices"]).reshape(-1, 3).astype(int)))
    # The wheels are one car after another, 296 points each. Everything else goes to the car it's in.
    tyres = next(v for m, v, n, t in got if m["name"] == "Tyre")[:, [0, 2]].reshape(-1, 4, 74, 2).mean(2)
    frames = []
    for w in tyres:
        mid = w.mean(0); way = np.linalg.svd(w - mid)[2][0]; frames.append((mid, way, np.array([-way[1], way[0]])))
    out = [[] for _ in frames]
    for m, v, n, t in got:
        c = v[t].mean(1)[:, [0, 2]]
        far = np.array([np.maximum(np.abs((c - mid) @ way) / 2.5, np.abs((c - mid) @ side)) for mid, way, side in frames])
        for i, (mid, way, side) in enumerate(frames):
            keep = far.argmin(0) == i
            if keep.any():
                ids, tt = np.unique(t[keep], return_inverse=True)
                p, q = v[ids], n[ids]; r = p[:, [0, 2]] - mid
                out[i].append((m, np.c_[r @ way, p[:, 1], r @ side], np.c_[q[:, [0, 2]] @ way, q[:, 1], q[:, [0, 2]] @ side], tt.reshape(-1, 3)))
    level = lambda car: min(p[1][:, 1].min() for p in car if p[0]["name"] == "Tyre")
    return [[(m, v - [0, level(car), 0], n, t) for m, v, n, t in car] for car in out]


BORROWED = {}


def park(car, x, z, turn):
    c, s = np.cos(turn), np.sin(turn)
    for m, v, n, t in car:
        name = m["name"]; BORROWED[name] = m
        R = lambda q: np.c_[q[:, 0] * c - q[:, 2] * s, q[:, 1], q[:, 0] * s + q[:, 2] * c]
        node = "Parked_cars_wheels" if name in ("Tyre", "Wheel trim") else "Parked_cars"
        add(node, name, R(v) + [x, 0, z], R(n), np.zeros((len(v), 2)), t)


# --- Everything round it ----------------------------------------------------------------

def house(x, z, y, turn, wide, deep):
    high = rng.uniform(2.8, 5.2); up = 1.5; c, s = np.cos(turn), np.sin(turn)
    P = lambda a, h, b: (x + a * c - b * s, y + h, z + a * s + b * c)
    block("Buildings", "Wall", x, z, y, wide, deep, high, turn)
    w, d = wide / 2 + .4, deep / 2 + .4
    face("Buildings", "Roof", [P(-w, high - .1, d), P(w, high - .1, d), P(w, high + up, 0), P(-w, high + up, 0)])
    face("Buildings", "Roof", [P(w, high - .1, -d), P(-w, high - .1, -d), P(-w, high + up, 0), P(w, high + up, 0)])
    for e in (-1, 1):
        q = [P(e * wide / 2, high, deep / 2), P(e * wide / 2, high, -deep / 2), P(e * wide / 2, high + up - .15, 0), P(e * wide / 2, high + up - .15, 0)]
        face("Buildings", "Wall", q if e > 0 else [q[1], q[0], q[2], q[3]])
    for a in np.linspace(-wide * .3, wide * .3, 3):
        for b, k in ((deep / 2 + .02, 1), (-deep / 2 - .02, -1)):
            q = [P(a - .6 * k, 1, b), P(a + .6 * k, 1, b), P(a + .6 * k, 2.1, b), P(a - .6 * k, 2.1, b)]
            face("Buildings", "Window", q)


def surroundings(tarmac):
    road = np.vstack([at(ROAD[:1]) + (at(ROAD[:1]) - at(ROAD[1:2])) * 9, at(ROAD), at(ROAD[-1:]) + (at(ROAD[-1:]) - at(ROAD[-2:-1])) * 9])
    strip = LineString(road).buffer(1.8, cap_style="flat")
    # The wood's edge, west of it (its floor goes on to the river).
    edge = at([(470, -900), (455, -300), (440, 0), (425, 200), (392, 330), (376, 520), (338, 650), (312, 790), (296, 960), (240, 1300), (150, 1900)])
    wood = Polygon(list(edge) + [(-70, 120), (-70, -90)])
    near = box(-30, -45, 70, 80); far = box(-90, -110, 130, 145)
    park_area = Polygon([(6, -46), (48, -38), (44, -29.5), (9, -34.5)])
    # The far side of the road: rough ground with a ditch, then the bank with houses on top of it.
    side = np.array([.88, .475]); along = np.array([-.475, .88]); foot = at([(925, 650)])[0]
    Q = lambda a, o: tuple(foot + side * o + along * a)
    beyond = Polygon([Q(-160, 1.9), Q(160, 1.9), Q(160, 34), Q(-160, 34)])
    ditch = LineString([Q(-150, 13), Q(-60, 15), Q(-20, 13.5), Q(10, 12), Q(40, 14), Q(150, 12)]).buffer(.7)
    bank = Polygon([Q(-160, 34), Q(160, 34), Q(160, 200), Q(-160, 200)])
    keep = box(0, 0, *SIZE)
    grass = near.difference(unary_union([wood, strip, park_area, beyond, bank]))
    flat("Ground_track", "Grass", grass.intersection(keep).difference(tarmac))
    flat("Ground_near", "Grass", grass.difference(keep).difference(tarmac))
    flat("Ground_near", "Woodland floor", wood.intersection(near).difference(tarmac))
    flat("Ground", "Woodland floor", wood.difference(near))
    flat("Ground", "Meadow", far.difference(unary_union([near, wood, strip, beyond, bank])))
    flat("Ground", "Rough grass", beyond.difference(unary_union([ditch, strip])))
    flat("Ground", "River", ditch, -.02)
    flat("Roads", "Road", strip); flat("Roads", "Gravel", park_area.difference(strip))
    flat("Fields", "Meadow", Point(20, 20).buffer(420).difference(unary_union([far, bank, beyond, wood])), -.05)
    top = 4.6
    for a in range(-160, 160, 20):
        A, B, C, D = Q(a, 34), Q(a + 20, 34), Q(a + 20, 45), Q(a, 45)
        P = lambda p, y: (p[0], y, p[1])
        face("Banks", "Bank", [P(B, 0), P(A, 0), P(D, top), P(C, top)])
        face("Banks", "Bank", [P(C, top), P(D, top), P(Q(a, 200), top), P(Q(a + 20, 200), top)])
    for a in np.arange(-120, 130, 13.0):
        for o in (58, 80):
            x, z = Q(a + rng.uniform(-3, 3), o + rng.uniform(-3, 3))
            house(x, z, top, np.arctan2(along[1], along[0]) + rng.choice([0, np.pi / 2]) + rng.normal(0, .06), rng.uniform(8, 11), rng.uniform(6.5, 8.5))
    # Bushes in the rough ground.
    for _ in range(150):
        a, o = rng.uniform(-75, 75), rng.uniform(6, 32)
        if abs(o - 13) < 2: continue
        x, z = Q(a, o); clump(x, z, rng.uniform(.6, 2.0), rng.uniform(1.4, 3.2), rng.choice(["Leaves light", "Leaves bamboo", "Leaves dark"]), 44, .28)
    # The wood: bamboo and trees along its edge, dark inside.
    w = LineString(edge)
    for d in np.arange(0, w.length, 1.9):
        p, q = np.array(w.interpolate(d).coords[0]), np.array(w.interpolate(d + .5).coords[0])
        if not -75 < p[1] < 95: continue
        n = np.array([-(q - p)[1], (q - p)[0]]); n /= np.linalg.norm(n); n = n if n[0] < 0 else -n
        for back in (1.0, 4.2):
            s = p + n * (back + rng.uniform(-.5, .5)); high = rng.uniform(5.5, 8.5) + back * .5
            clump(s[0], s[1], high, rng.uniform(3.4, 4.6), rng.choice(["Leaves bamboo", "Leaves dark", "Leaves bamboo", "Leaves oak"]), 170, .46)
    inside = np.array(LineString(edge).parallel_offset(3.2, "right").coords)
    if inside[:, 0].mean() > edge[:, 0].mean():
        inside = np.array(LineString(edge).parallel_offset(3.2, "left").coords)
    if inside[0][1] > inside[-1][1]: inside = inside[::-1]
    for a, b in zip(inside[:-1], inside[1:]):
        face("Tree_trunks", "Wood inside", [(b[0], -.1, b[1]), (a[0], -.1, a[1]), (a[0], 6.2, a[1]), (b[0], 6.2, b[1])])
    # The big trees: by the stand, along the wood, and round the field.
    for x, y, high, wide, mat in [(424, 548, 9.5, 7.6, "Leaves oak"), (420, 400, 10.5, 8.6, "Leaves dark"), (418, 235, 10.0, 8.5, "Leaves oak"), (402, 95, 9.0, 8.0, "Leaves oak"), (352, 905, 8.0, 7.0, "Leaves oak"),
                                  (1048, 118, 10.0, 9.5, "Leaves oak"), (1085, -55, 11.0, 10.0, "Leaves dark"), (1130, -190, 10.0, 9.0, "Leaves oak")]:
        px, pz = at([(x, y)])[0]; tree(px, pz, high, wide, mat, 760, .5)
    for _ in range(16):
        x, z = rng.uniform(-6, 60), rng.uniform(-78, -50); tree(x, z, rng.uniform(8, 12), rng.uniform(7, 10), rng.choice(["Leaves oak", "Leaves dark", "Leaves light"]), 240, .85)
    for _ in range(46):  # (the bamboo to the south)
        x, z = rng.uniform(-14, 34), rng.uniform(84, 98); clump(x, z, rng.uniform(7, 11), 5, "Leaves bamboo", 90, .75)
    for h in HEDGES:
        hedge(h)
    # More of the hedge along the road, each way.
    for i in range(1, 9):
        c = at([(674, 1030)])[0] + np.array([-.475, .88]) * 6.6 * i
        t = np.array([-.475, .88]); s = np.array([.88, .475])
        hedge([tuple((c + t * a + s * b) / PX + ORIGIN) for a, b in ((-2.4, -.85), (-2.4, .85), (2.4, .85), (2.4, -.85))])
    # Rocks along the edge of the car park.
    for u in np.linspace(0, 1, 46):
        x, z = 9 + 35 * u + rng.normal(0, .12), -33.6 + 5.0 * u + rng.normal(0, .15); r = rng.uniform(.18, .42)
        block("Rocks", "Rock", x, z, -.08, r * 2, r * 1.5, r * 1.2, rng.uniform(0, 3))
    fleet = cars()
    k = 0
    for u in (.08, .20, .29, .47, .60, .72, .86):
        x, z = 10 + 33 * u, -38.4 + 5.0 * u; park(fleet[k % len(fleet)], x, z, np.pi / 2 + .14); k += 1
    r = LineString(road)
    for d in (62.5, 71.0, 77.5, 96.0):
        p, q = np.array(r.interpolate(d).coords[0]), np.array(r.interpolate(d + 1).coords[0]); way = q - p
        s = np.array([-way[1], way[0]]); s = s if s[0] > 0 else -s
        park(fleet[k % len(fleet)], *(p + s * .75), np.arctan2(way[1], way[0]) + (np.pi if k % 2 else 0)); k += 1
    # Low hills all round, higher to the north.
    an = np.linspace(0, 2 * np.pi, 97)
    for radius, lift, seed in ((400, 11, 1.7), (415, 21, 4.1)):
        h = lift * (.55 + .28 * np.sin(an * 5 + seed) + .17 * np.sin(an * 13 + seed * 2)) * (1 + .9 * np.maximum(0, -np.sin(an)) ** 2)
        h[-1] = h[0]
        for i in range(96):
            A, B = [(20 + np.cos(an[k]) * radius, 20 + np.sin(an[k]) * radius) for k in (i, i + 1)]
            face("Hills", "Far hills", [(A[0], -2, A[1]), (B[0], -2, B[1]), (B[0], h[i + 1], B[1]), (A[0], h[i], A[1])])


def benches():
    """What they stand on: two long low benches of old planks on blocks, 62 cm high."""
    for b in BENCHES:
        (x, z0), (_, z1) = at(b); mid, long = (z0 + z1) / 2, z1 - z0
        for o in (-.135, 0, .135):
            block("Rostrum", "Old timber", x + o, mid, .555, .125, long, .065, 0, True)
        for z in np.linspace(z0 + .3, z1 - .3, 3):
            block("Rostrum", "Block", x, z, 0, .34, .20, .555)


# --- Writing it -----------------------------------------------------------------------

def write(path):
    blob = bytearray(); views, accs, images, textures, mats, meshes, nodes = [], [], [], [], [], [], []
    def view(data, target=None):
        while len(blob) % 4: blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), **({"target": target} if target else {})}); blob.extend(data); return len(views) - 1
    def acc(a, kind, target):
        a = np.ascontiguousarray(a); t = {"f": 5126, "u": 5125}[a.dtype.kind]
        accs.append({"bufferView": view(a.tobytes(), target), "componentType": t, "count": len(a), "type": kind, **({"min": a.min(0).tolist(), "max": a.max(0).tolist()} if kind == "VEC3" else {})}); return len(accs) - 1
    tex = {}
    def texture(f):
        if f not in tex:
            images.append({"name": os.path.basename(f)[:-4].split("_", 1)[1], "mimeType": "image/png", "bufferView": view(open(os.path.join(TRACKS, f), "rb").read())}); textures.append({"source": len(images) - 1, "sampler": 0}); tex[f] = len(textures) - 1
        return {"index": tex[f]}
    ids = {}
    def material(name):
        if name not in ids:
            if name in BORROWED:
                m = {k: v for k, v in BORROWED[name].items() if k != "extensions"}
            else:
                d = MATERIALS[name]
                m = {"name": name, "pbrMetallicRoughness": {"baseColorFactor": [*d["c"], 1], "metallicFactor": 0, "roughnessFactor": d.get("r", 1.0)}}
                if "t" in d: m["pbrMetallicRoughness"]["baseColorTexture"] = texture(d["t"])
                if "n" in d: m["normalTexture"] = texture(d["n"])
                if d.get("leaf"): m.update({"alphaMode": "MASK", "alphaCutoff": .5, "doubleSided": True})
            mats.append(m); ids[name] = len(mats) - 1
        return ids[name]
    total = 0
    for node in sorted(parts):
        prims = []
        for mat in parts[node]:
            p, n, uv, t, _ = parts[node][mat]; t = np.vstack(t); total += len(t)
            prims.append({"attributes": {"POSITION": acc(np.vstack(p).astype("<f4"), "VEC3", 34962), "NORMAL": acc(np.vstack(n).astype("<f4"), "VEC3", 34962), "TEXCOORD_0": acc(np.vstack(uv).astype("<f4"), "VEC2", 34962)},
                          "indices": acc(t.astype("<u4").reshape(-1), "SCALAR", 34963), "material": material(mat)})
        meshes.append({"name": node, "primitives": prims}); nodes.append({"name": node, "mesh": len(meshes) - 1})
    while len(blob) % 4: blob.append(0)
    j = {"asset": {"version": "2.0", "generator": "tools/takahashi/build_scenery.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes, "materials": mats, "textures": textures, "images": images,
         "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}], "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    text = json.dumps(j, separators=(",", ":")).encode(); text += b" " * (-len(text) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(blob), 0x004E4942) + blob)
    print("%d triangles, %.1f MB, %s" % (total, os.path.getsize(path) / 1e6, ", ".join(sorted(parts))))


if __name__ == "__main__":
    surroundings(track()); benches()
    write(os.path.join(TRACKS, "takahashi", "takahashi.glb"))

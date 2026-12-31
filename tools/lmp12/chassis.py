"""The 1:12 pan cars' chassis (the LMP12, LMGT3, GT12 and GT12 Evo): our own design, its layout and
sizes measured from Jon's photos of his car. No maker's parts, shapes or names.

    python tools/lmp12/chassis.py      (needs numpy and Pillow; run from the project)

Writes assets/models/<car>_chassis.glb. An alloy plate runs the length of it, under a rear pod that
floats on a ball joint and two side links: a carbon plate, the motor, the axle and a top plate. A
centre damper holds it as the car squats, two tubes across it and a spring each side as it rolls.
The front arms and side rails are carbon. The battery's across the middle, the speed controller
and receiver ahead of it, and the servo behind the front axle.
A motor's leads are at its endbell, the opposite end to its pinion (Joe's rule: tools/f1/README.md).

Laid out as the bodies are (stand_in.py), but in millimetres here. car_visual.gd moves its nodes:
Pod turns about its own place as the back wheels move, SteerLink slides across as they steer, and
each Hub goes with its wheel. tc_paint and tc_metal take the vertices' colours; carbon has a weave.
"""
import io, json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
FRONT, REAR = 110.0, -90.0
BALL = np.array([-34.0, 9.0, 0.0])      # what the pod turns about
SPUR, PINION = 41.0, 39.0               # the gears' middles, across the car
WEAVE = 5.0                             # mm of carbon to a repeat of its picture

BLACK, PLASTIC, RUBBER = (.022, .022, .025), (.035, .035, .038), (.018, .018, .02)
ALLOY, STEEL, BRASS = (.045, .045, .05), (.55, .56, .58), (.62, .47, .22)
LABEL, RED, ORANGE, WHITE = (.42, .43, .45), (.55, .03, .03), (.75, .11, .02), (.6, .6, .58)
CASE, COPPER = (.028, .03, .036), (.45, .17, .07)


# --- Making parts -------------------------------------------------------------------------
class Part:
    """A node's mesh: (points, normals, uvs, colours, faces) by material."""
    def __init__(self, at=(0, 0, 0)):
        self.at, self.parts = np.array(at, float), {}

    def add(self, mat, v, f, colour, smooth=False, uv=None):
        v = np.asarray(v, float); f = np.asarray(f, int)
        if not smooth:
            uv = None if uv is None else np.asarray(uv)[f].reshape(-1, 2)
            v = v[f].reshape(-1, 3); f = np.arange(len(v)).reshape(-1, 3)
        c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        n = np.zeros_like(v)
        for k in range(3):
            np.add.at(n, f[:, k], c)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        uv = np.zeros((len(v), 2)) if uv is None else uv
        self.parts.setdefault(mat, []).append((v, n, uv, np.tile(colour, (len(v), 1)), f))


def rounded(points, r=3.0, n=5):
    """An outline with its corners rounded off, r mm from each (or a third (x, z, r) of its own)."""
    p = [np.array(q[:2], float) for q in points]; out = []
    for i, q in enumerate(points):
        a, b, c = p[i - 1], p[i], p[(i + 1) % len(p)]
        k = q[2] if len(q) > 2 else r
        if k <= 0:
            out.append(b); continue
        s = b + (a - b) * min(0.48, k / np.linalg.norm(a - b)); e = b + (c - b) * min(0.48, k / np.linalg.norm(c - b))
        out += [(1 - t) ** 2 * s + 2 * t * (1 - t) * b + t * t * e for t in np.linspace(0, 1, n)]
    return np.array(out)


def both(right):
    """A symmetrical outline, from its right half (front to back)."""
    left = [(q[0], -q[1], *q[2:]) for q in reversed(right) if abs(q[1]) > 1e-6]
    return list(right) + left


def mirror(outline):
    return [(q[0], -q[1], *q[2:]) for q in reversed(outline)]


def ring(x, z, r, n=14):
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    return np.column_stack([x + r * np.cos(a), z + r * np.sin(a)])


def slot(a, b, r, n=7):
    """A long hole from a to b."""
    a, b = np.array(a, float), np.array(b, float); t = np.arctan2(*(b - a)[::-1])
    end = lambda p, s: [p + r * np.array([np.cos(k), np.sin(k)]) for k in np.linspace(s - np.pi / 2, s + np.pi / 2, n)]
    return np.array(end(b, t) + end(a, t + np.pi))


def area(p):
    return 0.5 * np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1])


def cross(a, b):
    return a[..., 0] * b[..., 1] - a[..., 1] * b[..., 0]


def triangles(outline, holes):
    """The outline's inside, less its holes, as triangles (ear clipping): the points, and the faces."""
    loop = [tuple(q) for q in (outline if area(outline) > 0 else outline[::-1])]
    for h in sorted(holes, key=lambda q: -q[:, 0].max()):
        h = h if area(h) < 0 else h[::-1]
        i = int(np.argmax(h[:, 0])); m = h[i]; L = np.array(loop); best = None
        for k in np.argsort(((L - m) ** 2).sum(1)):  # (joined to the nearest point it can see)
            a, b = L, np.roll(L, -1, 0)
            d1 = cross(b - a, m - a); d2 = cross(b - a, L[k] - a)
            d3 = cross(L[k] - m, a - m); d4 = cross(L[k] - m, b - m)
            if not np.any((d1 * d2 < -1e-9) & (d3 * d4 < -1e-9)):
                best = k; break
        loop = loop[:best + 1] + [tuple(q) for q in np.roll(h, -i, 0)] + [tuple(m)] + loop[best:]
    P = np.array(loop); left = list(range(len(P))); F = []
    while len(left) > 3:
        for j in range(len(left)):
            a, b, c = P[left[j - 1]], P[left[j]], P[left[(j + 1) % len(left)]]
            if cross(b - a, c - b) <= 1e-9:
                continue
            Q = P[left]
            inside = (cross(b - a, Q - a) > 1e-9) & (cross(c - b, Q - b) > 1e-9) & (cross(a - c, Q - c) > 1e-9)
            if not inside.any():
                F.append([left[j - 1], left[j], left[(j + 1) % len(left)]]); del left[j]; break
        else:
            del left[int(np.argmin([abs(cross(P[left[j]] - P[left[j - 1]], P[left[(j + 1) % len(left)]] - P[left[j]])) for j in range(len(left))]))]
    F.append(left)
    return P, np.array(F)


LEVEL = np.array([[1, 0, 0], [0, 0, 1], [0, 1, 0]], float)   # an outline's (along, across, up) as x, y, z: lying flat ...
UPRIGHT = np.array([[1, 0, 0], [0, 1, 0], [0, 0, 1]], float)  # ... standing along the car: (x, y, z)
ACROSS = np.array([[0, 0, 1], [0, 1, 0], [1, 0, 0]], float)   # ... and standing across it: (z, y, x)


def plate(m, outline, lo, hi, mat="carbon", colour=(1, 1, 1), holes=(), way=LEVEL):
    """A flat plate from lo to hi."""
    outline = np.asarray(outline, float)[:, :2]; holes = [np.asarray(h, float)[:, :2] for h in holes]
    P, F = triangles(outline, holes); flip = np.linalg.det(way) < 0
    put = lambda q, h: np.column_stack([q, np.full(len(q), h)]) @ way
    for h, up in ((hi, True), (lo, False)):
        f = F if up != flip else F[:, ::-1]
        m.add(mat, put(P, h), f, colour, uv=P / WEAVE)
    for loop, out in [(outline if area(outline) > 0 else outline[::-1], 1)] + [(h if area(h) < 0 else h[::-1], -1) for h in holes]:
        k = len(loop); V = np.concatenate([put(loop, lo), put(loop, hi)])
        f = np.array([[i, (i + 1) % k, i + k] for i in range(k)] + [[(i + 1) % k, (i + 1) % k + k, i + k] for i in range(k)])
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(loop, axis=0), axis=1))]) / WEAVE
        m.add(mat, V, f[:, ::-1] if flip else f, tuple(0.8 * c for c in colour), uv=np.concatenate([np.column_stack([run, np.zeros(k)]), np.column_stack([run, np.full(k, (hi - lo) / WEAVE)])]))


def box(m, lo, hi, colour, mat="tc_paint", r=0.8):
    """A box with its upright corners and top edge taken off."""
    lo, hi = np.array(lo, float), np.array(hi, float); r = min(r, *(0.3 * (hi - lo)))
    x0, y0, z0 = lo; x1, y1, z1 = hi
    ring_ = lambda k: [(x0 + r + k, z0 + k), (x1 - r - k, z0 + k), (x1 - k, z0 + r + k), (x1 - k, z1 - r - k), (x1 - r - k, z1 - k), (x0 + r + k, z1 - k), (x0 + k, z1 - r - k), (x0 + k, z0 + r + k)]
    V = np.array([(x, y, z) for y, k in ((y0, 0), (y1 - r, 0), (y1, r * 0.8)) for x, z in ring_(k)])
    F = [[a + i, a + 8 + i, a + (i + 1) % 8] for a in (0, 8) for i in range(8)] + [[a + (i + 1) % 8, a + 8 + i, a + 8 + (i + 1) % 8] for a in (0, 8) for i in range(8)]
    F += [[16, 16 + i + 1, 16 + i][::1] for i in range(1, 7)] + [[0, i, i + 1] for i in range(1, 7)]
    m.add(mat, V, F, colour)


def frame(d):
    d = np.asarray(d, float) / np.linalg.norm(d)
    a = np.cross(d, [0, 1, 0] if abs(d[1]) < 0.9 else [1, 0, 0]); a /= np.linalg.norm(a)
    return d, a, np.cross(d, a)


def turned(m, a, b, profile, colour, mat="tc_paint", n=16):
    """Something round, from a towards b: profile is [(share of the way, radius)]."""
    a, b = np.array(a, float), np.array(b, float); d, u, w = frame(b - a); t = np.linspace(0, 2 * np.pi, n + 1)
    for (s0, r0), (s1, r1) in zip(profile, profile[1:]):  # (each step creased from the next)
        V = np.concatenate([a + (b - a) * s + np.outer(np.cos(t), u) * r + np.outer(np.sin(t), w) * r for s, r in ((s0, max(r0, 1e-4)), (s1, max(r1, 1e-4)))])
        k = n + 1
        F = [[i, i + 1, i + k] for i in range(n)] + [[i + 1, i + 1 + k, i + k] for i in range(n)]
        m.add(mat, V, F, colour, True)


def rod(m, a, b, r, colour, mat="tc_paint", n=12):
    turned(m, a, b, [(0, 0), (0, r), (1, r), (1, 0)], colour, mat, n)


def ball(m, at, r, colour, mat="tc_paint", n=10):
    p, q = np.meshgrid(np.linspace(0, np.pi, n), np.linspace(0, 2 * np.pi, 2 * n), indexing="ij")
    V = np.stack([np.sin(p) * np.cos(q), np.cos(p), np.sin(p) * np.sin(q)], -1).reshape(-1, 3) * r + at
    k = 2 * n; F = [[i * k + j, (i + 1) * k + j + 1, (i + 1) * k + j] for i in range(n - 1) for j in range(k - 1)] + [[i * k + j, i * k + j + 1, (i + 1) * k + j + 1] for i in range(n - 1) for j in range(k - 1)]
    m.add(mat, V, F, colour, True)


def along(points, step=2.5):
    """A smooth line through them."""
    p = np.array(points, float); p = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]]); out = []
    for i in range(1, len(p) - 2):
        n = max(2, int(np.linalg.norm(p[i + 1] - p[i]) / step))
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t ** 2 + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return np.array(out + [p[-2]])


def wire(m, points, r, colour, mat="tc_paint", n=8, smooth=True):
    P = along(points) if smooth else np.array(points, float); d = np.gradient(P, axis=0); _, u, _ = frame(d[0]); V = []
    for q, k in zip(P, d):
        k = k / np.linalg.norm(k); u = u - k * (u @ k); u /= np.linalg.norm(u); w = np.cross(k, u)
        V.append([q + r * (np.cos(a) * u + np.sin(a) * w) for a in np.linspace(0, 2 * np.pi, n + 1)])
    k = n + 1; F = [[i * k + j, i * k + j + 1, (i + 1) * k + j] for i in range(len(P) - 1) for j in range(n)] + [[i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j] for i in range(len(P) - 1) for j in range(n)]
    m.add(mat, np.array(V).reshape(-1, 3), F, colour, True)


def spring(m, a, b, r, turns, thick, colour=STEEL):
    a, b = np.array(a, float), np.array(b, float); d, u, w = frame(b - a); t = np.linspace(0, 1, int(turns * 12) + 1)
    wire(m, [a + (b - a) * s + r * (np.cos(k) * u + np.sin(k) * w) for s, k in zip(t, t * turns * 2 * np.pi)], thick, colour, "tc_metal", 5, False)


def bolt(m, x, y, z, r=2.4, h=1.3, colour=BLACK, down=False):
    """A button head with its socket."""
    s = -1 if down else 1
    turned(m, (x, y, z), (x, y + s * h, z), [(0, r), (0.55, r), (1, r * 0.72), (1, r * 0.42), (0.5, r * 0.40), (0.5, 0)], colour, "tc_metal", 12)


def gear(m, z, at, teeth, r, wide, colour, mat, hub=3.0, holes=0):
    """A spur gear across the car at (x, y), with its teeth."""
    a = np.arange(teeth * 4) * 2 * np.pi / (teeth * 4); R = np.tile([r, r, r - 0.75, r - 0.75], teeth)
    o = np.column_stack([at[0] + R * np.cos(a), at[1] + R * np.sin(a)])
    cut = [ring(at[0] + r * 0.62 * np.cos(k), at[1] + r * 0.62 * np.sin(k), r * 0.17, 10) for k in np.arange(holes) * 2 * np.pi / max(holes, 1) + 0.3]
    plate(m, o, z - wide / 2, z + wide / 2, mat, colour, cut + [ring(*at, hub * 0.8, 10)], UPRIGHT)


def rod_end(m, at, way, r=2.5, colour=PLASTIC):
    """A ball end: a ring round a steel ball, lying across `way`."""
    at = np.array(at, float); d = np.asarray(way, float) / np.linalg.norm(way)
    turned(m, at - d * 1.6, at + d * 1.6, [(0, 1.5), (0, r), (1, r), (1, 1.5), (0, 1.5)], colour, n=14)
    ball(m, at, 1.75, STEEL, "tc_metal", 7)


def tube(m, a, b, colour=BLACK):
    """A damper: a rod sliding in a tube, with a ball end each end."""
    a, b = np.array(a, float), np.array(b, float); d = (b - a) / np.linalg.norm(b - a)
    turned(m, a + d * 2, b - d * 2, [(0, 1.6), (0.10, 1.6), (0.12, 2.9), (0.14, 3.1), (0.58, 3.1), (0.60, 2.6), (0.62, 1.7), (0.93, 1.7), (1.0, 1.5)], colour, "tc_metal")
    for p in (a, b):
        rod_end(m, p, (0, 1, 0))


# --- The car --------------------------------------------------------------------------------
def chassis(c):
    """What's fixed to the plate."""
    m = Part()
    lo = 4.0; top = lo + 2.0                         # the alloy plate
    main = rounded(both([(140, 0, 0), (140, 27, 6), (126, 36, 6), (96, 36, 10), (70, 45, 10), (52, 52, 7), (36, 51, 8), (24, 43, 8), (-20, 43, 8), (-68, 41, 8), (-88, 24, 8), (-104, 13, 6), (-104, 0, 0)]), 4)
    window = rounded([(-50, -28), (-50, 28), (-85, 24), (-85, -24)], 4)
    slots = [slot((14, s * 36), (4, s * 28), 3.0) for s in (-1, 1)] + [slot((-3, s * 36), (-13, s * 28), 3.0) for s in (-1, 1)]
    slots += [rounded([(118, -11), (118, 11), (98, 13), (98, -13)], 4), rounded([(-29, -6), (-29, 6), (-40, 6), (-40, -6)], 2.5)]
    plate(m, main, lo, top, "tc_metal", ALLOY, slots + [window])
    for s in (-1, 1):
        for x, z in ((132, 24), (104, 30), (52, 45), (44, 46), (-22, 37), (-64, 34)):
            turned(m, (x, lo - 0.05, s * z), (x, lo - 0.25, s * z), [(0, 2.6), (1, 2.3), (1, 1.2), (0.2, 1.1), (0.2, 0)], BLACK, "tc_metal", 12)

    # The front: a carbon plate out to the hubs, a bridge over it, the upper arms and the bumper.
    f = both([(152, 0, 0), (152, 37, 4), (141, 40, 4), (127, 30, 8), (119, 39, 7), (115.5, 57, 3), (106.5, 57, 3), (102, 40, 7), (90, 35, 6), (90, 24, 5), (103, 19, 6), (107, 0, 0)])
    plate(m, rounded(f, 5), 9.0, 11.0, holes=[slot((133, -14), (133, 14), 3.0), slot((143.5, -20), (143.5, -9), 2.6), slot((143.5, 20), (143.5, 9), 2.6), slot((110, 41), (109, 33), 2.5), slot((110, -41), (109, -33), 2.5)])
    plate(m, rounded(both([(128, 0, 0), (128, 12, 6), (131, 22, 6), (129, 32, 4), (120, 32, 4), (119, 22, 6), (120, 12, 6), (120, 0, 0)]), 4), 14.0, 16.0)
    plate(m, rounded(both([(113, 0, 0), (113, 13, 7), (104, 27, 8), (108, 44, 6), (113, 57, 2.5), (106, 58, 2.5), (100, 44, 6), (96, 27, 8), (106, 12, 7), (106, 0, 0)]), 5), 26.0, 28.0)
    for s in (-1, 1):
        for x, z, y0, y1 in ((125, 27, 11, 14), (104, 27, 11, 26.0), (100, 27, 6, 9), (133, 24, 6, 9)):
            rod(m, (x, y0, s * z), (x, y1, s * z), 2.9, ALLOY, "tc_metal")
        for x, z, y in ((125, 27, 16), (102, 27, 28.0), (108, 14, 11), (146, 31, 11)):
            turned(m, (x, y, s * z), (x, y + 0.5, s * z), [(0, 3.8), (1, 3.8), (1, 0)], ALLOY, "tc_metal"); bolt(m, x, y + 0.5, s * z, colour=STEEL if y > 15 else BLACK)
    nose = np.array(rounded([(151, -52, 5), (151, 52, 5), (164, 50, 6), (168, 38, 9), (168, -38, 9), (164, -50, 6)], 5))
    inner = [rounded([(153.8, z - 4.6), (153.8, z + 4.6), (164.8, z)] if k % 2 else [(165.2, z - 4.6), (165.2, z + 4.6), (154.2, z)], 1.4, 3) for k, z in enumerate(np.linspace(-36, 36, 13))]
    plate(m, nose, 5.0, 13.0, "tc_paint", PLASTIC, inner)

    # Side rails, and the frame across behind the battery that the tubes and posts hang on.
    rail = [(92, 31, 2), (92, 37, 2), (74, 41, 8), (56, 50, 8), (38, 51, 8), (20, 48, 8), (-24, 48, 6), (-30, 43, 3), (18, 42, 6), (38, 44, 8), (54, 43, 8), (72, 34, 8)]
    for o in (rail, mirror(rail)):
        plate(m, rounded(o, 5), 13.0, 15.0)
    back = both([(-27, 0, 0), (-27, 47, 3), (-34, 53, 4), (-37, 70, 3), (-50, 74, 3), (-52, 66, 3), (-46, 55, 6), (-43, 44, 5), (-38, 30, 6), (-38, 0, 0)])
    plate(m, rounded(back, 4), 13.0, 15.0, holes=[ring(-32, 0, 3), ring(-32.5, 15, 1.6, 8), ring(-32.5, -15, 1.6, 8)])
    for s in (-1, 1):
        for x, z in ((86, 34), (46, 47.5), (-26, 44), (22, 45)):
            rod(m, (x, top, s * z), (x, 13, s * z), 2.5, ALLOY, "tc_metal"); bolt(m, x, 15, s * z)
        # A side link: moulded, from the plate's shoulder back to the pod.
        a, b = np.array([43, 8.5, s * 55]), np.array([-44, 9.5, s * 50.5])
        for q in (a, b):
            turned(m, q - [0, 3, 0], q + [0, 3, 0], [(0, 0), (0, 4), (1, 4), (1, 1.5), (0.8, 1.5), (0.8, 0)], PLASTIC)
        plate(m, rounded([(40, s * 52.2), (40, s * 57.2), (6, s * 55.4), (-41, s * 53.0), (-41, s * 47.8), (6, s * 51.6)], 2), 7.0, 11.0, "tc_paint", PLASTIC)
        turned(m, a + [0, 3, 0], a + [0, 3.3, 0], [(0, 2.2), (1, 2.2), (1, 1.0), (0, 0.9)], STEEL, "tc_metal")
        # The tube across from the pod, its mount, and the side spring under that.
        tube(m, (-41, 24, s * 13), (-43.5, 22, s * 69.5))
        rod(m, (-43.5, 15, s * 69.5), (-43.5, 21, s * 69.5), 1.9, ALLOY, "tc_metal")
        spring(m, (-41, 12.5, s * 38), (-41, 20.5, s * 38), 3.0, 4.5, 0.42)
        turned(m, (-41, 20.5, s * 38), (-41, 24, s * 38), [(0, 0), (0, 4), (0.6, 4), (0.6, 2.2), (1, 2.2), (1, 0)], ALLOY, "tc_metal")
        # The body's posts, with their rests.
        for x, z, foot, high in ((-48.5, 70, 15, c["back"]), (147, 31, 11, c["front"])):
            r = 2.9; out = s * z
            turned(m, (x, foot, out), (x, high, out), [(0, 0), (0, 4.6), (0.10, 4.4), (0.12, r), (0.98, r), (1, r - 0.6), (1, 0)], PLASTIC)
            for k in np.arange(high - 3, foot + 12, -3.2):
                rod(m, (x, k, out - r - 0.03), (x, k, out + r + 0.03), 0.55, (.006, .006, .006), n=6)
            rest = c["rest_front"] if x > 0 else c["rest_back"]
            turned(m, (x, rest - 0.7, out), (x, rest + 0.7, out), [(0, r), (0, 5.6), (1, 5.6), (1, r)], PLASTIC)

    # The battery, across the car under two bands.
    x0, x1, h = -24.0, 23.0, top + 19.0
    box(m, (x0, top + 0.2, -44), (x1, h, 41), CASE, r=1.2)
    for x in (x0 + 7, x1 - 7):
        box(m, (x - 4.2, h - 0.1, -42), (x + 4.2, h + 0.12, 39), LABEL, r=0.2)
        box(m, (x - 2.0, h + 0.1, -30), (x + 2.0, h + 0.2, 8), (.07, .08, .10), r=0.1)
    box(m, (x0 + 6, h + 0.1, -41), (x0 + 8, h + 0.22, -35), RED, r=0.1); box(m, (x0 + 4, h + 0.1, -39), (x0 + 10, h + 0.22, -37), RED, r=0.1)
    for x in (-3.5, 3.5):
        wire(m, [(x, 13, -47), (x, h - 1, -45.6), (x, h + 1.0, -43), (x, h + 1.1, 0), (x, h + 1.0, 40), (x, h - 1, 42.6), (x, 13, 47)], 1.1, RUBBER)
        for s in (-1, 1):
            turned(m, (x, 12.4, s * 45.5), (x, 12.4, s * 49.5), [(0, 0), (0, 1.7), (1, 1.7), (1, 0)], PLASTIC)

    # The speed controller, the receiver and the servo.
    box(m, (31, top, -39), (63, top + 15, -5), CASE, "tc_metal", 1.0)
    box(m, (33, top + 15, -37), (61, top + 17, -7), BLACK, r=0.8)
    for k in range(6):
        box(m, (35 + 4.4 * k, top + 17, -35), (36.6 + 4.4 * k, top + 18.6, -9), ALLOY, "tc_metal", 0.3)
    box(m, (34, top + 0.2, 24), (60, top + 5, 38), (.012, .03, .018), r=0.3)
    for k, z in ((38, 27), (45, 31), (52, 28), (56, 34)):
        box(m, (k, top + 5, z), (k + 4, top + 6.1, z + 4), (.02, .02, .022), r=0.2)
    box(m, (35, top + 5, 33), (43, top + 11, 38), PLASTIC, r=0.4)
    s0, s1, sh = -6.0, 28.0, top + 19.0
    box(m, (67, top + 0.6, s0), (87, sh, s1), BLACK, r=1.0)
    for y in (top + 7, top + 12.5):                     # (its case's joints)
        box(m, (66.85, y, s0 - 0.1), (87.15, y + 0.35, s1 + 0.1), (.008, .008, .009), r=0.02)
    for z in (s0 - 5, s1):
        box(m, (80, top + 4, z), (83, top + 16, z + 5), BLACK, r=0.4); box(m, (77, top, z + 0.4), (80, top + 14, z + 4.6), PLASTIC, r=0.4)
        rod(m, (83, top + 12, z + 2.5), (84.2, top + 12, z + 2.5), 1.6, STEEL, "tc_metal")
    turned(m, (87, 15, 0), (92, 15, 0), [(0, 5.0), (0.4, 5.0), (0.4, 7.0), (1, 6.4), (1, 1.8), (0.8, 1.6), (0.8, 0)], WHITE)

    # The centre damper: from the pod's top plate down to a post ahead of the battery.
    tube(m, (-33, 42, 0), (29, 33, 0))
    turned(m, (29, top, 0), (29, 31.4, 0), [(0, 0), (0, 4), (0.12, 4), (0.14, 2.6), (0.94, 2.4), (1, 2.0)], ALLOY, "tc_metal")

    # Wires: three from the motor's endbell and two from the battery to the speed controller, and the thin ones.
    for k in range(3):
        z = -11.0 - 6.2 * k
        wire(m, [(-61.0 - 8 * k, 45 - 0.6 * k, -28.5), (-56 - 7 * k, 47.2, -33 - 1.5 * k), (-42 - 2 * k, 43.5, -35.5 - 3.5 * k), (-22, 34.5 + 0.6 * k, -32 - 4 * k), (4, 30.5 + 0.6 * k, z - 9), (24, 29.5, z - 1), (34.5, 24.5, z)], 1.55, RUBBER)
        ball(m, (34.5, 24, z), 2.2, STEEL, "tc_metal", 7)
    wire(m, [(-17, h + 1.5, -38), (-14, h + 6, -30), (-2, h + 5.5, -22), (12, h + 4.5, -26), (26, h + 4, -33), (34.5, 24, -34.5)], 1.6, ORANGE)
    wire(m, [(-17, h + 1.5, 34), (-8, h + 6.5, 30), (8, h + 5, 14), (22, h + 4, -1), (32, 27.5, -6), (34.5, 24, -8)], 1.6, RUBBER)
    for z, colour in ((-38, RED), (34, BLACK)):
        turned(m, (-17, h, z), (-17, h + 4.2, z), [(0, 0), (0, 5), (0.7, 5), (1, 4.2), (1, 2.0), (0.6, 1.8), (0.6, 0)], colour, "tc_metal")
    for k in range(5):
        wire(m, [(-60, 24, -34 - 0.2 * k), (-52, 28, -42 - 0.9 * k), (-38, 34, -44 - 1.1 * k), (-10, h + 3, -41 - 1.1 * k), (20, h - 1, -42 - 0.8 * k), (34, 16, -40.5)], 0.5, (.05, .05, .055), n=5)
    for k in range(3):
        wire(m, [(58, 20.5, -6), (62, 17, 4 + k), (62, 13, 14 + k), (52, 12 + 0.6 * k, 26), (42, 15, 34.2 + k)], 0.6, (.05, .05, .055), n=5)
        wire(m, [(67, 11, 24 + k), (62, 13, 27 + k), (54, 15, 34 + 0.7 * k), (40, 17, 34.5 + k), (39, 17, 35 + k)], 0.6, (.05, .05, .055), n=5)
    return m


def pod(c):
    """What turns with the back axle."""
    m = Part(BALL); h = c["axle"]; motor = (-69.0, h + 8.6)
    low = both([(-37, 0, 0), (-37, 9, 3), (-46, 14, 4), (-47, 37, 3), (-100, 37, 3), (-100, 26, 3), (-94, 20, 4), (-94, 0, 0)])
    plate(m, rounded(low, 4), 9.0, 11.0, holes=[rounded([(-51, -29), (-51, 29), (-86, 29), (-86, -29)], 4)])
    ball(m, BALL + [0, 1.5, 0], 3.4, STEEL, "tc_metal"); turned(m, BALL + [0, -3, 0], BALL + [0, 6, 0], [(0, 2), (0.6, 2), (0.6, 4.5), (0.9, 4.5), (1, 3.6), (1, 0)], ALLOY, "tc_metal")
    # The two sides: they hold the motor and the axle's bearings.
    side = [(-47, 11, 2), (-50, 24, 5), (-49, 41, 3), (-56, 44, 3), (-86, h + 9, 7), (-99, h + 8, 5), (-100, h - 6, 5), (-97, 11, 2)]
    for z in (-35.5, 30.0):
        cut = [ring(REAR, h, 6.2, 18)] + ([ring(*motor, 12.0, 24)] if z > 0 else [ring(*motor, 15.0, 24)])
        plate(m, rounded(side, 3), z, z + 4.0, "tc_metal", ALLOY, cut, UPRIGHT)
        turned(m, (REAR, h, z + 0.4), (REAR, h, z + 3.6), [(0, 3.1), (0, 6.1), (1, 6.1), (1, 3.1)], STEEL, "tc_metal", 20)
        for x in (-53, -94):
            bolt(m, x, 9, z + 2, down=True)
    # The top plate: a crossbar with an arm forward to the centre damper.
    t = both([(-29.5, 0, 0), (-29.5, 4, 3), (-38, 6, 6), (-47, 16, 8), (-46, 35.5, 3), (-56, 35.5, 3), (-55, 18, 6), (-53, 0, 0)])
    plate(m, rounded(t, 4), 43.5, 45.5, holes=[ring(-46, 6.5, 1.4, 8), ring(-46, -6.5, 1.4, 8)])
    for s in (-1, 1):
        turned(m, (-46, 45.5, s * 6.5), (-46, 46.1, s * 6.5), [(0, 3.4), (1, 3.4), (1, 1.6), (0.2, 1.5), (0.2, 0)], BRASS, "tc_metal")
        bolt(m, -51, 45.5, 32.0 if s > 0 else -33.5)
        rod(m, (-41, 11, s * 13), (-41, 22.6, s * 13), 1.9, ALLOY, "tc_metal")
    # The motor: a finned can between its endbell (the leads' end) and the pinion's.
    x, y = motor; can = 17.9
    turned(m, (x, y, -19), (x, y, 17), [(0, can)] + [q for k in range(12) for q in ((0.17 + k * 0.055, can), (0.17 + k * 0.055, can - 0.45), (0.197 + k * 0.055, can - 0.45), (0.197 + k * 0.055, can))] + [(1, can)], (.02, .02, .023), "tc_metal", 36)
    for z in (-19.6, 16.4):
        turned(m, (x, y, z), (x, y, z + 1.4), [(0, can - 2), (0, can + 0.15), (1, can + 0.15), (1, can - 2)], STEEL, "tc_metal", 36)
    turned(m, (x, y, -19), (x, y, -27.5), [(0, can - 3.5), (0.55, can - 3.5), (0.55, can - 0.8), (0.9, can - 1.2), (1, can - 3), (1, 0)], BLACK, "tc_paint", 32)
    turned(m, (x, y, 17), (x, y, 29.9), [(0, can - 4), (0.5, can - 4), (0.5, can - 0.6), (0.92, can - 0.6), (1, can - 2), (1, 0)], BLACK, "tc_metal", 32)
    for k in range(12):
        a = k * np.pi / 6
        for z0, z1 in ((-23.2, -19.4), (17.5, 23)):
            if k % 2 == 0:
                q = np.array([x + (can - 2) * np.cos(a), y + (can - 2) * np.sin(a)])
                rod(m, (*q, z0), (*q, z1), 1.7, BLACK, "tc_metal", 8)
            else:
                q = np.array([x + (can - 4.4) * np.cos(a), y + (can - 4.4) * np.sin(a)]); ball(m, (*q, (z0 + z1) / 2), 2.2, COPPER, "tc_metal", 6)
    for k in range(3):                                      # (its tabs)
        q = (x + 8 - 8 * k, y + 15.4 - 0.6 * k + (0 if k != 1 else 1.0)); box(m, (q[0] - 2.2, q[1] - 2.0, -30), (q[0] + 2.2, q[1] - 0.6, -25), STEEL, "tc_metal", 0.3); ball(m, (q[0], q[1] - 0.4, -28.5), 2.4, STEEL, "tc_metal", 7)
    rod(m, (x, y, 29), (x, y, 47), 1.6, STEEL, "tc_metal")
    gear(m, PINION + 2, motor, c["teeth"][0], c["teeth"][0] / 64 * 12.7, 7.0, BRASS, "tc_metal")
    turned(m, (x, y, 34), (x, y, 41), [(0, 0), (0, 4.6), (1, 4.6), (1, 0)], BRASS, "tc_metal")
    # The axle, and what holds the spur on it.
    rod(m, (REAR, h, -c["hub"] + 1), (REAR, h, c["hub"] - 1), 3.1, BLACK, "tc_metal")
    turned(m, (REAR, h, 34.5), (REAR, h, c["hub"]), [(0, 3), (0, 7), (0.35, 7), (0.35, 8.6), (0.7, 8.6), (0.7, 6), (1, 6), (1, 0)], ALLOY, "tc_metal", 20)
    turned(m, (REAR, h, -36), (REAR, h, -40), [(0, 3), (0, 5.4), (1, 5.4), (1, 3)], ALLOY, "tc_metal", 20)
    gear(m, SPUR, (REAR, h), c["teeth"][1], c["teeth"][1] / 64 * 12.7, 3.6, (.03, .03, .032), "tc_paint", 6.0, 6)
    # A brace behind the axle, and the motor's fan on it.
    bar = [(-99, -36, 2), (-99, 34, 2), (-105, 34, 2), (-106, -6, 3), (-106, -36, 2)]
    plate(m, rounded(bar, 2), h + 9, h + 14, "tc_paint", PLASTIC)
    for z in (-33.5, 32):
        bolt(m, -102, h + 14, z); rod(m, (-98, h + 5, z), (-98, h + 9, z), 2.6, PLASTIC)
    fz, fy = -19.0, h + 4.0
    o = rounded([(fz - 14, fy - 14, 3), (fz + 14, fy - 14, 3), (fz + 14, fy + 14, 3), (fz - 14, fy + 14, 3)], 3)
    plate(m, o, -115, -106, "tc_paint", PLASTIC, [ring(fz, fy, 12.4, 28)], ACROSS)
    turned(m, (-107, fy, fz), (-114, fy, fz), [(0, 0), (0, 5.2), (1, 5.2), (1, 0)], BLACK)
    for k in range(7):
        a = np.linspace(0, 0.62, 4) + k * 2 * np.pi / 7; V = [(xx, fy + r * np.sin(b), fz + r * np.cos(b)) for b, xx in zip(a, np.linspace(-108.5, -113, 4)) for r in (5, 11.8)]
        F = [[2 * i, 2 * i + 1, 2 * i + 2] for i in range(3)] + [[2 * i + 1, 2 * i + 3, 2 * i + 2] for i in range(3)]
        m.add("tc_paint", V, F + [q[::-1] for q in F], (.05, .05, .054))
    return m


def link():
    """The two track rods: they slide across together."""
    m = Part(); x = FRONT - 12.0
    for s in (-1, 1):
        a, b = np.array([x - 2, 24.0, s * 5.5]), np.array([x, 21.5, s * 55.0])
        d = (b - a) / np.linalg.norm(b - a)
        turned(m, a + d * 2, b - d * 2, [(0, 1.5), (0.05, 2.0), (0.34, 2.0), (0.36, 1.2), (0.42, 1.2), (0.43, 2.2), (0.55, 2.2), (0.56, 1.2), (0.62, 1.2), (0.64, 2.0), (0.95, 2.0), (1, 1.5)], PLASTIC)
        rod_end(m, a, (1, 0, 0)); rod_end(m, b, (0, 1, 0))
    plate(m, rounded([(-8.5, 21, 3), (8.5, 21, 3), (8.5, 27, 3), (4, 28, 3), (3, 15, 2), (-3, 15, 2), (-4, 28, 3), (-8.5, 27, 3)], 2), x - 5.5, x - 3.0, "tc_paint", WHITE, (), ACROSS)
    return m


def hub(c, front, s):
    """A wheel's hub, as it stands on the car: the front ones have the kingpin, its spring and the steering arm."""
    m = Part()
    if front:
        h, z = c["front_axle"], c["hub_front"]
        x = FRONT
        rod(m, (x, 10.5, s * 54), (x, 29, s * 54), 1.6, STEEL, "tc_metal")
        turned(m, (x, 14, s * 54), (x, 26, s * 54), [(0, 0), (0, 3.6), (0.2, 4.2), (0.8, 4.2), (1, 3.6), (1, 0)], ALLOY, "tc_metal")
        spring(m, (x, 11, s * 54), (x, 14.4, s * 54), 2.7, 3, 0.4)
        rod(m, (x, h, s * 54), (x, h, s * (z + 14)), 2.4, STEEL, "tc_metal")
        turned(m, (x, h, s * z), (x, h, s * (z + 4)), [(0, 0), (0, 4.8), (1, 4.8), (1, 0)], STEEL, "tc_metal")
        plate(m, rounded([(x + 2, s * 52), (x + 2, s * 57), (x - 13.5, s * 57.4), (x - 14, s * 52.4)], 2), 17.0, 19.4, "tc_paint", PLASTIC)
        rod(m, (x - 12, 19, s * 55), (x - 12, 21, s * 55), 1.4, STEEL, "tc_metal")
    else:
        h, z = c["axle"], c["hub"]
        turned(m, (REAR, h, s * (z - 6)), (REAR, h, s * (z + 3)), [(0, 3), (0, 6.5), (0.6, 6.5), (0.6, 10), (1, 10), (1, 0)], ALLOY, "tc_metal", 20)
    return m


# --- Writing it -----------------------------------------------------------------------------
def weave(n=64):
    """A twill carbon weave, as a small picture that repeats."""
    y, x = np.mgrid[0:n, 0:n] * 4 // n
    u, v = (np.mgrid[0:n, 0:n] % (n // 4) + 0.5) / (n // 4) * 2 - 1
    up = (x + y) % 4 < 2
    g = np.where(up, 0.062 * (1 - 0.5 * u ** 2), 0.030 * (1 - 0.45 * v ** 2))
    im = np.clip(np.stack([g, g, g * 1.06], -1) ** (1 / 2.2) * 255 * 0.86, 0, 255).astype(np.uint8)
    f = io.BytesIO(); Image.fromarray(im).save(f, "PNG", optimize=True)
    return f.getvalue()


MATERIALS = {"tc_paint": (0.0, 0.55), "tc_metal": (0.75, 0.38), "carbon": (0.0, 0.30)}


def save(path, nodes):
    blob, views, access, meshes, out = bytearray(), [], [], [], []
    def put(a, kind, target):
        blob.extend(b"\0" * (-len(blob) % 4)); views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target}); blob.extend(a.tobytes())
        e = {"bufferView": len(views) - 1, "componentType": {"float32": 5126, "uint32": 5125, "uint16": 5123, "uint8": 5121}[a.dtype.name], "count": len(a), "type": kind}
        if kind == "VEC3" and a.dtype == np.float32: e["min"], e["max"] = a.min(0).tolist(), a.max(0).tolist()
        if a.dtype == np.uint8: e["normalized"] = True
        access.append(e); return len(access) - 1
    count = 0
    for name, m in nodes.items():
        prims = []
        for mat, parts in m.parts.items():
            base = np.cumsum([0] + [len(p[0]) for p in parts]); v, n, uv, col = (np.concatenate([p[i] for p in parts]) for i in range(4)); f = np.concatenate([p[4] + b for p, b in zip(parts, base)])
            v = (v - m.at) / 1000.0; count += len(f)
            at = {"POSITION": put(v.astype(np.float32), "VEC3", 34962), "NORMAL": put(n.astype(np.float32), "VEC3", 34962), "COLOR_0": put(np.column_stack([np.clip(col, 0, 1) * 65535, np.full(len(col), 65535)]).astype(np.uint16), "VEC4", 34962)}
            access[-1]["normalized"] = True
            if mat == "carbon": at["TEXCOORD_0"] = put(uv.astype(np.float32), "VEC2", 34962)
            prims.append({"attributes": at, "indices": put(f.reshape(-1).astype(np.uint32), "SCALAR", 34963), "material": list(MATERIALS).index(mat)})
        meshes.append({"name": name, "primitives": prims}); out.append({"name": name, "mesh": len(meshes) - 1})
        if np.any(m.at): out[-1]["translation"] = (m.at / 1000.0).tolist()
    blob.extend(b"\0" * (-len(blob) % 4)); png = weave(); views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(png)}); blob.extend(png); blob.extend(b"\0" * (-len(blob) % 4))
    mats = [{"name": k, "pbrMetallicRoughness": {"baseColorFactor": [1, 1, 1, 1], "metallicFactor": a, "roughnessFactor": b}, "doubleSided": True} for k, (a, b) in MATERIALS.items()]
    mats[2]["pbrMetallicRoughness"]["baseColorTexture"] = {"index": 0}
    doc = {"asset": {"version": "2.0", "generator": "tools/lmp12/chassis.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(out)))}], "nodes": out, "meshes": meshes, "materials": mats,
           "images": [{"name": "carbon", "bufferView": len(views) - 1, "mimeType": "image/png"}], "samplers": [{"wrapS": 10497, "wrapT": 10497, "magFilter": 9729, "minFilter": 9987}], "textures": [{"source": 0, "sampler": 0}],
           "accessors": access, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    j = json.dumps(doc, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    Path(path).write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(blob)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob))
    print(Path(path).name, count, "triangles", round(len(blob) / 1e6, 2), "MB")


# axle, front_axle: the wheels' middles; hub, hub_front: where each wheel's inside is, out from the middle; front, back: how
# high the body's posts are, and rest_: where it sits on them; teeth: the pinion and the spur, as the class starts.
CARS = {
    "lmp12": {"axle": 20.75, "front_axle": 20.25, "hub": 53.0, "hub_front": 60.5, "front": 42.0, "back": 71.0, "rest_front": 20.0, "rest_back": 44.0, "teeth": (39, 76)},
    "lmgt3": {"axle": 21.5, "front_axle": 21.5, "hub": 53.0, "hub_front": 60.5, "front": 28.5, "back": 48.0, "rest_front": 24.5, "rest_back": 43.5, "teeth": (40, 77)},
    "gt12": {"axle": 20.75, "front_axle": 20.25, "hub": 58.0, "hub_front": 57.5, "front": 28.5, "back": 48.0, "rest_front": 24.5, "rest_back": 43.5, "teeth": (38, 76)},
    "gt12evo": {"axle": 20.75, "front_axle": 20.25, "hub": 60.0, "hub_front": 60.5, "front": 28.5, "back": 48.0, "rest_front": 24.5, "rest_back": 43.5, "teeth": (46, 72)},
}

if __name__ == "__main__":
    for car, c in CARS.items():
        save(ROOT / f"assets/models/{car}_chassis.glb", {"Chassis": chassis(c), "Pod": pod(c), "SteerLink": link(),
             "HubFR": hub(c, True, 1), "HubFL": hub(c, True, -1), "HubRR": hub(c, False, 1), "HubRL": hub(c, False, -1)})

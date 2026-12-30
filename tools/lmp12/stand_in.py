"""The LMP12's body: a closed prototype of our own, its sizes measured from Jon's photos of his
car's, on foam-tyred wheels. (Its chassis is chassis.py's.)

    python tools/lmp12/stand_in.py      (needs numpy and Pillow; run from the project)

Writes assets/models/lmp12_car.glb, lmp12_car_hi.glb (finer, open at the back and with its clips) and assets/textures/livery/lmp12_<colour>.jpg.
Metres, nose along +x, y up, +z right; the origin is the ground under the centre of mass.
The WheelFR/FL/RR/RL nodes must match CarSetup.derive().lmp12.
"""
import json, struct
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
FRONT, REAR = 0.110, -0.090            # axles
WHEEL = 0.02075                         # the back ones' radius (41.5 mm)
WHEEL_F = 0.02025                       # and the front ones' (40.5 mm)
# The body: 325 mm long and 172 wide, 57 high at the roof, 52 over the front wheels, 64 at the back of the
# deck and 78 at the side dams, which stand flat for the last 80 mm and then come down to a waist.
NOSE, TAIL, HALF = 0.175, -0.150, 0.0860
WIDE_F, WIDE_R = 0.026, 0.039           # tyres
OUT = 0.0848                            # their outer faces, inside the shell


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bump(v, mid, half):
    return np.clip(1 - ((v - mid) / half) ** 2, 0, 1) ** 1.5


def curve(points, x):
    p = np.array(sorted(points)); X, Y = p.T
    x = np.clip(np.asarray(x, float), X[0], X[-1]); i = np.clip(np.searchsorted(X, x) - 1, 0, len(X) - 2)
    d = np.diff(Y) / np.diff(X); m = np.concatenate([[d[0]], np.where(d[1:] * d[:-1] > 0, 2 * d[1:] * d[:-1] / np.where(d[1:] + d[:-1] == 0, 1, d[1:] + d[:-1]), 0), [d[-1]]])
    h = X[i + 1] - X[i]; t = (x - X[i]) / h
    return (1 + 2 * t) * (1 - t) ** 2 * Y[i] + t * (1 - t) ** 2 * h * m[i] + t * t * (3 - 2 * t) * Y[i + 1] + t * t * (t - 1) * h * m[i + 1]


# Lines along the car: its middle, over its front wheels, its edge, and the cockpit's roof and half its width.
MIDDLE = [(0.175, 0.0105), (0.160, 0.0180), (0.130, 0.0285), (0.100, 0.0335), (0.060, 0.0345), (0.020, 0.0350), (-0.015, 0.0390), (-0.045, 0.0495), (-0.070, 0.0540), (-0.100, 0.0570), (-0.132, 0.0590), (-0.143, 0.0605), (-0.150, 0.0640)]
WINGS = [(0.175, 0.0095), (0.166, 0.0140), (0.150, 0.0290), (0.130, 0.0455), (0.112, 0.0520), (0.094, 0.0505), (0.060, 0.0430), (0.020, 0.0370), (-0.010, 0.0360), (-0.045, 0.0480), (-0.070, 0.0560), (-0.090, 0.0590), (-0.125, 0.0612), (-0.143, 0.0615), (-0.150, 0.0640)]
ROOF = [(0.138, 0.0200), (0.128, 0.0290), (0.100, 0.0420), (0.072, 0.0535), (0.048, 0.0572), (0.020, 0.0560), (-0.030, 0.0535), (-0.080, 0.0560), (-0.112, 0.0560)]
CAB = [(0.138, 0.0030), (0.124, 0.0110), (0.100, 0.0205), (0.066, 0.0275), (0.040, 0.0285), (0.000, 0.0230), (-0.050, 0.0125), (-0.112, 0.0040)]
DAM = 0.0780


def cockpit(x, z):
    """The cockpit's height there, and how far across it that is (1: its foot)."""
    q = np.abs(z) / curve(CAB, x)
    keel = 0.0014 * np.exp(-(z / 0.0022) ** 2) * smooth(0.10, 0.03, x)    # (a crease down its middle)
    return 0.012 + (curve(ROOF, x) + keel - 0.012) * np.maximum(1 - np.minimum(q, 1) ** 2.6, 0) ** 0.62 - 0.05 * np.maximum(q - 1, 0), q


def top(x, z):
    """How high the body is."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)); az = np.abs(z)
    out = smooth(0.030, 0.063, az)
    y = curve(MIDDLE, x) * (1 - out) + curve(WINGS, x) * out
    # Ridges from the cockpit down the nose, a gutter outside them, and a dish between the back wheels.
    y = y + 0.0032 * np.exp(-((az - 0.0085 - 0.05 * (0.15 - x)) / 0.0040) ** 2) * smooth(0.090, 0.125, x) * smooth(0.175, 0.150, x)
    y = y - 0.0024 * np.exp(-((az - 0.042) / 0.012) ** 2) * bump(x, 0.080, 0.085)
    y = y - 0.0032 * smooth(0.050, 0.026, az) * bump(x, -0.122, 0.026) + 0.0028 * np.exp(-((az - 0.060) / 0.013) ** 2) * bump(x, -0.088, 0.046)
    cab, q = cockpit(x, z)
    k = 0.0050
    both = 0.5 * (y + cab + np.sqrt((y - cab) ** 2 + k * k)) - 0.18 * k
    return y + (np.maximum(both, y) - y) * smooth(-0.112, -0.085, x) * (x < 0.138)


def half_width(x):
    nose = 0.0150 * smooth(0.142, 0.156, x) + 0.0060 * smooth(0.166, NOSE, x) ** 2
    return HALF - nose - 0.0035 * bump(x, 0.012, 0.075)


def glass(V):
    """Above 0 where the cockpit's windows are: one each side, meeting at a thin pillar ahead of it."""
    x, y, z = V.T
    cab, q = cockpit(x, z); az = np.abs(z)
    line = curve([(0.132, 0.10), (0.112, 0.30), (0.085, 0.56), (0.050, 0.72), (0.012, 0.86)], x)   # (the roof's edge comes down behind)
    return np.minimum.reduce([(q - line) * 0.022, (0.945 - 0.06 * smooth(0.09, 0.03, x) - q) * 0.022, x - 0.016, 0.1285 - x, az - 0.0009])


def patch(m, mat, over, x, z, lift=0.0007, skew=0.0, side=1, n=9):
    """Something lying on the body: x and z from and to; skew leans it back as it goes out."""
    a, b = np.meshgrid(np.linspace(*x, n), np.linspace(*z, n), indexing="ij")
    a = a - skew * (b - z[0])
    v = np.stack([a, over(a, b) + lift, side * b], -1).reshape(-1, 3)
    m.add(mat, v, grid(n, n, side == -1), paint_uv(v))


def panel(m, mat, wide, x, y, side, lean=0.0, n=9):
    """The same on its side: x and y from and to; lean slants it."""
    a, b = np.meshgrid(np.linspace(*x, n), np.linspace(*y, n), indexing="ij")
    a = a + lean * (b - y[0])
    v = np.stack([a, b, side * (wide(a) + 0.0019)], -1).reshape(-1, 3)
    m.add(mat, v, grid(n, n, side == 1), paint_uv(v))


def clip(V, F, g):
    """Cuts triangles along g = 0: the mesh's points with the new ones, and the faces where g > 0 and where it isn't."""
    V = list(map(tuple, V)); g = list(g); cut = {}
    def between(a, b):
        k = (min(a, b), max(a, b))
        if k not in cut:
            t = g[a] / (g[a] - g[b])
            V.append(tuple(np.array(V[a]) + t * (np.array(V[b]) - np.array(V[a])))); g.append(0.0)
            cut[k] = len(V) - 1
        return cut[k]
    yes, no = [], []
    for f in F:
        up = [g[i] > 0 for i in f]
        if all(up): yes.append(f); continue
        if not any(up): no.append(f); continue
        k = up.index(True) if sum(up) == 1 else up.index(False)
        a, b, c = f[k], f[(k + 1) % 3], f[(k + 2) % 3]
        p, q = between(a, b), between(a, c)
        one, two = (yes, no) if up[k] else (no, yes)
        one.append([a, p, q]); two += [[p, b, c], [p, c, q]]
    return np.array(V), np.array(yes).reshape(-1, 3), np.array(no).reshape(-1, 3)


def add_top(m, V, F, g, uv):
    """The upper surface, painted but for its windows (smoothed as one, or the cut would show as a crease)."""
    P, windows, painted = clip(V, F, g)
    whole = np.concatenate([painted, windows]); n = np.zeros_like(P)
    face = np.cross(P[whole[:, 1]] - P[whole[:, 0]], P[whole[:, 2]] - P[whole[:, 0]])
    for k in range(3):
        np.add.at(n, whole[:, k], face)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    for mat, faces in (("LmpLivery", painted), ("Glass", windows)):
        m.parts.setdefault(mat, []).append((P.astype(np.float32), n.astype(np.float32), uv(P).astype(np.float32), faces))


def skirt(x):
    """The bottom edge of the sides: 5 mm up, and over the wheels."""
    y = np.full_like(x, 0.005)
    for at in (FRONT, REAR):
        r = WHEEL + 0.0035
        y = np.maximum(y, np.where(np.abs(x - at) < r, WHEEL + np.sqrt(np.maximum(0, r * r - (x - at) ** 2)), 0.005))
    return y


class Mesh:
    def __init__(self):
        self.parts = {}

    def add(self, mat, v, f, uv=None, crease=False):
        v = np.asarray(v, np.float32); f = np.asarray(f, np.int64)
        uv = np.zeros((len(v), 2), np.float32) if uv is None else np.asarray(uv, np.float32)
        if crease:
            v, uv, f = v[f].reshape(-1, 3), uv[f].reshape(-1, 2), np.arange(f.size).reshape(-1, 3)
        n = np.zeros_like(v)
        c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        for k in range(3):
            np.add.at(n, f[:, k], c)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        self.parts.setdefault(mat, []).append((v, n.astype(np.float32), uv, f))

    def box(self, mat, lo, hi):
        lo, hi = np.array(lo), np.array(hi)
        v = [[(lo, hi)[i][0], (lo, hi)[j][1], (lo, hi)[k][2]] for i in (0, 1) for j in (0, 1) for k in (0, 1)]
        f = [[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1], [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]]
        v = np.array(v)
        self.add(mat, v, f, paint_uv(v), True)


def paint_uv(v):
    """The livery is laid on from above: u along the car from its tail, v across it."""
    v = np.asarray(v)
    return np.stack([(v[:, 0] - TAIL) / (NOSE - TAIL), 0.5 + v[:, 2] / 0.19], 1)


def grid(nx, nz, flip=False):
    i, j = np.meshgrid(np.arange(nx - 1), np.arange(nz - 1), indexing="ij")
    a = (i * nz + j).ravel(); b = a + 1; c = a + nz; d = c + 1
    f = np.concatenate([np.stack([a, b, d], 1), np.stack([a, d, c], 1)])
    return f[:, ::-1] if flip else f


def body(fine=False):
    """The whole body. fine: the detailed one, open at the back (the other's is closed off, as it has no chassis)."""
    m = Mesh()
    x = np.unique(np.round(np.concatenate([np.linspace(TAIL, NOSE, 190 if fine else 84), NOSE - 0.03 * np.linspace(0, 1, 16) ** 2, TAIL + 0.012 * np.linspace(0, 1, 7)]), 6))
    s = np.linspace(-1, 1, 139 if fine else 73)
    X = np.repeat(x[:, None], len(s), 1); Z = half_width(x)[:, None] * s[None]
    Y = top(X, Z)
    # (rounded off towards the edges, less where the side dams stand)
    Y -= (0.0095 - 0.0070 * smooth(-0.02, -0.06, x))[:, None] * smooth(0.90, 1.0, np.abs(s)[None]) ** 1.5 * smooth(NOSE, 0.150, x)[:, None]
    V = np.stack([X, Y, Z], -1).reshape(-1, 3)
    F = grid(len(x), len(s))
    add_top(m, V, F, glass(V), paint_uv)
    under = V.copy(); under[:, 1] -= 0.001
    m.add("Underside", under, F[:, ::-1])
    # Sides, cut out over the wheels, with a panel pressed into each behind the front wheel.
    a = np.linspace(TAIL, NOSE, 420 if fine else 260)
    low = np.maximum(skirt(a), 0.0052 + 0.004 * smooth(-0.118, TAIL, a))
    h = half_width(a); rows = 15 if fine else 7
    for side in (0, -1):
        way = -1 if side == 0 else 1
        crest = np.interp(a, x, Y[:, side]); foot = np.minimum(low, crest - 0.0005); W = []
        for t in np.linspace(0, 1, rows):
            y = crest + (foot - crest) * t
            press = np.clip(np.minimum.reduce([(a + 0.052) - 0.9 * (y - 0.012), 0.072 - a - 0.6 * np.maximum(0.024 - y, 0), y - 0.0105, 0.0308 - 0.023 * a - y]) / 0.0022, 0, 1)
            W.append(np.stack([a, y, way * (h - 0.0016 * press * press * (3 - 2 * press) + 0.0006 * np.sin(np.pi * t))], 1))
        W = np.stack(W, 1).reshape(-1, 3)
        m.add("LmpLivery", W, grid(len(a), rows, side == 0), paint_uv(W))
        inner = W - [0, 0, way * 0.0009]
        m.add("Underside", inner, grid(len(a), rows, side != 0))
        # The side dams: flat along the top, then down to the waist.
        b = np.unique(np.concatenate([np.linspace(TAIL, -0.004, 60), [-0.0705, -0.0700, -0.0695]]))
        foot = np.interp(b, x, Y[:, side]) - 0.001
        head = np.minimum(DAM - 0.004 * smooth(TAIL + 0.006, TAIL, b) ** 2, DAM - 0.72 * np.maximum(b + 0.0700, 0)); head = np.maximum(foot + 0.0003, head)
        for inside in (0, 1):
            z = (np.interp(b, a, h) - 0.0011 * inside) * way
            W = np.stack([np.stack([b, head, z], 1), np.stack([b, foot, z], 1)], 1).reshape(-1, 3)
            m.add("LmpLivery", W, grid(len(b), 2, (side == 0) != bool(inside)), paint_uv(W))
        z = np.interp(b, a, h) * way
        W = np.stack([np.stack([b, head, z], 1), np.stack([b, head, z - 0.0011 * way], 1)], 1).reshape(-1, 3)
        m.add("LmpLivery", W, grid(len(b), 2, side == 0), paint_uv(W), True)
    for end in (0, -1):
        edge = np.stack([X[end], Y[end], Z[end]], 1)
        w = edge.copy(); w[:, 1] = edge[:, 1] - 0.0035 if end == 0 else 0.0052
        parts = [("LmpLivery", edge, w)]
        if end == 0 and not fine:
            b = w.copy(); b[:, 1] = 0.012; parts.append(("Underside", w, b))
        for mat, p, q in parts:
            W = np.stack([p, q], 1).reshape(-1, 3); f = grid(len(s), 2)
            way = np.cross(W[f[:, 1]] - W[f[:, 0]], W[f[:, 2]] - W[f[:, 0]])[:, 0].sum()
            m.add(mat, W, f if (way > 0) == (end == -1) else f[:, ::-1], paint_uv(W))  # (facing out)
    # Lamps in the front wings, and a strip of them across the back.
    for side in (-1, 1):
        patch(m, "Lamp", top, (0.1405, 0.1540), (0.0545, 0.0655), skew=0.75, side=side)
        patch(m, "Tail", top, (TAIL + 0.0012, TAIL + 0.0040), (0.050, 0.076), side=side)
        for k in range(3):
            patch(m, "Underside", top, (0.0930 + 0.0070 * k, 0.0962 + 0.0070 * k), (0.056, 0.073), skew=0.12, side=side)
        if fine:                       # the clips through the chassis's posts
            for px, pz, tint in ((0.147, 0.031, "Clip"), (-0.0485, 0.070, "Clip")):
                y = float(top(px, pz)) + 0.0032; t = np.linspace(0, 2 * np.pi, 40)
                loop = np.stack([px + 0.0036 * np.sin(2 * t) * (0.6 + 0.4 * np.cos(t)), y + 0.0004 * np.sin(t), side * pz + 0.0098 * np.cos(t) - 0.002], 1)
                ringed(m, tint, loop, 0.00055)
    return m


def ringed(m, mat, loop, r, n=6):
    """A closed wire along these points."""
    d = np.roll(loop, -1, 0) - np.roll(loop, 1, 0); d /= np.linalg.norm(d, axis=1, keepdims=True)
    u = np.cross(d, [0, 1, 0]); u /= np.linalg.norm(u, axis=1, keepdims=True); w = np.cross(d, u); a = np.linspace(0, 2 * np.pi, n + 1)
    V = loop[:, None] + r * (np.cos(a)[None, :, None] * u[:, None] + np.sin(a)[None, :, None] * w[:, None]); V = np.concatenate([V, V[:1]])
    m.add(mat, V.reshape(-1, 3), grid(len(V), n + 1, True))


def floor():
    """Under the shell when it's lifted off: a flat carbon plate, a cell, a motor and an axle."""
    m = Mesh()
    m.box("Underside", (-0.055, 0.0036, -0.040), (0.125, 0.0061, 0.040))
    m.box("Underside", (-0.118, 0.0040, -0.036), (-0.050, 0.0064, 0.036))
    m.box("Cell", (-0.030, 0.0062, -0.024), (0.064, 0.0250, 0.024))
    m.box("Motor", (-0.076, 0.0075, -0.026), (-0.042, 0.0400, 0.022))
    m.box("Motor", (REAR - 0.003, WHEEL - 0.003, -0.054), (REAR + 0.003, WHEEL + 0.003, 0.054))
    m.box("Motor", (FRONT - 0.004, WHEEL - 0.003, -0.062), (FRONT + 0.004, WHEEL + 0.003, 0.062))
    return m


def wheel(wide, WHEEL=None, spokes=6):
    """A foam tyre on a black rim, open right through: six spokes just inside its outer face (+wide/2), or a
    deep dish with its web at the far side, as the back ones are (spokes=0)."""
    WHEEL = WHEEL or globals()["WHEEL"]
    m = Mesh()
    n = 48
    a = np.linspace(0, 2 * np.pi, n + 1)
    def turn(mat, prof):  # (each step creased from the next)
        for p in zip(prof, prof[1:]):
            q = np.array(p)
            V = np.stack([np.outer(q[:, 0], np.cos(a)), np.outer(q[:, 0], np.sin(a)), np.repeat(q[:, 1:2], n + 1, 1)], -1).reshape(-1, 3)
            m.add(mat, V, grid(2, n + 1))
    h = wide / 2; rim = WHEEL - (0.0047 if spokes else 0.0056)
    turn("Foam", [[rim, -h], [WHEEL - 0.0012, -h], [WHEEL - 0.0003, -h + 0.0004], [WHEEL, -h + 0.0012], [WHEEL, h - 0.0012], [WHEEL - 0.0003, h - 0.0004], [WHEEL - 0.0012, h], [rim, h]])
    bore = rim - 0.0012
    turn("Rim", [[rim + 0.0002, h - 0.0002], [rim, h + 0.0005], [bore, h + 0.0003], [bore - 0.0004, h - 0.0010], [bore - 0.0004, -h + 0.0005], [rim + 0.0002, -h - 0.0002]])
    face = h - 0.0030 if spokes else -h + 0.0120     # where the web is
    hub = 0.0046 if spokes else 0.0062
    turn("Rim", [[0.0002, face - 0.0045], [hub, face - 0.0045], [hub, face + 0.0012], [hub - 0.0008, face + 0.0016], [0.0002, face + 0.0016]])
    arms = spokes or 5
    for k in range(arms):
        t = k * 2 * np.pi / arms; c, s = np.cos(t), np.sin(t)
        # Each spoke: wide at the rim, waisted at the middle.
        r = np.array([hub - 0.0006, hub + 0.0020, 0.5 * (hub + bore), bore - 0.0018, bore])
        w = np.array([0.0019, 0.0016, 0.0015, 0.0022, 0.0042]) * (1 if spokes else 1.6)
        up = np.array([0.0010, 0.0012, 0.0008, 0.0004, 0.0004])
        turn_ = lambda q: np.stack([q[:, 0] * c - q[:, 1] * s, q[:, 0] * s + q[:, 1] * c, q[:, 2]], 1)
        rows = [turn_(np.stack([r, y * w, face + z * up - (0.0022 if z == 0 else 0)], 1)) for y, z in ((-1, 0), (-1, 1), (1, 1), (1, 0))]
        for p, q in zip(rows, rows[1:] + rows[:1]):
            m.add("Rim", np.stack([p, q], 1).reshape(-1, 3), grid(len(r), 2, True), None, True)
    # The nut, and the end of the axle.
    b = np.linspace(0, 2 * np.pi, 7)
    V = np.concatenate([np.stack([0.0026 * np.cos(b), 0.0026 * np.sin(b), np.full(7, face + z)], 1) for z in (0.0014, 0.0038)] + [[[0, 0, face + 0.0038]]])
    m.add("Nut", V, [[i, i + 1, i + 8] for i in range(6)] + [[i, i + 8, i + 7] for i in range(6)] + [[7 + i, 8 + i, 14] for i in range(6)], None, True)
    turn("Nut", [[0.0014, face + 0.0036], [0.0014, face + 0.0052], [0.0001, face + 0.0052]])
    return m


MATERIALS = {"LmpLivery": ([1, 1, 1], 0, 0.3), "Underside": ([0.014, 0.014, 0.0155], 0, 0.62), "Glass": ([0.02, 0.025, 0.03], 0.1, 0.12),
             "Foam": ([0.028, 0.028, 0.03], 0, 0.96), "Rim": ([0.022, 0.022, 0.025], 0, 0.38), "Nut": ([0.55, 0.56, 0.58], 0.8, 0.35), "Dark": ([0.03, 0.03, 0.033], 0, 0.7),
             "Clip": ([0.75, 0.55, 0.02], 0, 0.45), "Lamp": ([0.85, 0.88, 0.92], 0.1, 0.15), "Tail": ([0.5, 0.01, 0.01], 0, 0.3), "Cell": ([0.10, 0.11, 0.13], 0, 0.5), "Motor": ([0.35, 0.36, 0.38], 0.6, 0.4)}


def save(path, meshes, points):
    blob, views, access = b"", [], []
    names = list(MATERIALS)
    def put(a, kind, target):
        nonlocal blob
        blob += b"\0" * (-len(blob) % 4)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": target})
        blob += a.tobytes()
        e = {"bufferView": len(views) - 1, "componentType": 5125 if a.dtype == np.uint32 else 5126, "count": a.shape[0], "type": kind}
        if kind == "VEC3":
            e["min"], e["max"] = a.min(0).tolist(), a.max(0).tolist()
        access.append(e)
        return len(access) - 1
    out, nodes = [], []
    for name, m in meshes.items():
        prims = []
        for mat, parts in m.parts.items():
            base = np.cumsum([0] + [len(p[0]) for p in parts])
            v, n, uv = (np.concatenate([p[i] for p in parts]).astype(np.float32) for i in range(3))
            f = np.concatenate([p[3] + b for p, b in zip(parts, base)])
            used, back = np.unique(f, return_inverse=True)
            prims.append({"attributes": {"POSITION": put(v[used], "VEC3", 34962), "NORMAL": put(n[used], "VEC3", 34962), "TEXCOORD_0": put(uv[used], "VEC2", 34962)},
                          "indices": put(back.reshape(-1).astype(np.uint32), "SCALAR", 34963), "material": names.index(mat)})
        out.append({"name": name, "primitives": prims})
        nodes.append({"name": name, "mesh": len(out) - 1})
    nodes += [{"name": k, "translation": list(v)} for k, v in points.items()]
    doc = {"asset": {"version": "2.0", "generator": "tools/lmp12/stand_in.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": out,
           "materials": [{"name": k, "pbrMetallicRoughness": {"baseColorFactor": c + [1], "metallicFactor": m, "roughnessFactor": r}} for k, (c, m, r) in MATERIALS.items()],
           "accessors": access, "bufferViews": views, "buffers": [{"byteLength": len(blob) + (-len(blob) % 4)}]}
    j = json.dumps(doc, separators=(",", ":")).encode(); j += b" " * (-len(j) % 4)
    blob += b"\0" * (-len(blob) % 4)
    Path(path).write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(j) + len(blob)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(blob), 0x004E4942) + blob)


def paint(name, base, stripe, dark, car="lmp12"):
    w, h = 1024, 512
    im = Image.new("RGB", (w * 2, h * 2), base)
    d = ImageDraw.Draw(im)
    W, H = w * 2, h * 2
    for s in (1, -1):
        at = lambda u, v: (u * W, (0.5 + s * v) * H)
        d.polygon([at(0, 0.30), at(0.45, 0.24), at(1.0, 0.10), at(1.0, 0.16), at(0.5, 0.33), at(0, 0.42)], fill=stripe)
        d.polygon([at(0, 0.45), at(0.55, 0.36), at(1.0, 0.20), at(1.0, 0.5), at(0, 0.5)], fill=dark)
    im.resize((w, h), Image.LANCZOS).save(ROOT / f"assets/textures/livery/{car}_{name}.jpg", quality=92)


if __name__ == "__main__":
    zf, zr = OUT - WIDE_F / 2, OUT - WIDE_R / 2
    points = {"WheelFR": (FRONT, WHEEL_F, zf), "WheelFL": (FRONT, WHEEL_F, -zf), "WheelRR": (REAR, WHEEL, zr), "WheelRL": (REAR, WHEEL, -zr)}
    for name, fine in (("lmp12_car", False), ("lmp12_car_hi", True)):
        save(ROOT / f"assets/models/{name}.glb", {"Body": body(fine), "Wheel": wheel(WIDE_F, WHEEL_F), "WheelRear": wheel(WIDE_R, spokes=0)}, points)
    for name, base, stripe, dark in (("blaze", "#1f56d1", "#f4f6f8", "#0c1f52"), ("venom", "#2bbd3e", "#f4f6f8", "#0c3216"), ("scarlet", "#d91f26", "#f4f6f8", "#4a090c"),
                                     ("sunburst", "#ffc412", "#141416", "#e0520c"), ("silver", "#b4bac1", "#d91f26", "#2a2d32")):
        paint(name, base, stripe, dark)
